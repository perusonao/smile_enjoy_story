// PUBLIC-DEMO-HOME-UI-3B: the bottom navigation (ホーム/社員/営業/会計/メニュー)
// must switch between real logical tab surfaces rather than scroll-jump to
// an anchor inside HOME's own list (the PUBLIC-DEMO-HOME-UI-3A behavior this
// Issue replaces). This suite pins that contract directly, on the real
// screen and the real PublicDemoAggregate behind it:
//
//  * each destination shows its own tab's content, and HOME's content is
//    structurally gone (not merely off-screen) once another tab is
//    selected — the "old anchor-only behavior" this Issue's acceptance
//    criteria ask to prove absent;
//  * NavigationBar.selectedIndex always agrees with which tab is showing;
//  * selecting a tab never mutates game/domain state — only a bound
//    gameplay command may, and no destination is one.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';

import 'public_demo_tab_test_helpers.dart';

PublicDemoState currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

PublicDemoWorkflowState currentWorkflow(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic)
            .workflow
        as PublicDemoWorkflowState;

Finder actionButton(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

/// The CTA belonging to a specific "今月の重要タスク" row, found by that
/// row's own title — never by its (shared, ambiguous) "対応する" label,
/// since 営業 and 採用 can both render that same label at once.
///
/// SES HOME Final Density: this CTA used to be icon-only (an `IconButton`,
/// not a `TextButton` printing "対応する"/"確認する") — its real label
/// reaches assistive technology via `Semantics.label` instead. See
/// `public_demo_01_home_final_density_test.dart` for the dedicated
/// Semantics coverage.
///
/// SES HOME Final Touch: the whole tile is the tap target now (a plain,
/// non-interactive `Icon` draws the trailing arrow — see
/// `_ImportantTaskCell`'s own doc in
/// public_demo_home_presentation_components.dart), keyed
/// `important-task-cta-<title>` — found directly by that key instead of by
/// an `IconButton` that no longer exists.
Finder importantTaskCta(String title) =>
    find.byKey(Key('important-task-cta-$title'));

/// Advances one month via the real monthly-close CTA and its confirmation
/// dialog — the same path every other suite in this directory uses (see
/// `public_demo_01_home3_integration_test.dart`'s `tapAndDismissMonthEnd`).
/// Used only to reach a month where a different [_recruitmentTaskActionKinds]
/// action becomes eligible than in fresh April, so the 採用 regression test
/// below is not confounded by 営業's own row being eligible at the same time.
Future<void> tapAndDismissMonthEnd(WidgetTester tester) async {
  final cta = find.byKey(const Key('public-demo-monthly-primary-cta'));
  await tester.ensureVisible(cta);
  await tester.pumpAndSettle();
  await tester.tap(cta);
  await tester.pumpAndSettle();
  // Issue #168: April's own outstanding, already-legal action (Sato, ready
  // and untouched from a fresh game) now produces a genuine Month Guard
  // warning here — proceed past it, exactly as every other Public Demo
  // suite that closes a fresh April now does.
  await dismissMonthGuardIfPresent(tester);
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
  final confirm = find.widgetWithText(FilledButton, '確認');
  if (confirm.evaluate().isNotEmpty) {
    await tester.tap(confirm);
    await tester.pumpAndSettle();
  }
  // SES ISSUE-232 Phase B: this confirm (or, with no event dialog, the CTA
  // tap itself) can be exactly what lets `_commitAggregate` run and the
  // Monthly Management Report appear — a no-op otherwise.
  await dismissMonthlyReportIfPresent(tester);
}

Future<void> pumpDemo(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: PublicDemo01PlaceholderScreen()),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('PUBLIC-DEMO-HOME-UI-3B: real bottom-navigation tab surfaces', () {
    testWidgets(
      'each destination shows its own tab content, and switching away from '
      'HOME removes HOME\'s own subtree entirely — a real tab switch, not '
      'a scroll-jump that leaves everything mounted',
      (tester) async {
        await pumpDemo(tester);

        // HOME (index 0, the default): its own dashboard section is
        // present, and the content that used to live below it on the same
        // screen (the employee sales-progression card) is not.
        expect(find.byType(PublicDemoHomeView), findsOneWidget);
        expect(actionButton('スキルシート確認'), findsNothing);

        // 社員: the employee card is real content here, and — the actual
        // proof this is a tab switch, not a scroll — HOME's own dashboard
        // section is gone from the tree entirely, not merely scrolled
        // past.
        await switchPublicDemoTab(tester, PublicDemoTab.employees);
        expect(actionButton('スキルシート確認'), findsOneWidget);
        expect(find.byType(PublicDemoHomeView), findsNothing);

        // 営業: the recruiting/assignment pipeline's tab. April renders no
        // card of its own here (nothing to sell yet), but this proves the
        // negative half of the same fact: 社員's content does not leak
        // into 営業 either.
        await switchPublicDemoTab(tester, PublicDemoTab.sales);
        expect(actionButton('スキルシート確認'), findsNothing);
        expect(find.byType(PublicDemoHomeView), findsNothing);

        // 会計: the finance summary is real content here.
        await switchPublicDemoTab(tester, PublicDemoTab.accounting);
        expect(
          find.byKey(const Key('public-demo-finance-summary')),
          findsOneWidget,
        );
        expect(find.byType(PublicDemoHomeView), findsNothing);

        // メニュー: the dev/test menu toggle is real content here.
        await switchPublicDemoTab(tester, PublicDemoTab.menu);
        expect(
          find.byKey(const Key('public-demo-dev-menu-toggle')),
          findsOneWidget,
        );
        expect(find.byType(PublicDemoHomeView), findsNothing);

        // Back to ホーム: the dashboard section returns, and the employee
        // card is gone again.
        await switchPublicDemoTab(tester, PublicDemoTab.home);
        expect(find.byType(PublicDemoHomeView), findsOneWidget);
        expect(actionButton('スキルシート確認'), findsNothing);
      },
    );

    testWidgets(
      'NavigationBar.selectedIndex always agrees with which tab is showing',
      (tester) async {
        await pumpDemo(tester);

        NavigationBar navBar() => tester.widget<NavigationBar>(
          find.byKey(const Key('public-demo-bottom-nav')),
        );

        expect(navBar().selectedIndex, 0);

        // 第3段階: 下部タブは4つ（ホーム/人/営業/会計）。設定（旧メニュー）は
        // 上部バーの⚙で開き、開いている間の下部タブはホームを指す。
        const order = [
          (PublicDemoTab.employees, 1),
          (PublicDemoTab.sales, 2),
          (PublicDemoTab.accounting, 3),
          (PublicDemoTab.menu, 0),
          (PublicDemoTab.home, 0),
        ];
        for (final (tab, expectedIndex) in order) {
          await switchPublicDemoTab(tester, tab);
          expect(navBar().selectedIndex, expectedIndex, reason: '$tab');
        }
      },
    );

    testWidgets(
      'selecting a tab never mutates game/domain state — only a bound '
      'gameplay command may',
      (tester) async {
        await pumpDemo(tester);
        final beforeState = currentState(tester).toJson();
        final beforeWorkflow = currentWorkflow(tester).toJson();

        for (final tab in PublicDemoTab.values) {
          await switchPublicDemoTab(tester, tab);
        }

        expect(currentState(tester).toJson(), beforeState);
        expect(currentWorkflow(tester).toJson(), beforeWorkflow);
      },
    );

    testWidgets(
      'tapping the already-selected ホーム destination scrolls it to the '
      'top instead of doing nothing — the one convenience carried over '
      'from the retired scroll-jump design, not a second mutation path',
      (tester) async {
        // 第3段階: HOME は 360×800 でスクロールなしに収まるため、低い画面で
        // スクロールさせてから確かめる。
        tester.view.physicalSize = const Size(360, 420);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await pumpDemo(tester);

        // Scroll HOME down first.
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        final scrolledOffset = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels;
        expect(scrolledOffset, greaterThan(0));

        // Re-tapping ホーム while already on it scrolls back to the top —
        // it does not merely no-op, and it still never touches domain
        // state.
        final before = currentState(tester).toJson();
        await tester.tap(find.byKey(const Key('public-demo-nav-home')));
        await tester.pumpAndSettle();
        expect(
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .pixels,
          0,
        );
        expect(currentState(tester).toJson(), before);
      },
    );
  });

}
