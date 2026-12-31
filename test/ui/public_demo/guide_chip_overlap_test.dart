// Owner決定 2026-12-28: ガイドの案内は操作対象に重ねない（360×800）.
// 案内は下のひより1行の場所に出るので、中央の画面（カード・オフィス・札・
// ボタンのすべて）にも下のタブにも重ならない. 10月から先は案内を出さない.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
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

/// 自動プレイの各月の始まり（1年目と2年目の盤面）.
Map<String, PublicDemoAggregate> _scenes() {
  final out = <String, PublicDemoAggregate>{};
  for (var seed = 0; seed < 2; seed++) {
    for (var p = 0; p < PublicDemoStrategyPolicy.redesign.length; p++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign[p],
        onMonthStart: (a) => out['seed$seed policy$p ${a.state.month}月'] = a,
      );
    }
  }
  return out;
}

void main() {
  testWidgets('案内は中央の画面と下のタブに重ならず、文は切れず、10月からは出ない（360×800）', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    var checked = 0;
    final problems = <String>[];
    for (final scene in _scenes().entries) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: PublicDemo01PlaceholderScreen(
            key: UniqueKey(),
            saveService: _Service(scene.value),
            guideStore: PublicDemoGuideStore(enabledByDefault: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final tab in const ['home', 'sales', 'employees']) {
        if (tab != 'home') {
          await tester.tap(find.byKey(Key('public-demo-nav-$tab')));
          await tester.pumpAndSettle();
        }
        final at = '${scene.key} $tab';
        expect(tester.takeException(), isNull, reason: at);
        final bubble = find.byKey(const Key('public-demo-guide-bubble'));
        if (bubble.evaluate().isEmpty) continue;
        checked++;
        if (scene.value.state.month >= PublicDemoGuide.endMonth &&
            find
                .byKey(const Key('public-demo-guide-progress'))
                .evaluate()
                .isNotEmpty) {
          problems.add('$at: 後半に案内が出ている');
        }
        final rect = tester.getRect(bubble);
        for (final key in const [
          'public-demo-frame-center',
          'public-demo-bottom-nav',
          'public-demo-top-bar',
          'public-demo-earning-band',
        ]) {
          final other = tester.getRect(find.byKey(Key(key)));
          if (rect.overlaps(other.deflate(0.5))) {
            problems.add('$at: $key $other / 案内 $rect');
          }
        }
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byKey(const Key('public-demo-guide-text')),
            matching: find.byType(RichText),
          ),
        );
        if (text.didExceedMaxLines) problems.add('$at: 案内文が切れている');
      }
    }
    expect(checked, greaterThan(50));
    expect(problems, isEmpty);
  });

  testWidgets('低い画面・横向き・大きい文字・下の安全領域でも、案内は下のタブに重ならない', (tester) async {
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    final scene = _scenes().values.firstWhere((a) => a.state.month == 4);
    for (final (size, inset) in const [
      (Size(360, 800), 34.0),
      (Size(360, 640), 0.0),
      (Size(320, 568), 0.0),
      (Size(667, 375), 0.0),
    ]) {
      for (final scale in const [1.0, 1.3]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        tester.view.padding = FakeViewPadding(bottom: inset);
        tester.view.viewPadding = FakeViewPadding(bottom: inset);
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
              saveService: _Service(scene),
              guideStore: PublicDemoGuideStore(enabledByDefault: true),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final at = '$size 文字$scale倍 下$inset';
        expect(tester.takeException(), isNull, reason: at);
        final bubble = tester.getRect(
          find.byKey(const Key('public-demo-guide-bubble')),
        );
        final nav = tester.getRect(
          find.byKey(const Key('public-demo-bottom-nav')),
        );
        expect(bubble.bottom, lessThanOrEqualTo(nav.top), reason: at);
      }
    }
  });

  test('10月から先は、ガイドの案内（番号つき）を返さない', () {
    var late = 0;
    for (final scene in _scenes().values) {
      if (scene.state.month < PublicDemoGuide.endMonth) continue;
      late++;
      final listed = [
        for (final d in PublicDemoDecisions.of(scene))
          if (d.listed) d,
      ];
      final hint = PublicDemoGuide.hintFor(
        scene,
        listed: listed,
        mission: PublicDemoMonthMission.of(scene, listed),
      );
      if (hint == null) continue;
      expect(PublicDemoGuide.isUnlockKey(hint.tipKey), isTrue,
          reason: hint.text);
    }
    expect(late, greaterThan(0));
  });
}
