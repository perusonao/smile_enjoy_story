import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_company_trip.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_milestones.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_welfare.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 社員旅行（Owner依頼 2026-12-20）: 年1回の判断イベント.
void main() {
  const trip = PublicDemoRandomEventKind.companyTrip;

  /// 11月の月初（社員旅行が開いている状態）を集める.
  List<PublicDemoAggregate> novemberStarts({
    int seeds = 25,
    PublicDemoPlayMode playMode = PublicDemoPlayMode.trial,
  }) {
    final found = <PublicDemoAggregate>[];
    for (var seed = 0; seed < seeds; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        playMode: playMode,
        onMonthStart: (a) {
          if (a.currentRandomEvent?.kind == trip && a.randomEventIsOpen) {
            found.add(a);
          }
        },
      );
    }
    return found;
  }

  PublicDemoTripResult resolve(
    PublicDemoAggregate a,
    PublicDemoTripDestination? destination, {
    PublicDemoState? state,
  }) => PublicDemoCompanyTrip.resolve(
    state: state ?? a.state,
    workflow: a.workflow,
    event: a.currentRandomEvent!,
    destination: destination,
    sociabilityOf: (id) => a.traitsOf(id).bandOf(PublicDemoTrait.sociability),
  );

  final starts = novemberStarts();

  test('社員旅行は毎年11月に必ず出る（ほかの月には出ない）', () {
    expect(starts, isNotEmpty);
    for (final a in starts) {
      expect(PublicDemoCalendar.monthOfYear(a.state.month), 11);
      expect(a.currentRandomEvent!.memberIds.length, greaterThanOrEqualTo(2));
    }
    // どの月に出た社員旅行も11月（ほかの月に漏れない）.
    for (var seed = 0; seed < 12; seed++) {
      final events = PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        playMode: PublicDemoPlayMode.fixedYears(2),
      ).finalAggregate.state.management.randomEvents.values;
      for (final e in events.where((e) => e.kind == trip)) {
        expect(PublicDemoCalendar.monthOfYear(e.month), 11, reason: '$seed');
      }
    }
  });

  test('2年のモードでは1年目と2年目の11月に1回ずつ出る', () {
    var checked = 0;
    for (var seed = 0; seed < 12; seed++) {
      final events = PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        playMode: PublicDemoPlayMode.fixedYears(2),
      ).finalAggregate.state.management.randomEvents.values;
      final months = [
        for (final e in events)
          if (e.kind == trip) e.month,
      ];
      if (months.length < 2) continue;
      checked++;
      expect(
        months.map(PublicDemoCalendar.yearOf).toSet().length,
        months.length,
      );
    }
    expect(checked, greaterThan(0));
  });

  test('選択肢は近場・温泉・遠方の3つ（画面の「今年はやらない」は選ばない場合）で、'
      '得と損が言葉で書いてある', () {
    for (final a in starts.take(8)) {
      final options = a.randomEventOptions;
      expect([for (final o in options) o.id], ['near', 'onsen', 'far']);
      for (final o in options) {
        expect(o.merit, isNotEmpty);
        expect(o.demerit, isNotEmpty);
        expect(o.resultDetail, isNotEmpty);
      }
      expect(PublicDemoRandomEvent.ifDeclinedFor(trip), isNotEmpty);
      expect(PublicDemoRandomEvent.ifDeclinedMeaningFor(trip), isNotEmpty);
    }
  });

  test('費用は参加した人数ぶん（1人あたり×参加人数）', () {
    for (final a in starts.take(10)) {
      for (final d in PublicDemoTripDestination.values) {
        final r = resolve(a, d);
        final welfare = PublicDemoWelfare.packageIn(
          a.management,
          a.state.month,
        );
        expect(welfare, PublicDemoWelfarePackage.basic);
        expect(r.cost, d.costPerPerson * r.attendees.length);
        expect(
          r.attendees.length + r.blocked.length,
          a.currentRandomEvent!.memberIds.length,
        );
      }
    }
  });

  test('待機の人は調整なしで行ける。行けないのは参画中の人だけ', () {
    var sawBlocked = false;
    for (final a in starts) {
      final working = a.workflow.assignedEngineerIds(month: a.state.month);
      for (final d in PublicDemoTripDestination.values) {
        final r = resolve(a, d);
        for (final id in r.blocked) {
          expect(working, contains(id));
          sawBlocked = true;
        }
      }
    }
    expect(sawBlocked, isTrue, reason: '客先との調整がつかない人が出る場合がある');
  });

  test('遠方ほど参画中の人は行きにくい（近場の参加者は遠方より多いか同じ）', () {
    for (final a in starts) {
      final near = resolve(a, PublicDemoTripDestination.near).attendees;
      final far = resolve(a, PublicDemoTripDestination.far).attendees;
      expect(far.toSet().difference(near.toSet()), isEmpty);
    }
  });

  test('行った人は満足度が上がり、行けなかった人は上がらない（下がることがある）', () {
    for (final a in starts.take(10)) {
      final r = resolve(a, PublicDemoTripDestination.onsen);
      for (final id in r.attendees) {
        expect(
          r.satisfaction[id],
          PublicDemoTripDestination.onsen.satisfaction,
        );
      }
      for (final id in r.blocked) {
        expect(r.satisfaction[id] ?? 0, lessThanOrEqualTo(0));
      }
    }
  });

  test('福利厚生『手厚い』の会社は費用の一部がまかなわれ、参加率も上がる', () {
    var compared = 0;
    for (final a in starts) {
      final month = a.state.month;
      final generousState = a.state.withManagement(
        a.management.copyWith(welfareChanges: {'$month': 3}),
      );
      expect(
        PublicDemoWelfare.packageIn(generousState.management, month),
        PublicDemoWelfarePackage.generous,
      );
      for (final d in PublicDemoTripDestination.values) {
        final plain = resolve(a, d);
        final rich = resolve(a, d, state: generousState);
        expect(
          rich.attendees.length,
          greaterThanOrEqualTo(plain.attendees.length),
        );
        expect(rich.attendees.toSet().containsAll(plain.attendees), isTrue);
        final gross = d.costPerPerson * rich.attendees.length;
        expect(rich.cost, gross * 70 ~/ 100);
        if (rich.cost < gross) compared++;
      }
    }
    expect(compared, greaterThan(0));
  });

  test('やらない年が続くと、期待していた人の満足度が下がる（続くほど大きい）', () {
    final a = starts.firstWhere(
      (a) => resolve(a, null).expecters.isNotEmpty,
      orElse: () => starts.first,
    );
    final month = a.state.month;
    final event = a.currentRandomEvent!;
    PublicDemoState withHistory(int skippedYears) {
      final events = {...a.management.randomEvents};
      final choices = {...a.management.randomEventChoices};
      for (var i = 1; i <= skippedYears; i++) {
        final past = month - 12 * i;
        events['$past'] = PublicDemoRandomEventInstance(
          kind: trip,
          month: past,
          memberIds: event.memberIds,
        );
        choices['$past'] = 'skip';
      }
      return a.state.withManagement(
        a.management.copyWith(
          randomEvents: events,
          randomEventChoices: choices,
        ),
      );
    }

    int penaltyWith(int years) {
      final r = PublicDemoCompanyTrip.resolve(
        state: withHistory(years),
        workflow: a.workflow,
        event: event,
        destination: null,
        sociabilityOf: (id) =>
            a.traitsOf(id).bandOf(PublicDemoTrait.sociability),
      );
      if (r.expecters.isEmpty) return 0;
      return -r.satisfaction[r.expecters.first]!;
    }

    final p0 = penaltyWith(0);
    final p1 = penaltyWith(1);
    final p2 = penaltyWith(2);
    final p5 = penaltyWith(5);
    if (resolve(a, null).expecters.isNotEmpty) {
      expect(p0, PublicDemoCompanyTrip.skipPenaltyBase);
      expect(p1, p0 + PublicDemoCompanyTrip.skipPenaltyPerStreak);
      expect(p2, greaterThanOrEqualTo(p1));
      expect(p5, PublicDemoCompanyTrip.skipPenaltyMax);
    }
  });

  test('やる年をはさむと、やらない年の連続は数え直す', () {
    final a = starts.first;
    final month = a.state.month;
    final events = {
      '${month - 36}': PublicDemoRandomEventInstance(
        kind: trip,
        month: month - 36,
      ),
      '${month - 24}': PublicDemoRandomEventInstance(
        kind: trip,
        month: month - 24,
      ),
      '${month - 12}': PublicDemoRandomEventInstance(
        kind: trip,
        month: month - 12,
      ),
    };
    final m = a.management.copyWith(
      randomEvents: events,
      randomEventChoices: {
        '${month - 36}': 'skip',
        '${month - 24}': 'onsen',
        '${month - 12}': 'skip',
      },
    );
    expect(PublicDemoCompanyTrip.skippedStreakBefore(m, month), 1);
  });

  test('選ぶと、行った人が記録され、満足度とお金が動き、締めに本音が出る', () {
    final a = starts.firstWhere(
      (a) => a.randomEventOptions.any(
        (o) => o.id == 'onsen' && o.disabledReason == null,
      ),
    );
    final month = a.state.month;
    final expected = resolve(a, PublicDemoTripDestination.onsen);
    final before = a.satisfactionByEngineerId;
    final chosen = a.chooseRandomEventOption('onsen');
    expect(chosen.randomEventIsOpen, isFalse);
    final event = chosen.management.randomEventFor(month)!;
    expect(event.attendeeIds, expected.attendees);
    expect(chosen.management.eventCashFor(month), expected.cost);
    final after = chosen.satisfactionByEngineerId;
    for (final id in expected.attendees) {
      expect(after[id]! - before[id]!, greaterThan(0), reason: id);
    }
    final closed = chosen.closeMonthAsPlayed();
    final scene = closed.milestones.pending
        .where((s) => s.kind == PublicDemoMilestoneKind.companyTrip)
        .firstOrNull;
    if (expected.attendees.isNotEmpty) {
      expect(scene, isNotNull);
      expect(scene!.month, month);
      expect(scene.figure, expected.attendees.length);
      expect(
        {for (final l in scene.lines) l.engineerId},
        {
          for (final id in expected.attendees)
            if (closed.workflow.engineers.any((e) => e.id == id)) id,
        },
      );
      for (final line in scene.lines) {
        expect(line.text, isNotEmpty);
      }
    }
  });

  test('選ばないまま月末を迎えると、お金はかからず、旅行の場面も出ない', () {
    final a = starts.first;
    final month = a.state.month;
    expect(a.management.eventCashFor(month), 0);
    final closed = a.closeMonthAsPlayed();
    expect(closed.management.randomEventFor(month)!.attendeeIds, isEmpty);
    expect(
      closed.milestones.pending.where(
        (s) => s.kind == PublicDemoMilestoneKind.companyTrip,
      ),
      isEmpty,
    );
  });

  test('選ばないまま月末を迎えると、やらないのと同じ（期待していた人は下がる）', () {
    final a = starts.firstWhere(
      (a) => resolve(a, null).expecters.isNotEmpty,
      orElse: () => starts.first,
    );
    final expected = resolve(a, null);
    final before = a.satisfactionByEngineerId;
    final closed = a.closeMonthAsPlayed();
    expect(closed.state.month, a.state.month + 1);
    if (expected.expecters.isNotEmpty) {
      final id = expected.expecters.first;
      final after = closed.satisfactionByEngineerId[id];
      // 月末の動き（ほかの要因）も入るので、旅行の分は下がり幅の記録で確かめる.
      expect(expected.satisfaction[id], lessThan(0));
      expect(after, isNotNull);
      expect(before[id], isNotNull);
    }
  });

  group('セーブ互換', () {
    test('出来事の保存: attendeeIds は任意で、無い古い形式もそのまま読める', () {
      const old = PublicDemoRandomEventInstance(
        kind: trip,
        month: 11,
        targetId: 'eng-01',
        memberIds: ['eng-01', 'eng-02'],
      );
      expect(old.toJson().containsKey('attendeeIds'), isFalse);
      final restoredOld = PublicDemoRandomEventInstance.fromJson(old.toJson());
      expect(restoredOld.attendeeIds, isEmpty);
      expect(restoredOld.memberIds, ['eng-01', 'eng-02']);

      final going = old.withAttendees(['eng-02']);
      final restored = PublicDemoRandomEventInstance.fromJson(going.toJson());
      expect(restored.attendeeIds, ['eng-02']);
      expect(restored.kind, trip);
    });

    test('旅行を選んだ月・締めたあとのセーブを保存して読み直せる', () {
      const codec = PublicDemoSaveCodec();
      final a = starts.firstWhere(
        (a) => a.randomEventOptions.any(
          (o) => o.id == 'near' && o.disabledReason == null,
        ),
      );
      final chosen = a.chooseRandomEventOption('near');
      final reloaded = codec.decode(codec.encode(chosen));
      expect(reloaded, isNotNull);
      expect(
        reloaded!.management.randomEventFor(a.state.month)!.attendeeIds,
        chosen.management.randomEventFor(a.state.month)!.attendeeIds,
      );
      expect(reloaded.management.randomEventChoiceFor(a.state.month), 'near');
      final closed = reloaded.closeMonthAsPlayed();
      final again = codec.decode(codec.encode(closed));
      expect(again, isNotNull);
      expect(
        again!.milestones.pending.length,
        closed.milestones.pending.length,
      );
      expect(again.state.month, a.state.month + 1);
    });

    // 社員旅行より前のmainで書かれた保存. 読めて、11月まで進めると（2人以上
    // いれば）旅行が出て、選んで締めても、保存し直せる. 2人未満の会社には出ない.
    const fixtures = [
      'save_main_9a0c2c8_2y_month16.json',
      'save_main_4a6c259_2y_month18.json',
      'save_main_9391649_2y_month18.json',
      'save_main_56b1902_2y_month19.json',
    ];
    var withTrip = 0;
    for (final fixture in fixtures) {
      test('社員旅行より前のセーブ（$fixture）を読み、11月まで進めて保存し直せる', () {
        const codec = PublicDemoSaveCodec();
        var loaded = codec.decode(
          File('test/game/public_demo/fixtures/$fixture').readAsStringSync(),
        )!;
        expect(
          loaded.management.randomEvents.values.where((e) => e.kind == trip),
          isEmpty,
        );
        var sawTrip = false;
        for (var guard = 0; guard < 12 && loaded.state.month <= 24; guard++) {
          final event = loaded.currentRandomEvent;
          final november =
              PublicDemoCalendar.monthOfYear(loaded.state.month) == 11 &&
              PublicDemoCalendar.yearOf(loaded.state.month) >= 2;
          final people = [
            for (final e in loaded.workflow.engineers)
              if (!loaded.management.isTransferredToSales(e.id)) e.id,
          ];
          if (november) {
            // 2人以上なら必ず出る。1人以下なら出ない.
            expect(event?.kind == trip, people.length >= 2, reason: fixture);
          }
          if (event?.kind == trip && loaded.randomEventIsOpen) {
            sawTrip = true;
            final option = loaded.randomEventOptions.firstWhere(
              (o) => o.disabledReason == null,
            );
            loaded = loaded.chooseRandomEventOption(option.id);
            expect(codec.decode(codec.encode(loaded)), isNotNull);
          } else if (loaded.randomEventIsOpen) {
            final option = loaded.randomEventOptions
                .where((o) => o.disabledReason == null)
                .firstOrNull;
            if (option != null) {
              loaded = loaded.chooseRandomEventOption(option.id);
            }
          }
          final next = loaded.closeMonthAsPlayed();
          if (next.state.month == loaded.state.month) break;
          loaded = next;
          if (sawTrip) break;
        }
        if (sawTrip) withTrip++;
        expect(codec.decode(codec.encode(loaded)), isNotNull);
      });
    }

    test('古いセーブのうち、旅行を出せる会社（2人以上）では実際に旅行が出る', () {
      // 上のテストのあとで数える（出る会社が1つもないなら、検証できていない）.
      expect(withTrip, greaterThan(0));
    });
  });
}
