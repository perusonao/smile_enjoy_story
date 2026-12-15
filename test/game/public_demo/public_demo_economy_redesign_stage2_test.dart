import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_candidate_archetype.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_season.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 再設計 第2段階「判断の密度」: contract terms and renewals, satisfaction →
/// departure warning → departure, the September lead / October team
/// projects, the sales rep, year-round hiring and the six named candidate
/// archetypes. The 1,000-seed balance check lives in
/// `tool/simulate_public_demo_economy_redesign.dart` and
/// docs/reports/SES_ECONOMY-REDESIGN_Stage2_Result.md.
void main() {
  group('契約期限（3か月標準、6か月安定案件を混ぜる）', () {
    test('a term is 3 or 6 months, with roughly 30% stable cases', () {
      var stable = 0;
      for (var i = 0; i < 1000; i++) {
        final term = PublicDemoContract.termFor(
          runSeed: 7,
          startMonth: 7,
          contractIdentity: 'eng-$i',
        );
        expect(term, anyOf(3, 6));
        if (term == 6) stable++;
      }
      expect(stable, inInclusiveRange(250, 350));
    });

    test('contracts ordered before July start their term in July', () {
      expect(PublicDemoContract.termStartFor(5), 7);
      expect(PublicDemoContract.termStartFor(6), 7);
      expect(PublicDemoContract.termStartFor(9), 9);
    });

    test('renewal chances rise with client relation and satisfaction, and '
        'a sales rep raises the negotiation chance', () {
      final low = PublicDemoContract.renewSameChance(
        clientRelation: 40,
        satisfaction: 40,
      );
      final high = PublicDemoContract.renewSameChance(
        clientRelation: 75,
        satisfaction: 70,
      );
      expect(high, greaterThan(low));
      final withoutRep = PublicDemoContract.negotiateChance(
        clientRelation: 65,
        satisfaction: 60,
        salesRepBonus: 0,
      );
      final withRep = PublicDemoContract.negotiateChance(
        clientRelation: 65,
        satisfaction: 60,
        salesRepBonus: PublicDemoSalesRep.negotiationBonus,
      );
      expect(withRep, greaterThan(withoutRep));
    });

    test('in real playthroughs contracts end and are renewed during the '
        'year, instead of every order running to the year end', () {
      var renewals = 0;
      var endedRows = 0;
      for (var seed = 0; seed < 20; seed++) {
        final r = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
        );
        final management = r.finalAggregate.state.management;
        renewals += management.events
            .where((e) => e.kind == PublicDemoManagementEventKind.renewal)
            .length;
        endedRows += r.finalAggregate.workflow.assignments
            .where((a) => a.renewalCount > 0)
            .length;
      }
      expect(renewals, greaterThan(20));
      expect(endedRows, greaterThan(0));
    });
  });

  group('満足度→退職予兆→退職', () {
    test('the Owner rules: warning, 2 months grace, at most 1 departure in '
        'year 1, founders included', () {
      expect(PublicDemoSatisfaction.graceMonths, 2);
      expect(PublicDemoSatisfaction.maxDeparturesPerYear, 1);
      expect(PublicDemoSatisfaction.isFounder('eng-01'), isTrue);
      expect(PublicDemoSatisfaction.isFounder('eng-02'), isTrue);
      expect(
        PublicDemoSatisfaction.departureThreshold,
        greaterThan(PublicDemoSatisfaction.warningThreshold),
      );
    });

    test('a 1on1 is the president\'s own time: it uses no sales 手番 and '
        'only one can be held a month', () {
      final may = PublicDemoAggregate.initial().closeApril(
        monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
      );
      final first = may.holdOneOnOne('eng-01');
      expect(first.state.salesRemaining, may.state.salesRemaining);
      expect(first.management.hadOneOnOne('eng-01', 5), isTrue);
      expect(identical(first.holdOneOnOne('eng-02'), first), isTrue);
    });

    test('a long wait hurts satisfaction more for someone with low '
        'retention', () {
      expect(
        PublicDemoSatisfaction.waitingDeltaFor(1),
        lessThan(PublicDemoSatisfaction.waitingDeltaFor(5)),
      );
    });

    test('no playthrough loses more than one person in year 1, and warnings '
        'do happen, so satisfaction is not a decoration', () {
      var warnings = 0;
      for (var seed = 0; seed < 30; seed++) {
        for (final policy in [
          PublicDemoStrategyPolicy.growthWithLoan,
          PublicDemoStrategyPolicy.poorDecisions,
        ]) {
          final management = PublicDemoStrategyBot.run(
            seed,
            policy,
          ).finalAggregate.state.management;
          expect(
            management.departures.length,
            lessThanOrEqualTo(1),
            reason: '${policy.kind.name} seed $seed',
          );
          warnings += management.events
              .where(
                (e) => e.kind == PublicDemoManagementEventKind.departureWarning,
              )
              .length;
        }
      }
      expect(warnings, greaterThan(0));
    });
  });

  group('9月リード案件／10月チーム案件', () {
    test('neither project can be proposed before its month, and the team '
        'project needs three members with a Lv4 leader', () {
      final april = PublicDemoAggregate.initial();
      expect(
        april.teamProjectBlockers(PublicDemoTeamProjectKind.lead, const [
          'eng-01',
          'eng-02',
        ]),
        contains('9月から'),
      );
      final team = april.teamProjectBlockers(
        PublicDemoTeamProjectKind.team,
        const ['eng-01', 'eng-02'],
      );
      expect(team, contains('10月から'));
      expect(team, contains('3名必要'));
      expect(team, contains('Lv4のリーダーが必要'));
    });

    test('growth playthroughs do win them — only by hiring past the two '
        'founders', () {
      var won = 0;
      for (var seed = 0; seed < 30; seed++) {
        final r = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
        );
        final wins = r.finalAggregate.state.management.wonTeamProjects;
        if (wins.contains(PublicDemoTeamProjectKind.team)) {
          expect(r.totalHires, greaterThan(0), reason: 'seed $seed');
        }
        won += wins.length;
      }
      expect(won, greaterThan(0));
    });
  });

  group('営業担当（1名上限、手番3→+2）', () {
    PublicDemoAggregate closeToMay(PublicDemoAggregate a) =>
        a.closeApril(monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses);

    test('the base is 3 手番; a hired rep joins next month and adds 2', () {
      final april = PublicDemoAggregate.initial();
      expect(april.state.salesCapacity, PublicDemoSalesRep.baseSalesCapacity);
      final hired = april.hireSalesRep();
      expect(hired.management.salesRepHiredMonth, 4);
      final may = closeToMay(hired);
      expect(
        PublicDemoSalesRep.salesCapacityFor(may.state, month: 5),
        PublicDemoSalesRep.baseSalesCapacity +
            PublicDemoSalesRep.addedSalesCapacity,
      );
    });

    test('only one rep can be hired', () {
      final once = PublicDemoAggregate.initial().hireSalesRep();
      expect(identical(once.hireSalesRep(), once), isTrue);
    });

    test('the rep is paid from the month after hiring', () {
      final hired = closeToMay(PublicDemoAggregate.initial().hireSalesRep());
      expect(hired.managementExpenseAdjustmentFor(4), 0);
      expect(
        hired.managementExpenseAdjustmentFor(5),
        PublicDemoSalesRep.monthlyLaborCost,
      );
    });

    test('hiring a rep is not a trap for a growth company: over 40 seeds '
        'Growth + founding loan with a rep hired in August ends the year '
        'worth more on average than without one', () {
      var without = 0;
      var withRep = 0;
      final repPolicy = PublicDemoStrategyPolicy.growthWithLoan.withSalesRep(
        8,
      );
      for (var seed = 0; seed < 40; seed++) {
        without +=
            PublicDemoStrategyBot.run(
              seed,
              PublicDemoStrategyPolicy.growthWithLoan,
            ).yearEndValue?.value ??
            0;
        withRep += PublicDemoStrategyBot.run(seed, repPolicy).yearEndValue
                ?.value ??
            0;
      }
      expect(withRep, greaterThan(without));
    });
  });

  group('採用通年化と季節変動・候補者アーキタイプ', () {
    test('job boards are open April–February', () {
      for (var month = 4; month <= 14; month++) {
        expect(PublicDemoRecruitmentSeason.isOpen(month), isTrue);
      }
      expect(PublicDemoRecruitmentSeason.isOpen(15), isFalse);
      expect(
        PublicDemoRecruitmentSeason.applicantCountFor(
          PublicDemoRecruitmentMedium.engineer,
          11,
        ),
        1,
      );
    });

    test('six named archetypes, each with a concrete skill sheet and '
        'interview notes', () {
      expect(PublicDemoCandidateArchetype.all, hasLength(6));
      final keys = PublicDemoCandidateArchetype.all.map((a) => a.key).toSet();
      expect(keys, hasLength(6));
      for (final archetype in PublicDemoCandidateArchetype.all) {
        expect(archetype.skillSheet, isNotEmpty, reason: archetype.key);
        expect(archetype.interviewNotes, isNotEmpty, reason: archetype.key);
        expect(
          PublicDemoCandidateArchetype.forApplicantId(archetype.applicantId),
          same(archetype),
        );
      }
    });

    test('an archetype already met never appears again, and only the '
        'engineer board brings one', () {
      for (var seed = 0; seed < 200; seed++) {
        for (var month = 4; month <= 14; month++) {
          final everyone = PublicDemoCandidateArchetype.all
              .map((a) => a.key)
              .toList();
          expect(
            PublicDemoCandidateArchetype.appearingIn(
              runSeed: seed,
              month: month,
              medium: PublicDemoRecruitmentMedium.engineer,
              alreadyMet: everyone,
            ),
            isNull,
          );
          expect(
            PublicDemoCandidateArchetype.appearingIn(
              runSeed: seed,
              month: month,
              medium: PublicDemoRecruitmentMedium.free,
              alreadyMet: const [],
            ),
            isNull,
          );
        }
      }
    });
  });

  group('セーブ互換', () {
    test('a stage-1 save without management loads as the initial state, '
        'and a fresh state writes no management key', () {
      final fresh = PublicDemoState.aprilStart();
      expect(fresh.toJson().containsKey('management'), isFalse);
      final loaded = PublicDemoState.fromJson(fresh.toJson());
      expect(loaded.management.isInitial, isTrue);
    });

    test('management state round-trips through JSON', () {
      final r = PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.growthWithLoan.withSalesRep(6),
      );
      final json = r.finalAggregate.toJson();
      final restored = PublicDemoAggregate.fromJson(json);
      expect(restored.toJson().toString(), json.toString());
      expect(restored.management.salesRepHiredMonth, 6);
    });
  });
}
