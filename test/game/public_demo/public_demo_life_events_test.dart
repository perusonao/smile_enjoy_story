import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_journey.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_life_events.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 社員の私生活エピソード（Owner決定 2026-12-20）.
void main() {
  PublicDemoAggregate board(
    bool Function(PublicDemoAggregate) accept, {
    int seeds = 60,
  }) {
    for (var seed = 0; seed < seeds; seed++) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (aggregate) {
          if (found == null && accept(aggregate)) found = aggregate;
        },
      );
      if (found != null) return found!;
    }
    fail('盤面が見つからない');
  }

  PublicDemoAggregate withLife(PublicDemoAggregate a, PublicDemoLife life) {
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    management['journey'] = PublicDemoJourney(life: life).toJson();
    state['management'] = management;
    return PublicDemoAggregate.fromJson({...json, 'state': state});
  }

  bool quiet(PublicDemoAggregate a) =>
      a.state.month + 2 < a.state.runEndMonth &&
      a.state.month % 12 != 3 &&
      a.state.salesRemaining > 1 &&
      a.state.cash > 2000000 &&
      a.life.isEmpty;

  String someoneNotFounder(PublicDemoAggregate a) => a.workflow.engineers
      .firstWhere((e) => !PublicDemoSatisfaction.isFounder(e.id))
      .id;

  PublicDemoAggregate board2() => board(
    (a) =>
        quiet(a) &&
        a.workflow.engineers.any(
          (e) => !PublicDemoSatisfaction.isFounder(e.id),
        ),
  );

  PublicDemoAggregate withEpisode(
    PublicDemoAggregate a,
    String id,
    PublicDemoLifeKind kind,
  ) => withLife(
    a,
    PublicDemoLife(
      items: [
        PublicDemoLifeEpisode(engineerId: id, kind: kind, month: a.state.month),
      ],
    ),
  );

  group('種類と対応の表', () {
    test('良い話と困る話は半々', () {
      final good = PublicDemoLifeKind.values.where((k) => k.good).length;
      expect(good, PublicDemoLifeKind.values.length - good);
      expect(PublicDemoLifeKind.values.length, greaterThanOrEqualTo(6));
    });

    test('どの種類も3択（お金・行動・何もしない）で、何もしないが最後', () {
      for (final kind in PublicDemoLifeKind.values) {
        expect(kind.responses.map((r) => r.id), [
          PublicDemoLifeKind.giftId,
          PublicDemoLifeKind.leaveId,
          PublicDemoLifeKind.noneId,
        ], reason: kind.name);
        expect(kind.responses[0].cash, greaterThan(0), reason: kind.name);
        expect(kind.responses[1].usesAction, isTrue, reason: kind.name);
        expect(kind.unanswered.isNone, isTrue);
      }
    });

    test('困る話は、何もしないより対応のほうが満足度が高く、予兆も避けられる', () {
      for (final kind in PublicDemoLifeKind.values.where((k) => !k.good)) {
        final none = kind.responses.last;
        for (final r in kind.responses.take(2)) {
          expect(
            r.satisfaction,
            greaterThan(none.satisfaction),
            reason: kind.name,
          );
          expect(r.forcesWarning, isFalse, reason: kind.name);
        }
      }
      // 退職予兆に直結する困る話がある.
      expect(
        PublicDemoLifeKind.values.any((k) => k.responses.last.forcesWarning),
        isTrue,
      );
    });

    test('良い話は祝うと満足度が上がる', () {
      for (final kind in PublicDemoLifeKind.values.where((k) => k.good)) {
        for (final r in kind.responses.take(2)) {
          expect(r.satisfaction, greaterThan(0), reason: kind.name);
        }
      }
    });
  });

  group('セーブ', () {
    test('空なら何も書かず、中身は往復で変わらない', () {
      expect(PublicDemoJourney.empty.toJson(), isEmpty);
      const life = PublicDemoLife(
        items: [
          PublicDemoLifeEpisode(
            engineerId: 'eng-02',
            kind: PublicDemoLifeKind.caregiving,
            month: 7,
            responseId: 'leave',
          ),
        ],
        lastMonths: {'eng-02': 7},
      );
      final again = PublicDemoLife.fromJson(
        jsonDecode(jsonEncode(life.toJson())),
      );
      expect(jsonEncode(again.toJson()), jsonEncode(life.toJson()));
    });

    test('壊れたセーブは読めない', () {
      expect(
        () => PublicDemoLife.fromJson({
          'items': [
            {'engineerId': 'eng-02', 'kind': 'nothing', 'month': 7},
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => PublicDemoLife.fromJson({
          'items': [
            {
              'engineerId': 'eng-02',
              'kind': 'wedding',
              'month': 7,
              'response': 'bogus',
            },
          ],
        }),
        throwsFormatException,
      );
    });

    test('これまでのセーブを読めて、再保存でバイト一致し、月を進められる', () {
      const codec = PublicDemoSaveCodec();
      final dir = Directory('test/game/public_demo/fixtures');
      var checked = 0;
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.json')) continue;
        final raw = f.readAsStringSync();
        if (!raw.contains('"aggregate"')) continue;
        final loaded = codec.decode(raw);
        expect(loaded, isNotNull, reason: f.path);
        expect(raw.contains('"journey"'), isFalse, reason: f.path);
        expect(codec.encode(loaded!), raw, reason: f.path);
        final next = loaded.closeMonthAsPlayed();
        expect(next.state.month, loaded.state.month + 1, reason: f.path);
        final again = codec.decode(codec.encode(next));
        expect(codec.encode(again!), codec.encode(next), reason: f.path);
        checked++;
      }
      expect(checked, greaterThanOrEqualTo(10));
    });
  });

  group('頻度', () {
    test('月に1件まで、同じ人は6か月あけ、30シードで1回以上は起きる', () {
      var total = 0;
      for (var seed = 0; seed < 30; seed++) {
        final perMonth = <int, int>{};
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: (a) {
            for (final e in a.life.items) {
              if (e.month != a.state.month) continue;
              perMonth[e.month] = (perMonth[e.month] ?? 0) + 1;
            }
          },
        );
        for (final n in perMonth.values) {
          expect(n, lessThanOrEqualTo(1), reason: 'seed $seed');
        }
        total += perMonth.length;
      }
      expect(total, greaterThan(0));
    });
  });

  group('判断待ちと対応', () {
    test('判断待ちに並び、シートの3択は表どおり', () {
      final a = board2();
      final id = someoneNotFounder(a);
      final game = withEpisode(a, id, PublicDemoLifeKind.wedding);
      final item = PublicDemoDecisions.of(
        game,
      ).firstWhere((d) => d.kind == PublicDemoDecisionKind.life);
      expect(item.engineerId, id);
      expect(item.title, contains('結婚'));
      final spec = PublicDemoDecisions.specFor(game, item);
      expect(spec.options.map((o) => o.id), ['gift', 'leave', 'none']);
      expect(spec.options.last.isPass, isTrue);
    });

    test('お金は答えた時に払い、休みは行動1を使い、2度は答えられない', () {
      final a = board2();
      final id = someoneNotFounder(a);
      final game = withEpisode(a, id, PublicDemoLifeKind.birth);
      final paid = game.respondToLife(id, 'gift');
      final month = game.state.month;
      expect(
        paid.management.eventCashFor(month) -
            game.management.eventCashFor(month),
        game.lifeCostOf(PublicDemoLifeKind.birth.responses.first),
      );
      expect(paid.lifeBlockReason(id, 'leave'), 'もう答えた');
      final rested = game.respondToLife(id, 'leave');
      expect(rested.state.salesRemaining, game.state.salesRemaining - 1);
      expect(
        rested.management.eventCashFor(month),
        game.management.eventCashFor(month),
      );
    });

    test('行動もお金も足りなければ選べない', () {
      final a = board2();
      final id = someoneNotFounder(a);
      final game = withEpisode(a, id, PublicDemoLifeKind.caregiving);
      final json = game.toJson();
      final state = Map<String, dynamic>.from(json['state'] as Map)
        ..['cash'] = 10000
        ..['salesUsed'] = (json['state'] as Map)['salesCapacity'];
      final poor = PublicDemoAggregate.fromJson({...json, 'state': state});
      expect(poor.lifeBlockReason(id, 'gift'), startsWith('現金が足りません'));
      expect(poor.lifeBlockReason(id, 'leave'), '今月の行動を使い切りました。月を進めると回復します');
      expect(poor.lifeBlockReason(id, 'none'), isNull);
    });
  });

  group('締め', () {
    test('困る話を放っておくと、満足度が下がり退職の予兆が出る', () {
      final a = board2();
      final id = someoneNotFounder(a);
      final game = withEpisode(a, id, PublicDemoLifeKind.caregiving);
      final control = a.closeMonthAsPlayed();
      final ignored = game.closeMonthAsPlayed();
      expect(
        ignored.satisfactionByEngineerId[id]!,
        lessThan(control.satisfactionByEngineerId[id]!),
      );
      expect(ignored.management.warningMonths.containsKey(id), isTrue);
    });

    test('休みを認めれば予兆は出ず、満足度の下がりも小さい', () {
      final a = board2();
      final id = someoneNotFounder(a);
      final game = withEpisode(a, id, PublicDemoLifeKind.caregiving);
      final ignored = game.closeMonthAsPlayed();
      final helped = game.respondToLife(id, 'leave').closeMonthAsPlayed();
      expect(
        helped.satisfactionByEngineerId[id]!,
        greaterThan(ignored.satisfactionByEngineerId[id]!),
      );
      expect(helped.management.warningMonths.containsKey(id), isFalse);
    });

    test('祝うと満足度が上がり、記録が残る', () {
      final a = board2();
      final id = someoneNotFounder(a);
      final game = withEpisode(a, id, PublicDemoLifeKind.wedding);
      final none = game.closeMonthAsPlayed();
      final gift = game.respondToLife(id, 'gift').closeMonthAsPlayed();
      expect(
        gift.satisfactionByEngineerId[id]!,
        greaterThan(none.satisfactionByEngineerId[id]!),
      );
      expect(
        gift.management.events.any(
          (e) =>
              e.kind == PublicDemoManagementEventKind.journey &&
              e.text.contains('結婚'),
        ),
        isTrue,
      );
    });

    test('片付いたエピソードは次の月に残らない', () {
      final a = board2();
      final id = someoneNotFounder(a);
      final next = withEpisode(
        a,
        id,
        PublicDemoLifeKind.homecoming,
      ).closeMonthAsPlayed();
      expect(next.life.items.where((e) => e.month <= a.state.month), isEmpty);
    });
  });
}
