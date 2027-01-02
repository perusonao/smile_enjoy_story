import '../../app/purchase/full_version_controller.dart';
import '../../game/public_demo/public_demo_age.dart';
import '../../game/public_demo/public_demo_settlement.dart';
import '../../game/public_demo/public_demo_exact_man.dart';
import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import '../../app/browser_trial.dart';
import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_annual_income.dart';
import '../../game/public_demo/public_demo_enterprise_value.dart';
import '../../game/public_demo/public_demo_founding_loan.dart';
import '../../game/public_demo/public_demo_hiyori.dart';
import '../../game/public_demo/public_demo_assignment.dart';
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
import '../../game/public_demo/public_demo_monthly_growth.dart';
import '../../game/public_demo/public_demo_monthly_report_snapshot.dart';
import '../../game/public_demo/public_demo_play_mode_result.dart';
import '../../game/public_demo/public_demo_project_generator.dart';
import '../../game/public_demo/public_demo_recovery.dart';
import '../../game/public_demo/public_demo_recruitment.dart';
import '../../game/public_demo/public_demo_recruitment_interview.dart';
import '../../game/public_demo/public_demo_recruitment_medium.dart';
import '../../game/public_demo/public_demo_recruitment_season.dart';
import '../../game/models/recruitment_interview.dart';
import '../../game/public_demo/public_demo_sales.dart';
import '../../game/public_demo/public_demo_salary.dart';
import '../../game/public_demo/public_demo_satisfaction.dart';
import '../../game/public_demo/public_demo_state.dart';
import '../../game/public_demo/public_demo_employee_condition.dart';
import '../../game/public_demo/public_demo_financial_status.dart';
import '../../game/public_demo/public_demo_reputation.dart';
import '../../game/public_demo/public_demo_bonus.dart';
import '../../game/public_demo/public_demo_summer_bonus_plan.dart';
import '../../game/public_demo/public_demo_workflow_state.dart';
import '../../game/persistence/public_demo_guide_store.dart';
import '../../game/public_demo/public_demo_money_outlook.dart';
import '../../game/persistence/public_demo_opening_marker.dart';
import '../../game/persistence/public_demo_save_service.dart';
import '../../presentation/home/models/home_office_stage_display.dart';
import '../../presentation/home/models/home_navigator_display.dart';
import '../../presentation/home/models/home_recommended_action.dart';
import '../../presentation/build_info.dart';
import '../asset_paths.dart';
import '../theme.dart';
import '../widgets/labels.dart';
import 'frame/public_demo_value_breakdown.dart';
import 'frame/public_demo_decision_sheet.dart';
import 'frame/public_demo_departed.dart';
import 'frame/public_demo_referral.dart';
import 'frame/public_demo_face.dart';
import 'frame/public_demo_glossary.dart';
import 'frame/public_demo_decisions.dart';
import '../../game/public_demo/public_demo_management_state.dart';
import '../../game/public_demo/public_demo_story_event.dart';
import 'frame/public_demo_carry_list.dart';
import 'frame/public_demo_decision_agenda.dart';
import 'frame/public_demo_decision_groups.dart';
import 'frame/public_demo_return_day_decisions.dart';
import 'frame/public_demo_decision_queue.dart';
import 'frame/public_demo_forced_sales.dart';
import 'frame/public_demo_office_decisions.dart';
import 'frame/public_demo_milestone_dialog.dart';
import 'frame/public_demo_privacy_decisions.dart';
import 'frame/public_demo_contract_work_decisions.dart';
import 'frame/public_demo_rescue.dart';
import '../../game/public_demo/public_demo_in_house.dart';
import 'public_demo_full_version_sheet.dart';
import 'public_demo_in_house_card.dart';
import 'public_demo_in_house_sheet.dart';
import 'public_demo_privacy_card.dart';
import 'public_demo_contract_work_card.dart';
import '../../game/public_demo/public_demo_referral.dart';
import '../../game/public_demo/public_demo_welfare.dart';
import 'frame/public_demo_frame_display.dart';
import 'frame/public_demo_editor_sheet.dart';
import 'frame/public_demo_earning_sheet.dart';
import 'frame/public_demo_org_chart.dart';
import 'frame/public_demo_nurture_board.dart';
import 'frame/public_demo_watch_view.dart';
import 'frame/public_demo_frame_widgets.dart';
import 'frame/public_demo_guide.dart';
import 'frame/public_demo_guide_widgets.dart';
import '../../game/public_demo/public_demo_client_book.dart';
import '../../game/public_demo/public_demo_contract.dart';
import '../../game/public_demo/public_demo_contract_period.dart';
import '../../game/public_demo/public_demo_assignment_pricing.dart';
import '../../game/public_demo/public_demo_interview_decisive_work.dart';
import '../../game/public_demo/public_demo_interview_game.dart';
import '../../game/public_demo/public_demo_interview_review.dart';
import 'frame/public_demo_client_result_view.dart';
import 'frame/public_demo_interview_game_view.dart';
import 'frame/public_demo_interview_review_view.dart';
import 'frame/public_demo_join_offer_view.dart';
import 'frame/public_demo_hiring_interview_view.dart';
import 'frame/public_demo_one_on_one_view.dart';
import 'frame/public_demo_dispatch_board.dart';
import 'frame/public_demo_home_view.dart';
import '../../game/public_demo/public_demo_contract_work.dart';
import 'frame/public_demo_cash_road.dart';
import 'frame/public_demo_money_sheet.dart';
import 'frame/public_demo_sales_decisions.dart';
import 'frame/public_demo_accounting_view.dart';
import 'public_demo_mode_select_screen.dart';
import 'frame/public_demo_client_directory.dart';
import 'frame/public_demo_client_strip.dart';
import 'frame/public_demo_people_cards.dart';
import 'frame/public_demo_person_profile.dart';
import 'frame/public_demo_person_profile_view.dart';
import 'frame/public_demo_reputation_sheet.dart';
import 'frame/public_demo_news_view.dart';
import 'frame/public_demo_return_day_view.dart';
import 'public_demo_event_dialog.dart';
import 'public_demo_opening_context_screen.dart';
import 'public_demo_accounting_visual.dart';
import 'public_demo_candidate_skill_sheet_sheet.dart';
import 'public_demo_cash_shortage_card.dart';
import 'public_demo_employee_status_resolver.dart';
import 'public_demo_employee_visual.dart';
import 'public_demo_growth_result_card.dart';
import 'public_demo_home_presentation_components.dart';
import 'public_demo_interview_result_dialog.dart';
import 'public_demo_management_panel.dart';
import 'public_demo_matching_screen.dart';
import 'public_demo_menu_visual.dart';
import 'public_demo_month_guard_warning_dialog.dart';
import 'public_demo_monthly_cash_flow_card.dart';
import 'public_demo_monthly_report_dialog.dart';
import 'frame/public_demo_people_decision_specs.dart';
import 'frame/public_demo_portraits.dart';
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
import 'public_demo_bonus_assessment_sheet.dart';
import 'public_demo_year_end_display_data.dart';
import 'public_demo_trial_limit_notice.dart';
import 'public_demo_year_end_result_card.dart';
import '../../game/public_demo/public_demo_numbers.dart';
import 'frame/public_demo_toast.dart';
import 'frame/public_demo_person_name.dart';
import 'public_demo_browser_trial.dart';

part 'public_demo_screen_frame.dart';
part 'public_demo_screen_commands.dart';
part 'public_demo_screen_month_flow.dart';
part 'public_demo_screen_rescue.dart';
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
    evaluationScore >= 60 ? '評価：採用基準を満たしています' : '評価：採用基準を下回っています';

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
  /// 第3.5段階: 社員・営業・会計タブの「詳しい操作」への入口は画面から
  /// なくした。第2段階までの操作を確かめる既存テストだけがこれを true に
  /// して入口を出す（製品では常に false）。
  @visibleForTesting
  static bool legacyTabDetailsForTesting = false;

  /// 序盤の強制イベント（Owner決定 2026-12-19）: 最初の2人の提案・面談を、
  /// 選ぶまで閉じられない判断で出す（製品では常に true）。強制より後の
  /// 任意の提案・面談の流れを確かめる既存テストだけが false にする.
  @visibleForTesting
  static bool forcedSalesEventsForTesting = true;

  /// ガイドがオフでも出す、受託案件・自社開発の解放の告知（2026-12-22。製品
  /// では常に true）。ほかの機能を確かめる既存テストは、告知の吹き出しが
  /// 下のボタンに重なるので false にする。告知そのものは
  /// unlock_announcement_test.dart がオンにして確かめる.
  @visibleForTesting
  static bool standaloneUnlockNoticeForTesting = true;

  /// 月末の資金ショート（Owner決定 2026-12-20）の判断シート・ゲームオーバー画面を
  /// 自動で開くか. テストが「判断待ちの盤面」そのものを画面で確かめたいときだけ
  /// false にする（製品では常に true）.
  @visibleForTesting
  static bool rescueEventForTesting = true;

  /// 開発・テストメニュー（4月からやり直す等）を出すか。公開版（release ビルド）
  /// では隠し、デバッグ実行か `--dart-define=SES_DEV_MENU=true` のときだけ出す
  /// （Owner決定 2026-12-20）。テストから上書きできる.
  static bool? devMenuVisibleForTesting;
  static bool get devMenuVisible =>
      devMenuVisibleForTesting ??
      (kDebugMode || const bool.fromEnvironment('SES_DEV_MENU'));

  const PublicDemo01PlaceholderScreen({
    super.key,
    this.buildInfo,
    this.saveService = const PublicDemoSaveService(),
    this.openingMarker = const PublicDemoOpeningMarker(),
    this.debugSeed,
    this.guideStore,
    this.modeSelect,
    this.fullVersion,
  });

  /// 製品版の購入状態. 課金が使えないビルド（Web など）とテストの既定は null
  /// で、購入の入口を出さない.
  final FullVersionController? fullVersion;

  /// 製品版3モード: 新しく始めるとき遊び方を選ぶ画面を出すか. null なら
  /// 製品版を購入済みか、製品版ビルド（[PublicDemoGuideStore.productBuild]）
  /// のときだけ出す. 未購入の体験版は出さず、今までどおり1年目から始まる.
  final bool? modeSelect;

  /// 1年目のガイドの設定（オン/オフと初めての判断の案内）. null なら
  /// 何も保存しない既定（ガイドはオフ）で、既存のテストの画面はそのまま。
  /// `main.dart` は [PublicDemoGuideStore.persistent] を渡す.
  final PublicDemoGuideStore? guideStore;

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

  /// 第3段階: ひよりの1行を開いているか（予告と翻訳の数行）.
  bool _hiyoriExpanded = false;

  /// 社員・営業・会計タブで、第2段階までの詳しい操作を出しているか。
  /// 第3.5段階で画面からの入口はなくした（旧画面への遷移を全廃）。
  /// 第2段階までのテストだけが [PublicDemo01PlaceholderScreen
  /// .legacyTabDetailsForTesting] で開く。
  bool _tabDetails = false;

  /// 第3.5段階: ホームの「次にやること」から来た案件（営業タブで橙の縁）.
  String? _highlightProjectId;

  /// 第3段階: 判断シートで「見送る／様子を見る」を選んだ判断（"月:id"）.
  final Set<String> _dismissedDecisionKeys = {};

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

  /// 製品版3モード: 遊び方の選択を出している間 true.
  bool _showModeSelect = false;

  /// 購入のあと、遊んでいる途中で遊び方の選択を開いた（今の会社へ戻れる）.
  bool _modeSelectOverGame = false;

  /// 序盤の強制イベント（Owner決定 2026-12-19）: 実行中 true（二重に開かない）.
  bool _forcedSalesBusy = false;

  /// 序盤の強制イベントの確認を、次のフレームの後に予約済みか.
  bool _forcedSalesScheduled = false;

  /// 月末の資金ショートの判断（緊急融資かゲームオーバーか）を出している間 true
  /// （二重に開かない）.
  bool _rescueBusy = false;

  /// 締めの直後にゲームオーバーになったばかりで、ゲームオーバー画面をまだ
  /// 出していない. 読み込んだ終了済みのセーブでは立てない（ホームの終了
  /// カードだけを出す）.
  bool _gameOverPending = false;

  bool get _modeSelectEnabled =>
      widget.modeSelect ??
      (PublicDemoGuideStore.productBuild ||
          (widget.fullVersion?.isOwned ?? false));

  /// 購入の入口（設定タブ・年度結果）を出すか.
  bool get _fullVersionEntryVisible =>
      widget.fullVersion != null && !PublicDemoGuideStore.productBuild;

  /// 年度結果に購入の入口を出すのは、未購入で体験版を終えたときだけ.
  bool get _upgradeOfferVisible =>
      _fullVersionEntryVisible &&
      !widget.fullVersion!.isOwned &&
      s.playMode.isTrial;

  void _onFullVersionChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _openFullVersion() async {
    final controller = widget.fullVersion;
    if (controller == null) return;
    final chooseMode = await showPublicDemoFullVersionSheet(
      context,
      controller,
    );
    if (!mounted || !chooseMode || _isRestoring || _isRestarting) return;
    setState(() {
      _showModeSelect = true;
      _modeSelectOverGame = true;
    });
  }

  void _closeModeSelect() {
    setState(() {
      _showModeSelect = false;
      _modeSelectOverGame = false;
    });
  }

  /// 遊んでいる途中の選び直し: 今の会社が消えるので確認してから始める.
  Future<void> _confirmModeSwitch(PublicDemoPlayMode mode) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('public-demo-mode-switch-dialog'),
        title: Text('「${mode.label}」を始めますか？'),
        content: const Text('今の会社の進行と保存データは消え、1年目4月から新しく始まります。'),
        actions: [
          TextButton(
            key: const Key('public-demo-mode-switch-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const Key('public-demo-mode-switch-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('始める'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _restartGame(nextMode: mode);
  }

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

  /// 1年目のガイド（Owner決定 2026-12-17）: オン/オフ・出し終えた初めての
  /// 判断・直前に見送られた面談の理由（画面だけの状態）.
  late final PublicDemoGuideStore _guideStore =
      widget.guideStore ?? PublicDemoGuideStore();
  bool _guideEnabled = false;

  Set<String> _guideSeenTips = {};

  /// 判断の「今月の必須／任意・繰越」の記録（画面だけの状態）.
  final PublicDemoAgendaLedger _agendaLedger = PublicDemoAgendaLedger();
  late final PublicDemoAgendaStore _agendaStore = PublicDemoAgendaStore(
    persistent: _guideStore.persistent,
  );

  /// 直前の締めの入金の内訳（締める直前の見込みから。月末の経営結果に出す）.
  List<PublicDemoMoneyShare> _closedIncomeShares = const [];

  /// 締めた月の、待機の人の人件費（締める直前の盤面から控える）.
  int _closedWaitingLabor = 0;

  /// 今月の締めの、先月との売上の差の内訳.
  List<PublicDemoSalesDifferenceLine> _closedSalesDifference = const [];
  int _closedPreviousRevenue = 0;
  String? _guideFailureLine;

  /// 解放の告知で、設定タブを入口のカードまで送り終えた鍵（1回だけ送る）.
  String? _guideScrolledTo;

  @override
  void initState() {
    super.initState();
    // Applies widget.debugSeed (QA/E2E/test-only) before _restoreAggregate
    // can possibly replace this with a save's own persisted runSeed —
    // matching every other new-game/restart call site's `_game =
    // PublicDemoAggregate.initial(runSeed: widget.debugSeed)` below.
    _game = PublicDemoAggregate.initial(runSeed: widget.debugSeed);
    widget.fullVersion?.addListener(_onFullVersionChanged);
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
    // 保存データがない＝新しいゲーム. ガイドは既定（オン）から始める.
    if (restored == null) {
      await _guideStore.startNewRun();
      await _agendaStore.save(null);
    }
    final guide = await _guideStore.load();
    final agenda = await _agendaStore.load();
    // 購入済みの記録を読んでから、遊び方の選択を出すか決める.
    await widget.fullVersion?.start().timeout(
      const Duration(milliseconds: 1200),
      onTimeout: () {},
    );
    if (!mounted) return;
    setState(() {
      _game =
          restored ?? PublicDemoAggregate.initial(runSeed: widget.debugSeed);
      _isRestoring = false;
      _showOpening = showOpening;
      _showModeSelect = restored == null && _modeSelectEnabled;
      _guideEnabled = guide.enabled;
      _guideSeenTips = guide.seenTips;
      _agendaLedger.decode(agenda);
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
  /// 製品版3モード: 選んだ遊び方で新しい周回を始める（1年目の中身は同じ）.
  void _selectPlayMode(PublicDemoPlayMode mode) {
    if (!mounted) return;
    setState(() {
      _game = PublicDemoAggregate.start(
        runSeed: widget.debugSeed,
        playMode: mode,
      );
      _showModeSelect = false;
    });
  }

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
    // 保存データがない＝新規開始は、本番の入口なら毎回、挨拶と会社の状況を
    // 先に見せる（端末の「見た」記録は見ない）。テスト・E2Eの既定マーカー
    // だけは出さない.
    return widget.openingMarker.showsOnFreshStart;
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
    // 月末の資金ショート: 今回の変更でゲームオーバーになったら、ゲームオーバー
    // 画面を出す印を立てる（読み込んだ終了済みのセーブでは立たない）.
    if (!_game.state.isFinanciallyTerminal &&
        next.state.isFinanciallyTerminal) {
      _gameOverPending = true;
    }
    // 押すものがない解放の告知は、出した月だけにする（2026-12-25）.
    final waitTip = next.state.month != _game.state.month
        ? _guideHint?.tipKey
        : null;
    // この変更で月を締めたら、締める前の見込みから入金の内訳を控える.
    if (next.state.latestMonthlyCashFlow?.month !=
        _game.state.latestMonthlyCashFlow?.month) {
      _closedIncomeShares =
          _game.moneyOutlook?.incomeThisMonthShares ?? const [];
      _closedWaitingLabor = PublicDemoFrameDisplay.waitingLaborOf(_game);
      _closedSalesDifference = _game.salesDifferenceAfter(next);
      _closedPreviousRevenue = _game.state.latestMonthlyCashFlow?.revenue ?? 0;
    }
    setState(() => _game = next);
    if (waitTip != null && PublicDemoGuide.waitKeys.contains(waitTip)) {
      _markGuideTipSeen(waitTip);
    }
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
      proposableWaitingCount: snapshot.waitingEngineers
          .where(
            (e) =>
                PublicDemoSalesDecisions.recommendedProjectFor(_game, e.id) !=
                null,
          )
          .length,
      // 製品版3モード: 年度末の結果1行と、遊び方の最後の月.
      runEndMonth: s.runEndMonth,
      yearEndSummary:
          PublicDemoPlayModeResult.yearEndLine(s, closedMonth) ??
          (closedMonth == s.runEndMonth || s.isFinanciallyTerminal
              ? PublicDemoPlayModeResult.finalLine(
                  s,
                  _game.enterpriseValue.value,
                )
              : null),
      // お金の見込み統一: 見込み／実績／差 of the month just closed.
      renewalLines: [
        for (final event in _game.management.eventsFor(closedMonth))
          if (event.kind == PublicDemoManagementEventKind.renewal) event.text,
      ],
      rateChangeLines: [
        for (final event in _game.management.eventsFor(closedMonth))
          if (event.kind == PublicDemoManagementEventKind.rateChange)
            event.text,
      ],
      clientAlertLines: [
        for (final event in _game.management.eventsFor(closedMonth))
          if (event.kind == PublicDemoManagementEventKind.clientBankruptcy)
            event.text,
      ],
      reputationLines: [
        for (final event in _game.management.eventsFor(closedMonth))
          if (event.kind == PublicDemoManagementEventKind.reputation)
            PublicDemoReputation.parseMove(event.text)?.oneLine ?? event.text,
      ],
      lostApplicantLines: [
        for (final event in _game.management.eventsFor(closedMonth))
          if (event.kind == PublicDemoManagementEventKind.story &&
              PublicDemoClientBook.isLostToOtherLine(event.text))
            event.text,
      ],
      incomeShares: _closedIncomeShares,
      waitingLabor: _closedWaitingLabor,
      salesDifference: _closedSalesDifference,
      previousRevenue: _closedPreviousRevenue,
      money: switch (_game.latestMoneyResult) {
        final money? when money.actual.month == closedMonth => money,
        _ => null,
      },
    );
    await showPublicDemoMonthlyReportSheet(context, data);
    // 自社開発（Owner決定 2026-12-21）: リリースの月は、結果を知らせる.
    if (mounted) await _showInHouseRelease(closedMonth);
    // 月末の資金ショート（Owner決定 2026-12-20）: 月次レポートを閉じたら、
    // 融資かゲームオーバーかの判断（強制）を出す. レポートが開いている間は
    // 開けないので、ここで引き継ぐ.
    if (mounted && (_game.isRescuePending || _gameOverPending)) {
      await _runRescueEvent();
    }
    // 2026-12-20 テストプレイ: 3月の経営結果を閉じたら、年度結果を出す
    // （以前はホームへ戻るだけで、結果も月を進めるボタンもなく行き止まりだった）.
    if (mounted && s.fiscalYearCompleted && !s.isFinanciallyTerminal) {
      await _showYearEndResult();
    }
  }

  /// 年度結果（1年の推移・企業価値・方針の振り返り）と、次の行動.
  /// ホームの「年度結果を見る」ボタンからも開ける（再読み込みしても同じ）.
  Future<void> _showYearEndResult() {
    final choice = _game.management.storyChoiceFor(
      PublicDemoStoryEventKind.yearEnd.key,
    );
    final option = choice == null
        ? null
        : PublicDemoStoryEvent.optionFor(
            PublicDemoStoryEventKind.yearEnd,
            choice,
          );
    return showPublicDemoYearEndSheet(
      context,
      data: PublicDemoYearEndDisplayData.fromPublicDemoState(s),
      enterpriseValue: _game.enterpriseValue,
      // 来期の方針は1年目の3月にだけ選ぶ（2年目以降の結果には出さない）.
      policyLine: option == null || s.year > 1 ? null : '来期の方針：${option.label}',
      isReplaying: _isRestarting,
      onReplay: _confirmRestartFromApril,
      onUpgrade: _upgradeOfferVisible
          ? () => unawaited(_openFullVersion())
          : null,
      limitNotice: publicDemoTrialLimitNotice(s.playMode),
      onContinue: _game.canContinueToNextYear ? _continueToNextYear : null,
      onNextTerm: _game.canContinueToNextYear ? null : _confirmStartNextTerm,
      nextTermLabel: s.playMode.label,
      replayLabel: _modeSelectEnabled ? '遊び方を選び直す' : '4月からもう一度',
      termNumber: s.year,
    );
  }

  /// Read-only view of [_game]'s finance side. Never assigned directly —
  /// see [_game].
  PublicDemoState get s => _game.state;

  /// Read-only view of [_game]'s workflow side. Never assigned directly —
  /// see [_game].
  PublicDemoWorkflowState get workflow => _game.workflow;

  /// FIRST-FUN-YEAR P0 (cash-shortage truth): the next monthly close's
  /// forecast entry — [PublicDemoMoneyCommands.cashForecast]'s own first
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
      _game.cashForecast().months.firstOrNull;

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

  /// Looks up an engineer by id in [workflow.engineers], or `null` if none
  /// matches. Mirrors [_assignmentForOrNull]'s own loop-based shape.
  PublicDemoEngineerSales? _engineerById(String engineerId) {
    for (final engineer in workflow.engineers) {
      if (engineer.id == engineerId) return engineer;
    }
    return null;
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
      final month when month == s.runEndMonth =>
        PublicDemoMonthlyPrimaryCtaModel(
          label: s.playMode.isProduct
              ? '3月を終了して${s.year}年目を完了'
              : '3月を終了して第1期を完了',
          description: s.playMode.isGoal
              ? '年度末の企業価値が目標に届けば達成です。'
              : s.playMode.isProduct
              ? '最後の年の収支を確定します。'
              : publicDemoTrialLimitNotice(s.playMode) != null
              ? '体験版の最後の月です。締めると年度結果が出て、2年目へは進めません。'
              : '今期最後の収支を確定します。',
          enabled: true,
          onPressed: () => unawaited(closeOrdinaryMonth()),
        ),
      // 製品版3モード: 年度の途中の3月は締めて次の年の4月へ.
      final month when PublicDemoCalendar.isFiscalYearEnd(month) =>
        PublicDemoMonthlyPrimaryCtaModel(
          label: '3月を終了して${s.year + 1}年目へ',
          description: s.playMode.isGoal
              ? '年度末の企業価値が目標に届けば、ここで達成です。'
              : '1年の結果を確かめ、次の年へ進みます。',
          enabled: true,
          onPressed: () => unawaited(closeOrdinaryMonth()),
        ),
      final month when month >= 8 && month < s.runEndMonth =>
        PublicDemoMonthlyPrimaryCtaModel(
          // 公開版4〜9月検証: 4〜7月と同じく「N月を終了してM月へ」に揃える.
          label:
              '${publicDemoMonthLabel(s.month)}を終了して'
              '${publicDemoMonthLabel(s.month + 1)}へ',
          description: '今月の収支を確定し、翌月へ進みます。',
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
          '現金が不足しているため利用できません。',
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
      ).showSnackBar(publicDemoSnackBar(content: Text(message)));
      return;
    }
    _commitAggregate(result.aggregate!);
    ScaffoldMessenger.of(context).showSnackBar(
      publicDemoSnackBar(
        content: Text('応募者${result.generatedApplicants.length}名を追加しました。'),
      ),
    );
  }

  /// 画面にあるトーストの数（[PublicDemoToastSlot] が場所を空ける）.
  final ValueNotifier<int> _toastsVisible = ValueNotifier(0);

  @override
  void dispose() {
    widget.fullVersion?.removeListener(_onFullVersionChanged);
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
    if (_showModeSelect) {
      return PublicDemoModeSelectScreen(
        onSelect: _modeSelectOverGame
            ? (mode) => unawaited(_confirmModeSwitch(mode))
            : _selectPlayMode,
        onBack: _modeSelectOverGame ? _closeModeSelect : null,
      );
    }
    if (_showOpening) {
      return PublicDemoOpeningContextScreen(
        startingCash: PublicDemoState.aprilStart().cash,
        monthlyFixedCost: PublicDemoSalary.baselineMonthlyExpenses,
        founders: [
          for (final engineer in publicDemoInitialEngineers)
            PublicDemoOpeningFounder(
              id: engineer.id,
              name: engineer.name,
              summary: engineer.summary,
            ),
        ],
        onStart: _acknowledgeOpeningContext,
        guideEnabled: _guideEnabled,
        onGuideChanged: _setGuideEnabled,
        productModeLabel: s.playMode.isProduct ? s.playMode.label : null,
      );
    }
    _rememberPortraitNames();
    _scheduleForcedSales();
    final tabBody = switch (_selectedTabIndex) {
      _employeesTabIndex => _buildEmployeesTab(c),
      _salesTabIndex => _buildSalesTab(c),
      _accountingTabIndex => _buildAccountingTab(c),
      _menuTabIndex => _buildMenuTab(c),
      _ => _buildNewHomeTab(c),
    };
    // 件数の数え方: ホームの「今月の必須」と同じ、必須のカードの数
    // （2026-12-28: 任意・繰越はホームの別の入口に出す）.
    final pendingBadge = _requiredGroups.length;
    return PublicDemoToastScope(
      visible: _toastsVisible,
      child: Theme(
      data: Theme.of(c).copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: _publicDemoFilledButtonStyle(c),
        ),
        // 2026-12-22: トーストは下のナビのすぐ上＝ひよりの一言の帯だけに出す
        // （上に出すと現金の帯や最初のカードに、下に伸びるとカードや月末
        // ボタンに重なった）。高さは帯に収める（[PublicDemoToast]）.
        snackBarTheme: PublicDemoToast.theme,
      ),
      child: Scaffold(
        // 再設計 第3段階: AppBar（メニュー・ミッション・お知らせ）は廃止。
        // 上部バー（月・現金と来月末見込み・今月の行動・⚙）が常駐フレームの一番上。
        bottomNavigationBar: NavigationBar(
          key: const Key('public-demo-bottom-nav'),
          height: PublicDemoFrameMetrics.bottomTabHeight,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          // ⚙（設定）を開いている間は、どのタブも選ばれていない見た目にせず
          // ホームを示す。タブを押せばそのタブへ戻る。
          selectedIndex: _selectedTabIndex == _menuTabIndex
              ? _homeTabIndex
              : _selectedTabIndex,
          onDestinationSelected: _handleBottomNavSelection,
          // ラベルは常に出ているので、同じ文字の吹き出し（Tooltip）は出さない。
          // タブの上に出て、すぐ上のガイドの文に重なる（2027-01-02）.
          destinations: [
            NavigationDestination(
              key: const Key('public-demo-nav-home'),
              tooltip: '',
              icon: Badge(
                key: const Key('public-demo-nav-home-badge'),
                isLabelVisible: pendingBadge > 0,
                label: Text('$pendingBadge'),
                child: const Icon(Icons.home_outlined),
              ),
              selectedIcon: Badge(
                key: const Key('public-demo-nav-home-badge'),
                isLabelVisible: pendingBadge > 0,
                label: Text('$pendingBadge'),
                child: const Icon(Icons.home),
              ),
              label: 'ホーム',
            ),
            const NavigationDestination(
              key: Key('public-demo-nav-employees'),
              tooltip: '',
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: '社員',
            ),
            const NavigationDestination(
              key: Key('public-demo-nav-sales'),
              tooltip: '',
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront),
              label: '営業',
            ),
            const NavigationDestination(
              key: Key('public-demo-nav-accounting'),
              tooltip: '',
              icon: Icon(Icons.account_balance_outlined),
              selectedIcon: Icon(Icons.account_balance),
              label: '会計',
            ),
          ],
        ),
        body: Stack(
          children: [
            AbsorbPointer(
              absorbing: _isRestoring || _isRestarting,
              child: SafeArea(
                // PUBLIC-DEMO-HOME-UI-3B: only the selected tab's widget
                // subtree is ever constructed.
                child: _buildFrameBody(c, tabBody),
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
                  '応募者を追加募集',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('現金 ${formatYen(state.cash)}'),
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
            Text('現在の現金 ${formatYen(state.cash)}'),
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
    final affordable = publicDemoCanAfford(state.cash, medium.cost);
    final label = medium == PublicDemoRecruitmentMedium.free
        ? '無料求人'
        : 'エンジニア求人';
    final description = medium == PublicDemoRecruitmentMedium.free
        ? '費用をかけずに募集'
        : '費用をかけて候補を増やす';
    final unavailable = !affordable ? '現金が不足しています。' : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(
              '費用：${formatYen(medium.cost)} / 応募：'
              '${PublicDemoRecruitmentSeason.applicantCountFor(medium, state.month)}名',
            ),
            Text(description),
            if (medium.cost > 0) ...[
              Text('利用後の現金：${formatYen(state.cash - medium.cost)}'),
              const Text('費用は今すぐ支払い'),
            ],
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
