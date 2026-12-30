// Dev-only reporting script — NOT part of the shipped app.
//
// 企業価値の分布と称号の到達率（終盤バランス高優先度）. 修正の前後で同じ
// コマンドを回して比べる. 戦略ボット（test_support）で実際のゲームのコマンドを
// 通して遊ぶので、乱数だけの模型ではない.
//
//   dart run tool/report_public_demo_enterprise_value.dart [seedCount] [seedOffset] [years]
//
// 分布は完走した回の企業価値（万円）、称号の割合は全シードが母数
// （完走しなかった回は「未完走」）.
// ignore_for_file: avoid_print
import 'dart:isolate';
import 'dart:math';

import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode_result.dart';

import '../test/game/public_demo/test_support/public_demo_strategy_bot.dart';

Future<void> main(List<String> args) async {
  final count = args.isNotEmpty ? int.parse(args[0]) : 1000;
  final offset = args.length > 1 ? int.parse(args[1]) : 0;
  final years = args.length > 2 ? int.parse(args[2]) : 1;
  const policies = [
    PublicDemoStrategyPolicy.conservative,
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
    PublicDemoStrategyPolicy.poorDecisions,
  ];
  final rows = await Future.wait([
    for (final policy in policies)
      Isolate.run(() => _run(policy, count, offset, years)),
  ]);
  print('seeds $offset..${offset + count - 1} (n=$count) / $years年');
  print(
    '| 方針 | 完走% | 平均 | 標準偏差 | 最小 | p10 | p25 | 中央値 | p75 | p90 | 最大 '
    '| S% | A% | B% | C% | D% | 未完走% |',
  );
  print('|---|${'---:|' * 16}');
  for (final row in rows) {
    print(row);
  }
}

String _run(PublicDemoStrategyPolicy policy, int count, int offset, int years) {
  final values = <int>[];
  final titles = <PublicDemoCompanyTitle, int>{};
  var unfinished = 0;
  for (var seed = offset; seed < offset + count; seed++) {
    final aggregate = PublicDemoStrategyBot.run(
      seed,
      policy,
      playMode: years <= 1
          ? PublicDemoPlayMode.trial
          : PublicDemoPlayMode.fixedYears(years),
    ).finalAggregate;
    final state = aggregate.state;
    if (state.financialStatus.isTerminal || !state.fiscalYearCompleted) {
      unfinished++;
      continue;
    }
    final value = aggregate.enterpriseValue.value;
    values.add(value);
    final title = PublicDemoPlayModeResult.finalTitle(state, value);
    titles[title] = (titles[title] ?? 0) + 1;
  }
  values.sort();
  String man(num yen) => '${(yen / 10000).round()}';
  String pct(int n) => (n * 100 / count).toStringAsFixed(1);
  var mean = 0.0, variance = 0.0;
  if (values.isNotEmpty) {
    mean = values.fold<int>(0, (a, b) => a + b) / values.length;
    for (final v in values) {
      variance += (v - mean) * (v - mean);
    }
    variance /= values.length;
  }
  String at(double q) =>
      values.isEmpty ? '-' : man(values[((values.length - 1) * q).round()]);
  final sd = sqrt(variance);
  return '| ${policy.name} | ${pct(values.length)} | ${man(mean)} | ${man(sd)} '
      '| ${at(0)} | ${at(0.1)} | ${at(0.25)} | ${at(0.5)} | ${at(0.75)} '
      '| ${at(0.9)} | ${at(1)} '
      '| ${[for (final t in PublicDemoCompanyTitle.values) pct(titles[t] ?? 0)].join(' | ')} '
      '| ${pct(unfinished)} |';
}
