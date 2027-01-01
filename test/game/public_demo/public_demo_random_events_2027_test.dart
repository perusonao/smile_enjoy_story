import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_candidate_archetype.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_event_arc.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_troubles.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 兆候のある出来事4件（客先の単価改定・社員の副業相談・取引先の支払い遅延・
/// 採用市場の変化、2027-01-01）: 兆し・好転する亜種・同じ月に重ならないこと・
/// 選択肢のトレードオフ.
void main() {
  const rate = PublicDemoRandomEventKind.rateRevision;
  const side = PublicDemoRandomEventKind.sideJobRequest;
  const late = PublicDemoRandomEventKind.latePayment;
  const hiring = PublicDemoRandomEventKind.hiringMarket;
  const codec = PublicDemoSaveCodec();

  // 多数のシードを通して、各月の始まりの盤面を集める.
  final runs = <List<PublicDemoAggregate>>[];
  setUpAll(() {
    for (var seed = 0; seed < 300; seed++) {
      for (final policy in [
        PublicDemoStrategyPolicy.standard,
        PublicDemoStrategyPolicy.growthWithLoan,
      ]) {
        final months = <PublicDemoAggregate>[];
        PublicDemoStrategyBot.run(seed, policy, onMonthStart: months.add);
        runs.add(months);
      }
    }
  });

  Iterable<PublicDemoAggregate> all() => runs.expand((r) => r);

  /// 返事の前で行動が残っている盤面（[kind] の通常／好転）.
  PublicDemoAggregate board(
    PublicDemoRandomEventKind kind, {
    bool good = false,
    bool Function(PublicDemoAggregate)? where,
  }) => all().firstWhere(
    (a) =>
        a.currentRandomEvent?.kind == kind &&
        a.currentRandomEvent!.good == good &&
        a.randomEventIsOpen &&
        a.state.salesRemaining > 0 &&
        (where == null || where(a)),
    orElse: () => throw StateError('$kind good=$good の盤面がない'),
  );

  int? rateOf(PublicDemoAggregate a, String id) => a.workflow.assignments
      .where((r) => r.engineerId == id)
      .firstOrNull
      ?.monthlyRate;

  int cashShift(PublicDemoAggregate a, int month) =>
      a.state.management.eventCashFor(month);

  group('兆しと本番', () {
    test('each of the four comes only after its sign, the month before, '
        'about the same person or client', () {
      final seen = <PublicDemoRandomEventKind>{};
      for (final a in all()) {
        final event = a.currentRandomEvent;
        if (event == null ||
            !PublicDemoEventArc.kinds.contains(event.kind)) {
          continue;
        }
        seen.add(event.kind);
        final sign = a.state.management.eventSigns['${event.month - 1}'];
        expect(sign, isNotNull, reason: '${event.kind} ${event.month}');
        expect(sign!.kind, event.kind);
        expect(sign.eventMonth, event.month);
        expect(sign.targetId, event.targetId);
        expect(sign.clientEngineerId, event.clientEngineerId);
        expect(sign.prepared, event.prepared);
      }
      expect(seen, PublicDemoEventArc.kinds);
    });

    test('the sign is announced, names who it is about, and can be prepared '
        'for with one action', () {
      for (final kind in PublicDemoEventArc.kinds) {
        final a = all().firstWhere(
          (a) =>
              a.currentEventSign?.kind == kind &&
              !a.currentEventSign!.prepared &&
              a.state.salesRemaining > 0,
        );
        final sign = a.currentEventSign!;
        final text = a.eventSignText(sign);
        expect(
          a.state.management.events.any((e) => e.text == '気になる兆し：$text'),
          isTrue,
          reason: '$kind',
        );
        if (sign.targetId case final id?) {
          expect(
            text,
            contains(a.workflow.engineers.firstWhere((e) => e.id == id).name),
          );
        }
        if (sign.clientEngineerId case final id?) {
          expect(text, contains(a.assignmentPlaceOf(id)!.client));
        }
        final prepared = a.prepareForEventSign();
        expect(prepared.currentEventSign!.prepared, isTrue);
        expect(prepared.state.salesRemaining, a.state.salesRemaining - 1);
        expect(prepared.prepareForEventSign(), same(prepared));
      }
    });

    test('preparing makes the good variant come more often', () {
      var plain = 0;
      var prepared = 0;
      for (final a in all()) {
        final sign = a.currentEventSign;
        if (sign == null || sign.prepared || a.state.salesRemaining <= 0) {
          continue;
        }
        for (final (board, count) in [
          (a, false),
          (a.prepareForEventSign(), true),
        ]) {
          final next = board.closeMonthAsPlayed();
          if (next.currentRandomEvent?.good != true) continue;
          count ? prepared++ : plain++;
        }
        if (prepared > plain + 20) break;
      }
      expect(plain, greaterThan(0));
      expect(prepared, greaterThan(plain));
    });

    test('all four have a good variant', () {
      for (final kind in PublicDemoEventArc.kinds) {
        expect(
          all().any(
            (a) =>
                a.currentRandomEvent?.kind == kind &&
                a.currentRandomEvent!.good,
          ),
          isTrue,
          reason: '$kind',
        );
      }
    });
  });

  group('同じ月に重ならない', () {
    test('a month holds at most one of the four, sign or event, and each '
        'comes at most once a year', () {
      for (final months in runs) {
        final last = months.last.state.management;
        final arcEvents = {
          for (final e in last.randomEvents.values)
            if (PublicDemoEventArc.kinds.contains(e.kind)) e.month: e.kind,
        };
        for (final month in last.eventSigns.keys.map(int.parse)) {
          expect(arcEvents.containsKey(month), isFalse, reason: '$month');
        }
        final perYear = <(int, PublicDemoRandomEventKind), int>{};
        for (final s in last.eventSigns.values) {
          final key = (PublicDemoCalendar.yearOf(s.eventMonth), s.kind);
          perYear[key] = (perYear[key] ?? 0) + 1;
        }
        expect(perYear.values.where((n) => n > 1), isEmpty);
      }
    });

    test('the monthly lottery never draws the four on its own, and the '
        'company trip keeps November', () {
      for (final a in all()) {
        final event = a.currentRandomEvent;
        if (event == null) continue;
        if (PublicDemoEventArc.kinds.contains(event.kind)) {
          expect(
            PublicDemoEventArc.eventMonthsOfYear,
            contains(PublicDemoCalendar.monthOfYear(event.month)),
          );
        }
      }
    });
  });

  group('選択肢', () {
    test('each option says what it gains and costs, can be chosen, closed '
        'and survives a save', () {
      const expected = {
        (rate, false): ['accept', 'negotiate', 'withdraw'],
        (rate, true): ['accept', 'negotiate', 'withdraw'],
        (side, false): ['allow', 'conditional', 'forbid', 'allowance'],
        (side, true): ['allow', 'conditional', 'forbid', 'allowance'],
        (late, false): ['chase', 'installment', 'stop', 'loan'],
        (late, true): ['thank', 'askRaise'],
        (hiring, false): ['now', 'wait', 'care'],
        (hiring, true): ['now', 'wait', 'care'],
      };
      for (final entry in expected.entries) {
        final (kind, good) = entry.key;
        final a = board(kind, good: good);
        expect(
          [for (final o in a.randomEventOptions) o.id],
          entry.value,
          reason: '$kind good=$good',
        );
        expect(codec.decode(codec.encode(a)), isNotNull);
        for (final option in a.randomEventOptions) {
          final why = '$kind good=$good ${option.id}';
          expect(option.merit, isNotEmpty, reason: why);
          expect(option.demerit, isNotEmpty, reason: why);
          final chosen = a.chooseRandomEventOption(option.id);
          expect(chosen.randomEventIsOpen, isFalse, reason: why);
          final closed = chosen.closeMonthAsPlayed();
          expect(closed.state.month, a.state.month + 1, reason: why);
          expect(codec.decode(codec.encode(closed)), isNotNull, reason: why);
        }
        final ignored = a.closeMonthAsPlayed();
        expect(codec.decode(codec.encode(ignored)), isNotNull);
      }
    });

    test('単価改定: accepting locks the contract in at −1万, doing nothing '
        'does not extend it, withdrawing frees the person and closes the '
        'client for three months', () {
      final a = board(rate);
      final id = a.currentRandomEvent!.clientEngineerId!;
      final accepted = a.chooseRandomEventOption('accept').closeMonthAsPlayed();
      expect(rateOf(accepted, id), rateOf(a, id)! - 10000);
      int? endOf(PublicDemoAggregate x) => x.workflow.assignments
          .firstWhere((r) => r.engineerId == id)
          .contractEndMonth;
      final ignored = a.closeMonthAsPlayed();
      expect(endOf(accepted)!, greaterThan(endOf(ignored)!));
      expect(rateOf(ignored, id), rateOf(a, id)! - 10000);
      final withdrawn = a
          .chooseRandomEventOption('withdraw')
          .closeMonthAsPlayed();
      expect(
        withdrawn.workflow.assignedEngineerIds(month: withdrawn.state.month),
        isNot(contains(id)),
      );
      final clientId = a.currentRandomEvent!.clientId!;
      expect(
        PublicDemoEventArc.suspendedClientIds(
          withdrawn.state.management.randomEvents,
          withdrawn.state.management.randomEventChoices,
          withdrawn.state.month,
        ),
        {clientId},
      );
      final offered = {
        for (final c in withdrawn.projectCandidatesForMonth(
          withdrawn.state.month,
        ))
          c.client.id,
      };
      if (offered.length > 1) expect(offered, isNot(contains(clientId)));
    });

    test('副業相談: allowing (with or without rules) settles it; forbidding '
        'costs satisfaction and leaves the risk of doing it in secret', () {
      final a = board(side);
      final id = a.currentRandomEvent!.targetId!;
      bool declared(PublicDemoAggregate x) => x.state.management.troubles
          .markedIn(PublicDemoTroubles.markDeclared, id, x.state.month);
      for (final option in ['allow', 'conditional', 'allowance']) {
        expect(declared(a.chooseRandomEventOption(option)), isTrue);
      }
      final forbidden = a.chooseRandomEventOption('forbid');
      expect(declared(forbidden), isFalse);
      int sat(PublicDemoAggregate x) => x.satisfactionByEngineerId[id]!;
      expect(sat(forbidden), lessThan(sat(a)));
      expect(
        sat(a.chooseRandomEventOption('allow')),
        greaterThan(sat(a.chooseRandomEventOption('conditional'))),
      );
    });

    test('副業相談: the good variant feeds the skill back into the work', () {
      final a = board(
        side,
        good: true,
        where: (a) => a.workflow
            .assignedEngineerIds(month: a.state.month)
            .contains(a.currentRandomEvent!.targetId),
      );
      expect(a.randomEventEffectOf('allow', success: true)!.rate, {
        a.currentRandomEvent!.targetId!:
            PublicDemoRandomEvent.sideJobSkillRaise,
      });
    });

    test('支払い遅延: chase, installments, stopping and a short loan move '
        'the money differently', () {
      final a = board(late);
      final month = a.state.month;
      const amount = PublicDemoRandomEvent.latePaymentAmount;
      expect(cashShift(a, month), amount);
      expect(cashShift(a, month + 1), -amount);
      int now(String id) => cashShift(a.chooseRandomEventOption(id), month);
      int next(String id) =>
          cashShift(a.chooseRandomEventOption(id), month + 1);
      expect(now('installment'), amount ~/ 2);
      expect(next('installment'), -amount ~/ 2);
      expect(now('loan'), 0);
      expect(next('loan'), PublicDemoRandomEvent.shortLoanInterest);
      expect(now('stop'), 0);
      expect(next('stop'), 0);
      expect(
        a.randomEventEffectOf('stop', success: true)!.endContract,
        {a.currentRandomEvent!.clientEngineerId},
      );
      final chased = a.chooseRandomEventOption('chase');
      final failed = chased.state.management
          .randomEventChoiceFor(month)!
          .endsWith(PublicDemoRandomEvent.failSuffix);
      expect(cashShift(chased, month), failed ? amount : 0);
      expect(
        PublicDemoRandomEvent.moneyScalePercentOf(late, a.state),
        100,
      );
    });

    test('支払い遅延: the good variant pays next month\'s money early', () {
      final a = board(late, good: true);
      const amount = PublicDemoRandomEvent.latePaymentAmount;
      expect(cashShift(a, a.state.month), -amount);
      expect(cashShift(a, a.state.month + 1), amount);
    });

    test('採用市場: recruiting now brings a named candidate at today\'s '
        'salary; waiting gives the candidate up', () {
      final a = board(hiring);
      final key = a.currentRandomEvent!.archetypeKey!;
      final now = a.chooseRandomEventOption('now');
      expect(now.workflow.applicants.length, a.workflow.applicants.length + 1);
      final archetype = PublicDemoCandidateArchetype.all.firstWhere(
        (x) => x.key == key,
      );
      expect(
        now.workflow.applicants.last.requestedMonthlySalary,
        archetype.requestedMonthlySalary,
      );
      for (final option in ['wait', 'care']) {
        final chosen = a.chooseRandomEventOption(option);
        expect(chosen.workflow.applicants, a.workflow.applicants);
        expect(chosen.state.management.metArchetypes, contains(key));
      }
      expect(a.closeMonthAsPlayed().state.management.metArchetypes, [
        ...a.state.management.metArchetypes,
        key,
      ]);
    });

    test('採用市場: the good variant brings two candidates at once', () {
      final a = board(
        hiring,
        good: true,
        where: (a) => PublicDemoEventArc.openArchetypes(a.state).length > 1,
      );
      expect(
        a.chooseRandomEventOption('now').workflow.applicants.length,
        a.workflow.applicants.length + 2,
      );
    });

    test('採用市場: for three months afterwards, applicants ask 2万 more and '
        'there are more of them, more still after waiting', () {
      var waited = 0;
      var ignored = 0;
      var premiumChecked = 0;
      for (final a in all().where(
        (a) =>
            a.currentRandomEvent?.kind == hiring &&
            a.randomEventIsOpen &&
            a.state.salesRemaining > 0,
      )) {
        for (final (board, isWait) in [
          (a.chooseRandomEventOption('wait'), true),
          (a, false),
        ]) {
          final next = board.closeMonthAsPlayed();
          expect(
            PublicDemoEventArc.hiringWaveIn(
              next.state.management.randomEvents,
              next.state.management.randomEventChoices,
              next.state.month,
            )?.waited,
            isWait,
          );
          final result = next.recruit(PublicDemoRecruitmentMedium.free);
          final after = result.aggregate;
          if (after == null) continue;
          isWait
              ? waited += result.generatedApplicants.length
              : ignored += result.generatedApplicants.length;
          for (final applicant in result.generatedApplicants) {
            final premium =
                after.state.management.salaryPremiums[applicant.id] ?? 0;
            expect(premium, isNot(0), reason: applicant.id);
            premiumChecked++;
          }
        }
        if (premiumChecked > 40) break;
      }
      expect(premiumChecked, greaterThan(0));
      expect(waited, greaterThan(ignored));
    });
  });

  test('every answer to a contract event takes effect (no contract renews '
      'over it)', () {
    var checked = 0;
    for (final a in all()) {
      final event = a.currentRandomEvent;
      if (event == null || !a.randomEventIsOpen) continue;
      if (event.kind != rate && event.kind != late) continue;
      final id = event.clientEngineerId!;
      expect(
        a.workflow.assignments
            .firstWhere((r) => r.engineerId == id)
            .contractEndMonth,
        greaterThan(a.state.month),
      );
      checked++;
    }
    expect(checked, greaterThan(20));
  });

  test('a save without the new fields still loads', () {
    final a = all().firstWhere((a) => a.currentEventSign != null);
    final json = jsonDecode(codec.encode(a)) as Map<String, dynamic>;
    final management =
        ((json['aggregate'] as Map)['state'] as Map)['management'] as Map;
    management.remove('eventSigns');
    final restored = codec.decode(jsonEncode(json));
    expect(restored, isNotNull);
    expect(restored!.currentEventSign, isNull);
  });
}
