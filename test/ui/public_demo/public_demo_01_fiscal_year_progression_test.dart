import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'pick_project_helper.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_tab_test_helpers.dart';
import 'public_demo_forced_decision_test_helpers.dart';

// `s` (unlike the enclosing `_S` state class) is not library-private, so it
// can be read directly off the widget's State for precise assertions
// instead of scraping rendered text (mirrors
// public_demo_01_completion_lock_ui_test.dart's own helper).
PublicDemoState currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

// 12MONTH-3: proves the real widget can be driven from August onward via the
// new common ordinary-month button. Calendar-label correctness for internal
// months 13/14/15 ("1月"/"2月"/"3月", never "13月" etc.) is covered
// unconditionally at the pure-domain level by public_demo_month_label_test
// .dart; this widget test's own remaining concern is that the real UI wires
// that shared button/label through August-October, and that the
// FINANCE-FAILURE-1A+1B terminal guard (a bankrupt aggregate cannot mutate
// again) holds for the widget's own still-rendered close button too — see
// the FINANCE-FAILURE-1A+1B comment at this test's tail for why this
// playthrough does not reach March any more.
//
// April orders one engineer (Sato) via the same deterministic interview
// steps public_demo_01_success_playthrough_test.dart already exercises,
// since a "zero orders the whole way" route runs out of cash exactly at
// July's fixed bonus-close cash guard (a pre-existing, unrelated contract)
// and never reaches August at all. May and June are then driven with no
// further hiring/order-renewal interaction: neither is needed for July's
// cash guard to pass, since that guard depends only on the Revenue already
// booked from April's single order, not on any later decision.
// Matches public_demo_01_success_playthrough_test.dart's helper (ancestor
// button lookup + drag-until-visible + ensureVisible), since this test also
// taps real interactive stage buttons (スキルシート確認, 上位会社面談, ...), not
// just the always-present month-close buttons.
Finder actionButton(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

Future<void> _settleAfterPossiblePrecache(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> tapAndSettle(WidgetTester tester, String text) async {
  final finder = actionButton(text);
  for (var i = 0; finder.evaluate().isEmpty && i < 20; i++) {
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  expect(finder, findsWidgets, reason: 'Could not find action button: $text');
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tapMonthCloseCta(tester, finder.first);
  await _settleAfterPossiblePrecache(tester);
  if (text == 'スキルシート確認') {
    await tester.tap(find.widgetWithText(FilledButton, '内容を確認'));
    await tester.pumpAndSettle();
  }
  // Issue #119: proceed through the Month Guard's `recommended`-level
  // warning if a month-close tap surfaced one — this suite is not
  // exercising that warning itself. See the identical clause in
  // public_demo_01_home_recommended_action_test.dart's own tapAndSettle.
  final monthGuardProceed = find.byKey(
    const Key('public-demo-decision-option-month-guard-proceed'),
  );
  if (monthGuardProceed.evaluate().isNotEmpty) {
    await tester.ensureVisible(monthGuardProceed);
    await tester.pumpAndSettle();
    await tester.tap(monthGuardProceed);
    // Issue #168: proceeding here can resume a month-close handler's own
    // event dialog (April's, in particular), which needs the same
    // real-time precache wait every other tap already gets, not a single
    // fake-clock pumpAndSettle().
    await _settleAfterPossiblePrecache(tester);
  }
  // SES ISSUE-232 Phase B: a close path with no further event dialog
  // (June/July/closeOrdinaryMonth) can already show the Monthly Management
  // Report here — a no-op otherwise (e.g. April/May's own event dialog is
  // still pending, dismissed separately via `dismissDialog` below).
  await dismissMonthlyReportIfPresent(tester);
}

Future<void> dismissDialog(WidgetTester tester, String confirmLabel) async {
  await tester.tap(find.widgetWithText(FilledButton, confirmLabel));
  await tester.pumpAndSettle();
  // SES ISSUE-232 Phase B: a month-close event dialog's own confirm can be
  // exactly the tap that lets `_commitAggregate` run and the Monthly
  // Management Report appear — a no-op when [confirmLabel] dismissed some
  // other, unrelated dialog.
  await dismissMonthlyReportIfPresent(tester);
}

void main() {
  // 月末の資金ショートの判断: この通しは終わり方（ゲームオーバー）を調べる.
  rescueAnswer = RescueAnswer.gameOver;
  testWidgets(
    'Public Demo can be operated from August with correct calendar labels, '
    'and the terminal financial guard holds once this playthrough reaches '
    'bankruptcy (FINANCE-FAILURE-1A+1B)',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );

      // April: Sato wins the May order (deterministic interview scores),
      // matching public_demo_01_success_playthrough_test.dart's route. The
      // employee sales-progression card is on 社員 now.
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      await tapAndSettle(tester, 'スキルシート確認');
      await tapAndSettle(tester, '営業開始');
      await tapAndSettle(tester, '案件紹介');
      await pickFirstProject(tester);
      await tapAndSettle(tester, '上位会社面談');
      await playLedgerInterviews(tester);
      // The month-close CTA is HOME's own monthly primary action.
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await tapAndSettle(tester, '4月を終了して5月へ');
      await dismissMonthGuardIfPresent(tester);
      await dismissDialog(tester, '確認');
      expect(topBarMonthLabel('5月'), findsOneWidget);

      // May and June: no further hiring or order-renewal interaction. Sato's
      // April order alone is enough Revenue for July's cash guard to pass.
      await tapAndSettle(tester, '5月を終了して6月へ');
      await tapAndSettle(tester, '6月を終了して7月へ');

      // July requires confirming the (default "none") summer bonus decision
      // before the close button actually closes the month.
      await tapAndSettle(tester, '7月を終了して8月へ');
      await tester.tap(find.byKey(const Key('public-demo-summer-bonus-none')));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, '7月を終了して8月へ');
      expect(topBarMonthLabel('8月'), findsOneWidget);
      // 12MONTH-3-FIX1 P1-2 originally asserted the paid recruitment-media
      // CTA never renders past May, since no UI flow existed past month 5
      // to process a generated applicant (September-March genuinely still
      // has none — the card correctly disappears from month 9 on, verified
      // below). PR #210's merge-blocker fix retired the May-only half of
      // that premise for August specifically: `_S._recruitmentMediaCardVisible`
      // now spans May-August, and the applicant funnel
      // (`_salesApplicantProgressCards`) is no longer month-gated either, so
      // an August recruit genuinely can be processed — August is no longer
      // a dead end, it is the last real month of the window. This
      // playthrough never recruited, so the card is still visible (and
      // unused) here.
      await switchPublicDemoTab(tester, PublicDemoTab.sales);
      expect(
        find.byKey(const Key('public-demo-recruitment-media-card')),
        findsOneWidget,
      );
      await switchPublicDemoTab(tester, PublicDemoTab.home);

      // August through November: each still closes via the new shared
      // ordinary month button and lands on the next calendar label.
      //
      // FINANCE-FAILURE-1A+1B: this playthrough deliberately never renews
      // Sato's assignment past June (see the class doc above) and never
      // orders a second engineer, so Revenue (0-500,000/month) never covers
      // the founding team's fixed 942,500/month (incl. office rent 80,000) labor cost+overhead — a real
      // structural deficit, not a bug. Under the pre-FINANCE-FAILURE
      // contract that deficit accumulated as unlimited free debt all the
      // way to a false fiscal "success"; the approved contract instead
      // enters CASH SHORTAGE and then BANKRUPTCY. Economy redesign stage 1
      // (labor cost = salary x 1.15, contract-rate revenue) makes the
      // deficit larger, so shortage now comes one close earlier (closing
      // September) and bankruptcy at the October close — see
      // public_demo_monthly_close_ordinary_month_
      // test.dart's own fiscal-year test for the same trajectory verified
      // at the pure-domain level with a solvent fixture, and
      // public_demo_financial_status_test.dart for the shortage/bankruptcy
      // contract itself. Calendar-label correctness for internal months
      // 13/14/15 ("1月"/"2月"/"3月", never "13月" etc.) remains covered
      // unconditionally by public_demo_month_label_test.dart.
      const closes = [('8月を終了して9月へ', '9月'), ('9月を終了して10月へ', '10月')];
      for (final (buttonLabel, nextMonthLabel) in closes) {
        await tapAndSettle(tester, buttonLabel);
        expect(topBarMonthLabel(nextMonthLabel), findsOneWidget);
        // Checked on 営業. 経済構造の再設計 第2段階 opened recruiting from
        // April to February, so the recruitment-media card stays while the
        // company can still trade, and goes once bankruptcy (the October
        // close, below) locks it.
        await switchPublicDemoTab(tester, PublicDemoTab.sales);
        expect(
          find.byKey(const Key('public-demo-recruitment-media-card')),
          currentState(tester).isCloseBlocked ? findsNothing : findsOneWidget,
          reason: 'month $nextMonthLabel',
        );
        await switchPublicDemoTab(tester, PublicDemoTab.home);
        if (nextMonthLabel == '10月') {
          // 月末の資金ショート（Owner決定 2026-12-20）: 9月の締めで初めて
          // マイナスになり、融資かゲームオーバーかの判断（このテストは
          // 受けない側）で、そのまま倒産になる.
          expect(
            currentState(tester).financialStatus,
            PublicDemoFinancialStatus.bankruptcy,
          );
          final shortage = find.byKey(const Key('public-demo-bankruptcy-card'));
          expect(shortage, findsOneWidget);
          // HOME-RUNTIME-2A inverted this ordering deliberately: the
          // shortage warning is hoisted to the very top of the screen,
          // above the HOME summary. PUBLIC-DEMO-HOME-UI-3B moved the
          // post-close cash-flow detail to its own 会計 tab entirely, which
          // makes this an even stronger form of the same "shortage takes
          // visual priority" invariant — the two can no longer even render
          // together for a pairwise position comparison — so this checks
          // shortage-above-HOME-summary here, and the cash-flow card's own
          // presence on 会計 separately below.
          // 月末の資金ショートの強制イベント（2026-12-20）以降、倒産の画面では
          // HOMEのオフィスの絵は出ない。出ている場合だけ、倒産の札が上にあることを見る.
          final officePicture = find.byKey(
            const Key('public-demo-office-picture'),
          );
          if (officePicture.evaluate().isNotEmpty) {
            expect(
              tester.getTopLeft(shortage).dy,
              lessThan(tester.getTopLeft(officePicture).dy),
            );
          }
          await switchPublicDemoTab(tester, PublicDemoTab.accounting);
          expect(
            find.byKey(const Key('public-demo-monthly-cash-flow-card')),
            findsOneWidget,
          );
          await switchPublicDemoTab(tester, PublicDemoTab.home);
        }
      }
      expect(topBarMonthLabel('10月'), findsOneWidget);
      expect(
        currentState(tester).financialStatus,
        PublicDemoFinancialStatus.bankruptcy,
        reason:
            'closing September is the first negative-cash close and the '
            'emergency loan is declined, so this fiscal year is bankrupt',
      );

      // PLAYTEST-BLOCKER-1A: once bankrupt the month-close button is hidden,
      // not a silent no-op. The domain-level terminal guard (§22/23 test X)
      // is proven by public_demo_financial_status_test.dart.
      expect(
        find.text('10月を終了して11月へ'),
        findsNothing,
        reason:
            'month-close CTA must be hidden after bankruptcy '
            '(PLAYTEST-BLOCKER-1A)',
      );
    },
  );
}
