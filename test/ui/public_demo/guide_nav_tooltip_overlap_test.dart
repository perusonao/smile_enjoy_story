// 2027-01-02: 「ガイドの吹き出しにナビのチップ（社員・営業）が重なる」の再発.
//
// 下のタブ（NavigationBar）はラベルと同じ文字の吹き出し（Tooltip）を、タブの
// 42px 上に出す。ブラウザはタブを押したあともマウスが乗ったままになるので、
// すぐ上のガイドの帯にチップが重なった（端末は長押しで同じ）。タップだけの
// テストでは出ないため、過去の走査では再現できなかった。
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _Service extends PublicDemoSaveService {
  _Service(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

/// 4月〜9月（ガイドが出る月）の、自動プレイの月の始まり.
Map<int, PublicDemoAggregate> _scenes() {
  final out = <int, PublicDemoAggregate>{};
  PublicDemoStrategyBot.run(
    0,
    PublicDemoStrategyPolicy.redesign[1],
    onMonthStart: (a) => out.putIfAbsent(a.state.month, () => a),
  );
  return {
    for (final e in out.entries)
      if (e.key >= 4 && e.key < 10) e.key: e.value,
  };
}

void main() {
  for (final (size, scale) in const [
    (Size(360, 800), 1.0),
    (Size(320, 568), 1.3),
    (Size(390, 844), 1.0),
    (Size(1280, 800), 1.0),
  ]) {
    testWidgets('下のタブを指しても押し続けても、ガイドの文にチップが重ならない（$size 文字$scale倍）', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
      var checked = 0;
      final scenes = _scenes();
      expect(scenes, isNotEmpty);
      for (final scene in scenes.entries) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          MaterialApp(
            theme: SesTheme.build(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: PublicDemo01PlaceholderScreen(
              key: UniqueKey(),
              saveService: _Service(scene.value),
              guideStore: PublicDemoGuideStore(enabledByDefault: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        /// ガイドの帯に重なる、タブの名前のチップ（画面のナビの外に出た文字）.
        List<String> chips(String tab, String label) {
          final bubble = find.byKey(const Key('public-demo-guide-bubble'));
          if (bubble.evaluate().isEmpty) return const [];
          checked++;
          final guide = tester.getRect(bubble);
          final nav = tester.getRect(
            find.byKey(const Key('public-demo-bottom-nav')),
          );
          return [
            for (final e in find.text(label).evaluate())
              if (tester.getRect(find.byWidget(e.widget)) case final rect
                  when rect.overlaps(guide) && !nav.overlaps(rect))
                '${scene.key}月 $tab: 「$label」$rect が案内 $guide に重なる',
          ];
        }

        for (final (tab, label) in const [
          ('home', 'ホーム'),
          ('employees', '社員'),
          ('sales', '営業'),
          ('accounting', '会計'),
        ]) {
          final item = find.byKey(Key('public-demo-nav-$tab'));
          // ブラウザ: 押したあとマウスが乗ったままになる.
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);
          await tester.tap(item);
          await mouse.moveTo(tester.getCenter(item));
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();
          expect(chips(tab, label), isEmpty);
          await mouse.removePointer();
          await tester.pumpAndSettle();
          // 端末: 長押し.
          final press = await tester.startGesture(tester.getCenter(item));
          await tester.pump(const Duration(seconds: 1));
          expect(chips(tab, label), isEmpty);
          await press.up();
          await tester.pumpAndSettle(const Duration(seconds: 2));
        }
      }
      expect(checked, greaterThan(10));
    });
  }
}
