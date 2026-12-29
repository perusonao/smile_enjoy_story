// Dev-only reporting script — NOT part of the shipped app.
//
// 取引先枠の待機と賞与の在籍按分（2026-12-29）の前後比較。実際の
// `PublicDemoAggregate` のコマンドで進める `PublicDemoStrategyBot` を使い、
// 方針×遊び方×賞与の付け方ごとに、企業価値の分布・称号の到達率・待機・
// 賞与の支払いを出す。公開 API だけを使うので、同じファイルを変更前の
// コードに置けば、そのまま比較できる.
//
// Run with:
//   dart run tool/simulate_public_demo_slot_bonus.dart [seedCount] [seedOffset]
// ignore_for_file: avoid_print
import 'dart:isolate';
import 'dart:math';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode_result.dart';

import '../test/game/public_demo/test_support/public_demo_strategy_bot.dart';

const _policies = [
  PublicDemoStrategyPolicy.conservative,
  PublicDemoStrategyPolicy.standard,
  PublicDemoStrategyPolicy.growthWithLoan,
  PublicDemoStrategyPolicy.poorDecisions,
];

/// 賞与の付け方: 判断なし（これまでの検証の既定。賞与は払わない）と、約束どおりの
/// 全員標準（実際のゲームは毎回決める必要がある）.
const _bonusStyles = [
  PublicDemoBonusStyle.skip,
  PublicDemoBonusStyle.allStandard,
];

Future<void> main(List<String> args) async {
  final count = args.isNotEmpty ? int.parse(args[0]) : 1000;
  final offset = args.length > 1 ? int.parse(args[1]) : 0;
  print('seeds $offset..${offset + count - 1} (n=$count)');
  for (final years in [1, 3]) {
    for (final style in _bonusStyles) {
      print('');
      print(
        '=== ${years == 1 ? '体験版（1年）' : '$years年プレイ'} / 賞与: ${style.label} ===',
      );
      final rows = await Future.wait([
        for (final policy in _policies)
          Isolate.run(
            () => _row(
              policy.withBonus(style),
              policy.name,
              years,
              count,
              offset,
            ),
          ),
      ]);
      rows.forEach(print);
    }
  }
}

String _row(
  PublicDemoStrategyPolicy policy,
  String name,
  int years,
  int count,
  int offset,
) {
  final values = <int>[];
  final titles = <String, int>{};
  var completed = 0;
  var waitingMonths = 0;
  var slotBlockedMonths = 0;
  var bonusTotal = 0;
  var personMonths = 0;
  final mode = years == 1
      ? PublicDemoPlayMode.trial
      : PublicDemoPlayMode.fixedYears(years);
  for (var i = 0; i < count; i++) {
    final paidMonths = <int>{};
    final result = PublicDemoStrategyBot.run(
      offset + i,
      policy,
      playMode: mode,
      onMonthStart: (a) {
        final flow = a.state.latestMonthlyCashFlow;
        if (flow != null && paidMonths.add(flow.month)) {
          bonusTotal += flow.bonusPaid;
        }
        for (final e in a.workflow.engineers) {
          personMonths++;
          if (a.hasSecuredPlacement(e.id)) continue;
          waitingMonths++;
          if (_allClientsFull(a, e.id)) slotBlockedMonths++;
        }
      },
    );
    final aggregate = result.finalAggregate;
    final flow = aggregate.state.latestMonthlyCashFlow;
    if (flow != null && paidMonths.add(flow.month)) {
      bonusTotal += flow.bonusPaid;
    }
    final state = aggregate.state;
    final done = years == 1
        ? result.reachedMarch
        : !state.financialStatus.isTerminal;
    final value = done ? aggregate.enterpriseValue.value : 0;
    values.add(value);
    if (done) completed++;
    // 体験版の未完走は称号なし。年数プレイの倒産は D になる.
    final title = !done && years == 1
        ? '未完走'
        : PublicDemoPlayModeResult.finalTitle(state, value).label;
    titles[title] = (titles[title] ?? 0) + 1;
  }
  values.sort();
  final mean = values.fold<int>(0, (a, b) => a + b) / count;
  final sd = sqrt(
    values.fold<double>(0, (a, v) => a + (v - mean) * (v - mean)) / count,
  );
  int q(double p) => values[min(count - 1, (count * p).floor())];
  String man(num v) => '${(v / 10000).round()}';
  String pct(int n) => (n * 100 / count).toStringAsFixed(1);
  return '${name.padRight(16)} 完走${pct(completed)}% '
      '| 企業価値(万・未完走=0) 平均${man(mean)} 標準偏差${man(sd)} '
      'p10 ${man(q(0.1))} p25 ${man(q(0.25))} 中央 ${man(q(0.5))} '
      'p75 ${man(q(0.75))} p90 ${man(q(0.9))} '
      '| 称号% ${[
        for (final t in ['S', 'A', 'B', 'C', 'D', '未完走']) '$t ${pct(titles[t] ?? 0)}',
      ].join(' ')} '
      '| 待機 ${(waitingMonths / count).toStringAsFixed(2)}人月'
      '（うち全取引先が満員 ${(slotBlockedMonths / count).toStringAsFixed(2)}） '
      '/ 在籍 ${(personMonths / count).toStringAsFixed(1)}人月 '
      '| 賞与支払 平均${man(bonusTotal / count)}万';
}

/// 取引先の受け入れ枠が、どこも空いていない.
bool _allClientsFull(PublicDemoAggregate a, String engineerId) {
  for (final id in a.clientBook.clientIds) {
    if (id == PublicDemoClientBook.directClientId) continue;
    if (a.clientHeadcount(id, excluding: engineerId).length <
        a.clientCapacity(id)) {
      return false;
    }
  }
  return true;
}
