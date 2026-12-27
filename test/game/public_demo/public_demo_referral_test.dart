// 紹介手当（社員紹介制度, 2026-12-27）.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_cash_forecast.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_referral.dart';

import 'test_support/public_demo_referral_scenario.dart';

const _codec = PublicDemoSaveCodec();

/// [game] のセーブを [edit] で書き換えて読み直す（読めなければ null）.
PublicDemoAggregate? _edited(
  PublicDemoAggregate game,
  void Function(Map<String, dynamic> management) edit,
) {
  final json = jsonDecode(_codec.encode(game)) as Map<String, dynamic>;
  Map<String, dynamic>? find(Object? node) {
    if (node is Map<String, dynamic>) {
      if (node.containsKey('metArchetypes')) return node;
      for (final value in node.values) {
        final found = find(value);
        if (found != null) return found;
      }
    }
    return null;
  }

  edit(find(json)!);
  return _codec.decode(jsonEncode(json));
}

void main() {
  group('額の変更', () {
    final start = PublicDemoAggregate.initial(runSeed: 1);

    test('初期値はなし。セーブに何も書かない', () {
      expect(start.referralAllowance, PublicDemoReferralAllowance.none);
      expect(_codec.encode(start), isNot(contains('referral')));
    });

    test('変えた額は読み直せる。同じ額へは変えられない', () {
      final changed = start.changeReferralAllowance(
        PublicDemoReferralAllowance.high,
      );
      final loaded = _codec.decode(_codec.encode(changed))!;
      expect(loaded.referralAllowance, PublicDemoReferralAllowance.high);
      expect(
        loaded.changeReferralAllowance(PublicDemoReferralAllowance.high),
        same(loaded),
      );
      expect(loaded.state.salesRemaining, start.state.salesRemaining);
      expect(loaded.state.cash, start.state.cash);
    });

    test('知らない額や壊れた記録のセーブは読まない', () {
      final changed = start.changeReferralAllowance(
        PublicDemoReferralAllowance.standard,
      );
      expect(_edited(changed, (m) => m['referralAllowance'] = 5), isNull);
      expect(
        _edited(changed, (m) => m['referrals'] = [<String, Object>{}]),
        isNull,
      );
    });
  });

  group('紹介と支払い', () {
    final scenario = PublicDemoReferralScenario.find();

    test('紹介は6月以降で、応募者と紹介者が記録される。同じ種なら同じ結果', () {
      final game = scenario.introduced;
      final referral = game.management.referrals.single;
      expect(game.state.month, referral.month);
      expect(
        referral.month,
        greaterThanOrEqualTo(PublicDemoReferralRules.firstMonth),
      );
      expect(
        game.workflow.applicants.map((a) => a.id),
        contains(referral.applicantId),
      );
      expect(game.referrerNameOf(referral.applicantId), referral.referrerName);
      expect(referral.allowance, 300000);
      expect(referral.payMonth, isNull);
      final again = PublicDemoReferralScenario.find();
      expect(_codec.encode(again.introduced), _codec.encode(game));
    });

    test('入社した翌月の締めで1回だけ払い、見込み・内訳・現金がそろう', () {
      final game = scenario.payMonth;
      final referral = game.management.referrals.first;
      expect(referral.payMonth, game.state.month);
      expect(game.workflow.joinedApplicantIds, contains(referral.applicantId));
      expect(game.referralCostFor(game.state.month), 300000);
      expect(game.referralCostFor(game.state.month + 1), 0);

      final without = _edited(game, (m) => m.remove('referrals'))!;
      final outlook = game.moneyOutlook!;
      expect(outlook.month.amountOf(PublicDemoMoneyItemKind.referral), 300000);
      final forecast = PublicDemoCashForecast.forecast(
        state: game.state,
        workflow: game.workflow,
      );
      final forecastWithout = PublicDemoCashForecast.forecast(
        state: without.state,
        workflow: without.workflow,
      );
      expect(
        forecastWithout.months.first.closingCash -
            forecast.months.first.closingCash,
        300000,
      );
      final closed = game.closeMonthAsPlayed();
      final closedWithout = without.closeMonthAsPlayed();
      expect(closedWithout.state.cash - closed.state.cash, 300000);
      // 紹介した人の満足度が上がる.
      expect(
        closed.management.satisfactionDeltaFor(referral.referrerId) -
            closedWithout.management.satisfactionDeltaFor(referral.referrerId),
        PublicDemoReferralRules.referrerSatisfaction,
      );
    });

    test('紹介した人が先に辞めていたら払わない', () {
      final game = scenario.payMonth;
      final referral = game.management.referrals.first;
      final left = _edited(game, (m) {
        (m['departures'] as List).add({
          'engineerId': referral.referrerId,
          'name': referral.referrerName,
          'month': referral.payMonth! - 1,
          'monthlySalary': 300000,
          'wasFounder': false,
        });
      });
      expect(left, isNotNull);
      expect(left!.referralCostFor(referral.payMonth!), 0);
    });

    test('なしにしても、紹介済みの人の手当は変わらない', () {
      final game = scenario.payMonth.changeReferralAllowance(
        PublicDemoReferralAllowance.none,
      );
      expect(game.referralCostFor(game.state.month), 300000);
    });
  });
}
