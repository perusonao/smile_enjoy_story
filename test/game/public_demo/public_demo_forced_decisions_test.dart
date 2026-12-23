// 強制判断（Owner決定 2026-12-19）: どちらかを必ず選ぶイベントは、選ぶまで
// 月末進行を止める。判断待ちに残して見送れるのは、後回し自体が選択になる
// ものだけ。ここでは「何が強制か」の仕分けと、選んだら解除されることを固定する.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_first_ask.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_story_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// The aggregate as month [month] opens (before any decision), from a
/// standard-policy bot run.
PublicDemoAggregate _atMonthStart(int month, {int seed = 3}) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.standard,
    onMonthStart: (a) {
      if (found == null && a.state.month == month) found = a;
    },
  );
  // 初回だけ強制の取引先拡大・採用活動（Owner決定 2026-12-19）は別のテスト
  // （public_demo_first_asks_test.dart）で見る。ここでは答え済みにして、融資・
  // 来期の方針だけを調べる.
  return found!
      .answerFirstAsk(PublicDemoFirstAsk.clients)
      .answerFirstAsk(PublicDemoFirstAsk.recruitment);
}

List<String> _forcedIds(PublicDemoAggregate a) => [
  for (final d in _forcedOf(a)) d.id,
];

/// 帰社日の毎月の判断（2026-12-20）は別のテストで見る。ここでは融資・来期の方針
/// などの強制判断だけを数える.
List<PublicDemoPendingDecision> _forcedOf(PublicDemoAggregate a) => [
  for (final d in PublicDemoDecisions.forcedOf(a))
    if (d.kind != PublicDemoDecisionKind.returnDay) d,
];

void main() {
  test('5月: 創業融資は強制。借りても借りなくても選べば解除される', () {
    final may = _atMonthStart(5);
    expect(_forcedIds(may), ['story-foundingLoan']);

    final borrowed = PublicDemoDecisions.apply(
      may,
      _forcedOf(may).single,
      'borrow',
    ).aggregate;
    expect(borrowed.state.foundingLoanTaken, isTrue);
    expect(_forcedIds(borrowed), isEmpty);

    final declined = PublicDemoDecisions.apply(
      may,
      _forcedOf(may).single,
      PublicDemoStoryEvent.skipOptionId,
    ).aggregate;
    expect(declined.state.foundingLoanTaken, isFalse);
    expect(
      declined.management.storyChoiceFor('foundingLoan'),
      PublicDemoStoryEvent.skipOptionId,
    );
    expect(_forcedIds(declined), isEmpty);
  });

  test('3月（最終月）: 来期の方針は強制。1つ選べば解除される', () {
    final march = _atMonthStart(15);
    expect(_forcedIds(march), ['story-yearEnd']);
    final chosen = PublicDemoDecisions.apply(
      march,
      _forcedOf(march).single,
      'solidify',
    ).aggregate;
    expect(_forcedIds(chosen), isEmpty);
  });

  test('強制ではない: 後回し自体が選択になるもの（6月・10月・1月の山場）', () {
    for (final month in [6, 10, 13]) {
      final a = _atMonthStart(month);
      expect(_forcedIds(a), isEmpty, reason: '$month月は山場があっても強制判断はない');
    }
  });

  test('強制ではない: 契約更新（決めなければ同条件で更新する、と明示済み）', () {
    for (var month = 5; month <= 14; month++) {
      final a = _atMonthStart(month);
      final renewals = PublicDemoDecisions.of(
        a,
      ).where((d) => d.kind == PublicDemoDecisionKind.renewal);
      for (final d in renewals) {
        expect(d.mustDecide, isFalse);
      }
    }
  });

  test('追加融資（ランダムイベント）は強制、ほかのランダムイベントは強制でない', () {
    var sawExtraLoan = false;
    var sawOther = false;
    for (var seed = 1; seed <= 200 && !(sawExtraLoan && sawOther); seed++) {
      // 追加融資は創業融資を借りた会社にだけ出る（growthWithLoan）.
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: (a) {
          final event = a.currentRandomEvent;
          if (event == null || !a.randomEventIsOpen) return;
          final forced = _forcedIds(a);
          if (event.kind == PublicDemoRandomEventKind.extraLoan) {
            sawExtraLoan = true;
            expect(forced, contains('event-extraLoan'));
          } else {
            sawOther = true;
            expect(forced, isNot(contains('event-${event.kind.name}')));
          }
        },
      );
    }
    expect(sawOther, isTrue);
    expect(sawExtraLoan, isTrue, reason: '追加融資の月が1度も出なかった（シード範囲を広げる）');
  });

  test('決算後などで月を締められない状態では、強制判断は出ない', () {
    final march = _atMonthStart(15);
    final closed = march.closeOrdinaryMonth(
      monthlyExpenses: march.monthEndExpenses,
    );
    expect(_forcedOf(closed), isEmpty);
  });

  // セーブ形式は変えない: 強制判断は「今の盤面から導く」だけで、何も書き足さない.
  group('既存セーブ', () {
    test('これまでのセーブを読めて、再保存でバイト一致し、強制判断が盤面から導かれる', () {
      const codec = PublicDemoSaveCodec();
      var checked = 0;
      for (final f in Directory('test/game/public_demo/fixtures').listSync()) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        final raw = f.readAsStringSync();
        if (!raw.contains('"aggregate"')) continue;
        final loaded = codec.decode(raw);
        expect(loaded, isNotNull, reason: f.path);
        expect(codec.encode(loaded!), raw, reason: f.path);
        // 強制判断は5月・3月（と追加融資の月）と、初回の取引先拡大・採用活動、
        // 賞与の月の査定（決めるまで月を締められない）にだけ、答えるまで出る.
        for (final id in _forcedIds(loaded)) {
          expect(
            [
              'story-foundingLoan',
              'story-yearEnd',
              'event-extraLoan',
              // 初回だけ強制（Owner決定 2026-12-19）.
              'prospect',
              'recruit',
              // 賞与の査定（2026-12-23: 決めるまで月を締められないので強制に数える）.
              'summer-bonus',
            ],
            contains(id),
            reason: f.path,
          );
        }
        checked++;
      }
      expect(checked, greaterThanOrEqualTo(10));
    });

    test('5月に答える前に保存して読み直しても、強制判断は残る。答えたあとは消える', () {
      const codec = PublicDemoSaveCodec();
      final may = _atMonthStart(5);
      final reloaded = codec.decode(codec.encode(may))!;
      expect(_forcedIds(reloaded), ['story-foundingLoan']);
      expect(codec.encode(reloaded), codec.encode(may));

      final answered = PublicDemoDecisions.apply(
        reloaded,
        _forcedOf(reloaded).single,
        PublicDemoStoryEvent.skipOptionId,
      ).aggregate;
      final reloadedAfter = codec.decode(codec.encode(answered))!;
      expect(_forcedIds(reloadedAfter), isEmpty);
    });
  });
}
