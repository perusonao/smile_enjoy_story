import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_event_arc.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_reputation.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 再設計 第4段階「ランダムイベント＋評判」.
void main() {
  /// Runs [policy] on [seed] and collects every month's aggregate right
  /// after the month opened (before the bot decides anything).
  List<PublicDemoAggregate> monthStarts(
    int seed,
    PublicDemoStrategyPolicy policy,
  ) {
    final starts = <PublicDemoAggregate>[];
    PublicDemoStrategyBot.run(seed, policy, onMonthStart: starts.add);
    return starts;
  }

  group('ランダムイベント', () {
    test('only in July, Aug, Sep, Nov, Dec and Feb; at most one a month; '
        'each kind at most once a year', () {
      for (var seed = 0; seed < 60; seed++) {
        final r = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
        );
        final events = r.finalAggregate.state.management.randomEvents;
        for (final entry in events.entries) {
          expect(
            PublicDemoRandomEvent.eventMonths,
            contains(entry.value.month),
          );
          expect(entry.key, '${entry.value.month}');
        }
        final kinds = events.values.map((e) => e.kind).toList();
        expect(kinds.toSet(), hasLength(kinds.length), reason: 'seed $seed');
      }
    });

    test('all kinds (the ten and the eight added on 2026-12-17) come up '
        'across seeds and strategies', () {
      final seen = <PublicDemoRandomEventKind>{};
      for (var seed = 0; seed < 120; seed++) {
        for (final policy in [
          PublicDemoStrategyPolicy.growthWithLoan,
          PublicDemoStrategyPolicy.standard,
        ]) {
          final events = PublicDemoStrategyBot.run(
            seed,
            policy,
          ).finalAggregate.state.management.randomEvents;
          seen.addAll(events.values.map((e) => e.kind));
        }
      }
      // 「取引先の倒産リスク」は、予兆つきの倒産に置き換えて抽選から外した.
      expect(
        seen,
        PublicDemoRandomEventKind.values.toSet()
          ..remove(PublicDemoRandomEventKind.clientBankruptcy),
      );
    });

    test('every event offers at most 3 options (4 for the events with a '
        'sign); an option that always works shows no success chance; a chance '
        'comes with its reason', () {
      for (var seed = 0; seed < 80; seed++) {
        for (final aggregate in monthStarts(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
        )) {
          if (aggregate.currentRandomEvent == null) continue;
          final options = aggregate.randomEventOptions;
          // 社員旅行（2026-12-20）は、お金が人数ぶんかかる.
          final isTrip =
              aggregate.currentRandomEvent!.kind ==
              PublicDemoRandomEventKind.companyTrip;
          // 兆候のある4件（2027-01-01）は、4択まで出す.
          expect(
            options.length,
            inInclusiveRange(
              1,
              PublicDemoEventArc.kinds.contains(
                    aggregate.currentRandomEvent!.kind,
                  )
                  ? 4
                  : 3,
            ),
          );
          for (final option in options) {
            if (option.chancePercent == null) {
              expect(option.chance, isNull);
              expect(option.failOutcome, isNull, reason: option.id);
            } else {
              expect(option.chanceReason, isNotNull, reason: option.id);
              expect(option.failOutcome, isNotNull, reason: option.id);
            }
            if (!isTrip) {
              expect(option.cost.abs(), lessThanOrEqualTo(300000));
            }
          }
        }
      }
    });

    test('a bad event left alone takes effect at the close (予算削減 → '
        '単価−3万円)', () {
      for (var seed = 0; seed < 300; seed++) {
        for (final aggregate in monthStarts(
          seed,
          PublicDemoStrategyPolicy.standard,
        )) {
          final event = aggregate.currentRandomEvent;
          if (event?.kind != PublicDemoRandomEventKind.budgetCut) continue;
          if (event!.month == 7) continue; // July closes with closeJuly.
          final id = event.clientEngineerId!;
          final assignment = aggregate.workflow.assignments.firstWhere(
            (a) => a.engineerId == id,
          );
          // Keep a renewal (which also moves the price) out of the check.
          if (assignment.contractEndMonth == event.month) continue;
          final before = assignment.monthlyRate!;
          final closed = aggregate.closeOrdinaryMonth(monthlyExpenses: 0);
          final after = closed.workflow.assignments
              .firstWhere((a) => a.engineerId == id)
              .monthlyRate!;
          expect(after, before - 30000);
          expect(
            closed.state.management.events.any(
              (e) =>
                  e.kind == PublicDemoManagementEventKind.randomEvent &&
                  e.month == event.month,
            ),
            isTrue,
          );
          return;
        }
      }
      fail('no 予算削減 found');
    });

    test('a decision is taken once, records its outcome, and money is '
        'settled at the close', () {
      for (var seed = 0; seed < 300; seed++) {
        for (final aggregate in monthStarts(
          seed,
          PublicDemoStrategyPolicy.standard,
        )) {
          final event = aggregate.currentRandomEvent;
          if (event?.kind != PublicDemoRandomEventKind.taxAdvice) continue;
          final decided = aggregate.chooseRandomEventOption('advisor');
          final month = aggregate.state.month;
          expect(decided.randomEventIsOpen, isFalse);
          expect(
            decided.state.management.randomEventChoiceFor(month),
            startsWith('advisor'),
          );
          // Paid at this close, received at March's.
          expect(decided.state.management.eventCashFor(month), 120000);
          expect(decided.state.management.eventCashFor(15), lessThan(0));
          expect(decided.state.cash, aggregate.state.cash);
          expect(
            decided.managementExpenseAdjustmentFor(month),
            greaterThan(aggregate.managementExpenseAdjustmentFor(month)),
          );
          // A second decision is a no-op.
          expect(
            identical(decided.chooseRandomEventOption('diy'), decided),
            isTrue,
          );
          return;
        }
      }
      fail('no 税理士の提案 found');
    });

    test('the extra loan is paid in at once and the save still loads', () {
      for (var seed = 0; seed < 400; seed++) {
        for (final aggregate in monthStarts(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
        )) {
          final event = aggregate.currentRandomEvent;
          if (event?.kind != PublicDemoRandomEventKind.extraLoan) continue;
          // 資金が足りないあいだは借りられない（既存の規則）. オフィス家賃で
          // 盤面が変わったので、借りられる月を選ぶ.
          if (aggregate.state.isFinanciallyRestricted) continue;
          final borrowed = aggregate.chooseRandomEventOption('borrow');
          expect(
            borrowed.state.cash,
            aggregate.state.cash + PublicDemoRandomEvent.extraLoanPrincipal,
          );
          expect(
            borrowed.state.foundingLoanBalance,
            aggregate.state.foundingLoanBalance +
                PublicDemoRandomEvent.extraLoanPrincipal,
          );
          const codec = PublicDemoSaveCodec();
          final restored = codec.decode(codec.encode(borrowed));
          expect(restored, isNotNull);
          expect(restored!.state.cash, borrowed.state.cash);
          expect(
            restored.state.management.randomEventChoiceFor(
              aggregate.state.month,
            ),
            'borrow',
          );
          return;
        }
      }
      fail('no 追加融資 found');
    });

    test('events, choices and reputation survive a save round trip', () {
      final r = PublicDemoStrategyBot.run(
        3,
        PublicDemoStrategyPolicy.growthWithLoan,
      );
      final m = r.finalAggregate.state.management;
      final restored = PublicDemoManagementState.fromJson(m.toJson());
      expect(restored.toJson(), m.toJson());
      expect(restored.reputation, m.reputation);
      expect(restored.randomEvents.length, m.randomEvents.length);
    });

    test('a stage-3 save (no stage-4 fields) writes no stage-4 keys', () {
      const m = PublicDemoManagementState.initial;
      final json = m.toJson();
      for (final key in [
        'reputation',
        'randomEvents',
        'randomEventChoices',
        'eventCash',
        'salaryPremiums',
      ]) {
        expect(json.containsKey(key), isFalse, reason: key);
      }
      expect(m.reputation, PublicDemoReputation.initial);
    });

    test('switched off, no event is drawn and the reputation stays at 50', () {
      PublicDemoStage4Rules.withRules(
        events: false,
        reputation: false,
        body: () {
          for (var seed = 0; seed < 20; seed++) {
            final m = PublicDemoStrategyBot.run(
              seed,
              PublicDemoStrategyPolicy.growthWithLoan,
            ).finalAggregate.state.management;
            expect(m.randomEvents, isEmpty);
            expect(m.reputation, 50);
          }
        },
      );
    });
  });

  group('評判', () {
    test('salary premium: ±0 at 50, +1万 per 10 down, capped −1万〜+3万', () {
      expect(PublicDemoReputation.salaryPremiumFor(50), 0);
      expect(PublicDemoReputation.salaryPremiumFor(40), 10000);
      expect(PublicDemoReputation.salaryPremiumFor(20), 30000);
      expect(PublicDemoReputation.salaryPremiumFor(0), 30000);
      expect(PublicDemoReputation.salaryPremiumFor(70), -10000);
    });

    test('a departure costs 10; low satisfaction costs up to 6; a calm '
        'month with high satisfaction adds 2', () {
      expect(
        PublicDemoReputation.monthlyDeltaFor(
          departures: 1,
          satisfaction: [60, 60],
        ),
        -10,
      );
      expect(
        PublicDemoReputation.monthlyDeltaFor(
          departures: 0,
          satisfaction: [10, 20, 30, 39, 80],
        ),
        -6,
      );
      expect(
        PublicDemoReputation.monthlyDeltaFor(
          departures: 0,
          satisfaction: [72, 75],
        ),
        2,
      );
    });

    test('a strategy that loses people ends the year with a lower '
        'reputation', () {
      var withCare = 0;
      var withoutCare = 0;
      const seeds = 60;
      for (var seed = 0; seed < seeds; seed++) {
        withCare += PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
        ).finalAggregate.state.management.reputation;
        withoutCare += PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan.withOneOnOne(false),
        ).finalAggregate.state.management.reputation;
      }
      expect(withCare, greaterThan(withoutCare));
    });
  });
}
