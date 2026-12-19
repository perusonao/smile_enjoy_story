// 社員エディットと観戦モード（Owner決定 2026-12-18 第3弾）: 入口・操作・
// 360×800 に収まること・観戦が状態を変えないこと.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_editor.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_watch_scene.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;
  int saves = 0;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async {
    aggregate = next;
    saves++;
  }

  @override
  Future<bool> clear() async => true;
}

const _size = Size(360, 800);

Future<void> _pump(WidgetTester tester, _MemorySaveService service) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

PublicDemoAggregate _board({bool withWorker = true}) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    9,
    PublicDemoStrategyPolicy.standard,
    onMonthStart: (a) {
      if (found == null &&
          a.state.month == 9 &&
          (!withWorker || a.workflow.assignments.isNotEmpty)) {
        found = a;
      }
    },
  );
  return found!;
}

Future<void> _openEmployees(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
  await tester.pumpAndSettle();
}

void main() {
  group('観戦の舞台（時間だけで決まる）', () {
    final game = _board();
    final scene = PublicDemoWatchScene.of(game);

    test('同じ時間なら同じ絵、1か月ごとに繰り返す', () {
      expect(scene.isEmpty, isFalse);
      for (final a in scene.actors) {
        final f1 = scene.frameOf(a, 3.3);
        final f2 = scene.frameOf(a, 3.3);
        expect(f1.position, f2.position);
        final again = scene.frameOf(a, 3.3 + PublicDemoWatchScene.cycle);
        expect(again.position, f1.position);
        // 舞台の外には出ない.
        for (final t in [0.0, 1.0, 2.5, 4.0, 7.7, 11.9]) {
          final p = scene.frameOf(a, t).position;
          expect(p.dx, inInclusiveRange(0, PublicDemoWatchScene.cols));
          expect(p.dy, inInclusiveRange(0, PublicDemoWatchScene.rows));
        }
      }
    });

    test('売上は納品のたびに増え、月の終わりには見込みと一致する', () {
      var last = -1;
      for (var t = 0.0; t < PublicDemoWatchScene.cycle; t += 0.25) {
        final e = scene.earnedAt(t);
        expect(e, greaterThanOrEqualTo(last));
        last = e;
      }
      expect(
        scene.earnedAt(PublicDemoWatchScene.cycle - 0.01),
        scene.salesTotal,
      );
      expect(scene.earnedAt(0.0), 0);
      expect(scene.workers.length, scene.workingCount);
    });

    test('観戦の組み立ては状態を変えない（保存した形が同じ）', () {
      const codec = PublicDemoSaveCodec();
      final before = codec.encode(game);
      PublicDemoWatchScene.of(game).feedAt(5);
      expect(codec.encode(game), before);
    });
  });

  testWidgets('社員エディット: 名前・顔・性格・能力が決められ、360×800に収まる', (tester) async {
    final game = _board();
    final service = _MemorySaveService(game);
    final id = game.workflow.engineers.last.id;
    await _pump(tester, service);
    await _openEmployees(tester);

    await tester.tap(find.byKey(const Key('public-demo-editor-entry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-editor-sheet')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(Key('public-demo-editor-pick-$id')));
    await tester.pumpAndSettle();

    // 名前.
    await tester.enterText(
      find.byKey(const Key('public-demo-editor-name-field')),
      '山田 太郎',
    );
    await tester.tap(find.byKey(const Key('public-demo-editor-name-save')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('public-demo-editor-preview-name')),
          )
          .data,
      '山田 太郎',
    );
    expect(service.aggregate.workflow.engineers.last.name, '山田 太郎');

    // 顔.
    await tester.tap(find.byKey(const Key('public-demo-editor-tab-face')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-editor-face-mentor')));
    await tester.pumpAndSettle();
    expect(service.aggregate.faceKeyOf(id), 'mentor');
    expect(tester.takeException(), isNull);

    // 性格.
    await tester.tap(
      find.byKey(const Key('public-demo-editor-tab-personality')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-editor-personality-bold')),
    );
    await tester.pumpAndSettle();
    expect(service.aggregate.personalityOf(id), PublicDemoPersonality.bold);
    expect(tester.takeException(), isNull);

    // 能力: 全部1点から、配分を変えて決める.
    await tester.tap(find.byKey(const Key('public-demo-editor-tab-ability')));
    await tester.pumpAndSettle();
    expect(find.text('残り 0 点'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('public-demo-editor-ability-save')),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const Key('public-demo-editor-minus-techOps')));
    await tester.pumpAndSettle();
    expect(find.text('残り 1 点'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('public-demo-editor-ability-save')),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const Key('public-demo-editor-plus-techDev')));
    await tester.pumpAndSettle();
    expect(find.text('残り 0 点'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('public-demo-editor-ability-save')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-editor-ability-confirm')),
    );
    await tester.pumpAndSettle();
    expect(service.aggregate.hasAuthoredAbilities(id), isTrue);
    expect(
      find.byKey(const Key('public-demo-editor-ability-done')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('public-demo-editor-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-editor-sheet')), findsNothing);
    // 社員タブにも新しい名前が出る.
    expect(find.textContaining('山田 太郎'), findsWidgets);
  });

  testWidgets('観戦モード: 売上が積み上がり、止めて速さを変えられ、状態は変わらない', (tester) async {
    final game = _board();
    final service = _MemorySaveService(game);
    await _pump(tester, service);
    await _openEmployees(tester);
    final savesBefore = service.saves;

    await tester.tap(find.byKey(const Key('public-demo-watch-entry')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('public-demo-watch')), findsOneWidget);
    expect(tester.takeException(), isNull);

    String earned() => tester
        .widget<Text>(find.byKey(const Key('public-demo-watch-earned')))
        .data!;
    final first = earned();
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(tester.takeException(), isNull);
    // 月の途中のどこかで数字が動いている（0万円のまま固まっていない）.
    await tester.tap(find.byKey(const Key('public-demo-watch-speed-4')));
    var seen = <String>{first};
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 700));
      seen.add(earned());
    }
    expect(seen.length, greaterThan(1));

    // 一時停止すると数字が止まる.
    await tester.tap(find.byKey(const Key('public-demo-watch-pause')));
    await tester.pump();
    final frozen = earned();
    await tester.pump(const Duration(seconds: 3));
    expect(earned(), frozen);

    // 人を選ぶと注目の札が変わる.
    final scene = PublicDemoWatchScene.of(game);
    final other = scene.actors.last;
    await tester.tap(find.byKey(Key('public-demo-watch-pick-${other.id}')));
    await tester.pump();
    expect(find.textContaining(other.name), findsWidgets);

    await tester.tap(find.byKey(const Key('public-demo-watch-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-watch')), findsNothing);
    expect(service.saves, savesBefore);
  });

  testWidgets('観戦モード: 舞台の人を押すと注目が移る', (tester) async {
    final game = _board();
    final service = _MemorySaveService(game);
    await _pump(tester, service);
    await _openEmployees(tester);
    await tester.tap(find.byKey(const Key('public-demo-watch-entry')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byKey(const Key('public-demo-watch-pause')));
    await tester.pump();
    final scene = PublicDemoWatchScene.of(game);
    // 参画中の人は月の頭の出勤のあと、客先の席で動かない（3〜12秒の間は同じ位置）.
    final target = scene.workers.last;
    final stage = find.byKey(const Key('public-demo-watch-stage'));
    final box = tester.getRect(stage);
    final cell = box.width / PublicDemoWatchScene.cols;
    final frame = scene.frameOf(target, 5);
    await tester.tapAt(
      box.topLeft +
          Offset(frame.position.dx * cell, (frame.position.dy - 5) * cell),
    );
    await tester.pump();
    expect(
      tester
          .widget<ChoiceChip>(
            find.byKey(Key('public-demo-watch-pick-${target.id}')),
          )
          .selected,
      isTrue,
    );
  });

  testWidgets('観戦モード: 動きを減らす設定では止めた状態から始まる', (tester) async {
    final game = _board();
    final service = _MemorySaveService(game);
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: PublicDemo01PlaceholderScreen(
          key: UniqueKey(),
          saveService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openEmployees(tester);
    await tester.tap(find.byKey(const Key('public-demo-watch-entry')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final earned = tester
        .widget<Text>(find.byKey(const Key('public-demo-watch-earned')))
        .data;
    await tester.pump(const Duration(seconds: 5));
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-watch-earned')))
          .data,
      earned,
    );
  });
}
