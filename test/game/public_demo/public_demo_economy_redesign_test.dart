import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_reputation.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_founding_loan.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_position.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_price_tier.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_revenue.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 再設計 第1段階（経済構造の判定, Owner決定 2026-12-15）.
void main() {
  group('単価帯と入場条件', () {
    PublicDemoPriceTierContext ctx({
      int month = 6,
      int level = 1,
      int headcount = 2,
      bool coworker = false,
      List<int> team = const [],
    }) => PublicDemoPriceTierContext(
      month: month,
      engineerLevel: level,
      companyEngineerCount: headcount,
      hasCoworkerAtSameClient: coworker,
      teamMemberLevels: team,
    );

    test('bands match the Owner decision', () {
      expect(
        [
          for (final t in PublicDemoPosition.values)
            (t.minRate, t.maxRate, t.requiredLevel, t.headcount),
        ],
        [
          // ポジション＝単価帯（Owner決定 2026-12-20）: PG／SE／SL／TL／PL／PM.
          (450000, 600000, 1, 1),
          (600000, 750000, 2, 1),
          (700000, 850000, 3, 1),
          (800000, 900000, 4, 2),
          (900000, 1000000, 4, 3),
          // 直契約はPMの帯.
          (1000000, 1100000, 4, 1),
        ],
      );
      expect(PublicDemoPosition.tl.availableFromMonth, 9);
      expect(PublicDemoPosition.pl.availableFromMonth, 10);
      // 2年目の4月から（1年目の体験版には出ない）.
      expect(PublicDemoPosition.pm.availableFromMonth, 16);
    });

    test('Lv comes from capability: <70 Lv1, 70s Lv2, 80s Lv3, 90+ Lv4', () {
      expect(
        [52, 69, 70, 79, 80, 89, 90, 100].map(
          PublicDemoEngineerLevel.fromCapability,
        ),
        [1, 1, 2, 2, 3, 3, 4, 4],
      );
    });

    test('entry has no condition; standard needs Lv2', () {
      expect(
        PublicDemoPriceTierEligibility.bestSinglePersonTier(ctx(level: 1)),
        PublicDemoPosition.pg,
      );
      expect(
        PublicDemoPriceTierEligibility.bestSinglePersonTier(ctx(level: 2)),
        PublicDemoPosition.se,
      );
    });

    test('upper needs Lv3 and a coworker at the client or 5 engineers', () {
      expect(
        PublicDemoPriceTierEligibility.bestSinglePersonTier(ctx(level: 3)),
        PublicDemoPosition.se,
      );
      expect(
        PublicDemoPriceTierEligibility.bestSinglePersonTier(
          ctx(level: 3, coworker: true),
        ),
        PublicDemoPosition.sl,
      );
      expect(
        PublicDemoPriceTierEligibility.bestSinglePersonTier(
          ctx(level: 3, headcount: 5),
        ),
        PublicDemoPosition.sl,
      );
      final judged = PublicDemoPriceTierEligibility.judge(
        PublicDemoPosition.sl,
        ctx(level: 2),
      );
      expect(judged.isEligible, isFalse);
      expect(
        judged.blockers,
        containsAll([
          PublicDemoPriceTierBlocker.levelTooLow,
          PublicDemoPriceTierBlocker.needsCoworkerOrHeadcount,
        ]),
      );
    });

    test('lead: Lv4 leader plus one member, from September', () {
      expect(
        PublicDemoPriceTierEligibility.judge(
          PublicDemoPosition.tl,
          ctx(month: 8, level: 4, team: const [4, 2]),
        ).blockers,
        [PublicDemoPriceTierBlocker.notYetAvailable],
      );
      expect(
        PublicDemoPriceTierEligibility.judge(
          PublicDemoPosition.tl,
          ctx(month: 9, level: 4, team: const [4, 1]),
        ).isEligible,
        isTrue,
      );
      expect(
        PublicDemoPriceTierEligibility.judge(
          PublicDemoPosition.tl,
          ctx(month: 9, level: 3, team: const [3, 3]),
        ).isEligible,
        isFalse,
      );
    });

    test('team: three members including a Lv4, from October', () {
      expect(
        PublicDemoPriceTierEligibility.judge(
          PublicDemoPosition.pl,
          ctx(month: 10, level: 4, team: const [4, 2, 2]),
        ).isEligible,
        isTrue,
      );
      expect(
        PublicDemoPriceTierEligibility.judge(
          PublicDemoPosition.pl,
          ctx(month: 10, level: 4, team: const [4, 2]),
        ).isEligible,
        isFalse,
      );
    });

    test('a drawn rate is deterministic, inside its band, in 1万 steps', () {
      for (final tier in PublicDemoPosition.values) {
        for (var i = 0; i < 50; i++) {
          final rate = PublicDemoPriceTierRate.draw(
            tier: tier,
            runSeed: i,
            month: 6,
            contractIdentity: 'eng-01:p',
          );
          expect(rate, inInclusiveRange(tier.minRate, tier.maxRate));
          expect(rate % 10000, 0);
          expect(
            PublicDemoPriceTierRate.draw(
              tier: tier,
              runSeed: i,
              month: 6,
              contractIdentity: 'eng-01:p',
            ),
            rate,
          );
        }
      }
    });
  });

  group('売上は契約単価の合計', () {
    test('the flat 60万 is gone: revenue is the sum of contract rates', () {
      expect(
        PublicDemoRevenue.monthlyRevenue(
          assignedCount: 2,
          rates: const [740000, 490000],
        ),
        1230000,
      );
      // Headcount with no priced contract bills the entry midpoint.
      expect(
        PublicDemoRevenue.monthlyRevenue(
          assignedCount: 3,
          rates: const [740000],
        ),
        740000 + 2 * PublicDemoRevenue.unpricedRatePerEngineer,
      );
      expect(PublicDemoRevenue.unpricedRatePerEngineer, 500000);
    });

    test('every assignment a real playthrough creates is priced, and the '
        'revenue booked equals the billed contracts', () {
      for (final seed in [0, 1, 42]) {
        final r = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
        );
        final assignments = r.finalAggregate.workflow.assignments;
        expect(assignments, isNotEmpty);
        for (final PublicDemoAssignment a in assignments) {
          expect(a.isPriced, isTrue, reason: 'seed $seed ${a.engineerId}');
          // 再設計 第2段階: renewals negotiated at +5万 may lift a contract
          // above its band, up to [PublicDemoAssignment.maxNegotiatedRaiseTotal].
          expect(
            a.monthlyRate,
            inInclusiveRange(
              a.priceTier!.minRate,
              a.priceTier!.maxRate +
                  PublicDemoAssignment.maxNegotiatedRaiseTotal,
            ),
          );
        }
      }
    });
  });

  group('人件費 = 給与×1.15', () {
    test('labor cost and the April baseline', () {
      expect(PublicDemoSalary.laborCostFor(300000), 345000);
      expect(
        PublicDemoSalary.baselineMonthlyExpenses,
        (750000 * 115 ~/ 100) + 80000,
      );
    });
  });

  group('創業融資', () {
    PublicDemoAggregate toMay(int seed) =>
        PublicDemoAggregate.initial(runSeed: seed).closeApril(
          monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        );

    test('only in May, only once, +300万 and the same owed', () {
      final april = PublicDemoAggregate.initial(runSeed: 1);
      expect(identical(april.takeFoundingLoan(), april), isTrue);
      final may = toMay(1);
      expect(may.state.month, 5);
      final taken = may.takeFoundingLoan();
      expect(taken.state.cash, may.state.cash + 3000000);
      expect(taken.state.foundingLoanTaken, isTrue);
      expect(taken.state.foundingLoanBalance, 3000000);
      expect(identical(taken.takeFoundingLoan(), taken), isTrue);
    });

    test('repays 10万 at every close from November; 250万 left at year end',
        () {
      var state = PublicDemoState(
        month: 10,
        cash: 5000000,
        engineerCount: 2,
        adminCount: 1,
        salesCapacity: 4,
        salesUsed: 0,
        engineersWaiting: 2,
        engineersAssigned: 0,
        foundingLoanTaken: true,
        foundingLoanBalance: 3000000,
      );
      state = state.advanceToNextOrdinaryMonth(monthlyExpenses: 0);
      expect(state.cash, 5000000, reason: 'October close repays nothing');
      for (var m = 11; m <= 14; m++) {
        state = state.advanceToNextOrdinaryMonth(monthlyExpenses: 0);
      }
      expect(state.month, 15);
      expect(state.foundingLoanBalance, 2600000);
      state = state.completeFiscalYear(monthlyExpenses: 0);
      expect(state.foundingLoanBalance, 2500000);
      expect(state.cash, 5000000 - 500000);
      expect(
        PublicDemoFoundingLoan.repaymentFor(month: 11, balance: 50000),
        50000,
      );
    });

    test('the loan survives a save round-trip; a loan-free save keeps its '
        'pre-redesign shape', () {
      const codec = PublicDemoSaveCodec();
      final taken = toMay(7).takeFoundingLoan();
      final restored = codec.decode(codec.encode(taken));
      expect(restored, isNotNull);
      expect(restored!.state.foundingLoanBalance, 3000000);
      final plain = toMay(7);
      final json = plain.state.toJson();
      expect(json.containsKey('foundingLoanTaken'), isFalse);
      expect(json.containsKey('foundingLoanBalance'), isFalse);
    });

    test('a pre-redesign save (assignments without price keys) still loads',
        () {
      const codec = PublicDemoSaveCodec();
      final may = toMay(0);
      final json = codec.toJson(may);
      final workflow =
          ((json['aggregate'] as Map)['workflow'] as Map).cast<String, dynamic>();
      final legacyAssignments = [
        for (final raw in workflow['assignments'] as List)
          (Map<String, dynamic>.from(raw as Map)
            ..remove('priceTier')
            ..remove('monthlyRate')),
      ];
      final legacy = {
        ...json,
        'aggregate': {
          ...(json['aggregate'] as Map).cast<String, dynamic>(),
          'workflow': {...workflow, 'assignments': legacyAssignments},
        },
      };
      expect(codec.fromJson(legacy), isNotNull);
    });
  });

  group('企業価値と称号', () {
    test('retention coefficient', () {
      expect(PublicDemoEnterpriseValue.retentionCoefficientFor(70), 1.0);
      expect(PublicDemoEnterpriseValue.retentionCoefficientFor(69.9), 0.85);
      expect(PublicDemoEnterpriseValue.retentionCoefficientFor(50), 0.85);
      expect(PublicDemoEnterpriseValue.retentionCoefficientFor(49.9), 0.7);
    });

    test('titles: S 1500万 / A 1200万 / B 900万 / C 600万 / D below', () {
      expect(
        [15000000, 14999999, 12000000, 9000000, 6000000, 5999999].map(
          (v) => PublicDemoCompanyTitle.forValue(v).label,
        ),
        ['S', 'A', 'A', 'B', 'C', 'D'],
      );
      expect(
        PublicDemoCompanyTitle.forValue(16000000, sThreshold: 17000000).label,
        'A',
      );
    });

    test('value = net cash + proven gross profit×coefficient − waiting − fixed cost − bonus reserve', () {
      final r = PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.conservative,
      );
      final ev = r.yearEndValue!;
      // 項目ごとに万円へ丸めてから足し引きする（2026-12-23）.
      int man(int yen) => PublicDemoEnterpriseValue.roundToMan(yen);
      expect(
        ev.netCash,
        man(ev.cash) + man(ev.pendingRevenue) - man(ev.loanBalance),
      );
      expect(
        ev.value,
        ev.netCash +
            man(
              ((ev.monthlyGrossProfit * 6 - ev.unprovenDiscount) *
                      ev.retentionCoefficient)
                  .round(),
            ) -
            ev.monthlyWaitingCost * 6 -
            (ev.monthlyIndirectCost + ev.monthlyRent) * 6 -
            ev.bonusReserve -
            ev.departureLoss,
      );
    });

    // 再設計 第3段階（2026-12-15 Owner決定）: 退職1名ごとに採用費相当を
    // 企業価値から引く。現金は減らさない。
    // 第4段階: 評判の分（評判−10 → 次の採用者の希望給与+1万円の6か月分
    // ＝6.9万円）を足して1名29.55万円。
    test('each departure costs 求人10万 + 面接1手番 (12.65万) + 評判の分 '
        '(6.9万) of value only', () {
      expect(PublicDemoEnterpriseValue.departureRecruitmentCost, 100000);
      expect(PublicDemoEnterpriseValue.turnValue, 126500);
      expect(PublicDemoEnterpriseValue.replacementCostPerDeparture, 226500);
      expect(PublicDemoReputation.departureReputationCost, 69000);
      expect(PublicDemoEnterpriseValue.departureLossPerPerson, 295500);
      final r = PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.conservative,
      );
      final state = r.finalAggregate.state;
      final workflow = r.finalAggregate.workflow;
      final none = PublicDemoEnterpriseValue.evaluate(
        state: state,
        workflow: workflow,
      );
      final two = PublicDemoEnterpriseValue.evaluate(
        state: state,
        workflow: workflow,
        departureCount: 2,
      );
      expect(none.departureLoss, 0);
      // 2名で59.1万円 → 万円の単位で59万円.
      expect(two.departureLoss, 590000);
      expect(two.value, none.value - 590000);
      expect(two.cash, none.cash);
      expect(two.netCash, none.netCash);
    });
  });
}
