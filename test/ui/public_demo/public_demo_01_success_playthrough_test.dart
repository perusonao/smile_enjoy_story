import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'pick_project_helper.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_interview_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';
import 'public_demo_forced_decision_test_helpers.dart';

Finder actionButton(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

// Some buttons (面談/受注 actions) now await _precacheEventImage(...) before
// opening a dialog (iOS rendering fix: decode the image before first paint
// instead of after). In this Flutter SDK, MultiFrameImageStreamCompleter
// only resolves via real wall-clock scheduling — tester.pump()/
// pumpAndSettle()'s fake clock never completes it on its own — so give the
// decode a real-time window via runAsync before settling the UI. Harmless
// for buttons that don't precache anything; the delay just elapses unused.
Future<void> _settleAfterPossiblePrecache(WidgetTester tester) async {
  // Looped rather than one fixed delay since real wall-clock timing is
  // noisier under parallel test-file execution (CPU contention) than when a
  // file runs alone.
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
  // The recruitment-media card can change the scroll extent between the
  // visibility request and the next pointer event; commit that layout first.
  await tester.pumpAndSettle();
  await tapMonthCloseCta(tester, finder.first);
  await _settleAfterPossiblePrecache(tester);

  // PUBLIC-DEMO-UX-1A / CORE-GAMEPLAY Phase 4.5: several buttons now open
  // real inspectable SkillSheet content — the employee-side sheet (confirm:
  // '内容を確認') and the candidate-side sheet (close: '閉じる', from
  // "スキルシート確認"/"入社前スキルシートを確認"). This success-path
  // helper explicitly dismisses whichever one is open before continuing;
  // the dedicated SkillSheet tests cover the cancel/no-op branch
  // independently.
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
  // SES ISSUE-232 Phase B: a close path with no further event dialog
  // (June/July/closeOrdinaryMonth) can already show the Monthly Management
  // Report here — a no-op otherwise (dismissed separately via
  // `dismissEvent` once April/May's own event dialog is resolved).
  await dismissMonthlyReportIfPresent(tester);
}

Future<void> dismissInterviewResult(
  WidgetTester tester,
  String interviewName,
) async {
  expect(find.text('$interviewName 結果'), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, '確認'));
  await tester.pumpAndSettle();
}

/// Issue #219: `客先面談` now opens the real interactive Phase 6 mini-game
/// ([PublicDemoProjectInterviewDialog], titled `客先面談`) whenever this
/// engineer's `案件紹介` step already produced a real matching proposal —
/// which, after this fix, it always does — instead of the old generic
/// pass/fail dialog `dismissInterviewResult` above still covers for the
/// pre-entry applicant pipeline (`pi`/`ci`, which never routes through
/// Matching). Drives every follow-up with `letEmployeeHandle` —
/// [ClientInterviewEngine.evaluate]'s one choice with no category-specific
/// risk/mismatch penalty — until the result phase appears, then dismisses it
/// with `続ける`.
Future<void> driveProjectInterviewMiniGameToContinue(WidgetTester tester) async {
  expect(
    find.descendant(
      of: find.byKey(const Key('public-demo-project-interview-dialog')),
      matching: find.text('客先面談'),
    ),
    findsOneWidget,
  );
  final letEmployeeHandle = find.byKey(
    const Key('public-demo-project-interview-follow-letEmployeeHandle'),
  );
  for (var i = 0; i < 6; i++) {
    if (find.text('続ける').evaluate().isNotEmpty) break;
    await tester.ensureVisible(letEmployeeHandle);
    await tester.pumpAndSettle();
    await tester.tap(letEmployeeHandle);
    await tester.pumpAndSettle();
  }
  expect(find.text('続ける'), findsOneWidget);
  expect(find.textContaining('合格'), findsWidgets);
  await tester.tap(find.text('続ける'));
  await tester.pumpAndSettle();
}

/// Issue #245 Phase B2: `上位会社面談` now opens the same interactive
/// mini-game one pipeline stage earlier
/// ([PublicDemoProjectInterviewDialog], `type: partner`) whenever this
/// engineer's `案件紹介` step already produced a real matching proposal —
/// which, after Issue #219's own fix, it always does for the guided
/// engineer flow this test drives. Mirrors
/// [driveProjectInterviewMiniGameToContinue] exactly, one key-prefix over.
Future<void> drivePartnerInterviewMiniGameToContinue(WidgetTester tester) async {
  expect(find.text('上位会社面談'), findsWidgets);
  final letEmployeeHandle = find.byKey(
    const Key('public-demo-partner-interview-follow-letEmployeeHandle'),
  );
  for (var i = 0; i < 6; i++) {
    if (find.text('続ける').evaluate().isNotEmpty) break;
    await tester.ensureVisible(letEmployeeHandle);
    await tester.pumpAndSettle();
    await tester.tap(letEmployeeHandle);
    await tester.pumpAndSettle();
  }
  expect(find.text('続ける'), findsOneWidget);
  expect(find.textContaining('合格'), findsWidgets);
  await tester.tap(find.text('続ける'));
  await tester.pumpAndSettle();
}

Future<void> dismissEvent(
  WidgetTester tester,
  String title, {
  Key? imageKey,
}) async {
  expect(find.text(title), findsOneWidget);
  if (imageKey != null) {
    expect(find.byKey(imageKey), findsOneWidget);
  }
  await tester.tap(find.widgetWithText(FilledButton, '確認'));
  await tester.pumpAndSettle();
  // SES ISSUE-232 Phase B: this confirm is exactly the tap that lets
  // `_commitAggregate` run and the Monthly Management Report appear (April/
  // May's own event dialog) — a no-op otherwise.
  await dismissMonthlyReportIfPresent(tester);
}

void main() {
  testWidgets('successful route reaches July with an active engineer', (
    tester,
  ) async {
    // CORE-GAMEPLAY Phase 4.5: a new game starts with zero applicants — May's
    // candidates are now generated by recruiting via 求人媒体 (seed-varying),
    // so this test pins `debugSeed` for reproducibility. Seed 9's
    // `engineer`-medium pair (斎藤拓也 interviewScore=80
    // requestedMonthlySalary=370000 salesSkillFit=89 acceptanceScore=72 /
    // 山本弘樹) is a fixed, checked-in fact of this seed, not a hand-authored
    // fixture — chosen so the offer is genuinely accepted and both the
    // partner and client pre-entry interviews (salesSkillFit thresholds
    // >=60/>=65) genuinely pass, matching this test's own name.
    await tester.pumpWidget(
      const MaterialApp(home: PublicDemo01PlaceholderScreen(debugSeed: 9)),
    );

    // April: Sato wins the May order. The employee sales-progression card
    // is on 社員 now (PUBLIC-DEMO-HOME-UI-3B).
    await switchPublicDemoTab(tester, PublicDemoTab.employees);
    await tapAndSettle(tester, 'スキルシート確認');
    await tapAndSettle(tester, '営業開始');
    await tapAndSettle(tester, '案件紹介');
    await pickFirstProject(tester);
    // Issue #245 Phase B2: `案件紹介` (above) now auto-proposes a real Phase
    // 4/5 matching candidate for Sato, so `上位会社面談` — like `客先面談`
    // below it — opens the real interactive mini-game
    // ([PublicDemoProjectInterviewDialog], `type: partner`), not the
    // pre-Phase-6/B2 generic pass/fail dialog `dismissInterviewResult`
    // still covers for the pre-entry applicant pipeline. This is the exact
    // reachability Issue #245 Finding #3/#9's own fix targets: a player who
    // only ever follows this same guided per-engineer flow now genuinely
    // reaches a real mini-game for BOTH interviews, not just the client one.
    await tapAndSettle(tester, '上位会社面談');
    await playLedgerInterviews(tester);
    // The month-close CTA is HOME's own monthly primary action.
    await switchPublicDemoTab(tester, PublicDemoTab.home);
    await tapAndSettle(tester, '4月を終了して5月へ');
    // Issue #168: Sato was fully sold this month, so this is a no-op here
    // (Suzuki is genuinely below the field-sales threshold and never
    // produces a candidate) — kept for robustness against fixture changes.
    await dismissMonthGuardIfPresent(tester);
    expect(find.text('採用は求人媒体から始まります'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-recruitment-application-image')),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, '確認'));
    await tester.pumpAndSettle();
    expect(topBarMonthLabel('5月'), findsOneWidget);

    // May: recruiting is now a real player action (CORE-GAMEPLAY Phase 4.5)
    // — use 求人媒体 (engineer medium) before any candidate exists at all.
    // The recruiting/applicant pipeline is on 営業.
    await switchPublicDemoTab(tester, PublicDemoTab.sales);
    await tester.tap(
      find.byKey(const Key('public-demo-open-recruitment-media')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-recruitment-medium-engineer')),
    );
    await tester.pumpAndSettle();

    // 斎藤拓也 (the first seed-9 engineer-medium candidate) is hired at the
    // requested salary and wins a June order before joining.
    await tapAndSettle(tester, 'スキルシート確認');
    await tapAndSettle(tester, '採用面接');
    // AI Replay Audit #3 P1 fix: the "評価" no longer appears at this point
    // -- it would reveal the pass/fail read before the interactive
    // interview (and its real effect on the outcome) has even happened.
    // It only appears once the interview is actually decided below.
    expect(find.textContaining('評価：'), findsNothing);
    await driveRecruitmentInterviewToHireDecision(tester);
    expect(find.text('評価：採用基準を満たしています'), findsOneWidget);
    await tapAndSettle(tester, '合格・給与提示');
    expect(find.text('給与を提示'), findsOneWidget);
    expect(find.text('希望年収518万円（月給37万円）'), findsWidgets);
    await tester.tap(find.byKey(const Key('public-demo-salary-offer-370000')));
    await tester.pumpAndSettle();
    // SES First Fun Quarter AI Replay Audit #2 P1-3: accepting/declining a
    // salary offer now shows a one-time result confirmation before any
    // further action is reachable. The underlying card's own status badge
    // already reads 内定承諾 too (both are on screen at once, the dialog on
    // top of it), so this checks the dialog's own key rather than the text
    // alone.
    expect(
      find.byKey(const Key('public-demo-offer-result-dialog-斎藤 拓也')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('public-demo-offer-result-close')));
    await tester.pumpAndSettle();
    await tapAndSettle(tester, '入社前スキルシートを確認');
    await tapAndSettle(tester, '入社前営業');
    // 斎藤拓也 is still a not-yet-joined applicant here — the separate
    // pre-entry pipeline (`preEntrySelling` -> `_introducePreEntryProject`
    // -> `preEntryIntroduced` -> `recordPreEntry{Partner,Client}
    // InterviewResult`), never the `PublicDemoEngineerSales`/
    // `_introduceProject` path this issue's fix changed. Real, confirmed,
    // out-of-scope-for-this-fix limitation (see the Issue #219 result
    // report): a recruited-and-hired-later engineer never gets a matching
    // proposal before joining, so this stays the pre-Phase-6 generic dialog
    // — unchanged by this fix, and deliberately not widened here.
    await tapAndSettle(tester, '案件紹介');
    // 案件・単価・粗利を見て、出す案件を選ぶ（自動では決めない）.
    expect(find.textContaining('粗利'), findsWidgets);
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) => '${w.key}'.contains('public-demo-decision-option-project:'),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tapAndSettle(tester, '上位会社の書類選考');
    // 行動を1回使う選考は、確認なしに実行しない（2026-12-25）。入社前は
    // 面談なし・書類選考のみと出す（2027-01-01）.
    expect(find.textContaining('面談がなく、書類選考のみ'), findsOneWidget);
    await tapAndSettle(tester, '行動を使って出す');
    await dismissInterviewResult(tester, '上位会社の書類選考');
    await tapAndSettle(tester, '客先の書類選考');
    await dismissInterviewResult(tester, '客先の書類選考');
    await tapAndSettle(tester, '6月受注');
    await dismissEvent(
      tester,
      '案件を受注しました',
      imageKey: const Key('public-demo-order-decision-image'),
    );
    await switchPublicDemoTab(tester, PublicDemoTab.home);
    await tapAndSettle(tester, '5月を終了して6月へ');
    // Issue #168: the second seed-9 engineer-medium candidate (山本弘樹)'s
    // résumé is never reviewed in this fixture — a genuine outstanding
    // candidate. Proceeding here does not change 斎藤拓也's already-real
    // success; it only bypasses a dismissible recommended-level warning.
    await dismissMonthGuardIfPresent(tester);
    await dismissEvent(
      tester,
      '入社・初参画！',
      imageKey: const Key('public-demo-first-assignment-image'),
    );
    expect(topBarMonthLabel('6月'), findsOneWidget);
        // HOME-RUNTIME-2A merged the legacy 参画 stat card into the single
    // compact KPI, so this assertion now names that KPI tile directly by
    // key. That is strictly stronger than the previous Card-scoped lookup:
    // the old form would have been satisfied by ANY "2名" inside the same
    // card as the 参画 label (the 待機/社員 tiles are its neighbours now),
    // while this one can only be satisfied by the 参画 tile itself.
    expect(bandFaces('working'), findsNWidgets(2));
    // Employee condition is employee detail — on 社員 now.
    await switchPublicDemoTab(tester, PublicDemoTab.employees);
    expect(find.text('社員の満足度'), findsOneWidget);
    expect(find.text('満足度：高い'), findsOneWidget);
    expect(find.text('会社への信頼：高い'), findsOneWidget);
    // Scoped to the 社員コンディション card itself (Issue #231 FIRST-FUN-YEAR
    // P1 added a genuinely unrelated '60' elsewhere on this tab: eng-02
    // is never trained/hired through in this fixture, so their roster row
    // now truthfully states the real field-sales threshold/capability,
    // '営業には実力60以上が必要（現在52）' — this assertion's own intent, that
    // the condition card states morale/trust as 高い/低い labels and never
    // leaks the underlying raw score, is unaffected and still checked here).
    final conditionCard = find.ancestor(
      of: find.text('社員の満足度'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: conditionCard, matching: find.textContaining('65')),
      findsNothing,
    );
    expect(
      find.descendant(of: conditionCard, matching: find.textContaining('60')),
      findsNothing,
    );

    // June: accept at least one July continuation — the assignment
    // (project continuation) pipeline is on 営業 now.
    await switchPublicDemoTab(tester, PublicDemoTab.sales);
    await tapAndSettle(tester, '7月分の発注を確認');
    if (find.text('7月分発注あり').evaluate().isNotEmpty) {
      await tapAndSettle(tester, '受注する');
    }
    await switchPublicDemoTab(tester, PublicDemoTab.home);
    await tapAndSettle(tester, '6月を終了して7月へ');
    await dismissMonthGuardIfPresent(tester);

    expect(topBarMonthLabel('7月'), findsOneWidget);
    // The completed June growth is on 社員; Sato's assigned result
    // includes practical work.
    await switchPublicDemoTab(tester, PublicDemoTab.employees);
    expect(find.text('先月の成長結果'), findsOneWidget);
    expect(find.text('案件参画を通じて成長'), findsWidgets);
    expect(find.text('実務経験 +1か月'), findsWidgets);
    // The July assignment-result narrative is on 営業.
    await switchPublicDemoTab(tester, PublicDemoTab.sales);
    expect(find.text('7月開始結果'), findsOneWidget);
    // SES-FIRST-FUN-YEAR-UI-PHASE-1: the July recap's own
    // "参画 X名 / 待機 Y名" line was removed as a duplicate of the always-
    // visible compact KPI's 参画 tile, which already carries this exact
    // fact on every build (see the KPI-tile assertion above, and
    // public_demo_01_placeholder_screen.dart's July-block comment). The
    // KPI lives on HOME.
    await switchPublicDemoTab(tester, PublicDemoTab.home);
    expect(bandFaces('working'), findsNWidgets(1));
  });
}
