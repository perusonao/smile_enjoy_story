// Owner決定（2026-12-20）: 帰社日の決め方を毎月の強制イベントにする.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_return_day_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_return_day_view.dart';

import 'test_support/public_demo_recovery_test_helpers.dart';

PublicDemoPendingDecision? _day(PublicDemoAggregate a) =>
    PublicDemoDecisions.of(
      a,
    ).where((d) => d.id == 'return-day-monthly').firstOrNull;

void main() {
  test('帰社日のある月は、必須の判断として並び、選ぶまで残る', () {
    final a = publicDemoAggregateAtMonth(8, runSeed: 1);
    final d = _day(a);
    expect(d, isNotNull);
    expect(d!.mustDecide, isTrue);
    expect(PublicDemoDecisions.forcedOf(a).any((x) => x.id == d.id), isTrue);
  });

  test('初回は4択、効果が1行ずつ。前回がなければ「前回と同じ」はない', () {
    final a = publicDemoAggregateAtMonth(8, runSeed: 1);
    final spec = PublicDemoDecisions.specFor(a, _day(a)!);
    expect(spec.options.length, 4);
    expect(
      spec.options.every((o) => (o.outcome ?? '').contains('満足度')),
      isTrue,
    );
    expect(spec.options.any((o) => o.label.contains('前回と同じ')), isFalse);
  });

  test('選ぶと今月の判断は消え、翌月からは前回の方針が自動で続く（判断は出ない）', () {
    var a = publicDemoAggregateAtMonth(8, runSeed: 1);
    final d = _day(a)!;
    a = PublicDemoDecisions.apply(a, d, 'return:forced').aggregate;
    expect(a.returnDayPolicy, PublicDemoReturnDayPolicy.forced);
    expect(_day(a), isNull);
    final next = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    if (next.state.month != 9) return;
    // Owner決定 2026-12-21: 前回の方針は自動で続き、変えたい時だけ開く.
    expect(next.returnDayPolicy, PublicDemoReturnDayPolicy.forced);
    expect(next.management.returnDayChosenIn(next.state.month), isFalse);
    expect(_day(next), isNull, reason: '続く月は判断を出さない');
    final status = PublicDemoReturnDayStatus.of(next)!;
    expect(status.decidedThisMonth, isTrue, reason: '札に未決の点を付けない');
  });

  test('並びは前回の選択に関わらず 強制・任意・オンライン併用・廃止 で固定（位置の意味が変わらない）', () {
    for (final previous in [null, ...PublicDemoReturnDayPolicy.values]) {
      var a = publicDemoAggregateAtMonth(8, runSeed: 1);
      if (previous != null) {
        a = a.chooseReturnDay(previous, markChosen: false);
      }
      final spec = PublicDemoReturnDayDecisions.specFor(
        a,
        const PublicDemoPendingDecision(
          id: PublicDemoReturnDayDecisions.decisionId,
          kind: PublicDemoDecisionKind.returnDay,
          title: '今月の帰社日を決める',
          detail: '',
          costLabel: '',
          importance: 8,
        ),
      );
      final labels = [
        for (final o in spec.options) o.label.replaceAll('（前回と同じ）', ''),
      ];
      expect(labels, ['強制', '任意', 'オンライン併用', '廃止'], reason: '前回=$previous');
      // 廃止だけが赤い別ボタン（取り返しにくい）.
      expect(
        [for (final o in spec.options) o.destructive],
        [false, false, false, true],
        reason: '前回=$previous',
      );
      // 前回と同じ方針には印が付き、その位置のまま.
      final marked = [
        for (var i = 0; i < spec.options.length; i++)
          if (spec.options[i].label.contains('前回と同じ')) i,
      ];
      expect(
        marked,
        previous == null
            ? isEmpty
            : [PublicDemoReturnDayPolicy.values.indexOf(previous)],
      );
    }
  });

  group('帰社日のやること', () {
    PublicDemoAggregate chosen(PublicDemoReturnDayPolicy policy) {
      final a = publicDemoAggregateAtMonth(8, runSeed: 1);
      return a.chooseReturnDay(policy, markChosen: true);
    }

    test('決め方を選んだあと、やることは自動で続き、必須の判断は出ない。廃止の月は選べない', () {
      final voluntary = chosen(PublicDemoReturnDayPolicy.voluntary);
      final listed = PublicDemoDecisions.of(voluntary);
      // やることの判断は、必須として並ばない（出るとしても任意・見送り可）.
      for (final d in listed.where(
        (x) => x.id == PublicDemoReturnDayDecisions.activityDecisionId,
      )) {
        expect(d.mustDecide, isFalse);
        expect(d.kind, PublicDemoDecisionKind.returnDayActivity);
      }
      expect(
        voluntary.returnDayActivityContinues ||
            !voluntary.returnDayActivityNeedsReview,
        isTrue,
      );
      // 変えたい時は、帰社日の札から選び直せる（7択）.
      final change = PublicDemoReturnDayDecisions.activityChangeDecision(
        voluntary,
      )!;
      final spec = PublicDemoDecisions.specFor(voluntary, change);
      expect(spec.options.length, 7);
      expect(spec.options.every((o) => (o.outcome ?? '').isNotEmpty), isTrue);
      final abolished = chosen(PublicDemoReturnDayPolicy.abolished);
      expect(
        PublicDemoDecisions.of(
          abolished,
        ).any((x) => x.id == 'return-day-activity-monthly'),
        isFalse,
      );
      expect(
        abolished.returnDayActivityBlockReason(
          PublicDemoReturnDayActivity.meeting,
        ),
        isNotNull,
      );
    });

    test('前回のやることは翌月も自動で続き、必須の判断は出ない（2026-12-22）', () {
      var a = chosen(
        PublicDemoReturnDayPolicy.forced,
      ).chooseReturnDayActivity(PublicDemoReturnDayActivity.meeting);
      final next = a.closeOrdinaryMonth(monthlyExpenses: 10000);
      if (next.state.month != 9) return;
      expect(next.returnDayActivity, PublicDemoReturnDayActivity.meeting);
      for (final d in PublicDemoDecisions.of(
        next,
      ).where((x) => x.id == PublicDemoReturnDayDecisions.activityDecisionId)) {
        expect(d.mustDecide, isFalse);
      }
    });

    test('新人・退職者がいない月は、紹介と退職者挨拶を選べない', () {
      final a = chosen(PublicDemoReturnDayPolicy.voluntary);
      if (a.returnDayNewcomers.isEmpty) {
        expect(
          a.returnDayActivityBlockReason(
            PublicDemoReturnDayActivity.introduction,
          ),
          '新入社員がいない',
        );
      }
      expect(a.returnDayLeavers, isEmpty);
      expect(
        a.returnDayActivityBlockReason(PublicDemoReturnDayActivity.farewell),
        '今月退職する人がいない',
      );
    });

    test('親睦会は来た人の人数ぶん費用がかかり、選ぶと保存して読み戻せる', () {
      final a = chosen(PublicDemoReturnDayPolicy.forced);
      final base = a.returnDayCostOf();
      final withParty = a.chooseReturnDayActivity(
        PublicDemoReturnDayActivity.party,
      );
      expect(withParty.returnDayActivity, PublicDemoReturnDayActivity.party);
      expect(withParty.returnDayCostOf(), greaterThan(base));
      final json = withParty.management.toJson();
      expect(json['returnDayActivities'], isNotEmpty);
      final back = PublicDemoManagementState.fromJson(json);
      expect(back.returnDayActivityIn(8), PublicDemoReturnDayActivity.party);
    });

    test('古いセーブ（やることのキーなし）はそのまま読める', () {
      final json =
          chosen(PublicDemoReturnDayPolicy.voluntary).management.toJson()
            ..remove('returnDayActivities')
            ..remove('returnDayIntroduced');
      final back = PublicDemoManagementState.fromJson(json);
      expect(back.returnDayActivities, isEmpty);
      expect(back.returnDayIntroduced, isEmpty);
    });

    test('やることを選んだ月の締めが通る（満足度・費用）', () {
      for (final activity in [
        PublicDemoReturnDayActivity.meeting,
        PublicDemoReturnDayActivity.fieldShare,
        PublicDemoReturnDayActivity.presentation,
        PublicDemoReturnDayActivity.party,
      ]) {
        final a = chosen(
          PublicDemoReturnDayPolicy.forced,
        ).chooseReturnDayActivity(activity);
        final closed = a.closeOrdinaryMonth(monthlyExpenses: 10000);
        expect(closed.state.month, 9, reason: activity.name);
      }
    });

    test('前回のやることは自動で続き、判断は出ない（変えたい時だけ選ぶ）', () {
      var a = chosen(
        PublicDemoReturnDayPolicy.voluntary,
      ).chooseReturnDayActivity(PublicDemoReturnDayActivity.party);
      final next = a.closeOrdinaryMonth(monthlyExpenses: 10000);
      if (next.state.month != 9) return;
      expect(next.management.returnDayActivityChosenIn(9), isFalse);
      expect(next.returnDayActivity, PublicDemoReturnDayActivity.party);
      expect(next.returnDayActivityContinues, isTrue);
      final pending = PublicDemoDecisions.of(
        next,
      ).where((x) => x.id == 'return-day-activity-monthly');
      if (next.returnDayNewcomers.isEmpty && next.returnDayLeavers.isEmpty) {
        expect(pending, isEmpty, reason: '新人・退職者がいなければ聞かない');
      }
      // 変えたい時は、帰社日シートから選び直せる.
      expect(
        PublicDemoReturnDayDecisions.activityChangeDecision(next),
        isNotNull,
      );
      a = next.chooseReturnDayActivity(PublicDemoReturnDayActivity.meeting);
      expect(a.returnDayActivity, PublicDemoReturnDayActivity.meeting);
    });

    test('効果差を緩める: やることの満足度は +1〜+3 の幅に収まる', () {
      const deltas = [
        PublicDemoReturnDayActivity.introductionDelta,
        PublicDemoReturnDayActivity.meetingDelta,
        PublicDemoReturnDayActivity.partyDelta,
        PublicDemoReturnDayActivity.farewellDelta,
      ];
      expect(deltas.reduce((a, b) => a > b ? a : b), lessThanOrEqualTo(2));
      expect(deltas.reduce((a, b) => a < b ? a : b), greaterThanOrEqualTo(1));
    });
  });
}
