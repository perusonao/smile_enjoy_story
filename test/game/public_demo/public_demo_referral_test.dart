// 紹介手当（社員紹介制度, 2026-12-27）.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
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
  // 体験版を年度末以降も続けるテストプレイ版（SES_TRIAL_UNLIMITED_YEARS=true）の
  // 動きを確かめる. 既定（リリース）は体験版1年.
  setUp(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = true);
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  group('配分', () {
    test('10万円は3万＋7万、30万円は10万＋20万。総額は変えない', () {
      const standard = PublicDemoReferralAllowance.standard;
      const high = PublicDemoReferralAllowance.high;
      expect(
        [standard.onJoin, standard.afterSixMonths, standard.amount],
        [30000, 70000, 100000],
      );
      expect(
        [high.onJoin, high.afterSixMonths, high.amount],
        [100000, 200000, 300000],
      );
      expect(standard.splitLabel, '入社時3万円+6か月後7万円');
      expect(PublicDemoReferralAllowance.none.amount, 0);
    });
  });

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
    final referral = scenario.referral;
    final start = referral.payMonth!;
    final second = start + 6;

    /// [month] に [engineerId] が退職した記録を足したセーブ.
    PublicDemoAggregate withDeparture(
      PublicDemoAggregate game,
      String engineerId,
      int month,
    ) => _edited(game, (m) {
      ((m['departures'] ??= <dynamic>[]) as List).add({
        'engineerId': engineerId,
        'name': '退職者',
        'month': month,
        'monthlySalary': 300000,
        'wasFounder': false,
      });
    })!;

    /// 最初の紹介の記録だけを消したセーブ（比べる相手）.
    PublicDemoAggregate without(PublicDemoAggregate game) => _edited(game, (m) {
      final referrals = (m['referrals'] as List)..removeAt(0);
      if (referrals.isEmpty) m.remove('referrals');
    })!;

    /// [game] の最初の紹介の分だけの、[month] の締めの支払い.
    int paid(PublicDemoAggregate game, int month) =>
        PublicDemoReferralCost.paymentsIn(game.management, game.workflow, month)
            .where((p) => p.referral.applicantId == referral.applicantId)
            .fold(0, (sum, p) => sum + p.amount);

    test('紹介は6月以降で、応募者と紹介者が記録される。同じ種なら同じ結果', () {
      final game = scenario.introduced;
      final introduced = game.management.referrals.single;
      expect(game.state.month, introduced.month);
      expect(
        introduced.month,
        greaterThanOrEqualTo(PublicDemoReferralRules.firstMonth),
      );
      expect(
        game.workflow.applicants.map((a) => a.id),
        contains(introduced.applicantId),
      );
      expect(
        game.referrerNameOf(introduced.applicantId),
        introduced.referrerName,
      );
      expect(introduced.allowance, 300000);
      expect(introduced.payMonth, isNull);
      expect(
        game.management.events.map((e) => e.text),
        contains(contains('入社時10万円+6か月後20万円')),
      );
      final again = PublicDemoReferralScenario.find();
      expect(_codec.encode(again.introduced), _codec.encode(game));
    });

    test('払うのは入社月とその6か月後だけ。合計は総額', () {
      for (var month = start - 2; month <= second + 2; month++) {
        expect(
          paid(scenario.payMonth, month),
          month == start
              ? 100000
              : month == second
              ? 200000
              : 0,
          reason: '$month月',
        );
      }
    });

    for (final (label, month, firstAmount, secondAmount) in [
      ('入社月の締めで退職', start, 100000, 0),
      ('6か月目の締め（S+5）で退職', second - 1, 100000, 0),
      ('ちょうど6か月後（S+6）の締めで退職', second, 100000, 200000),
      ('そのあとで退職', second + 1, 100000, 200000),
    ]) {
      test('紹介された人が$label', () {
        final game = withDeparture(
          scenario.payMonth,
          referral.applicantId,
          month,
        );
        expect(paid(game, start), firstAmount);
        expect(paid(game, second), secondAmount);
      });
    }

    for (final (label, month, firstAmount, secondAmount) in [
      ('入社前に退職', start - 1, 0, 0),
      ('入社月の締めで退職', start, 100000, 0),
      ('2回目の前の月に退職', second - 1, 100000, 0),
      ('2回目の月の締めで退職', second, 100000, 200000),
    ]) {
      test('紹介者が$labelなら、払う相手がいない分は払わない', () {
        final game = withDeparture(
          scenario.payMonth,
          referral.referrerId,
          month,
        );
        expect(paid(game, start), firstAmount);
        expect(paid(game, second), secondAmount);
      });
    }

    for (final (label, pick, amount, satisfaction) in [
      (
        '1回目',
        () => scenario.payMonth,
        100000,
        PublicDemoReferralRules.referrerSatisfaction,
      ),
      ('2回目', () => scenario.secondMonth, 200000, 0),
    ]) {
      test('$labelの締め: 見込み・内訳・現金がそろう', () {
        final game = pick();
        final other = without(game);
        final month = game.state.month;
        expect(paid(game, month), amount);
        expect(
          game.referralCostFor(month) - other.referralCostFor(month),
          amount,
        );
        expect(
          game.moneyOutlook!.month.amountOf(PublicDemoMoneyItemKind.referral),
          game.referralCostFor(month),
        );
        final forecast = PublicDemoCashForecast.forecast(
          state: game.state,
          workflow: game.workflow,
        );
        final forecastOther = PublicDemoCashForecast.forecast(
          state: other.state,
          workflow: other.workflow,
        );
        expect(
          forecastOther.months.first.closingCash -
              forecast.months.first.closingCash,
          amount,
        );
        final closed = game.closeMonthAsPlayed();
        final closedOther = other.closeMonthAsPlayed();
        expect(closedOther.state.cash - closed.state.cash, amount);
        expect(
          closed.management.satisfactionDeltaFor(referral.referrerId) -
              closedOther.management.satisfactionDeltaFor(referral.referrerId),
          satisfaction,
        );
        expect(
          closed.latestMoneyResult!.actual.amountOf(
            PublicDemoMoneyItemKind.referral,
          ),
          game.referralCostFor(month),
        );
      });
    }

    test('まだ来ていない2回目は、締め月をまたいで先の見込みに入る', () {
      final game = scenario.monthStarts[second - 2]!;
      final other = without(game);
      expect(game.referralCostFor(game.state.month), isNot(200000));
      List<int> diffs(PublicDemoAggregate from, PublicDemoAggregate base) {
        final a = PublicDemoCashForecast.forecast(
          state: from.state,
          workflow: from.workflow,
        ).months;
        final b = PublicDemoCashForecast.forecast(
          state: base.state,
          workflow: base.workflow,
        ).months;
        return [
          for (var i = 0; i < a.length; i++)
            b[i].closingCash - a[i].closingCash,
        ];
      }

      // S+4, S+5 の締めには出ず、S+6 の締めで現金が減る.
      expect(diffs(game, other), [0, 0, 200000]);
      final next = game.closeMonthAsPlayed();
      final nextOther = other.closeMonthAsPlayed();
      expect(diffs(next, nextOther).take(2), [0, 200000]);
    });

    test('受け入れ済みで入社前の人は、翌月と6か月後の両方を見込む', () {
      final game = scenario.awaitingJoin;
      final month = game.state.month;
      int due(int at) => PublicDemoReferralCost.of(
        game.management,
        game.workflow,
        at,
        currentMonth: month,
      );
      expect(game.management.referrals.single.payMonth, isNull);
      expect(
        [for (var at = month; at <= month + 8; at++) due(at)],
        [0, 100000, 0, 0, 0, 0, 0, 200000, 0],
      );
      final other = without(game);
      final forecast = PublicDemoCashForecast.forecast(
        state: game.state,
        workflow: game.workflow,
        monthsAhead: 8,
      ).months;
      final forecastOther = PublicDemoCashForecast.forecast(
        state: other.state,
        workflow: other.workflow,
        monthsAhead: 8,
      ).months;
      expect(forecast, hasLength(8));
      expect(
        [
          for (var i = 0; i < 8; i++)
            forecastOther[i].closingCash - forecast[i].closingCash,
        ],
        [0, 100000, 100000, 100000, 100000, 100000, 100000, 300000],
      );
    });

    test('2回目が次の年度になっても払う（1回目は前の年度）', () {
      final crossing = PublicDemoReferralScenario.find(crossesYear: true);
      final r = crossing.referral;
      final due = r.payMonth! + 6;
      expect(due, greaterThan(15));
      final game = crossing.secondMonth;
      expect(game.state.month, due);
      expect(
        PublicDemoReferralCost.paymentsIn(
          game.management,
          game.workflow,
          due,
        ).where((p) => p.referral.applicantId == r.applicantId).single.isSecond,
        isTrue,
      );
      final closed = game.closeMonthAsPlayed();
      expect(
        closed.management.events
            .where((e) => e.month == due && e.engineerId == r.referrerId)
            .map((e) => e.text),
        contains(contains('紹介手当20万円を払った（6か月後）')),
      );
    });

    test('なしにしても、紹介済みの人の手当は変わらない', () {
      final game = scenario.payMonth.changeReferralAllowance(
        PublicDemoReferralAllowance.none,
      );
      expect(paid(game, start), 100000);
      expect(paid(game, second), 200000);
    });
  });
}
