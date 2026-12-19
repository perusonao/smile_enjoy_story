// 2026-12-20 テストプレイ: 自分で決めた支出・借入（融資・求人・賞与・研修）が
// 月末結果で赤字の「ずれ」として出ていた。見込みは決定後の値にして、
// 予想外のずれだけを赤にする.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  test('決定後の見込みは、自分で決めたお金の実績と一致し、現金の見込みが動く', () {
    var checked = 0;
    var decidedGaps = 0;
    for (final policy in const [
      PublicDemoStrategyPolicy.conservative,
      PublicDemoStrategyPolicy.balanced,
      PublicDemoStrategyPolicy.growth,
    ]) {
      for (var seed = 1; seed <= 8; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (PublicDemoAggregate a) {
            final result = a.latestMoneyResult;
            final plan = result?.plan;
            final expected = result?.expected;
            if (result == null || plan == null || expected == null) return;
            var extra = 0;
            for (final kind in PublicDemoMoneyResult.decidedKinds) {
              expect(
                expected.itemOf(kind),
                result.actual.amountOf(kind),
                reason: '$kind seed $seed',
              );
              final d = result.actual.amountOf(kind) - plan.itemOf(kind);
              if (d != 0) decidedGaps++;
              extra += d;
            }
            // 決めた分だけ、月末現金の見込みが動く.
            expect(expected.closingCash, plan.closingCash - extra);
            // 入金・人件費・家賃は決めたものではないので、そのまま.
            expect(expected.received, plan.received);
            expect(expected.labor, plan.labor);
            expect(expected.rent, plan.rent);
            // 月末現金のずれは、決めたお金を除いた分だけ.
            expect(
              result.closingGap,
              result.actual.closingCash - plan.closingCash + extra,
            );
            checked++;
          },
        );
      }
    }
    expect(checked, greaterThan(100));
    // 自分で決めたお金が見込みと違う月が、実際にある（このテストが効いている）.
    expect(decidedGaps, greaterThan(0));
  });
}
