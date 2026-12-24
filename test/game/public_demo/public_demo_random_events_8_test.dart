import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// ランダムイベント残り8件（Owner承認 2026-12-17）.
void main() {
  List<PublicDemoAggregate> monthStarts(
    int seed,
    PublicDemoStrategyPolicy policy,
  ) {
    final starts = <PublicDemoAggregate>[];
    PublicDemoStrategyBot.run(seed, policy, onMonthStart: starts.add);
    return starts;
  }

  final added = [
    for (final kind in PublicDemoRandomEventKind.values)
      // 社員旅行（2026-12-20）は毎年11月に必ず出る別の判断で、残り8件には数えない.
      if (kind.index >= PublicDemoRandomEvent.firstAddedKindIndex &&
          kind != PublicDemoRandomEventKind.companyTrip)
        kind,
  ];

  /// The first month start (seed order) whose open event satisfies [test].
  PublicDemoAggregate? firstEvent(
    bool Function(PublicDemoAggregate aggregate) test, {
    PublicDemoStrategyPolicy policy = PublicDemoStrategyPolicy.standard,
    int seeds = 400,
  }) {
    for (var seed = 0; seed < seeds; seed++) {
      for (final aggregate in monthStarts(seed, policy)) {
        if (aggregate.randomEventIsOpen && test(aggregate)) return aggregate;
      }
    }
    return null;
  }

  test('eight kinds were added: four good and four bad', () {
    expect(added, hasLength(8));
    expect(added.where((k) => k.isBad), hasLength(4));
    expect(added.where((k) => !k.isBad), hasLength(4));
  });

  test('seasonal events keep their season (夏の暑さ＝8月、忘年会＝12月、'
      '年度末の駆け込み＝2月) and every added kind comes up', () {
    const season = {
      PublicDemoRandomEventKind.summerHeat: 8,
      PublicDemoRandomEventKind.yearEndParty: 12,
      PublicDemoRandomEventKind.fiscalRush: 14,
    };
    final seen = <PublicDemoRandomEventKind>{};
    for (var seed = 0; seed < 150; seed++) {
      for (final policy in [
        PublicDemoStrategyPolicy.standard,
        PublicDemoStrategyPolicy.growthWithLoan,
      ]) {
        final events = PublicDemoStrategyBot.run(
          seed,
          policy,
        ).finalAggregate.state.management.randomEvents.values;
        for (final event in events) {
          seen.add(event.kind);
          final month = season[event.kind];
          if (month != null) {
            expect(event.month, month, reason: '${event.kind} seed $seed');
          }
        }
      }
    }
    expect(seen, containsAll(added));
  });

  test('every option of the added kinds says what it gains and what it '
      'costs in words, and what happens after', () {
    final checked = <PublicDemoRandomEventKind>{};
    for (var seed = 0; seed < 120; seed++) {
      for (final aggregate in monthStarts(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
      )) {
        final event = aggregate.currentRandomEvent;
        if (event == null || !added.contains(event.kind)) continue;
        checked.add(event.kind);
        final options = aggregate.randomEventOptions;
        expect(options.length, inInclusiveRange(1, 3));
        for (final option in options) {
          final why = '${event.kind.name}/${option.id}';
          expect(option.merit, isNotEmpty, reason: why);
          expect(option.demerit, isNotEmpty, reason: why);
          expect(option.resultDetail, isNotEmpty, reason: why);
          if (option.chancePercent != null) {
            expect(option.failDetail, isNotEmpty, reason: why);
          }
          expect(option.cost.abs(), lessThanOrEqualTo(300000), reason: why);
        }
        expect(PublicDemoRandomEvent.ifDeclinedFor(event.kind), isNotEmpty);
        expect(
          PublicDemoRandomEvent.ifDeclinedMeaningFor(event.kind),
          isNotEmpty,
        );
      }
    }
    expect(checked, added.toSet());
  });

  test('a bad added event can be avoided or softened by an action or by '
      'money', () {
    int score(PublicDemoRandomEventEffect e) =>
        e.satisfaction.values.fold<int>(0, (a, b) => a + b) +
        e.relation.values.fold<int>(0, (a, b) => a + b) +
        e.reputation * 5 -
        e.lossAfterClose ~/ 10000 -
        e.endContract.length * 20;
    for (final kind in added.where((k) => k.isBad)) {
      final aggregate = firstEvent(
        (a) => a.currentRandomEvent!.kind == kind,
        policy: PublicDemoStrategyPolicy.growthWithLoan,
      );
      expect(aggregate, isNotNull, reason: '$kind');
      final event = aggregate!.currentRandomEvent!;
      final options = aggregate.randomEventOptions;
      expect(options.any((o) => o.usesTurn), isTrue, reason: '$kind');
      expect(options.any((o) => o.cost > 0), isTrue, reason: '$kind');
      final ignored = PublicDemoRandomEvent.effectFor(
        event: event,
        optionId: null,
        success: false,
        targetWorking: true,
        misfortune: true,
      );
      for (final option in options) {
        final chosen = PublicDemoRandomEvent.effectFor(
          event: event,
          optionId: option.id,
          success: true,
          targetWorking: true,
          misfortune: true,
        );
        expect(
          score(chosen),
          greaterThan(score(ignored)),
          reason: '$kind/${option.id}',
        );
      }
    }
  });

  test('夏の暑さ is about the people on 出社 projects, and leaving it alone '
      'costs each of them satisfaction at the close', () {
    final aggregate = firstEvent(
      (a) =>
          a.currentRandomEvent!.kind == PublicDemoRandomEventKind.summerHeat &&
          a.randomEventOptions.any(
            (o) => o.id == 'allowance' && o.disabledReason == null,
          ),
    );
    expect(aggregate, isNotNull);
    final event = aggregate!.currentRandomEvent!;
    expect(event.month, 8);
    expect(event.memberIds, isNotEmpty);
    for (final id in event.memberIds) {
      final assignment = aggregate.workflow.assignments.firstWhere(
        (a) => a.engineerId == id,
      );
      expect(
        PublicDemoRandomEvent.isOnsiteAssignment(
          runSeed: aggregate.state.runSeed,
          assignment: assignment,
        ),
        isTrue,
      );
    }
    final allowance = aggregate.randomEventOptions.firstWhere(
      (o) => o.id == 'allowance',
    );
    expect(
      allowance.cost,
      PublicDemoRandomEvent.heatAllowancePerPerson * event.memberIds.length,
    );
    final ignored = aggregate.closeMonthAsPlayed();
    final paid = aggregate
        .chooseRandomEventOption('allowance')
        .closeMonthAsPlayed();
    for (final id in event.memberIds) {
      expect(
        ignored.satisfactionByEngineerId[id],
        lessThan(paid.satisfactionByEngineerId[id]!),
        reason: id,
      );
    }
  });

  test('夏の暑さ uses the same 勤務形態 as 帰社日: only 完全常駐・週3出社 '
      'count, not ハイブリッド or フルリモート', () {
    final seen = <PublicDemoWorkStyle>{};
    for (var seed = 0; seed < 60; seed++) {
      for (final aggregate in monthStarts(
        seed,
        PublicDemoStrategyPolicy.standard,
      )) {
        for (final assignment in aggregate.workflow.assignments) {
          final projectId = assignment.projectId;
          if (projectId == null) continue;
          final style = PublicDemoWorkStyle.ofProject(
            runSeed: aggregate.state.runSeed,
            projectId: projectId,
          );
          if (style == null) continue;
          seen.add(style);
          expect(
            PublicDemoRandomEvent.isOnsiteAssignment(
              runSeed: aggregate.state.runSeed,
              assignment: assignment,
            ),
            style == PublicDemoWorkStyle.onsite ||
                style == PublicDemoWorkStyle.weeklyThree,
            reason: 'seed $seed $projectId $style',
          );
        }
        final event = aggregate.currentRandomEvent;
        if (aggregate.randomEventIsOpen &&
            event?.kind == PublicDemoRandomEventKind.summerHeat) {
          for (final id in event!.memberIds) {
            expect(
              aggregate.returnDayRoleOf(id),
              anyOf(
                PublicDemoReturnDayRole.onsite,
                PublicDemoReturnDayRole.weeklyThree,
              ),
              reason: 'seed $seed $id',
            );
          }
        }
      }
    }
    expect(seen, containsAll(PublicDemoWorkStyle.values));
  });

  test(
    '取引先の倒産: when the client does fall, leaving it costs 30万円 at '
    'the next close and the contract ends; the insurance keeps the money',
    () {
      final aggregate = firstEvent((a) {
        final event = a.currentRandomEvent!;
        return event.kind == PublicDemoRandomEventKind.clientBankruptcy &&
            event.month != 7 &&
            PublicDemoRandomEvent.misfortuneOf(
              runSeed: a.state.runSeed,
              event: event,
            );
      });
      expect(aggregate, isNotNull);
      final event = aggregate!.currentRandomEvent!;
      final month = event.month;
      final c = event.clientEngineerId!;
      bool billing(PublicDemoAggregate a) => a.workflow.assignments.any(
        (x) => x.engineerId == c && x.monthlyRate != null,
      );
      expect(billing(aggregate), isTrue);

      final ignored = aggregate.closeMonthAsPlayed();
      expect(
        ignored.state.management.eventCashFor(month + 1) -
            aggregate.state.management.eventCashFor(month + 1),
        PublicDemoRandomEvent.bankruptcyLoss,
      );
      expect(billing(ignored), isFalse);

      final insured = aggregate.chooseRandomEventOption('insurance');
      expect(
        insured.state.management.eventCashFor(month) -
            aggregate.state.management.eventCashFor(month),
        PublicDemoRandomEvent.bankruptcyInsurance,
      );
      final insuredClosed = insured.closeMonthAsPlayed();
      expect(
        insuredClosed.state.management.eventCashFor(month + 1),
        aggregate.state.management.eventCashFor(month + 1),
      );
    },
  );

  test('the people an event touches survive a save round trip; an event '
      'saved without them loads with none', () {
    final aggregate = firstEvent(
      (a) => a.currentRandomEvent!.memberIds.isNotEmpty,
    );
    expect(aggregate, isNotNull);
    const codec = PublicDemoSaveCodec();
    final restored = codec.decode(codec.encode(aggregate!));
    expect(restored, isNotNull);
    expect(
      restored!.currentRandomEvent!.memberIds,
      aggregate.currentRandomEvent!.memberIds,
    );
    final json = aggregate.currentRandomEvent!.toJson()..remove('memberIds');
    expect(PublicDemoRandomEventInstance.fromJson(json).memberIds, isEmpty);
  });

  // 既存セーブ: main（1d732be、残り8件の前）で保存した月初のセーブ.
  for (final month in [8, 12]) {
    test('a save written before the added events (main 1d732be, month '
        '$month) still loads, plays its open event and closes', () {
      final raw = File(
        'test/game/public_demo/fixtures/save_main_1d732be_month$month.json',
      ).readAsStringSync();
      const codec = PublicDemoSaveCodec();
      final loaded = codec.decode(raw);
      expect(loaded, isNotNull);
      expect(loaded!.state.month, month);
      expect(loaded.randomEventIsOpen, isTrue);
      final event = loaded.currentRandomEvent!;
      expect(event.memberIds, isEmpty);
      final option = loaded.randomEventOptions.firstWhere(
        (o) => o.disabledReason == null,
      );
      final closed = loaded
          .chooseRandomEventOption(option.id)
          .closeMonthAsPlayed();
      expect(closed.state.month, month + 1);
      expect(codec.decode(codec.encode(closed)), isNotNull);
    });
  }

  // 既存セーブ: 帰社日・勤務形態（PR #290）のマージ後の main（6b69a9b）で、
  // 帰社日を決めてから保存した月初のセーブ.
  for (final month in [7, 8]) {
    test('a save written on main after 帰社日 (6b69a9b, month $month, '
        'return day chosen) still loads, keeps its policy and closes', () {
      final raw = File(
        'test/game/public_demo/fixtures/save_main_6b69a9b_month$month.json',
      ).readAsStringSync();
      const codec = PublicDemoSaveCodec();
      var loaded = codec.decode(raw);
      expect(loaded, isNotNull);
      expect(loaded!.state.month, month);
      final policy = loaded.returnDayPolicy;
      expect(policy, isNotNull);
      if (loaded.randomEventIsOpen) {
        final option = loaded.randomEventOptions.firstWhere(
          (o) => o.disabledReason == null,
        );
        loaded = loaded.chooseRandomEventOption(option.id);
      }
      final closed = loaded.closeMonthAsPlayed();
      expect(closed.state.month, month + 1);
      expect(closed.management.returnDayPolicyIn(month), policy);
      final event = closed.currentRandomEvent;
      if (event?.kind == PublicDemoRandomEventKind.summerHeat) {
        for (final id in event!.memberIds) {
          expect(closed.returnDayRoleOf(id), PublicDemoReturnDayRole.onsite);
        }
      }
      final again = codec.decode(codec.encode(closed));
      expect(again, isNotNull);
      expect(again!.management.returnDayPolicyIn(month), policy);
    });
  }

  test('取引先の倒産: only comes to a company with two or more contracts '
      'running past this month, so it never takes away the only sales', () {
    var seen = 0;
    for (var seed = 0; seed < 300; seed++) {
      for (final policy in [
        PublicDemoStrategyPolicy.conservative,
        PublicDemoStrategyPolicy.standard,
      ]) {
        for (final a in monthStarts(seed, policy)) {
          if (!a.randomEventIsOpen) continue;
          final event = a.currentRandomEvent!;
          if (event.kind != PublicDemoRandomEventKind.clientBankruptcy) {
            continue;
          }
          seen++;
          final running = a.workflow.assignments.where(
            (x) =>
                x.monthlyRate != null &&
                (x.contractEndMonth ?? 0) > event.month,
          );
          expect(
            running.length,
            greaterThanOrEqualTo(2),
            reason: 'seed $seed ${policy.kind.name} month ${event.month}',
          );
        }
      }
    }
    expect(seen, greaterThan(0));
  });
}
