// 上位会社との面談 → 客先面談の結果連絡、合格オファーの保持・選択
// （Owner決定 2026-12-19）のドメインの確認.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_offer_candidate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_forced_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

const _codec = PublicDemoSaveCodec();

PublicDemoSalesStage _stage(PublicDemoAggregate a, String id) =>
    a.workflow.engineers.firstWhere((e) => e.id == id).stage;

/// [engineerId] を [projectId] に出し、上位面談（同席・一番よい振る舞い）まで.
PublicDemoDecisionResult _partnerStep(
  PublicDemoAggregate game,
  String engineerId,
  String projectId,
) {
  final proposed = PublicDemoSalesDecisions.propose(
    game,
    engineerId: engineerId,
    projectId: projectId,
  ).aggregate;
  final partner = proposed.interviewPlanFor(
    engineerId,
    partner: true,
    attended: true,
  )!;
  return PublicDemoSalesDecisions.attendPartner(
    proposed,
    engineerId,
    moves: partner.bestMoves,
  );
}

/// 佐藤（eng-01）が [count] 件の合格オファーを保持している盤面（4月）.
PublicDemoAggregate _holding(int count) {
  for (var seed = 0; seed < 400; seed++) {
    var game = PublicDemoAggregate.initial(runSeed: seed);
    final projects = game
        .projectCandidatesForMonth(4)
        .where((p) => game.proposalBlockReason('eng-01', p.id) == null)
        .toList();
    if (projects.length < count) continue;
    var ok = true;
    for (var i = 0; i < count && ok; i++) {
      final step = _partnerStep(game, 'eng-01', projects[i].id);
      if (step.outcome?.success != true) {
        ok = false;
        break;
      }
      final received = PublicDemoSalesDecisions.receiveClientResult(
        step.aggregate,
        'eng-01',
      );
      if (received.outcome?.success != true) {
        ok = false;
        break;
      }
      game = received.aggregate;
    }
    if (ok && game.heldOffersFor('eng-01').length == count) return game;
  }
  fail('$count件の合格オファーを保持する盤面が見つからない');
}

void main() {
  group('上位面談と客先面談の分離', () {
    test('上位面談に合格すると、客先の結果は未連絡のまま止まる（保存・再開できる）', () {
      for (var seed = 0; seed < 100; seed++) {
        final game = PublicDemoAggregate.initial(runSeed: seed);
        final project = game
            .projectCandidatesForMonth(4)
            .firstWhere(
              (p) => game.proposalBlockReason('eng-01', p.id) == null,
            );
        final step = _partnerStep(game, 'eng-01', project.id);
        if (step.outcome?.success != true) continue;
        expect(step.outcome!.title, '上位会社面談に合格');
        expect(
          _stage(step.aggregate, 'eng-01'),
          PublicDemoSalesStage.partnerInterviewPassed,
        );
        expect(step.aggregate.newContractOfferFor('eng-01'), isNull);
        // 結果連絡の前で保存して読み直しても、同じ段階から続けられる.
        final reloaded = _codec.fromJson(_codec.toJson(step.aggregate))!;
        expect(
          _stage(reloaded, 'eng-01'),
          PublicDemoSalesStage.partnerInterviewPassed,
        );
        expect(_codec.toJson(reloaded), _codec.toJson(step.aggregate));
        final received = PublicDemoSalesDecisions.receiveClientResult(
          reloaded,
          'eng-01',
        );
        expect(received.outcome, isNotNull);
        return;
      }
      fail('上位面談に合格する盤面が見つからない');
    });

    test('上位面談がラインに届かなければ、客先には進まずその場で不合格', () {
      for (var seed = 0; seed < 200; seed++) {
        final game = PublicDemoAggregate.initial(runSeed: seed);
        final project = game
            .projectCandidatesForMonth(4)
            .firstWhere(
              (p) => game.proposalBlockReason('eng-01', p.id) == null,
            );
        final step = _partnerStep(game, 'eng-01', project.id);
        if (step.outcome?.success != false) continue;
        expect(
          _stage(step.aggregate, 'eng-01'),
          PublicDemoSalesStage.partnerInterviewFailed,
        );
        expect(step.outcome!.line, isNotEmpty);
        return;
      }
      fail('上位面談で不合格になる盤面が見つからない');
    });

    test('客先の合否に使う手応えは、セーブした点から画面の手応えと同じに戻せる', () {
      for (var seed = 0; seed < 60; seed++) {
        final game = PublicDemoAggregate.initial(runSeed: seed);
        final project = game
            .projectCandidatesForMonth(4)
            .firstWhere(
              (p) => game.proposalBlockReason('eng-01', p.id) == null,
            );
        final proposed = PublicDemoSalesDecisions.propose(
          game,
          engineerId: 'eng-01',
          projectId: project.id,
        ).aggregate;
        final partner = proposed.interviewPlanFor(
          'eng-01',
          partner: true,
          attended: true,
        )!;
        final moves = partner.bestMoves;
        final run = partner.play(moves);
        final after = PublicDemoSalesDecisions.attendPartner(
          proposed,
          'eng-01',
          moves: moves,
        );
        if (after.outcome?.success != true) continue;
        final score = after.aggregate.workflow.engineers
            .firstWhere((e) => e.id == 'eng-01')
            .lastInterviewScore!;
        final restored = PublicDemoInterviewPlan.partnerGaugeFromScore(
          partnerScore: score,
          roll: PublicDemoInterviewPlan.partnerRollFor(
            runSeed: seed,
            month: 4,
            engineerId: 'eng-01',
            projectId: project.id,
          ),
        );
        expect(restored, run.gauge, reason: 'seed $seed');
      }
    });

    test('上位面談の手応えが高いほど、客先の合格率は高い（上限5〜95）', () {
      expect(
        PublicDemoInterviewPlan.clientBonusFor(100),
        greaterThan(PublicDemoInterviewPlan.clientBonusFor(70)),
      );
      expect(
        PublicDemoInterviewPlan.clientBonusFor(60),
        lessThan(PublicDemoInterviewPlan.clientBonusFor(90)),
      );
      expect(
        PublicDemoInterviewPlan.clientBonusFor(100),
        lessThanOrEqualTo(PublicDemoInterviewPlan.clientBonusLimit),
      );
      expect(
        PublicDemoInterviewPlan.clientBonusFor(0),
        greaterThanOrEqualTo(-PublicDemoInterviewPlan.clientBonusLimit),
      );
      for (var seed = 0; seed < 80; seed++) {
        final game = PublicDemoAggregate.initial(runSeed: seed);
        final project = game
            .projectCandidatesForMonth(4)
            .firstWhere(
              (p) => game.proposalBlockReason('eng-01', p.id) == null,
            );
        final step = _partnerStep(game, 'eng-01', project.id);
        if (step.outcome?.success != true) continue;
        final client = step.aggregate.interviewPlanFor(
          'eng-01',
          partner: false,
        )!;
        expect(client.baseRate, inInclusiveRange(5, 95));
      }
    });
  });

  group('合格オファー', () {
    test('客先合格は参画決定ではなく、合格オファーとして保持される', () {
      final game = _holding(1);
      expect(game.holdsOffers('eng-01'), isTrue);
      expect(
        _stage(game, 'eng-01'),
        PublicDemoSalesStage.clientInterviewPassed,
      );
      expect(
        game.workflow.assignedEngineerIds(month: game.state.month),
        isNot(contains('eng-01')),
      );
      final decision = PublicDemoSalesDecisions.joinOfferDecisionFor(
        game,
        'eng-01',
      )!;
      expect(decision.kind, PublicDemoDecisionKind.joinOffer);
      expect(decision.mustDecide, isTrue);
      // 月を進める前の強制の選択として、判断待ちに出る.
      expect(
        PublicDemoSalesDecisions.pending(game).map((d) => d.id),
        contains('join-offer-eng-01'),
      );
      expect(
        PublicDemoDecisions.forcedOf(game).map((d) => d.id),
        contains('join-offer-eng-01'),
      );
    });

    test('オファーを保持したまま、同じ月に別の案件へ再提案できる（2件を比べられる）', () {
      final game = _holding(2);
      final held = game.heldOffersFor('eng-01');
      expect(held, hasLength(2));
      expect(held.map((c) => c.projectId).toSet(), hasLength(2));
      // 比べる材料: 提示単価はそれぞれ分かる.
      for (final c in held) {
        expect(game.offeredRateOf('eng-01', c.projectId), isNotNull);
      }
      // 保持中の案件へは、もう一度は出せない.
      expect(
        game.proposalBlockReason('eng-01', held.first.projectId),
        isNotNull,
      );
    });

    test('参画先を選んで受注すると、選ばなかったオファーは断り扱いになり再提案できない', () {
      final game = _holding(2);
      final held = game.heldOffersFor('eng-01');
      final chosen = held.first.projectId;
      final other = held.last.projectId;
      final selected = game.selectOffer('eng-01', chosen);
      expect(selected.newContractOfferFor('eng-01'), isNotNull);
      final ordered = PublicDemoSalesDecisions.decideRateOffer(
        selected,
        'eng-01',
        negotiate: false,
      ).aggregate;
      expect(ordered.holdsOffers('eng-01'), isFalse);
      expect(
        ordered.offerCandidateFor('eng-01', other)!.stage,
        PublicDemoOfferCandidateStage.declined,
      );
      // 参画が決まったあとは、再提案・再営業はできない（通常の提案）.
      final again = PublicDemoSalesDecisions.propose(
        ordered,
        engineerId: 'eng-01',
        projectId: other,
      );
      expect(identical(again.aggregate, ordered), isTrue);
      expect(ordered.canResumeSelling('eng-01'), isFalse);
      expect(
        PublicDemoSalesDecisions.idleEngineers(ordered).map((e) => e.id),
        isNot(contains('eng-01')),
      );
      expect(
        PublicDemoSalesDecisions.pending(ordered).map((d) => d.id),
        isNot(contains('join-offer-eng-01')),
      );
    });

    test('序盤の強制の流れ: 参画が決まった佐藤は、強制の提案・面談に出てこない', () {
      final game = _holding(1);
      final chosen = game.heldOffersFor('eng-01').single.projectId;
      final ordered = PublicDemoSalesDecisions.decideRateOffer(
        game.selectOffer('eng-01', chosen),
        'eng-01',
        negotiate: false,
      ).aggregate;
      final next = PublicDemoForcedSales.nextProposal(ordered);
      expect(next?.engineerId, isNot('eng-01'));
      expect(PublicDemoForcedSales.nextInterview(ordered), isNull);
      for (final p in PublicDemoForcedSales.candidateProjects(
        ordered,
        'eng-01',
      )) {
        final result = PublicDemoSalesDecisions.propose(
          ordered,
          engineerId: 'eng-01',
          projectId: p.id,
        );
        expect(identical(result.aggregate, ordered), isTrue);
      }
    });

    test('すべて断ると、断りの記録が残り、再び営業できる', () {
      final game = _holding(2);
      final declined = game.declineAllOffers('eng-01');
      expect(declined.declined, hasLength(2));
      expect(declined.aggregate.holdsOffers('eng-01'), isFalse);
      expect(declined.aggregate.clientBook.declinedMonths, isNotEmpty);
    });

    test('自動決定はしない: 月を進める前の強制の選択を通るまで、オファーは保持されたまま', () {
      final game = _holding(2);
      final closed = game.closeApril(monthlyExpenses: 10000);
      expect(closed.heldOffersFor('eng-01'), hasLength(2));
      expect(
        closed
            .offerCandidatesForEngineer('eng-01')
            .where((c) => c.stage == PublicDemoOfferCandidateStage.ordered),
        isEmpty,
      );
      expect(
        PublicDemoDecisions.forcedOf(game).map((d) => d.id),
        contains('join-offer-eng-01'),
      );
      // すべて断れば、強制は解除される.
      final declined = game.declineAllOffers('eng-01').aggregate;
      expect(
        PublicDemoDecisions.forcedOf(declined).map((d) => d.id),
        isNot(contains('join-offer-eng-01')),
      );
      // 選んで決めても解除される.
      final chosen = game.heldOffersFor('eng-01').first.projectId;
      final ordered = PublicDemoSalesDecisions.decideRateOffer(
        game.selectOffer('eng-01', chosen),
        'eng-01',
        negotiate: false,
      ).aggregate;
      expect(
        PublicDemoDecisions.forcedOf(ordered).map((d) => d.id),
        isNot(contains('join-offer-eng-01')),
      );
    });

    test('保持中のセーブは読み直せて、同じ内容で保存し直せる（途中再開）', () {
      for (final count in [1, 2]) {
        final game = _holding(count);
        final json = _codec.toJson(game);
        final reloaded = _codec.fromJson(json);
        expect(reloaded, isNotNull, reason: '$count件');
        expect(_codec.toJson(reloaded!), json);
        expect(reloaded.heldOffersFor('eng-01'), hasLength(count));
      }
    });
  });

  group('断りと取引先の信頼度', () {
    test('断ると次の面談が少し厳しくなり、短期間にもう一度断ると信頼度が1段下がる', () {
      var book = PublicDemoClientBook.initial;
      final clientId = book.trust.keys.firstWhere(
        (id) => id != PublicDemoClientBook.directClientId,
      );
      book = book.copyWith(
        trust: {...book.trust, clientId: PublicDemoClientTrust.familiar},
      );
      expect(book.declineStrain(clientId, 5), 0);
      final once = book.withDecline(clientId, 5);
      expect(
        once.declineStrain(clientId, 5),
        PublicDemoClientBook.declineStrainPoints,
      );
      expect(once.trustOf(clientId), PublicDemoClientTrust.familiar);
      final twice = once.withDecline(clientId, 6);
      expect(twice.trustOf(clientId), PublicDemoClientTrust.firstDeal);
      // 期間が空けば、1回目の断りとして数え直す.
      final late = once.withDecline(
        clientId,
        5 + PublicDemoClientBook.declineWindow + 1,
      );
      expect(late.trustOf(clientId), PublicDemoClientTrust.familiar);
    });

    test('断りの記録は新しい項目で、なければ昔のセーブと同じ形のまま', () {
      final book = PublicDemoClientBook.initial;
      expect(book.toJson().containsKey('declinedMonths'), isFalse);
      // まだ取引のない客先への断りも、次の面談の厳しさとして残る.
      final fresh = book.withDecline('client-never-dealt', 5);
      expect(fresh.declineStrain('client-never-dealt', 5), greaterThan(0));
      final again = PublicDemoClientBook.fromJson(book.toJson());
      expect(again.declinedMonths, isEmpty);
      final withRecord = book.withDecline(
        book.trust.keys.firstWhere(
          (id) => id != PublicDemoClientBook.directClientId,
        ),
        5,
      );
      final restored = PublicDemoClientBook.fromJson(withRecord.toJson());
      expect(restored.declinedMonths, withRecord.declinedMonths);
    });
  });
}
