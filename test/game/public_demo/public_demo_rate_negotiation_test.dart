import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_position.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_rate_negotiation.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 単価交渉（Owner決定 2026-12-18）: 面談合格直後の2択と、契約更新の3択.
void main() {
  PublicDemoSalesStage stageOf(PublicDemoAggregate a, String id) =>
      a.workflow.engineers.firstWhere((e) => e.id == id).stage;

  /// 4月に佐藤（eng-01）が客先面談まで合格した状態（[padded] なら盛って出す）.
  /// 合格する seed を [from] から探す.
  ({PublicDemoAggregate game, String projectId, int seed}) passed({
    int from = 0,
    bool padded = false,
  }) {
    for (var seed = from; seed < from + 200; seed++) {
      final game = PublicDemoAggregate.initial(runSeed: seed);
      final project = game
          .projectCandidatesForMonth(4)
          .firstWhere((p) => game.proposalBlockReason('eng-01', p.id) == null);
      final proposed = PublicDemoSalesDecisions.propose(
        game,
        engineerId: 'eng-01',
        projectId: project.id,
        padded: padded,
      ).aggregate;
      final result = PublicDemoSalesDecisions.attend(proposed, 'eng-01');
      if (stageOf(result.aggregate, 'eng-01') ==
          PublicDemoSalesStage.clientInterviewPassed) {
        return (game: result.aggregate, projectId: project.id, seed: seed);
      }
    }
    throw StateError('no seed passed');
  }

  /// 4月の受注は5月から稼働するので、契約は締めてから見る.
  PublicDemoAggregate contracted(PublicDemoAggregate a) =>
      a.workflow.assignments.any((x) => x.engineerId == 'eng-01')
      ? a
      : a.closeApril(monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses);

  int? rateOf(PublicDemoAggregate a, String id) => contracted(a)
      .workflow
      .assignments
      .where((x) => x.engineerId == id)
      .firstOrNull
      ?.monthlyRate;

  int? relationOf(PublicDemoAggregate a, String id) => contracted(a)
      .workflow
      .assignments
      .where((x) => x.engineerId == id)
      .firstOrNull
      ?.clientRelation;

  group('成功率と上限', () {
    test('信頼度が上がるほど、営業担当がいるほど通りやすく、盛ると通りにくい', () {
      int chance(
        PublicDemoClientTrust trust, {
        int rep = 0,
        bool pad = false,
      }) => PublicDemoRateNegotiation.newContractChance(
        trust: trust,
        salesRepBonus: rep,
        padded: pad,
      );
      expect(
        chance(PublicDemoClientTrust.firstDeal),
        lessThan(chance(PublicDemoClientTrust.familiar)),
      );
      expect(
        chance(PublicDemoClientTrust.familiar),
        lessThan(chance(PublicDemoClientTrust.trusted)),
      );
      expect(
        chance(PublicDemoClientTrust.familiar, rep: 40),
        greaterThan(chance(PublicDemoClientTrust.familiar)),
      );
      expect(
        chance(PublicDemoClientTrust.trusted, pad: true),
        lessThan(chance(PublicDemoClientTrust.trusted)),
      );
      // 成功率は高・中・低のどれにもなりうる.
      expect(chance(PublicDemoClientTrust.firstDeal), lessThan(40));
      expect(chance(PublicDemoClientTrust.trusted), greaterThanOrEqualTo(40));
      expect(
        chance(PublicDemoClientTrust.trusted, rep: 50),
        greaterThanOrEqualTo(70),
      );
    });

    test('更新の交渉も、信頼度と盛りで変わる', () {
      int chance({int trust = 0, bool pad = false}) =>
          PublicDemoContract.negotiateChance(
            clientRelation: 60,
            satisfaction: 60,
            salesRepBonus: 0,
            trustBonus: trust,
            padded: pad,
          );
      final trusted = PublicDemoRateNegotiation.renewalTrustBonusFor(
        PublicDemoClientTrust.trusted,
      );
      final first = PublicDemoRateNegotiation.renewalTrustBonusFor(
        PublicDemoClientTrust.firstDeal,
      );
      expect(chance(trust: trusted), greaterThan(chance()));
      expect(chance(trust: first), lessThan(chance()));
      expect(chance(pad: true), lessThan(chance()));
    });

    test('上げられるのは単価帯の上限+5万円まで', () {
      const tier = PublicDemoPosition.se;
      final ceiling = tier.maxRate + 50000;
      expect(PublicDemoRateNegotiation.ceilingFor(tier), ceiling);
      expect(
        PublicDemoRateNegotiation.raisedRate(
          rate: tier.maxRate - 50000,
          tier: tier,
        ),
        tier.maxRate,
      );
      expect(
        PublicDemoRateNegotiation.raisedRate(
          rate: tier.maxRate + 20000,
          tier: tier,
        ),
        ceiling,
      );
      expect(
        PublicDemoRateNegotiation.hasRoom(rate: ceiling, tier: tier),
        isFalse,
      );
      expect(
        PublicDemoRateNegotiation.raisedRate(rate: ceiling + 10000, tier: tier),
        ceiling + 10000,
      );
    });
  });

  group('面談合格直後の2択', () {
    test('客先面談に合格すると、受注の前で止まり、提示単価と見込みが出る', () {
      final (:game, :projectId, seed: _) = passed();
      final offer = game.newContractOfferFor('eng-01')!;
      expect(offer.projectId, projectId);
      expect(offer.canNegotiate, isTrue);
      expect(
        offer.raisedRate,
        offer.offeredRate + PublicDemoRateNegotiation.raise,
      );
      expect(offer.reason, contains('営業担当なし'));
      final decision = PublicDemoSalesDecisions.rateOfferDecisionFor(
        game,
        'eng-01',
      )!;
      final spec = PublicDemoDecisions.specFor(game, decision);
      expect(spec.options.map((o) => o.id), ['accept', 'negotiate']);
      expect(spec.options.last.cost, '行動1');
      expect(spec.options.last.chance, isNotNull);
      expect(spec.options.last.chanceReason, offer.reason);
    });

    test('提示単価のまま受けると、行動を使わずその単価で稼働する', () {
      final (:game, projectId: _, seed: _) = passed();
      final offer = game.newContractOfferFor('eng-01')!;
      final result = PublicDemoSalesDecisions.decideRateOffer(
        game,
        'eng-01',
        negotiate: false,
      );
      expect(result.aggregate.state.salesRemaining, game.state.salesRemaining);
      expect(rateOf(result.aggregate, 'eng-01'), offer.offeredRate);
      expect(result.outcome!.title, '受注！');
    });

    test('交渉すると行動を1使い、通れば+5万円、だめなら単価そのままで関係が少し下がる', () {
      var won = 0, lost = 0;
      for (var from = 0; from < 400 && (won == 0 || lost == 0); from += 1) {
        final (:game, :projectId, :seed) = passed(from: from);
        from = seed;
        final offer = game.newContractOfferFor('eng-01')!;
        final accepted = PublicDemoSalesDecisions.decideRateOffer(
          game,
          'eng-01',
          negotiate: false,
        ).aggregate;
        final result = PublicDemoSalesDecisions.decideRateOffer(
          game,
          'eng-01',
          negotiate: true,
        );
        final next = result.aggregate;
        expect(next.state.salesRemaining, game.state.salesRemaining - 1);
        expect(
          stageOf(next, 'eng-01'),
          isNot(PublicDemoSalesStage.clientInterviewPassed),
        );
        if (next.clientBook.isRateNegotiated('eng-01', projectId)) {
          won++;
          expect(rateOf(next, 'eng-01'), offer.raisedRate);
          expect(relationOf(next, 'eng-01'), relationOf(accepted, 'eng-01'));
          expect(result.outcome!.title, '交渉成立！受注');
        } else {
          lost++;
          expect(
            next.clientBook.isNegotiationFailed('eng-01', projectId),
            isTrue,
          );
          expect(rateOf(next, 'eng-01'), offer.offeredRate);
          expect(
            relationOf(next, 'eng-01'),
            relationOf(accepted, 'eng-01')! -
                PublicDemoRateNegotiation.newContractFailRelationPenalty,
          );
          expect(result.outcome!.title, '交渉は通らず。受注');
          // 画面の説明（2026-12-31）: 減るのは客先との関係だけで、会社の
          // 信頼度と担当者との関係は、そのまま受けた場合と同じ.
          final clientId = PublicDemoClientBook.parseId(projectId)!.clientId;
          expect(
            next.clientBook.pointsOf(clientId),
            accepted.clientBook.pointsOf(clientId),
          );
          expect(
            next.contactRelationOf(clientId),
            accepted.contactRelationOf(clientId),
          );
        }
        // 同じ seed なら、何度やっても結果は同じ.
        final again = PublicDemoSalesDecisions.decideRateOffer(
          game,
          'eng-01',
          negotiate: true,
        ).aggregate;
        expect(rateOf(again, 'eng-01'), rateOf(next, 'eng-01'));
      }
      expect(won, greaterThan(0));
      expect(lost, greaterThan(0));
    });

    test('行動が残っていなければ交渉できない（理由が出る）', () {
      final (:game, projectId: _, seed: _) = passed();
      final json = game.toJson();
      final state = Map<String, dynamic>.from(json['state'] as Map);
      state['salesUsed'] =
          (state['salesUsed'] as int) + game.state.salesRemaining;
      final drained = PublicDemoAggregate.fromJson({...json, 'state': state});
      expect(drained.state.salesRemaining, 0);
      final offer = drained.newContractOfferFor('eng-01')!;
      expect(offer.canNegotiate, isFalse);
      expect(offer.blockReason, '今月の行動は使い切り（来月回復）');
      expect(
        identical(drained.negotiateNewContractRate('eng-01'), drained),
        isTrue,
      );
    });

    test('盛って出した人は、交渉が通りにくい', () {
      final honest = passed();
      final padded = passed(padded: true, from: honest.seed);
      // 同じ seed で比べられないこともあるので、理由と成功率の式で確かめる.
      final offer = padded.game.newContractOfferFor('eng-01')!;
      if (padded.game.clientBook.isPadded('eng-01', padded.projectId)) {
        expect(offer.reason, contains('経歴を盛って出している'));
        expect(
          offer.chance,
          lessThan(honest.game.newContractOfferFor('eng-01')!.chance),
        );
      }
    });

    test('決めないまま月を締めても、自動では受注にならない（Owner決定 2026-12-19）', () {
      final (:game, projectId: _, seed: _) = passed();
      final may = game.closeApril(
        monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
      );
      expect(rateOf(may, 'eng-01'), isNull);
      expect(may.holdsOffers('eng-01'), isTrue);
    });
  });

  group('契約更新の3択', () {
    /// 契約更新の判断がある盤面と、その契約の単価を [rate] にした盤面.
    PublicDemoAggregate renewalBoard({
      int? Function(PublicDemoPosition)? rate,
    }) {
      for (var seed = 0; seed < 40; seed++) {
        PublicDemoAggregate? found;
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: (aggregate) {
            if (found == null &&
                aggregate.contractsEndingThisMonth.any(
                  (a) => a.priceTier != null && a.monthlyRate != null,
                ) &&
                aggregate.state.salesRemaining > 0) {
              found = aggregate;
            }
          },
        );
        final board = found;
        if (board == null) continue;
        if (rate == null) return board;
        final target = board.contractsEndingThisMonth.firstWhere(
          (a) => a.priceTier != null && a.monthlyRate != null,
        );
        final json = board.toJson();
        final workflow = Map<String, dynamic>.from(json['workflow'] as Map);
        workflow['assignments'] = [
          for (final raw in workflow['assignments'] as List)
            if ((raw as Map)['engineerId'] == target.engineerId)
              {...raw, 'monthlyRate': rate(target.priceTier!)}
            else
              raw,
        ];
        return PublicDemoAggregate.fromJson({...json, 'workflow': workflow});
      }
      fail('契約更新の盤面が見つからない');
    }

    test('上限に届いた契約は「単価交渉して更新」を選べない', () {
      final board = renewalBoard(
        rate: (tier) => PublicDemoRateNegotiation.ceilingFor(tier),
      );
      final target = board.contractsEndingThisMonth.firstWhere(
        (a) => a.priceTier != null,
      );
      expect(board.renewalNegotiationBlockReason(target), startsWith('単価が上限'));
      final next = board.setRenewalChoice(
        target.engineerId,
        PublicDemoRenewalChoice.negotiateRaise,
      );
      expect(identical(next, board), isTrue);
      // 同条件の更新はこれまでどおり選べる.
      expect(
        identical(
          board.setRenewalChoice(
            target.engineerId,
            PublicDemoRenewalChoice.renewSame,
          ),
          board,
        ),
        isFalse,
      );
    });

    test('上限の手前なら、交渉で上がるのは上限まで', () {
      final board = renewalBoard(rate: (tier) => tier.maxRate + 20000);
      final target = board.contractsEndingThisMonth.firstWhere(
        (a) => a.priceTier != null,
      );
      expect(board.renewalNegotiationBlockReason(target), isNull);
      expect(
        board.renewalRaisedRateFor(target),
        PublicDemoRateNegotiation.ceilingFor(target.priceTier!),
      );
    });

    test('見込みの理由に、取引先との関係と営業担当が出る', () {
      final board = renewalBoard();
      final target = board.contractsEndingThisMonth.first;
      final outlook = board.renewalNegotiationOutlookFor(target);
      expect(outlook.reason, contains('客先との関係'));
      expect(outlook.reason, contains('営業担当'));
      expect(outlook.chance, inInclusiveRange(5, 80));
    });
  });

  group('セーブ', () {
    test('交渉の結果はセーブを往復しても残り、交渉していないセーブには鍵を書かない', () {
      final (:game, :projectId, seed: _) = passed();
      expect(game.toJson().toString().contains('negotiatedRates'), isFalse);
      expect(game.toJson().toString().contains('failedNegotiations'), isFalse);
      final next = game.negotiateNewContractRate('eng-01');
      final json = next.toJson();
      final restored = PublicDemoAggregate.fromJson(json);
      expect(restored.clientBook.hasNegotiated('eng-01', projectId), isTrue);
      expect(restored.toJson().toString(), json.toString());
    });

    test('main（56b1902）のセーブをそのまま読めて、月を進められる', () {
      const codec = PublicDemoSaveCodec();
      for (final name in [
        'save_main_56b1902_renewal.json',
        'save_main_56b1902_2y_month19.json',
        'save_main_9a0c2c8_2y_month16.json',
      ]) {
        final raw = File(
          'test/game/public_demo/fixtures/$name',
        ).readAsStringSync();
        final loaded = codec.decode(raw);
        expect(loaded, isNotNull, reason: name);
        expect(codec.encode(loaded!), raw, reason: name);
        expect(loaded.clientBook.negotiatedRates, isEmpty, reason: name);
        // 契約更新の判断は、これまでどおり3択で選べる.
        for (final a in loaded.contractsEndingThisMonth) {
          expect(
            loaded.renewalNegotiationOutlookFor(a).chance,
            inInclusiveRange(5, 80),
            reason: name,
          );
        }
        final next = loaded.closeMonthAsPlayed();
        expect(next.state.month, loaded.state.month + 1, reason: name);
      }
    });

    test('交渉の鍵のない古い帳簿も読める', () {
      final book = PublicDemoClientBook.fromJson(
        PublicDemoClientBook.initial.toJson(),
      );
      expect(book.negotiatedRates, isEmpty);
      expect(book.failedNegotiations, isEmpty);
    });
  });

  group('交渉常時が最適にならない', () {
    test('行動が足りない方針では、いつも交渉すると提示単価で受けるより損をする', () {
      const seeds = 100;
      final base = PublicDemoStrategyPolicy.redesign.firstWhere(
        (p) => p.kind == PublicDemoStrategyKind.growthWithLoan,
      );
      int total(PublicDemoRateStyle style) {
        var sum = 0;
        for (var seed = 0; seed < seeds; seed++) {
          sum +=
              PublicDemoStrategyBot.run(
                seed,
                base.withNegotiation(rate: style),
              ).yearEndValue?.value ??
              0;
        }
        return sum;
      }

      final always = total(PublicDemoRateStyle.always);
      expect(always, lessThan(total(PublicDemoRateStyle.accept)));
      expect(always, lessThan(total(PublicDemoRateStyle.smart)));
    });
  });
}
