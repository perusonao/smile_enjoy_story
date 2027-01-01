// Dev-only reporting script — NOT part of the shipped app.
//
// 紹介手当（2026-12-27）のシード検証. 4つの方針を、紹介手当なし／10万円／
// 30万円で1年（引数で2年以上）プレイさせ、完走率・3月末の現金・紹介と入社の
// 数・払った手当（1回目／2回目）を出す。あわせて次を毎回確かめる（破れたら
// 終了コード1）:
// - 締めごとの支払いの記録が、紹介と退職の記録から別に計算した額と一致する
//   （入社月に1回目、6か月後に2回目。6か月以内の退職なら2回目なし）
// - 手当の支払い月があるのは、紹介された人が入社した記録だけ
// - 最後の状態が保存して読み直せる
//
// Run with: dart run tool/report_public_demo_referral.dart [seedCount] [years]
import 'dart:io';

import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_referral.dart';

import '../test/game/public_demo/test_support/public_demo_strategy_bot.dart';

final _paid = RegExp(r'紹介手当(\d+)万円を払った（(入社時|6か月後)）');

void main(List<String> args) {
  // 体験版を2年目以降も回すので、テストプレイ版の動きにする.
  PublicDemoPlayMode.trialUnlimitedYearsForTesting = true;
  final seeds = args.isEmpty ? 1000 : int.parse(args.first);
  final years = args.length > 1 ? int.parse(args[1]) : 1;
  const codec = PublicDemoSaveCodec();
  var violations = 0;
  var runs = 0;
  var errors = 0;
  void violate(String message) {
    violations++;
    if (violations <= 20) stdout.writeln('VIOLATION $message');
  }

  stdout.writeln('seeds=$seeds years=$years');
  stdout.writeln(
    '| 方針 | 手当 | 完走率% | 平均現金(万) | 平均企業価値(万) '
    '| 紹介/回 | 入社/回 | 支払(万)/回 | 1回目 | 2回目 | 退職で2回目なし |',
  );
  stdout.writeln('|---|---|---|---|---|---|---|---|---|---|---|');
  for (final policy in PublicDemoStrategyPolicy.redesign.take(4)) {
    for (final style in PublicDemoReferralAllowance.values) {
      PublicDemoStrategyBot.referralStyle = style;
      var completed = 0;
      var cash = 0;
      var value = 0;
      var referrals = 0;
      var joined = 0;
      var paid = 0;
      var firsts = 0;
      var seconds = 0;
      var cancelled = 0;
      for (var seed = 0; seed < seeds; seed++) {
        runs++;
        late PublicDemoAggregate last;
        final closedMonths = <int>{};
        void observe(PublicDemoAggregate a) {
          last = a;
          final flow = a.state.latestMonthlyCashFlow;
          // 資金が尽きた締めは、締め後の処理（記録を含む）をしない.
          if (flow != null && !a.state.financialStatus.isTerminal) {
            closedMonths.add(flow.month);
          }
        }

        try {
          final result = PublicDemoStrategyBot.run(
            seed,
            policy,
            continueYears: years,
            onStep: observe,
            onMonthStart: observe,
          );
          if (result.reachedMarch) completed++;
          cash += result.cashByMonth.values.last;
          if (result.reachedMarch) value += last.enterpriseValue.value;
        } catch (e) {
          errors++;
          if (errors <= 10) stdout.writeln('ERROR seed=$seed $e');
          continue;
        }
        final management = last.management;
        referrals += management.referrals.length;
        final joinedIds = {
          ...last.workflow.joinedApplicantIds,
          for (final d in management.departures) d.engineerId,
        };
        bool leftBefore(String id, int month) => management.departures.any(
          (d) => d.engineerId == id && d.month < month,
        );
        final expected = <String>[];
        for (final r in management.referrals) {
          final start = r.payMonth;
          if (start == null) continue;
          joined++;
          if (!joinedIds.contains(r.applicantId)) {
            violate('seed=$seed 入社していない人に支払い月がある');
          }
          final rank = PublicDemoReferralAllowance.fromAmount(r.allowance)!;
          if (closedMonths.contains(start) &&
              !leftBefore(r.referrerId, start)) {
            expected.add('$start ${r.referrerId} ${rank.onJoin} 入社時');
          }
          final due = start + 6;
          if (!closedMonths.contains(due)) continue;
          if (leftBefore(r.applicantId, due)) {
            cancelled++;
          } else if (!leftBefore(r.referrerId, due)) {
            expected.add('$due ${r.referrerId} ${rank.afterSixMonths} 6か月後');
          }
        }
        final actual = <String>[];
        for (final PublicDemoManagementEvent e in management.events) {
          final match = _paid.firstMatch(e.text);
          if (match == null) continue;
          final amount = int.parse(match[1]!) * 10000;
          actual.add('${e.month} ${e.engineerId} $amount ${match[2]}');
          paid += amount;
          match[2] == '入社時' ? firsts++ : seconds++;
        }
        expected.sort();
        actual.sort();
        if (expected.join(',') != actual.join(',')) {
          violate(
            'seed=$seed ${policy.name} ${style.label} '
            'expected=$expected actual=$actual',
          );
        }
        if (codec.decode(codec.encode(last)) == null) {
          violate('seed=$seed セーブを読み直せない');
        }
      }
      String per(num v) => (v / seeds).toStringAsFixed(2);
      stdout.writeln(
        '| ${policy.name} | ${style.label} '
        '| ${(completed * 100 / seeds).toStringAsFixed(1)} '
        '| ${per(cash / 10000)} | ${per(value / 10000)} '
        '| ${per(referrals)} | ${per(joined)} | ${per(paid / 10000)} '
        '| $firsts | $seconds | $cancelled |',
      );
    }
  }
  stdout.writeln('runs: $runs, errors: $errors');
  stdout.writeln('invariant violations: $violations');
  if (violations != 0 || errors != 0) exitCode = 1;
}
