import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/models/remote_policy.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_finance.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 帰社日（Owner決定 2026-12-17）: 毎月「強制／任意／オンライン併用／廃止」.
void main() {
  /// 標準 seed 0 の [month] の月初め（何も決める前）.
  PublicDemoAggregate monthStart(int month, {int seed = 0}) {
    PublicDemoAggregate? captured;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (aggregate) {
        if (aggregate.state.month == month) captured ??= aggregate;
      },
    );
    return captured!;
  }

  PublicDemoAggregate close(PublicDemoAggregate aggregate) =>
      aggregate.closeOrdinaryMonth(
        monthlyExpenses: PublicDemoSalaryFinance.monthlyExpenses(
          baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
          hires: aggregate.workflow.joinedApplicants,
          month: aggregate.state.month,
        ),
      );

  PublicDemoEmployeeTraits traits({
    PublicDemoTraitBand sociability = PublicDemoTraitBand.medium,
    PublicDemoTraitBand patience = PublicDemoTraitBand.medium,
  }) => PublicDemoEmployeeTraits(
    bands: {
      PublicDemoTrait.sociability: sociability,
      PublicDemoTrait.patience: patience,
    },
  );

  PublicDemoReturnDayPerson person(
    PublicDemoReturnDayPolicy policy,
    PublicDemoReturnDayRole role, {
    PublicDemoTraitBand sociability = PublicDemoTraitBand.medium,
    PublicDemoTraitBand patience = PublicDemoTraitBand.medium,
    int streak = 0,
  }) => PublicDemoReturnDay.personFor(
    engineerId: 'x',
    policy: policy,
    role: role,
    traits: traits(sociability: sociability, patience: patience),
    forcedStreak: streak,
  );

  const forced = PublicDemoReturnDayPolicy.forced;
  const voluntary = PublicDemoReturnDayPolicy.voluntary;
  const online = PublicDemoReturnDayPolicy.onlineHybrid;
  const abolished = PublicDemoReturnDayPolicy.abolished;
  const onsite = PublicDemoReturnDayRole.onsite;
  const hybrid = PublicDemoReturnDayRole.hybrid;
  const remote = PublicDemoReturnDayRole.remote;
  const waiting = PublicDemoReturnDayRole.waiting;

  group('4択のきまり', () {
    test('強制: 全員来て、リモート案件の人ほど不満が大きい（出社が一番小さい）', () {
      final deltas = {
        for (final role in [onsite, hybrid, remote])
          role: person(forced, role).satisfactionDelta,
      };
      expect(deltas.values, everyElement(lessThan(0)));
      expect(deltas[onsite]!, greaterThan(deltas[hybrid]!));
      expect(deltas[hybrid]!, greaterThan(deltas[remote]!));
      for (final role in PublicDemoReturnDayRole.values) {
        expect(person(forced, role).attends, isTrue);
        expect(person(forced, role).revealChance, PublicDemoReturnDay.forcedRevealChance);
      }
    });

    test('強制が続くほど・我慢が苦手な人ほど、不満が大きい', () {
      final first = person(forced, hybrid).satisfactionDelta;
      final again = person(forced, hybrid, streak: 1).satisfactionDelta;
      final longer = person(forced, hybrid, streak: 9).satisfactionDelta;
      final capped = person(
        forced,
        hybrid,
        streak: PublicDemoReturnDay.maxStreak,
      ).satisfactionDelta;
      expect(again, lessThan(first));
      expect(longer, capped, reason: '続いた分は上限まで');
      expect(
        person(
          forced,
          hybrid,
          patience: PublicDemoTraitBand.low,
        ).satisfactionDelta,
        lessThan(first),
      );
    });

    test('任意: 来たい人だけ来て、来た人は少し満足（リモートの人は来にくい）', () {
      expect(person(voluntary, onsite).attends, isTrue);
      expect(person(voluntary, waiting).attends, isTrue);
      expect(person(voluntary, hybrid).attends, isTrue);
      expect(
        person(voluntary, hybrid, sociability: PublicDemoTraitBand.low).attends,
        isFalse,
      );
      expect(person(voluntary, remote).attends, isFalse);
      expect(
        person(
          voluntary,
          remote,
          sociability: PublicDemoTraitBand.high,
        ).attends,
        isTrue,
      );
      expect(person(voluntary, onsite).satisfactionDelta, greaterThan(0));
      expect(person(voluntary, remote).satisfactionDelta, 0);
      // 参加形態の差を緩める（2026-12-21）: 任意でも来た人は分かることがある.
      expect(
        person(voluntary, onsite).revealChance,
        PublicDemoReturnDay.voluntaryRevealChance,
      );
      expect(person(voluntary, remote).revealChance, 0, reason: '来ない人は分からない');
      expect(
        PublicDemoReturnDay.voluntaryRevealChance,
        lessThan(PublicDemoReturnDay.onlineRevealChance),
      );
      expect(
        PublicDemoReturnDay.onlineRevealChance,
        lessThan(PublicDemoReturnDay.forcedRevealChance),
      );
    });

    test('オンライン併用: 強制の不満も、分かる見込みも弱い', () {
      for (final role in PublicDemoReturnDayRole.values) {
        final full = person(forced, role).satisfactionDelta;
        final half = person(online, role).satisfactionDelta;
        expect(half, full ~/ 2, reason: role.name);
        expect(
          person(online, role).revealChance,
          PublicDemoReturnDay.onlineRevealChance,
        );
      }
      expect(
        PublicDemoReturnDay.costFor(online, 4),
        lessThan(PublicDemoReturnDay.costFor(forced, 4)),
      );
    });

    test('廃止: 誰も来ず、お金もかからないが、待機中の人だけ不満がたまる', () {
      for (final role in [onsite, hybrid, remote]) {
        expect(person(abolished, role).satisfactionDelta, 0);
        expect(person(abolished, role).attends, isFalse);
      }
      expect(person(abolished, waiting).satisfactionDelta, lessThan(0));
      expect(PublicDemoReturnDay.costFor(abolished, 5), 0);
    });

    test('案件の勤務形態は、案件のリモート方針をそのまま使う', () {
      expect(PublicDemoWorkStyle.of(RemotePolicy.onsite).label, '完全常駐');
      expect(PublicDemoWorkStyle.of(RemotePolicy.weeklyThree).label, '週3出社');
      expect(PublicDemoWorkStyle.of(RemotePolicy.hybrid).label, 'ハイブリッド');
      expect(PublicDemoWorkStyle.of(RemotePolicy.remote).label, 'フルリモート');
    });
  });

  group('ゲームの中で', () {
    test('4月は決められない（5月から）。一度も決めなければ何も起きない', () {
      final april = monthStart(4);
      expect(april.returnDayBlockReason, isNotNull);
      expect(
        identical(april.chooseReturnDay(forced), april),
        isTrue,
        reason: '5月までは選べない',
      );
      final august = monthStart(8);
      expect(august.returnDayBlockReason, isNull);
      expect(august.returnDayPolicy, isNull);
      expect(august.returnDayPreview(), isEmpty);
      expect(august.returnDayCostOf(), 0);
      final json = jsonEncode(august.management.toJson());
      expect(json.contains('returnDay'), isFalse, reason: '選ばなければセーブも同じ');
    });

    test('選ぶのに行動は使わず、来月からも同じ方針が続く', () {
      final august = monthStart(8);
      final chosen = august.chooseReturnDay(voluntary);
      expect(chosen.state.salesRemaining, august.state.salesRemaining);
      expect(chosen.returnDayPolicy, voluntary);
      final september = close(chosen);
      expect(september.state.month, 9);
      expect(september.returnDayPolicy, voluntary, reason: '方針は続く');
      expect(september.management.returnDayChosenIn(9), isFalse);
    });

    test('強制の締め: 満足度が見込みどおり下がり、来た人の交通費を払い、1人1つ分かる', () {
      final august = monthStart(8);
      final none = close(august);
      final chosen = august.chooseReturnDay(forced);
      final preview = chosen.returnDayPreview();
      final cost = chosen.returnDayCostOf();
      expect(preview, isNotEmpty);
      expect(cost, PublicDemoReturnDay.costPerAttendee * preview.length);
      final closed = close(chosen);
      expect(closed.state.cash, none.state.cash - cost);
      for (final p in preview) {
        if (!closed.workflow.engineers.any((e) => e.id == p.engineerId)) {
          continue;
        }
        expect(
          closed.management.satisfactionDeltaFor(p.engineerId) -
              none.management.satisfactionDeltaFor(p.engineerId),
          p.satisfactionDelta,
          reason: p.engineerId,
        );
      }
      final events = closed.management.events.where((e) => e.month == 8);
      expect(
        events.where((e) => e.kind == PublicDemoManagementEventKind.returnDay),
        hasLength(1),
      );
      final revealed = events
          .where((e) => e.kind == PublicDemoManagementEventKind.traitRevealed)
          .where((e) => e.text.startsWith('帰社日で'));
      expect(revealed, isNotEmpty);
      // お金の結果の内訳に「帰社日」が出る.
      final items = closed.latestMoneyResult!.actual.otherItems;
      expect(
        items
            .where((i) => i.kind == PublicDemoMoneyItemKind.returnDay)
            .map((i) => i.amount),
        [cost],
      );
    });

    test('今月の見込み（締める前の内訳）にも帰社日のお金が出る', () {
      final august = monthStart(8).chooseReturnDay(forced);
      final items = august.moneyOutlook!.month.otherItems;
      expect(
        items
            .where((i) => i.kind == PublicDemoMoneyItemKind.returnDay)
            .map((i) => i.amount),
        [august.returnDayCostOf()],
      );
    });

    test('廃止の締め: お金はかからず、待機中の人だけ満足度が下がる', () {
      final august = monthStart(8);
      final none = close(august);
      final chosen = august.chooseReturnDay(abolished);
      final closed = close(chosen);
      expect(closed.state.cash, none.state.cash);
      for (final p in chosen.returnDayPreview()) {
        if (!closed.workflow.engineers.any((e) => e.id == p.engineerId)) {
          continue;
        }
        expect(
          closed.management.satisfactionDeltaFor(p.engineerId) -
              none.management.satisfactionDeltaFor(p.engineerId),
          p.role == waiting ? PublicDemoReturnDay.abolishedWaitingDelta : 0,
        );
      }
    });

    test('稼働中の人は、案件の勤務形態の立場になる', () {
      final august = monthStart(8);
      final assigned = august.workflow.assignedEngineerIds(month: 8);
      expect(assigned, isNotEmpty);
      for (final id in assigned) {
        final projectId = august.workflow.assignments
            .firstWhere((a) => a.engineerId == id)
            .projectId;
        if (projectId == null) continue;
        final style = PublicDemoWorkStyle.ofProject(
          runSeed: august.runSeed,
          projectId: projectId,
        );
        if (style == null) continue;
        expect(
          august.returnDayRoleOf(id),
          PublicDemoReturnDayRole.ofStyle(style),
        );
      }
    });
  });

  group('セーブ', () {
    test('選んだ方針と払ったお金は、セーブして読み込んでも同じ', () {
      const codec = PublicDemoSaveCodec();
      final august = monthStart(8).chooseReturnDay(online);
      final closed = close(august);
      for (final game in [august, closed]) {
        final raw = codec.encode(game);
        final restored = codec.decode(raw);
        expect(restored, isNotNull);
        expect(codec.encode(restored!), raw);
        expect(restored.returnDayPolicy, online);
        expect(
          restored.management.returnDayCostFor(8),
          game.management.returnDayCostFor(8),
        );
      }
    });

    test('帰社日のない前のセーブは、そのまま読める（方針は未定）', () {
      const codec = PublicDemoSaveCodec();
      final august = monthStart(8);
      final raw = codec.encode(august);
      expect(raw.contains('returnDay'), isFalse);
      final restored = codec.decode(raw)!;
      expect(codec.encode(restored), raw);
      expect(restored.returnDayPolicy, isNull);
    });

    test('知らない方針の名前は読み込みで弾く', () {
      final json = PublicDemoManagementState.initial.toJson()
        ..['returnDayChoices'] = {'5': 'sometimes'};
      expect(() => PublicDemoManagementState.fromJson(json), throwsA(anything));
    });
  });
}
