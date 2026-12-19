// 設定メニュー（Owner決定 2026-12-20）: 開発用の項目は公開版では隠し、
// 一般のプレイヤーには 遊び方（ヘルプ）・新しく始める・セーブを削除 の導線を
// 出す（取り消せない操作は確認のダイアログ付き）. 360×800.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_tab_test_helpers.dart';

class _Service extends PublicDemoSaveService {
  int clears = 0;

  @override
  Future<PublicDemoAggregate?> load() async => null;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async {
    clears++;
    return true;
  }
}

Future<_Service> _pumpMenu(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final service = _Service();
  await tester.pumpWidget(
    MaterialApp(home: PublicDemo01PlaceholderScreen(saveService: service)),
  );
  await tester.pump();
  await switchPublicDemoTab(tester, PublicDemoTab.menu);
  return service;
}

void main() {
  tearDown(() => PublicDemo01PlaceholderScreen.devMenuVisibleForTesting = null);

  testWidgets('公開版: 開発・テストメニューは見えない', (tester) async {
    PublicDemo01PlaceholderScreen.devMenuVisibleForTesting = false;
    await _pumpMenu(tester);
    expect(find.byKey(const Key('public-demo-dev-menu-toggle')), findsNothing);
    expect(find.textContaining('開発・テスト'), findsNothing);
    expect(find.textContaining('テスト：'), findsNothing);
    expect(find.textContaining('全判断'), findsNothing);
    // プレイヤー向けの導線は残る.
    expect(find.byKey(const Key('public-demo-menu-help')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-menu-new-game')), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-menu-delete-save')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('開発ビルド: 開発・テストメニューは出る', (tester) async {
    PublicDemo01PlaceholderScreen.devMenuVisibleForTesting = true;
    await _pumpMenu(tester);
    expect(
      find.byKey(const Key('public-demo-dev-menu-toggle')),
      findsOneWidget,
    );
  });

  testWidgets('ヘルプが開く', (tester) async {
    PublicDemo01PlaceholderScreen.devMenuVisibleForTesting = false;
    await _pumpMenu(tester);
    await tester.tap(find.byKey(const Key('public-demo-menu-help')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-help-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-help-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-help-dialog')), findsNothing);
  });

  for (final (rowKey, dialogKey, confirmKey) in [
    (
      'public-demo-menu-new-game',
      'public-demo-new-game-dialog',
      'public-demo-new-game-confirm',
    ),
    (
      'public-demo-menu-delete-save',
      'public-demo-delete-save-dialog',
      'public-demo-delete-save-confirm',
    ),
  ]) {
    testWidgets('$rowKey: 確認のダイアログを挟み、キャンセルでは何も消えない', (tester) async {
      PublicDemo01PlaceholderScreen.devMenuVisibleForTesting = false;
      final service = await _pumpMenu(tester);
      await tester.tap(find.byKey(Key(rowKey)));
      await tester.pumpAndSettle();
      expect(find.byKey(Key(dialogKey)), findsOneWidget);
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();
      expect(find.byKey(Key(dialogKey)), findsNothing);
      expect(service.clears, 0);

      await tester.tap(find.byKey(Key(rowKey)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(confirmKey)));
      await tester.pumpAndSettle();
      expect(service.clears, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
