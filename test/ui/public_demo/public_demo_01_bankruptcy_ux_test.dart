// PLAYTEST-BLOCKER-1A regression coverage:
//
// A. August's close lands in a negative cash. 月末の資金ショート（Owner決定
//    2026-12-20）: 月を進める前に「緊急融資を受ける／受けずにゲームオーバー」を
//    必ず選ぶ強制イベントのシートが開く（閉じて先送りできない）.
// B. After game over (declined, or a second negative after the loan):
//    - the game-over screen shows the cause, restart / review actions
//    - terminal state is visibly communicated (bankruptcy card)
//    - unusable month-close CTA is absent
//    - restart action exists
// C. Taking the loan plays the loan scene (cash counts up from negative to
//    positive) and the game continues; the loan is once-only.
// D. Restart returns Public Demo to its defined initial state.
//
// The domain-level terminal guard (monthly-close is a no-op after
// bankruptcy) is already covered by public_demo_financial_status_test.dart
// (test X) and is not re-derived here.
//
// Issue #223 (FIRST-FUN-YEAR Seeded Balance Fix) tuning
// (`PublicDemoRevenue.ratePerAssignedEngineer` 500,000 -> 600,000) means a
// single continuous Sato assignment carried past June — this file's
// original fixture — no longer reaches cashShortage/bankruptcy by March at
// all (see `public_demo_01_assignment_carryforward_test.dart`'s own class
// doc for that now-successful trajectory). Rather than re-engineer an
// increasingly contrived amount of wasted discretionary spend just to force
// the same March-specific boundary, this file now drives a genuine,
// unmodified zero-revenue trajectory instead (nobody is ever hired or
// assigned — Revenue never books anything) — the exact same trajectory
// `public_demo_seeded_balance_regression_test.dart`'s own "static
// guardrail" test locks: baseline cash survives through July, closing
// August produces cashShortage (entering September), and closing September
// produces bankruptcy (entering October, isCloseBlocked). This is still a
// real, unmodified production trajectory (never a fabricated state) and
// still exercises everything PLAYTEST-BLOCKER-1A actually cares about — an
// actual cashShortage state, then a real close that commits bankruptcy —
// just via an ordinary-month close rather than the March fiscal-year close
// specifically (that distinct code path stays covered by
// public_demo_financial_status_test.dart's own March-specific cases).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_tab_test_helpers.dart';
import 'public_demo_forced_decision_test_helpers.dart';
import 'public_demo_bonus_test_helpers.dart';

// ---------------------------------------------------------------------------
// Test helpers (same shape as public_demo_01_completion_lock_ui_test.dart)
// ---------------------------------------------------------------------------

PublicDemoState _currentState(WidgetTester tester) =>
    (tester.state(
                  find.byType(
                    PublicDemo01PlaceholderScreen,
                    skipOffstage: false,
                  ),
                )
                as dynamic)
            .s
        as PublicDemoState;

Finder _actionButton(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _tapAndSettle(WidgetTester tester, String text) async {
  final finder = _actionButton(text);
  for (var i = 0; finder.evaluate().isEmpty && i < 20; i++) {
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  expect(finder, findsWidgets, reason: 'Could not find action button: $text');
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tapMonthCloseCta(tester, finder.first);
  await _settle(tester);
  // SES ISSUE-232 Phase B: a close path with no further event dialog can
  // already show the Monthly Management Report here — a no-op otherwise
  // (dismissed separately via `_dismissAnyMonthCloseDialogs` once its own
  // guard/event dialog is resolved).
  await dismissMonthlyReportIfPresent(tester);
}

/// Dismisses every dialog a month-close attempt can pause on, in whatever
/// order they actually appear, before the caller's next real widget
/// interaction — the real production sequence is: the Month Guard warning
/// (only when a real, already-legal action is genuinely outstanding — see
/// [dismissMonthGuardIfPresent]'s own doc), then, only once that proceeds,
/// whatever real one-time event dialog this exact month-close transition
/// fires (e.g. April->May's own real "採用は求人媒体から始まります" guidance,
/// a genuine `PublicDemoEventDialog`, not a fabricated one) — this zero-
/// engagement fixture (nobody is ever hired, sold, or trained all year)
/// leaves every such recommendation outstanding every month, so both kinds
/// of dialog are real and expected here, in contrast to the
/// `public_demo_01_assignment_carryforward_test.dart` family's engaged
/// fixtures, which mostly only ever see the Month Guard warning.
Future<void> _dismissAnyMonthCloseDialogs(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    final guard = find.byKey(
      const Key('public-demo-month-guard-warning-dialog'),
    );
    if (guard.evaluate().isNotEmpty) {
      await dismissMonthGuardIfPresent(tester);
      continue;
    }
    final confirm = find.widgetWithText(FilledButton, '確認');
    if (confirm.evaluate().isNotEmpty) {
      await tester.tap(confirm.first);
      await tester.pumpAndSettle();
      continue;
    }
    // SES ISSUE-232 Phase B: the Monthly Management Report is the last
    // dialog in the chain (shown only once `_commitAggregate` has already
    // run) — dismiss it exactly like the two dialogs above.
    final report = find.byKey(const Key('public-demo-monthly-report-dialog'));
    if (report.evaluate().isNotEmpty) {
      await dismissMonthlyReportIfPresent(tester);
      continue;
    }
    break;
  }
}

Future<void> _scrollToTop(WidgetTester tester) async {
  // Scroll back to top so the HOME section is visible.
  for (var i = 0; i < 5; i++) {
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
  }
}

/// Drives a genuine, unmodified zero-revenue playthrough (nobody is ever
/// hired or assigned) from April through the August close, which lands in a
/// negative cash — see this file's own class doc for the exact trajectory.
///
/// Returns with the forced rescue sheet (緊急融資かゲームオーバーか) open.
Future<void> _driveToRescueSheet(WidgetTester tester) async {
  for (final label in ['4月を終了して5月へ', '5月を終了して6月へ', '6月を終了して7月へ']) {
    await _tapAndSettle(tester, label);
    await _dismissAnyMonthCloseDialogs(tester);
  }

  // July: choose no bonus.
  await _tapAndSettle(tester, '7月を終了して8月へ');
  await tapBonusNone(tester);
  await tester.pumpAndSettle();
  await dismissMonthlyReportIfPresent(tester);
  await _dismissAnyMonthCloseDialogs(tester);

  // August: the close commits a negative cash and the forced decision opens.
  await _tapAndSettle(tester, '8月を終了して9月へ');
  await _dismissAnyMonthCloseDialogs(tester);
  await _settle(tester);
}

final _rescueSheet = find.byKey(
  const Key('public-demo-decision-sheet-rescue-9'),
);

/// Drives to the rescue sheet and declines the loan: game over. Leaves the
/// game-over screen open.
Future<void> _driveToGameOver(WidgetTester tester) async {
  await _driveToRescueSheet(tester);
  await tester.tap(
    find.byKey(const Key('public-demo-decision-option-gameover')),
  );
  await _settle(tester);
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  // 月末の資金ショートの判断: この通しは終わり方（ゲームオーバー）を調べる.
  rescueAnswer = RescueAnswer.leaveOpen;
  group('PLAYTEST-BLOCKER-1A', () {
    testWidgets('A. August close (→September) with negative cash opens the '
        'forced rescue sheet; the month cannot advance until it is answered; '
        'declining is game over', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );
      await _driveToRescueSheet(tester);

      expect(_rescueSheet, findsOneWidget);
      var state = _currentState(tester);
      expect(state.month, 9);
      expect(
        state.financialStatus,
        PublicDemoFinancialStatus.cashShortage,
        reason: 'the negative close waits for the decision',
      );
      expect(state.isRescuePending, isTrue);
      expect(state.isCloseBlocked, isFalse);
      expect(state.cash, isNegative);
      expect(
        find.byKey(const Key('public-demo-decision-option-borrow')),
        findsOneWidget,
      );

      // Forced: the system back gesture / barrier cannot dismiss it.
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(_rescueSheet, findsOneWidget);

      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-gameover')),
      );
      await _settle(tester);
      state = _currentState(tester);
      expect(state.financialStatus, PublicDemoFinancialStatus.bankruptcy);
      expect(state.isCloseBlocked, isTrue);
      expect(state.isFinanciallyTerminal, isTrue);
      expect(
        find.byKey(const Key('public-demo-game-over-screen')),
        findsOneWidget,
      );
    });

    testWidgets('B. After game over: the game-over screen explains the cause, '
        'then the home shows the terminal card, no-op close button absent, '
        'restart action exists', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );
      await _driveToGameOver(tester);

      final state = _currentState(tester);
      expect(state.financialStatus, PublicDemoFinancialStatus.bankruptcy);
      expect(
        find.byKey(const Key('public-demo-game-over-title')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-game-over-cause')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-game-over-restart')),
        findsOneWidget,
      );

      // 会社の様子を見る: back to the home.
      await tester.tap(find.byKey(const Key('public-demo-game-over-review')));
      await _settle(tester);
      expect(
        find.byKey(const Key('public-demo-game-over-screen')),
        findsNothing,
      );

      // Scroll back to top so the bankruptcy card is visible.
      await _scrollToTop(tester);

      // B1: bankruptcy terminal card is visible — player understands
      // the game ended because of bankruptcy, not a broken button.
      expect(
        find.byKey(const Key('public-demo-bankruptcy-card')),
        findsOneWidget,
        reason: 'bankruptcy card must communicate the terminal state',
      );

      // B2: the legacy no-op close button is absent.
      expect(
        find.text('9月を終了して10月へ'),
        findsNothing,
        reason:
            'month-close CTA must not be shown when it cannot execute '
            '(PLAYTEST-BLOCKER-1A)',
      );

      // B3: restart action exists.
      expect(
        find.byKey(const Key('public-demo-restart-button')),
        findsOneWidget,
        reason: 'restart button must give the player a safe exit',
      );
    });

    testWidgets('C. Taking the emergency loan plays the loan scene, the cash '
        'comes back positive and the game continues (once only)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );
      await _driveToRescueSheet(tester);
      final before = _currentState(tester);
      expect(before.isRescuePending, isTrue);

      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-borrow')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.byKey(const Key('public-demo-rescue-effect')),
        findsOneWidget,
        reason: 'the loan scene is shown',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-rescue-effect-terms')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-rescue-effect-warning')),
        findsOneWidget,
        reason: 'tells the player the next negative is the end',
      );
      await tester.tap(
        find.byKey(const Key('public-demo-rescue-effect-close')),
      );
      await _settle(tester);

      final after = _currentState(tester);
      expect(after.emergencyLoanTaken, isTrue);
      expect(after.financialStatus, PublicDemoFinancialStatus.normal);
      expect(after.cash, greaterThanOrEqualTo(0));
      expect(after.cash, before.cash + after.emergencyLoanPrincipal);
      expect(after.isCloseBlocked, isFalse);
      expect(after.isRescuePending, isFalse);
      expect(
        find.byKey(const Key('public-demo-bankruptcy-card')),
        findsNothing,
      );
    });

    testWidgets('C2. After the loan, the next negative close is game over '
        'with no second offer', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );
      await _driveToRescueSheet(tester);
      expect(
        await resolveRescueIfOpen(tester, answer: RescueAnswer.borrow),
        isTrue,
      );
      await _settle(tester);

      // Keep closing months with nobody earning until the cash runs out
      // again: that is game over straight away (no second sheet).
      for (var month = 9; month < 15; month++) {
        if (_currentState(tester).isCloseBlocked) break;
        await _tapAndSettle(tester, '$month月を終了して${month + 1}月へ');
        await _dismissAnyMonthCloseDialogs(tester);
        // A second rescue sheet must never open.
        expect(
          find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith(
                  'public-demo-decision-sheet-rescue-',
                ),
          ),
          findsNothing,
        );
      }
      final state = _currentState(tester);
      expect(state.financialStatus, PublicDemoFinancialStatus.bankruptcy);
      expect(state.isFinanciallyTerminal, isTrue);
      expect(
        find.byKey(const Key('public-demo-game-over-screen')),
        findsOneWidget,
      );
    });

    testWidgets('D. Restart returns Public Demo to its defined initial state', (
      tester,
    ) async {
      // Restart requires its isolated persistent clear to succeed. Supply the
      // normal in-memory store here; clear-failure preservation is covered by
      // public_demo_01_persistence_test.dart.
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );
      await _driveToGameOver(tester);

      final bankruptState = _currentState(tester);
      expect(
        bankruptState.financialStatus,
        PublicDemoFinancialStatus.bankruptcy,
      );

      // Tap restart on the game-over screen.
      await tester.tap(find.byKey(const Key('public-demo-game-over-restart')));
      await _settle(tester);

      // D1: state matches PublicDemoAggregate.initial().state exactly.
      final restoredState = _currentState(tester);
      final expectedInitial = PublicDemoAggregate.initial().state;
      expect(
        restoredState.month,
        expectedInitial.month,
        reason: 'month resets to initial',
      );
      expect(
        restoredState.cash,
        expectedInitial.cash,
        reason: 'cash resets to initial',
      );
      expect(
        restoredState.financialStatus,
        PublicDemoFinancialStatus.normal,
        reason: 'financial status resets to normal',
      );
      expect(restoredState.isCloseBlocked, isFalse);
      expect(restoredState.isFinanciallyTerminal, isFalse);
      expect(restoredState.fiscalYearCompleted, isFalse);
      expect(restoredState.emergencyLoanTaken, isFalse);

      // D2: bankruptcy card is gone; month-close button is back.
      expect(
        find.byKey(const Key('public-demo-bankruptcy-card')),
        findsNothing,
        reason: 'bankruptcy card must disappear after restart',
      );
      // After restart we're in April; the April close button should be
      // reachable somewhere on screen.
      final aprilButton = find.text('4月を終了して5月へ');
      // Scroll down to find it if needed.
      for (var i = 0; aprilButton.evaluate().isEmpty && i < 10; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(
        aprilButton,
        findsOneWidget,
        reason: 'April close button is available again after restart',
      );
    });
  });
}
