import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/models/programming_language.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_judgement.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_skill_sheet_padding.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

/// 面談ミニゲーム（2026-12-17 Owner指示）.
void main() {
  const support = PublicDemoInterviewMove.support;
  const adjust = PublicDemoInterviewMove.adjust;
  const leave = PublicDemoInterviewMove.leave;

  PublicDemoSalesStage stageOf(PublicDemoAggregate a, String id) =>
      a.workflow.engineers.firstWhere((e) => e.id == id).stage;

  /// 4月、佐藤 健を出せる案件に（盛らずに）提案したところ.
  ({PublicDemoAggregate game, String projectId}) proposed(int seed) {
    final start = PublicDemoAggregate.initial(runSeed: seed);
    final project = start
        .projectCandidatesForMonth(4)
        .firstWhere((p) => start.proposalBlockReason('eng-01', p.id) == null);
    final game = PublicDemoSalesDecisions.propose(
      start,
      engineerId: 'eng-01',
      projectId: project.id,
    ).aggregate;
    return (game: game, projectId: project.id);
  }

  const allMoves = PublicDemoInterviewMove.values;
  final combos = [
    for (final a in allMoves)
      for (final b in allMoves)
        for (final c in allMoves) [a, b, c],
  ];

  group('3問の流れ', () {
    test('上位会社面談は経歴・人柄、客先面談は現場寄りの質問を3問', () {
      final (:game, projectId: _) = proposed(3);
      final partner = game.interviewPlanFor('eng-01', partner: true)!;
      final client = game.interviewPlanFor('eng-01', partner: false)!;
      expect(partner.questions, hasLength(3));
      expect(client.questions, hasLength(3));
      const partnerIds = {'career', 'team', 'learn', 'pitch', 'term'};
      const clientIds = {'trouble', 'review', 'infra', 'deadline', 'standup'};
      expect(
        partner.questions.map((q) => q.id).toSet(),
        everyElement(isIn(partnerIds)),
      );
      expect(
        client.questions.map((q) => q.id).toSet(),
        everyElement(isIn(clientIds)),
      );
      expect(partner.interviewerLabel, '上位会社の担当');
      expect(client.interviewerLabel, '客先の現場リーダー');
      expect(client.attended, isFalse, reason: '客先面談は同席できない');
    });

    test('1問ごとに質問→振る舞い→社員の答え→担当の一言が出る', () {
      final (:game, projectId: _) = proposed(5);
      final plan = game.interviewPlanFor('eng-01', partner: true)!;
      final run = plan.play([support]);
      expect(run.turns, hasLength(1));
      expect(run.passed, isNull, reason: '3問目まで合否は出ない');
      final turn = run.turns.single;
      expect(turn.presidentLine, isNotNull);
      expect(turn.answer, isNotEmpty);
      expect(turn.reaction, isNotEmpty);
      expect(plan.play([support, leave, leave]).passed, isNotNull);
    });

    test('詰まった答えに担当が喜ぶことはなく、よい答えにがっかりすることもない', () {
      for (var seed = 0; seed < 60; seed++) {
        final (:game, projectId: _) = proposed(seed);
        for (final attended in [true, false]) {
          final plan = game.interviewPlanFor(
            'eng-01',
            partner: true,
            attended: attended,
          )!;
          for (final moves in attended ? combos : [plan.autoMoves]) {
            for (final turn in plan.play(moves).turns) {
              final bad =
                  turn.answer == turn.question.weakAnswer ||
                  turn.answer.startsWith('はい…社長');
              if (bad) {
                expect(turn.mood, isNot(PublicDemoInterviewMood.pleased));
              }
            }
          }
        }
      }
    });

    test('最終の手応えが合否ライン以上なら合格、未満なら見送り', () {
      for (var seed = 0; seed < 60; seed++) {
        final (:game, projectId: _) = proposed(seed);
        final plan = game.interviewPlanFor('eng-01', partner: true)!;
        for (final moves in combos) {
          final run = plan.play(moves);
          expect(
            run.gauge >= PublicDemoInterviewPlan.passLine,
            run.passed,
            reason: 'seed $seed $moves gauge ${run.gauge}',
          );
          expect(run.turns.last.gaugeAfter, run.answerGauge);
          expect(run.gauge, run.answerGauge + run.outlookDelta);
        }
      }
    });

    test('よい振る舞いなら、これまでの見込み（面談の形式の分を足す）と同じ確率で通る', () {
      for (var seed = 0; seed < 80; seed++) {
        final (:game, :projectId) = proposed(seed);
        final plan = game.interviewPlanFor('eng-01', partner: true)!;
        final fit = game.offerFitFor('eng-01', projectId)!;
        final old = PublicDemoClientBook.rollStep(
          runSeed: seed,
          month: 4,
          engineerId: 'eng-01',
          projectId: projectId,
          step: 'partner',
          // 帰社日（2026-12-17）: 補足1回ごとに、形式の分だけ動く.
          // 同席判断（2026-12-21）: 担当のタイプ・案件の厳しさの分も足す.
          rate:
              fit.stepRate +
              plan.interviewerType.attendAdjust +
              plan.strictness.attendAdjust -
              // 本人重視型（2026-12-24）: 同席しても詰まる質問は補えない.
              (plan.interviewerType.refusesSupport && !plan.prefersAlone
                  ? plan.strictness.aloneWeakPenalty *
                        plan.strong.where((s) => !s).length
                  : 0) +
              (plan.format.supportEffect +
                      plan.interviewerType.supportExtra +
                      plan.strictness.supportBonus) *
                  plan.bestMoves.where((m) => m == support).length,
        );
        final weak = plan.strong.where((s) => !s).length;
        if (weak == 3) continue; // 3問とも詰まると、どう振る舞っても少し下がる
        expect(plan.play(plan.bestMoves).passed, old, reason: 'seed $seed');
      }
    });
  });

  group('同席は必ず有利にはならない', () {
    test('答えられる質問に補足すると下がり、補足しすぎはさらに下がる', () {
      for (var seed = 0; seed < 40; seed++) {
        final (:game, projectId: _) = proposed(seed);
        final plan = game.interviewPlanFor('eng-01', partner: true)!;
        final best = plan.play(plan.bestMoves).effectiveRate;
        final allSupport = plan.play([support, support, support]);
        expect(allSupport.effectiveRate, lessThan(best), reason: 'seed $seed');
        expect(
          allSupport.turns
              .skip(1)
              .every((t) => t.mood == PublicDemoInterviewMood.doubtful),
          isTrue,
          reason: '2回目からの補足は「ご本人に伺っています」',
        );
      }
    });

    test('詰まる質問を本人に任せきると下がる', () {
      for (var seed = 0; seed < 40; seed++) {
        final (:game, projectId: _) = proposed(seed);
        final plan = game.interviewPlanFor('eng-01', partner: true)!;
        if (plan.strong.every((s) => s)) continue;
        expect(
          plan.play([leave, leave, leave]).effectiveRate,
          lessThan(plan.play(plan.bestMoves).effectiveRate),
        );
      }
    });

    test('期待値の調整は1回まで。2回目からは単価が1段下がる', () {
      final (:game, projectId: _) = proposed(7);
      final plan = game.interviewPlanFor('eng-01', partner: true)!;
      expect(plan.play([adjust, leave, leave]).rateLowered, isFalse);
      expect(plan.play([adjust, adjust, leave]).rateLowered, isTrue);
    });

    test('期待値を下げすぎて受注すると、契約の単価が5万円下がる', () {
      for (var seed = 0; seed < 80; seed++) {
        final (:game, :projectId) = proposed(seed);
        final plan = game.interviewPlanFor('eng-01', partner: true)!;
        final lowered = PublicDemoSalesDecisions.attend(
          game,
          'eng-01',
          moves: [adjust, adjust, adjust],
        );
        final normal = PublicDemoSalesDecisions.attend(
          game,
          'eng-01',
          moves: plan.bestMoves,
        );
        if (lowered.outcome?.success != true ||
            normal.outcome?.success != true) {
          continue;
        }
        expect(
          lowered.aggregate.clientBook.isRateLowered('eng-01', projectId),
          isTrue,
        );
        int rateOf(PublicDemoAggregate a) =>
            PublicDemoSalesDecisions.decideRateOffer(
                  a,
                  'eng-01',
                  negotiate: false,
                ).aggregate
                .closeApril(
                  monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
                )
                .workflow
                .assignments
                .firstWhere((r) => r.engineerId == 'eng-01')
                .monthlyRate!;
        expect(
          rateOf(normal.aggregate) - rateOf(lowered.aggregate),
          PublicDemoSkillSheetPadding.rateBump,
        );
        return;
      }
      fail('期待値を下げて受注する seed が見つからない');
    });

    test('本人だけで受ける方が向いている人は、同席しない方が伸びる', () {
      final (:game, :projectId) = proposed(2);
      final fit = game.offerFitFor('eng-01', projectId)!;
      const talker = PublicDemoEmployeeTraits(
        bands: {
          PublicDemoTrait.sociability: PublicDemoTraitBand.high,
          PublicDemoTrait.proposal: PublicDemoTraitBand.high,
          PublicDemoTrait.negotiation: PublicDemoTraitBand.medium,
        },
      );
      PublicDemoInterviewPlan build(
        PublicDemoEmployeeTraits traits,
        bool attended,
      ) => PublicDemoInterviewPlan.build(
        runSeed: 2,
        month: 4,
        engineerId: 'eng-01',
        engineerName: '佐藤 健',
        projectId: projectId,
        fit: fit,
        traits: traits,
        partner: true,
        attended: attended,
        probed: false,
        format: PublicDemoInterviewFormat.online,
      );
      final withPresident = build(talker, true);
      final alone = build(talker, false);
      expect(withPresident.prefersAlone, isTrue);
      expect(alone.baseRate, greaterThan(withPresident.baseRate));
      expect(
        alone.play(alone.autoMoves).effectiveRate,
        greaterThan(withPresident.play(withPresident.bestMoves).effectiveRate),
      );
      // ふつうの人（佐藤 健）は、詰まる質問がある分だけ同席した方が通りやすい.
      final sato = build(PublicDemoEmployeeTraits.sato, true);
      final satoAlone = build(PublicDemoEmployeeTraits.sato, false);
      expect(sato.prefersAlone, isFalse);
      expect(
        sato.baseRate - satoAlone.baseRate,
        // 本人重視型は、同席していても詰まる質問の分が下がる（2026-12-24）.
        (sato.interviewerType.refusesSupport
                ? 0
                : sato.strictness.aloneWeakPenalty *
                      satoAlone.strong.where((s) => !s).length) +
            sato.interviewerType.attendAdjust +
            sato.strictness.attendAdjust -
            sato.interviewerType.aloneAdjust,
      );
    });

    test('本人だけで受けても一律には下がらない（詰まる質問の数だけ下がる）', () {
      var noWeak = 0;
      for (var seed = 0; seed < 200; seed++) {
        final (:game, projectId: _) = proposed(seed);
        final fit = game.proposedOfferFitFor('eng-01')!;
        final alone = game.interviewPlanFor(
          'eng-01',
          partner: true,
          attended: false,
        )!;
        final attended = game.interviewPlanFor('eng-01', partner: true)!;
        expect(alone.prefersAlone, isFalse);
        final weak = alone.strong.where((s) => !s).length;
        // 同じ質問が出て、下がるのは詰まる質問の分だけ.
        expect(alone.strong, attended.strong);
        expect(
          alone.baseRate,
          (fit.stepRate -
                  alone.strictness.aloneWeakPenalty * weak +
                  alone.interviewerType.aloneAdjust +
                  // 対面なら、社交性の高い佐藤 健は表情が伝わって上がる.
                  alone.format.aloneAdjustment(PublicDemoTraitBand.high))
              .clamp(1, 99),
        );
        if (weak == 0) {
          noWeak++;
          // 詰まる質問がなければ、同席しても本人だけでも通りやすさは同じ
          // （同席は行動を使うだけ）。対面なら本人の表情の分だけ違う.
          expect(
            alone.play(alone.autoMoves).effectiveRate,
            attended.play(attended.bestMoves).effectiveRate +
                alone.format.aloneAdjustment(PublicDemoTraitBand.high) +
                // 同席判断（2026-12-21）: 担当のタイプ・案件の厳しさの分.
                alone.interviewerType.aloneAdjust -
                attended.interviewerType.attendAdjust -
                attended.strictness.attendAdjust,
          );
        }
      }
      expect(noWeak, greaterThan(0));
    });

    test('客先面談は、上位会社面談に同席したかどうかで変わらない', () {
      for (var seed = 0; seed < 200; seed++) {
        final (:game, projectId: _) = proposed(seed);
        final fit = game.proposedOfferFitFor('eng-01')!;
        final clientPlan = game.interviewPlanFor('eng-01', partner: false)!;
        final clientPlanAlone = game.interviewPlanFor(
          'eng-01',
          partner: false,
          attended: false,
        )!;
        expect(clientPlan.baseRate, fit.clientStepRate);
        expect(clientPlanAlone.baseRate, clientPlan.baseRate);
        expect(clientPlanAlone.roll, clientPlan.roll);
        expect(clientPlan.attended, isFalse);
      }
    });

    test('同席しないと、結果に「同席していれば補足できた場面」が出る', () {
      for (var seed = 0; seed < 40; seed++) {
        final (:game, projectId: _) = proposed(seed);
        final alone = game.interviewPlanFor(
          'eng-01',
          partner: true,
          attended: false,
        )!;
        final run = alone.play(alone.autoMoves);
        final firstWeak = alone.strong.indexOf(false);
        expect(
          run.missedSupport,
          // 本人重視型の相手は補足を嫌がる。同席を勧めた面談でだけ「同席して
          // いれば」と言う（本人だけ向き・どちらでもでは言わない. 2026-12-23）.
          firstWeak < 0 ||
                  alone.interviewerType == PublicDemoInterviewerType.handsOn ||
                  alone.advice.fit != PublicDemoAttendFit.attend
              ? isNull
              : same(alone.questions[firstWeak]),
        );
        final attended = game.interviewPlanFor('eng-01', partner: true)!;
        expect(attended.play(attended.bestMoves).missedSupport, isNull);
      }
    });

    test('面談の勧めは判定と同じ計算: 傾き＝同席の最善の合格率−本人だけの合格率、'
        '勧めた理由1行と結果の理由1行が一致する（2026-12-22）', () {
      const sociable = PublicDemoEmployeeTraits(
        bands: {
          PublicDemoTrait.sociability: PublicDemoTraitBand.high,
          PublicDemoTrait.proposal: PublicDemoTraitBand.high,
        },
      );
      const quiet = PublicDemoEmployeeTraits(
        bands: {
          PublicDemoTrait.sociability: PublicDemoTraitBand.low,
          PublicDemoTrait.techDev: PublicDemoTraitBand.low,
        },
      );
      final fits = <PublicDemoAttendFit>{};
      final handsOnFits = <PublicDemoAttendFit>{};
      var count = 0;
      for (final clientId in PublicDemoClientBook.clientOrder) {
        for (final kind in [
          PublicDemoOfferKind.firstStrict,
          PublicDemoOfferKind.firstEasy,
          PublicDemoOfferKind.trustedPremium,
        ]) {
          for (final chance in [30, 55, 80, 100]) {
            for (final traits in [
              PublicDemoEmployeeTraits.sato,
              sociable,
              quiet,
            ]) {
              for (final format in PublicDemoInterviewFormat.values) {
                for (var seed = 0; seed < 4; seed++) {
                  final projectId = PublicDemoClientBook.idFor(
                    4,
                    clientId,
                    kind,
                  );
                  PublicDemoInterviewPlan build(bool attended) =>
                      PublicDemoInterviewPlan.build(
                        runSeed: seed,
                        month: 4,
                        engineerId: 'eng-01',
                        engineerName: '佐藤 健',
                        projectId: projectId,
                        fit: PublicDemoOfferFit(
                          language: ProgrammingLanguage.java,
                          relevantMonths: 36,
                          holdsLanguage: true,
                          requiredYears: 3,
                          chance: chance,
                        ),
                        traits: traits,
                        partner: true,
                        attended: attended,
                        probed: false,
                        format: format,
                      );
                  final attended = build(true);
                  final alone = build(false);
                  final tilt =
                      attended.play(attended.bestMoves).effectiveRate -
                      alone.play(alone.autoMoves).effectiveRate;
                  final reason = '$clientId $kind $chance $format seed $seed';
                  final advice = attended.advice;
                  // 同席でも本人だけでも、同じ勧め・同じ理由が出る.
                  expect(advice.tilt, tilt, reason: reason);
                  expect(alone.advice.tilt, tilt, reason: reason);
                  expect(alone.advice.headline, advice.headline);
                  // 勧めの向きは、実際の合格率の差と同じ向き.
                  switch (advice.fit) {
                    case PublicDemoAttendFit.attend:
                      expect(tilt, greaterThanOrEqualTo(3), reason: reason);
                    case PublicDemoAttendFit.alone:
                      expect(tilt, lessThanOrEqualTo(-3), reason: reason);
                    case PublicDemoAttendFit.either:
                      expect(tilt.abs(), lessThan(3), reason: reason);
                  }
                  // 結果の理由は、合否を決めた進行と同じ向き. 勧めの1行が
                  // 理由に出るときは、同席シートの見出しと同じ文.
                  for (final run in [
                    attended.play(attended.bestMoves),
                    alone.play(alone.autoMoves),
                  ]) {
                    expect(run.reasonFactors, isNotEmpty, reason: reason);
                    for (final f in run.reasonFactors) {
                      expect(f.good, run.passed, reason: reason);
                      if (f.text.contains('向き：')) {
                        expect(f.text, advice.headline, reason: reason);
                      }
                    }
                  }
                  // 勧めた側のほうが、実際に合格率が高い（逆にならない）.
                  if (advice.fit == PublicDemoAttendFit.alone) {
                    expect(
                      alone.play(alone.autoMoves).effectiveRate,
                      greaterThan(
                        attended.play(attended.bestMoves).effectiveRate,
                      ),
                      reason: reason,
                    );
                  }
                  fits.add(advice.fit);
                  if (advice.type == PublicDemoInterviewerType.handsOn) {
                    handsOnFits.add(advice.fit);
                  }
                  count++;
                }
              }
            }
          }
        }
      }
      expect(count, greaterThan(1000));
      expect(fits, containsAll(PublicDemoAttendFit.values));
      expect(handsOnFits, isNotEmpty);
    });

    test('ひよりの助言・カードの勧め・結果の理由は、同じ判定の同じ1行から作る'
        '（Duet 2026-12-23: どちらでも向きで「同席しましょう」と「本人だけで十分」が'
        '並んだ）', () {
      final fits = <PublicDemoAttendFit>{};
      for (var seed = 0; seed < 60; seed++) {
        final (:game, projectId: _) = proposed(seed);
        final decision = PublicDemoDecisions.of(
          game,
        ).where((d) => d.kind == PublicDemoDecisionKind.attendInterview);
        if (decision.isEmpty) continue;
        final spec = PublicDemoDecisions.specFor(game, decision.first);
        final attended = game.interviewPlanFor('eng-01', partner: true)!;
        final alone = game.interviewPlanFor(
          'eng-01',
          partner: true,
          attended: false,
        )!;
        final advice = attended.advice;
        fits.add(advice.fit);
        // 同席・本人だけのどちらの面談でも、同じ勧め・同じ理由行になる.
        expect(alone.advice.headline, advice.headline, reason: 'seed $seed');
        // ひよりの助言は、勧めた理由1行（相手・案件＋見出し）そのもの.
        expect(
          spec.hiyoriOpinion,
          contains(advice.headline),
          reason: 'seed $seed',
        );
        // どちらでもの面談で、「同席しましょう」とも「本人だけで十分」とも
        // 言わない。向きと逆の勧めの文が、助言にもカードにも出ない.
        if (advice.fit != PublicDemoAttendFit.attend) {
          expect(spec.hiyoriOpinion, isNot(contains('同席しましょう')));
          expect(
            alone.play(alone.autoMoves).missedSupport,
            isNull,
            reason: '同席向きでない面談に「同席していれば補足できた」は出さない',
          );
        }
        final cardLines = [
          for (final o in spec.options) ...[o.merit, o.demerit],
        ].whereType<String>().join('/');
        expect(cardLines, isNot(contains('本人だけで十分')));
      }
      expect(fits, isNotEmpty);
    });

    test('同席は行動1、本人だけなら行動を使わない', () {
      final (:game, projectId: _) = proposed(1);
      final before = game.state.salesRemaining;
      final withPresident = PublicDemoSalesDecisions.attend(game, 'eng-01');
      final alone = PublicDemoSalesDecisions.attend(
        game,
        'eng-01',
        attended: false,
      );
      expect(withPresident.aggregate.state.salesRemaining, before - 1);
      expect(alone.aggregate.state.salesRemaining, before);
    });
  });

  test('画面で先に組み立てた客先面談の結果は、実際の合否と同じ', () {
    for (var seed = 0; seed < 120; seed++) {
      final (:game, projectId: _) = proposed(seed);
      for (final attended in [true, false]) {
        final partner = game.interviewPlanFor(
          'eng-01',
          partner: true,
          attended: attended,
        )!;
        final moves = partner.bestMoves;
        final result = PublicDemoSalesDecisions.attend(
          game,
          'eng-01',
          attended: attended,
          moves: moves,
        );
        final partnerPassed = partner.play(moves).passed!;
        // 客先の結果は上位面談の手応えに左右される（2026-12-19）ので、客先の
        // 計画は上位面談のあとの状態から組み立てる.
        var expected = partnerPassed;
        if (partnerPassed) {
          final afterPartner = PublicDemoSalesDecisions.attendPartner(
            game,
            'eng-01',
            attended: attended,
            moves: moves,
          ).aggregate;
          final client = afterPartner.interviewPlanFor(
            'eng-01',
            partner: false,
          )!;
          expected = client.play(client.autoMoves).passed!;
        }
        expect(result.outcome?.success, expected, reason: 'seed $seed');
        if (!partnerPassed) {
          expect(
            stageOf(result.aggregate, 'eng-01'),
            isNot(PublicDemoSalesStage.partnerInterviewPassed),
          );
        }
      }
    }
  });

  test('期待値を下げすぎた印はセーブに残り、前のセーブも読める', () {
    final book = PublicDemoClientBook.initial.withLoweredRate(
      'eng-01',
      'project-4-11',
    );
    final again = PublicDemoClientBook.fromJson(book.toJson());
    expect(again.isRateLowered('eng-01', 'project-4-11'), isTrue);
    final old = PublicDemoClientBook.fromJson(
      PublicDemoClientBook.initial.toJson(),
    );
    expect(old.loweredRates, isEmpty);
    expect(
      PublicDemoClientBook.initial.toJson().containsKey('loweredRates'),
      isFalse,
    );
  });

  test('盛った経歴を突っ込まれると、どう振る舞っても1問目で大きく下がり見送り', () {
    for (var seed = 0; seed < 200; seed++) {
      final start = PublicDemoAggregate.initial(runSeed: seed);
      final project = start
          .projectCandidatesForMonth(4)
          .firstWhere((p) => start.proposalBlockReason('eng-01', p.id) == null);
      final game = PublicDemoSalesDecisions.propose(
        start,
        engineerId: 'eng-01',
        projectId: project.id,
        padded: true,
      ).aggregate;
      if (!game.paddingProbedFor('eng-01', project.id)) continue;
      final plan = game.interviewPlanFor('eng-01', partner: true)!;
      expect(plan.questions.first.id, 'probe');
      for (final moves in combos) {
        final run = plan.play(moves);
        expect(run.passed, isFalse);
        expect(run.turns.first.mood, PublicDemoInterviewMood.doubtful);
      }
      final result = PublicDemoSalesDecisions.attend(game, 'eng-01');
      expect(result.outcome?.success, isFalse);
      expect(
        game
            .recordEngineerInterviewResult(
              engineerId: 'eng-01',
              type: PublicDemoInterviewType.partner,
            )
            .clientBook
            .loweredRates,
        isEmpty,
      );
      return;
    }
    fail('突っ込まれる seed が見つからない');
  });
}
