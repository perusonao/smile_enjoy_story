// Dev-only reporting script — NOT part of the shipped app.
//
// 定年・再雇用のシード検証. 通常のプレイでは60歳の社員が出ないので、定年の
// 判定だけに年齢を上乗せして（`PublicDemoRetirementRules.ageShiftForTesting`）
// 判断を起こし、主な4方針を「再雇用する」「断る」の両方で回す.
// 例外・収支の不整合・答えられていない判断・セーブの往復の崩れを数える.
//
//   dart run tool/simulate_public_demo_retirement.dart [seedCount]
//
// 上乗せ31: 佐藤が3年目に60歳. 33: 1年目に60歳. 37: 1年目に64歳（65歳の満了まで通る）.
// ignore_for_file: avoid_print
import 'dart:isolate';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_retirement.dart';

import '../test/game/public_demo/test_support/public_demo_strategy_bot.dart';

Future<void> main(List<String> args) async {
  final seeds = args.isNotEmpty ? int.parse(args[0]) : 1000;
  final runs = [
    for (final shift in [0, 31, 33, 37])
      for (final (label, playMode, years) in [
        ('3年モード', PublicDemoPlayMode.fixedYears(3), 1),
        // 年度末をまたいで続けるプレイの経路も通す.
        if (shift == 0 || shift == 37) ('体験版+3年目', PublicDemoPlayMode.trial, 3),
      ])
        for (final style in [
          PublicDemoRetirementStyle.reemploy,
          PublicDemoRetirementStyle.retire,
        ])
          // 上乗せ0（通常のプレイ）は判断が出ないので1通りだけ.
          if (shift != 0 || style == PublicDemoRetirementStyle.reemploy)
            for (final policy in PublicDemoStrategyPolicy.redesign.take(4))
              Isolate.run(
                () => _run(seeds, shift, label, playMode, years, style, policy),
              ),
  ];
  print('seeds 0..${seeds - 1}');
  var violations = 0;
  for (final (line, count) in await Future.wait(runs)) {
    print(line);
    violations += count;
  }
  print('violations total: $violations');
}

(String, int) _run(
  int seeds,
  int shift,
  String label,
  PublicDemoPlayMode playMode,
  int years,
  PublicDemoRetirementStyle style,
  PublicDemoStrategyPolicy policy,
) {
  PublicDemoRetirementRules.ageShiftForTesting = shift;
  PublicDemoStrategyBot.retirementStyle = style;
  const codec = PublicDemoSaveCodec();
  final problems = <String, int>{};
  var bankrupt = 0;
  var completed = 0;
  var decisions = 0;
  var severance = 0;
  var retired = 0;
  var expired = 0;
  var value = 0;
  void problem(String kind) => problems[kind] = (problems[kind] ?? 0) + 1;

  void check(PublicDemoAggregate a, {bool saveToo = false}) {
    final flow = a.state.latestMonthlyCashFlow;
    if (flow != null) {
      final gap =
          flow.closingCash -
          (flow.openingCash +
              flow.cashReceived +
              flow.loanReceived -
              flow.salaryPaid -
              flow.fixedCostsPaid -
              flow.bonusPaid -
              flow.trainingCost -
              flow.recruitmentCost -
              flow.loanRepaid -
              flow.interestPaid);
      // 追加融資（ランダムイベント）は月の途中で現金に入り、月次の収支表には
      // 載らない（既存の仕様. 定年・再雇用とは関係ない）.
      if (gap != 0 && gap != PublicDemoRandomEvent.extraLoanPrincipal) {
        problem('cashflow');
      }
      // 人件費がマイナス: 基準額より引く分が大きい月（下の注記）.
      // 全員いなくなった会社にイベントの収入が入る月は除く（相殺で
      // マイナスになる、既存の仕組み）.
      if (flow.salaryPaid < 0 && a.workflow.engineers.isNotEmpty) {
        problem('negative-salary');
        if (problems['negative-salary'] == 1) {
          final m = a.state.management;
          print(
            'negative shift $shift ${policy.name} month ${flow.month} '
            'sal ${flow.salaryPaid} event ${m.eventCashFor(flow.month)} '
            'roster ${a.workflow.engineers.map((e) => e.id).toList()} '
            'gone ${m.departures.map((d) => '${d.engineerId}@${d.month}').toList()}',
          );
        }
      }
    }
    if (saveToo) {
      final restored = codec.decode(codec.encode(a));
      if (restored == null || '${restored.toJson()}' != '${a.toJson()}') {
        problem('save-roundtrip');
      }
    }
  }

  // 体験版を2年目以降も回すので、テストプレイ版の動きにする（Isolate ごと）.
  PublicDemoPlayMode.trialUnlimitedYearsForTesting = true;

  for (var seed = 0; seed < seeds; seed++) {
    var pendingBefore = <String>{};
    try {
      final r = PublicDemoStrategyBot.run(
        seed,
        policy,
        playMode: playMode,
        continueYears: years,
        onMonthStart: (a) {
          check(a, saveToo: seed % 20 == 0);
          // 丸1か月たっても答えられていない判断（締め直後の新しい判断は除く）.
          final pending = a.retirementDueIds.toSet();
          if (pending.intersection(pendingBefore).isNotEmpty) {
            problem('decision-left');
          }
          pendingBefore = pending;
          for (final engineer in a.workflow.engineers) {
            final record = a.management.retirements[engineer.id];
            if (record != null && a.state.month > record.endMonth) {
              problem('past-end');
            }
          }
        },
      );
      final a = r.finalAggregate;
      check(a, saveToo: true);
      final terminal = r.terminalMonth != null;
      if (terminal) {
        bankrupt++;
      } else {
        completed++;
        value += a.enterpriseValue.value;
      }
      decisions += a.management.retirements.length;
      severance += a.management.retirements.values.fold(
        0,
        (sum, x) => sum + x.severance,
      );
      final gone = [
        for (final d in a.management.departures)
          if (d.isRetirement) d,
      ];
      if (gone.map((d) => d.engineerId).toSet().length != gone.length) {
        problem('left-twice');
      }
      retired += gone
          .where((d) => d.reason == PublicDemoDepartureReason.retirement)
          .length;
      expired += gone
          .where((d) => d.reason == PublicDemoDepartureReason.reemploymentEnd)
          .length;
    } catch (error, stack) {
      problem('exception');
      if (problems['exception'] == 1) {
        print('seed $seed shift $shift: $error\n$stack');
      }
    }
  }
  final line =
      '[shift $shift][$label][${style.name}][${policy.name}] '
      '完走$completed 破産$bankrupt '
      '企業価値平均${completed == 0 ? 0 : value ~/ completed ~/ 10000}万 '
      '判断$decisions 定年退職$retired 満了$expired '
      '退職金平均${decisions == 0 ? 0 : severance ~/ decisions ~/ 10000}万 '
      '${problems.isEmpty ? "異常なし" : "異常$problems"}';
  return (line, problems.values.fold(0, (a, b) => a + b));
}
