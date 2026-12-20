// 社員タブ（顔カード・状態バッジ・縮小表示）と営業タブ（取引先の信頼度バー）
// （Owner決定 2026-12-20）: 360×800 で、人数が多くてもスクロールしない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

/// 社員が [count] 人以上になった盤面（なければ、いちばん人数の多い盤面）.
PublicDemoAggregate _boardWith(int count) {
  PublicDemoAggregate? best;
  for (final seed in [3, 5, 8, 11, 14, 17, 20, 23, 26]) {
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      continueYears: 3,
      onMonthStart: (a) {
        if (best == null ||
            a.workflow.engineers.length > best!.workflow.engineers.length) {
          best = a;
        }
      },
    );
    if (best!.workflow.engineers.length >= count) break;
  }
  return best!;
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, PublicDemoTab tab) async {
  await tester.tap(find.byKey(tab.navKey));
  await tester.pumpAndSettle();
}

double _maxScroll(WidgetTester tester) {
  var max = 0.0;
  for (final element in find.byType(Scrollable).evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis == Axis.vertical && position.hasContentDimensions) {
      if (position.maxScrollExtent > max) max = position.maxScrollExtent;
    }
  }
  return max;
}

void main() {
  test('表示の大きさは人数で変わる（6人まで顔カード、7人以上は縮小）', () {
    expect(PublicDemoPeopleDensity.forCount(3), PublicDemoPeopleDensity.large);
    expect(PublicDemoPeopleDensity.forCount(5), PublicDemoPeopleDensity.medium);
    expect(
      PublicDemoPeopleDensity.forCount(7),
      PublicDemoPeopleDensity.compact,
    );
    expect(
      PublicDemoPeopleDensity.forCount(11),
      PublicDemoPeopleDensity.compact,
    );
    expect(
      PublicDemoPeopleDensity.compact.height,
      lessThan(PublicDemoPeopleDensity.large.height),
    );
  });

  test('満足度のハートは5個で、満足度に合わせて埋まる', () {
    expect(PublicDemoHearts.filledOf(0), 0);
    expect(PublicDemoHearts.filledOf(50), 3);
    expect(PublicDemoHearts.filledOf(100), 5);
  });

  testWidgets('社員タブ: 人数が多くても360×800でスクロールしない', (tester) async {
    final game = _boardWith(7);
    expect(game.workflow.engineers.length, greaterThanOrEqualTo(7));
    await _pump(tester, game);
    await _tab(tester, PublicDemoTab.employees);
    expect(find.byKey(const Key('public-demo-people-top')), findsOneWidget);
    // 総務のひより（紫のバッジ）が並ぶ.
    expect(
      find.byKey(const Key('public-demo-staff-row-hiyori')),
      findsOneWidget,
    );
    // 下の大きな「募集する」ボタン.
    expect(
      find.byKey(const Key('public-demo-people-recruit-button')),
      findsOneWidget,
    );
    expect(_maxScroll(tester), 0, reason: '${game.workflow.engineers.length}人');
    expect(tester.takeException(), isNull);
  });

  testWidgets('営業タブ: 取引先の信頼度（数値）と「新しい会社を開拓する」が出て、スクロールしない', (tester) async {
    final game = _boardWith(7);
    await _pump(tester, game);
    await _tab(tester, PublicDemoTab.sales);
    expect(find.byKey(const Key('public-demo-client-strip')), findsOneWidget);
    expect(find.textContaining('開拓'), findsWidgets);
    final first = game.clientBook.clientIds.first;
    expect(
      find.byKey(Key('public-demo-client-tile-points-$first')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-prospect-button')),
      findsOneWidget,
    );
    expect(_maxScroll(tester), 0);
    expect(tester.takeException(), isNull);
  });
}
