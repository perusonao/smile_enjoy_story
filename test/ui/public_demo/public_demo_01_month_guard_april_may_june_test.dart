// Issue #168 (FIRST-FUN-YEAR-ONBOARDING-1) Finding A: `april()`/`may()`/
// `june()` never called the existing `_confirmMonthCloseIfRecommendedOutstanding`
// Month Guard check that `closeOrdinaryMonth()` (August-March) already used —
// a player could advance April, May, or June with an outstanding, already-
// legal, already-on-screen action (most importantly: a genuinely
// `readyForFieldSales` founding engineer who never started their sales
// pipeline) and get no warning at all. This suite wires the same, unmodified
// `PublicDemoMonthGuard`/`PublicDemoMonthGuardWarningDialog` authority into
// those three entry points and proves it end to end, mirroring
// `public_demo_01_month_guard_recommended_test.dart`'s own technique (drive
// the real screen via `PublicDemoAggregate` commands production uses,
// injected through a fixed save-service fake) for the August case this suite
// does not touch.
//
// No new guard rule: every candidate here comes from the same
// `_recommendedActionCandidates` HOME's one recommended-action slot already
// uses.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_tab_test_helpers.dart';
import 'public_demo_forced_decision_test_helpers.dart';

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

final _expense = PublicDemoSalary.baselineMonthlyExpenses;

/// Sells the first founding engineer (Sato) through April's real sales
/// pipeline without closing April — the same chain
/// `public_demo_01_month_guard_recommended_test.dart`'s own
/// `_sellFirstEngineerAndCloseApril` uses, stopping one step short so the
/// resulting aggregate is still a fresh, un-closed April.
PublicDemoAggregate _sellFirstEngineerWithoutClosing() =>
    _sellEngineer(PublicDemoAggregate.initial(), 0);

/// 序盤の選択肢を絞る（Owner決定 2026-12-16）: 佐藤健の受注で鈴木葵も
/// 提案できるようになるので、「何も残っていない」盤面は2人とも受注させる.
/// 鈴木葵の客先面談は見込み（%）で決まるので、2人とも受かる種で固定する.
PublicDemoAggregate _sellBothEngineersWithoutClosing() => _sellEngineer(
  _sellEngineer(PublicDemoAggregate.initial(runSeed: 1), 0),
  1,
  projectId: 'project-4-12',
);

PublicDemoAggregate _sellEngineer(
  PublicDemoAggregate start,
  int index, {
  String? projectId,
}) {
  var game = start;
  final engineerId = game.workflow.engineers[index].id;
  game = game.startSkillSheetReview(engineerId);
  game = game.beginSelling(engineerId);
  if (projectId != null) {
    game = game.proposeMatch(engineerId: engineerId, projectId: projectId);
  }
  game = game.introduceProject(engineerId);
  game = game.recordEngineerInterviewResult(
    engineerId: engineerId,
    type: PublicDemoInterviewType.partner,
  );
  game = game.recordEngineerInterviewResult(
    engineerId: engineerId,
    type: PublicDemoInterviewType.client,
  );
  return game.recordOrder(engineerId);
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate aggregate) async {
  await tester.pumpWidget(
    MaterialApp(
      home: PublicDemo01PlaceholderScreen(
        saveService: _FixedSaveService(aggregate),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

PublicDemoState _currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

PublicDemoWorkflowState _currentWorkflow(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic)
            .workflow
        as PublicDemoWorkflowState;

const _closeCtaKey = Key('public-demo-monthly-primary-cta');
const _dialogKey = Key('public-demo-month-guard-warning-dialog');
const _reviewKey = Key('public-demo-decision-option-month-guard-review');
const _proceedKey = Key('public-demo-decision-option-month-guard-proceed');

/// Scrolls the primary list until [finder] exists in the tree, or gives up —
/// the same idiom `public_demo_01_month_guard_recommended_test.dart` uses.
Future<bool> _scrollUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; finder.evaluate().isEmpty && i < 20; i++) {
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
  }
  return finder.evaluate().isNotEmpty;
}

Future<void> _tapKeyAndSettle(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  expect(
    await _scrollUntilFound(tester, finder),
    isTrue,
    reason: 'could not find $key',
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  if (key == _closeCtaKey) {
    await tapMonthCloseCta(tester, finder);
  } else {
    await tester.tap(finder);
  }
  await tester.pumpAndSettle();
}

/// Some month-close paths (`april()`'s own event dialog) await
/// `_precacheEventImage(...)` before opening a dialog (iOS rendering fix:
/// decode the image before first paint instead of after). In this Flutter
/// SDK, `MultiFrameImageStreamCompleter` only resolves via real wall-clock
/// scheduling — the fake clock `tester.pump()`/`pumpAndSettle()` drives never
/// completes it on its own — so give the decode a real-time window via
/// `runAsync`, the same idiom every other Public Demo suite that closes
/// April already uses. Harmless when nothing is precaching.
Future<void> _settleAfterPossiblePrecache(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  group('Month Guard recommended level at April close (Issue #168)', () {
    testWidgets(
      'fresh April: Sato (ready, untouched) produces a truthful warning '
      'naming his SkillSheet review, and does not close the month yet',
      (tester) async {
        await _pump(tester, PublicDemoAggregate.initial());
        expect(_currentState(tester).month, 4);

        await switchPublicDemoTab(tester, PublicDemoTab.home);
        await _tapKeyAndSettle(tester, _closeCtaKey);

        final dialog = find.byKey(_dialogKey);
        expect(dialog, findsOneWidget);
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining('佐藤 健のスキルシートを確認'),
          ),
          findsOneWidget,
        );
        expect(_currentState(tester).month, 4);
      },
    );

    testWidgets(
      '"タスクを確認" cancels the April close and Sato\'s SkillSheet review '
      'stays directly reachable on 社員',
      (tester) async {
        await _pump(tester, PublicDemoAggregate.initial());
        await switchPublicDemoTab(tester, PublicDemoTab.home);
        await _tapKeyAndSettle(tester, _closeCtaKey);
        await _tapKeyAndSettle(tester, _reviewKey);

        expect(find.byKey(_dialogKey), findsNothing);
        expect(_currentState(tester).month, 4);

        await switchPublicDemoTab(tester, PublicDemoTab.employees);
        expect(
          await _scrollUntilFound(
            tester,
            find.widgetWithText(FilledButton, 'スキルシート確認'),
          ),
          isTrue,
          reason: 'スキルシート確認 must be directly reachable after review',
        );
      },
    );

    testWidgets('"このまま月末処理を進める" proceeds and closes April anyway', (
      tester,
    ) async {
      await _pump(tester, PublicDemoAggregate.initial());
      await switchPublicDemoTab(tester, PublicDemoTab.home);
      await _tapKeyAndSettle(tester, _closeCtaKey);
      await _tapKeyAndSettle(tester, _proceedKey);
      await _settleAfterPossiblePrecache(tester);

      expect(find.byKey(_dialogKey), findsNothing);
      // april() continues past the guard into its own event dialog
      // (unaffected by this Issue) before the month actually advances;
      // dismiss it the same way every other April-closing test does.
      final confirm = find.widgetWithText(FilledButton, '確認');
      if (confirm.evaluate().isNotEmpty) {
        await tester.tap(confirm);
        await tester.pumpAndSettle();
      }
      expect(_currentState(tester).month, 5);
    });

    testWidgets(
      'once Sato is ordered, Suzuki becomes proposable (序盤の選択肢を絞る, '
      'Owner決定 2026-12-16), so her untouched SkillSheet review is a '
      'truthful outstanding warning',
      (tester) async {
        await _pump(tester, _sellFirstEngineerWithoutClosing());
        expect(_currentState(tester).month, 4);

        await switchPublicDemoTab(tester, PublicDemoTab.home);
        await _tapKeyAndSettle(tester, _closeCtaKey);

        final dialog = find.byKey(_dialogKey);
        expect(dialog, findsOneWidget);
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining('鈴木 葵のスキルシートを確認'),
          ),
          findsOneWidget,
        );
        expect(_currentState(tester).month, 4);
      },
    );

    testWidgets(
      'with both founders ordered nothing is outstanding: April closes with '
      'no warning',
      (tester) async {
        await _pump(tester, _sellBothEngineersWithoutClosing());
        expect(_currentState(tester).month, 4);

        await switchPublicDemoTab(tester, PublicDemoTab.home);
        await _tapKeyAndSettle(tester, _closeCtaKey);
        await _settleAfterPossiblePrecache(tester);

        expect(find.byKey(_dialogKey), findsNothing);
        // april() still runs its own (unrelated) event dialog; dismiss it.
        final confirm = find.widgetWithText(FilledButton, '確認');
        if (confirm.evaluate().isNotEmpty) {
          await tester.tap(confirm);
          await tester.pumpAndSettle();
        }
        expect(_currentState(tester).month, 5);
      },
    );
  });

  group('Month Guard recommended level at May close (Issue #168)', () {
    testWidgets(
      'fresh May with nothing recruited yet closes immediately, no warning '
      'at all — CORE-GAMEPLAY Phase 4.5 removed the pre-seeded May '
      'applicant pool this test used to rely on, and its own merge-blocker '
      'follow-up excludes recruitmentMedia from the guard (the same '
      '"does not need to be a forced modal every month" principle as '
      'founderFollowUp): recruiting is a discretionary, costed choice, not '
      'an outstanding decision the month guard should nag about',
      (tester) async {
        final april = _sellBothEngineersWithoutClosing().closeApril(
          monthlyExpenses: _expense,
        );
        await _pump(tester, april);
        expect(_currentState(tester).month, 5);
        expect(_currentWorkflow(tester).applicants, isEmpty);

        await switchPublicDemoTab(tester, PublicDemoTab.home);
        await _tapKeyAndSettle(tester, _closeCtaKey);
        await _settleAfterPossiblePrecache(tester);

        expect(find.byKey(_dialogKey), findsNothing);
        expect(_currentState(tester).month, 6);
      },
    );

    testWidgets(
      'a genuinely outstanding applicant (recruited this same May) still '
      'produces a truthful warning — the guard exclusion above is scoped to '
      'recruitmentMedia only, never to a real in-progress applicant',
      (tester) async {
        final april = _sellFirstEngineerWithoutClosing().closeApril(
          monthlyExpenses: _expense,
        );
        final may = april.recruit(PublicDemoRecruitmentMedium.free).aggregate!;
        await _pump(tester, may);
        expect(_currentState(tester).month, 5);
        expect(_currentWorkflow(tester).applicants, isNotEmpty);

        await switchPublicDemoTab(tester, PublicDemoTab.home);
        await _tapKeyAndSettle(tester, _closeCtaKey);

        final dialog = find.byKey(_dialogKey);
        expect(dialog, findsOneWidget);
        expect(
          find.descendant(of: dialog, matching: find.textContaining('が未対応です')),
          findsWidgets,
        );
        expect(_currentState(tester).month, 5);

        await _tapKeyAndSettle(tester, _proceedKey);
        expect(find.byKey(_dialogKey), findsNothing);
        expect(_currentState(tester).month, 6);
      },
    );
  });

  group('Month Guard recommended level at June close (Issue #168)', () {
    testWidgets(
      'no-task: a June with nothing outstanding closes immediately, no '
      'warning at all (june() becoming async to await the guard changes '
      'nothing about its own commit/reset behavior)',
      (tester) async {
        var game = _sellBothEngineersWithoutClosing().closeApril(
          monthlyExpenses: _expense,
        );
        game = game.closeMay(week: 9, monthlyExpenses: _expense);
        // closeMay turns Sato's April order into a real assignment — its
        // own "翌月発注を確認" decision would otherwise be a genuine
        // outstanding June candidate (`_addAssignmentCandidate`), so resolve
        // it first, the same way `_reachAugustClean` does for August's own
        // no-task case.
        for (final engineer in game.workflow.engineers) {
          game = game.withAssignmentUpdate(
            engineer.id,
            nextOrderStatus: PublicDemoNextOrderStatus.accepted,
          );
        }
        await _pump(tester, game);
        expect(_currentState(tester).month, 6);

        await switchPublicDemoTab(tester, PublicDemoTab.home);
        await _tapKeyAndSettle(tester, _closeCtaKey);

        expect(find.byKey(_dialogKey), findsNothing);
        expect(_currentState(tester).month, 7);
      },
    );
  });
}
