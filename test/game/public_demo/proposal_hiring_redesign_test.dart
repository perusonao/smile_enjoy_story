// 提案条件・採用条件・面談開示の再設計（Owner決定 2026-12-16）のテスト.
//
// 1. 表現: 「力」→「技術力」、不足バッジ「今の経験・技術力では、提案できる
//    案件がありません」、数値は「求める技術力60・今52」、社員・候補者カードの
//    「入社何年目・エンジニア歴何年目」.
// 2. 提案条件（案B）: 単価帯の条件は言葉で示し、届かなくても提案でき、面談の
//    成功率が大きく下がる。見込みは高／中／低＋理由（数値は出さない）.
// 3. 採用条件: 希望給与より下げて提示でき、1割まで高・2割で中・それ以下は低.
// 4. 面談結果の「何が効いたか」1行.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/models/client_interview.dart';
import 'package:smile_enjoy_story/game/engine/client_interview_engine.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment_pricing.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_offer.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_price_tier.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_proposal_condition.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// The first board (bot, growth+loan) on which [where] holds.
PublicDemoAggregate _board(bool Function(PublicDemoAggregate) where) {
  for (var seed = 0; seed < 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (aggregate) {
        if (found == null && where(aggregate)) found = aggregate;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no board');
}

/// An idle, field-ready engineer and a project they fall short of.
(PublicDemoAggregate, String, String)? _shortPair(PublicDemoAggregate game) {
  for (final engineer in PublicDemoSalesDecisions.idleEngineers(game)) {
    for (final project in game.projectCandidatesForMonth(game.state.month)) {
      final gap = game.proposalGapFor(engineer.id, project.id);
      if (gap != null && gap.levelShort > 0) {
        return (game, engineer.id, project.id);
      }
    }
  }
  return null;
}

/// Answers every question of [engineerId]'s current interview with the
/// first choice, then concludes it.
PublicDemoAggregate _sitThrough(
  PublicDemoAggregate game,
  String engineerId, {
  required bool partner,
}) {
  var current = partner
      ? game.startPartnerInterview(engineerId)
      : game.startProjectInterview(engineerId);
  final session = current.projectInterviewSessionFor(engineerId);
  if (session == null) return current;
  final questions = session.questions;
  for (var i = 0; i < questions.length; i++) {
    current = current.chooseProjectInterviewFollowUp(
      engineerId,
      i,
      ClientInterviewEngine.choices(questions[i]).first,
    );
  }
  return partner
      ? current.concludePartnerInterview(engineerId)
      : current.concludeProjectInterview(engineerId);
}

void main() {
  group('単価帯（案件の枠で決まる）', () {
    test('枠1は入門、2・3は標準、4は上位。生成していない id は null', () {
      expect(PublicDemoProjectTier.forProjectId('project-5-1'),
          PublicDemoPriceTier.entry);
      expect(PublicDemoProjectTier.forProjectId('project-5-2'),
          PublicDemoPriceTier.standard);
      expect(PublicDemoProjectTier.forProjectId('project-5-3'),
          PublicDemoPriceTier.standard);
      expect(PublicDemoProjectTier.forProjectId('project-5-4'),
          PublicDemoPriceTier.upper);
      expect(PublicDemoProjectTier.forProjectId('team-5-1'), isNull);
      expect(PublicDemoProjectTier.forProjectId(null), isNull);
    });

    test('条件は言葉で示し、数値は「技術力」で出す', () {
      expect(PublicDemoProjectTier.bandLabel(PublicDemoPriceTier.standard),
          '標準 60〜75万円');
      expect(PublicDemoProjectTier.conditionWords(PublicDemoPriceTier.entry),
          '技術力60あれば提案できる');
      expect(
          PublicDemoProjectTier.conditionWords(PublicDemoPriceTier.standard),
          '技術力70以上が条件');
      expect(PublicDemoProjectTier.conditionWords(PublicDemoPriceTier.upper),
          contains('同じ客先に仲間がいるか社員5名以上'));
    });
  });

  group('提案条件（案B）', () {
    final game = _board((g) => _shortPair(g) != null);
    final (_, engineerId, projectId) = _shortPair(game)!;
    final gap = game.proposalGapFor(engineerId, projectId)!;
    final project = PublicDemoSalesDecisions.projectById(game, projectId)!;

    test('条件に届かない分だけ面談の成功率が下がる（Lv1つにつき30）', () {
      final penalty = PublicDemoProposalCondition.penaltyFor(gap);
      expect(
        penalty,
        gap.levelShort * PublicDemoProposalCondition.penaltyPerLevelShort +
            (gap.needsCoworkerOrHeadcount
                ? PublicDemoProposalCondition.headcountPenalty
                : 0),
      );
      expect(penalty, greaterThanOrEqualTo(30));
      final runtime = game.state.runtimeForOrNull(engineerId)!;
      final base = PublicDemoProposalCondition.estimatedRate(
        runtime: runtime,
        project: project.project,
        penalty: 0,
      );
      final cut = PublicDemoProposalCondition.estimatedRate(
        runtime: runtime,
        project: project.project,
        penalty: penalty,
      );
      expect(cut, lessThan(base));
    });

    test('数値は案件側の条件の形「求める技術力X・今Y」', () {
      expect(gap.capabilityLine,
          '求める技術力${gap.requiredCapability}・今${gap.capability}');
      expect(gap.meetsConditions, isFalse);
    });

    test('条件に届かなくても提案でき、見込みは高中低＋理由（数値なし）', () {
      final next = PublicDemoSalesDecisions.apply(
        game,
        PublicDemoSalesDecisions.projectDecision(game, projectId),
        'propose:$engineerId',
      ).aggregate;
      expect(next.matchingProposalFor(engineerId)?.projectId, projectId);

      final outlook =
          PublicDemoSalesDecisions.proposalOutlook(game, engineerId, project)!;
      expect(outlook.reason, contains('求める技術力'));
      expect(outlook.reason, contains('厳しい'));
      expect(outlook.reason, isNot(contains('%')));
      expect(outlook.reason, isNot(contains('点')));

      final spec = PublicDemoSalesDecisions.specFor(
        game,
        PublicDemoSalesDecisions.projectDecision(game, projectId),
      )!;
      expect(spec.situation, contains(gap.tier.label));
      expect(spec.situation, contains('届かなくても出せる'));
      for (final option in spec.options.where((o) => o.chance != null)) {
        expect(option.chanceReason, startsWith('面談の見込み：'));
        expect(option.chanceNote ?? '', isNot(contains('点')));
      }
    });

    test('上位会社面談は条件不足の分だけ厳しく、結果に「効いたこと」が出る', () {
      final proposed = PublicDemoSalesDecisions.apply(
        game,
        PublicDemoSalesDecisions.projectDecision(game, projectId),
        'propose:$engineerId',
      ).aggregate;
      final done = _sitThrough(proposed, engineerId, partner: true);
      final line = done.projectInterviewFactorLineFor(engineerId);
      expect(line, isNotNull);
      expect(line, startsWith('効いたこと：'));
      final session = done.projectInterviewSessionFor(engineerId)!;
      if (session.result != ClientInterviewResult.passed) {
        // 落ちたときは、条件の不足（技術力の差）を名指しする.
        expect(line, contains('技術力の差'));
      }
    });

    test('一番合う案件は、条件を満たす案件を先に選ぶ', () {
      final best = PublicDemoSalesDecisions.bestProjectFor(game, engineerId);
      final anyMeets = game
          .projectCandidatesForMonth(game.state.month)
          .any((c) =>
              game.proposalGapFor(engineerId, c.id)?.meetsConditions ?? false);
      if (anyMeets) {
        expect(game.proposalGapFor(engineerId, best!.id)!.meetsConditions,
            isTrue);
      }
    });
  });

  group('受注した単価は案件の単価帯以上', () {
    test('案件経由の契約は、その案件の帯か本人の届く帯の高い方で値付けする', () {
      // 案件経由で受注した人を探す（上位会社面談・客先面談を通す）.
      for (var seed = 0; seed < 40; seed++) {
        PublicDemoAggregate? ordered;
        String? engineerId;
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          onMonthStart: (game) {
            if (ordered != null || game.state.month < 5) return;
            for (final engineer in PublicDemoSalesDecisions.idleEngineers(game)) {
              for (final project
                  in game.projectCandidatesForMonth(game.state.month)) {
                var current = PublicDemoSalesDecisions.apply(
                  game,
                  PublicDemoSalesDecisions.projectDecision(game, project.id),
                  'propose:${engineer.id}',
                ).aggregate;
                current = _sitThrough(current, engineer.id, partner: true);
                current = _sitThrough(current, engineer.id, partner: false);
                final result = PublicDemoSalesDecisions.completeOrder(
                  current,
                  engineer.id,
                );
                if (result.outcome?.success ?? false) {
                  ordered = result.aggregate;
                  engineerId = engineer.id;
                  return;
                }
              }
            }
          },
        );
        if (ordered == null) continue;
        final priced = PublicDemoAssignmentPricing.priceUnpriced(
          state: ordered!.state,
          workflow: ordered!.workflow,
        );
        final assignment =
            priced.assignments.firstWhere((a) => a.engineerId == engineerId);
        final tier = PublicDemoProjectTier.forProjectId(assignment.projectId);
        expect(tier, isNotNull);
        final priceTier = assignment.priceTier!;
        expect(priceTier.index, greaterThanOrEqualTo(tier!.index));
        expect(assignment.monthlyRate,
            inInclusiveRange(priceTier.minRate, priceTier.maxRate + 100000));
        return;
      }
      fail('案件経由で受注する盤面が見つからない');
    });
  });

  group('採用条件（希望給与より下げて提示）', () {
    test('1割まで高、2割で中、それ以下は低。1万円単位で切り上げ', () {
      expect(PublicDemoHiringOffer.discounted(360000, 10), 330000);
      expect(PublicDemoHiringOffer.discounted(360000, 20), 290000);
      expect(
        PublicDemoHiringOffer.chanceFor(requested: 360000, offered: 360000),
        PublicDemoHiringChance.certain,
      );
      expect(
        PublicDemoHiringOffer.chanceFor(requested: 360000, offered: 330000),
        PublicDemoHiringChance.high,
      );
      expect(
        PublicDemoHiringOffer.chanceFor(requested: 360000, offered: 290000),
        PublicDemoHiringChance.medium,
      );
      expect(
        PublicDemoHiringOffer.chanceFor(requested: 360000, offered: 280000),
        PublicDemoHiringChance.low,
      );
      for (final chance in PublicDemoHiringChance.values) {
        expect(PublicDemoHiringOffer.reasonFor(chance), isNotEmpty);
      }
    });

    final game = _board(
      (g) => PublicDemoDecisions.of(g)
          .any((d) => d.kind == PublicDemoDecisionKind.hireDecision),
    );
    final decision = PublicDemoDecisions.of(game)
        .firstWhere((d) => d.kind == PublicDemoDecisionKind.hireDecision);
    final applicantId = decision.applicantId!;
    final applicant =
        game.workflow.applicants.firstWhere((a) => a.id == applicantId);

    test('採用シートに1割下げ・2割下げが高・中と理由1行で並ぶ', () {
      final spec = PublicDemoSalesDecisions.specFor(game, decision)!;
      expect(spec.options.map((o) => o.id),
          ['hire', 'offer:10', 'offer:20', 'decline']);
      final ten = spec.options.firstWhere((o) => o.id == 'offer:10');
      final twenty = spec.options.firstWhere((o) => o.id == 'offer:20');
      expect(ten.chance, PublicDemoChance.high);
      expect(twenty.chance, PublicDemoChance.medium);
      expect(ten.chanceReason, isNotEmpty);
      expect(ten.chanceReason, isNot(contains('%')));
    });

    test('同じ提示は何度選んでも同じ結果（抽選はシード固定）', () {
      final offered = PublicDemoHiringOffer.discounted(
        applicant.requestedMonthlySalary,
        20,
      );
      final a = PublicDemoHiringOffer.decide(
        runSeed: game.state.runSeed,
        month: game.state.month,
        applicant: applicant,
        offered: offered,
      );
      final b = PublicDemoHiringOffer.decide(
        runSeed: game.state.runSeed,
        month: game.state.month,
        applicant: applicant,
        offered: offered,
      );
      expect(a.accepted, b.accepted);
      expect(a.offeredMonthlySalary, offered);
      // 下げた提示はやる気と信頼が下がる（既存の評価のまま）.
      expect(a.motivationDelta, lessThan(0));
    });

    test('受けたら下げた月給で採用、断られたらこの人は採れない', () {
      final result = PublicDemoSalesDecisions.apply(game, decision, 'offer:10');
      final after = result.aggregate.workflow.applicants
          .firstWhere((a) => a.id == applicantId);
      final outcome = result.outcome!;
      if (outcome.success) {
        expect(after.stage, PublicDemoApplicantStage.offerAccepted);
        expect(after.acceptedMonthlySalary,
            PublicDemoHiringOffer.discounted(applicant.requestedMonthlySalary, 10));
      } else {
        expect(after.stage, PublicDemoApplicantStage.offerDeclined);
        expect(outcome.line, startsWith('効いたこと：'));
      }
    });

    test('多数の候補者で、1割下げは2割下げより受けてもらいやすい', () {
      var ten = 0;
      var twenty = 0;
      for (var seed = 0; seed < 400; seed++) {
        final offered10 = PublicDemoHiringOffer.discounted(
            applicant.requestedMonthlySalary, 10);
        final offered20 = PublicDemoHiringOffer.discounted(
            applicant.requestedMonthlySalary, 20);
        if (PublicDemoHiringOffer.decide(
          runSeed: seed,
          month: 5,
          applicant: applicant,
          offered: offered10,
        ).accepted) {
          ten++;
        }
        if (PublicDemoHiringOffer.decide(
          runSeed: seed,
          month: 5,
          applicant: applicant,
          offered: offered20,
        ).accepted) {
          twenty++;
        }
      }
      expect(ten, greaterThan(twenty));
      expect(ten, greaterThan(400 * 0.7));
      expect(twenty, inInclusiveRange(400 * 0.4, 400 * 0.7));
    });
  });

  group('表現（技術力・経験年数）', () {
    test('技術力60に届かない人のバッジ', () {
      expect(PublicDemoSalesDecisions.noProjectLine,
          '今の経験・技術力では、提案できる案件がありません');
    });

    test('経験年数の表示', () {
      expect(PublicDemoExperienceLabel.engineerYears(0), 'エンジニア歴なし（未経験）');
      expect(PublicDemoExperienceLabel.engineerYears(11), 'エンジニア歴1年目');
      expect(PublicDemoExperienceLabel.engineerYears(36), 'エンジニア歴4年目');
      expect(
        PublicDemoExperienceLabel.employee(joinYear: 1, experienceMonths: 24),
        '入社1年目・エンジニア歴3年目',
      );
      final game = PublicDemoAggregate.initial(runSeed: 7);
      final cards = PublicDemoEmployeeCardData.ofAll(game);
      expect(cards, isNotEmpty);
      for (final card in cards) {
        expect(card.experience, startsWith('入社1年目・'));
      }
    });
  });

  group('今月のミッション（Owner決定 2026-12-16）', () {
    test('見出しは「今月のミッション」、中身は目標の言い方', () {
      expect(PublicDemoMission.label, '今月のミッション');
      final game = PublicDemoAggregate.initial(runSeed: 7);
      final place = PublicDemoDecisions.of(game)
          .firstWhere((d) => d.kind == PublicDemoDecisionKind.placeIdle);
      expect(place.title, startsWith('待機中の'));
      final mission = PublicDemoMission.titleFor(game, place);
      expect(mission, endsWith('を案件に入れる'));
      expect(mission, isNot(startsWith('待機中の')));
      expect(PublicDemoNextActionData.of(game, place).title, mission);
    });

    test('問いの形の判断は「〜かを決める」になる', () {
      final game = PublicDemoAggregate.initial(runSeed: 7);
      const decision = PublicDemoPendingDecision(
        id: 'recruit',
        kind: PublicDemoDecisionKind.recruit,
        title: '求人を出すか',
        detail: '',
        costLabel: 'なし',
        importance: 50,
      );
      expect(PublicDemoMission.titleFor(game, decision), '求人を出すかを決める');
    });
  });
}
