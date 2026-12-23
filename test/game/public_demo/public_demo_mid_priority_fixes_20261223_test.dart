// 定期テストプレイ（2026-12-23）の中優先度の修正（ドメイン側）:
// 1. 担当がそろわない受託依頼は届けない（「断る」しか押せない状態を作らない）
// 2. 入社した月は昇給の相談を出さない
// 3. 賞与の査定は強制判断として数える（「今月見送り」と食い違わない）
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_work.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_raise.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_offer_test_helpers.dart';
import 'test_support/public_demo_strategy_bot.dart';

/// ルール上は依頼が届く月で、担当にできる社員が [headcount] に足りない盤面.
PublicDemoContractOffer? _rawOffer(PublicDemoAggregate a) =>
    PublicDemoContractRules.offerFor(
      runSeed: a.state.runSeed,
      month: a.state.month,
      runEndMonth: a.state.runEndMonth,
      engineerCount: a.state.engineerCount,
      book: a.clientBook,
      work: a.contractWork,
    );

PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  for (var seed = 0; seed < 200; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

void main() {
  group('1. 担当がそろわない受託依頼', () {
    test('ルール上は届く月でも、担当がそろわなければ依頼を出さない（断るしかない状態を作らない）', () {
      final game = _scene((a) {
        final raw = _rawOffer(a);
        return raw != null &&
            a.contractEligibleEngineers.length < raw.headcount;
      });
      final raw = _rawOffer(game)!;
      // 修正前は、この盤面でも依頼が届き、受ける選択肢はどれも無効で「断る」しか
      // 押せなかった.
      expect(game.contractEligibleEngineers.length, lessThan(raw.headcount));
      expect(game.contractOffer, isNull);
      // 判断待ちにも、営業タブ・ホームの入口にも「依頼が届いています」を出さない.
      expect(
        PublicDemoDecisions.of(
          game,
        ).any((d) => d.kind == PublicDemoDecisionKind.contractOffer),
        isFalse,
      );
      // 見送りにはしていない（記録に「断った」を残さない）ので、担当がそろう月に
      // なれば同じ依頼が届く.
      expect(game.contractWork.answeredOfferIn(game.state.month), isFalse);
      expect(game.contractWork.declinedMonths, isEmpty);
    });

    test('担当がそろっている月は、これまでどおり依頼が届き、受けられる', () {
      final game = _scene((a) {
        final offer = a.contractOffer;
        return offer != null &&
            a.contractEligibleEngineers.length >= offer.headcount;
      });
      final offer = game.contractOffer!;
      expect(
        game.contractAcceptBlockers(offer, [
          for (final e in game.contractEligibleByCapability.take(
            offer.headcount,
          ))
            e.id,
        ]),
        isEmpty,
      );
    });

    test('届いている依頼は、必ず受けられる（受ける選択肢がすべて無効にならない）', () {
      var checked = 0;
      for (var seed = 0; seed < 40; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          playMode: PublicDemoPlayMode.fixedYears(2),
          onMonthStart: (a) {
            final offer = a.contractOffer;
            if (offer == null) return;
            checked++;
            expect(
              a.contractAcceptBlockers(offer, [
                for (final e in a.contractEligibleByCapability.take(
                  offer.headcount,
                ))
                  e.id,
              ]),
              isEmpty,
              reason: 'seed $seed ${a.state.month}月',
            );
          },
        );
      }
      expect(checked, greaterThan(0));
    });
  });

  group('2. 入社した月の昇給相談', () {
    PublicDemoApplicant hiredIn(int offerMonth) =>
        acceptTestOffer(
          const PublicDemoApplicant(
            id: 'raise-hire-1223',
            name: 'Raise Hire',
            resumeSummary: 'Java 3年',
            interviewScore: 70,
            acceptanceScore: 70,
            salesSkillFit: 70,
            requestedMonthlySalary: 320000,
          ),
          offeredMonthlySalary: 320000,
          fiscalCloseMonth: offerMonth,
        ).join(
          week: 9,
          currentFiscalCloseId: PublicDemoFiscalCloseId.forMonth(offerMonth),
        );

    test('内定の月の翌月（入社月）は昇給の相談を出さず、その次の月から出す', () {
      // 5月に内定 → 6月入社。6月は入社したばかりなので出さない.
      final may = hiredIn(5);
      expect(may.hasJoined, isTrue);
      expect(may.isJoinMonth(6), isTrue);
      expect(may.canRequestRaiseIn(6), isFalse);
      expect(may.canRequestRaiseIn(7), isTrue);
      // 8月に内定 → 9月入社。9月は出さず、10月から出す.
      final aug = hiredIn(8);
      expect(aug.canRequestRaiseIn(9), isFalse);
      expect(aug.canRequestRaiseIn(10), isTrue);
    });

    test('入社月の昇給は決められず、決めても何も変わらない（直接呼んでも二重に守る）', () {
      final may = hiredIn(5);
      final same = may.decideRaise(
        decisionMonth: 6,
        week: 24,
        decision: PublicDemoRaiseDecision.requestedRaise,
      );
      expect(same.raiseDecision, isNull);
      expect(same.salaryForMonth(7), 320000);
    });
  });

  group('3. 賞与の査定は強制判断', () {
    test('賞与の月に決めていないとき、強制判断に数える（月を締められないのと一致）', () {
      final game = _scene((a) => a.state.bonusDecisionPending);
      final bonus = PublicDemoDecisions.of(
        game,
      ).where((d) => d.kind == PublicDemoDecisionKind.summerBonus);
      expect(bonus, isNotEmpty);
      expect(bonus.first.mustDecide, isTrue);
      expect(
        PublicDemoDecisions.forcedOf(
          game,
        ).any((d) => d.kind == PublicDemoDecisionKind.summerBonus),
        isTrue,
      );
    });
  });
}
