// Issue #168 Finding B (Codex P2, PR #177): the lock banner's month-agnostic
// "reaching the threshold reopens sales from around that point on" line
// (added by Finding B) is false at the fiscal-year boundary. `_buildEmployeesTab`
// only ever re-renders the waiting/skillSheet sales-flow card
// (`ec(...)`, RECOVERY-LOOP-1) through internal month 14 (February,
// `PublicDemoRecoveryEligibility.lastEligibleMonth`) — training selected in
// February applies its growth at month-end, entering March (15), which no
// later `ec(...)` render ever covers, and this fix deliberately does not
// extend the sales window into March (no balance/domain/save change, no
// widened Finding B scope).
//
// This test drives Suzuki (eng-02, capability 52) to exactly 58 by June
// (three real trainings — April, May, June), leaves her untrained through
// July-January so she is still 58 entering February, and proves:
//  - the lock banner, shown in February, states the truthful "no more
//    chances this fiscal year" fact instead of Finding B's forward-looking
//    promise, which would be false here;
//  - training in February (her 4th selection) still raises her to exactly
//    60 at month-end, same as every other month (growth rate untouched);
//  - March genuinely offers no route back — no lock banner, no
//    スキルシート確認 — confirming the corrected copy is honest about the
//    boundary rather than the sales window having been silently extended.
//
// Issue #223 (FIRST-FUN-YEAR Seeded Balance Fix) tuning raised
// PublicDemoGrowthEngine's internal-training rate (+1/month -> +2/month for
// Suzuki's own growthPotential), so only 3 trainings (not the pre-tuning 7)
// are needed before the 4th, February one crosses the 60 threshold — training
// her every month April-July, as the pre-tuning version of this test did,
// would cross the threshold by August, months before the February boundary
// this test exists to probe, so July's own training step was dropped.
//
// Hiring 斎藤拓也 (seed 9's first `engineer`-medium candidate) in May,
// mirroring public_demo_01_success_playthrough_test.dart's own May block, is
// not
// Finding B behavior — it exists purely so this playthrough carries enough
// Revenue to stay solvent through every training charge, including
// February's.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_engineer_runtime.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_interview_test_helpers.dart';
import 'public_demo_project_interview_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';

const _suzukiId = 'eng-02';
const _trainingActionKey = Key(
  'public-demo-internal-training-action-$_suzukiId',
);
const _lockKey = Key('public-demo-field-sales-lock-$_suzukiId');
const _forwardLookingLine = '技術力が基準に達すれば、その月以降に営業を再開できます。';
const _lastChanceLine = '技術力が基準に達しても、今年度中の営業再開はもう見込めません。';

PublicDemoState currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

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

/// Taps the first match — this suite's own resume/offer/order flows can
/// briefly have more than one candidate action with identical text on
/// screen at once (e.g. two seeded May candidates both showing
/// `スキルシート確認`), exactly like `public_demo_01_success_playthrough_test.dart`'s
/// own `tapAndSettle`.
Future<void> tapFinder(WidgetTester tester, Finder finder) async {
  final list = find.byType(ListView);
  for (var i = 0; finder.evaluate().isNotEmpty && i < 10; i++) {
    final rect = tester.getRect(finder.first);
    if (rect.top >= 0 && rect.bottom <= tester.view.physicalSize.height) {
      break;
    }
    await tester.drag(list, const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await _settleAfterPossiblePrecache(tester);
}

Future<void> tapAndSettle(WidgetTester tester, String text) async {
  await tapFinder(tester, actionButton(text));
  // CORE-GAMEPLAY Phase 4.5: dismiss whichever SkillSheet sheet a tap may
  // have opened — the employee-side sheet (confirm: '内容を確認') or the
  // candidate-side sheet (close: '閉じる') — exactly like
  // `public_demo_01_success_playthrough_test.dart`'s own `tapAndSettle`.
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
  // SES ISSUE-232 Phase B: a close path with no further event dialog can
  // already show the Monthly Management Report here — a no-op otherwise.
  await dismissMonthlyReportIfPresent(tester);
}

Future<void> dismissDialog(WidgetTester tester, String confirmLabel) async {
  final confirm = find.widgetWithText(FilledButton, confirmLabel);
  if (confirm.evaluate().isNotEmpty) {
    await tester.tap(confirm);
    await tester.pumpAndSettle();
  }
}

/// Closes the current month via [closeLabel] (no training this month),
/// proceeding past any real Month Guard warning exactly like every other
/// Public Demo suite that is not itself testing that warning.
Future<void> _closeMonth(WidgetTester tester, String closeLabel) async {
  // 経済構造の再設計 第2段階: Suzuki waits from August on, so her
  // satisfaction falls each month; the free 1on1 keeps her in the company
  // so the year-end boundary below is still hers to reach.
  await holdOneOnOneToRetain(tester, _suzukiId);
  await switchPublicDemoTab(tester, PublicDemoTab.home);
  await tapAndSettle(tester, closeLabel);
  await dismissMonthGuardIfPresent(tester);
}

/// Decides and accepts every still-undecided July continuation on 営業 —
/// both Sato's and Takahashi's assignments are undecided simultaneously
/// entering June, so the generic `決定→受注` pair is repeated once per
/// assignment rather than assuming a single (ambiguous) `7月分の発注を確認`
/// match.
Future<void> _acceptAllJulyContinuations(WidgetTester tester) async {
  await switchPublicDemoTab(tester, PublicDemoTab.sales);
  while (actionButton('7月分の発注を確認').evaluate().isNotEmpty) {
    final decide = actionButton('7月分の発注を確認');
    await tester.ensureVisible(decide.first);
    await tester.pumpAndSettle();
    await tester.tap(decide.first);
    await _settleAfterPossiblePrecache(tester);
    final accept = actionButton('受注する');
    await tester.ensureVisible(accept.first);
    await tester.pumpAndSettle();
    await tester.tap(accept.first);
    await _settleAfterPossiblePrecache(tester);
  }
}

void main() {
  testWidgets(
    'the lock banner truthfully names February as the last chance instead '
    "of Finding B's forward-looking promise, training still raises her to "
    '60 at month-end, and March genuinely offers no SkillSheet/営業 route '
    'back (no sales-window extension into March)',
    (tester) async {
      // CORE-GAMEPLAY Phase 4.5: pinned so May's recruit()-generated
      // candidates (see below) are reproducible — same seed/candidate as
      // `public_demo_01_success_playthrough_test.dart`'s own May block.
      await tester.pumpWidget(
        const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
      );
      await tester.pumpAndSettle();

      // ---- April: sell Sato and take Suzuki's first training.
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      expect(currentState(tester).runtimeFor(_suzukiId).actualCapability, 52);

      await tapAndSettle(tester, 'スキルシート確認');
      await tapAndSettle(tester, '営業開始');
      await tapAndSettle(tester, '案件紹介');
      await tapAndSettle(tester, '上位会社面談');
      await dismissPartnerInterview(tester);
      await tapAndSettle(tester, '客先面談');
      await dismissClientInterview(tester);
      await tapAndSettle(tester, '受注');
      await dismissDialog(tester, '確認');

      await tapFinder(tester, find.byKey(_trainingActionKey));
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await tapAndSettle(tester, '4月を終了して5月へ');
      await dismissMonthGuardIfPresent(tester);
      await dismissDialog(tester, '確認');
      expect(topBarMonthLabel('5月'), findsOneWidget);
      expect(currentState(tester).runtimeFor(_suzukiId).actualCapability, 54);

      // ---- May: recruit via 求人媒体, then hire and sell 斎藤拓也 (seed 9's
      // first `engineer`-medium candidate), mirroring
      // public_demo_01_success_playthrough_test.dart's own May block
      // verbatim — this is solvency setup, not Finding B behavior (see
      // this file's class doc) — then take Suzuki's second training via
      // Finding B's own May training card.
      await switchPublicDemoTab(tester, PublicDemoTab.sales);
      await tester.tap(
        find.byKey(const Key('public-demo-open-recruitment-media')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-recruitment-medium-engineer')),
      );
      await tester.pumpAndSettle();
      await tapAndSettle(tester, 'スキルシート確認');
      await tapAndSettle(tester, '採用面談');
      await driveRecruitmentInterviewToHireDecision(tester);
      await tapAndSettle(tester, '合格・給与提示');
      await tester.tap(
        find.byKey(const Key('public-demo-salary-offer-370000')),
      );
      await tester.pumpAndSettle();
      // SES First Fun Quarter AI Replay Audit #2 P1-3: a one-time result
      // confirmation now appears before any further action is reachable.
      await dismissDialog(tester, '閉じる');
      await tapAndSettle(tester, '入社前スキルシートを確認');
      await tapAndSettle(tester, '入社前営業');
      await tapAndSettle(tester, '案件紹介');
      await tapAndSettle(tester, '上位会社面談');
      await dismissPartnerInterview(tester);
      await tapAndSettle(tester, '客先面談');
      await dismissClientInterview(tester);
      await tapAndSettle(tester, '6月受注');
      await dismissDialog(tester, '確認');

      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      await tapFinder(tester, find.byKey(_trainingActionKey));
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await tapAndSettle(tester, '5月を終了して6月へ');
      await dismissMonthGuardIfPresent(tester);
      await dismissDialog(tester, '確認'); // 入社・初参画！
      expect(topBarMonthLabel('6月'), findsOneWidget);
      expect(currentState(tester).runtimeFor(_suzukiId).actualCapability, 56);

      // ---- June: accept both Sato's and Takahashi's July continuations
      // (Revenue for the rest of this playthrough) and take June's
      // training slot.
      await _acceptAllJulyContinuations(tester);
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      await tapFinder(tester, find.byKey(_trainingActionKey));
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await tapAndSettle(tester, '6月を終了して7月へ');
      await dismissMonthGuardIfPresent(tester);
      expect(topBarMonthLabel('7月'), findsOneWidget);
      expect(currentState(tester).runtimeFor(_suzukiId).actualCapability, 58);

      // ---- July: deliberately leave her untrained from here — at Issue
      // #223's tuned +2/month internal-training rate, three trainings
      // (April/May/June) already reach 58, one training short of the
      // threshold; a fourth now would cross it in August, months before the
      // February boundary this test exists to probe. Still close past the
      // mandatory (default "none") summer bonus decision.
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await tapAndSettle(tester, '7月を終了して8月へ');
      await tester.tap(find.byKey(const Key('public-demo-summer-bonus-none')));
      await tester.pumpAndSettle();
      await tapAndSettle(tester, '7月を終了して8月へ');
      await dismissMonthGuardIfPresent(tester);
      expect(topBarMonthLabel('8月'), findsOneWidget);
      expect(currentState(tester).runtimeFor(_suzukiId).actualCapability, 58);

      // ---- August-January: six more ordinary-month closes, still
      // deliberately untrained. She stays at 58 entering February — the
      // exact boundary scenario Codex named, now reached via three real
      // trainings (April/May/June) instead of the pre-Issue-#223 seven.
      await _closeMonth(tester, '8月を終了して9月へ');
      expect(topBarMonthLabel('9月'), findsOneWidget);
      await _closeMonth(tester, '9月を終了して10月へ');
      expect(topBarMonthLabel('10月'), findsOneWidget);
      await _closeMonth(tester, '10月を終了して11月へ');
      expect(topBarMonthLabel('11月'), findsOneWidget);
      await _closeMonth(tester, '11月を終了して12月へ');
      expect(topBarMonthLabel('12月'), findsOneWidget);
      await _closeMonth(tester, '12月を終了して1月へ');
      expect(topBarMonthLabel('1月'), findsOneWidget);
      await _closeMonth(tester, '1月を終了して2月へ');
      expect(topBarMonthLabel('2月'), findsOneWidget);
      final suzukiInFebruary = currentState(tester).runtimeFor(_suzukiId);
      expect(suzukiInFebruary.actualCapability, 58);
      expect(suzukiInFebruary.isReadyForFieldSales, isFalse);

      // ---- February (internal month 14,
      // PublicDemoRecoveryEligibility.lastEligibleMonth): the lock banner
      // must state the truthful year-end fact, not Finding B's
      // forward-looking promise — training now cannot reopen her route
      // before this fiscal year ends.
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      final lock = find.byKey(_lockKey);
      expect(lock, findsOneWidget);
      expect(
        find.descendant(of: lock, matching: find.text(_lastChanceLine)),
        findsOneWidget,
        reason:
            'Codex P2: February must not promise a route this build '
            'cannot offer',
      );
      expect(
        find.descendant(of: lock, matching: find.text(_forwardLookingLine)),
        findsNothing,
        reason:
            'the false, unqualified promise must not appear in '
            'February',
      );

      // Training in February is still the same, unmodified command — it
      // still charges its cost and still raises capability by the same
      // amount at month-end. Nothing about the growth rule or the
      // affordability guard changed — this also empirically proves this
      // playthrough's Revenue kept it solvent enough for the charge to
      // actually go through (see this file's class doc on the ¥0 margin).
      final cashBeforeFebruaryTraining = currentState(tester).cash;
      expect(
        currentState(tester).isFinanciallyRestricted,
        isFalse,
        reason: 'training must not already be blocked entering February',
      );
      await tapFinder(tester, find.byKey(_trainingActionKey));
      expect(
        currentState(tester).cash,
        cashBeforeFebruaryTraining - 30000,
        reason:
            'training in the last eligible month is not blocked or '
            'special-cased',
      );

      // ---- Close February into March. `2月を終了して3月へ` is the
      // ordinary-month close label for internal month 14 (publicDemoMonthLabel
      // maps 14 -> "2月").
      await holdOneOnOneToRetain(tester, _suzukiId);
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await tapAndSettle(tester, '2月を終了して3月へ');
      await dismissMonthGuardIfPresent(tester);
      expect(topBarMonthLabel('3月'), findsOneWidget);

      // ---- March: growth applied exactly as every other month — 4
      // trainings total (April, May, June, February) x +2/month (Issue
      // #223 FIRST-FUN-YEAR Seeded Balance Fix tuning) = 52 + 8 = 60,
      // exactly the threshold — but this build's sales window
      // (RECOVERY-LOOP-1, through February) does not extend here. No lock
      // banner (it only
      // ever renders inside `ec(...)`, which `_buildEmployeesTab` never
      // calls for month 15) and no スキルシート確認 button either — the
      // scoped fix corrects the copy's honesty, it does not add the route
      // Codex's finding said this build cannot actually offer.
      final suzukiInMarch = currentState(tester).runtimeFor(_suzukiId);
      expect(
        suzukiInMarch.actualCapability,
        PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement,
      );
      expect(suzukiInMarch.isReadyForFieldSales, isTrue);
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      expect(find.byKey(_lockKey), findsNothing);
      expect(actionButton('スキルシート確認'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
