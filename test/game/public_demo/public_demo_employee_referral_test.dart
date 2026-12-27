import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_cash_forecast.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_referral.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 社員紹介の紹介手当（Owner承認 2026-12-27）.
void main() {
  const codec = PublicDemoSaveCodec();
  const referral = PublicDemoEmployeeReferral(
    applicantId: 'hire',
    referrerId: 'eng-01',
    referrerName: '佐藤 健',
  );

  List<int> paid(
    int month, {
    Set<String> employees = const {'eng-01', 'hire'},
    Map<String, int> joinMonths = const {'hire': 6},
  }) => [
    for (final p in PublicDemoReferralAllowance.paymentsIn(
      month: month,
      referrals: const [referral],
      joinMonths: joinMonths,
      employeeIds: employees,
    ))
      p.amount,
  ];

  group('支払いの決め方', () {
    test('入社月に10万円、6か月後に20万円だけ払う（後半が重い）', () {
      expect(PublicDemoReferralAllowance.onJoin, 100000);
      expect(PublicDemoReferralAllowance.afterSixMonths, 200000);
      final months = {
        for (var month = 4; month <= 30; month++)
          if (paid(month).isNotEmpty) month: paid(month),
      };
      expect(months, {
        6: [100000],
        12: [200000],
      });
    });

    test('紹介された人が6か月以内に辞めていれば、2回目は払わない', () {
      expect(paid(12, employees: {'eng-01'}), isEmpty);
    });

    test('紹介した社員が辞めていれば払わない', () {
      expect(paid(6, employees: {'hire'}), isEmpty);
      expect(paid(12, employees: {'hire'}), isEmpty);
    });

    test('入社していない応募者には払わない', () {
      expect(paid(6, joinMonths: const {}), isEmpty);
    });
  });

  /// 月初の盤面のうち、[test] に合う最初のもの（シード順）.
  PublicDemoAggregate? firstMonthStart(
    bool Function(PublicDemoAggregate aggregate) test,
  ) {
    for (var seed = 0; seed < 400; seed++) {
      for (final policy in [
        PublicDemoStrategyPolicy.growthWithLoan,
        PublicDemoStrategyPolicy.standard,
      ]) {
        PublicDemoAggregate? found;
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (a) {
            if (found == null && test(a)) found = a;
          },
        );
        if (found != null) return found;
      }
    }
    return null;
  }

  group('月の出来事「紹介の応募者」', () {
    late final PublicDemoAggregate open = firstMonthStart(
      (a) =>
          a.randomEventIsOpen &&
          a.currentRandomEvent!.kind == PublicDemoRandomEventKind.referral,
    )!;

    test('満足度が一番高い社員が紹介し、会うだけなら費用はかからない', () {
      final event = open.currentRandomEvent!;
      final satisfaction = open.satisfactionByEngineerId;
      final highest = [
        for (final e in open.workflow.engineers) satisfaction[e.id] ?? 50,
      ].reduce((a, b) => a > b ? a : b);
      expect(satisfaction[event.targetId] ?? 50, highest);
      final option = open.randomEventOptions.single;
      expect(option.cost, 0);
      expect(option.demerit, contains('紹介手当10万円'));
      expect(option.demerit, contains('20万円'));

      final next = open.chooseRandomEventOption('meet');
      final record = next.management.referrals.single;
      expect(record.referrerId, event.targetId);
      expect(
        next.workflow.applicants.map((a) => a.id),
        contains(record.applicantId),
      );
      expect(next.management.eventCashFor(open.state.month), 0);
    });

    test('前のセーブに残る紹介者のない出来事は、従来どおり紹介料10万円で手当はない', () {
      final json = open.toJson();
      final management = (json['state'] as Map)['management'] as Map;
      final events = management['randomEvents'] as Map;
      (events['${open.state.month}'] as Map).remove('targetId');
      final legacy = PublicDemoAggregate.fromJson(json);
      expect(legacy.randomEventOptions.single.cost, 100000);
      final next = legacy.chooseRandomEventOption('meet');
      expect(next.management.eventCashFor(open.state.month), 100000);
      expect(next.management.referrals, isEmpty);
    });
  });

  group('入社から支払いまで', () {
    // 紹介で入社し、入社月の月初を迎えた盤面.
    late final PublicDemoAggregate joined = firstMonthStart((a) {
      final m = a.management;
      return m.referrals.any(
        (r) =>
            m.joinMonths[r.applicantId] == a.state.month &&
            a.workflow.engineers.any((e) => e.id == r.applicantId) &&
            // 6か月後がプレイの範囲に入る.
            a.state.month + 6 <= a.state.runEndMonth,
      );
    })!;

    PublicDemoAggregate close(PublicDemoAggregate a) {
      final next = a.closeMonthAsPlayed();
      expect(next, isNot(same(a)), reason: '${a.state.month}月が締まらない');
      return next;
    }

    test('入社月の締めで10万円を払い、内訳と出来事に出る', () {
      final month = joined.state.month;
      expect(joined.referralCostFor(month), 100000);
      final outlook = joined.moneyOutlook!.month;
      expect(outlook.amountOf(PublicDemoMoneyItemKind.referral), 100000);
      final closed = close(joined);
      expect(closed.management.referralCostPaidIn(month), 100000);
      expect(
        closed.latestMoneyResult!.actual.amountOf(
          PublicDemoMoneyItemKind.referral,
        ),
        100000,
      );
      expect(
        closed.management.events
            .where(
              (e) => e.kind == PublicDemoManagementEventKind.referralAllowance,
            )
            .single
            .text,
        contains('紹介手当10万円を支給'),
      );
    });

    test('紹介された人が6か月以内に辞めると、2回目は払わない', () {
      final record = joined.management.referrals.single;
      final month = joined.state.month;
      // 退職の予兆が出て猶予が過ぎ、満足度が戻らない盤面にする.
      // toJson の中身は変えられないので、一度文字にして読み直す.
      final json =
          jsonDecode(jsonEncode(joined.toJson())) as Map<String, dynamic>;
      final management = (json['state'] as Map)['management'] as Map;
      (management['warningMonths'] as Map)[record.applicantId] = month - 2;
      (management['satisfactionDeltas'] as Map)[record.applicantId] = -100;
      management.remove('randomEvents');
      var game = close(PublicDemoAggregate.fromJson(json));
      expect(
        game.workflow.engineers.map((e) => e.id),
        isNot(contains(record.applicantId)),
      );
      expect(game.referralCostFor(month + 6), 0);
      while (game.state.month <= month + 6 && !game.state.isMonthCloseBlocked) {
        game = game.closeMonthAsPlayed();
      }
      expect(game.management.referralCosts.keys, ['$month']);
    });

    test('6か月在籍すると、6か月後の締めで20万円を払う（保存して読み直しても同じ）', () {
      final month = joined.state.month;
      var game = close(joined);
      while (game.state.month < month + 6) {
        expect(game.referralCostFor(game.state.month), 0);
        game = close(game);
      }
      // 途中で辞めた盤面はここまで来ないので、在籍を確かめる.
      final record = joined.management.referrals.single;
      expect(
        game.workflow.engineers.map((e) => e.id),
        containsAll([record.applicantId, record.referrerId]),
      );
      final restored = codec.decode(codec.encode(game));
      expect(
        restored!.management.referrals.single.referrerId,
        record.referrerId,
      );
      expect(restored.referralCostFor(month + 6), 200000);
      final closed = close(restored);
      expect(closed.management.referralCosts, {
        '$month': 100000,
        '${month + 6}': 200000,
      });
    });

    test('先の月の資金予測にも紹介手当が入る', () {
      final month = joined.state.month;
      int expenses(PublicDemoAggregate a, int at) => PublicDemoCashForecast
          .forecast(state: a.state, workflow: a.workflow, monthsAhead: 12)
          .months
          .firstWhere((m) => m.month == at)
          .monthlyExpenses;
      final json =
          jsonDecode(jsonEncode(joined.toJson())) as Map<String, dynamic>;
      ((json['state'] as Map)['management'] as Map).remove('referrals');
      final without = PublicDemoAggregate.fromJson(json);
      expect(expenses(joined, month) - expenses(without, month), 100000);
      expect(
        expenses(joined, month + 6) - expenses(without, month + 6),
        200000,
      );
      expect(expenses(joined, month + 1) - expenses(without, month + 1), 0);
    });

    test('紹介の記録がない盤面は、これまでと同じ形で保存する', () {
      final json = PublicDemoAggregate.initial().toJson();
      expect(json.toString(), isNot(contains('referral')));
    });
  });
}
