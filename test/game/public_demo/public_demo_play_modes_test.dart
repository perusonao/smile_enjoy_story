import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode_result.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_position.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 製品版3モード（年数を決める／目的達成／破産まで）と調整5件
/// （Owner決定 2026-12-18）. 1年目の体験版は変えない.
void main() {
  const codec = PublicDemoSaveCodec();

  PublicDemoState stateIn(PublicDemoPlayMode mode, int month) =>
      PublicDemoState.aprilStart().withPlayMode(mode).copyWith(month: month);

  group('暦（絶対月）', () {
    test('1年目は4〜15、2年目は16〜27', () {
      expect(PublicDemoCalendar.yearOf(4), 1);
      expect(PublicDemoCalendar.yearOf(15), 1);
      expect(PublicDemoCalendar.yearOf(16), 2);
      expect(PublicDemoCalendar.yearOf(27), 2);
      expect(PublicDemoCalendar.yearOf(28), 3);
      expect(PublicDemoCalendar.monthOfYear(16), 4);
      expect(PublicDemoCalendar.monthOfYear(27), 15);
      expect(PublicDemoCalendar.calendarMonth(16), 4);
      expect(PublicDemoCalendar.calendarMonth(26), 2);
      expect(PublicDemoCalendar.isFiscalYearEnd(27), isTrue);
      expect(PublicDemoCalendar.isFiscalYearEnd(26), isFalse);
      expect(PublicDemoCalendar.lastMonthOfYear(3), 39);
      expect(PublicDemoCalendar.monthFor(year: 2, inYear: 9), 21);
    });
  });

  group('遊び方', () {
    test('体験版は今までどおり3月（15）で終わる', () {
      expect(PublicDemoPlayMode.trial.runEndMonth, 15);
      expect(PublicDemoPlayMode.trial.isProduct, isFalse);
      expect(PublicDemoAggregate.start().state.playMode.isTrial, isTrue);
    });

    test('年数・目的達成・破産までの最後の月', () {
      expect(PublicDemoPlayMode.fixedYears(1).runEndMonth, 15);
      expect(PublicDemoPlayMode.fixedYears(2).runEndMonth, 27);
      expect(PublicDemoPlayMode.fixedYears(3).runEndMonth, 39);
      expect(
        PublicDemoPlayMode.goal(PublicDemoGoalLevel.main).runEndMonth,
        PublicDemoCalendar.lastMonthOfYear(PublicDemoPlayMode.goalMaxYears),
      );
      expect(
        PublicDemoPlayMode.untilBankruptcy().runEndMonth,
        PublicDemoCalendar.lastMonthOfYear(
          PublicDemoPlayMode.untilBankruptcyMaxYears,
        ),
      );
    });

    test('目的達成の目標は入門2200万・本命2700万・挑戦3700万', () {
      expect(
        [for (final g in PublicDemoGoalLevel.values) g.targetValue],
        [22000000, 27000000, 37000000],
      );
    });

    test('JSON で往復し、無いときは体験版', () {
      for (final mode in [
        PublicDemoPlayMode.fixedYears(2),
        PublicDemoPlayMode.fixedYears(3),
        PublicDemoPlayMode.goal(PublicDemoGoalLevel.challenge),
        PublicDemoPlayMode.untilBankruptcy(),
      ]) {
        expect(PublicDemoPlayMode.fromJson(mode.toJson()), mode);
      }
      expect(PublicDemoPlayMode.fromJson(null), PublicDemoPlayMode.trial);
      expect(PublicDemoPlayMode.fromJson('bad'), PublicDemoPlayMode.trial);
    });
  });

  group('調整5: 称号と目標の年数別の閾値', () {
    test('2年目S3200万、3年目S6200万、全ての線は緩和前から300万円下げる', () {
      expect(PublicDemoCompanyTitle.sThresholdForYear(1), 12000000);
      expect(PublicDemoCompanyTitle.sThresholdForYear(2), 32000000);
      expect(PublicDemoCompanyTitle.sThresholdForYear(3), 62000000);
      expect(
        PublicDemoCompanyTitle.forYearValue(32000000, year: 2),
        PublicDemoCompanyTitle.s,
      );
      expect(
        PublicDemoCompanyTitle.forYearValue(25000000, year: 2),
        PublicDemoCompanyTitle.a,
      );
      expect(
        PublicDemoCompanyTitle.forYearValue(36000000, year: 3),
        PublicDemoCompanyTitle.b,
      );
      expect(
        PublicDemoCompanyTitle.forYearValue(22000000, year: 3),
        PublicDemoCompanyTitle.d,
      );
    });

    test('後半の緩和: 5年目までは3,000万円ずつ、6年目からは2,500万円ずつ', () {
      expect(PublicDemoCompanyTitle.sThresholdForYear(4), 92000000);
      expect(PublicDemoCompanyTitle.sThresholdForYear(5), 122000000);
      expect(PublicDemoCompanyTitle.sThresholdForYear(6), 147000000);
      expect(PublicDemoCompanyTitle.sThresholdForYear(10), 247000000);
      expect(
        PublicDemoCompanyTitle.forYearValue(247000000, year: 10),
        PublicDemoCompanyTitle.s,
      );
      expect(
        PublicDemoCompanyTitle.forYearValue(246999999, year: 10),
        PublicDemoCompanyTitle.a,
      );
    });

    test('1年目はS1200・A900・B600・C300万円', () {
      for (final value in [0, 3000000, 6000000, 9000000, 12000000]) {
        expect(
          PublicDemoCompanyTitle.forYearValue(value, year: 1),
          PublicDemoCompanyTitle.forValue(value),
        );
      }
    });

    test('目的達成は早いほど上（2年以内S、3年A、4年B、5年C、未達D）', () {
      expect(PublicDemoCompanyTitle.forGoalYears(2), PublicDemoCompanyTitle.s);
      expect(PublicDemoCompanyTitle.forGoalYears(3), PublicDemoCompanyTitle.a);
      expect(PublicDemoCompanyTitle.forGoalYears(4), PublicDemoCompanyTitle.b);
      expect(PublicDemoCompanyTitle.forGoalYears(5), PublicDemoCompanyTitle.c);
      expect(
        PublicDemoCompanyTitle.forGoalYears(null),
        PublicDemoCompanyTitle.d,
      );
    });

    test('結果の1行は体験版では出さない', () {
      final trial = PublicDemoState.aprilStart();
      expect(PublicDemoPlayModeResult.progressLine(trial, 0), isNull);
      expect(PublicDemoPlayModeResult.finalLine(trial, 0), isNull);
      expect(PublicDemoPlayModeResult.yearEndLine(trial, 15), isNull);
      final twoYears = stateIn(PublicDemoPlayMode.fixedYears(2), 20);
      expect(
        PublicDemoPlayModeResult.progressLine(twoYears, 0),
        contains('2/2年目'),
      );
      expect(PublicDemoPlayModeResult.finalLine(twoYears, 0), isNull);
    });
  });

  group('調整3: 破産までの2年目から', () {
    test('退職の上限は年度ごと、破産までは2年目から外れる', () {
      const lastYear = PublicDemoDeparture(
        engineerId: 'a',
        name: 'A',
        month: 10,
        monthlySalary: 300000,
        wasFounder: false,
      );
      const thisYear = PublicDemoDeparture(
        engineerId: 'b',
        name: 'B',
        month: 17,
        monthlySalary: 300000,
        wasFounder: false,
      );
      final fixed = stateIn(PublicDemoPlayMode.fixedYears(3), 18);
      final bankruptcy = stateIn(PublicDemoPlayMode.untilBankruptcy(), 18);
      expect(
        PublicDemoSatisfaction.departureCapReached(
          state: fixed,
          departures: const [lastYear],
          month: 18,
        ),
        isFalse,
        reason: '1年目の退職は2年目の上限に数えない',
      );
      expect(
        PublicDemoSatisfaction.departureCapReached(
          state: fixed,
          departures: const [lastYear, thisYear],
          month: 18,
        ),
        isTrue,
      );
      expect(
        PublicDemoSatisfaction.departureCapReached(
          state: bankruptcy,
          departures: const [lastYear, thisYear],
          month: 18,
        ),
        isFalse,
      );
      expect(
        PublicDemoSatisfaction.departureCapReached(
          state: stateIn(PublicDemoPlayMode.untilBankruptcy(), 10),
          departures: const [lastYear],
          month: 10,
        ),
        isTrue,
        reason: '破産までも1年目は上限あり',
      );
    });

    test('給与の相場は年ごとに上がる（破産までの2年目から）', () {
      expect(
        PublicDemoSatisfaction.expectationRaisePercentFor(
          stateIn(PublicDemoPlayMode.untilBankruptcy(), 10),
        ),
        0,
      );
      expect(
        PublicDemoSatisfaction.expectationRaisePercentFor(
          stateIn(PublicDemoPlayMode.untilBankruptcy(), 30),
        ),
        10,
      );
      expect(
        PublicDemoSatisfaction.expectationRaisePercentFor(
          stateIn(PublicDemoPlayMode.fixedYears(3), 30),
        ),
        0,
      );
      expect(
        PublicDemoSatisfaction.marketSalaryFor(3, raisePercent: 10),
        greaterThan(PublicDemoSatisfaction.marketSalaryFor(3)),
      );
    });

    test('イベントの金額は年ごとに大きくなる（融資の元金は変えない）', () {
      expect(
        PublicDemoRandomEvent.moneyScalePercentFor(
          stateIn(PublicDemoPlayMode.untilBankruptcy(), 10),
        ),
        100,
      );
      final year3 = stateIn(PublicDemoPlayMode.untilBankruptcy(), 30);
      expect(PublicDemoRandomEvent.moneyScalePercentFor(year3), 150);
      expect(
        PublicDemoRandomEvent.moneyScalePercentFor(
          stateIn(PublicDemoPlayMode.fixedYears(3), 30),
        ),
        100,
      );
      final scaled = PublicDemoRandomEvent.scaledEffect(
        const PublicDemoRandomEventEffect(
          text: '修理代を払った',
          cashAtClose: -200000,
          loan: 1000000,
        ),
        150,
      );
      expect(scaled.cashAtClose, -300000);
      expect(scaled.loan, 1000000);
      expect(scaled.text, contains('150%'));
      final option = PublicDemoRandomEvent.scaledOption(
        const PublicDemoRandomEventOption(
          id: 'pay',
          label: '払う',
          outcome: '',
          cost: 100000,
        ),
        150,
      );
      expect(option.cost, 150000);
    });
  });

  group('調整4: 営業2人目かマネージャー', () {
    test('1年目と体験版では雇えない', () {
      expect(
        PublicDemoSecondStaff.blockerFor(PublicDemoState.aprilStart()),
        isNotNull,
      );
      expect(
        PublicDemoSecondStaff.blockerFor(
          stateIn(PublicDemoPlayMode.fixedYears(2), 10),
        ),
        isNotNull,
      );
    });

    test('2年目に雇うと翌月から行動+2、人件費がかかり、セーブで残る', () {
      PublicDemoAggregate? year2;
      PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.standard,
        playMode: PublicDemoPlayMode.fixedYears(2),
        onMonthStart: (aggregate) {
          if (aggregate.state.month == 17) year2 ??= aggregate;
        },
      );
      expect(year2, isNotNull);
      final before = year2!;
      expect(PublicDemoSecondStaff.canHire(before.state), isTrue);
      for (final kind in PublicDemoSecondStaffKind.values) {
        final hired = before.hireSecondStaff(kind);
        expect(hired, isNot(same(before)));
        expect(hired.management.secondStaffKind, kind);
        expect(
          PublicDemoSalesRep.salesCapacityFor(hired.state, month: 18),
          PublicDemoSalesRep.salesCapacityFor(before.state, month: 18) + 2,
        );
        expect(
          PublicDemoSalesRep.salesCapacityFor(hired.state, month: 17),
          PublicDemoSalesRep.salesCapacityFor(before.state, month: 17),
          reason: '雇った月はまだ動かない',
        );
        expect(
          PublicDemoSecondStaff.laborCostIn(hired.state, 18),
          greaterThan(0),
        );
        expect(PublicDemoSecondStaff.canHire(hired.state), isFalse);
        expect(hired.hireSecondStaff(kind), same(hired));
        final restored = codec.decode(codec.encode(hired));
        expect(restored, isNotNull);
        expect(restored!.management.secondStaffKind, kind);
        expect(codec.encode(restored), codec.encode(hired));
      }
    });
  });

  group('調整1: 直契約・プライム帯', () {
    test('帯は100〜110万円（PM）、Lv4、2年目から', () {
      expect(PublicDemoPosition.pm.minRate, 1000000);
      expect(PublicDemoPosition.pm.maxRate, 1100000);
      expect(PublicDemoPosition.pm.requiredLevel, 4);
      expect(PublicDemoPosition.pm.availableFromMonth, 16);
      expect(PublicDemoPosition.pmCompanyHeadcount, 8);
      expect(PublicDemoPosition.pmLevel4Count, 2);
    });

    test('1年目は開かない、2年目は8名とLv4が2名で開く', () {
      final year1 = PublicDemoAggregate.start(
        playMode: PublicDemoPlayMode.fixedYears(2),
      );
      expect(year1.directPrimeLockReason, '2年目から');
      expect(
        PublicDemoAggregate.start().directPrimeLockReason,
        '2年目から',
        reason: '体験版には出ない',
      );
      PublicDemoAggregate? year2;
      PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.standard,
        playMode: PublicDemoPlayMode.fixedYears(2),
        onMonthStart: (aggregate) {
          if (aggregate.state.month == 17) year2 ??= aggregate;
        },
      );
      final reason = year2!.directPrimeLockReason;
      if (year2!.workflow.engineers.length < 8) {
        expect(reason, 'エンジニア8名以上で開く');
      } else if (year2!.level4EngineerCount < 2) {
        expect(reason, 'Lv4が2名そろうと開く');
      } else {
        expect(reason, isNull);
      }
      expect(year2!.directPrimeOpen, reason == null);
    });
  });

  group('1年目は変わらない', () {
    test('体験版の周回は3月で終わり、2年目に入らない', () {
      final result = PublicDemoStrategyBot.run(
        1,
        PublicDemoStrategyPolicy.standard,
      );
      expect(result.finalAggregate.state.month, lessThanOrEqualTo(15));
      expect(result.finalAggregate.state.playMode.isTrial, isTrue);
    });

    test('古いセーブ（playMode なし）は体験版として読む', () {
      final aggregate = PublicDemoAggregate.start();
      final raw = codec.encode(aggregate);
      expect(raw.contains('playMode'), isFalse);
      final restored = codec.decode(raw);
      expect(restored!.state.playMode, PublicDemoPlayMode.trial);
    });
  });

  group('複数年の周回', () {
    test('2年モードは2年目の3月まで進み、毎月のセーブが読める', () {
      var monthsSeen = 0;
      final result = PublicDemoStrategyBot.run(
        2,
        PublicDemoStrategyPolicy.growthWithLoan,
        playMode: PublicDemoPlayMode.fixedYears(2),
        onMonthStart: (aggregate) {
          monthsSeen++;
          final raw = codec.encode(aggregate);
          final restored = codec.decode(raw);
          expect(restored, isNotNull, reason: 'month ${aggregate.state.month}');
          expect(codec.encode(restored!), raw);
        },
      );
      final state = result.finalAggregate.state;
      if (result.reachedMarch) {
        expect(state.month, 27);
        expect(state.fiscalYearCompleted, isTrue);
        expect(state.playMode.yearValues.length, 2);
        expect(
          PublicDemoPlayModeResult.finalLine(
            state,
            result.finalAggregate.enterpriseValue.value,
          ),
          contains('2年プレイの結果'),
        );
      } else {
        expect(state.financialStatus.isTerminal, isTrue);
      }
      expect(monthsSeen, greaterThan(12));
    });

    test('目的達成は届いた年の3月か、5年目の3月で終わる', () {
      for (var seed = 0; seed < 4; seed++) {
        final result = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          playMode: PublicDemoPlayMode.goal(PublicDemoGoalLevel.entry),
        );
        final aggregate = result.finalAggregate;
        final state = aggregate.state;
        if (state.financialStatus.isTerminal) continue;
        expect(PublicDemoCalendar.isFiscalYearEnd(state.month), isTrue);
        expect(state.fiscalYearCompleted, isTrue);
        final value = aggregate.enterpriseValue.value;
        if (state.year < PublicDemoPlayMode.goalMaxYears) {
          expect(
            value,
            greaterThanOrEqualTo(PublicDemoGoalLevel.entry.targetValue),
            reason: 'seed $seed: 5年目より前に終わるのは届いたときだけ',
          );
        }
        expect(
          PublicDemoPlayModeResult.finalTitle(state, value),
          value >= PublicDemoGoalLevel.entry.targetValue
              ? PublicDemoCompanyTitle.forGoalYears(state.year)
              : PublicDemoCompanyTitle.d,
        );
      }
    });

    test('複数年の周回で、ゲームが作るセーブはどの手のあとも読める', () {
      // 2年目以降に見つかった2つ（契約の終わる月の上限30、年をまたぐ
      // 契約の単価の幅）の回帰.
      for (final (seed, policy) in [
        (1, PublicDemoStrategyPolicy.growthWithLoan),
        (0, PublicDemoStrategyPolicy.growth),
      ]) {
        void check(PublicDemoAggregate aggregate) {
          final raw = codec.encode(aggregate);
          final restored = codec.decode(raw);
          expect(
            restored,
            isNotNull,
            reason: 'seed $seed ${policy.name} month ${aggregate.state.month}',
          );
          expect(codec.encode(restored!), raw);
        }

        PublicDemoStrategyBot.run(
          seed,
          policy,
          playMode: PublicDemoPlayMode.untilBankruptcy(),
          onStep: check,
        );
      }
    });

    test('破産までは資金が尽きるか、10年目の3月で終わる', () {
      final result = PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.standard,
        playMode: PublicDemoPlayMode.untilBankruptcy(),
      );
      final state = result.finalAggregate.state;
      expect(
        state.financialStatus.isTerminal ||
            state.month == PublicDemoPlayMode.untilBankruptcy().runEndMonth,
        isTrue,
        reason: 'ended at ${state.month}',
      );
      expect(state.year, greaterThanOrEqualTo(2));
    });
  });
}
