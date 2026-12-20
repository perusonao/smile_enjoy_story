import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_journey.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_milestones.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 節目演出（Owner決定 2026-12-20）.
void main() {
  group('帳簿', () {
    test('保存して読み直しても同じ', () {
      final m = const PublicDemoMilestones(personMonths: 42).withScenes([
        const PublicDemoScene(
          kind: PublicDemoMilestoneKind.yearEndParty,
          month: 9,
          figure: 123456,
          lines: [(engineerId: 'eng-01', text: 'ありがとう。')],
        ),
        const PublicDemoScene(
          kind: PublicDemoMilestoneKind.staff10,
          month: 9,
          figure: 10,
        ),
      ]);
      final back = PublicDemoMilestones.fromJson(m.toJson());
      expect(back.toJson(), m.toJson());
      expect(back.pending.length, 2);
      expect(back.pending.first.lines.single.text, 'ありがとう。');
    });

    test('同じ節目の演出は二度出ない・見せ終えると次が先頭になる', () {
      const scene = PublicDemoScene(
        kind: PublicDemoMilestoneKind.staff10,
        month: 5,
        figure: 10,
      );
      var m = PublicDemoMilestones.empty.withScenes([scene]);
      m = m.withScenes([scene]);
      expect(m.pending.length, 1);
      m = m.withoutFirstScene().withScenes([scene]);
      expect(m.pending, isEmpty);
    });

    test('企業価値の節目は、届いた最も高い1つだけ', () {
      const m = PublicDemoMilestones();
      expect(m.valueStepFor(4000000), isNull);
      expect(m.valueStepFor(12000000), 10000000);
      final done = m.withScenes([
        const PublicDemoScene(
          kind: PublicDemoMilestoneKind.valueReached,
          month: 3,
          figure: 10000000,
        ),
      ]);
      expect(done.valueStepFor(12000000), isNull);
      expect(done.valueStepFor(25000000), 20000000);
    });

    test('壊れた記録は読み込みで弾く', () {
      expect(
        () => PublicDemoMilestones.fromJson({'personMonths': -1}),
        throwsFormatException,
      );
      expect(
        () => PublicDemoScene.fromJson({'kind': 'nope', 'month': 1}),
        throwsFormatException,
      );
    });

    test('空なら journey の保存に出ない（以前のセーブと同一）', () {
      expect(const PublicDemoJourney().isEmpty, isTrue);
      expect(const PublicDemoJourney().toJson(), isEmpty);
    });

    test('忘年会の本音は同じ人・同じ年なら同じ', () {
      String line() => PublicDemoPartyTalk.lineFor(
        runSeed: 7,
        month: 9,
        engineerId: 'eng-03',
        satisfaction: 80,
        warned: false,
        waiting: false,
        highAmbition: false,
      );
      expect(line(), line());
      expect(
        PublicDemoPartyTalk.lineFor(
          runSeed: 7,
          month: 9,
          engineerId: 'eng-03',
          satisfaction: 20,
          warned: false,
          waiting: false,
          highAmbition: false,
        ),
        isNot(line()),
      );
    });
  });

  group('締めでの演出', () {
    test('忘年会・100人月・創業1年が出て、お金と満足度は動かさない', () {
      final seen = <PublicDemoMilestoneKind>{};
      var party = 0;
      for (var seed = 0; seed < 12; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          playMode: PublicDemoPlayMode.fixedYears(3),
          onMonthStart: (a) {
            for (final s in a.milestones.pending) {
              seen.add(s.kind);
              if (s.kind == PublicDemoMilestoneKind.yearEndParty) {
                party++;
                // 締めのあと月初までに辞めた人の分も、台詞は締めの時点で作ってある.
                final ids = {
                  for (final e in a.workflow.engineers) e.id,
                  for (final d in a.management.departures) d.engineerId,
                };
                expect(s.lines, isNotEmpty);
                for (final l in s.lines) {
                  expect(ids, contains(l.engineerId));
                  expect(l.text, isNotEmpty);
                }
              }
            }
          },
        );
      }
      expect(seen, contains(PublicDemoMilestoneKind.yearEndParty));
      expect(seen, contains(PublicDemoMilestoneKind.personMonths100));
      expect(seen, contains(PublicDemoMilestoneKind.firstAnniversary));
      expect(party, greaterThan(0));
    });

    test('演出を見せ終えるとお金は変わらず、先頭が消える', () {
      PublicDemoAggregate? found;
      for (var seed = 0; seed < 12 && found == null; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          onMonthStart: (a) {
            if (found == null && a.pendingScene != null) found = a;
          },
        );
      }
      final a = found!;
      final n = a.milestones.pending.length;
      final after = a.acknowledgeScene();
      expect(after.milestones.pending.length, n - 1);
      expect(after.state.cash, a.state.cash);
      expect(after.satisfactionByEngineerId, a.satisfactionByEngineerId);
      final back = PublicDemoAggregate.fromJson(a.toJson());
      expect(back.milestones.pending.length, n);
      expect(back.milestones.personMonths, a.milestones.personMonths);
    });
  });
}
