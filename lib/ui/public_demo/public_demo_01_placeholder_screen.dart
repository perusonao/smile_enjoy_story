import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_enterprise_value.dart';
import '../../game/public_demo/public_demo_founding_loan.dart';
import '../../game/public_demo/public_demo_assignment.dart';
import '../../game/public_demo/public_demo_cash_advice_selector.dart';
import '../../game/public_demo/public_demo_cash_forecast.dart';
import '../../game/public_demo/public_demo_cash_status_presentation.dart';
import '../../game/public_demo/public_demo_engineer_runtime.dart';
import '../../game/public_demo/public_demo_fiscal_close_id.dart';
import '../../game/public_demo/public_demo_founder_follow_up.dart';
import '../../game/public_demo/public_demo_interview.dart';
import '../../game/public_demo/public_demo_internal_training_transaction.dart';
import '../../game/public_demo/public_demo_matching_fit.dart';
import '../../game/public_demo/public_demo_mission_resolver.dart';
import '../../game/public_demo/public_demo_month_guard.dart';
import '../../game/public_demo/public_demo_month_label.dart';
import '../../game/public_demo/public_demo_monthly_close.dart';
import '../../game/public_demo/public_demo_monthly_growth.dart';
import '../../game/public_demo/public_demo_monthly_report_snapshot.dart';
import '../../game/public_demo/public_demo_project_generator.dart';
import '../../game/public_demo/public_demo_recovery.dart';
import '../../game/public_demo/public_demo_recruitment.dart';
import '../../game/public_demo/public_demo_recruitment_interview.dart';
import '../../game/public_demo/public_demo_recruitment_medium.dart';
import '../../game/public_demo/public_demo_recruitment_season.dart';
import '../../game/models/recruitment_interview.dart';
import '../../game/public_demo/public_demo_sales.dart';
import '../../game/public_demo/public_demo_salary_finance.dart';
import '../../game/public_demo/public_demo_salary.dart';
import '../../game/public_demo/public_demo_state.dart';
import '../../game/public_demo/public_demo_employee_condition.dart';
import '../../game/public_demo/public_demo_financial_status.dart';
import '../../game/public_demo/public_demo_raise.dart';
import '../../game/public_demo/public_demo_summer_bonus_plan.dart';
import '../../game/public_demo/public_demo_workflow_state.dart';
import '../../game/persistence/public_demo_opening_marker.dart';
import '../../game/persistence/public_demo_save_service.dart';
import '../../presentation/home/models/home_dashboard_display_data.dart';
import '../../presentation/home/models/home_office_stage_display.dart';
import '../../presentation/home/models/home_navigator_display.dart';
import '../../presentation/home/models/home_recommended_action.dart';
import '../../presentation/build_info.dart';
import '../../presentation/home/widgets/home_office_stage_section.dart';
import '../asset_paths.dart';
import '../theme.dart';
import '../widgets/labels.dart';
import 'public_demo_event_dialog.dart';
import 'public_demo_opening_context_screen.dart';
import 'public_demo_accounting_visual.dart';
import 'public_demo_candidate_skill_sheet_sheet.dart';
import 'public_demo_cash_shortage_card.dart';
import 'public_demo_employee_status_resolver.dart';
import 'public_demo_employee_visual.dart';
import 'public_demo_founder_follow_up_dialog.dart';
import 'public_demo_growth_result_card.dart';
import 'public_demo_home_dashboard_section.dart';
import 'public_demo_home_presentation_components.dart';
import 'public_demo_interview_result_dialog.dart';
import 'public_demo_management_panel.dart';
import 'public_demo_matching_screen.dart';
import 'public_demo_menu_visual.dart';
import 'public_demo_mission_screen.dart';
import 'public_demo_month_guard_warning_dialog.dart';
import 'public_demo_monthly_cash_flow_card.dart';
import 'public_demo_monthly_report_dialog.dart';
import 'public_demo_monthly_report_display_data.dart';
import 'public_demo_offer_comparison_screen.dart';
import 'public_demo_project_context.dart';
import 'public_demo_project_context_resolver.dart';
import 'public_demo_project_interview_dialog.dart';
import 'public_demo_recruitment_interview_dialog.dart';
import 'public_demo_sales_progress.dart';
import 'public_demo_sales_visual.dart';
import 'public_demo_skill_sheet_edit_sheet.dart';
import 'public_demo_skill_sheet_sheet.dart';
import 'public_demo_offer_result_dialog.dart';
import 'public_demo_salary_offer_dialog.dart';
import 'public_demo_raise_dialog.dart';
import 'public_demo_summer_bonus_dialog.dart';
import 'public_demo_year_end_display_data.dart';
import 'public_demo_year_end_result_card.dart';

part 'public_demo_screen_commands.dart';
part 'public_demo_screen_month_flow.dart';
part 'public_demo_screen_status_cards.dart';
part 'public_demo_screen_recommended_actions.dart';
part 'public_demo_screen_pipeline_cards.dart';
part 'public_demo_screen_home_tab.dart';
part 'public_demo_screen_employees_tab.dart';
part 'public_demo_screen_sales_tab.dart';
part 'public_demo_screen_accounting_tab.dart';
part 'public_demo_screen_menu_tab.dart';

/// Signature of the local collector the HOME-RUNTIME-2C emit helpers append
/// to. Named rather than inlined so each helper's shape is obvious at a
/// glance, and so no helper can accidentally take a different collector.
typedef _AddCandidate =
    void Function(
      HomeRecommendedActionKind kind,
      VoidCallback invoke, {
      String? subjectName,
      String? targetId,
    });

/// SES EMPLOYEE-UI-VISUAL-COMPLETE: the 社員一覧 filter's three real buckets
/// — Canonical Visual Reference `01_Employee_LayoutDraft.png`'s 全員/待機中/
/// 参画中 chips (its 4th chip, 休職, has no authoritative Public Demo status
/// and is deliberately not reproduced — Visual SSOT "実在statusのみ"). Maps
/// 1:1 onto the same `_currentlyAssignedEngineerIds` membership the roster's
/// existing 待機/参画中 summary counts already partition every engineer
/// into; no new categorization is computed.
enum _EmployeeStatusFilter { all, waiting, assigned }

/// Issue #245 Finding #13: a purely presentational grouping of the applicant
/// funnel (営業タブ 採用・候補者進捗) into "still needs a player action",
/// "done moving but not yet an employee — the *employment* outcome, not the
/// sales/interview outcome, is still pending or already positive" (研修待ちの
/// 内定承諾者/入社・参画予定の6月受注者/pre-entry営業面談に失敗したが binding
/// offer は失効せず月末に入社する候補者 — PR #252 Codex review P2), and
/// "no legal next action exists, and the outcome is already final and
/// unsuccessful" (不採用/内定辞退、および面談で「採用候補として進める」を選んだ
/// が評価点が採用基準に届かず給与提示が永久に無効な応募者 — PR #252 Codex
/// review P2, second finding) — see `_S._applicantLifecycleBucket`'s own doc
/// for the exact stage mapping. Not a new [PublicDemoApplicantStage] value
/// and not persisted.
enum _ApplicantLifecycleBucket { active, awaitingJoin, closed }

/// Issue #245 Finding #8: `評価 ${a.interviewScore}` used to render a bare
/// number, with the `>= 60` pass line ([_S.ac]'s own offer-button gate)
/// implicit and undocumented. This states the exact same gate the button
/// already enforces in words instead of a raw score — mirrors
/// [PublicDemoMatchingProspect]'s own "never a raw score" precedent
/// (public_demo_matching_fit.dart) — and never introduces a new
/// tier/threshold the domain does not already have. Not private
/// ([Applicant] evaluation display, `_` would hide it from this file's own
/// dedicated regression test) — still library-internal in intent.
///
/// AI Replay Audit #3 P1 fix: [evaluationScore] is no longer necessarily
/// [PublicDemoApplicant.interviewScore] itself — every call site now passes
/// [_S._finalInterviewEvaluation]'s result, the post-interview evaluation
/// that also accounts for the candidate's actual Q&A answer credibility.
/// This function's own `>= 60` line is unchanged; only what callers feed it
/// changed.
String publicDemoApplicantEvaluationLabel(int evaluationScore) =>
    evaluationScore >= 60 ? '評価: 採用基準を満たしています' : '評価: 採用基準を下回っています';

// ---------------------------------------------------------------------------
// PUBLIC-DEMO-HOME-UI-3A P2 fix (PR #150 review): "今月の重要タスク"'s 営業/採用
// rows used to be unconditional — always rendered, always pointing at the
// same scroll-jump (now `_switchToEligibleSalesDestination`/`_switchTab`;
// see PR #172's own fix for why the 営業 row's destination itself later
// became kind-aware), regardless of whether anything reachable there was
// actually still legal. In a terminal/completed month (`isCloseBlocked`
// — bankruptcy, March cash-shortage failure, or fiscal-year completion) or a
// month where every sales/recruitment step for that category has already
// been taken, that CTA looked pressable but led to a section with no
// matching eligible action in it: a dead end, not a shortcut.
//
// This does not invent a new eligibility rule. `_recommendedActionCandidates`
// already IS the authority for "is this specific action legal and on screen
// right now" — every kind it emits comes from the exact same predicate that
// gates the corresponding legacy button (see that getter's own doc). These
// two sets are a pure *category* read of that already-legal list: which of
// its kinds are the "営業" (existing-employee sales/assignment pipeline) vs
// "採用" (recruitment/pre-entry pipeline) family the mockup's two rows are
// about. No kind is added to or removed from `_recommendedActionCandidates`
// itself, and no new game rule decides who is eligible for what.

/// The 社員-tab subset of the sales-pipeline kinds below — every kind
/// [_S._addEngineerStageCandidate] emits, which mirrors `ec(i)` branch for
/// branch (including the `案件へ復帰` Recovery button). PUBLIC-DEMO-HOME-UI-3B
/// moved that whole card to 社員, so this is also the exact set
/// [_S._switchToEligibleSalesDestination] checks first — see its own doc
/// (PR #172 Codex review) for why a kind-aware destination replaced the
/// former unconditional "always 営業" routing.
const Set<HomeRecommendedActionKind> _employeeTabSalesActionKinds = {
  HomeRecommendedActionKind.recoveryAssignment,
  HomeRecommendedActionKind.employeeAcceptOrder,
  HomeRecommendedActionKind.employeeClientInterview,
  HomeRecommendedActionKind.employeePartnerInterview,
  HomeRecommendedActionKind.employeeIntroduceProject,
  HomeRecommendedActionKind.employeeResumeSelling,
  HomeRecommendedActionKind.employeeBeginSelling,
  HomeRecommendedActionKind.employeeSkillSheetReview,
};

/// The 営業-tab subset of the sales-pipeline kinds below — every kind
/// [_S._addAssignmentCandidate] emits, which mirrors `assignmentCard(i)`
/// branch for branch. That card is entirely on 営業.
const Set<HomeRecommendedActionKind> _projectTabSalesActionKinds = {
  HomeRecommendedActionKind.assignmentAcceptNextOrder,
  HomeRecommendedActionKind.assignmentAcceptReplacementOrder,
  HomeRecommendedActionKind.assignmentReplacementClientInterview,
  HomeRecommendedActionKind.assignmentReplacementPartnerInterview,
  HomeRecommendedActionKind.assignmentIntroduceReplacementProject,
  HomeRecommendedActionKind.assignmentResumeReplacementSelling,
  HomeRecommendedActionKind.assignmentBeginReplacementSelling,
  HomeRecommendedActionKind.assignmentConfirmNextOrder,
};

/// The sales-pipeline (existing-employee/assignment) [HomeRecommendedActionKind]s
/// — every kind [_S._recommendedActionCandidates] emits from an engineer or
/// assignment card ([_employeeTabSalesActionKinds] ∪
/// [_projectTabSalesActionKinds]). Used only to decide whether the "営業活動を
/// 進める" task has anywhere left to send the player; see the section doc
/// above. Kept as one union so this eligibility gate is unaffected by which
/// tab a given kind's card actually renders on — only the CTA's own
/// destination ([_S._switchToEligibleSalesDestination]) needs that split.
const Set<HomeRecommendedActionKind> _salesTaskActionKinds = {
  ..._employeeTabSalesActionKinds,
  ..._projectTabSalesActionKinds,
};

/// The recruitment/pre-entry-pipeline [HomeRecommendedActionKind]s — every
/// kind [_S._recommendedActionCandidates] emits from an applicant card or
/// the recruitment-media button. Used only to decide whether the
/// "採用・面談に対応する" task has anywhere left to send the player; see the
/// section doc above.
const Set<HomeRecommendedActionKind> _recruitmentTaskActionKinds = {
  HomeRecommendedActionKind.applicantJuneOrder,
  HomeRecommendedActionKind.applicantClientInterview,
  HomeRecommendedActionKind.applicantPartnerInterview,
  HomeRecommendedActionKind.applicantIntroduceProject,
  HomeRecommendedActionKind.applicantBeginPreEntrySelling,
  HomeRecommendedActionKind.applicantBeginPreEntrySkillSheet,
  HomeRecommendedActionKind.applicantSalaryOffer,
  HomeRecommendedActionKind.applicantContinueInterview,
  HomeRecommendedActionKind.applicantInterview,
  HomeRecommendedActionKind.applicantReviewResume,
  HomeRecommendedActionKind.recruitmentMedia,
};

/// Whether an important-task row backed by [kinds] should render at all:
/// not close-blocked (the same terminal/completed gate
/// [_S._recommendedActionSlot] already suppresses on), and at least one
/// already-legal [candidates] entry falls into [kinds]. Top-level and pure
/// so a `test()` can assert it directly against a constructed
/// [PublicDemoState] and a hand-built candidate list, with no widget pump
/// required for the terminal/exhausted cases.
bool homeImportantTaskHasEligibleAction(
  PublicDemoState state,
  Iterable<HomeRecommendedActionCandidate> candidates,
  Set<HomeRecommendedActionKind> kinds,
) =>
    !state.isCloseBlocked &&
    candidates.any((c) => kinds.contains(c.action.kind));

/// SES First Fun Quarter Mission System Phase 2 (Progressive Onboarding):
/// the index, within [missions] (`publicDemoAprilMissionChain` order), of
/// the first mission that is not yet `completed` — i.e. the chain's current
/// "front" the player should look at next — or `missions.length` once every
/// mission in the chain is `completed`. Pure and top-level so it is
/// testable directly against a hand-built list, with no widget harness
/// (mirrors [homeImportantTaskHasEligibleAction]'s own convention).
int publicDemoMissionFrontIndex(List<PublicDemoMissionStatusEntry> missions) {
  for (var i = 0; i < missions.length; i++) {
    if (missions[i].status != PublicDemoMissionStatus.completed) return i;
  }
  return missions.length;
}

class PublicDemo01PlaceholderScreen extends StatefulWidget {
  const PublicDemo01PlaceholderScreen({
    super.key,
    this.buildInfo,
    this.saveService = const PublicDemoSaveService(),
    this.openingMarker = const PublicDemoOpeningMarker(),
    this.debugSeed,
  });

  final BuildInfo? buildInfo;
  final PublicDemoSaveService saveService;

  /// FIRST-FUN-YEAR P1 (Issue #229): tracks whether this browser has already
  /// dismissed the Opening Context screen. Defaults to the inert
  /// [PublicDemoOpeningMarker] — see that class's own doc for why every
  /// existing widget test that constructs this screen directly keeps
  /// landing on HOME unchanged; `main.dart` (the real entry point) passes
  /// [PublicDemoOpeningMarker.persistent] explicitly.
  final PublicDemoOpeningMarker openingMarker;

  /// QA/E2E/test-only [PublicDemoState.runSeed] override for a brand-new
  /// playthrough (SEEDED-RNG-REUSE-1), mirroring [GameController
  /// .debugSeed]'s own doc. `null` for every real player, in which case a
  /// fresh new-game/restart still draws its own random seed exactly as
  /// before this field existed. Never read by any gameplay/balance logic —
  /// only threaded into [PublicDemoAggregate.initial]'s `runSeed`
  /// parameter so a reproducible run can be requested on demand.
  final int? debugSeed;
  @override
  State<PublicDemo01PlaceholderScreen> createState() => _S();
}

class _S extends State<PublicDemo01PlaceholderScreen> {
  static final expense = PublicDemoSalary.baselineMonthlyExpenses;
  final _scrollController = ScrollController();

  /// 分割したパートファイル（拡張）から [setState] を呼ぶための入口。
  void _setState(VoidCallback fn) => setState(fn);
  final _monthlyCashFlowKey = GlobalKey();

  // PUBLIC-DEMO-HOME-UI-3B: real bottom-navigation tab surfaces. HOME
  // stopped being the one screen everything lived on — each destination
  // below now switches which tab body [build] constructs, via
  // [_switchTab]/[_selectedTabIndex], rather than scroll-jumping to an
  // anchor inside a single shared ListView (the former PUBLIC-DEMO-HOME-UI-3A
  // approach, whose rationale is preserved only in git history). Only the
  // selected tab's widget subtree is ever built, so a tab genuinely does not
  // "contain" another tab's content — it is simply not constructed, not
  // merely off-screen.
  static const int _homeTabIndex = 0;
  static const int _employeesTabIndex = 1;
  static const int _salesTabIndex = 2;
  static const int _accountingTabIndex = 3;
  static const int _menuTabIndex = 4;
  int _selectedTabIndex = _homeTabIndex;

  /// SES EMPLOYEE-UI-VISUAL-COMPLETE: which real status bucket the 社員一覧
  /// (`_employeeRosterSection`) shows. Presentation-only — it only ever
  /// hides/shows existing roster rows built from the same authoritative
  /// `_currentlyAssignedEngineerIds` fact the roster's own summary line
  /// already reads; it introduces no new employee status, and does not
  /// affect Section 2/3/4 or any command/eligibility below it. Defaults to
  /// showing everyone, matching this section's pre-filter behavior.
  _EmployeeStatusFilter _employeeStatusFilter = _EmployeeStatusFilter.all;

  /// The single authoritative Public Demo 0.1 root (WORKFLOW-STATE-1AB
  /// FIX3): atomically owns both finance/monthly-close facts ([s]) and
  /// workflow facts ([workflow]). This is the ONLY state field this widget
  /// holds — it is replaced wholesale, via `setState(() => _game =
  /// _game.someCommand(...))`, using the domain commands on
  /// [PublicDemoAggregate] (or the dedicated commands in
  /// public_demo_binding_offer.dart / public_demo_join.dart) to compute the
  /// next value. There is no way for this widget to commit a finance change
  /// without the paired workflow change, or vice versa, for any command
  /// that requires both — see [PublicDemoAggregate]'s own class doc.
  late PublicDemoAggregate _game;
  Future<void> _persistenceTail = Future<void>.value();
  bool _isRestoring = true;
  bool _isRestarting = false;

  /// FIRST-FUN-YEAR P1 (Issue #229): true while the Opening Context screen
  /// should replace HOME — a brand-new playthrough (no restored save) whose
  /// [widget.openingMarker] has not yet recorded a dismissal. Never true
  /// while [_isRestoring] (see [_restoreAggregate], the only place both are
  /// ever set together) and always resolved through the exact same
  /// [_resolveShowOpening] both the boot path and restart use, so neither
  /// path can disagree about what "not yet seen" means.
  bool _showOpening = false;

  /// SES First Fun Quarter Mission System Phase 2 (Progressive Onboarding):
  /// [publicDemoMissionFrontIndex] as of the last time the player opened the
  /// Mission screen ([_openMissionScreen]) — `null` means "not yet opened
  /// this session". Deliberately session-scoped only, never persisted (no
  /// new save field, no SharedPreferences key): a fresh boot/reload showing
  /// the badge once more is the intended "haven't you checked the current
  /// goal yet?" nudge, not a bug — see [_missionBadgeVisible]'s own doc for
  /// how this drives the small badge dot on the AppBar Mission icon, the
  /// Mission-visibility mechanism Phase 2 uses instead of a new one-time
  /// dialog per mission-chain step (UX rule: Mission-screen-first, no modal
  /// spam).
  int? _missionBadgeAcknowledgedIndex;

  /// SES First Fun Quarter Mission Phase 4: the Recruitment Mission chain's
  /// own front-index acknowledgement, tracked SEPARATELY from
  /// [_missionBadgeAcknowledgedIndex] rather than folded into one combined
  /// index over a concatenated list. A single concatenated-list index can
  /// silently coincide across two different chain lengths — e.g. April
  /// acknowledged at its own front index 8 (chain length 8, fully
  /// complete) reads identically to a combined front index of 8 once the
  /// Recruitment chain (6 more entries, all still locked/available) is
  /// appended and its own first entry happens to also land at position 8 —
  /// which would silently suppress the badge the very month recruitment
  /// first becomes visible. Two independent indices cannot collide this
  /// way: the badge shows if EITHER chain's front has moved past what was
  /// last acknowledged.
  int? _recruitmentMissionBadgeAcknowledgedIndex;

  /// Codex P2-2 fix (PR #214): true from the moment [_openProjectInterview]
  /// is entered until its dialog route (however it ends — a genuine
  /// pass/fail commit, the player dismissing it, or this widget being
  /// disposed while it awaits) is fully gone. A second activation of the
  /// `客先面談` action while this is true is a no-op — see
  /// [_openProjectInterview]'s own doc for why the guard must be set before
  /// its first `await`, not after, and why relying only on the button's own
  /// `setState`-driven disable is not enough.
  bool _projectInterviewLaunchInProgress = false;

  /// SES-FIRST-FUN-YEAR-UI-PHASE-2: whether the bottom "開発・テストメニュー"
  /// fold is open. Starts closed so the test-only restart control never
  /// reads as part of the normal monthly game flow — see
  /// [_publicDemoTestControlsCard]'s doc for why it moved here at all.
  bool _isDevMenuExpanded = false;

  @override
  void initState() {
    super.initState();
    // Applies widget.debugSeed (QA/E2E/test-only) before _restoreAggregate
    // can possibly replace this with a save's own persisted runSeed —
    // matching every other new-game/restart call site's `_game =
    // PublicDemoAggregate.initial(runSeed: widget.debugSeed)` below.
    _game = PublicDemoAggregate.initial(runSeed: widget.debugSeed);
    unawaited(_restoreAggregate());
  }

  /// Restores only a complete aggregate accepted by the persistence boundary.
  Future<void> _restoreAggregate() async {
    PublicDemoAggregate? restored;
    try {
      // Browser localStorage-backed SharedPreferences is available
      // immediately in the supported runtime. Treat an unavailable bridge as
      // the same safe fallback as an I/O failure rather than leaving the
      // Public Demo permanently non-interactive.
      // SES-FIRST-FUN-YEAR-RELOAD-1 (P0): kept in step with
      // PublicDemoSaveService.load()'s own now-1000ms boot-time budget —
      // this outer wrapper must not be tighter than the inner one it wraps,
      // or it truncates the same call before it can finish. See that
      // method's doc for why the tighter 100ms budget was unsafe.
      restored = await widget.saveService.load().timeout(
        const Duration(milliseconds: 1200),
        onTimeout: () => null,
      );
    } catch (_) {
      restored = null;
    }
    final showOpening = await _resolveShowOpening(
      hasRestoredSave: restored != null,
    );
    if (!mounted) return;
    setState(() {
      _game =
          restored ?? PublicDemoAggregate.initial(runSeed: widget.debugSeed);
      _isRestoring = false;
      _showOpening = showOpening;
    });
  }

  /// Dismisses the Opening Context and records the dismissal
  /// (best-effort — see [PublicDemoOpeningMarker.markSeen]) so a later
  /// reload of this same fresh session does not show it again.
  ///
  /// SES First Fun Quarter Mission System Phase 2 (Progressive Onboarding):
  /// this is now the flow's only exit — always lands on HOME
  /// ([_homeTabIndex], [_selectedTabIndex]'s own default), never forces a
  /// tab switch. The former "まずSkillSheetで2人を確認する" alternate CTA
  /// (Issue #245 Finding #1) was removed by the paged-Opening redesign
  /// (`public_demo_opening_context_screen.dart`'s own top-of-file doc) —
  /// SkillSheet confirmation is now reached only via April Mission #1, not
  /// a pre-management choice.
  void _acknowledgeOpeningContext() {
    if (!mounted) return;
    setState(() => _showOpening = false);
    unawaited(widget.openingMarker.markSeen());
  }

  /// The single place [_showOpening] is ever computed — both
  /// [_restoreAggregate] (boot) and [_restartGame] resolve it through this
  /// exact method, so neither path can disagree about what "not yet seen"
  /// means. A restored save ([hasRestoredSave]) always means this browser
  /// has real prior progress — the Opening Context never shows for it, even
  /// if [widget.openingMarker] itself has no record (e.g. a save from before
  /// this screen existed). Only a genuinely fresh state (no restored save)
  /// ever consults the marker.
  Future<bool> _resolveShowOpening({required bool hasRestoredSave}) async {
    if (hasRestoredSave) return false;
    return !(await widget.openingMarker.hasSeenOpening());
  }

  /// Serializes all storage operations in aggregate commit order. Capturing
  /// [next] before enqueueing means a delayed callback can never read a newer
  /// or older screen value by accident.
  Future<T> _enqueuePersistence<T>(Future<T> Function() operation) {
    final result = _persistenceTail.then<T>((_) => operation());
    _persistenceTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  /// The sole authoritative mutation boundary for this screen. A successful
  /// command replaces the complete aggregate, then queues that exact result.
  void _commitAggregate(PublicDemoAggregate next) {
    if (identical(next, _game)) return;
    setState(() => _game = next);
    final captured = next;
    unawaited(
      _enqueuePersistence<void>(() => widget.saveService.save(captured)),
    );
  }

  /// SES ISSUE-232 Phase B: shows the read-only Monthly Management Report
  /// immediately after [closedMonth]'s own close has already committed via
  /// [_commitAggregate] — the sole call site for
  /// [PublicDemoMonthlyReportDialog], wired identically from all five
  /// monthly-close handlers ([april], [may], [june], [july],
  /// [closeOrdinaryMonth]).
  ///
  /// Reads [PublicDemoMonthlyReportSnapshot.fromAggregate] against the
  /// **already-committed** [_game] — this method itself never calls
  /// `closeX(...)` or any other aggregate/state/workflow command, and the
  /// snapshot factory it calls is documented as never doing so either
  /// (Phase A). The report is shown only when
  /// [PublicDemoMonthlyReportSnapshot.isReady]: a blocked/no-op close
  /// (Month Guard cancel, an outstanding required decision) never reaches
  /// this method at all — every caller only calls this after its own
  /// commit, and every close handler already returns early, before ever
  /// reaching its commit, when the close itself did not happen. A stale
  /// snapshot (`flow.month != closedMonth`) is a defense-in-depth case that
  /// should not occur from these five call sites either, but is still
  /// silently skipped rather than ever shown under the wrong month's label
  /// (Fresh Audit §4/§12, carried from Phase A).
  ///
  /// Never calls `closeX(...)` again — [closedMonth] is used only to ask
  /// the snapshot "is this the month you just recorded", never to redrive
  /// a close.
  ///
  /// SES ISSUE-250: also reads [_recommendedActionSlot] — the same getter
  /// HOME's own build() reads for its recommended-action slot — purely to
  /// display its headline as this report's "次に考えること" line. Reading a
  /// getter, not calling it, so this still never invokes a command.
  Future<void> _maybeShowMonthlyReport(int closedMonth) async {
    final snapshot = PublicDemoMonthlyReportSnapshot.fromAggregate(
      _game,
      closedMonth: closedMonth,
    );
    if (!snapshot.isReady) return;
    if (!mounted) return;
    // SES ISSUE-250: read the exact same recommended-action authority HOME's
    // own slot already renders next build — [_recommendedActionSlot] itself
    // already returns [HomeRecommendedActionSuppressed] for a
    // terminal/year-end close (`s.isCloseBlocked`), so a bankruptcy/March
    // close reaches this report with no next-action headline for the same
    // reason HOME's own slot would show nothing then. Only the headline text
    // is read — [HomeRecommendedActionCandidate.invoke] is never called, so
    // this can never mutate any aggregate/state/workflow from inside the
    // report.
    final recommendedAction = _recommendedActionSlot;
    final nextActionHeadline =
        recommendedAction is HomeRecommendedActionAvailable
        ? recommendedAction.candidate.action.headline
        : null;
    final data = PublicDemoMonthlyReportDisplayData.fromSnapshot(
      snapshot,
      applicants: workflow.applicants,
      // Codex Broad Review P2 (PR #237): read straight off the same
      // already-committed aggregate's state — never recomputed, never a
      // new judgment — so the report's own CTA copy and Hiyori comment
      // can tell a terminal/year-end close apart from an ordinary one.
      isFiscalYearCompleted: s.fiscalYearCompleted,
      isFinanciallyTerminal: s.isFinanciallyTerminal,
      nextActionHeadline: nextActionHeadline,
    );
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PublicDemoMonthlyReportDialog(data: data),
    );
  }

  /// SES First Fun Quarter Mission System Phase 1 (Implementation Plan
  /// §3.4/§3.5): opens the read-only April Mission screen via
  /// [Navigator.push], resolving every mission's status fresh from the
  /// currently-committed [_game] at open time — never a stored/cached list,
  /// so a mission completed since the last time this was opened always
  /// shows correctly without any Mission-specific "refresh" plumbing (the
  /// same reasoning [_recommendedActionSlot]'s own doc gives for reading
  /// straight off [_game]). [PublicDemoMissionResolver] is a pure function
  /// of [workflow]/[s] — this call mutates nothing.
  /// SES First Fun Quarter Mission Phase 4: whether the Recruitment
  /// Mission chain should be shown at all. Visible the same window the
  /// Sales tab's own 求人媒体 card already uses
  /// (`_recruitmentMediaCardVisible`: `month >= 5` inside
  /// [PublicDemoState.isRecruitmentMediaWindowMonth], April-August) — OR,
  /// past that window, for as long as an applicant genuinely exists to
  /// still advance the chain (screening/interview/hire/join can all
  /// legitimately land after the media window closes for a cohort
  /// recruited near its end). Codex review (PR #268 P1): without the OR
  /// clause, a player who reaches September with no surviving applicant
  /// (e.g. every candidate document-rejected) would still see Mission 1
  /// pointing at a 求人媒体 action the Sales tab no longer even renders.
  bool get _recruitmentMissionsVisible =>
      (s.month >= 5 && s.isRecruitmentMediaWindowMonth(s.month)) ||
      workflow.applicants.isNotEmpty;

  List<PublicDemoMissionStatusEntry> get _recruitmentMissions =>
      _recruitmentMissionsVisible
      ? PublicDemoMissionResolver.resolveRecruitment(
          workflow: workflow,
          state: s,
        )
      : const <PublicDemoMissionStatusEntry>[];

  void _openMissionScreen() {
    final missions = PublicDemoMissionResolver.resolve(
      workflow: workflow,
      state: s,
    );
    final recruitmentMissions = _recruitmentMissions;
    // Phase 2: acknowledges the current chain "front" so the AppBar badge
    // (see [_missionBadgeVisible]) clears for this exact progress state —
    // it reappears only once the front genuinely advances again. Phase 4:
    // each chain's own front is acknowledged independently — see
    // [_recruitmentMissionBadgeAcknowledgedIndex]'s own doc for why a
    // single combined index over both chains concatenated is unsafe.
    //
    // Codex review (PR #268 P2): while the Recruitment chain is still
    // hidden (`recruitmentMissions.isEmpty`), its front index is always 0
    // regardless of real progress — acknowledging that placeholder 0 here
    // would then coincide with the chain's own genuine front-index-0 the
    // moment it first becomes visible (nothing done yet), suppressing the
    // very first just-in-time nudge. Leave the acknowledgement untouched
    // (stays whatever it was, `null` on a fresh session) while hidden;
    // only ever acknowledge a front index that reflects real content.
    setState(() {
      _missionBadgeAcknowledgedIndex = publicDemoMissionFrontIndex(missions);
      if (recruitmentMissions.isNotEmpty) {
        _recruitmentMissionBadgeAcknowledgedIndex = publicDemoMissionFrontIndex(
          recruitmentMissions,
        );
      }
    });
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (context) => PublicDemoMissionScreen(
            missions: missions,
            recruitmentMissions: recruitmentMissions,
          ),
        ),
      ),
    );
  }

  /// SES First Fun Quarter Mission System Phase 2 (Progressive Onboarding):
  /// whether the AppBar Mission icon's small badge dot should show — the
  /// chain's current front mission ([publicDemoMissionFrontIndex]) has
  /// advanced past what [_missionBadgeAcknowledgedIndex] last recorded (or
  /// the player has never opened the Mission screen this session at all).
  /// Resolved fresh from [workflow]/[s] on every build, exactly like
  /// [_openMissionScreen] itself — never a cached/stale mission list.
  bool get _missionBadgeVisible {
    final missions = PublicDemoMissionResolver.resolve(
      workflow: workflow,
      state: s,
    );
    if (_missionBadgeAcknowledgedIndex !=
        publicDemoMissionFrontIndex(missions)) {
      return true;
    }
    // Codex review (PR #268 P2): only compare the Recruitment chain's own
    // front while it is genuinely visible — while hidden,
    // `_recruitmentMissionBadgeAcknowledgedIndex` is deliberately left
    // untouched (see `_openMissionScreen`'s own doc), so comparing it
    // against `publicDemoMissionFrontIndex([])` (always 0) here would
    // read `null != 0` as "unacknowledged" and show the badge for the
    // entire April-only period before Recruitment ever exists.
    final recruitmentMissions = _recruitmentMissions;
    if (recruitmentMissions.isEmpty) return false;
    return _recruitmentMissionBadgeAcknowledgedIndex !=
        publicDemoMissionFrontIndex(recruitmentMissions);
  }

  /// Read-only view of [_game]'s finance side. Never assigned directly —
  /// see [_game].
  PublicDemoState get s => _game.state;

  /// Read-only view of [_game]'s workflow side. Never assigned directly —
  /// see [_game].
  PublicDemoWorkflowState get workflow => _game.workflow;

  /// FIRST-FUN-YEAR P0 (cash-shortage truth): the next monthly close's
  /// forecast entry — [PublicDemoCashForecast.forecast]'s own first
  /// projected month, read-only. This is the single fact
  /// [PublicDemoCashShortageCard] and the "資金不足を確認" dialog
  /// ([_showCashShortageExplanation]) both read to state whether the next
  /// close actually recovers; neither recomputes a forecast of its own, so
  /// the two surfaces can never disagree.
  ///
  /// `null` only when [s.isCloseBlocked] — there genuinely is no further
  /// close ahead (fiscal year completed, or an already-terminal financial
  /// status); [PublicDemoFinancialStatus.cashShortage] itself is never
  /// close-blocked, so this is always non-null while the shortage card and
  /// dialog can actually render.
  PublicDemoCashForecastMonth? get _nextCloseForecastEntry =>
      PublicDemoCashForecast.forecast(
        state: s,
        workflow: workflow,
      ).months.firstOrNull;

  /// HOME-RUNTIME-READ-1: the read-only HOME dashboard projection, derived
  /// on demand from the authoritative aggregate this widget owns ([_game],
  /// via its finance-side view [s]).
  ///
  /// Deliberately a getter and never a [State] field: it is evaluated only
  /// while [build] is constructing the tree, so what HOME renders is always
  /// a projection of the state of *that* build. The existing
  /// `setState(() => _game = ...)` -> rebuild path is therefore also the
  /// entire refresh mechanism — no snapshot is stored anywhere to go stale,
  /// nothing has to be kept in sync, and this cannot become a second source
  /// of truth for cash, revenue, or headcount.
  ///
  /// [HomeDashboardDisplayData.fromPublicDemoState] takes only
  /// [PublicDemoState]: [workflow] (and with it applicants/pre-entry facts)
  /// is never passed to it, and neither [_game] nor any command on it ever
  /// leaves this widget.
  HomeDashboardDisplayData get _homeDashboardData =>
      HomeDashboardDisplayData.fromPublicDemoState(
        s,
        assignedRates: _game.billingRates,
      );

  /// HOME-RUNTIME-2B — the Office Stage's read-only projection.
  ///
  /// Deliberately a *separate* projection from [_homeDashboardData] rather
  /// than three more fields on it. `HomeDashboardDisplayData
  /// .fromPublicDemoState` takes only a [PublicDemoState] by design, and
  /// that narrowness is load-bearing: it is why HOME structurally cannot
  /// see an applicant, a pre-entry stage, or a financial verdict. Employee
  /// *names* are a workflow fact, so folding them into that projection
  /// would have meant widening its input to the whole workflow — paying
  /// for a picture with the boundary HOME-RUNTIME-2A and 2C both rest on.
  ///
  /// So this follows the shape 2C already established for
  /// [_recommendedActionSlot] instead: the owner, which legitimately holds
  /// both halves of the aggregate, resolves the display here while [build]
  /// runs and injects the finished value. Read-only in both directions —
  /// it reads authoritative state and returns a value object, and nothing
  /// it produces is written back to [_game], persisted, or ranked.
  ///
  /// The roster is [PublicDemoWorkflowState.engineers] verbatim, in its own
  /// order. That list *is* the company's employees: `withJoinedEngineers`
  /// appends each applicant to it as they join, so reading it needs no
  /// union with the applicant pool and cannot disagree with the headcount
  /// the KPI above already shows.
  ///
  /// No assignment status is read, deliberately — see the note at the top
  /// of `home_office_stage_display.dart` for why a per-employee
  /// 参画/待機 claim cannot be made from this layer without either
  /// contradicting the KPI or reconciling three authorities that are
  /// Assignment/Domain's to reconcile.
  ///
  /// HOME-COMPACT-1B.4: [employeeCount]/[waitingCount] are the exact same
  /// figures [_homeDashboardData]'s KPI already reads
  /// (`.totalEmployeeCount`/`.waitingEmployeeCount`) — passed straight
  /// through, never recomputed here — so the Office Stage's own aggregate
  /// summary line cannot disagree with the KPI row above it.
  ///
  /// Issue #122: [employeeCount] reads [HomeDashboardDisplayData
  /// .totalEmployeeCount] (engineers + the one 総務/general-affairs
  /// employee), not `state.engineerCount` alone — this chip is labeled 社員
  /// (the whole company), the same label the KPI's totalEmployeeCount tile
  /// uses, so it must state the same real total rather than an
  /// engineer-only count under that label. [waitingCount] is unaffected:
  /// the 総務 employee is not part of the assigned/waiting engineer
  /// concept, so `engineersWaiting` still names exactly who it always did.
  ///
  /// SES HOME Final Visual Match (structural pass): each member's [status]
  /// is [_officeStageStatusFor], which reads `engineer.stage` — the same
  /// single authority the 社員 tab's own `engineerStatus(engineer)` badge
  /// reads — except for the one case (POST-HOME-FREEZE Small-UX-Fix) where
  /// an `ordered` engineer already appears in [_currentlyAssignedEngineerIds]
  /// and would otherwise show a stale '翌月参画予定' for a project they have
  /// already joined. See [_officeStageStatusFor]'s own doc, and
  /// [HomeOfficeStageMember.status]'s own doc for why this is a different,
  /// safe fact from the 参画/待機 aggregate this getter's own doc above
  /// already explains the Office Stage must never restate.
  HomeOfficeStageDisplay get _officeStageDisplay => HomeOfficeStageDisplay(
    members: [
      for (final engineer in workflow.engineers)
        HomeOfficeStageMember(
          id: engineer.id,
          name: engineer.name,
          portraitAssetPath: homeOfficeStagePortraitFor(engineer.id),
          status: _officeStageStatusFor(engineer),
        ),
    ],
    employeeCount: _homeDashboardData.totalEmployeeCount,
    waitingCount: s.engineersWaiting,
  );

  /// SES POST-HOME-FREEZE Small-UX-Fix: an `ordered` engineer already
  /// counted into [_currentlyAssignedEngineerIds] — the existing SSOT for
  /// "currently on a project", the same one the cash-forecast advice filter
  /// above and the training card already read — has actually joined their
  /// project. [engineerStatus]'s '翌月参画予定' is stale for that one case,
  /// so the Office Stage reports the truthful '参画中' instead.
  ///
  /// Deliberately local to the Office Stage, not a change to [engineerStatus]
  /// itself: the 社員 tab's own badge (`ec`'s `badge(engineerStatus(e))`) and
  /// the SkillSheet sheet keep showing the raw pipeline stage untouched, and
  /// no new domain authority is introduced — this only re-reads the same
  /// [workflow.assignedEngineerIds] fact [_currentlyAssignedEngineerIds]
  /// already exposes.
  String _officeStageStatusFor(PublicDemoEngineerSales engineer) {
    if (engineer.stage == PublicDemoSalesStage.ordered &&
        _currentlyAssignedEngineerIds.contains(engineer.id)) {
      return '参画中';
    }
    // SES First Fun Quarter AI Replay Audit #2 P1-2 Fresh Audit fix: an
    // applicant who joins already carrying a pre-entry order becomes an
    // engineer at `PublicDemoSalesStage.waiting`
    // ([PublicDemoEngineerSales.fromApplicant] never inherits the
    // applicant's own pipeline stage) in the very same close that
    // [PublicDemoWorkflowState.assignOrderedForMay] also adds them to the
    // assignment roster — see that method's own doc for this exact
    // "stage == waiting alone does not mean not currently on a project"
    // case, already documented above [_cashForecastAdvice]. The `if` above
    // only ever matched `stage == ordered`, so this genuinely-participating
    // new joiner fell through to the stale `engineerStatus(engineer)` raw
    // waiting label (待機/研修が必要) here, while the 社員 tab's own
    // 参画中案件 section (`activeProjectStatusCard`, gated purely on
    // assignment membership, never `stage`) already showed 参画中 for the
    // same person — the exact HOME/社員タブ mismatch the audit reported.
    // [_hasActiveAssignmentDespiteWaitingStage] reads the same
    // `_currentlyAssignedEngineerIds` fact this method already reads, plus
    // the existing [PublicDemoAssignment.nextOrderStatus] field, to tell
    // this case apart from the one other way a `waiting` engineer can be
    // "currently assigned" — [PublicDemoWorkflowState.endAssignment]'s own
    // documented pre-July "row kept, stage reset to waiting" release, whose
    // precondition guarantees `nextOrderStatus == notOffered` on that row.
    // No new domain authority, cache, or persisted field — assignment start
    // conditions and `PublicDemoWorkflowState.endAssignment` are unchanged.
    if (engineer.stage == PublicDemoSalesStage.waiting &&
        _hasActiveAssignmentDespiteWaitingStage(engineer.id)) {
      return '参画中';
    }
    return engineerStatus(engineer);
  }

  /// Shared by [_officeStageStatusFor] (HOME) and [_employeeStatusDisplayFor]
  /// (社員タブ/SkillSheet) — see the P1-2 Fresh Audit fix note on
  /// [_officeStageStatusFor] for why this exists and which two real cases it
  /// tells apart. Not HOME-owned code (mirrors [_currentlyAssignedEngineerIds]
  /// itself, already shared the same way), so both surfaces reading it is
  /// exactly "the same authoritative assignment/status", never a second,
  /// independently-invented one.
  bool _hasActiveAssignmentDespiteWaitingStage(String engineerId) {
    if (!_currentlyAssignedEngineerIds.contains(engineerId)) return false;
    final assignment = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    return assignment != null &&
        assignment.nextOrderStatus != PublicDemoNextOrderStatus.notOffered;
  }

  /// Issue #148 Phase 1B.3 — connects the existing confirmed-information
  /// cash forecast ([PublicDemoCashForecast], PR #153) through the existing
  /// presentation/advice layer ([PublicDemoCashStatusPresentation],
  /// [PublicDemoCashAdviceSelector], both PR #154) into the one guidance
  /// slot HOME already has: the Navigator card. This never recomputes a
  /// forecast, a safety threshold, or an advice eligibility rule of its own
  /// — every fact below is read verbatim from those three already-tested
  /// pure models. This getter's only job is turning their already-decided
  /// output into the `HomeNavigatorAdvice` HOME already knows how to
  /// render, and deciding *when* it should take that slot over the normal
  /// next-action guidance.
  ///
  /// Deliberately suppressed whenever [PublicDemoState.financialStatus] is
  /// not [PublicDemoFinancialStatus.normal]: once an actual shortage,
  /// bankruptcy, or March cash-shortage failure has happened, it already has
  /// its own strong, pre-existing lead — [PublicDemoCashShortageCard], the
  /// bankruptcy terminal card, and (inside this very Navigator) the
  /// existing `cashShortageResponse` recommended-action candidate emitted
  /// in [_recommendedActionCandidates]'s own P0 block. Showing this
  /// forecast-based advice on top of any of those would be exactly the
  /// duplicate strong cash lead Issue #148 Phase 1B.3 forbids. This getter
  /// exists for the *preventive* window before any of that happens, while
  /// [PublicDemoState.financialStatus] is still `normal` — the one case
  /// none of those existing leads cover.
  HomeNavigatorAdvice? get _cashForecastAdvice {
    if (s.financialStatus != PublicDemoFinancialStatus.normal) return null;
    final forecast = PublicDemoCashForecast.forecast(
      state: s,
      workflow: workflow,
    );
    final cashStatus = PublicDemoCashStatusPresentation.fromForecast(forecast);
    if (cashStatus.status != PublicDemoCashStatus.shortage) return null;
    final shortageMonth = cashStatus.shortageMonth;
    if (shortageMonth == null) return null;

    final shortageEntry = forecast.months
        .where((month) => month.month == shortageMonth)
        .firstOrNull;
    // "根拠となる短い数値" (Issue #148 Phase 1B.3 acceptance criteria): the
    // forecast's own projected closing cash for the shortage month, never a
    // separately recomputed figure.
    final evidence = shortageEntry == null
        ? null
        : '${publicDemoMonthLabel(shortageMonth)}末の現預金見込み '
              '${formatYen(shortageEntry.closingCash)}';
    final message = '${publicDemoMonthLabel(shortageMonth)}に資金がマイナスになる見込みです。';

    // Codex review (PR #159, P2): an applicant who won a pre-entry order
    // joins as an engineer at [PublicDemoSalesStage.waiting]
    // (`withJoinedEngineers`) in the very same close that
    // `assignOrderedForMay` also adds them to the assignment roster — so
    // `stage == waiting` alone does not mean "not currently on a project".
    // [PublicDemoCashAdviceSelector.select] only reads `stage`, so passing
    // it the raw [workflow] could surface an already-assigned engineer as
    // the advice target: confirming their SkillSheet or starting their
    // training would either be a silent no-op (the aggregate's own guards
    // reject re-advancing an assigned engineer) or push them back into the
    // sales pipeline for a project they are already on.
    //
    // [workflow.assignedEngineerIds] is the existing SSOT for "currently on
    // a project" (already used the same way by this screen's own training
    // card and P2-fix month-6/Recovery filters — see
    // `_currentlyAssignedEngineerIds`'s own doc). Excluding those engineers
    // from the pool the selector sees — rather than discarding whatever
    // single candidate it happens to return — lets it fall through to the
    // next genuinely eligible waiting/skillSheet engineer on its own, with
    // no change to its selection logic or order. If none remain, it
    // returns `null` exactly as it already does when no candidate exists,
    // which the existing `candidate == null` branch below already renders
    // safely (no CTA bound to a fabricated action).
    final assignedEngineerIds = workflow.assignedEngineerIds(month: s.month);
    final adviceWorkflow = assignedEngineerIds.isEmpty
        ? workflow
        : PublicDemoWorkflowState(
            applicants: workflow.applicants,
            engineers: [
              for (final engineer in workflow.engineers)
                if (!assignedEngineerIds.contains(engineer.id)) engineer,
            ],
          );
    final candidate = PublicDemoCashAdviceSelector.select(
      cashStatus: cashStatus,
      workflow: adviceWorkflow,
      state: s,
    );
    if (candidate == null) {
      // A forecasted shortage with no currently valid next action (see
      // PublicDemoCashAdviceSelector's own doc for when this happens) still
      // states the reason; its only safe CTA is the existing finance-detail
      // tab switch, never a fabricated command.
      return HomeNavigatorAdvice(
        title: 'ひよりからのご案内',
        message: message,
        explanation: evidence == null
            ? '資金計画を確認し、支出や営業状況を見直しましょう。'
            : '$evidence。資金計画を確認し、支出や営業状況を見直しましょう。',
        semantic: HomeNavigatorAdviceSemantic.caution,
        ctaLabel: '資金計画を確認する',
        onCtaPressed: () => _switchTab(_accountingTabIndex),
      );
    }

    final name = _engineerName(candidate.employeeId);
    // Only [confirmSkillSheet] needs the full engineer object (to open the
    // SkillSheet sheet the same way the production button does); the other
    // two existing bound handlers already take a bare id.
    final skillSheetEngineer =
        candidate.actionType == PublicDemoAdviceActionType.confirmSkillSheet
        ? _engineerById(candidate.employeeId)
        : null;
    final (ctaLabel, headline, onPressed) = switch (candidate.actionType) {
      PublicDemoAdviceActionType.confirmSkillSheet => (
        'スキルシートを確認',
        '$nameのスキルシートを確認',
        skillSheetEngineer == null
            ? null
            : () => unawaited(_openSkillSheetReview(skillSheetEngineer)),
      ),
      PublicDemoAdviceActionType.startInternalTraining => (
        '研修する',
        '$nameの社内研修',
        () => _selectInternalTraining(candidate.employeeId),
      ),
      PublicDemoAdviceActionType.beginSelling => (
        '営業を開始',
        '$nameの営業を開始',
        () => _beginSelling(candidate.employeeId),
      ),
    };
    // The engineer backing a confirmSkillSheet candidate could not be
    // resolved (should not happen — see the doc above — but this never
    // renders a CTA with no bound action rather than assume it cannot).
    if (onPressed == null) {
      return HomeNavigatorAdvice(
        title: 'ひよりからのご案内',
        message: message,
        explanation: evidence,
        semantic: HomeNavigatorAdviceSemantic.caution,
      );
    }

    return HomeNavigatorAdvice(
      title: 'ひよりからのご案内',
      headline: headline,
      message: message,
      explanation: evidence == null
          ? null
          : '$evidence。次の一手として$nameの対応を進めましょう。',
      semantic: HomeNavigatorAdviceSemantic.caution,
      ctaLabel: ctaLabel,
      onCtaPressed: onPressed,
    );
  }

  /// Looks up an engineer by id in [workflow.engineers], or `null` if none
  /// matches. Mirrors [_assignmentForOrNull]'s own loop-based shape.
  PublicDemoEngineerSales? _engineerById(String engineerId) {
    for (final engineer in workflow.engineers) {
      if (engineer.id == engineerId) return engineer;
    }
    return null;
  }

  /// Section 6 ("今月の重要タスク") — up to the three fixed, truthful items
  /// specified for PUBLIC-DEMO-HOME-UI-3A, each built only from an
  /// already-authoritative, always-defined int this screen already reads
  /// for the compact KPI / finance summary. No priority, deadline, or
  /// progress percentage is invented for any of them (see
  /// [PublicDemoImportantTaskItem]'s own doc for why the category chip is
  /// neutral rather than a priority claim).
  ///
  /// PUBLIC-DEMO-HOME-UI-3A P2 fix (PR #150 review): the 営業/採用 rows are
  /// now each gated on [homeImportantTaskHasEligibleAction] — the same
  /// [_recommendedActionCandidates] authority the Recommended Action slot
  /// itself uses — so HOME never advertises a "対応する" CTA into a section
  /// with no matching eligible action left in it (a terminal/completed
  /// month, or a month where that pipeline is genuinely exhausted). 資金計画
  /// is never gated the same way: viewing the finance summary is not an
  /// action that becomes illegal, only a tab switch to a surface that
  /// always renders (会計).
  List<PublicDemoImportantTaskItem> get _importantTasks {
    final data = _homeDashboardData;
    final candidates = _recommendedActionCandidates;
    return [
      if (homeImportantTaskHasEligibleAction(
        s,
        candidates,
        _salesTaskActionKinds,
      ))
        PublicDemoImportantTaskItem(
          title: '営業活動を進める',
          fact: '営業残: ${data.salesRemaining}回',
          category: '営業',
          ctaLabel: '対応する',
          // PR #172 Codex review: this row's own eligible kind can be an
          // existing employee's own card (社員) or an assignment's (営業) —
          // see [_switchToEligibleSalesDestination]'s own doc.
          onPressed: _switchToEligibleSalesDestination,
        ),
      if (homeImportantTaskHasEligibleAction(
        s,
        candidates,
        _recruitmentTaskActionKinds,
      ))
        PublicDemoImportantTaskItem(
          title: '採用・面談に対応する',
          fact: '待機: ${data.waitingEmployeeCount}名',
          category: '採用',
          ctaLabel: '対応する',
          // _recruitmentTaskActionKinds is entirely the applicant funnel
          // (`ac(i)`) plus the recruitment-media button — both always on
          // 営業 — so this destination is never ambiguous, unlike the 営業
          // row above.
          onPressed: () => _switchTab(_salesTabIndex),
        ),
      PublicDemoImportantTaskItem(
        title: '資金計画を確認する',
        fact: '今月の固定費: ${formatYen(_financeSummary.fixedCosts)}',
        category: '資金',
        ctaLabel: '確認する',
        onPressed: () => _switchTab(_accountingTabIndex),
      ),
    ];
  }

  /// The finance summary is a display of values the existing finance and
  /// payroll authorities already produced. The latest close owns the
  /// historical payroll/fixed-cost figures; before the first close, the
  /// established baseline constants are the only figures available.
  ///
  /// SES-FIRST-FUN-YEAR-UI-PHASE-1: this used to also carry cash, revenue,
  /// pendingRevenue, and a shortage/bankruptcy `warning` string — all three
  /// figures already render every build in the compact KPI
  /// (`PublicDemoHomeDashboardSection` -> `KpiSection.compact`), and the
  /// warning duplicated `PublicDemoCashShortageCard`/the bankruptcy
  /// terminal card, both composed above this section. Trimmed to
  /// payroll/fixedCosts, the two figures the KPI does not carry.
  PublicDemoFinanceSummaryModel get _financeSummary {
    final latest = s.latestMonthlyCashFlow;
    return PublicDemoFinanceSummaryModel(
      payroll:
          latest?.salaryPaid ??
          PublicDemoSalary.laborCostFor(
            PublicDemoSalary.initialTotalMonthlySalary,
          ),
      fixedCosts:
          latest?.fixedCostsPaid ?? PublicDemoSalary.otherMonthlyFixedCost,
      // SES ACCOUNTING-UI-PHASE-1 (Fresh Audit label-truthfulness fix): see
      // PublicDemoFinanceSummaryModel.isSettled's own doc — this is the same
      // null-check this getter already made to choose the baseline
      // fallback, not a new fact.
      isSettled: latest != null,
    );
  }

  /// The month-end shortcut is a second mount of the existing, already-bound
  /// month-close handler. It never enters Recommended Action selection and
  /// disappears when the existing finance authority blocks further closes.
  PublicDemoMonthlyPrimaryCtaModel? get _monthlyPrimaryAction {
    if (s.isCloseBlocked) return null;
    return switch (s.month) {
      4 => PublicDemoMonthlyPrimaryCtaModel(
        label: '4月を終了して5月へ',
        description: '今月の対応を終えたら、月末処理へ進みます。',
        enabled: true,
        onPressed: () => unawaited(april()),
      ),
      5 => PublicDemoMonthlyPrimaryCtaModel(
        label: '5月を終了して6月へ',
        description: '今月の対応を終えたら、月末処理へ進みます。',
        enabled: true,
        onPressed: () => unawaited(may()),
      ),
      6 => PublicDemoMonthlyPrimaryCtaModel(
        label: '6月を終了して7月へ',
        description: '今月の対応を終えたら、月末処理へ進みます。',
        enabled: true,
        onPressed: () => unawaited(june()),
      ),
      7 => PublicDemoMonthlyPrimaryCtaModel(
        label: '7月を終了して8月へ',
        description: _summerBonusDecisionRequired
            ? '夏季賞与が未決定です。タップすると決定画面が開きます。'
            : '夏季賞与の決定が完了しました。月末処理へ進みます。',
        enabled: true,
        onPressed: () => unawaited(july()),
      ),
      >= 8 && <= 14 => PublicDemoMonthlyPrimaryCtaModel(
        label: '${publicDemoMonthLabel(s.month)}を終了して翌月へ',
        description: '今月の収支を確定し、翌月へ進みます。',
        enabled: true,
        onPressed: () => unawaited(closeOrdinaryMonth()),
      ),
      15 => PublicDemoMonthlyPrimaryCtaModel(
        label: '3月を終了して第1期を完了',
        description: '今期最後の収支を確定します。',
        enabled: true,
        onPressed: () => unawaited(closeOrdinaryMonth()),
      ),
      _ => null,
    };
  }

  /// PUBLIC-DEMO-HOME-UI-3B: switches which tab body [build] constructs.
  /// This is the single mechanism behind the bottom-navigation destinations,
  /// every quick-access item, the Navigator card's secondary route, and the
  /// 営業/採用/資金計画 important-task rows — none of them scroll an anchor
  /// inside a shared list any more; each genuinely changes which tab surface
  /// is current. A no-op when [index] is already selected, so re-tapping the
  /// current tab never triggers an extra rebuild.
  void _switchTab(int index) {
    if (_selectedTabIndex == index) return;
    setState(() => _selectedTabIndex = index);
  }

  /// PUBLIC-DEMO-HOME-UI-3B FIX (PR #172 Codex review): the 営業 important-
  /// task row, quick access's 案件・営業 icon, and the Navigator card's
  /// secondary "他の行動を確認する" route used to switch to 営業
  /// unconditionally. That is wrong whenever the only eligible
  /// sales-pipeline candidate is an existing employee's own card — e.g. a
  /// fresh April game, where Sato's SkillSheet確認 is the sole eligible
  /// action and lives on 社員 (`ec(i)`, see [_employeeTabSalesActionKinds]'s
  /// own doc) — because 営業 renders no card at all until May/June, so the
  /// player lands on a blank tab despite an action being genuinely
  /// available.
  ///
  /// This reads the same real, already-legal candidates
  /// [_recommendedActionCandidates] already computes (never a new
  /// eligibility rule) and switches to 社員 whenever any of them is an
  /// employee-pipeline action, falling back to 営業 otherwise (assignment/
  /// project continuation, the applicant funnel, recruitment media).
  /// Preferring 社員 when both a 社員-side and a 営業-side action are
  /// simultaneously eligible is a deliberate, simple tie-break — it matches
  /// the review's own suggested fix ("route employee-pipeline actions to
  /// 社員") and never sends the player to an empty tab in either case.
  void _switchToEligibleSalesDestination() {
    final hasEmployeeTabAction = _recommendedActionCandidates.any(
      (candidate) =>
          _employeeTabSalesActionKinds.contains(candidate.action.kind),
    );
    _switchTab(hasEmployeeTabAction ? _employeesTabIndex : _salesTabIndex);
  }

  void _openDevMenuSection() {
    if (!_isDevMenuExpanded) setState(() => _isDevMenuExpanded = true);
    _switchTab(_menuTabIndex);
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    unawaited(
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      ),
    );
  }

  /// Bottom nav (section 8) `onDestinationSelected`. PUBLIC-DEMO-HOME-UI-3B:
  /// each index now switches to a real tab surface via [_switchTab] — no
  /// index scrolls a HOME anchor any more. Re-tapping ホーム while it is
  /// already the selected tab scrolls that tab back to its top instead
  /// (the same convenience the old index-0 behavior gave), rather than
  /// being a no-op.
  void _handleBottomNavSelection(int index) {
    if (index == _homeTabIndex && _selectedTabIndex == _homeTabIndex) {
      _scrollToTop();
      return;
    }
    _switchTab(index);
  }

  Future<void> _showNotifications() async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('public-demo-notifications-dialog'),
        title: const Text('お知らせ'),
        content: const Text('現在お知らせはありません。'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }

  Future<void> _openRecruitmentMedia() async {
    final selected = await showModalBottomSheet<PublicDemoRecruitmentMedium>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _RecruitmentMediaSheet(state: s),
    );
    if (!mounted || selected == null) return;

    // WORKFLOW-STATE-1 §14/§15, WORKFLOW-STATE-1AB FIX3 P1-2: cash and the
    // generated applicants commit together as one atomic aggregate — "cash
    // spent, applicants missing" and "applicants created, cash not spent"
    // are both impossible outcomes of this call. `result.aggregate` is the
    // only way to obtain the committed outcome, and it is one root, not a
    // separately-committable state/workflow pair.
    final result = _game.recruit(selected);
    if (!result.isSuccess) {
      final message = switch (result.status) {
        PublicDemoRecruitmentTransactionStatus.insufficientCash =>
          '現預金が不足しているため利用できません。',
        PublicDemoRecruitmentTransactionStatus.alreadyUsedThisMonth =>
          '今月はすでに求人媒体を利用しています。',
        PublicDemoRecruitmentTransactionStatus.generationFailed =>
          '応募者を用意できませんでした。もう一度お試しください。',
        PublicDemoRecruitmentTransactionStatus.blockedByFinancialShortage =>
          '資金繰りが悪化しているため、求人媒体を利用できません。',
        PublicDemoRecruitmentTransactionStatus.success => '',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      return;
    }
    _commitAggregate(result.aggregate!);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('応募者${result.generatedApplicants.length}名を追加しました。'),
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    // FIRST-FUN-YEAR P1 (Issue #229): the Opening Context replaces HOME
    // entirely (no AppBar/bottom nav) until dismissed — never true while
    // [_isRestoring] (both are only ever set together, in
    // [_restoreAggregate]/[_restartGame]), so this never races the restore
    // spinner above.
    if (_showOpening) {
      return PublicDemoOpeningContextScreen(
        startingCash: PublicDemoState.aprilStart().cash,
        monthlyFixedCost: PublicDemoSalary.baselineMonthlyExpenses,
        founders: [
          for (final engineer in publicDemoInitialEngineers)
            PublicDemoOpeningFounder(
              name: engineer.name,
              summary: engineer.summary,
            ),
        ],
        onStart: _acknowledgeOpeningContext,
      );
    }
    final navigatorAdvice = _compactedForShortage(
      navigatorAdviceFor(_recommendedActionSlot),
    );
    return Theme(
      data: Theme.of(c).copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: _publicDemoFilledButtonStyle(c),
        ),
      ),
      child: Scaffold(
        // Section 1: menu affordance + centered title + notification
        // affordance. PUBLIC-DEMO-HOME-UI-3A relocates the build/deploy
        // identity (BuildInfoLabel) out of the header — it now lives inside
        // the collapsed "開発・テストメニュー" card
        // (_publicDemoTestControlsCard), the compact developer/test surface
        // the issue asks for, so it no longer visually competes with the
        // gameplay header.
        appBar: AppBar(
          leading: IconButton(
            key: const Key('public-demo-app-bar-menu'),
            icon: const Icon(Icons.menu),
            tooltip: '開発・テストメニュー',
            onPressed: _openDevMenuSection,
          ),
          title: const Text('S.E.S. Public Demo 0.1'),
          actions: [
            // SES First Fun Quarter Mission System Phase 1 (Fresh Audit §9
            // Option E / Implementation Plan §3.5): a HOME-Freeze-safe entry
            // point — the AppBar is Scaffold-level chrome, not HOME content,
            // and this button adds no new bottom-nav destination. Reads
            // [workflow]/[s] read-only, exactly like every other getter this
            // build() already consults; opening the Mission screen commits
            // nothing.
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  key: const Key('public-demo-app-bar-mission'),
                  icon: const Icon(Icons.flag_outlined),
                  tooltip: 'ミッション',
                  onPressed: _openMissionScreen,
                ),
                // Phase 2 Mission-visibility nudge (see
                // [_missionBadgeVisible]'s own doc) — a small dot, never a
                // modal, so it never interrupts the current screen.
                if (_missionBadgeVisible)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: IgnorePointer(
                      child: Container(
                        key: const Key('public-demo-app-bar-mission-badge'),
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            IconButton(
              key: const Key('public-demo-app-bar-notifications'),
              icon: const Icon(Icons.notifications_outlined),
              tooltip: 'お知らせ',
              onPressed: () => unawaited(_showNotifications()),
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          key: const Key('public-demo-bottom-nav'),
          // Section 8: PUBLIC-DEMO-HOME-UI-3B — real logical tab surfaces.
          // [selectedIndex] now tracks [_selectedTabIndex], the same field
          // [build] reads below to decide which tab body to construct, so
          // the highlighted destination and the rendered content can never
          // disagree. Tapping a destination only ever calls [_switchTab]
          // (via [_handleBottomNavSelection]) — never a gameplay command —
          // so selecting a tab cannot itself mutate [_game].
          selectedIndex: _selectedTabIndex,
          onDestinationSelected: _handleBottomNavSelection,
          destinations: const [
            NavigationDestination(
              key: Key('public-demo-nav-home'),
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'ホーム',
            ),
            NavigationDestination(
              key: Key('public-demo-nav-employees'),
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: '社員',
            ),
            NavigationDestination(
              key: Key('public-demo-nav-sales'),
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront),
              label: '営業',
            ),
            NavigationDestination(
              key: Key('public-demo-nav-accounting'),
              icon: Icon(Icons.account_balance_outlined),
              selectedIcon: Icon(Icons.account_balance),
              label: '会計',
            ),
            NavigationDestination(
              key: Key('public-demo-nav-menu'),
              icon: Icon(Icons.menu_outlined),
              selectedIcon: Icon(Icons.menu),
              label: 'メニュー',
            ),
          ],
        ),
        body: Stack(
          children: [
            AbsorbPointer(
              absorbing: _isRestoring || _isRestarting,
              child: SafeArea(
                // PUBLIC-DEMO-HOME-UI-3B: only the selected tab's widget
                // subtree is ever constructed — a tab that is not selected
                // is not merely painted-over or excluded from hit-testing,
                // it is simply not built. This is what makes "HOME no
                // longer contains the full employee detail/training list"
                // (etc.) a structural fact rather than a visual one.
                child: switch (_selectedTabIndex) {
                  _employeesTabIndex => _buildEmployeesTab(c),
                  _salesTabIndex => _buildSalesTab(c),
                  _accountingTabIndex => _buildAccountingTab(c),
                  _menuTabIndex => _buildMenuTab(c),
                  _ => _buildHomeTab(c, navigatorAdvice),
                },
              ),
            ),
            if (_isRestoring)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0xDFFFFFFF),
                  child: Center(
                    child: Column(
                      key: Key('public-demo-restoring'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 12),
                        Text('セーブデータを確認中…'),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecruitmentMediaCard extends StatelessWidget {
  const _RecruitmentMediaCard({required this.state, required this.onPressed});

  final PublicDemoState state;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final used = !state.canUseRecruitmentMediaInMonth(state.month);
    return PublicDemoSalesCard(
      key: const Key('public-demo-recruitment-media-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.campaign_outlined,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '候補者を追加募集',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('現預金 ${formatYen(state.cash)}'),
          const SizedBox(height: 8),
          FilledButton.tonal(
            key: const Key('public-demo-open-recruitment-media'),
            onPressed: used ? null : onPressed,
            child: Text(used ? '今月は利用済み' : '求人媒体を選ぶ'),
          ),
          if (used)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('求人媒体は月に1回までです。', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

class _RecruitmentMediaSheet extends StatelessWidget {
  const _RecruitmentMediaSheet({required this.state});

  final PublicDemoState state;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('求人媒体を選ぶ', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('現在の現預金 ${formatYen(state.cash)}'),
            const SizedBox(height: 12),
            for (final medium in PublicDemoRecruitmentMedium.values)
              _RecruitmentMediumOption(state: state, medium: medium),
          ],
        ),
      ),
    ),
  );
}

class _RecruitmentMediumOption extends StatelessWidget {
  const _RecruitmentMediumOption({required this.state, required this.medium});

  final PublicDemoState state;
  final PublicDemoRecruitmentMedium medium;

  @override
  Widget build(BuildContext context) {
    final affordable = state.cash >= medium.cost;
    final label = medium == PublicDemoRecruitmentMedium.free
        ? '無料求人'
        : 'エンジニア求人';
    final description = medium == PublicDemoRecruitmentMedium.free
        ? '費用をかけずに募集'
        : '費用をかけて候補を増やす';
    final unavailable = !affordable ? '現預金が不足しています。' : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(
              '費用: ${formatYen(medium.cost)} / 応募: '
              '${PublicDemoRecruitmentSeason.applicantCountFor(medium, state.month)}名',
            ),
            Text(description),
            if (medium.cost > 0)
              Text('利用後の現預金: ${formatYen(state.cash - medium.cost)}'),
            if (unavailable != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(unavailable, style: const TextStyle(fontSize: 12)),
              ),
            const SizedBox(height: 8),
            FilledButton(
              key: Key('public-demo-recruitment-medium-${medium.name}'),
              onPressed: affordable
                  ? () => Navigator.pop(context, medium)
                  : null,
              child: const Text('この方法で募集する'),
            ),
          ],
        ),
      ),
    );
  }
}
