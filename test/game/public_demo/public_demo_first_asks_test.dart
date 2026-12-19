// 初回だけ強制のイベント（Owner決定 2026-12-19）:
//  * 取引先拡大: 最初の参画が決まったら「取引先を増やしますか？」を必ず選ばせる。
//    タイプを選んで進める／「しない」。2社目以降は任意.
//  * 採用活動: 2人参画したら「募集を始めますか？」を必ず選ばせる。始める／
//    まだしない。2回目以降は任意.
// 強制なのは選ぶことだけ。「しない」も選べて、詰まらない.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_first_ask.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// First aggregate (as a month opens, before any decision) satisfying [test],
/// searched over bot runs. Bots call the domain directly, so they never answer
/// the first asks — exactly the state a player sees.
PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

PublicDemoPendingDecision? _decision(PublicDemoAggregate a, String id) =>
    PublicDemoDecisions.of(a).where((d) => d.id == id).firstOrNull;

List<String> _forcedIds(PublicDemoAggregate a) => [
  for (final d in PublicDemoDecisions.forcedOf(a)) d.id,
];

bool _prospectScene(PublicDemoAggregate a) =>
    a.canStartProspecting && !a.firstAskAnswered(PublicDemoFirstAsk.clients);

bool _recruitScene(PublicDemoAggregate a) =>
    PublicDemoSalesDecisions.canRecruit(a) &&
    !a.firstAskAnswered(PublicDemoFirstAsk.recruitment);

void main() {
  group('取引先拡大（最初の参画が決まったら）', () {
    test('最初の参画が決まる前は出ない。決まったら強制で出る', () {
      final before = PublicDemoAggregate.initial();
      expect(_decision(before, 'prospect'), isNull);
      expect(_forcedIds(before), isNot(contains('prospect')));

      final scene = _scene(_prospectScene);
      expect(scene.clientBook.hasOrdered('eng-01'), isTrue);
      final d = _decision(scene, 'prospect')!;
      expect(d.title, '取引先を増やしますか？');
      expect(d.mustDecide, isTrue);
      expect(_forcedIds(scene), contains('prospect'));
    });

    test('「しない」を選べる: 行動も取引先も変わらず、強制だけ解ける', () {
      final scene = _scene(_prospectScene);
      final d = _decision(scene, 'prospect')!;
      final next = PublicDemoDecisions.apply(scene, d, 'prospect:none');
      final after = next.aggregate;
      expect(after.firstAskAnswered(PublicDemoFirstAsk.clients), isTrue);
      expect(after.clientBook.prospect, isNull);
      expect(after.state.salesRemaining, scene.state.salesRemaining);
      expect(_forcedIds(after), isNot(contains('prospect')));
    });

    test('「しない」のあとも、開拓は任意の判断として出る（強制ではない）', () {
      final scene = _scene(_prospectScene);
      final after = PublicDemoDecisions.apply(
        scene,
        _decision(scene, 'prospect')!,
        'prospect:none',
      ).aggregate;
      final again = _decision(after, 'prospect')!;
      expect(again.title, '新しい取引先を開拓するか');
      expect(again.mustDecide, isFalse);
      // 任意の判断でタイプを選べる.
      final started = PublicDemoDecisions.apply(
        after,
        again,
        'prospect:${PublicDemoProspectType.easy.name}',
      ).aggregate;
      expect(started.clientBook.prospect?.type, PublicDemoProspectType.easy);
    });

    test('タイプを選んで進める: 開拓が始まり（行動1）、強制は解ける', () {
      final scene = _scene(_prospectScene);
      for (final type in PublicDemoProspectType.values) {
        final d = _decision(scene, 'prospect')!;
        final after = PublicDemoDecisions.apply(
          scene,
          d,
          'prospect:${type.name}',
        ).aggregate;
        expect(after.clientBook.prospect?.type, type);
        expect(after.state.salesRemaining, scene.state.salesRemaining - 1);
        expect(after.firstAskAnswered(PublicDemoFirstAsk.clients), isTrue);
        expect(_forcedIds(after), isNot(contains('prospect')));
      }
    });
  });

  group('採用活動（2人参画したら）', () {
    test('2人参画するまでは出ない。参画したら強制で出る', () {
      final scene = _scene(_recruitScene);
      expect(scene.recruitmentUnlocked, isTrue);
      final d = _decision(scene, 'recruit')!;
      expect(d.title, '募集を始めますか？');
      expect(d.mustDecide, isTrue);
      expect(_forcedIds(scene), contains('recruit'));

      final early = PublicDemoAggregate.initial();
      expect(_decision(early, 'recruit'), isNull);
    });

    test('「まだしない」を選べる: お金も応募者も変わらず、強制だけ解ける', () {
      final scene = _scene(_recruitScene);
      final after = PublicDemoDecisions.apply(
        scene,
        _decision(scene, 'recruit')!,
        'recruit:later',
      ).aggregate;
      expect(after.firstAskAnswered(PublicDemoFirstAsk.recruitment), isTrue);
      expect(after.state.cash, scene.state.cash);
      expect(after.state.recruitmentMediumUsedMonth, isNull);
      expect(_forcedIds(after), isNot(contains('recruit')));
    });

    test('「まだしない」のあとも、求人は任意の判断として出る', () {
      final scene = _scene(_recruitScene);
      final after = PublicDemoDecisions.apply(
        scene,
        _decision(scene, 'recruit')!,
        'recruit:later',
      ).aggregate;
      final again = _decision(after, 'recruit')!;
      expect(again.title, '求人を出すか');
      expect(again.mustDecide, isFalse);
      final recruited = PublicDemoDecisions.apply(
        after,
        again,
        'recruit:free',
      ).aggregate;
      expect(recruited.state.recruitmentMediumUsedMonth, after.state.month);
    });

    test('始める: 求人が出て、強制は解ける（以後は任意）', () {
      final scene = _scene(_recruitScene);
      final after = PublicDemoDecisions.apply(
        scene,
        _decision(scene, 'recruit')!,
        'recruit:free',
      ).aggregate;
      expect(after.state.recruitmentMediumUsedMonth, scene.state.month);
      expect(after.firstAskAnswered(PublicDemoFirstAsk.recruitment), isTrue);
      expect(_forcedIds(after), isNot(contains('recruit')));
    });
  });

  group('セーブ', () {
    const codec = PublicDemoSaveCodec();

    test('答えていなければセーブに何も書かない（既存セーブとバイト一致）', () {
      final scene = _scene(_prospectScene);
      expect(codec.encode(scene), isNot(contains('firstAsks')));
      expect(
        codec.encode(codec.decode(codec.encode(scene))!),
        codec.encode(scene),
      );
    });

    test('答えたことはセーブに残り、読み直しても強制は戻らない', () {
      final scene = _scene(_prospectScene);
      final answered = PublicDemoDecisions.apply(
        scene,
        _decision(scene, 'prospect')!,
        'prospect:none',
      ).aggregate;
      final json = codec.encode(answered);
      expect(json, contains('firstAsks'));
      final reloaded = codec.decode(json)!;
      expect(reloaded.firstAskAnswered(PublicDemoFirstAsk.clients), isTrue);
      expect(_forcedIds(reloaded), isNot(contains('prospect')));
      expect(codec.encode(reloaded), json);
    });

    test('答える前に保存して読み直しても、強制は残る', () {
      final scene = _scene(_recruitScene);
      final reloaded = codec.decode(codec.encode(scene))!;
      expect(_forcedIds(reloaded), contains('recruit'));
    });

    test('この機能より前のセーブ: すでに開拓・求人をした人には、あとから強制で聞かない', () {
      // 開拓を始めてあるセーブ（firstAsks なし）.
      final scene = _scene(_prospectScene);
      final started = scene.startProspecting(PublicDemoProspectType.easy);
      expect(started.state.management.firstAsks, isEmpty);
      expect(started.firstAskAnswered(PublicDemoFirstAsk.clients), isTrue);
      expect(_forcedIds(started), isNot(contains('prospect')));

      // 求人を出してあるセーブ（firstAsks なし）.
      final r = _scene(_recruitScene);
      final recruited = r.recruit(PublicDemoRecruitmentMedium.free).aggregate!;
      expect(recruited.state.management.firstAsks, isEmpty);
      expect(
        recruited.firstAskAnswered(PublicDemoFirstAsk.recruitment),
        isTrue,
      );
    });

    test('知らない名前が混ざったセーブでも落ちない（読めないか、その名前を捨てて読む）', () {
      final scene = _scene(_prospectScene);
      final answered = scene.answerFirstAsk(PublicDemoFirstAsk.clients);
      final json = codec
          .encode(answered)
          .replaceFirst('"clients"', '"unknown"');
      final reloaded = codec.decode(json);
      expect(reloaded?.state.management.firstAsks ?? const <String>[], isEmpty);
    });
  });
}
