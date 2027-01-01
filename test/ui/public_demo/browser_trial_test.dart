import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/app/browser_trial.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_opening_context_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

void main() {
  tearDown(() {
    BrowserTrial.isBrowserTrialForTesting = null;
    BrowserTrial.appStoreUrlForTesting = null;
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  Widget opening() => MaterialApp(
    theme: SesTheme.build(),
    home: PublicDemoOpeningContextScreen(
      startingCash: PublicDemoState.aprilStart().cash,
      monthlyFixedCost: PublicDemoSalary.baselineMonthlyExpenses,
      founders: [
        for (final e in publicDemoInitialEngineers)
          PublicDemoOpeningFounder(id: e.id, name: e.name, summary: e.summary),
      ],
      onStart: () {},
      onGuideChanged: (_) {},
    ),
  );

  test('配信ページは https の URL だけを使う', () {
    expect(BrowserTrial.appStoreUri, isNull);
    for (final bad in ['', 'javascript:alert(1)', 'http://example.com']) {
      BrowserTrial.appStoreUrlForTesting = bad;
      expect(BrowserTrial.appStoreUri, isNull, reason: bad);
    }
    BrowserTrial.appStoreUrlForTesting = 'https://example.com/app';
    expect(BrowserTrial.appStoreUri, Uri.parse('https://example.com/app'));
  });

  testWidgets('ブラウザ以外では札も導線も出ない', (tester) async {
    phone(tester);
    await tester.pumpWidget(opening());
    expect(find.text('ブラウザ体験版'), findsNothing);
    expect(find.textContaining('アプリ版'), findsNothing);
  });

  testWidgets('開始画面: 札が出て、URL がない間のアプリ版は準備中', (tester) async {
    BrowserTrial.isBrowserTrialForTesting = true;
    phone(tester);
    await tester.pumpWidget(opening());
    expect(find.text('ブラウザ体験版'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);

    await tester.tap(find.byKey(const Key('public-demo-opening-app-version')));
    await tester.pumpAndSettle();
    expect(find.textContaining('準備中です'), findsOneWidget);
    final button = tester.widget<ButtonStyleButton>(
      find.byKey(const Key('public-demo-app-version-button')),
    );
    expect(button.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('上部バーと設定: 札が出て、URL があればアプリ版を押せる', (tester) async {
    BrowserTrial.isBrowserTrialForTesting = true;
    BrowserTrial.appStoreUrlForTesting = 'https://example.com/app';
    phone(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: const PublicDemo01PlaceholderScreen(debugSeed: 9),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-top-bar-browser-trial')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('public-demo-settings')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-menu-browser-trial')),
      findsOneWidget,
    );
    final button = tester.widget<ButtonStyleButton>(
      find.byKey(const Key('public-demo-app-version-button')),
    );
    expect(button.onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });
}
