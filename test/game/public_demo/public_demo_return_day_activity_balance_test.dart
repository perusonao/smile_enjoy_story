// 帰社日のやること（Owner決定 2026-12-20）: 1つのやることが毎月いつも最適に
// ならないことを、固定シードの通しで確かめる.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  test('どのやることも、いつも一番よいわけではない', () {
    const seeds = 60;
    final policy = PublicDemoStrategyPolicy.standard.withReturnDay(
      PublicDemoReturnDayStyle.voluntary,
    );
    final activities = <PublicDemoReturnDayActivity?>[
      null,
      PublicDemoReturnDayActivity.introduction,
      PublicDemoReturnDayActivity.fieldShare,
      PublicDemoReturnDayActivity.meeting,
      PublicDemoReturnDayActivity.presentation,
      PublicDemoReturnDayActivity.party,
    ];
    final values = <PublicDemoReturnDayActivity?, List<int>>{};
    try {
      for (final activity in activities) {
        PublicDemoStrategyBot.debugFixedReturnDayActivity = activity;
        values[activity] = [
          for (var seed = 0; seed < seeds; seed++)
            PublicDemoStrategyBot.run(seed, policy).yearEndValue?.value ?? 0,
        ];
      }
    } finally {
      PublicDemoStrategyBot.debugFixedReturnDayActivity = null;
    }
    final wins = <PublicDemoReturnDayActivity?, int>{};
    for (var seed = 0; seed < seeds; seed++) {
      PublicDemoReturnDayActivity? best;
      var bestValue = -1 << 40;
      for (final entry in values.entries) {
        if (entry.value[seed] > bestValue) {
          bestValue = entry.value[seed];
          best = entry.key;
        }
      }
      wins[best] = (wins[best] ?? 0) + 1;
    }
    // ignore: avoid_print
    print({
      for (final e in values.entries)
        e.key?.name ?? 'default': e.value.reduce((a, b) => a + b) ~/ seeds,
    });
    // ignore: avoid_print
    print('wins: $wins');
    expect(wins.length, greaterThan(1));
    final mean = {
      for (final e in values.entries) e.key: e.value.reduce((a, b) => a + b),
    };
    final top = mean.values.reduce((a, b) => a > b ? a : b);
    final share = wins.values.reduce((a, b) => a > b ? a : b) / seeds;
    expect(share, lessThan(0.8), reason: '1つのやることが8割の通しで最適: $top');
  });
}
