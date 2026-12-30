// 終盤バランス高優先度（Owner承認 2026-12-29）:
// (1) 企業価値の稼ぐ力に、管理費・家賃・賞与の積立・待機を反映し、採用直後・
//     参画直後の収益を6か月分では数えない.
// (2) 単価交渉が通らなくても同条件の更新にフォールバックする.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';

import 'test_support/public_demo_strategy_bot.dart';

PublicDemoEnterpriseValueBreakdown _value({
  required int gross,
  int? proven,
  int indirect = 0,
  int rent = 0,
  int bonus = 0,
}) => PublicDemoEnterpriseValueBreakdown(
  cash: 0,
  pendingRevenue: 0,
  loanBalance: 0,
  monthlyGrossProfit: gross,
  monthlyWaitingCost: 0,
  averageSatisfaction: 80,
  retentionCoefficient: 1.0,
  provenGrossProfit: proven,
  monthlyIndirectCost: indirect,
  monthlyRent: rent,
  bonusReserve: bonus,
);

void main() {
  group('企業価値: 実績の浅い分', () {
    test('数える月数は請求した月数（今月を含む）、最大6か月', () {
      int months(int credited, {bool closed = false}) =>
          PublicDemoEnterpriseValue.provenMonthsFor(
            credited,
            monthClosed: closed,
          );
      expect(months(0), 1);
      expect(months(2), 3);
      expect(months(20), 6);
      expect(months(1, closed: true), 1);
      expect(months(6, closed: true), 6);
    });

    test('2月採用・3月参画の人は、6か月分ではなく1か月分だけ乗る', () {
      // 粗利30万円の人が年度末の3月に初めて請求した: 6か月分(180万)ではなく30万.
      final v = _value(gross: 300000, proven: 300000);
      expect(v.earningPower, 1800000);
      expect(v.unprovenDiscount, 1500000);
      expect(v.value, 300000);
    });

    test('固定費と賞与の積立は6か月分の固定費と積立額をそのまま引く', () {
      final v = _value(gross: 0, indirect: 230000, rent: 80000, bonus: 550000);
      expect(v.fixedCost, (230000 + 80000) * 6);
      expect(v.value, -(230000 + 80000) * 6 - 550000);
    });

    test('実際のプレイでも内訳の足し引きが企業価値になる', () {
      var checked = 0;
      var discounted = 0;
      for (var seed = 1; seed <= 8; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          onMonthStart: (PublicDemoAggregate a) {
            final v = a.enterpriseValue;
            expect(
              v.value,
              v.netCash +
                  v.earningPower -
                  v.unprovenDiscount -
                  v.retentionDiscount -
                  v.partnerShortfall +
                  v.inHouseValue -
                  v.waitingCost -
                  v.fixedCost -
                  v.bonusReserve -
                  v.departureLoss -
                  v.creditPenalty,
            );
            expect(v.unprovenDiscount, greaterThanOrEqualTo(0));
            expect(v.fixedCost, greaterThan(0));
            expect(v.bonusReserve, greaterThan(0));
            if (v.unprovenDiscount > 0) discounted++;
            checked++;
          },
        );
      }
      expect(checked, greaterThan(50));
      expect(discounted, greaterThan(0));
    });
  });

  group('単価交渉の失敗は同条件の更新にフォールバックする', () {
    PublicDemoAssignment assignment(int i, int relation) =>
        PublicDemoAssignment(
          engineerId: 'eng-$i',
          engineerName: 'e',
          projectName: 'p',
          deliveryPressure: 50,
          budgetHealth: 50,
          humanity: 50,
          clientRelation: relation,
          contractEndMonth: 9,
          contractTermMonths: 3,
        );

    test('同条件で続く契約は、交渉しても必ず続く（営業あり・なし）', () {
      var raised = 0;
      var fallback = 0;
      var ended = 0;
      for (var i = 0; i < 500; i++) {
        for (final relation in [30, 50, 70, 90]) {
          for (final rep in [0, 40]) {
            PublicDemoRenewalOutcome run(PublicDemoRenewalChoice choice) =>
                PublicDemoContract.resolve(
                  runSeed: i,
                  month: 9,
                  assignment: assignment(i, relation),
                  choice: choice,
                  satisfaction: 55,
                  salesRepBonus: rep,
                );
            final same = run(PublicDemoRenewalChoice.renewSame);
            final negotiate = run(PublicDemoRenewalChoice.negotiateRaise);
            if (same.continues) expect(negotiate.continues, isTrue);
            switch (negotiate) {
              case PublicDemoRenewalOutcome.raised:
                raised++;
              case PublicDemoRenewalOutcome.negotiationFailedButRenewed:
                fallback++;
                // 交渉が通らず続いたのは、同条件でも続く契約.
                expect(same.continues, isTrue);
              default:
                ended++;
            }
          }
        }
      }
      expect(raised, greaterThan(0));
      expect(fallback, greaterThan(0));
      expect(ended, greaterThan(0));
    });
  });
}
