// RECOVERY-LOOP-1: UI-level regression coverage for the "案件へ復帰"
// (Recovery) button and the month 7-14 waiting-engineer card section added
// to `public_demo_01_placeholder_screen.dart`. The 59 existing Recovery
// tests already exhaustively cover `PublicDemoRecoveryEligibility` and
// `PublicDemoAggregate.recoverAssignment` at the domain level (see
// docs/reports/SES_RECOVERY-LOOP-1_Implementation_Result.md's KNOWN
// ISSUES); this file's job is narrower — prove the real, rendered widget
// actually wires those domain facts up: the button only appears when
// genuinely eligible, tapping it visibly converts waiting -> assigned with
// no duplicate, and it never appears when month/terminal/training-selected
// blocks it.
//
// CORE-GAMEPLAY Phase 4.5: a new game starts with zero applicants — this
// suite recruits via 求人媒体 with a pinned `debugSeed` (9) and hires its
// first `engineer`-medium candidate (斎藤拓也, interviewScore 80,
// requestedMonthlySalary 370000 — genuinely clears the recruitment
// interview's own >=60 offer-eligibility gate), the only Public Demo 0.1
// hire that can ever reach this state: eng-02 (鈴木 葵, capability 52) starts
// below the field-sales threshold and stays locked out for as long as this
// suite's own fixtures leave her untrained (see
// public_demo_01_suzuki_sales_lock_test.dart) — repeated training can cross
// the threshold and reopen her SkillSheet route through this same month
// 7-14 window (Issue #168 Finding B; see
// public_demo_01_suzuki_sales_reentry_test.dart), but this suite's own
// fixtures never train her at all. Every scenario below therefore hires this
// candidate in May, deliberately leaves them unrecovered through June (skip
// their post-join sales pipeline), and drives the SAME real production UI
// used everywhere else in this suite. The candidate's id
// (`recruitment-5-engineer-1`) is a stable format independent of
// `debugSeed` — only the person behind it varies by seed (see
// `PublicDemoSeededRecruitmentGenerator`'s own doc).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_interview_test_helpers.dart';
import 'public_demo_project_interview_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';
import 'public_demo_forced_decision_test_helpers.dart';

const _appId = 'recruitment-5-engineer-1';

PublicDemoState _currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

PublicDemoWorkflowState _currentWorkflow(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic)
            .workflow
        as PublicDemoWorkflowState;

Finder _actionButton(String text, {String? engineerId}) => find.ancestor(
  of: engineerId == null
      ? find.text(text)
      : find.descendant(
          of: find.byKey(Key('public-demo-employee-action-card-$engineerId')),
          matching: find.text(text),
        ),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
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

Future<void> _tapAndSettle(
  WidgetTester tester,
  String text, {
  String? engineerId,
}) async {
  final finder = _actionButton(text, engineerId: engineerId);
  for (var i = 0; finder.evaluate().isEmpty && i < 20; i++) {
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  expect(finder, findsWidgets, reason: 'Could not find action button: $text');
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tapMonthCloseCta(tester, finder.first);
  await _settle(tester);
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
  // Issue #119: a month-close tap now truthfully names app-01's own
  // outstanding "案件へ復帰" step as a `recommended`-level Month Guard
  // warning whenever this test has deliberately left them un-recovered —
  // exactly what PLAYTHROUGH-BLOCKER-2 exists to surface. This suite's own
  // assertions are about button visibility, not this warning, so proceed
  // through it exactly as "このまま月末処理を進める" would.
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
    await _settle(tester);
  }
  // SES ISSUE-232 Phase B: a close path with no further event dialog can
  // already show the Monthly Management Report here — a no-op otherwise.
  await dismissMonthlyReportIfPresent(tester);
}

Future<void> _tapKeyAndSettle(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  for (var i = 0; finder.evaluate().isEmpty && i < 20; i++) {
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  expect(
    finder,
    findsOneWidget,
    reason: 'Could not find widget with key: $key',
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await _settle(tester);
  // SES ISSUE-232 Phase B: a no-op unless this exact tap was a month close
  // with nothing further pending.
  await dismissMonthlyReportIfPresent(tester);
}

Future<void> _dismiss(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, '確認'));
  await tester.pumpAndSettle();
  // SES ISSUE-232 Phase B: this exact confirm can be the tap that lets
  // `_commitAggregate` run and the Monthly Management Report appear — a
  // no-op when it dismissed some other, unrelated dialog.
  await dismissMonthlyReportIfPresent(tester);
}

/// April: sells eng-01 (佐藤 健) through the normal founding-engineer
/// pipeline — the only fiscal-year-sellable founding engineer (see
/// `e2e/tests/public-demo-annual-route.spec.ts`'s own header doc) — then
/// closes into May.
Future<void> _sellFoundingEngineerAndCloseApril(WidgetTester tester) async {
  // The employee sales-progression card is on 社員 now
  // (PUBLIC-DEMO-HOME-UI-3B).
  await switchPublicDemoTab(tester, PublicDemoTab.employees);
  await _tapAndSettle(tester, 'スキルシート確認');
  await _tapAndSettle(tester, '営業開始');
  await _tapAndSettle(tester, '案件紹介');
  await _tapAndSettle(tester, '上位会社面談');
  await dismissPartnerInterview(tester);
  await _tapAndSettle(tester, '客先面談');
  await dismissClientInterview(tester);
  await _tapAndSettle(tester, '受注');
  await _dismiss(tester);
  // The month-close CTA is HOME's own monthly primary action.
  await switchPublicDemoTab(tester, PublicDemoTab.home);
  await _tapAndSettle(tester, '4月を終了して5月へ');
  await dismissMonthGuardIfPresent(tester);
  await _dismiss(tester);
}

/// May: recruits via 求人媒体, interviews and offers 斎藤拓也 (seed 9's first
/// `engineer`-medium candidate, id `recruitment-5-engineer-1`) but
/// deliberately stops right after the offer — no pre-entry
/// SkillSheet/selling/interview/order — so they join in May's close purely
/// on the accepted offer (`closeMay`'s own `accepted()` set already includes
/// `offerAccepted`) and enter June/July as a genuinely economically-waiting
/// engineer, not one whose pre-entry sales progress silently carried them
/// straight to `ordered`.
Future<void> _hireAppOneWithoutPreEntrySales(WidgetTester tester) async {
  // The recruiting/applicant pipeline is on 営業 now.
  await switchPublicDemoTab(tester, PublicDemoTab.sales);
  await tester.tap(find.byKey(const Key('public-demo-open-recruitment-media')));
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const Key('public-demo-recruitment-medium-engineer')),
  );
  await tester.pumpAndSettle();
  await _tapAndSettle(tester, 'スキルシート確認');
  await _tapAndSettle(tester, '採用面談');
  // AI Replay Audit #3 P1 fix: the "評価" no longer appears at this point --
  // it would reveal the pass/fail read before the interactive interview
  // (and its real effect on the outcome) has even happened. It only
  // appears once the interview is actually decided below.
  expect(find.textContaining('評価:'), findsNothing);
  await driveRecruitmentInterviewToHireDecision(tester);
  expect(find.text('評価: 採用基準を満たしています'), findsOneWidget);
  await _tapAndSettle(tester, '合格・給与提示');
  await tester.tap(find.byKey(const Key('public-demo-salary-offer-370000')));
  await tester.pumpAndSettle();
  // SES First Fun Quarter AI Replay Audit #2 P1-3: a one-time result
  // confirmation now appears before any further action is reachable.
  await tester.tap(find.byKey(const Key('public-demo-offer-result-close')));
  await tester.pumpAndSettle();
}

/// Runs app-01's full post-join sales pipeline (identical shape to a
/// founding engineer's own `ec(i)` buttons) from `waiting` to `ordered` —
/// the walk `PublicDemoRecoveryEligibility`'s own class doc describes as
/// reachable in July "or any later month" since none of these transitions
/// are month-gated.
Future<void> _runAppOneSalesPipelineToOrdered(WidgetTester tester) async {
  // The employee sales-progression card (and 案件へ復帰) is on 社員 now.
  await switchPublicDemoTab(tester, PublicDemoTab.employees);
  // 序盤の選択肢を絞る（2026-12-16）: 佐藤健の参画後は鈴木葵にも同じ
  // ボタンが出るので、app-01 のカードの中のボタンを押す.
  await _tapAndSettle(tester, 'スキルシート確認', engineerId: _appId);
  await _tapAndSettle(tester, '営業開始', engineerId: _appId);
  await _tapAndSettle(tester, '案件紹介', engineerId: _appId);
  await _tapAndSettle(tester, '上位会社面談', engineerId: _appId);
  await dismissPartnerInterview(tester);
  await _tapAndSettle(tester, '客先面談', engineerId: _appId);
  await dismissClientInterview(tester);
  await _tapAndSettle(tester, '受注', engineerId: _appId);
  await _dismiss(tester);
}

void main() {
  testWidgets(
    'a Recovery-eligible waiting engineer shows the sales-pipeline UI in '
    'July, 案件へ復帰 appears only once ordered, and tapping it converts '
    'waiting -> assigned exactly once (no duplicate assignment)',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );

      await _sellFoundingEngineerAndCloseApril(tester);
      await _hireAppOneWithoutPreEntrySales(tester);
      // No pre-entry order was ever recorded for app-01 (deliberately — see
      // `_hireAppOneWithoutPreEntrySales`'s own doc), so May's close mints
      // no "入社・初参画！" first-assignment event to dismiss here, unlike
      // public_demo_01_success_playthrough_test.dart's own hire flow.
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await _tapAndSettle(tester, '5月を終了して6月へ');

      // June: accept eng-01's July continuation but deliberately leave
      // app-01 completely untouched — they must still be `waiting`. The
      // assignment (project continuation) pipeline is on 営業.
      await switchPublicDemoTab(tester, PublicDemoTab.sales);
      await _tapAndSettle(tester, '7月分の発注を確認');
      await _tapAndSettle(tester, '受注する');
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await _tapAndSettle(tester, '6月を終了して7月へ');

      var state = _currentState(tester);
      expect(state.month, 7);
      expect(
        state.engineersWaiting,
        2,
        reason:
            'app-01 (unrecovered) and the still below-threshold, untrained '
            'eng-02 (see public_demo_01_suzuki_sales_lock_test.dart) must '
            'both still be economically waiting entering July',
      );

      // July: app-01's waiting-engineer card is reachable with the same
      // sales-pipeline entry point as April/June (STEP 1: "Recovery eligible
      // waiting engineerにRecovery sales UIが表示される"). Checked on 社員,
      // where that card now lives.
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      expect(
        find.byKey(const Key('public-demo-recovery-assignment-$_appId')),
        findsNothing,
        reason: '案件へ復帰 must not render before app-01 reaches `ordered`',
      );
      await _runAppOneSalesPipelineToOrdered(tester);

      // Once ordered, the Recovery button appears (STEP 1: "sales pipeline
      // ordered後: 「案件へ復帰」が表示される").
      final recoveryButtonKey = Key('public-demo-recovery-assignment-$_appId');
      expect(find.byKey(recoveryButtonKey), findsOneWidget);

      final beforeAssigned = _currentState(tester).engineersAssigned;
      final beforeWaiting = _currentState(tester).engineersWaiting;

      await _tapKeyAndSettle(tester, recoveryButtonKey);

      // Tap converts waiting -> assigned; the button disappears (STEP 1:
      // "tap後: waiting → assigned「案件へ復帰」が消える").
      state = _currentState(tester);
      expect(state.engineersAssigned, beforeAssigned + 1);
      expect(state.engineersWaiting, beforeWaiting - 1);
      expect(find.byKey(recoveryButtonKey), findsNothing);

      final workflow = _currentWorkflow(tester);
      final appOneAssignments = workflow.assignments
          .where((assignment) => assignment.engineerId == _appId)
          .toList();
      expect(
        appOneAssignments,
        hasLength(1),
        reason: 'STEP 1: duplicate assignmentなし',
      );
      expect(
        appOneAssignments.single.nextOrderStatus,
        PublicDemoNextOrderStatus.accepted,
      );
      expect(
        appOneAssignments.single.replacementStage,
        PublicDemoReplacementStage.ordered,
      );

      // Advancing another month re-confirms the recovered assignment stays
      // single and the button never reappears (production defense in depth
      // — see `recoverLateYearAssignment`'s own doc — mirrored here as an
      // observable UI fact, not just a domain one). The month-close CTA is
      // HOME's own monthly primary action.
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await _tapAndSettle(tester, '7月を終了して8月へ');
      await _tapKeyAndSettle(
        tester,
        const Key('public-demo-summer-bonus-none'),
      );
      await _tapAndSettle(tester, '7月を終了して8月へ');
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      expect(find.byKey(recoveryButtonKey), findsNothing);
      expect(
        _currentWorkflow(tester).assignments
            .where((assignment) => assignment.engineerId == _appId)
            .length,
        1,
      );
    },
    // 第3段階: 読み上げ（semantics）を有効にすると、受注ダイアログ表示中に
    // 背景の一覧が組み変わった時点で Flutter 3.44 の読み上げ位置計算が
    // null で落ちる（_RenderObjectSemantics._updateGeometry の早期 return）。
    // 画面の挙動の確認が目的のテストなので読み上げは切る。PR #272 に記載。
    semanticsEnabled: false,
  );

  testWidgets(
    'a training-selected engineer never shows 案件へ復帰 even once genuinely '
    'ordered, and March (month 15) renders no Recovery entry point at all '
    'for the same never-recovered engineer',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );

      await _sellFoundingEngineerAndCloseApril(tester);
      await _hireAppOneWithoutPreEntrySales(tester);
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await _tapAndSettle(tester, '5月を終了して6月へ');
      await switchPublicDemoTab(tester, PublicDemoTab.sales);
      await _tapAndSettle(tester, '7月分の発注を確認');
      await _tapAndSettle(tester, '受注する');
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await _tapAndSettle(tester, '6月を終了して7月へ');

      await _runAppOneSalesPipelineToOrdered(tester);
      final recoveryButtonKey = Key('public-demo-recovery-assignment-$_appId');
      expect(
        find.byKey(recoveryButtonKey),
        findsOneWidget,
        reason:
            'app-01 must be genuinely eligible before training exclusion '
            'is a meaningful assertion',
      );

      // Selecting internal training for app-01 this month must hide 案件へ
      // 復帰 even though every other eligibility fact still holds (STEP 1:
      // "training-selectedではRecovery不可").
      await _tapKeyAndSettle(
        tester,
        const Key('public-demo-internal-training-action-$_appId'),
      );
      expect(
        _currentState(tester).trainingSelections.containsKey(_appId),
        isTrue,
      );
      expect(find.byKey(recoveryButtonKey), findsNothing);

      // A training selection is a single month's decision, not a permanent
      // exclusion: closing July clears it, and app-01 (still `ordered`,
      // still unassigned, still non-terminal, still inside the window) must
      // become Recovery-eligible again in August — proving the training
      // guard is exactly as month-scoped as `selectInternalTraining` itself,
      // not a wider, accidental lockout. The month-close CTA is HOME's own
      // monthly primary action.
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await _tapAndSettle(tester, '7月を終了して8月へ');
      await _tapKeyAndSettle(
        tester,
        const Key('public-demo-summer-bonus-none'),
      );
      await _tapAndSettle(tester, '7月を終了して8月へ');
      expect(_currentState(tester).month, 8);
      expect(
        _currentState(tester).trainingSelections.containsKey(_appId),
        isFalse,
        reason: 'a training selection does not persist past its own month',
      );
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      expect(
        find.byKey(recoveryButtonKey),
        findsOneWidget,
        reason: '案件へ復帰 must reappear once training is no longer selected',
      );

      // From here, close every remaining ordinary month, without ever
      // recovering app-01, through month 15 (March). Financial status is
      // left to fall out of real production economics (one billable
      // founding engineer against a second, indefinitely-waiting hire's
      // salary) rather than forced — whichever guard first removes the
      // still-eligible-except-for-that-one-fact 案件へ復帰 entry point (the
      // terminal guard, if reached, or the month guard at 15) is asserted
      // as it actually occurs, so this is one real playthrough proving
      // whichever of "terminalではRecovery不可" / "MarchではRecovery entry
      // pointなし" actually applies first, not a staged one.
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      const closeLabels = [
        '8月を終了して9月へ',
        '9月を終了して10月へ',
        '10月を終了して11月へ',
        '11月を終了して12月へ',
        '12月を終了して1月へ',
        '1月を終了して2月へ',
        '2月を終了して3月へ',
      ];
      var sawTerminalBeforeMarch = false;
      for (final label in closeLabels) {
        final closeButton = _actionButton(label);
        for (var i = 0; closeButton.evaluate().isEmpty && i < 20; i++) {
          await tester.drag(find.byType(ListView), const Offset(0, -300));
          await tester.pumpAndSettle();
        }
        if (closeButton.evaluate().isEmpty) {
          // The month-close CTA is hidden once bankruptcy is reached
          // (PLAYTEST-BLOCKER-1A) — a terminal state was reached before
          // March, and Recovery is necessarily unreachable from here on.
          sawTerminalBeforeMarch = true;
          break;
        }
        await _tapAndSettle(tester, label);
        if (_currentState(tester).isFinanciallyTerminal) {
          sawTerminalBeforeMarch = true;
          break;
        }
      }

      // In practice this playthrough's real economics (one billable founding
      // engineer's ¥500,000/month against two salaried-but-idle employees'
      // full fixed costs) reach BANKRUPTCY around internal month 11 — well
      // inside the Recovery window — so the assertions below exercise the
      // terminal guard specifically, not the month guard; `sawTerminalBeforeMarch`
      // is still checked explicitly rather than assumed, so a future balance
      // change that lets this same playthrough survive to March intact
      // still gets a correct, non-vacuous "MarchではRecovery entry pointなし"
      // assertion instead of silently passing on the wrong branch.
      final finalState = _currentState(tester);
      if (!sawTerminalBeforeMarch) {
        expect(finalState.month, 15, reason: 'March is internal month 15');
      }
      // Checked on 社員 — the tab that would render 案件へ復帰 if it still
      // existed anywhere — so this absence assertion still means something.
      // The bottom nav itself always renders (it lives on the Scaffold,
      // not inside the terminal card), so this switch is safe whether or
      // not a terminal state was reached.
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      expect(
        find.byKey(recoveryButtonKey),
        findsNothing,
        reason: 'no Recovery entry point remains, terminal or March alike',
      );
      expect(
        find.text('案件へ復帰'),
        findsNothing,
        reason: 'STEP 1: no Recovery entry point anywhere on screen',
      );
    },
    // 第3段階: 読み上げ（semantics）を有効にすると、受注ダイアログ表示中に
    // 背景の一覧が組み変わった時点で Flutter 3.44 の読み上げ位置計算が
    // null で落ちる（_RenderObjectSemantics._updateGeometry の早期 return）。
    // 画面の挙動の確認が目的のテストなので読み上げは切る。PR #272 に記載。
    semanticsEnabled: false,
  );
}
