// HOME-RUNTIME-2A: legacy KPI cleanup + first-view consolidation.
//
// The phase is deliberately subtractive: the runtime screen used to render
// the month twice, cash three ways, and 参画/待機/社員 in two competing
// vocabularies, which pushed April's most important action (佐藤 健's
// スキルシート確認) roughly a full screen below the fold. This suite pins both
// halves of the fix — that each fact now has exactly one place on screen,
// and that the space this reclaimed actually lands the action inside the
// initial viewport — plus the boundaries the cleanup was not allowed to
// cross.
//
// Everything here drives the REAL screen (and therefore the real
// PublicDemoAggregate trajectory behind it). The exceptions are the two
// March terminal cases, which this UI trajectory cannot reach in a
// reasonable number of taps and which therefore go through the same real
// domain (PublicDemoMonthlyClose) the screen itself uses.
//
// Scope guard: the projection still carries no financialStatus and no
// fiscalYearCompleted — see the "boundaries" group.
//
// HOME-RUNTIME-2C deliberately rewrote the other half of that guard
// (group 15) here, as the integration design's PHASE 2C requires. "HOME has
// no interactive element" became "HOME has exactly one — the whitelisted
// Recommended Action CTA, bound to an existing PublicDemoAggregate
// command". That is stricter, not weaker: it pins which single element may
// exist and what it may do, where the old form only counted to zero.
// 2C also reconciled the `今月やること` slot with the Recommended Action —
// they are one slot showing one of two things, never two stacked cards —
// so the tests that pinned the month goal's presence now pin that role
// split in both directions instead.
//
// HOME-RUNTIME-2B then added the Office Stage between the Recommended
// Action and the legacy content, which pushes the legacy per-employee
// `スキルシート確認` button below the browser-chrome budget. Group 16-17's
// first-view assertion is therefore re-aimed at the Recommended Action CTA
// — the element that actually carries "the month's top action" after 2C,
// and which sits at roughly half the depth the legacy button ever did — and
// group 18/24 gained an explicit test that the legacy button is relocated
// rather than lost. The assertions themselves (painted viewport,
// browser-chrome budget, genuinely tappable) are unchanged in form and
// strength; only their subject moved, and 16-17 additionally now requires
// the Office Stage itself to be fully painted inside the same budget.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'pick_project_helper.dart';

import 'package:smile_enjoy_story/app/app_entry.dart';
import 'package:smile_enjoy_story/app/app_experience.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment_pricing.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_internal_training_transaction.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_monthly_close.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/presentation/home/home.dart';
import 'package:smile_enjoy_story/presentation/home/widgets/key_events_section.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_cash_shortage_card.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_home_dashboard_section.dart';

import 'public_demo_project_interview_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';

/// The screen's own authoritative finance state, read straight off its
/// [State] — the same technique the existing Public Demo widget suites use,
/// so every assertion below compares the UI against the real authority
/// rather than against a re-derived expectation.
PublicDemoState currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

Finder get sectionFinder => find.byType(PublicDemoHomeDashboardSection);

HomeDashboardDisplayData homeData(WidgetTester tester) =>
    tester.widget<PublicDemoHomeDashboardSection>(sectionFinder).data;

Finder inHome(Finder matching) =>
    find.descendant(of: sectionFinder, matching: matching);

/// The value rendered inside one named compact-KPI tile. Keyed rather than
/// matched loosely across the card, so "待機 shows 2名" cannot accidentally
/// be satisfied by the 社員 tile next to it.
Finder kpiTileValue(String tile, String value) => find.descendant(
  of: find.byKey(Key('home-kpi-compact-$tile')),
  matching: find.text(value),
);

/// Mirrors KpiSection's 万-unit formatting — the truncating `~/` semantics
/// HOME-RUNTIME-READ-1 introduced, which the merged KPI keeps (the deleted
/// legacy stat row used `floor()`).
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

Future<void> pumpDemo(WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
  );
  await tester.pumpAndSettle();
}

Future<void> pumpDemoAt(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await pumpDemo(tester);
}

/// April: Sato wins the May order — the shared opening of the existing
/// playthrough suites.
Future<void> playApril(WidgetTester tester) async {
  // The employee sales-progression card is on 社員 now
  // (PUBLIC-DEMO-HOME-UI-3B); switch back to HOME before returning so
  // callers can keep reading HOME's own projection without having to know
  // this detail themselves.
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

void main() {
  group('1-2: the Public Demo entry point is preserved', () {
    test('1: the Public Demo 0.1 route still resolves', () {
      expect(
        resolveAppExperience(
          Uri.parse('https://example.test/#/public-demo-01'),
        ),
        AppExperience.publicDemo01,
      );
    });
  });

  group('3-7, 14: every fact has exactly one place on screen', () {
    testWidgets('6-7: the placeholder 稼働案件/信用 tiles are gone from the '
        'runtime KPI, and the Phase 1A shell still has them', (tester) async {
      await pumpDemo(tester);

      // A tile that can only ever render "—" reads as broken on a live
      // screen, so the runtime variant drops both.
      expect(find.text('稼働案件'), findsNothing);
      expect(find.text('信用'), findsNothing);
      expect(inHome(find.text('—')), findsNothing);

      // The default (Phase 1A / HOME-UI-1A) presentation is untouched.
      await tester.pumpWidget(const MaterialApp(home: HomeShellPage()));
      await tester.pumpAndSettle();
      expect(find.text('稼働案件'), findsOneWidget);
      expect(find.text('信用'), findsOneWidget);
    });
  });

  group('18, 24: every action the cleanup touched is still reachable', () {
    testWidgets('2B: the legacy スキルシート確認 button still exists, is not on HOME '
        'any more (PUBLIC-DEMO-HOME-UI-3B moved it to its own 社員 tab, real '
        'content rather than merely scrolled past), and still works there', (
      tester,
    ) async {
      await pumpDemoAt(tester, const Size(360, 800));

      // HOME-RUNTIME-2B moved this button below the browser-chrome budget
      // (see group 16-17); PUBLIC-DEMO-HOME-UI-3B moves it off HOME
      // entirely. Neither removed it, disabled it, or changed what it
      // does — this pins the difference between "relocated" and "lost".
      expect(actionButton('スキルシート確認'), findsNothing);

      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      final button = actionButton('スキルシート確認');
      expect(button, findsOneWidget);
      expect(tester.widget<ButtonStyleButton>(button).onPressed, isNotNull);

      // Reachable and functional by ordinary scrolling, on its own tab.
      await tapAndSettle(tester, 'スキルシート確認');
      expect(actionButton('営業開始'), findsWidgets);
    });

    testWidgets('18: the internal-training action still runs the same '
        'command, with the same key and the same eligibility', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      // 序盤の選択肢を絞る（2026-12-16）: 研修は面談で落ちた時や待機が
      // 2か月続いた時に開く。4月・5月を誰も参画させずに閉じた6月から始める.
      final june = PublicDemoAggregate.initial()
          .closeApril(monthlyExpenses: 10000)
          .closeMay(week: 9, monthlyExpenses: 10000);
      expect(june.trainingUnlockedFor('eng-01'), isTrue);
      await tester.pumpWidget(
        MaterialApp(
          home: PublicDemo01PlaceholderScreen(
            saveService: _FixedSaveService(june),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Training is employee detail — on 社員 now (PUBLIC-DEMO-HOME-UI-3B).
      await switchPublicDemoTab(tester, PublicDemoTab.employees);

      final card = find.byKey(
        const Key('public-demo-internal-training-eng-01'),
      );
      final action = find.byKey(
        const Key('public-demo-internal-training-action-eng-01'),
      );
      expect(card, findsOneWidget);
      expect(action, findsOneWidget);
      expect(find.text('社内研修 ¥30,000'), findsWidgets);

      final before = currentState(tester);
      expect(before.trainingSelections.containsKey('eng-01'), isFalse);

      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action);
      await tester.pumpAndSettle();

      final after = currentState(tester);
      expect(after.trainingSelections.containsKey('eng-01'), isTrue);
      // The cost authority is untouched: the domain transaction still
      // prices the selection, at the same ¥30,000 the compacted row names,
      // and the compaction changed neither the amount nor who charges it.
      expect(PublicDemoInternalTrainingTransaction.cost, 30000);
      expect(
        after.cash,
        before.cash - PublicDemoInternalTrainingTransaction.cost,
        reason: 'the same command charges the same authoritative cost',
      );

      // Once selected the row states that and stops offering the action —
      // the pre-2A behaviour, in one line instead of a full card.
      expect(find.text('社内研修 ¥30,000（今月は社内研修）'), findsWidgets);
      expect(action, findsNothing);
      expect(card, findsOneWidget);
    });
  });

  group('19-20: the shortage card owns its own authority, above HOME', () {
    testWidgets('20: negative cash alone never produces the shortage UI', (
      tester,
    ) async {
      // Hoisting the card did not move its authority: it still renders on
      // financialStatus == cashShortage and nothing else. A deeply negative
      // balance carrying a non-shortage status renders no card at all.
      final negativeButNormal = PublicDemoState(
        month: 8,
        cash: -1500000,
        engineerCount: 2,
        adminCount: 1,
        salesCapacity: 4,
        salesUsed: 0,
        engineersWaiting: 2,
        engineersAssigned: 0,
      );
      expect(
        negativeButNormal.financialStatus,
        PublicDemoFinancialStatus.normal,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PublicDemoCashShortageCard(
              state: negativeButNormal,
              nextClose: null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('public-demo-cash-shortage-card')),
        findsNothing,
      );
      expect(find.text('資金不足：次回決算が期限です'), findsNothing);

      // And the projection HOME receives from that same state carries no
      // verdict either — see the boundaries group.
      final projection = HomeDashboardDisplayData.fromPublicDemoState(
        negativeButNormal,
      );
      expect(projection.cash, -1500000);
    });
  });

  group('22-23: the March terminal outcomes stay domain-owned', () {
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

    test('22: March cash-shortage failure is unchanged by the widened '
        'projection', () {
      final failure = PublicDemoMonthlyClose.closeOrdinaryMonth(
        state: march(cash: 500000),
        monthlyExpenses: 800000,
      ).state.declineEmergencyLoan(); // 融資を受けない（2026-12-20）

      expect(
        failure.financialStatus,
        PublicDemoFinancialStatus.marchCashShortageFailure,
      );
      expect(failure.fiscalYearCompleted, isFalse);

      final projection = HomeDashboardDisplayData.fromPublicDemoState(failure);
      expect(failure.cash, -300000, reason: 'projecting must not mutate');
      expect(
        failure.financialStatus,
        PublicDemoFinancialStatus.marchCashShortageFailure,
      );
      expect(projection.cash, failure.cash);
      expect(projection.monthLabel, '3月');
      expect(projection.waitingEmployeeCount, failure.engineersWaiting);
      expect(projection.salesRemaining, failure.salesRemaining);
    });

    test('23: fiscal success is unchanged by the widened projection', () {
      final success = PublicDemoMonthlyClose.closeOrdinaryMonth(
        state: march(cash: 900000),
        monthlyExpenses: 800000,
      ).state;

      expect(success.fiscalYearCompleted, isTrue);
      expect(success.financialStatus, PublicDemoFinancialStatus.normal);

      final projection = HomeDashboardDisplayData.fromPublicDemoState(success);
      expect(success.fiscalYearCompleted, isTrue, reason: 'still unmutated');
      expect(projection.cash, success.cash);
    });
  });

  group('boundaries the cleanup was not allowed to cross', () {
    test('the projection still carries no financial verdict: two states that '
        'differ ONLY in financialStatus project equal data', () {
      PublicDemoState base({required PublicDemoFinancialStatus status}) =>
          PublicDemoState(
            month: 10,
            cash: -200000,
            engineerCount: 2,
            adminCount: 1,
            salesCapacity: 4,
            salesUsed: 1,
            engineersWaiting: 1,
            engineersAssigned: 1,
            financialStatus: status,
          );

      final normal = HomeDashboardDisplayData.fromPublicDemoState(
        base(status: PublicDemoFinancialStatus.normal),
      );
      final bankrupt = HomeDashboardDisplayData.fromPublicDemoState(
        base(status: PublicDemoFinancialStatus.bankruptcy),
      );

      // HOME structurally cannot contradict — or pre-empt — the terminal
      // composition the owning screen performs.
      expect(normal, bankrupt);
      expect(normal.hashCode, bankrupt.hashCode);
    });

    test('the three fields HOME-RUNTIME-2A added are read verbatim, never '
        'derived from one another', () {
      // A state whose counts deliberately do NOT satisfy
      // waiting == total - assigned: the projection must report what the
      // authority says, not quietly repair it.
      final inconsistent = PublicDemoState(
        month: 6,
        cash: 1000000,
        engineerCount: 5,
        adminCount: 1,
        salesCapacity: 4,
        salesUsed: 3,
        engineersWaiting: 1,
        engineersAssigned: 1,
      );

      final projection = HomeDashboardDisplayData.fromPublicDemoState(
        inconsistent,
      );
      expect(projection.waitingEmployeeCount, 1);
      expect(projection.employeeCount, 5);
      expect(projection.assignedEmployeeCount, 1);
      expect(
        projection.waitingEmployeeCount,
        isNot(projection.employeeCount - projection.assignedEmployeeCount),
        reason: 'engineersWaiting is read, not recomputed',
      );
      expect(projection.salesRemaining, inconsistent.salesRemaining);
      expect(projection.salesRemaining, 1);
    });

    testWidgets('the Phase 1A shell keeps its own defaults: no data means no '
        'month goal and the original empty state', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: KeyEventsSection())),
      );
      await tester.pumpAndSettle();

      expect(find.text('重要イベント'), findsOneWidget);
      expect(find.text('表示できるイベントはありません'), findsOneWidget);
      expect(find.text('今月やること'), findsNothing);
    });
  });
}
