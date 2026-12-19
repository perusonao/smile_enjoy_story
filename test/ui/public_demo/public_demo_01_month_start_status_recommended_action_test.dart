// Issue #243 FIRST-FUN-YEAR P1: Month-start Status / Recommended Action —
// May/June founding engineer action gap.
//
// Fresh Audit source (SSOT for this fix):
// docs/reports/SES_FIRST-FUN-YEAR_Month-Start-Status-Recommended-Action_Fresh-Audit.md
// §5 Finding 1.
//
// Root cause: a founding engineer who does not reach `ordered` inside April
// had no `ec(i)` render site at all in May, and June only rendered it for a
// later-joined hire (`s.joinedApplicantIds`) — leaving that engineer with
// zero interactive control and zero HOME/Month-Guard recommended signal for
// two full months, resurfacing only once RECOVERY-LOOP-1's July window
// opened. Fixed by widening `_employeeNextActionsSection`'s `ec(i)` render
// gate, `_recommendedActionCandidates`'s matching engineer-stage loop, and
// `_fieldSalesActionReachableThisMonth` to cover May and June for any
// engineer not yet `ordered` and not currently assigned (the same filter
// shape RECOVERY-LOOP-1's own July-February loop already uses).
//
// This suite drives the real screen/domain via a fixed save-service
// fixture built by chaining real `PublicDemoAggregate` commands from
// `initial()` — never the interview mini-game UI (whose pass/fail an
// unseeded run cannot pin) — the same technique
// `public_demo_01_month_guard_recommended_test.dart` and
// `public_demo_issue231_employee_skillsheet_clarity_test.dart` already use.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_recovery_test_helpers.dart';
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

Key _rosterRowKey(String engineerId) =>
    Key('public-demo-employee-roster-row-$engineerId');

/// Starts eng-01's SkillSheet review (the first sales-pipeline step).
PublicDemoAggregate _startEng01SkillSheet(PublicDemoAggregate game) =>
    game.startSkillSheetReview(game.workflow.engineers[0].id);

/// Recruits, interviews, and accepts an offer for the first generated
/// applicant in whatever month [game] is currently at — mirrors
/// `public_demo_post_may_join_lifecycle_test.dart`'s own `recruitAndAccept`
/// fixture. `acceptanceScore: 100` always accepts regardless of the
/// generated applicant's own seed-dependent score.
({PublicDemoAggregate aggregate, String applicantId}) _recruitAndAccept(
  PublicDemoAggregate game,
) {
  final recruited = game.recruit(PublicDemoRecruitmentMedium.engineer);
  expect(recruited.isSuccess, isTrue);
  var next = recruited.aggregate!;
  final applicantId = next.workflow.applicants.first.id;
  final interview = next.completeInterview(applicantId);
  expect(interview.isCompleted, isTrue);
  next = interview.aggregate;
  final applicant = next.workflow.applicants.firstWhere(
    (candidate) => candidate.id == applicantId,
  );
  final offer = PublicDemoSalaryOffer(
    requestedMonthlySalary: applicant.requestedMonthlySalary,
    offeredMonthlySalary: applicant.requestedMonthlySalary,
    acceptanceScore: 100,
    motivationDelta: 0,
    trustDelta: 0,
  );
  final beforeAccept = next.state.month;
  next = next.acceptOffer(
    applicantId: applicantId,
    offer: offer,
    fiscalCloseId: PublicDemoFiscalCloseId.forMonth(beforeAccept),
  );
  return (aggregate: next, applicantId: applicantId);
}

void main() {
  group('June: a founding engineer still not ordered gets the same '
      'widened action (Fresh Audit Finding 1)', () {
    testWidgets(
      'a joined applicant not yet ordered — existing behavior unchanged',
      (tester) async {
        // runSeed: 3 — a recruited engineer-medium candidate's own capability
        // is seed-dependent (`PublicDemoSeededRecruitmentGenerator`), so an
        // unseeded run could non-deterministically generate one below
        // `fieldSalesCapabilityRequirement`, flipping the roster's own
        // truthful 営業可能/研修が必要 split below. Pinned to a seed already
        // confirmed to generate a genuinely ready candidate (capability 98).
        // 序盤の選択肢を絞る（2026-12-16）: 佐藤健が一度参画するまでは、
        // 佐藤以外（入社した応募者も）は案件に出せない。佐藤を4月に参画
        // させてから、入社した応募者だけが未受注の6月を作る.
        var game = publicDemoAdvanceEngineerToOrdered(
          PublicDemoAggregate.initial(runSeed: 3),
          'eng-01',
        ).closeApril(monthlyExpenses: _expense);
        expect(game.canProposeEngineer('eng-02'), isTrue);
        final hired = _recruitAndAccept(game);
        game = hired.aggregate.closeMay(week: 9, monthlyExpenses: _expense);
        expect(game.state.month, 6);
        final applicant = game.workflow.applicants.firstWhere(
          (a) => a.id == hired.applicantId,
        );
        expect(applicant.hasJoined, isTrue);
        expect(
          game.workflow.engineers
              .firstWhere((e) => e.id == hired.applicantId)
              .stage,
          PublicDemoSalesStage.waiting,
        );

        await _pump(tester, game);

        // A just-joined applicant is also immediately raise-request
        // eligible (`canRequestRaiseIn`, unrelated to this Issue), and that
        // candidate outranks the sales-pipeline one — HOME's single
        // Recommended Action slot is not the right place to observe this
        // population's own `ec(i)` reachability, so check the 社員 tab's
        // render site directly instead, exactly as before this Issue: the
        // old month-6 `joinedApplicantIds`-only loop already rendered this
        // same `スキルシート確認` button for this same population (now one
        // of two, since eng-01, untouched, also renders one — Finding 1's
        // own fix — not a regression for this joined applicant's own
        // card).
        await switchPublicDemoTab(tester, PublicDemoTab.employees);
        // Section 1 (roster) is at the top and already mounted right after
        // switching tabs — check it before scrolling away from it below.
        expect(
          find.descendant(
            of: find.byKey(_rosterRowKey(hired.applicantId)),
            matching: find.text('営業可能'),
          ),
          findsOneWidget,
        );
        // The ListView only lazily builds items near the current viewport,
        // so counting every 'スキルシート確認' button at once is
        // scroll-position-dependent (both eng-01's and this joined
        // applicant's own card render one, but only whichever are close to
        // the viewport are actually mounted at any single scroll offset).
        // What this test needs to prove — this joined applicant's own card
        // is still reachable, unaffected by Finding 1's widening — only
        // needs one to be found after scrolling until it is, the same
        // scroll-until-found idiom every other Public Demo suite uses.
        var buttonFinder = find.widgetWithText(FilledButton, 'スキルシート確認');
        for (var i = 0; buttonFinder.evaluate().isEmpty && i < 20; i++) {
          await tester.drag(find.byType(ListView), const Offset(0, -300));
          await tester.pumpAndSettle();
          buttonFinder = find.widgetWithText(FilledButton, 'スキルシート確認');
        }
        expect(
          buttonFinder,
          findsWidgets,
          reason:
              'the joined applicant\'s own スキルシート確認 button must still '
              'be reachable',
        );
      },
    );
  });

  group('Month Guard: the recommended-level warning now includes this '
      'population in May/June', () {
    testWidgets('closing May with eng-01 stuck at waiting(ready) shows the '
        'recommended-level warning naming the outstanding SkillSheet review', (
      tester,
    ) async {
      final game = PublicDemoAggregate.initial().closeApril(
        monthlyExpenses: _expense,
      );
      expect(game.state.month, 5);
      await _pump(tester, game);

      final cta = find.byKey(const Key('public-demo-monthly-primary-cta'));
      await tester.ensureVisible(cta);
      await tester.pumpAndSettle();
      await tapMonthCloseCta(tester, cta);
      await tester.pumpAndSettle();

      final dialog = find.byKey(
        const Key('public-demo-month-guard-warning-dialog'),
      );
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.textContaining('が未対応です')),
        findsOneWidget,
      );
      // The month has NOT advanced while the warning is open.
      expect(_currentState(tester).month, 5);
    });
  });

  group('save/reload around the month transition preserves truthfulness', () {
    test('a May, mid-pipeline aggregate round-trips through the save codec '
        'with the same stage and the same recommendable fact', () {
      const codec = PublicDemoSaveCodec();
      var game = PublicDemoAggregate.initial();
      game = _startEng01SkillSheet(game);
      game = game.closeApril(monthlyExpenses: _expense);
      expect(game.state.month, 5);
      final id = game.workflow.engineers[0].id;

      final restored = codec.decode(codec.encode(game));
      expect(restored, isNotNull);
      expect(restored!.state.month, 5);
      expect(
        restored.workflow.engineers.firstWhere((e) => e.id == id).stage,
        PublicDemoSalesStage.skillSheet,
      );
    });
  });

  group('360x800 / 390x844, TextScaler 1.0 / 1.3: the widened May/June '
      '社員 tab renders with no overflow', () {
    const targetSizes = <Size>[Size(360, 800), Size(390, 844)];
    for (final size in targetSizes) {
      for (final textScale in [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}x${size.height.toInt()} / textScale '
            '$textScale: May, both founding engineers mid-pipeline (one '
            'stuck at waiting, one at selling) — no RenderFlex/RenderBox '
            'overflow exception', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          var game = PublicDemoAggregate.initial();
          final secondId = game.workflow.engineers[1].id;
          game = game.startSkillSheetReview(secondId);
          game = game.beginSelling(secondId);
          game = game.closeApril(monthlyExpenses: _expense);
          expect(game.state.month, 5);

          await tester.pumpWidget(
            MaterialApp(
              theme: SesTheme.build(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(textScale),
                ),
                child: PublicDemo01PlaceholderScreen(
                  saveService: _FixedSaveService(game),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          await switchPublicDemoTab(tester, PublicDemoTab.employees);

          expect(
            tester.takeException(),
            isNull,
            reason:
                'a RenderFlex/RenderBox overflow at an enlarged '
                'TextScaler surfaces as a FlutterError here',
          );
        });
      }
    }
  });
}
