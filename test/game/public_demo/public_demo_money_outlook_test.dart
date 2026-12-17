// お金の見込み統一（2026-12-17）: the outlook is a trial run of the month's
// own close, so it must equal what the 月末 button then commits, for every
// moment a player could look at it.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _policies = [
  PublicDemoStrategyPolicy.conservative,
  PublicDemoStrategyPolicy.balanced,
  PublicDemoStrategyPolicy.growth,
];

void _expectSameMonth(PublicDemoMoneyMonth a, PublicDemoMoneyMonth b) {
  expect(a.month, b.month);
  expect(a.openingCash, b.openingCash);
  expect(a.received, b.received);
  expect(a.labor, b.labor);
  expect(a.rent, b.rent);
  expect(a.other, b.other);
  expect(a.billed, b.billed);
  expect(a.closingCash, b.closingCash);
  for (final kind in PublicDemoMoneyItemKind.values) {
    expect(a.amountOf(kind), b.amountOf(kind), reason: kind.name);
  }
}

void main() {
  test('the outlook equals the close the 月末 button commits', () {
    var checked = 0;
    for (final policy in _policies) {
      for (var seed = 1; seed <= 12; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onStep: (aggregate) {
            final outlook = aggregate.moneyOutlook;
            final closed = aggregate.closeMonthAsPlayed();
            if (outlook == null) return;
            if (identical(closed, aggregate)) return; // July bonus fallback
            final result = closed.latestMoneyResult!;
            _expectSameMonth(outlook.month, result.actual);
            expect(closed.state.cash, outlook.closingCash);
            // Every yen of the month is in one of the four lines.
            final m = outlook.month;
            expect(
              m.openingCash + m.received - m.labor - m.rent - m.other,
              m.closingCash,
            );
            // The unexplained rest is only ever borrowed money coming in.
            expect(
              result.actual.amountOf(PublicDemoMoneyItemKind.extraLoan),
              lessThanOrEqualTo(0),
            );
            expect(result.actual.paidOut, greaterThanOrEqualTo(0));
            // Seen from today's cash: what is still to come at the close.
            expect(
              outlook.cashNow +
                  outlook.incomeThisMonth -
                  outlook.labor -
                  outlook.rent -
                  outlook.otherAtCloseTotal,
              outlook.closingCash,
            );
            // Next month's income is split by person without losing a yen.
            expect(
              outlook.incomeNextMonthShares.fold(0, (s, x) => s + x.amount),
              outlook.incomeNextMonth,
            );
            expect(
              outlook.incomeThisMonthShares.fold(0, (s, x) => s + x.amount),
              outlook.incomeThisMonth,
            );
            checked++;
          },
        );
      }
    }
    expect(checked, greaterThan(500));
  });

  test('each close keeps the next month plan, so the result has 見込み', () {
    for (final policy in _policies) {
      for (var seed = 1; seed <= 6; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (aggregate) {
            final month = aggregate.state.month;
            final plan = aggregate.moneyPlanFor(month);
            expect(plan, isNotNull, reason: 'seed $seed month $month');
            expect(plan!.openingCash, aggregate.state.monthOpeningCash);
            final result = aggregate.latestMoneyResult;
            if (month > 4 && result != null) {
              expect(result.plan, isNotNull);
              expect(result.reasonLine, isNotEmpty);
            }
          },
        );
      }
    }
  });

  test('黒字／赤字 follows the cash', () {
    final run = PublicDemoStrategyBot.run(3, PublicDemoStrategyPolicy.growth);
    final result = run.finalAggregate.latestMoneyResult!;
    expect(
      result.actual.resultLabel,
      result.actual.cashChange - result.actual.borrowed >= 0 ? '黒字' : '赤字',
    );
  });

  test('the new money records survive a save round trip', () {
    final run = PublicDemoStrategyBot.run(5, PublicDemoStrategyPolicy.balanced);
    final aggregate = run.finalAggregate;
    expect(aggregate.state.management.monthPlans, isNotEmpty);
    const codec = PublicDemoSaveCodec();
    final decoded = codec.decode(codec.encode(aggregate))!;
    expect(
      decoded.state.management.monthPlans,
      aggregate.state.management.monthPlans,
    );
    expect(
      decoded.state.management.receivableShares,
      aggregate.state.management.receivableShares,
    );
  });
}
