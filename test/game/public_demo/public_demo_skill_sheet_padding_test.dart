import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_skill_sheet_padding.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// スキルシートの「盛り」（2026-12-17 Owner指示）と、提案〜面談の一本道.
void main() {
  PublicDemoSalesStage stageOf(PublicDemoAggregate a, String id) =>
      a.workflow.engineers.firstWhere((e) => e.id == id).stage;

  ({PublicDemoAggregate game, String projectId}) april(int seed) {
    final game = PublicDemoAggregate.initial(runSeed: seed);
    final project = game
        .projectCandidatesForMonth(4)
        .firstWhere((p) => game.proposalBlockReason('eng-01', p.id) == null);
    return (game: game, projectId: project.id);
  }

  group('盛ると上がるもの', () {
    test('盛ると面談の通りやすさが上がる（経験+1年で条件に近づく）', () {
      final (:game, :projectId) = april(4);
      final honest = game.offerFitFor('eng-01', projectId, padded: false)!;
      final padded = game.offerFitFor('eng-01', projectId, padded: true)!;
      expect(padded.padded, isTrue);
      expect(padded.clientChance, greaterThanOrEqualTo(honest.clientChance));
      expect(
        padded.partnerChance + padded.clientChance,
        greaterThan(honest.partnerChance + honest.clientChance),
      );
    });

    test('盛って受注すると、単価帯が1段（5万円）上がる', () {
      int? rateFor(bool padded) {
        for (var seed = 0; seed < 40; seed++) {
          final (:game, :projectId) = april(seed);
          final proposed = PublicDemoSalesDecisions.propose(
            game,
            engineerId: 'eng-01',
            projectId: projectId,
            padded: padded,
          ).aggregate;
          if (proposed.paddingProbedFor('eng-01', projectId)) continue;
          final result = PublicDemoSalesDecisions.attend(proposed, 'eng-01');
          if (result.outcome?.success != true) continue;
          final may =
              PublicDemoSalesDecisions.decideRateOffer(
                result.aggregate,
                'eng-01',
                negotiate: false,
              ).aggregate.closeApril(
                monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
              );
          final row = may.workflow.assignments
              .where((a) => a.engineerId == 'eng-01')
              .firstOrNull;
          if (row?.monthlyRate == null) continue;
          // 同じ seed で、盛らずに受注した場合と比べる.
          if (padded) {
            final honest = PublicDemoSalesDecisions.propose(
              game,
              engineerId: 'eng-01',
              projectId: projectId,
            ).aggregate;
            final honestResult = PublicDemoSalesDecisions.attend(
              honest,
              'eng-01',
            );
            if (honestResult.outcome?.success != true) continue;
            final honestMay =
                PublicDemoSalesDecisions.decideRateOffer(
                  honestResult.aggregate,
                  'eng-01',
                  negotiate: false,
                ).aggregate.closeApril(
                  monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
                );
            final honestRow = honestMay.workflow.assignments.firstWhere(
              (a) => a.engineerId == 'eng-01',
            );
            expect(
              row!.monthlyRate! - honestRow.monthlyRate!,
              PublicDemoSkillSheetPadding.rateBump,
              reason: 'seed $seed',
            );
          }
          return row!.monthlyRate;
        }
        return null;
      }

      expect(rateFor(true), isNotNull);
    });
  });

  group('盛ると付くリスク', () {
    test('上位会社面談で突っ込まれると、同席しても落ちる', () {
      for (var seed = 0; seed < 200; seed++) {
        final (:game, :projectId) = april(seed);
        final proposed = PublicDemoSalesDecisions.propose(
          game,
          engineerId: 'eng-01',
          projectId: projectId,
          padded: true,
        ).aggregate;
        if (!proposed.paddingProbedFor('eng-01', projectId)) continue;
        final result = PublicDemoSalesDecisions.attend(proposed, 'eng-01');
        expect(result.outcome?.success, isFalse);
        expect(result.outcome?.title, '盛った経歴を突っ込まれた');
        expect(
          stageOf(result.aggregate, 'eng-01'),
          PublicDemoSalesStage.partnerInterviewFailed,
        );
        // 落ちたら盛った記録は消える.
        expect(result.aggregate.isPaddedProposal('eng-01', projectId), isFalse);
        return;
      }
      fail('no probed seed in 0–199');
    });

    test('そのまま出した提案は突っ込まれない', () {
      for (var seed = 0; seed < 50; seed++) {
        final (:game, :projectId) = april(seed);
        final proposed = PublicDemoSalesDecisions.propose(
          game,
          engineerId: 'eng-01',
          projectId: projectId,
        ).aggregate;
        expect(proposed.isPaddedProposal('eng-01', projectId), isFalse);
        expect(proposed.paddingProbedFor('eng-01', projectId), isFalse);
      }
    });

    test('盛りっぱなしは得にならない: いつも盛る方針は、盛らない方針より'
        '平均の企業価値が低い（40シード）', () {
      var honest = 0;
      var padded = 0;
      var exposed = 0;
      final always = PublicDemoStrategyPolicy.standard.withPadding(
        PublicDemoPaddingStyle.always,
      );
      for (var seed = 0; seed < 40; seed++) {
        honest +=
            PublicDemoStrategyBot.run(
              seed,
              PublicDemoStrategyPolicy.standard,
            ).yearEndValue?.value ??
            0;
        final run = PublicDemoStrategyBot.run(seed, always);
        padded += run.yearEndValue?.value ?? 0;
        exposed += run.finalAggregate.management.events
            .where(
              (e) => e.kind == PublicDemoManagementEventKind.paddingExposed,
            )
            .length;
      }
      expect(padded, lessThan(honest));
      // 参画後にばれて契約が終わることがある.
      expect(exposed, greaterThan(0));
    });
  });

  group('一本道（同席・本人だけ・取り下げ）', () {
    test('本人だけで受けると行動を使わず、通りやすさは詰まる質問の分だけ下がる'
        '（対面面談なら社交性の分だけ上下する）', () {
      final (:game, :projectId) = april(4);
      final proposed = PublicDemoSalesDecisions.propose(
        game,
        engineerId: 'eng-01',
        projectId: projectId,
      ).aggregate;
      final fit = proposed.proposedOfferFitFor('eng-01')!;
      final alonePlan = proposed.interviewPlanFor(
        'eng-01',
        partner: true,
        attended: false,
      )!;
      expect(
        alonePlan.baseRate,
        fit.stepRate -
            alonePlan.strictness.aloneWeakPenalty *
                alonePlan.strong.where((s) => !s).length +
            // 同席判断（2026-12-21）: 担当のタイプの分.
            alonePlan.interviewerType.aloneAdjust +
            // 帰社日・面談形式（2026-12-17）: 対面なら表情が伝わる.
            alonePlan.format.aloneAdjustment(
              proposed.traitsOf('eng-01').bandOf(PublicDemoTrait.sociability),
            ),
      );
      final before = proposed.state.salesRemaining;
      final alone = PublicDemoSalesDecisions.attend(
        proposed,
        'eng-01',
        attended: false,
      );
      expect(alone.aggregate.state.salesRemaining, before);
      final attended = PublicDemoSalesDecisions.attend(proposed, 'eng-01');
      expect(attended.aggregate.state.salesRemaining, before - 1);
    });

    test('提案を取り下げると営業中に戻り、盛った記録も消える', () {
      final (:game, :projectId) = april(4);
      final proposed = PublicDemoSalesDecisions.propose(
        game,
        engineerId: 'eng-01',
        projectId: projectId,
        padded: true,
      ).aggregate;
      expect(proposed.isPaddedProposal('eng-01', projectId), isTrue);
      final withdrawn = proposed.withdrawProposal('eng-01');
      expect(stageOf(withdrawn, 'eng-01'), PublicDemoSalesStage.selling);
      expect(withdrawn.matchingProposalFor('eng-01'), isNull);
      expect(withdrawn.isPaddedProposal('eng-01', projectId), isFalse);
    });

    test('面談しなかった提案は月末に取り下げる（来月へ持ち越さない）', () {
      final (:game, :projectId) = april(4);
      final proposed = PublicDemoSalesDecisions.propose(
        game,
        engineerId: 'eng-01',
        projectId: projectId,
      ).aggregate;
      expect(stageOf(proposed, 'eng-01'), PublicDemoSalesStage.introduced);
      final may = proposed.closeApril(
        monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
      );
      expect(stageOf(may, 'eng-01'), PublicDemoSalesStage.selling);
      expect(may.matchingProposalFor('eng-01'), isNull);
    });
  });

  group('セーブ', () {
    test('盛った提案はセーブを往復しても残る', () {
      final (:game, :projectId) = april(4);
      final proposed = PublicDemoSalesDecisions.propose(
        game,
        engineerId: 'eng-01',
        projectId: projectId,
        padded: true,
      ).aggregate;
      final json = proposed.toJson();
      final restored = PublicDemoAggregate.fromJson(json);
      expect(restored.isPaddedProposal('eng-01', projectId), isTrue);
      expect(restored.toJson().toString(), json.toString());
      // 盛っていないセーブには鍵を書かない.
      expect(game.toJson().toString().contains('paddedSkillSheets'), isFalse);
    });

    test('盛った提案の面談は、型の上でも上位会社面談で行動を1使う', () {
      final (:game, :projectId) = april(4);
      final proposed = PublicDemoSalesDecisions.propose(
        game,
        engineerId: 'eng-01',
        projectId: projectId,
        padded: true,
      ).aggregate;
      final next = proposed.recordEngineerInterviewResult(
        engineerId: 'eng-01',
        type: PublicDemoInterviewType.partner,
      );
      expect(next.state.salesRemaining, proposed.state.salesRemaining - 1);
    });
  });
}
