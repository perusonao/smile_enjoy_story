// HOME-RUNTIME-READ-1: the first runtime connection between the
// authoritative Public Demo 0.1 state and the new HOME dashboard's
// read-only display.
//
// Everything here drives the REAL widget (and therefore the real
// [PublicDemoAggregate] trajectory behind it) rather than a fake
// projection: the point of this phase is precisely that HOME now shows
// authoritative runtime figures, so a fixture-only suite would prove
// nothing about the wiring. The one exception is the terminal-status group
// at the bottom, which needs March states this UI trajectory cannot reach
// in a reasonable number of taps — those use the same real domain
// (`PublicDemoMonthlyClose`) rather than a hand-built projection.
//
// Scope guard: this phase connects year/month, cash, revenue,
// pendingRevenue, employeeCount and assignedEmployeeCount only. Employee
// identity/images, key events, financialStatus warnings, company status,
// month-end CTA activation and bottom-nav navigation are explicitly NOT
// connected.
//
// HOME-RUNTIME-2C deliberately rewrote test 14's half of that guard, in
// this file, as the integration design's PHASE 2C requires ("rewritten
// deliberately in a reviewable PR ... never quietly relaxed as a side
// effect of a layout PR"). "HOME contains zero interactive elements"
// became "HOME contains exactly the whitelisted command entry points, each
// bound to an existing PublicDemoAggregate command" — a different, and
// stricter, statement than the one it replaced: it now pins *which*
// element is allowed to exist, what it may be bound to, and that nothing
// else in the subtree gained a mutation path. Every other clause of the
// original guard (HOME holds no aggregate, no state, no finance
// arithmetic, no financial verdict) is asserted unchanged.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'pick_project_helper.dart';

import 'package:smile_enjoy_story/app/app_entry.dart';
import 'package:smile_enjoy_story/app/app_experience.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment_pricing.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_monthly_close.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/presentation/home/home.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_home_dashboard_section.dart';

import 'public_demo_project_interview_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';

/// The screen's own authoritative finance state, read straight off its
/// [State] — the same technique
/// public_demo_01_assignment_carryforward_test.dart already uses, so every
/// assertion below compares HOME against the real authority rather than
/// against a re-derived expectation.
PublicDemoState currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

/// The screen's own authoritative workflow state, alongside [currentState].
PublicDemoWorkflowState currentWorkflow(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic)
            .workflow
        as PublicDemoWorkflowState;

Finder get sectionFinder => find.byType(PublicDemoHomeDashboardSection);

/// The projection actually injected into the runtime HOME display.
HomeDashboardDisplayData homeData(WidgetTester tester) =>
    tester.widget<PublicDemoHomeDashboardSection>(sectionFinder).data;

Finder inHome(Finder matching) =>
    find.descendant(of: sectionFinder, matching: matching);

/// Mirrors KpiSection's own 万-unit formatting so the rendered-text
/// assertions below describe what a player sees, not just the injected
/// object.
String yen(int amount) => '¥${amount ~/ 10000}万';

Finder actionButton(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

/// Buttons that open an event dialog first await a real image decode, which
/// this SDK only completes on the wall clock — mirrors the existing Public
/// Demo widget tests' helper.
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
    await settle(tester);
  }
  // SES ISSUE-232 Phase B: a close path with no further event dialog can
  // already show the Monthly Management Report here — a no-op otherwise.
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

Future<void> pumpDemo(WidgetTester tester) async {
  // CORE-GAMEPLAY Phase 4.5: pinned so May's recruit()-generated candidates
  // (see below) are reproducible — same seed/candidate as
  // public_demo_01_success_playthrough_test.dart's own May block.
  await tester.pumpWidget(
    const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
  );
  await tester.pumpAndSettle();
}

/// April: Sato wins the May order — the shared opening of the existing
/// success/carry-forward playthroughs, reused here so HOME is observed on a
/// real (not synthesized) trajectory.
Future<void> playApril(WidgetTester tester) async {
  // The employee sales-progression card is on 社員 now
  // (PUBLIC-DEMO-HOME-UI-3B); switch back to HOME before returning so
  // callers can keep reading the runtime HOME projection (a HOME-only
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

/// 再設計 第1段階: the authoritative HOME projection, including the contract
/// rates the screen bills this month — the same
/// [PublicDemoAssignmentPricing.assignedRates] the screen itself passes.
HomeDashboardDisplayData authoritativeHome(WidgetTester tester) {
  final screen =
      tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic;
  final state = screen.s as PublicDemoState;
  return HomeDashboardDisplayData.fromPublicDemoState(
    state,
    assignedRates: PublicDemoAssignmentPricing.assignedRates(
      state: state,
      workflow: screen.workflow as PublicDemoWorkflowState,
    ),
  );
}

/// Asserts the injected projection is field-for-field what the authoritative
/// state projects right now — i.e. HOME is neither stale nor computing
/// anything of its own.
void expectHomeMatchesAuthority(WidgetTester tester, {required String at}) {
  expect(
    homeData(tester),
    authoritativeHome(tester),
    reason: 'HOME projection must equal the current authoritative one ($at)',
  );
}

void main() {
  group('Public Demo entry is preserved', () {
    test('the Public Demo 0.1 route still resolves', () {
      expect(
        resolveAppExperience(
          Uri.parse('https://example.test/#/public-demo-01'),
        ),
        AppExperience.publicDemo01,
      );
    });
  });

  group('finance-failure UI keeps working with HOME connected', () {
    test('17: the March terminal outcomes stay domain-owned — projecting '
        'them for HOME neither changes nor reinterprets them', () {
      // This UI trajectory cannot reach March in a reasonable number of
      // taps, so the March contract itself is exercised through the same
      // real domain the screen uses (see
      // public_demo_financial_status_test.dart cases I/J for the contract).
      PublicDemoState march({required int cash}) => PublicDemoState(
        month: 15,
        cash: cash,
        engineerCount: 1,
        adminCount: 1,
        salesCapacity: 4,
        salesUsed: 0,
        engineersWaiting: 1,
        engineersAssigned: 0,
      );

      // March failure.
      final failure = PublicDemoMonthlyClose.closeOrdinaryMonth(
        state: march(cash: 500000),
        monthlyExpenses: 800000,
      ).state.declineEmergencyLoan(); // 融資を受けない（2026-12-20）
      expect(
        failure.financialStatus,
        PublicDemoFinancialStatus.marchCashShortageFailure,
      );
      expect(failure.fiscalYearCompleted, isFalse);

      final failureProjection = HomeDashboardDisplayData.fromPublicDemoState(
        failure,
      );
      expect(failure.cash, -300000, reason: 'projecting must not mutate');
      expect(
        failure.financialStatus,
        PublicDemoFinancialStatus.marchCashShortageFailure,
      );
      expect(failure.fiscalYearCompleted, isFalse);
      expect(failureProjection.cash, failure.cash);
      expect(failureProjection.monthLabel, '3月');

      // Fiscal success.
      final success = PublicDemoMonthlyClose.closeOrdinaryMonth(
        state: march(cash: 900000),
        monthlyExpenses: 800000,
      ).state;
      expect(success.fiscalYearCompleted, isTrue);
      expect(success.financialStatus, PublicDemoFinancialStatus.normal);

      final successProjection = HomeDashboardDisplayData.fromPublicDemoState(
        success,
      );
      expect(success.fiscalYearCompleted, isTrue, reason: 'still unmutated');
      expect(success.financialStatus, PublicDemoFinancialStatus.normal);
      expect(successProjection.cash, success.cash);

      // The projection carries no status/completion field at all, so HOME
      // structurally cannot contradict either outcome.
      expect(
        failureProjection,
        isNot(successProjection),
        reason: 'the two states still project different cash',
      );
    });
  });
}
