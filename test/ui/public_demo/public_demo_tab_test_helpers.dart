import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_one_on_one_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import '../../game/public_demo/test_support/public_demo_one_on_one_test_helpers.dart';
import 'public_demo_forced_decision_test_helpers.dart';

/// PUBLIC-DEMO-HOME-UI-3B: shared test helper for switching the Public
/// Demo screen's real bottom-navigation tab. HOME stopped being the one
/// screen everything lived on — content a test used to reach by scrolling
/// (`ensureVisible`) now lives on a different tab and is not built at all
/// unless that tab is selected (see `PublicDemo01PlaceholderScreen.build`'s
/// own doc). Every test that interacts with content now living outside
/// HOME switches tabs through this same helper, which taps the exact
/// `NavigationDestination` the app itself renders — never a shortcut that
/// bypasses the real navigation the production code uses.
enum PublicDemoTab { home, employees, sales, accounting, menu }

extension PublicDemoTabKey on PublicDemoTab {
  Key get navKey => switch (this) {
    PublicDemoTab.home => const Key('public-demo-nav-home'),
    PublicDemoTab.employees => const Key('public-demo-nav-employees'),
    PublicDemoTab.sales => const Key('public-demo-nav-sales'),
    PublicDemoTab.accounting => const Key('public-demo-nav-accounting'),
    // 第3段階: メニュータブは廃止し、上部バー右上の⚙（設定）に移った。
    PublicDemoTab.menu => const Key('public-demo-settings'),
  };
}

/// Taps the bottom-navigation destination for [tab] and settles. This is
/// the one mechanism PUBLIC-DEMO-HOME-UI-3B provides for reaching another
/// tab's content — it never scrolls, and it never touches game state.
Future<void> switchPublicDemoTab(WidgetTester tester, PublicDemoTab tab) async {
  // SES ISSUE-232 Phase B: a lingering Monthly Management Report from a
  // just-driven month close (see [dismissMonthlyReportIfPresent]'s own doc)
  // would otherwise block this tap under its modal barrier — always safe,
  // a no-op when nothing is showing.
  await dismissMonthlyReportIfPresent(tester);
  // 第3.5段階: 「詳しい操作」への入口は製品の画面からなくした。第2段階まで
  // の操作を確かめるテストだけが、テスト用の切り替えで入口を出す。
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = true;
  await tester.tap(find.byKey(tab.navKey));
  await tester.pumpAndSettle();
  // 再設計 第3段階: 人・営業・会計タブは標準で新しいカードだけを出す。
  // 既存テストが触る第2段階までの詳しい操作・内訳は「詳しく見る」の先。
  await openPublicDemoTabDetails(tester);
}

/// 人・営業・会計タブの「詳しい操作／内訳」表示へ切り替える（すでに詳しい
/// 表示なら何もしない）。
Future<void> openPublicDemoTabDetails(WidgetTester tester) async {
  final opener = find.byKey(const Key('public-demo-tab-details-open'));
  if (opener.evaluate().isEmpty) return;
  await tester.ensureVisible(opener);
  await tester.pumpAndSettle();
  // テスト専用の入口は、重なる吹き出しに隠れることがあるので直接押す.
  tester.widget<ButtonStyleButton>(opener).onPressed!();
  await tester.pumpAndSettle();
}

/// Issue #168 FIRST-FUN-YEAR-ONBOARDING-1: April/May/June's month-close CTA
/// now runs the same `PublicDemoMonthGuardWarningDialog` confirmation
/// `closeOrdinaryMonth()` (August-March) already used — a fixture that
/// leaves any genuinely outstanding, already-legal action untouched (e.g. an
/// applicant whose résumé a success-path test never reviews) now sees this
/// dialog before the month actually closes. A no-op when nothing is
/// outstanding, so every existing caller of this helper stays correct
/// whether or not this particular close attempt has anything to warn about.
/// Always proceeds rather than reviewing — recommended items are, by
/// design, always safe to bypass (see `public_demo_01_month_guard_
/// recommended_test.dart`'s own "このまま月末処理を進める" coverage), and a
/// fixture's own success/failure narrative is already established by the
/// real domain actions it took earlier, not by this dialog.
Future<void> dismissMonthGuardIfPresent(WidgetTester tester) async {
  final dialog = find.byKey(
    const Key('public-demo-month-guard-warning-dialog'),
  );
  if (dialog.evaluate().isEmpty) return;
  await tester.ensureVisible(
    find.byKey(const Key('public-demo-decision-option-month-guard-proceed')),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const Key('public-demo-decision-option-month-guard-proceed')),
  );
  // The month-close attempt this dialog paused now resumes past its own
  // `_precacheEventImage`/`showDialog` event sequence (if any) — the same
  // real-time image-decode wait window every other event-dialog caller in
  // this suite already gives it (fake-clock pumps never resolve
  // `MultiFrameImageStreamCompleter` on their own).
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
  // SES ISSUE-232 Phase B: some close paths (June/closeOrdinaryMonth) have
  // no further one-time event dialog after the guard — the Monthly
  // Management Report can already be showing here. A no-op when the close
  // instead still has its own event dialog pending (the report only
  // appears after that dialog is separately confirmed and the close
  // actually commits).
  await dismissMonthlyReportIfPresent(tester);
}

/// SES ISSUE-232 Phase B: dismisses the Monthly Management Report
/// (`PublicDemoMonthlyReportDialog`) if it is currently showing — a no-op
/// otherwise. Every one of the five monthly-close handlers
/// (april/may/june/july/closeOrdinaryMonth) shows this report immediately
/// after its own close has already committed (`_commitAggregate`), i.e.
/// *after* any Month Guard warning and *after* any month-specific one-time
/// event dialog (April's recruitment guidance, May's "入社・初参画！") have
/// already been resolved — so this is the last dialog in the chain, and
/// every existing caller that drives a month close through the real UI and
/// then continues interacting with the screen must call this once that
/// close attempt is otherwise done, mirroring [dismissMonthGuardIfPresent]'s
/// own "always safe to call, no-op if nothing is showing" contract.
Future<void> dismissMonthlyReportIfPresent(WidgetTester tester) async {
  final dialog = find.byKey(const Key('public-demo-monthly-report-dialog'));
  if (dialog.evaluate().isEmpty) return;
  await tester.tap(find.byKey(const Key('public-demo-monthly-report-dismiss')));
  await tester.pumpAndSettle();
  // 月末の資金ショート（Owner決定 2026-12-20）: レポートを閉じると、続けて
  // 融資かゲームオーバーかの判断シートが出る. 既定の答え方で答える.
  await resolveRescueIfOpen(tester);
}

/// 経済構造の再設計 第2段階: a waiting engineer's satisfaction now falls every
/// month and can end in a departure (founders included). A fixture whose
/// story needs [engineerId] to stay until the end calls this before a month
/// close: it holds the month's free 1on1 with them through the 営業 tab's
/// 経営判断 panel when the button is enabled, then returns to HOME. A no-op
/// once the month's 1on1 is spent or the company is locked.
Future<void> holdOneOnOneToRetain(
  WidgetTester tester,
  String engineerId,
) async {
  await switchPublicDemoTab(tester, PublicDemoTab.sales);
  final button = find.byKey(Key('public-demo-one-on-one-$engineerId'));
  if (button.evaluate().isNotEmpty) {
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    final widget = tester.widget<TextButton>(button);
    if (widget.onPressed != null) {
      await tester.tap(button);
      await tester.pumpAndSettle();
      await playOneOnOneBestWay(tester, engineerId);
    }
  }
  await switchPublicDemoTab(tester, PublicDemoTab.home);
}

/// 1on1ミニゲーム（2026-12-19）: 開いている画面で、その社員にいちばん合う
/// 聞き方を3問選び、閉じる（満足度が確実に上がる聞き方）.
Future<void> playOneOnOneBestWay(WidgetTester tester, String engineerId) async {
  final view = tester.widget<PublicDemoOneOnOneView>(
    find.byType(PublicDemoOneOnOneView),
  );
  final subject = view.game.oneOnOneSubjectFor(engineerId)!;
  final picks = bestOneOnOneChoices(subject);
  for (final pick in picks) {
    await tester.tap(find.byKey(Key('public-demo-oneonone-approach-$pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-oneonone-next')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const Key('public-demo-oneonone-close')));
  await tester.pumpAndSettle();
}

/// 第3段階: 月の表示は上部バーの「4月」（旧 MonthHeaderBar の「1年目 4月」）。
/// [month] は「4月」のような上部バーの表記。
Finder topBarMonthLabel(String month) => find.descendant(
  of: find.byKey(const Key('public-demo-top-bar')),
  matching: find.text(month),
);

/// 第3段階: 旧KPIの参画/待機タイルの代わりに、稼ぐ力帯の顔列を数える.
/// [state] は working / waiting / danger.
Finder bandFaces(String state) => find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> &&
      key.value.startsWith('public-demo-face-') &&
      key.value.endsWith('-$state');
});

/// 会計タブの企業価値の式を押して、内訳の詳細を開く.
Future<void> openPublicDemoValueDetail(WidgetTester tester) async {
  await tester.tap(
    find.byKey(const Key('public-demo-accounting-value-breakdown')),
  );
  await tester.pumpAndSettle();
}

/// [openPublicDemoValueDetail] で開いた詳細を閉じる.
Future<void> closePublicDemoValueDetail(WidgetTester tester) async {
  Navigator.of(
    tester.element(find.byKey(const Key('public-demo-accounting-value-sheet'))),
  ).pop();
  await tester.pumpAndSettle();
}
