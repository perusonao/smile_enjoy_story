import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_bonus.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_month_guard.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_summer_bonus_plan.dart';

/// 賞与の査定（Owner決定 2026-12-21）.
PublicDemoAggregate _toJuly() {
  var a = PublicDemoAggregate.initial(
    runSeed: 11,
  ).closeApril(monthlyExpenses: 0).closeMay(week: 9, monthlyExpenses: 0);
  a = a.closeJune(assignedInJuly: 0, monthlyExpenses: a.monthEndExpenses);
  return a;
}

/// 現金だけを [cash] にした同じ会社（収入のない検証用の会社が破産しないように）.
PublicDemoAggregate _withCash(PublicDemoAggregate a, int cash) {
  final json = a.toJson();
  return PublicDemoAggregate.fromJson({
    ...json,
    'state': {
      ...(json['state'] as Map<String, dynamic>),
      'cash': cash,
      'monthOpeningCash': cash,
    },
  });
}

PublicDemoAggregate _toDecember() {
  var a = _withCash(_toJuly(), 30000000).closeJuly(monthlyExpenses: 0);
  while (a.state.month < 12) {
    a = _withCash(a, 30000000);
    a = a.closeOrdinaryMonth(monthlyExpenses: a.monthEndExpenses);
  }
  return _withCash(a, 30000000);
}

Map<String, PublicDemoSummerBonusPlan> _all(
  PublicDemoAggregate a,
  PublicDemoSummerBonusPlan plan,
) => {for (final m in a.bonusMembers) m.id: plan};

void main() {
  group('PublicDemoBonus rules', () {
    test('賞与の月は7月と12月（2年目も同じ）', () {
      expect(PublicDemoBonus.isBonusMonth(7), isTrue);
      expect(PublicDemoBonus.isBonusMonth(12), isTrue);
      expect(PublicDemoBonus.isBonusMonth(8), isFalse);
      expect(PublicDemoBonus.isBonusMonth(19), isTrue); // 2年目の7月
      expect(PublicDemoBonus.isBonusMonth(24), isTrue); // 2年目の12月
      expect(PublicDemoBonus.isBonusMonth(25), isFalse);
    });

    test('4択は増額1.5・標準1・減額0.5・なし0か月分', () {
      expect(PublicDemoBonus.choices.map((p) => p.months), [
        1.5,
        1.0,
        0.5,
        0.0,
      ]);
    });

    test('活躍した人の増額は大きく上がり、活躍したのに減額・なしは大きく下がる', () {
      int d(PublicDemoSummerBonusPlan plan, PublicDemoBonusStanding standing) =>
          PublicDemoBonus.satisfactionDeltaFor(
            plan: plan,
            standing: standing,
            fortune: PublicDemoBonusFortune.thin,
          );
      const raise = PublicDemoSummerBonusPlan.oneAndHalf;
      const std = PublicDemoSummerBonusPlan.one;
      const cut = PublicDemoSummerBonusPlan.half;
      const none = PublicDemoSummerBonusPlan.none;
      expect(
        d(raise, PublicDemoBonusStanding.standout),
        greaterThanOrEqualTo(10),
      );
      expect(
        d(raise, PublicDemoBonusStanding.standout),
        greaterThan(d(raise, PublicDemoBonusStanding.weak)),
      );
      expect(d(std, PublicDemoBonusStanding.steady), greaterThan(0));
      expect(
        d(cut, PublicDemoBonusStanding.standout),
        lessThan(d(cut, PublicDemoBonusStanding.weak)),
      );
      expect(d(none, PublicDemoBonusStanding.standout), lessThanOrEqualTo(-12));
      expect(
        d(none, PublicDemoBonusStanding.standout),
        lessThan(d(cut, PublicDemoBonusStanding.standout)),
      );
    });

    test('業績が悪い期の減額は下がり幅が小さく、業績が良いのに減らすと大きく下がる', () {
      int d(PublicDemoBonusFortune fortune) =>
          PublicDemoBonus.satisfactionDeltaFor(
            plan: PublicDemoSummerBonusPlan.half,
            standing: PublicDemoBonusStanding.steady,
            fortune: fortune,
          );
      expect(
        d(PublicDemoBonusFortune.loss).abs(),
        lessThan(d(PublicDemoBonusFortune.thin).abs()),
      );
      expect(
        d(PublicDemoBonusFortune.strong).abs(),
        greaterThan(d(PublicDemoBonusFortune.thin).abs()),
      );
      // 増額・標準は業績で変わらない.
      for (final plan in [
        PublicDemoSummerBonusPlan.oneAndHalf,
        PublicDemoSummerBonusPlan.one,
      ]) {
        expect(
          PublicDemoBonus.satisfactionDeltaFor(
            plan: plan,
            standing: PublicDemoBonusStanding.steady,
            fortune: PublicDemoBonusFortune.loss,
          ),
          PublicDemoBonus.satisfactionDeltaFor(
            plan: plan,
            standing: PublicDemoBonusStanding.steady,
            fortune: PublicDemoBonusFortune.strong,
          ),
        );
      }
    });

    test('年収を安く約束した人ほど、減額で下がりやすい', () {
      int d(int cheap) => PublicDemoBonus.satisfactionDeltaFor(
        plan: PublicDemoSummerBonusPlan.half,
        standing: PublicDemoBonusStanding.steady,
        fortune: PublicDemoBonusFortune.thin,
        cheapPercent: cheap,
      );
      expect(d(85).abs(), greaterThan(d(95).abs()));
      expect(d(95).abs(), greaterThan(d(100).abs()));
      expect(d(120), d(100));
    });

    test('活躍の1行は参画・単価・契約更新・面談・待機・トラブルから作る', () {
      const worked = PublicDemoBonusRecord(
        worked: 6,
        rateSum: 6 * 900000,
        renewals: 1,
      );
      expect(PublicDemoBonus.lineFor(worked), '平均単価90万円・期内6か月参画・契約更新1回');
      // 参画中は、ホームと同じ今の単価を出す.
      expect(
        PublicDemoBonus.lineFor(worked, currentRate: 690000),
        '今の単価69万円・期内6か月参画・契約更新1回',
      );
      expect(
        PublicDemoBonus.lineFor(const PublicDemoBonusRecord(waits: 3)),
        '待機が3か月続いた',
      );
      final streak = const PublicDemoBonusRecord()
          .withInterview(passed: true)
          .withInterview(passed: true)
          .withInterview(passed: true);
      expect(PublicDemoBonus.lineFor(streak), '面談合格3件');
      expect(
        PublicDemoBonus.lineFor(const PublicDemoBonusRecord()),
        'この期の目立った動きはなかった',
      );
      expect(
        PublicDemoBonus.standingOf(worked),
        PublicDemoBonusStanding.standout,
      );
      expect(
        PublicDemoBonus.standingOf(const PublicDemoBonusRecord(waits: 3)),
        PublicDemoBonusStanding.weak,
      );
      expect(
        PublicDemoBonus.standingOf(
          const PublicDemoBonusRecord(worked: 3, rateSum: 3 * 700000),
        ),
        PublicDemoBonusStanding.steady,
      );
      // 面談の連続合格は、不合格で途切れる.
      final broken = streak.withInterview(passed: false);
      expect(broken.runStreak, 0);
      expect(broken.bestStreak, 3);
    });

    test('初期値は全員標準. 業績が悪い期の活躍していない人だけ減額の提案', () {
      for (final standing in PublicDemoBonusStanding.values) {
        expect(
          PublicDemoBonus.suggestedPlan(
            standing: standing,
            fortune: PublicDemoBonusFortune.thin,
          ),
          PublicDemoSummerBonusPlan.one,
        );
      }
      expect(
        PublicDemoBonus.suggestedPlan(
          standing: PublicDemoBonusStanding.weak,
          fortune: PublicDemoBonusFortune.loss,
        ),
        PublicDemoSummerBonusPlan.half,
      );
      expect(
        PublicDemoBonus.suggestedPlan(
          standing: PublicDemoBonusStanding.standout,
          fortune: PublicDemoBonusFortune.loss,
        ),
        PublicDemoSummerBonusPlan.one,
      );
    });

    test('待機が長かった人への増額は全体に小さく響き、連続の減額は評判を下げる', () {
      final outcome = PublicDemoBonus.resolve(
        decision: const {
          'a': PublicDemoSummerBonusPlan.oneAndHalf,
          'b': PublicDemoSummerBonusPlan.half,
        },
        records: const {
          'a': PublicDemoBonusRecord(waits: 4),
          'b': PublicDemoBonusRecord(worked: 4, rateSum: 4 * 700000),
        },
        lastLevels: const {'b': 'none'},
        fortune: PublicDemoBonusFortune.thin,
        cheapPercents: const {'a': 100, 'b': 80},
      );
      expect(outcome.spillover, -1);
      expect(outcome.consecutiveCuts, 1);
      expect(outcome.reputation, lessThan(0));
      // 安く約束した人への減額は退職予兆へ.
      expect(outcome.deltas['b'], lessThan(0));
    });

    test('1回目の減額・なしは口コミで少しだけ評判が下がる（連続の大きな低下はない）', () {
      final outcome = PublicDemoBonus.resolve(
        decision: const {'b': PublicDemoSummerBonusPlan.none},
        records: const {},
        lastLevels: const {'b': 'one'},
        fortune: PublicDemoBonusFortune.thin,
        cheapPercents: const {},
      );
      expect(outcome.consecutiveCuts, 0);
      expect(outcome.reputation, -PublicDemoBonus.noneWordOfMouth);
    });

    test('活躍した人への増額は評判が少し上がり、赤字の期の口コミは小さい', () {
      const heavy = PublicDemoBonusRecord(
        worked: 6,
        rateSum: 5400000,
        renewals: 2,
        passes: 3,
      );
      final raised = PublicDemoBonus.resolve(
        decision: const {'a': PublicDemoSummerBonusPlan.oneAndHalf},
        records: const {'a': heavy},
        lastLevels: const {},
        fortune: PublicDemoBonusFortune.thin,
        cheapPercents: const {},
      );
      expect(raised.reputation, PublicDemoBonus.raiseWordOfMouth);
      PublicDemoBonusOutcome cut(PublicDemoBonusFortune f) =>
          PublicDemoBonus.resolve(
            decision: const {'b': PublicDemoSummerBonusPlan.none},
            records: const {},
            lastLevels: const {},
            fortune: f,
            cheapPercents: const {},
          );
      expect(
        cut(PublicDemoBonusFortune.loss).reputation.abs(),
        lessThan(cut(PublicDemoBonusFortune.strong).reputation.abs()),
      );
    });
  });

  group('PublicDemoBonusState の保存', () {
    test('空ならセーブに書かず、書いたものは同じに読み戻せる', () {
      expect(PublicDemoBonusState.empty.toJson(), isEmpty);
      final state =
          const PublicDemoBonusState(
                periodProfit: -1200000,
                lastLevels: {'eng-01': 'half'},
              )
              .withRecord(
                'eng-01',
                const PublicDemoBonusRecord(
                  worked: 2,
                  rateSum: 1600000,
                  waits: 1,
                ),
              )
              .withDecision(7, const {
                'eng-01': PublicDemoSummerBonusPlan.oneAndHalf,
              });
      final back = PublicDemoBonusState.fromJson(state.toJson());
      expect(back.toJson(), state.toJson());
      expect(back.periodProfit, -1200000);
      expect(back.recordOf('eng-01').worked, 2);
      expect(
        back.decisionIn(7)!['eng-01'],
        PublicDemoSummerBonusPlan.oneAndHalf,
      );
      expect(back.decisionIn(12), isNull);
    });
  });

  group('7月と12月の強制イベント', () {
    test('7月は決めるまで月次ガードが止め、決めると外れる', () {
      final july = _toJuly();
      expect(july.state.month, 7);
      expect(july.bonusDecisionPending, isTrue);
      final items = PublicDemoMonthGuard.evaluate(
        month: july.state.month,
        monthCloseApplicable: true,
        summerBonusDecisionConfirmed: july.state.bonusDecisionConfirmed,
      );
      expect(items.single.id, PublicDemoMonthGuard.summerBonusDecisionItemId);
      final decided = july.confirmBonusAssessment(
        _all(july, PublicDemoSummerBonusPlan.one),
      );
      expect(decided.bonusDecisionPending, isFalse);
      expect(decided.state.bonusDecisionConfirmed, isTrue);
    });

    test('12月も決めるまで止まる（冬の賞与）', () {
      final december = _toDecember();
      expect(december.state.month, 12);
      expect(december.bonusDecisionPending, isTrue);
      final items = PublicDemoMonthGuard.evaluate(
        month: 12,
        monthCloseApplicable: true,
        summerBonusDecisionConfirmed: december.state.bonusDecisionConfirmed,
      );
      expect(items.single.id, PublicDemoMonthGuard.winterBonusDecisionItemId);
    });

    test('メンバーごとの総額と支払い後の現金見込みが、決めた査定で変わる', () {
      final july = _toJuly();
      final members = july.bonusMembers;
      expect(members, isNotEmpty);
      final standard = _all(july, PublicDemoSummerBonusPlan.one);
      final raised = _all(july, PublicDemoSummerBonusPlan.oneAndHalf);
      final none = _all(july, PublicDemoSummerBonusPlan.none);
      final salaries = members.fold<int>(0, (n, m) => n + m.monthlySalary);
      expect(july.bonusTotalOf(standard), salaries);
      expect(july.bonusTotalOf(raised), (salaries * 1.5).round());
      expect(july.bonusTotalOf(none), 0);
      expect(
        july.previewBonus(raised).projectedCash,
        lessThan(july.previewBonus(standard).projectedCash),
      );
      expect(
        july.previewBonus(none).projectedCash,
        july.previewBonus(standard).projectedCash + salaries,
      );
      // 1人だけ増額すると、その人の差額だけ増える.
      final one = {
        ...standard,
        members.first.id: PublicDemoSummerBonusPlan.oneAndHalf,
      };
      expect(
        july.bonusTotalOf(one) - july.bonusTotalOf(standard),
        (members.first.monthlySalary * 0.5).round(),
      );
    });

    test('現金が足りない査定は決められないが、なしは現金マイナスでも決められる', () {
      final july = _toJuly();
      final poor = PublicDemoAggregate.initial(
        runSeed: 11,
      ).closeApril(monthlyExpenses: 0).closeMay(week: 9, monthlyExpenses: 0);
      var a = poor.closeJune(
        assignedInJuly: 0,
        monthlyExpenses: poor.monthEndExpenses,
      );
      final json = a.toJson();
      a = PublicDemoAggregate.fromJson({
        ...json,
        'state': {...(json['state'] as Map<String, dynamic>), 'cash': 100000},
      });
      expect(
        a.previewBonus(_all(a, PublicDemoSummerBonusPlan.one)).isEligible,
        isFalse,
      );
      expect(
        a
            .confirmBonusAssessment(_all(a, PublicDemoSummerBonusPlan.one))
            .bonusDecisionPending,
        isTrue,
      );
      expect(
        a.previewBonus(_all(a, PublicDemoSummerBonusPlan.none)).isEligible,
        isTrue,
      );
      final none = a.confirmBonusAssessment(
        _all(a, PublicDemoSummerBonusPlan.none),
      );
      expect(none.bonusDecisionPending, isFalse);
      expect(july.bonusDecisionPending, isTrue);
    });

    test('7月に決めた査定の総額が支払われ、期の記録が空に戻る', () {
      final july = _toJuly();
      final plans = _all(july, PublicDemoSummerBonusPlan.oneAndHalf);
      final total = july.bonusTotalOf(plans);
      final decided = july.confirmBonusAssessment(plans);
      expect(decided.assessedBonusAmount, total);
      final closed = decided.closeJuly(
        monthlyExpenses: decided.monthEndExpenses,
      );
      expect(closed.state.month, 8);
      expect(closed.state.summerBonusPaidAmount, total);
      expect(closed.state.latestMonthlyCashFlow!.bonusPaid, total);
      expect(
        closed.management.bonus.records.values.every((r) => r.worked == 0),
        isTrue,
      );
      expect(closed.management.bonus.lastLevels.values.toSet(), {
        PublicDemoSummerBonusPlan.oneAndHalf.name,
      });
    });

    test('12月に決めた査定の総額が12月の締めで払われる', () {
      final december = _toDecember();
      final plans = _all(december, PublicDemoSummerBonusPlan.one);
      final total = december.bonusTotalOf(plans);
      final decided = december.confirmBonusAssessment(plans);
      final closed = decided.closeOrdinaryMonth(
        monthlyExpenses: decided.monthEndExpenses,
      );
      expect(closed.state.month, 13);
      expect(closed.state.latestMonthlyCashFlow!.bonusPaid, total);
      final none = december
          .confirmBonusAssessment(
            _all(december, PublicDemoSummerBonusPlan.none),
          )
          .closeOrdinaryMonth(monthlyExpenses: december.monthEndExpenses);
      expect(none.state.latestMonthlyCashFlow!.bonusPaid, 0);
      expect(none.state.cash - closed.state.cash, total);
    });

    test('標準は満足度を上げ、全員なしは下げる（活躍した人ほど差が出る）', () {
      final july = _toJuly();
      int sat(PublicDemoAggregate a, String id) =>
          a.satisfactionByEngineerId[id] ?? 50;
      final std = july
          .confirmBonusAssessment(_all(july, PublicDemoSummerBonusPlan.one))
          .closeJuly(monthlyExpenses: 0);
      final none = july
          .confirmBonusAssessment(_all(july, PublicDemoSummerBonusPlan.none))
          .closeJuly(monthlyExpenses: 0);
      final id = july.bonusMembers.first.id;
      expect(sat(std, id), greaterThan(sat(none, id)));
    });

    test('2回続けて全員なしにすると、評判が下がる', () {
      var a = _withCash(_toJuly(), 30000000);
      a = a
          .confirmBonusAssessment(_all(a, PublicDemoSummerBonusPlan.none))
          .closeJuly(monthlyExpenses: 0);
      final afterFirst = a.management.reputation;
      while (a.state.month < 12) {
        a = _withCash(a, 30000000);
        a = a.closeOrdinaryMonth(monthlyExpenses: a.monthEndExpenses);
      }
      final before = a.management.reputation;
      a = a
          .confirmBonusAssessment(_all(a, PublicDemoSummerBonusPlan.none))
          .closeOrdinaryMonth(monthlyExpenses: a.monthEndExpenses);
      expect(a.management.reputation, lessThan(before));
      expect(afterFirst, greaterThanOrEqualTo(0));
    });

    test('査定を決めたセーブは、読み戻しても同じ', () {
      final july = _toJuly().confirmBonusAssessment(
        _all(_toJuly(), PublicDemoSummerBonusPlan.oneAndHalf),
      );
      const codec = PublicDemoSaveCodec();
      final back = codec.decode(codec.encode(july))!;
      expect(back.management.bonus.toJson(), july.management.bonus.toJson());
      expect(back.state.bonusDecisionConfirmed, isTrue);
    });
  });
}
