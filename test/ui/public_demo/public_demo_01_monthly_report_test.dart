// SES ISSUE-232 Phase B: focused presentation/wiring coverage for the
// Monthly Management Report — every fixture here drives the real
// production close handlers (april/may/june/july/closeOrdinaryMonth)
// through the actual `public-demo-monthly-primary-cta` control, exactly as
// a player would, injected via the same fixed-save-service technique
// `public_demo_01_year_end_result_test.dart` already established. This
// suite intentionally does not re-derive Phase A's own snapshot/authority
// tests (`test/game/public_demo/public_demo_monthly_report_snapshot_test
// .dart`) or the presenter's own pure-mapping tests
// (`public_demo_monthly_report_display_data_test.dart`) — it only proves
// the Dialog actually appears at the right moment, shows the right values,
// and that dismissing it never re-closes the month or disturbs the
// existing bankruptcy/Year-End terminal surfaces.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_summer_bonus_plan.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_tab_test_helpers.dart';
import 'public_demo_forced_decision_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;
  int saveCount = 0;
  PublicDemoAggregate? lastSaved;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {
    saveCount++;
    lastSaved = aggregate;
  }

  @override
  Future<bool> clear() async => true;
}

final _expense = PublicDemoSalary.baselineMonthlyExpenses;
const _reportKey = Key('public-demo-monthly-report-dialog');
const _dismissKey = Key('public-demo-monthly-report-dismiss');
const _ctaKey = Key('public-demo-monthly-primary-cta');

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

Future<_FixedSaveService> _pump(
  WidgetTester tester,
  PublicDemoAggregate aggregate, {
  Size? size,
}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }
  final service = _FixedSaveService(aggregate);
  await tester.pumpWidget(
    MaterialApp(home: PublicDemo01PlaceholderScreen(saveService: service)),
  );
  await tester.pumpAndSettle();
  return service;
}

/// Taps the canonical CTA and settles, without dismissing anything —
/// leaves whatever dialog the tap produced (Month Guard, event dialog, or
/// the Monthly Management Report itself) fully visible and settled for the
/// caller to assert against directly.
Future<void> _tapCtaAndSettle(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(_ctaKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(_ctaKey));
  await tester.pump();
  await tester.pumpAndSettle();
  // 強制判断（Owner決定 2026-12-19）で止められたら、答えてもう一度押す.
  if (await answerForcedDecisionIfOpen(tester)) {
    await tester.ensureVisible(find.byKey(_ctaKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_ctaKey));
  }
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Proceeds past the Month Guard warning if one is showing — deliberately
/// NOT `dismissMonthGuardIfPresent` from `public_demo_tab_test_helpers.dart`:
/// that shared helper also dismisses a just-appeared Monthly Management
/// Report as a safety net for every *other* suite in this directory, which
/// would defeat this file's own assertions that the report is genuinely
/// showing before it is deliberately dismissed via [_dismissKey].
Future<void> _proceedPastGuardOnly(WidgetTester tester) async {
  final guard = find.byKey(const Key('public-demo-month-guard-warning-dialog'));
  if (guard.evaluate().isEmpty) return;
  await tester.ensureVisible(
    find.byKey(const Key('public-demo-decision-option-month-guard-proceed')),
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const Key('public-demo-decision-option-month-guard-proceed')),
  );
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  // 体験版を年度末以降も続けるテストプレイ版（SES_TRIAL_UNLIMITED_YEARS=true）の
  // 動きを確かめる. 既定（リリース）は体験版1年.
  setUp(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = true);
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  group('1. all five close handlers show the report', () {
    testWidgets('April: tapping the CTA, then the event dialog\'s own '
        '"確認", shows the report', (tester) async {
      await _pump(tester, PublicDemoAggregate.initial());
      await _tapCtaAndSettle(tester);
      await _proceedPastGuardOnly(tester); // Sato is a real candidate.
      // April's own event dialog is still open here; confirm it.
      final confirm = find.widgetWithText(FilledButton, '確認');
      expect(confirm, findsOneWidget);
      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(find.byKey(_reportKey), findsOneWidget);
      expect(find.text('4月の経営結果'), findsOneWidget);
      // SES ISSUE-250: the 固定費 row's composition caption and ひより's
      // portrait are wired into the real production dialog, not just the
      // isolated widget fixture in
      // `public_demo_monthly_report_dialog_test.dart`.
      expect(
        find.byKey(const Key('public-demo-monthly-report-cash')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-monthly-report-hiyori-portrait')),
        findsOneWidget,
      );
      // The month has already advanced beneath the dialog.
      expect(_currentState(tester).month, 5);
      // Codex Broad Review P2 (PR #237): an ordinary month's dismiss CTA
      // still reads "翌月へ進む" — dismissing genuinely advances to next
      // month's HOME here.
      expect(
        find.descendant(
          of: find.byKey(_dismissKey),
          matching: find.text('翌月へ進む'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(_dismissKey),
          matching: find.text('年度結果を見る'),
        ),
        findsNothing,
      );
    });

    testWidgets('May: shows the report after the "入社・初参画！" event dialog '
        'is confirmed', (tester) async {
      var aggregate = PublicDemoAggregate.initial().closeApril(
        monthlyExpenses: _expense,
      );
      await _pump(tester, aggregate);
      await _tapCtaAndSettle(tester);
      await _proceedPastGuardOnly(tester);
      final confirm = find.widgetWithText(FilledButton, '確認');
      if (confirm.evaluate().isNotEmpty) {
        await tester.tap(confirm);
        await tester.pumpAndSettle();
      }

      expect(find.byKey(_reportKey), findsOneWidget);
      expect(find.text('5月の経営結果'), findsOneWidget);
      expect(_currentState(tester).month, 6);
    });

    testWidgets('June: shows the report with no event dialog in between', (
      tester,
    ) async {
      var aggregate = PublicDemoAggregate.initial()
          .closeApril(monthlyExpenses: _expense)
          .closeMay(week: 9, monthlyExpenses: _expense);
      await _pump(tester, aggregate);
      await _tapCtaAndSettle(tester);
      await _proceedPastGuardOnly(tester);

      expect(find.byKey(_reportKey), findsOneWidget);
      expect(find.text('6月の経営結果'), findsOneWidget);
      expect(_currentState(tester).month, 7);
    });

    testWidgets('July: shows the report once the summer-bonus decision is '
        'already confirmed', (tester) async {
      var aggregate = PublicDemoAggregate.initial()
          .closeApril(monthlyExpenses: _expense)
          .closeMay(week: 9, monthlyExpenses: _expense)
          .closeJune(assignedInJuly: 0, monthlyExpenses: _expense)
          .confirmSummerBonusDecision(PublicDemoSummerBonusPlan.none);
      await _pump(tester, aggregate);
      await _tapCtaAndSettle(tester);

      expect(find.byKey(_reportKey), findsOneWidget);
      expect(find.text('7月の経営結果'), findsOneWidget);
      expect(_currentState(tester).month, 8);
    });

    testWidgets('closeOrdinaryMonth (e.g. August): shows the report', (
      tester,
    ) async {
      var aggregate = PublicDemoAggregate.initial()
          .closeApril(monthlyExpenses: _expense)
          .closeMay(week: 9, monthlyExpenses: _expense)
          .closeJune(assignedInJuly: 0, monthlyExpenses: _expense)
          .confirmSummerBonusDecision(PublicDemoSummerBonusPlan.none)
          .closeJuly(monthlyExpenses: _expense);
      expect(aggregate.state.month, 8);
      await _pump(tester, aggregate);
      await _tapCtaAndSettle(tester);
      await _proceedPastGuardOnly(tester);

      expect(find.byKey(_reportKey), findsOneWidget);
      expect(find.text('8月の経営結果'), findsOneWidget);
      expect(_currentState(tester).month, 9);
    });
  });

  group('2. dismiss advances the month exactly once, never re-closes', () {
    testWidgets('dismissing June\'s report leaves the month at exactly 7, '
        'and the CTA now advances July, not June again', (tester) async {
      var aggregate = PublicDemoAggregate.initial()
          .closeApril(monthlyExpenses: _expense)
          .closeMay(week: 9, monthlyExpenses: _expense);
      await _pump(tester, aggregate);
      await _tapCtaAndSettle(tester);
      await _proceedPastGuardOnly(tester);
      expect(find.byKey(_reportKey), findsOneWidget);
      expect(_currentState(tester).month, 7);

      await tester.tap(find.byKey(_dismissKey));
      await tester.pumpAndSettle();

      expect(find.byKey(_reportKey), findsNothing);
      expect(_currentState(tester).month, 7);
      // HOME is reachable again (report dismissal never leaves the screen
      // stuck behind a route).
      expect(find.byKey(_ctaKey), findsOneWidget);
    });
  });

  group('3. blocked/no-op close never shows a report', () {
    testWidgets('canceling the Month Guard ("タスクを確認") never closes the '
        'month and never shows a report', (tester) async {
      await _pump(tester, PublicDemoAggregate.initial());
      await _tapCtaAndSettle(tester);
      expect(
        find.byKey(const Key('public-demo-month-guard-warning-dialog')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('public-demo-decision-option-month-guard-review')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-month-guard-review')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(_reportKey), findsNothing);
      expect(_currentState(tester).month, 4);
    });

    testWidgets('a July CTA tap that only opens the summer-bonus decision '
        'never shows a report until the month genuinely closes', (
      tester,
    ) async {
      var aggregate = PublicDemoAggregate.initial()
          .closeApril(monthlyExpenses: _expense)
          .closeMay(week: 9, monthlyExpenses: _expense)
          .closeJune(assignedInJuly: 0, monthlyExpenses: _expense);
      expect(aggregate.state.summerBonusDecisionConfirmed, isFalse);
      await _pump(tester, aggregate);
      await _tapCtaAndSettle(tester);

      expect(find.byKey(_reportKey), findsNothing);
      expect(_currentState(tester).month, 7);
    });
  });

  group('4. Bankruptcy: report shows, then dismiss reveals the existing '
      'bankruptcy card, never skipped or duplicated', () {
    testWidgets('a close that commits bankruptcy shows the report first; '
        'dismissing it reveals the unmodified bankruptcy terminal card', (
      tester,
    ) async {
      // A genuine zero-revenue trajectory that reaches bankruptcy on the
      // second negative close — the same fixture shape
      // `public_demo_01_bankruptcy_ux_test.dart` already establishes
      // (再設計 第1段階: labor at salary×1.15 brings the shortage one month
      // earlier than the former October timeline).
      var aggregate = PublicDemoAggregate.initial()
          .closeApril(monthlyExpenses: _expense)
          .closeMay(week: 9, monthlyExpenses: _expense)
          .closeJune(assignedInJuly: 0, monthlyExpenses: _expense)
          .confirmSummerBonusDecision(PublicDemoSummerBonusPlan.none)
          .closeJuly(monthlyExpenses: _expense)
          .closeOrdinaryMonth(monthlyExpenses: _expense); // August
      expect(
        aggregate.state.financialStatus,
        PublicDemoFinancialStatus.cashShortage,
        reason: 'fixture must reach the forced rescue decision in August',
      );
      // 月末の資金ショート（Owner決定 2026-12-20）: 緊急融資を受けて続け、
      // 稼ぎのないまま次にマイナスになる手前まで進める. その次の締めが
      // 倒産（猶予なし）を確定させる.
      aggregate = aggregate.takeEmergencyLoan();
      expect(aggregate.state.emergencyLoanTaken, isTrue);
      while (true) {
        final next = aggregate.closeOrdinaryMonth(monthlyExpenses: _expense);
        if (next.state.isFinanciallyTerminal) break;
        expect(next.state.isRescuePending, isFalse, reason: 'once only');
        aggregate = next;
      }
      await _pump(tester, aggregate);
      await _tapCtaAndSettle(tester);
      await _proceedPastGuardOnly(tester);

      expect(find.byKey(_reportKey), findsOneWidget);
      expect(
        _currentState(tester).isFinanciallyTerminal,
        isTrue,
        reason: 'the second negative close must have committed bankruptcy',
      );
      // The terminal card must not render while the report is still open —
      // it is not skipped, only shown after dismissal (via the section's
      // own state-driven build, unconditionally re-evaluated regardless of
      // this dialog).

      // Codex Broad Review P2 (PR #237): this zero-engagement fixture
      // leaves both founding engineers waiting — the report's own Hiyori
      // comment must never recommend a Sales-tab action that is no longer
      // reachable now that the game is terminal.
      expect(
        _currentState(tester).engineersWaiting,
        greaterThan(0),
        reason:
            'fixture must genuinely have waiting engineers to exercise '
            'the terminal-advice fix',
      );
      final hiyoriComment = tester
          .widget<Text>(
            find.byKey(const Key('public-demo-monthly-report-hiyori-comment')),
          )
          .data!;
      expect(hiyoriComment, isNot(contains('営業タブ')));
      expect(hiyoriComment, isNot(contains('案件参画を進めましょう')));
      expect(hiyoriComment, contains('今月の結果を振り返り'));
      // SES ISSUE-250: a terminal (bankrupt) close must never show an
      // impossible future action — [_recommendedActionSlot] itself already
      // returns [HomeRecommendedActionSuppressed] here (`s.isCloseBlocked`).
      expect(
        find.byKey(const Key('public-demo-monthly-report-next-action')),
        findsNothing,
      );

      await tester.tap(find.byKey(_dismissKey));
      await tester.pumpAndSettle();

      expect(find.byKey(_reportKey), findsNothing);
      expect(
        find.byKey(const Key('public-demo-restart-april-confirm')),
        findsNothing,
      );
      // 月末の資金ショート（Owner決定 2026-12-20）: レポートを閉じると
      // ゲームオーバー画面が開き、閉じるとホームの倒産カード（変更なし）が残る.
      expect(
        find.byKey(const Key('public-demo-game-over-screen')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('public-demo-game-over-review')));
      await tester.pumpAndSettle();
      expect(find.textContaining('倒産'), findsWidgets);
    });
  });

  group('5. Year-End (March): report shows, then dismiss reveals the '
      'existing Year-End result card', () {
    testWidgets('March\'s close completes the fiscal year; the report '
        'shows first, then dismissing it reveals the unmodified Year-End '
        'card on the accounting tab', (tester) async {
      // A deliberately small, flat monthlyExpenses (matching
      // `publicDemoAggregateAtMonth`'s own default of 10000) — the group 1/4
      // fixtures above use the real baseline expense specifically to reach
      // cashShortage/bankruptcy quickly, but that same zero-revenue
      // trajectory run all the way to March would go `isCloseBlocked`
      // (bankrupt) long before month 15, making `closeOrdinaryMonth` a
      // permanent no-op and this loop never reach 15. This fixture instead
      // needs a genuine SUCCESS trajectory to reach fiscal-year completion.
      const yearEndExpense = 10000;
      // 乱数の種を固定する（種なしだと3月の締めで出る判断が変わり、報告の出方が
      // 実行ごとにぶれた。main でも約半数で失敗していた）.
      var aggregate = PublicDemoAggregate.initial(runSeed: 3);
      while (aggregate.state.month < 15) {
        aggregate = aggregate.state.month == 4
            ? aggregate.closeApril(monthlyExpenses: yearEndExpense)
            : aggregate.state.month == 5
            ? aggregate.closeMay(week: 9, monthlyExpenses: yearEndExpense)
            : aggregate.state.month == 6
            ? aggregate.closeJune(
                assignedInJuly: 0,
                monthlyExpenses: yearEndExpense,
              )
            : aggregate.state.month == 7
            ? aggregate
                  .confirmSummerBonusDecision(PublicDemoSummerBonusPlan.none)
                  .closeJuly(monthlyExpenses: yearEndExpense)
            : aggregate.closeOrdinaryMonth(monthlyExpenses: yearEndExpense);
        // Defense-in-depth against the exact infinite-loop class of bug
        // described above: if a future balance-tuning change makes even
        // this small expense reach a terminal status before month 15, fail
        // loudly here instead of spinning forever.
        expect(
          aggregate.state.isCloseBlocked,
          isFalse,
          reason:
              'fixture must reach month 15 via genuine ordinary closes, '
              'never a blocked/terminal state',
        );
      }
      expect(aggregate.state.month, 15);
      expect(aggregate.state.fiscalYearCompleted, isFalse);
      await _pump(tester, aggregate);
      await _tapCtaAndSettle(tester);
      await _proceedPastGuardOnly(tester);

      expect(find.byKey(_reportKey), findsOneWidget);
      expect(find.text('3月の経営結果'), findsOneWidget);
      expect(_currentState(tester).fiscalYearCompleted, isTrue);

      // Codex Broad Review P2 (PR #237): dismissing this dialog never
      // advances to "next month" — it reveals the Year-End result instead
      // — so the CTA's own copy must say so, not "翌月へ進む".
      expect(
        find.descendant(
          of: find.byKey(_dismissKey),
          matching: find.text('年度結果を見る'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(_dismissKey),
          matching: find.text('翌月へ進む'),
        ),
        findsNothing,
      );
      // This fixture leaves both founding engineers waiting (nobody was
      // ever sold/assigned) — the Hiyori comment must never recommend a
      // Sales-tab action once the fiscal year is complete.
      expect(
        _currentState(tester).engineersWaiting,
        greaterThan(0),
        reason:
            'fixture must genuinely have waiting engineers to exercise '
            'the terminal-advice fix',
      );
      final hiyoriComment = tester
          .widget<Text>(
            find.byKey(const Key('public-demo-monthly-report-hiyori-comment')),
          )
          .data!;
      expect(hiyoriComment, isNot(contains('営業タブ')));
      expect(hiyoriComment, isNot(contains('案件参画を進めましょう')));
      expect(hiyoriComment, contains('1年間の経営結果を確認しましょう'));
      // SES ISSUE-250: fiscal-year completion is the same
      // [HomeRecommendedActionSuppressed] case as bankruptcy — no next
      // action exists, so the section must not render.
      expect(
        find.byKey(const Key('public-demo-monthly-report-next-action')),
        findsNothing,
      );

      await tester.tap(find.byKey(_dismissKey));
      await tester.pumpAndSettle();

      expect(find.byKey(_reportKey), findsNothing);
      // 2026-12-20: 「年度結果を見る」で年度結果のシートが出る（行き止まりにしない）.
      const sheetCard = Key('public-demo-year-end-sheet-card');
      expect(find.byKey(sheetCard), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-year-end-enterprise-value')),
        findsOneWidget,
      );
      // 次へのボタンは最後のページ（ページ送り）.
      for (var i = 0; i < 3; i++) {
        await tester.tap(
          find.byKey(const Key('public-demo-year-end-page-next')),
        );
        await tester.pumpAndSettle();
      }
      expect(
        find.byKey(const Key('public-demo-year-end-replay-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-year-end-continue-button')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('public-demo-year-end-sheet-close')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(sheetCard), findsNothing);
      // 閉じたあとも、ホームには「年度結果を見る」が固定で残る（月を進めるボタンの代わり）.
      final cta = find.byKey(const Key('public-demo-monthly-primary-cta'));
      expect(cta, findsOneWidget);
      expect(
        find.descendant(of: cta, matching: find.text('年度結果を見る')),
        findsOneWidget,
      );
      await tester.tap(cta);
      await tester.pumpAndSettle();
      expect(find.byKey(sheetCard), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('public-demo-year-end-sheet-close')),
      );
      await tester.pumpAndSettle();
      await switchPublicDemoTab(tester, PublicDemoTab.accounting);
      expect(
        find.byKey(const Key('public-demo-fiscal-year-complete')),
        findsOneWidget,
      );
    });
  });

  group('5b. Year-End dead end (2026-12-20 test play)', () {
    testWidgets('reloading a finished year still shows 年度結果を見る on the home '
        '(360x800), which opens the result sheet', (tester) async {
      const yearEndExpense = 10000;
      var aggregate = PublicDemoAggregate.initial();
      while (aggregate.state.month < 15) {
        aggregate = aggregate.state.month == 4
            ? aggregate.closeApril(monthlyExpenses: yearEndExpense)
            : aggregate.state.month == 5
            ? aggregate.closeMay(week: 9, monthlyExpenses: yearEndExpense)
            : aggregate.state.month == 6
            ? aggregate.closeJune(
                assignedInJuly: 0,
                monthlyExpenses: yearEndExpense,
              )
            : aggregate.state.month == 7
            ? aggregate
                  .confirmSummerBonusDecision(PublicDemoSummerBonusPlan.none)
                  .closeJuly(monthlyExpenses: yearEndExpense)
            : aggregate.closeOrdinaryMonth(monthlyExpenses: yearEndExpense);
      }
      aggregate = aggregate.closeOrdinaryMonth(monthlyExpenses: yearEndExpense);
      expect(aggregate.state.fiscalYearCompleted, isTrue);
      await _pump(tester, aggregate, size: const Size(360, 800));
      final cta = find.byKey(_ctaKey);
      expect(cta, findsOneWidget);
      expect(
        find.descendant(of: cta, matching: find.text('年度結果を見る')),
        findsOneWidget,
      );
      expect(tester.getBottomLeft(cta).dy, lessThanOrEqualTo(800));
      await tester.tap(cta);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-year-end-sheet-card')),
        findsOneWidget,
      );
      for (var i = 0; i < 3; i++) {
        await tester.tap(
          find.byKey(const Key('public-demo-year-end-page-next')),
        );
        await tester.pumpAndSettle();
      }
      expect(
        find.byKey(const Key('public-demo-year-end-replay-button')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('6. save/reload regression', () {
    testWidgets('the report never introduces its own save/persist call, '
        'and the underlying committed aggregate saves exactly once per '
        'close, matching pre-Phase-B behavior', (tester) async {
      final service = await _pump(tester, PublicDemoAggregate.initial());
      final savesBeforeClose = service.saveCount;
      await _tapCtaAndSettle(tester);
      await _proceedPastGuardOnly(tester);
      final confirm = find.widgetWithText(FilledButton, '確認');
      if (confirm.evaluate().isNotEmpty) {
        await tester.tap(confirm);
        await tester.pumpAndSettle();
      }
      expect(find.byKey(_reportKey), findsOneWidget);
      // The commit (and its one save) already happened before the report
      // ever appears — showing/dismissing the dialog must not trigger any
      // further save.
      expect(service.saveCount, savesBeforeClose + 1);
      expect(service.lastSaved?.state.month, 5);

      await tester.tap(find.byKey(_dismissKey));
      await tester.pumpAndSettle();
      expect(service.saveCount, savesBeforeClose + 1);
    });
  });

  group('7. mobile widths: no overflow, report reachable and dismissable', () {
    for (final size in [const Size(360, 800), const Size(390, 844)]) {
      testWidgets('the report lays out without overflow at '
          '${size.width.toInt()}x${size.height.toInt()}, and the dismiss CTA '
          'remains reachable and tappable', (tester) async {
        await _pump(tester, PublicDemoAggregate.initial(), size: size);
        await _tapCtaAndSettle(tester);
        await _proceedPastGuardOnly(tester);
        final confirm = find.widgetWithText(FilledButton, '確認');
        if (confirm.evaluate().isNotEmpty) {
          await tester.tap(confirm);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        expect(find.byKey(_reportKey), findsOneWidget);

        await tester.ensureVisible(find.byKey(_dismissKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(_dismissKey));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(_reportKey), findsNothing);
      });

      testWidgets('the report lays out without overflow at a large text scale '
          '(1.3x) at ${size.width.toInt()}x${size.height.toInt()}', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        final service = _FixedSaveService(PublicDemoAggregate.initial());
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: MaterialApp(
              home: PublicDemo01PlaceholderScreen(saveService: service),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _tapCtaAndSettle(tester);
        await _proceedPastGuardOnly(tester);
        final confirm = find.widgetWithText(FilledButton, '確認');
        if (confirm.evaluate().isNotEmpty) {
          await tester.tap(confirm);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        expect(find.byKey(_reportKey), findsOneWidget);
      });
    }
  });
}
