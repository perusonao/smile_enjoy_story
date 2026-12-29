import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_bonus.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_bonus_reserve.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_summer_bonus_plan.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 賞与の在籍期間の按分と、月次の積立表示（Owner決定 2026-12-29）.
void main() {
  group('対象期間と在籍', () {
    test('前回の賞与の翌月から。1回目は4月から', () {
      expect(PublicDemoBonus.periodStartFor(7), 4);
      expect(PublicDemoBonus.periodStartFor(12), 8);
      expect(PublicDemoBonus.periodStartFor(19), 13); // 2年目の7月
      expect(PublicDemoBonus.periodStartFor(24), 20); // 2年目の12月
    });

    test('創業メンバーは満額。途中入社は給与を払った月数ぶん', () {
      PublicDemoBonusTenure t(int bonus, int? join) =>
          PublicDemoBonus.tenureFor(bonusMonth: bonus, joinCloseMonth: join);
      expect(t(7, null).isFull, isTrue);
      expect(t(7, null).periodMonths, 4);
      // 5月の締めで入社 → 6・7月の2か月.
      expect((t(7, 5).workedMonths, t(7, 5).periodMonths), (2, 4));
      // 6月の締めで入社 → 7月の1か月.
      expect(t(7, 6).workedMonths, 1);
      // 7月の締めで入社 → この回は0、次の回は満額.
      expect(t(7, 7).workedMonths, 0);
      expect(t(12, 7).isFull, isTrue);
      expect(t(12, 9).workedMonths, 3);
      // 前の期に入社した人は、次の期は満額.
      expect(t(19, 5).isFull, isTrue);
    });

    test('金額は月給×月数×在籍の割合', () {
      const half = PublicDemoBonusTenure(workedMonths: 2, periodMonths: 4);
      expect(half.amountOf(300000, PublicDemoSummerBonusPlan.one), 150000);
      expect(
        half.amountOf(300000, PublicDemoSummerBonusPlan.oneAndHalf),
        225000,
      );
      expect(half.amountOf(300000, PublicDemoSummerBonusPlan.none), 0);
      expect(half.label, '在籍2/4か月分');
    });
  });

  group('実際の盤面', () {
    test('途中入社の人がいる7月は、按分した額だけ査定に入る', () {
      PublicDemoAggregate? july;
      for (var seed = 0; seed < 60 && july == null; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          onMonthStart: (a) {
            if (july != null || a.state.month != 7) return;
            if (a.bonusMembers.any(
              (m) => !m.tenure.isFull && m.tenure.workedMonths > 0,
            )) {
              july = a;
            }
          },
        );
      }
      final a = july!;
      final joiner = a.bonusMembers.firstWhere((m) => !m.tenure.isFull);
      expect(
        joiner.amountFor(PublicDemoSummerBonusPlan.one),
        (joiner.monthlySalary * joiner.tenure.workedMonths / 4).round(),
      );
      final plans = a.suggestedBonusPlans;
      expect(
        a.bonusTotalOf({
          for (final id in plans.keys) id: PublicDemoSummerBonusPlan.one,
        }),
        a.bonusMembers.fold<int>(
          0,
          (sum, m) => sum + m.amountFor(PublicDemoSummerBonusPlan.one),
        ),
      );
      // 査定を決めた総額が、そのまま締めで払われる.
      final decided = a.confirmBonusAssessment(plans);
      final total = decided.assessedBonusAmount!;
      final closed = decided.closeJuly(
        monthlyExpenses: decided.monthEndExpenses,
      );
      expect(closed.state.latestMonthlyCashFlow!.bonusPaid, total);
    });

    test('4月の積立は、創業メンバー2人の1か月分を4か月で割る', () {
      final a = PublicDemoAggregate.initial(runSeed: 3);
      final PublicDemoBonusReserve reserve = a.moneyOutlook!.bonusReserve!;
      const founders = PublicDemoSalary.satoMonthlySalary +
          PublicDemoSalary.suzukiMonthlySalary;
      expect(reserve.payMonth, 7);
      expect(reserve.expected, founders);
      expect(reserve.monthly, founders ~/ 4);
      expect(reserve.accrued, founders ~/ 4);
      // 支払いが遠い月は、確定分だけの不足見込みを警告にしない.
      expect(reserve.isShortfall, isFalse);
    });

    test('積立の表示は現金の見込みを変えない', () {
      final a = PublicDemoAggregate.initial(runSeed: 3);
      final closed = a.closeMonthAsPlayed();
      expect(a.moneyOutlook!.closingCash, closed.state.cash);
    });
  });

  group('警告の条件', () {
    PublicDemoBonusReserve reserve({
      int monthsToPayment = 1,
      int accrued = 100,
      int cashAtMonthEnd = 1000,
      int cashAfterPayment = 500,
      int payMonthExpenses = 100,
    }) => PublicDemoBonusReserve(
      payMonth: 7,
      monthsToPayment: monthsToPayment,
      expected: 400,
      monthly: 100,
      accrued: accrued,
      decided: false,
      cashAtMonthEnd: cashAtMonthEnd,
      cashAfterPayment: cashAfterPayment,
      payMonthExpenses: payMonthExpenses,
    );

    test('足りなければ不足、1か月分を下回れば逼迫、積立を下回れば積立不足', () {
      expect(reserve().hasWarning, isFalse);
      expect(reserve(cashAfterPayment: -1).isShortfall, isTrue);
      expect(reserve(cashAfterPayment: 99).isTight, isTrue);
      expect(reserve(cashAtMonthEnd: 99).isUnderFunded, isTrue);
    });

    test('支払いの3か月以上前は、不足・逼迫を出さない（積立不足は出す）', () {
      final far = reserve(
        monthsToPayment: 3,
        cashAfterPayment: -1,
        cashAtMonthEnd: 50,
      );
      expect(far.isShortfall, isFalse);
      expect(far.isTight, isFalse);
      expect(far.isUnderFunded, isTrue);
    });
  });
}
