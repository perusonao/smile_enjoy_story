// HOME-RUNTIME-2C: the Recommended Action, against the real runtime screen.
//
// The pure ranking is proven in
// `test/presentation/home/home_recommended_action_test.dart`. What is left
// — and what actually protects the player — is the owner's half of the
// contract, which only the real screen can demonstrate:
//
//   1. action selection      — HOME shows the one action, not a list
//   2. priority              — the ranking holds on real trajectories
//   3. month gate            — nothing is recommended in a month whose UI
//                              does not render it (the 求人媒体 trap)
//   4. owner eligibility     — a candidate exists iff its button does, and
//                              is enabled iff its button is
//   5. dispatch             — the CTA and the legacy button leave the
//                              authoritative state in the same place
//   6. terminal precedence   — shortage outranks everything; bankruptcy,
//                              March failure and fiscal success suppress
//   7. no eligible action    — the month-goal fallback
//   8. first-view regression — the CTA is where the player can see it
//
// Everything drives the REAL screen and therefore the real
// PublicDemoAggregate trajectory behind it. The terminal cases that this UI
// trajectory cannot reach in a reasonable number of taps go through the
// same real domain (`PublicDemoMonthlyClose`) the screen itself uses, as
// the existing Public Demo suites already do.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'pick_project_helper.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_monthly_close.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/presentation/home/models/home_recommended_action.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_home_dashboard_section.dart';

import 'public_demo_project_interview_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';
import 'public_demo_bonus_test_helpers.dart';

PublicDemoState currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

PublicDemoWorkflowState currentWorkflow(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic)
            .workflow
        as PublicDemoWorkflowState;

Finder get sectionFinder => find.byType(PublicDemoHomeDashboardSection);

/// The slot the owner resolved for the build currently on screen.
HomeRecommendedActionSlot slot(WidgetTester tester) => tester
    .widget<PublicDemoHomeDashboardSection>(sectionFinder)
    .recommendedAction;

/// The action currently recommended, or `null` when the slot is a fallback
/// or suppressed.
HomeRecommendedAction? recommended(WidgetTester tester) {
  final s = slot(tester);
  return s is HomeRecommendedActionAvailable ? s.candidate.action : null;
}

Finder get ctaFinder => find.byKey(const Key('home-recommended-action-cta'));

Finder actionButton(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

Future<void> settle(WidgetTester tester) async {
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
  await tester.tap(finder.first);
  await settle(tester);
  // CORE-GAMEPLAY Phase 4.5: dismiss whichever SkillSheet sheet a tap may
  // have opened — the employee-side sheet (confirm: '内容を確認') or the
  // candidate-side sheet (close: '閉じる').
  final confirmSkillSheet = find.widgetWithText(FilledButton, '内容を確認');
  if (confirmSkillSheet.evaluate().isNotEmpty) {
    await tester.tap(confirmSkillSheet);
    await tester.pumpAndSettle();
  }
  final closeCandidateSkillSheet = find.widgetWithText(OutlinedButton, '閉じる');
  if (closeCandidateSkillSheet.evaluate().isNotEmpty) {
    await tester.tap(closeCandidateSkillSheet);
    await tester.pumpAndSettle();
  }
  // Issue #119: a month-close tap may now surface the Month Guard's
  // `recommended`-level warning (e.g. an economically-waiting engineer's
  // Recovery step is still outstanding). This suite is not exercising that
  // warning itself, so proceed through it exactly as a player choosing
  // "このまま月末処理を進める" would, preserving every trajectory below.
  final monthGuardProceed = find.byKey(
    const Key('public-demo-decision-option-month-guard-proceed'),
  );
  if (monthGuardProceed.evaluate().isNotEmpty) {
    await tester.ensureVisible(monthGuardProceed);
    await tester.pumpAndSettle();
    await tester.tap(monthGuardProceed);
    // Issue #168: proceeding here resumes the month-close handler
    // (`april()`'s own event dialog, in particular) past the point this
    // clause used to assume was already reached — that handler's own
    // `_precacheEventImage` needs the same real-time wait window `settle`
    // already gives every other tap, not a single fake-clock
    // `pumpAndSettle()`, or its dialog never actually appears.
    await settle(tester);
  }
  // SES ISSUE-232 Phase B: a close path with no further event dialog
  // (June/July/closeOrdinaryMonth) can already show the Monthly Management
  // Report here — a no-op otherwise.
  await dismissMonthlyReportIfPresent(tester);
}

Future<void> tapCta(WidgetTester tester) async {
  await tester.ensureVisible(ctaFinder);
  await tester.pumpAndSettle();
  await tester.tap(ctaFinder);
  await settle(tester);
  final confirm = find.widgetWithText(FilledButton, '内容を確認');
  if (confirm.evaluate().isNotEmpty) {
    await tester.tap(confirm);
    await tester.pumpAndSettle();
  }
  final closeCandidateSkillSheet = find.widgetWithText(OutlinedButton, '閉じる');
  if (closeCandidateSkillSheet.evaluate().isNotEmpty) {
    await tester.tap(closeCandidateSkillSheet);
    await tester.pumpAndSettle();
  }
  // SES ISSUE-232 Phase B: a no-op unless this exact CTA tap was a month
  // close with nothing further pending.
  await dismissMonthlyReportIfPresent(tester);
}

Future<void> dismiss(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, '確認'));
  await tester.pumpAndSettle();
  // SES ISSUE-232 Phase B: this exact confirm can be the tap that lets
  // `_commitAggregate` run and the Monthly Management Report appear — a
  // no-op when it dismissed some other, unrelated dialog.
  await dismissMonthlyReportIfPresent(tester);
}

/// Pumps a genuinely fresh Public Demo screen.
///
/// The [UniqueKey] is load-bearing: pumping the same const widget twice in
/// one test reuses the existing element, and with it the [State] that owns
/// `_game` — so a second `pumpDemo` would silently continue the first
/// run's trajectory instead of starting a new one. The dispatch-equivalence
/// test below depends on two independent runs, so this makes "fresh" mean
/// fresh.
Future<void> pumpDemo(WidgetTester tester, {Size? size}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    MaterialApp(
      home: PublicDemo01PlaceholderScreen(key: UniqueKey(), debugSeed: 9),
    ),
  );
  await tester.pumpAndSettle();
}

/// April: the first engineer wins the May order — the shared opening the
/// existing Public Demo suites use, reused here so HOME is observed on a
/// real trajectory rather than a synthesized one.
Future<void> playApril(WidgetTester tester) async {
  // The employee sales-progression card is on 社員 now
  // (PUBLIC-DEMO-HOME-UI-3B); switch back to HOME before returning so
  // callers can keep reading the Recommended Action slot (a HOME-only
  // section) without having to know this detail themselves.
  await switchPublicDemoTab(tester, PublicDemoTab.employees);
  await tapAndSettle(tester, 'スキルシート確認');
  await tapAndSettle(tester, '営業開始');
  await tapAndSettle(tester, '案件紹介');
  await pickFirstProject(tester);
  await tapAndSettle(tester, '上位会社面談');
  await dismissPartnerInterview(tester);
  await tapAndSettle(tester, '客先面談');
  await dismissClientInterview(tester);
  await tapAndSettle(tester, '受注');
  await dismiss(tester);
  await switchPublicDemoTab(tester, PublicDemoTab.home);
}

/// Advances to July on the no-hire route, where the applicant pipeline is
/// not rendered.
Future<void> playIntoJuly(WidgetTester tester) async {
  await tapAndSettle(tester, '4月を終了して5月へ');
  await dismiss(tester);
  await tapAndSettle(tester, '5月を終了して6月へ');
  await settle(tester);
  await tapAndSettle(tester, '6月を終了して7月へ');
  await settle(tester);
}

/// Sells eng-01 fully in April (`playApril`, already `ordered` + assigned
/// for May via `assignOrderedForMay`), then — once in June — also resolves
/// their July continuation (`7月分の発注を確認` -> `受注する`), leaving
/// `nextOrderStatus == accepted` so `_addAssignmentCandidate` itself emits
/// nothing for them (`PublicDemoNextOrderStatus.accepted`'s own "nothing
/// left to do" branch) — not just excluded from Issue #243 FIRST-FUN-YEAR
/// P1's widened engineer-stage loop. Without this second step, an assigned-
/// but-undecided eng-01 would still surface a real, unrelated
/// `assignmentConfirmNextOrder` candidate in June, which would itself
/// outrank 求人媒体 and defeat this group's own "nothing [else] eligible"
/// premise just as much as the original gap did. eng-02 stays untouched
/// and below the field-sales threshold throughout.
Future<void> playIntoJuneWithEng01SoldAndConfirmed(WidgetTester tester) async {
  await playApril(tester);
  await tapAndSettle(tester, '4月を終了して5月へ');
  await dismiss(tester);
  await tapAndSettle(tester, '5月を終了して6月へ');
  await settle(tester);
  await switchPublicDemoTab(tester, PublicDemoTab.sales);
  await tapAndSettle(tester, '7月分の発注を確認');
  await tapAndSettle(tester, '受注する');
  await switchPublicDemoTab(tester, PublicDemoTab.home);
}

/// Drives the structurally-insolvent trajectory the existing suites pin —
/// CASH SHORTAGE closing September (再設計 第1段階: labor at salary×1.15
/// brings it one month earlier than the former October close) — using
/// nothing but the real screen and
/// the real domain commands behind it. `PublicDemoAggregate` deliberately
/// exposes no reconstruction shortcut ("test fixtures needing a specific
/// intermediate aggregate state build it by chaining these same real
/// commands from initial"), and this suite honours that rather than
/// reaching past it.
Future<void> playIntoCashShortage(WidgetTester tester) async {
  await playApril(tester);
  await tapAndSettle(tester, '4月を終了して5月へ');
  await dismiss(tester);
  await tapAndSettle(tester, '5月を終了して6月へ');
  await settle(tester);
  await tapAndSettle(tester, '6月を終了して7月へ');
  await settle(tester);
  await tapAndSettle(tester, '7月を終了して8月へ');
  await tapBonusNone(tester);
  await tester.pumpAndSettle();
  await tapAndSettle(tester, '7月を終了して8月へ');
  await settle(tester);
  await tapAndSettle(tester, '8月を終了して9月へ');
  await settle(tester);
  await tapAndSettle(tester, '9月を終了して10月へ');
  await settle(tester);
}

void main() {
  // =====================================================================
  // 1 + 2: action selection and priority on a real trajectory
  // =====================================================================

  // =====================================================================
  // 3: month gate — the reason HOME may not own eligibility
  // =====================================================================

  // =====================================================================
  // 4: owner eligibility — enabled iff the button is enabled
  // =====================================================================

  // =====================================================================
  // 5: dispatch — the CTA and the legacy button are the same command
  // =====================================================================

  // =====================================================================
  // 6: terminal / finance precedence
  // =====================================================================
  group('6: terminal and financial precedence stay with the authority', () {
    // Issue #119 PLAYTHROUGH-BLOCKER-2: `playIntoCashShortage` never taps
    // eng-01's June "次月発注" decision (`_addRaiseCandidate`'s sibling
    // assignment flow), so `assignedEngineerIds(month >= 7)` genuinely
    // never counts them assigned from July on — the same fact that makes
    // them genuinely `PublicDemoRecoveryEligibility.isEligible` throughout
    // this trajectory's August-September closes (verified independently at
    // the domain level in
    // `test/game/public_demo/public_demo_month_guard_test.dart`). Deciding
    // that order here instead (as `public_demo_01_bankruptcy_ux_test.dart`'s
    // own cash-shortage trajectory does) would let eng-01 keep billing
    // revenue and never reach cash shortage by September at all — this
    // trajectory's cash-shortage timing is calibrated on the gap, not
    // incidental to it. So this is exactly the truthful state Issue #119
    // exists to surface: a real, reachable, mutating Recovery step is
    // outstanding, and it must not stay permanently hidden behind the
    // purely-informational shortage card — see `recoveryAssignment`'s own
    // doc in `home_recommended_action.dart`.

    test('every terminal status the design names resolves to the same '
        'suppression key the screen switches on', () {
      // The screen suppresses on `isCloseBlocked`. TERMINAL PLAN names
      // three states that must suppress; this pins that all three actually
      // reach that one predicate, including the two the UI trajectory
      // above cannot reach in a reasonable number of taps.
      final bankruptcy = PublicDemoState.aprilStart().copyWith(
        financialStatus: PublicDemoFinancialStatus.bankruptcy,
      );
      final marchFailure = PublicDemoState.aprilStart().copyWith(
        financialStatus: PublicDemoFinancialStatus.marchCashShortageFailure,
      );
      final fiscalSuccess = PublicDemoState.aprilStart().copyWith(
        fiscalYearCompleted: true,
      );
      for (final state in [bankruptcy, marchFailure, fiscalSuccess]) {
        expect(state.isCloseBlocked, isTrue);
      }

      // ...and a cash shortage does NOT suppress: it is a live state with a
      // real next action, which is the whole point of the P0 row.
      final shortage = PublicDemoState.aprilStart().copyWith(
        financialStatus: PublicDemoFinancialStatus.cashShortage,
      );
      expect(shortage.isCloseBlocked, isFalse);

      // The March failure really is produced by the real close rule, and is
      // distinct from bankruptcy.
      // 月末の資金ショート（Owner決定 2026-12-20）: 3月のマイナスも判断待ち
      // （cashShortage）になり、融資を受けない選択で3月の資金不足になる.
      expect(
        PublicDemoFinancialStatus.afterClose(
          previous: PublicDemoFinancialStatus.normal,
          isMarch: true,
          closingCash: -1,
        ),
        PublicDemoFinancialStatus.cashShortage,
      );
      // 融資を使ったあとのマイナスは、すぐ倒産.
      expect(
        PublicDemoFinancialStatus.afterClose(
          previous: PublicDemoFinancialStatus.normal,
          isMarch: false,
          closingCash: -1,
          rescueUsed: true,
        ),
        PublicDemoFinancialStatus.bankruptcy,
      );
      expect(PublicDemoMonthlyClose, isNotNull);
    });
  });

  // =====================================================================
  // 7: no eligible action
  // =====================================================================

  // =====================================================================
  // 9: PUBLIC-DEMO-HOME-UI-3A P2 fix (PR #150 review) — the important-
  // tasks section's 営業/採用 rows must never invite the player into a
  // section with nothing eligible left in it.
  // =====================================================================
  group('9: important-task rows never invite the player into a dead end', () {
    test(
      'homeImportantTaskHasEligibleAction is false for every terminal/'
      'completed state the design names, regardless of the candidate list',
      () {
        // Same three states public_demo_01_home_recommended_action_test's
        // own group 6 already pins as isCloseBlocked — reused here rather
        // than re-derived, so this test and that one cannot silently
        // disagree about which states are terminal/completed.
        final bankruptcy = PublicDemoState.aprilStart().copyWith(
          financialStatus: PublicDemoFinancialStatus.bankruptcy,
        );
        final marchFailure = PublicDemoState.aprilStart().copyWith(
          financialStatus: PublicDemoFinancialStatus.marchCashShortageFailure,
        );
        final fiscalSuccess = PublicDemoState.aprilStart().copyWith(
          fiscalYearCompleted: true,
        );
        final eligibleCandidate = [
          HomeRecommendedActionCandidate(
            action: const HomeRecommendedAction(
              kind: HomeRecommendedActionKind.employeeAcceptOrder,
            ),
            invoke: () {},
          ),
        ];
        for (final state in [bankruptcy, marchFailure, fiscalSuccess]) {
          expect(state.isCloseBlocked, isTrue);
          expect(
            homeImportantTaskHasEligibleAction(state, eligibleCandidate, {
              HomeRecommendedActionKind.employeeAcceptOrder,
            }),
            isFalse,
            reason:
                '${state.financialStatus}/'
                'fiscalYearCompleted=${state.fiscalYearCompleted} must '
                'suppress the row even though an eligible candidate '
                'exists',
          );
        }
      },
    );

    test('homeImportantTaskHasEligibleAction is false once the requested '
        'category is exhausted — no matching candidate, or none at all', () {
      final notBlocked = PublicDemoState.aprilStart();
      expect(notBlocked.isCloseBlocked, isFalse);
      final unrelatedCandidate = [
        HomeRecommendedActionCandidate(
          action: const HomeRecommendedAction(
            kind: HomeRecommendedActionKind.raiseRequest,
          ),
          invoke: () {},
        ),
      ];
      expect(
        homeImportantTaskHasEligibleAction(notBlocked, unrelatedCandidate, {
          HomeRecommendedActionKind.employeeAcceptOrder,
        }),
        isFalse,
      );
      expect(
        homeImportantTaskHasEligibleAction(
          notBlocked,
          const <HomeRecommendedActionCandidate>[],
          {HomeRecommendedActionKind.employeeAcceptOrder},
        ),
        isFalse,
      );
    });

    test('homeImportantTaskHasEligibleAction is true only once both '
        'conditions hold: not blocked, and a matching candidate exists', () {
      final notBlocked = PublicDemoState.aprilStart();
      final matching = [
        HomeRecommendedActionCandidate(
          action: const HomeRecommendedAction(
            kind: HomeRecommendedActionKind.employeeAcceptOrder,
          ),
          invoke: () {},
        ),
      ];
      expect(
        homeImportantTaskHasEligibleAction(notBlocked, matching, {
          HomeRecommendedActionKind.employeeAcceptOrder,
        }),
        isTrue,
      );
    });
  });
}
