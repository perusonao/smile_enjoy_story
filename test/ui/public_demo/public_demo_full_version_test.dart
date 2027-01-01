// 製品版の買い切り: 体験版の1年制限・購入の入口・解放後の3モード（360×800）.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smile_enjoy_story/app/purchase/full_version_controller.dart';
import 'package:smile_enjoy_story/app/purchase/purchase_gateway.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../app/purchase/fake_purchase_gateway.dart';
import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

class _SaveService extends PublicDemoSaveService {
  _SaveService(this.saved);
  PublicDemoAggregate? saved;
  int clears = 0;

  @override
  Future<PublicDemoAggregate?> load() async => saved;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async {
    clears++;
    return true;
  }
}

void main() {
  late FakePurchaseGateway gateway;
  late FullVersionController controller;

  Future<_SaveService> pump(
    WidgetTester tester, {
    PublicDemoAggregate? saved,
    bool owned = false,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (owned) FullVersionController.ownedKey: true,
    });
    gateway = FakePurchaseGateway();
    controller = FullVersionController(gateway, restoreGrace: Duration.zero);
    addTearDown(controller.dispose);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final save = _SaveService(saved);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(
          saveService: save,
          fullVersion: controller,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return save;
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  const modeSelect = Key('public-demo-mode-select');

  test('リリースの既定: 体験版は1年で終わる', () {
    expect(PublicDemoPlayMode.trialUnlimitedYears, isFalse);
    expect(PublicDemoPlayMode.trial.canContinueAfterYearEnd, isFalse);
  });

  testWidgets('未購入は選ぶ画面を出さず、設定から購入して3モードを始められる', (tester) async {
    final save = await pump(tester);
    expect(find.byKey(modeSelect), findsNothing);

    await switchPublicDemoTab(tester, PublicDemoTab.menu);
    await tapKey(tester, 'public-demo-menu-full-version');
    expect(find.text('¥800で購入する'), findsOneWidget);
    expect(find.byKey(const Key('public-demo-full-version-restore')), findsOne);
    expect(tester.takeException(), isNull);

    // キャンセルは知らせるだけで、解放しない.
    await tester.tap(find.byKey(const Key('public-demo-full-version-buy')));
    await tester.pump();
    gateway.emit(PurchaseEventStatus.canceled);
    await tester.pumpAndSettle();
    expect(find.textContaining('キャンセルしました'), findsOneWidget);
    expect(controller.isOwned, isFalse);

    await tester.tap(find.byKey(const Key('public-demo-full-version-buy')));
    await tester.pump();
    gateway.emit(PurchaseEventStatus.purchased);
    await tester.pumpAndSettle();
    await tapKey(tester, 'public-demo-full-version-choose-mode');
    expect(find.byKey(modeSelect), findsOneWidget);

    // 戻ると今の会社はそのまま.
    await tapKey(tester, 'public-demo-mode-select-back');
    expect(find.byKey(modeSelect), findsNothing);
    expect(save.clears, 0);

    // 選んで確認をやめても消えない.
    await tapKey(tester, 'public-demo-menu-full-version');
    await tapKey(tester, 'public-demo-full-version-choose-mode');
    await tapKey(tester, 'public-demo-mode-bankruptcy-start');
    await tapKey(tester, 'public-demo-mode-switch-cancel');
    expect(save.clears, 0);

    await tapKey(tester, 'public-demo-mode-fixed-2');
    await tapKey(tester, 'public-demo-mode-switch-confirm');
    expect(save.clears, 1);
    expect(find.byKey(modeSelect), findsNothing);
    expect(find.textContaining('1年目・1/12か月目'), findsOneWidget);
  });

  testWidgets('購入済みの新規開始は遊び方を選ぶ', (tester) async {
    await pump(tester, owned: true);
    expect(find.byKey(modeSelect), findsOneWidget);
    expect(find.byKey(const Key('public-demo-mode-select-back')), findsNothing);
  });

  testWidgets('購入済みでも続きは選ぶ画面を出さない', (tester) async {
    await pump(tester, owned: true, saved: PublicDemoAggregate.initial());
    expect(find.byKey(modeSelect), findsNothing);
  });

  testWidgets('体験版の年度末: 次の年へは進めず、購入の入口が出る', (tester) async {
    final done = PublicDemoStrategyBot.run(
      3,
      PublicDemoStrategyPolicy.standard,
    ).finalAggregate;
    expect(done.state.fiscalYearCompleted, isTrue);
    await pump(tester, saved: done);
    await switchPublicDemoTab(tester, PublicDemoTab.accounting);
    expect(
      find.byKey(const Key('public-demo-year-end-continue-button')),
      findsNothing,
    );
    // 年度結果のページ送りの最後にも入口があり、360×800で崩れない.
    await tapKey(tester, 'public-demo-year-end-open-result');
    for (var page = 0; page < 3; page++) {
      await tapKey(tester, 'public-demo-year-end-page-next');
    }
    expect(tester.takeException(), isNull);
    final inSheet = find.descendant(
      of: find.byKey(const Key('public-demo-year-end-sheet')),
      matching: find.byKey(const Key('public-demo-year-end-upgrade-button')),
    );
    expect(tester.getRect(inSheet).bottom, lessThanOrEqualTo(800));
    await tester.tap(inSheet);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-full-version-sheet')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
