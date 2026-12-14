// HOME-RUNTIME-2B: the Office Stage on the REAL Public Demo screen.
//
// The component suite (test/presentation/home/home_office_stage_section_test
// .dart) pins the widget and its display model in isolation. This suite
// pins the things only the real screen can answer:
//
//  * where the section sits in the runtime HOME order,
//  * that the roster it draws is the authority's own employee list rather
//    than a second, drifting copy of it,
//  * that HOME-RUNTIME-2C's Recommended Action is untouched — same slot,
//    same CTA, same dispatch — after a whole visual layer was added under
//    it,
//  * and that the section added no mutation authority to a screen whose
//    single whitelisted mutation entry point is that CTA.
//
// Every trajectory below drives the real screen, and therefore the real
// PublicDemoAggregate behind it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/presentation/home/models/home_office_stage_display.dart';
import 'package:smile_enjoy_story/presentation/home/widgets/home_office_stage_section.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_home_dashboard_section.dart';

import 'public_demo_project_interview_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';

PublicDemoState currentState(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

PublicDemoWorkflowState currentWorkflow(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic)
            .workflow
        as PublicDemoWorkflowState;

HomeOfficeStageDisplay stageDisplay(WidgetTester tester) => tester
    .widget<HomeOfficeStageSection>(find.byType(HomeOfficeStageSection))
    .display;

Finder get stageFinder => find.byKey(const Key('home-office-stage'));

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
  if (text == 'スキルシート確認') {
    await tester.tap(find.widgetWithText(FilledButton, '内容を確認'));
    await tester.pumpAndSettle();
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

Future<void> pumpDemoAt(
  WidgetTester tester, [
  Size size = const Size(390, 844),
]) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
  );
  await tester.pumpAndSettle();
}

/// April, played to a won May order for 佐藤 健 — the shared opening of the
/// existing playthrough suites.
Future<void> playApril(WidgetTester tester) async {
  // The employee sales-progression card is on 社員 now
  // (PUBLIC-DEMO-HOME-UI-3B); switch back to HOME before returning so
  // callers can keep reading the Office Stage (a HOME-only section)
  // without having to know this detail themselves.
  await switchPublicDemoTab(tester, PublicDemoTab.employees);
  await tapAndSettle(tester, 'スキルシート確認');
  await tapAndSettle(tester, '営業開始');
  await tapAndSettle(tester, '案件紹介');
  await tapAndSettle(tester, '上位会社面談');
  await dismissPartnerInterview(tester);
  await tapAndSettle(tester, '客先面談');
  await dismissClientInterview(tester);
  await tapAndSettle(tester, '受注');
  await dismiss(tester);
  await switchPublicDemoTab(tester, PublicDemoTab.home);
}

void main() {
  group('A: the Office Stage renders after the Recommended Action', () {
    testWidgets('it is present on the runtime HOME from the first frame', (
      tester,
    ) async {
      await pumpDemoAt(tester);
      expect(find.byType(HomeOfficeStageSection), findsOneWidget);
      expect(stageFinder, findsOneWidget);
      expect(
        find.byKey(const Key('home-office-stage-background')),
        findsOneWidget,
      );
    });

    testWidgets('the order is Recommended Action, then Office Stage, then the '
        'remaining HOME summary sections — the full employee detail that '
        'used to follow on the same screen is gone from HOME entirely '
        '(PUBLIC-DEMO-HOME-UI-3B)', (tester) async {
      await pumpDemoAt(tester);

      final recommended = tester.getRect(
        find.byKey(const Key('home-recommended-action-cta')),
      );
      final stage = tester.getRect(stageFinder);
      final importantTasks = tester.getRect(
        find.byKey(const Key('public-demo-important-tasks')),
      );

      // The primary interaction stays above the visual layer. This is the
      // one ordering rule the phase must not trade away for a better
      // looking screen.
      expect(
        stage.top,
        greaterThanOrEqualTo(recommended.bottom),
        reason:
            'the Office Stage must never rise above the Recommended '
            'Action: $stage vs $recommended',
      );
      // HOME's own remaining summary section (今月の重要タスク — SES HOME
      // Final Polish removed クイックアクセス, so this is now the last of
      // them) still follows it.
      expect(stage.bottom, lessThanOrEqualTo(importantTasks.top));

      // The employee sales-progression card ("スキルシート確認" etc.) that
      // used to render below the Office Stage on this same screen is
      // structurally gone from HOME — it is real content on 社員 now, not
      // merely scrolled past.
      expect(actionButton('スキルシート確認'), findsNothing);
    });

    testWidgets('it is a sibling of the HOME projection mount, not a child', (
      tester,
    ) async {
      // The read-only dashboard section is the boundary the projection
      // crosses; the Office Stage is resolved by the owner separately (it
      // needs workflow facts the projection deliberately cannot see), so it
      // must not appear inside that subtree.
      await pumpDemoAt(tester);
      expect(
        find.descendant(
          of: find.byType(PublicDemoHomeDashboardSection),
          matching: find.byType(HomeOfficeStageSection),
        ),
        findsNothing,
      );
    });
  });

  group('D-G: the roster is the authority\'s, not a second copy', () {
    testWidgets('April: both founding employees are on the stage, waiting', (
      tester,
    ) async {
      await pumpDemoAt(tester);

      final display = stageDisplay(tester);
      final workflow = currentWorkflow(tester);

      expect(display.members.length, workflow.engineers.length);
      expect(
        display.members.map((m) => m.id).toList(),
        workflow.engineers.map((e) => e.id).toList(),
        reason: 'roster order must be the authority\'s emission order',
      );
      expect(
        display.members.map((m) => m.name).toList(),
        workflow.engineers.map((e) => e.name).toList(),
      );
      expect(display.hiddenMemberCount, 0);
      expect(display.members.length, currentState(tester).engineerCount);

      expect(find.text('佐藤 健'), findsWidgets);
      expect(find.text('鈴木 葵'), findsWidgets);
    });

    testWidgets('the roster keeps agreeing with the headcount authority '
        'across a real trajectory into May and June', (tester) async {
      await pumpDemoAt(tester);

      void assertRosterMatchesAuthority(String where) {
        final display = stageDisplay(tester);
        final state = currentState(tester);
        final workflow = currentWorkflow(tester);

        expect(
          display.members.map((m) => m.id).toList(),
          workflow.engineers.map((e) => e.id).toList(),
          reason: 'roster drifted from the authority at $where',
        );
        // The Office Stage sits directly under the KPI's 社員 tile, so a
        // roster that could disagree with `engineerCount` would put two
        // different headcounts on one screen.
        expect(
          display.members.length,
          state.engineerCount,
          reason: 'headcount disagreed with the KPI authority at $where',
        );
      }

      assertRosterMatchesAuthority('April open');

      await playApril(tester);
      assertRosterMatchesAuthority('April, order won');

      await tapAndSettle(tester, '4月を終了して5月へ');
      await dismiss(tester);
      expect(currentState(tester).month, 5);
      assertRosterMatchesAuthority('May');

      // Issue #168: neither pre-seeded applicant's résumé is reviewed and
      // recruitment media is never used this month — a genuine outstanding
      // Month Guard candidate, dismissed the same way.
      await tapAndSettle(tester, '5月を終了して6月へ');
      await dismissMonthGuardIfPresent(tester);
      expect(currentState(tester).month, 6);
      assertRosterMatchesAuthority('June');
    });

    testWidgets('the stage states an aggregate headcount summary, never a '
        'per-employee participation claim', (tester) async {
      // The KPI above still owns any PER-EMPLOYEE 参画/待機 claim. Three
      // authorities disagree about the per-employee version of that fact at
      // different points in a month (notably: in May the finance count
      // already reads 1 while `workflow.assignments` is still empty until
      // closeMay builds it), so this section still never renders one — see
      // HomeOfficeStageDisplay's own "WHY THERE IS NO PER-EMPLOYEE STATUS
      // HERE" doc.
      //
      // HOME-COMPACT-1B.4 adds exactly one different fact instead: the
      // company-wide totals, read from the exact same single KPI authority
      // (`HomeDashboardDisplayData.totalEmployeeCount`/
      // `.waitingEmployeeCount`) rather than a second, independently-derived
      // count — so it can never disagree with the row above it.
      //
      // Issue #122: the "社員" (employees) figure in that pill is the whole
      // company's headcount, i.e. `engineerCount + adminCount` — Public
      // Demo's founding team is two engineers plus one 総務/general-affairs
      // employee, and this chip must not silently omit the latter under a
      // label that says "employees", not "engineers".
      await pumpDemoAt(tester);
      final state = currentState(tester);

      expect(
        find.descendant(of: stageFinder, matching: find.textContaining('参画')),
        findsNothing,
        reason: 'still no per-employee 参画 claim',
      );
      expect(
        find.descendant(
          of: stageFinder,
          matching: find.byKey(
            const Key('home-office-stage-headcount-summary'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: stageFinder,
          matching: find.text(
            '社員${state.engineerCount + state.adminCount}名・待機${state.engineersWaiting}名',
          ),
        ),
        findsOneWidget,
        reason: 'the aggregate summary must equal the KPI\'s own authority',
      );
      expect(
        find.descendant(
          of: stageFinder,
          matching: find.text(
            '社員${state.engineerCount}名・待機${state.engineersWaiting}名',
          ),
        ),
        findsNothing,
        reason:
            'Issue #122: the engineer-only count must never be labeled 社員 '
            '(total employees) — it silently omits the 総務 employee',
      );
    });

    testWidgets('every drawn employee has a real bundled portrait', (
      tester,
    ) async {
      await pumpDemoAt(tester);
      for (final member in stageDisplay(tester).members) {
        expect(member.portraitAssetPath, isNotNull);
        expect(
          member.portraitAssetPath,
          homeOfficeStagePortraitFor(member.id),
          reason: 'portraits must come from the deterministic mapping',
        );
      }
    });

    testWidgets('the same screen state redraws the same stage', (tester) async {
      await pumpDemoAt(tester);
      final first = stageDisplay(tester);
      await tester.pump();
      await tester.pumpAndSettle();
      expect(stageDisplay(tester), first);
    });
  });

  group('L: HOME-RUNTIME-2C is unchanged', () {
    testWidgets('the Recommended Action slot, CTA and headline are intact', (
      tester,
    ) async {
      await pumpDemoAt(tester);

      expect(
        find.byKey(const Key('home-recommended-action-cta')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('home-recommended-action-headline')),
        findsOneWidget,
      );
      // April's recommendation is still 2C's SkillSheet step, with 2C's
      // own CTA label — unchanged by 2B.
      expect(
        find.descendant(
          of: find.byKey(const Key('home-recommended-action-cta')),
          matching: find.text('スキルシートを確認'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the CTA still dispatches the same domain command', (
      tester,
    ) async {
      await pumpDemoAt(tester);

      final before = currentWorkflow(tester).engineers.first.stage;
      await tester.tap(find.byKey(const Key('home-recommended-action-cta')));
      await settle(tester);

      expect(currentWorkflow(tester).engineers.first.stage, before);
      await tester.tap(find.widgetWithText(FilledButton, '内容を確認'));
      await tester.pumpAndSettle();

      expect(
        currentWorkflow(tester).engineers.first.stage,
        isNot(before),
        reason: 'the 2C CTA must still move the real workflow',
      );
      // ...and the recommendation moves on to the next step, as in 2C.
      expect(
        find.descendant(
          of: find.byKey(const Key('home-recommended-action-cta')),
          matching: find.text('営業を開始'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the Office Stage did not move the CTA', (tester) async {
      // The Office Stage is placed below the CTA precisely so that adding
      // it costs the CTA's position nothing. Pinned as an equality against
      // the section above it, not as a magic number.
      await pumpDemoAt(tester, const Size(360, 800));
      final cta = tester.getRect(
        find.byKey(const Key('home-recommended-action-cta')),
      );
      final home = tester.getRect(find.byType(PublicDemoHomeDashboardSection));
      expect(cta.bottom, lessThan(home.bottom));
      expect(tester.getRect(stageFinder).top, greaterThan(home.bottom));
    });
  });

  group(
    'POST-HOME-FREEZE Small-UX-Fix: truthful ordered-vs-assigned status',
    () {
      // Before this fix, `engineerStatus` read `engineer.stage` alone: once an
      // engineer reached `ordered` (via a real client-interview win) the Office
      // Stage kept showing '翌月参画予定' forever — `ordered` has no further
      // production transition, so the label stayed stale even after
      // `assignOrderedForMay` actually assigned them. These pin the fix at its
      // two truthful states, both read from the existing
      // `workflow.assignedEngineerIds` authority — no new domain fact.
      testWidgets('an ordered-but-not-yet-assigned engineer still truthfully '
          'shows 翌月参画予定', (tester) async {
        await pumpDemoAt(tester);
        await playApril(tester);

        final workflow = currentWorkflow(tester);
        final sato = workflow.engineers.firstWhere((e) => e.name == '佐藤 健');
        expect(sato.stage, PublicDemoSalesStage.ordered);
        expect(
          workflow
              .assignedEngineerIds(month: currentState(tester).month)
              .contains(sato.id),
          isFalse,
          reason: 'assignOrderedForMay has not run yet in April',
        );

        final member = stageDisplay(
          tester,
        ).members.firstWhere((m) => m.id == sato.id);
        expect(member.status, '翌月参画予定');
      });

      testWidgets('once April\'s close actually assigns that engineer, the '
          'Office Stage shows the truthful 参画中 throughout May, never the '
          'stale 翌月参画予定', (tester) async {
        await pumpDemoAt(tester);
        await playApril(tester);
        final satoId = currentWorkflow(
          tester,
        ).engineers.firstWhere((e) => e.name == '佐藤 健').id;

        // Issue #227 P1: `assignOrderedForMay` — the call that actually
        // builds the assignment roster for an engineer won in April — now
        // also runs inside `closeApril` (April's own close), the same
        // authority `closeMay` already used; see
        // `PublicDemoAggregate.closeApril`'s own doc. So the engineer is
        // truthfully assigned the moment May begins, not only from June.
        await tapAndSettle(tester, '4月を終了して5月へ');
        await dismiss(tester);
        expect(currentState(tester).month, 5);
        expect(
          currentWorkflow(
            tester,
          ).assignedEngineerIds(month: 5).contains(satoId),
          isTrue,
          reason:
              'assignOrderedForMay ran inside closeApril, so May opens '
              'with the assignment already in place',
        );

        final mayMember = stageDisplay(
          tester,
        ).members.firstWhere((m) => m.id == satoId);
        expect(mayMember.status, '参画中');
        expect(mayMember.status, isNot('翌月参画予定'));

        await tapAndSettle(tester, '5月を終了して6月へ');
        await dismissMonthGuardIfPresent(tester);
        expect(currentState(tester).month, 6);

        final workflow = currentWorkflow(tester);
        expect(
          workflow.assignedEngineerIds(month: 6).contains(satoId),
          isTrue,
          reason: 'the assignment survives May\'s own close untouched',
        );
        expect(
          workflow.engineers.firstWhere((e) => e.id == satoId).stage,
          PublicDemoSalesStage.ordered,
          reason:
              'the engineer\'s own stage never advances past ordered — the '
              'fix must read assignment, not wait for a stage change that '
              'never comes',
        );

        final member = stageDisplay(
          tester,
        ).members.firstWhere((m) => m.id == satoId);
        expect(member.status, '参画中');
        expect(member.status, isNot('翌月参画予定'));
      });

      testWidgets('a still-waiting engineer is unaffected by the fix', (
        tester,
      ) async {
        await pumpDemoAt(tester);
        await playApril(tester);

        final workflow = currentWorkflow(tester);
        final suzuki = workflow.engineers.firstWhere((e) => e.name == '鈴木 葵');
        expect(suzuki.stage, PublicDemoSalesStage.waiting);

        final member = stageDisplay(
          tester,
        ).members.firstWhere((m) => m.id == suzuki.id);
        expect(member.status, '待機');
      });
    },
  );

  group('M, N: no new authority, no overflow on the real screen', () {
    for (final size in const [Size(360, 800), Size(390, 844)]) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';

      testWidgets('N: the runtime HOME lays out without overflow at $label', (
        tester,
      ) async {
        await pumpDemoAt(tester, size);
        expect(tester.takeException(), isNull);

        final stage = tester.getRect(stageFinder);
        expect(stage.left, greaterThanOrEqualTo(0));
        expect(stage.right, lessThanOrEqualTo(size.width));
        expect(
          stage.height,
          lessThan(HomeOfficeStageMetrics.safetyCeiling),
          reason: '${stage.height}pt exceeds the 360x800 safety ceiling',
        );
      });
    }

    testWidgets('M: the Office Stage subtree holds no interactive element on '
        'the real screen', (tester) async {
      await pumpDemoAt(tester);
      for (final type in [ButtonStyleButton, InkWell, GestureDetector]) {
        expect(
          find.descendant(of: stageFinder, matching: find.byType(type)),
          findsNothing,
          reason: 'found a $type inside the Office Stage',
        );
      }
    });

    testWidgets(
      'M: Employee Status adds no mutation path — HOME has exactly the '
      'resolved CTA (SES HOME Final Polish removed the Navigator\'s '
      'secondary route)',
      (tester) async {
        await pumpDemoAt(tester);

        final home = find.byType(PublicDemoHomeDashboardSection);
        expect(
          find.descendant(
            of: home,
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          ),
          findsOneWidget,
        );
        // And the visual layer contributes none of its own.
        expect(
          find.descendant(
            of: stageFinder,
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          ),
          findsNothing,
        );
      },
    );

    testWidgets('M: the stage state is untouched by rebuilds it does not '
        'cause', (tester) async {
      // Presentation-only means the section cannot originate a state
      // change: pumping frames must not alter the roster.
      await pumpDemoAt(tester);
      final before = stageDisplay(tester);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(stageDisplay(tester), before);
      expect(currentState(tester).month, 4);
    });
  });
}
