import 'dart:math' show max;

import '../../domain/generation/applicant_distribution.dart';
import '../../domain/generation/name_pool.dart';
import '../../domain/models/career_history_entry.dart';
import '../../domain/models/gender.dart';
import '../../domain/models/project.dart';
import '../../domain/models/sales_profile.dart' show EmployeeAbility, Industry;
import '../models/client_interview.dart';
import '../models/recruitment_interview.dart';
import 'public_demo_cash_forecast.dart';
import 'public_demo_client_bankruptcy.dart';
import 'public_demo_age.dart';
import 'public_demo_assignment.dart';
import 'public_demo_assignment_pricing.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_enterprise_value.dart';
import 'public_demo_exact_man.dart';
import 'public_demo_fiscal_close_id.dart';
import 'public_demo_founder_follow_up.dart';
import 'public_demo_interview.dart';
import 'public_demo_interview_game.dart';
import 'public_demo_internal_training_transaction.dart';
import 'public_demo_matching_proposal.dart';
import 'public_demo_monthly_close.dart';
import 'public_demo_office.dart';
import 'public_demo_partner_staff.dart';
import 'public_demo_foreign.dart';
import 'public_demo_contract_work.dart';
import 'public_demo_privacy_cert.dart';
import 'public_demo_offer_candidate.dart';
import 'public_demo_position.dart';
import 'public_demo_pre_entry_offer.dart';
import 'public_demo_project_generator.dart';
import 'public_demo_project_interview.dart';
import 'public_demo_raise_transaction.dart';
import 'public_demo_recovery.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_recruitment_candidate_generator.dart';
import 'public_demo_recruitment_interview.dart';
import 'public_demo_recruitment_medium.dart';
import 'public_demo_sales.dart';
import 'public_demo_sales_review.dart';
import 'public_demo_salary_offer.dart';
import 'public_demo_state.dart';
import 'public_demo_bonus.dart';
import 'public_demo_bonus_reserve.dart';
import 'public_demo_summer_bonus_payment.dart';
import 'public_demo_annual_income.dart';
import 'public_demo_summer_bonus_plan.dart';
import 'public_demo_workflow_state.dart';
import 'public_demo_candidate_archetype.dart';
import 'public_demo_client_book.dart';
import 'public_demo_client_catalog.dart';
import 'public_demo_client_slots.dart';
import 'public_demo_company_trip.dart';
import '../../domain/models/programming_language.dart';
import 'public_demo_contract.dart';
import 'public_demo_contract_period.dart';
import 'public_demo_contract_talks.dart';
import 'public_demo_client_contacts.dart';
import 'public_demo_life_events.dart';
import 'public_demo_hiyori.dart';
import 'public_demo_industry_news.dart';
import 'public_demo_milestones.dart';
import 'public_demo_troubles.dart';
import 'public_demo_month_label.dart';
import 'public_demo_employee_traits.dart';
import 'public_demo_editor.dart';
import 'public_demo_nurture.dart';
import 'public_demo_first_ask.dart';
import 'public_demo_hiring_interview.dart';
import 'public_demo_one_on_one_game.dart';
import 'public_demo_raise.dart';
import 'public_demo_referral.dart';
import 'public_demo_retirement.dart';
import 'public_demo_rng.dart';
import 'public_demo_management_state.dart';
import 'public_demo_price_tier.dart';
import 'public_demo_salary.dart';
import 'public_demo_salary_finance.dart';
import 'public_demo_money_outlook.dart';
import 'public_demo_monthly_cash_flow.dart';
import 'public_demo_sales_rep.dart';
import 'public_demo_satisfaction.dart';
import 'public_demo_team_project.dart';
import 'public_demo_story_event.dart';
import 'public_demo_random_event.dart';
import 'public_demo_rate_negotiation.dart';
import 'public_demo_reputation.dart';
import 'public_demo_return_day.dart';
import 'public_demo_recruitment_season.dart';
import 'public_demo_sales_applicant.dart';
import 'public_demo_sales_team.dart';
import 'public_demo_skill_sheet_padding.dart';
import 'public_demo_welfare.dart';
import 'public_demo_in_house.dart';
import 'public_demo_organization.dart';
import 'public_demo_organization_effects.dart';
import '../../domain/models/engineer.dart' show defaultEmployeeMorale;
import 'public_demo_numbers.dart';

export 'public_demo_pre_entry_offer.dart';

part 'public_demo_aggregate_organization.dart';
part 'public_demo_aggregate_management.dart';
part 'public_demo_aggregate_news.dart';
part 'public_demo_aggregate_client_book.dart';
part 'public_demo_aggregate_offers.dart';
part 'public_demo_aggregate_money.dart';
part 'public_demo_aggregate_office.dart';
part 'public_demo_aggregate_traits.dart';
part 'public_demo_aggregate_return_day.dart';
part 'public_demo_aggregate_sales_review.dart';
part 'public_demo_aggregate_continue.dart';
part 'public_demo_aggregate_partner.dart';
part 'public_demo_aggregate_welfare.dart';
part 'public_demo_aggregate_referral.dart';
part 'public_demo_aggregate_retirement.dart';
part 'public_demo_aggregate_privacy.dart';
part 'public_demo_aggregate_in_house.dart';
part 'public_demo_aggregate_contract_work.dart';
part 'public_demo_aggregate_contract_talks.dart';
part 'public_demo_aggregate_troubles.dart';
part 'public_demo_aggregate_life.dart';
part 'public_demo_aggregate_contacts.dart';
part 'public_demo_aggregate_hiyori.dart';
part 'public_demo_aggregate_milestones.dart';
part 'public_demo_aggregate_sales_team.dart';
part 'public_demo_aggregate_editor.dart';
part 'public_demo_aggregate_nurture.dart';
part 'public_demo_aggregate_hiring.dart';
part 'public_demo_aggregate_one_on_one.dart';
part 'public_demo_aggregate_bonus.dart';
part 'public_demo_aggregate_slots.dart';
part 'public_demo_aggregate_foreign.dart';
part 'public_demo_aggregate_departure.dart';
part 'public_demo_aggregate_sales_difference.dart';

/// The single authoritative Public Demo 0.1 root (WORKFLOW-STATE-1AB
/// FIX3/FIX4): atomically owns both finance/monthly-close facts ([state])
/// and workflow facts ([workflow]) as one unit.
///
/// FIX2 still let a caller obtain [PublicDemoState]/[PublicDemoWorkflowState]
/// as two independently-committable values — a recruitment
/// `onCommitted(state, workflow)` callback that a caller could apply only
/// one half of, a `closeMay(..., joinedApplicants: ...)` caller-chosen
/// iterable, a public `PublicDemoWorkflowState(..., assignments: ...)`
/// factory, and a zero-argument `PublicDemoApplicant.markInterviewed()`.
/// FIX3 closed all four by making this class the only place gameplay code
/// holds workflow/finance state: every authority-significant transition is
/// a method here that takes the current aggregate (`this`) and returns the
/// next one, atomically, or a result whose only way to reach the next
/// aggregate is a single field. [PublicDemo01PlaceholderScreen] keeps
/// exactly one field of this type and only ever replaces it wholesale.
///
/// FIX3's own `.restore(state:, workflow:)` factory and `withState(newState)`
/// method were themselves still public, production-reachable APIs — commenting
/// them "restore-only"/"read-only-ish" did not actually stop a caller from
/// calling them to inject an arbitrary finance state, or an arbitrary
/// (state, workflow) pair, as the authoritative aggregate (independent
/// review FIX4 finding). Both are now gone entirely. There is no
/// constructor, factory, or method anywhere on this class that accepts a
/// caller-supplied [PublicDemoState] or [PublicDemoWorkflowState] value and
/// stores it directly into [state]/[workflow] — [initial] takes no
/// parameters, and every other method computes its result strictly from
/// `this.state`/`this.workflow` plus caller-supplied identifiers/enums/ints
/// (never a whole root value). This is what makes "finance-only commit" and
/// "workflow-only commit" structurally impossible from the Public Domain
/// API, not just absent from `PublicDemo01PlaceholderScreen`'s own call
/// sites: even if a caller directly invokes a lower-level helper like
/// [PublicDemoMonthlyClose.closeMay] or [PublicDemoState.advanceToJune]
/// (both remain public — read their own docs for why that is still safe)
/// and gets back a fabricated [PublicDemoState], there is no longer any API
/// on this class through which that value could be committed as
/// authoritative.
///
/// This class also deliberately does NOT expose a generic
/// `withState(PublicDemoState Function(PublicDemoState) update)` /
/// `withWorkflow(...)`-style combinator: a caller-supplied transform can
/// simply ignore the value it is given and return an arbitrary fabricated
/// one instead (the same structural flaw FIX3 closed for
/// `PublicDemoWorkflowState.withAssignment` — see its doc), which would
/// silently reopen the very "two independently authoritative roots"
/// problem this class exists to close. Every method below is instead a
/// named, specific transition that only ever composes already-safe,
/// already-audited operations on [state]/[workflow] — never a caller
/// closure or a caller-supplied root value.
///
/// Test fixtures needing a specific intermediate aggregate state build it
/// by chaining these same real commands from [initial] — exactly as
/// production code does — never via a reconstruction shortcut this file
/// does not expose.
/// お金が足りないときの「選べない理由」. 不足の言い方は「現金が足りません」に
/// 揃え、いくら要るのかを必ず添える（[costYen] は円）.
/// 費用 [costYen] を [cash] で払えるか. 費用0円以下は現金がマイナスでも
/// 常に払える（0円の選択肢や「何もしない」で詰まないため）.
bool publicDemoCanAfford(int cash, int costYen) =>
    costYen <= 0 || cash >= costYen;

String publicDemoShortCashReason(int costYen) =>
    '現金が足りません（必要${(costYen / 10000).ceil()}万円）';

class PublicDemoAggregate {
  const PublicDemoAggregate._({required this.state, required this.workflow});

  /// Public Demo 0.1's starting aggregate. The ONLY way to obtain a
  /// [PublicDemoAggregate] without already holding one — every other
  /// instance is computed from an existing one via the command methods
  /// below. [runSeed] threads straight through to [PublicDemoState
  /// .aprilStart] (SEEDED-RNG-REUSE-1): omitted for every real player, in
  /// which case a fresh seed is drawn there; a test may inject a fixed
  /// value instead so a reproducible run doesn't depend on wall-clock time.
  factory PublicDemoAggregate.initial({int? runSeed}) => PublicDemoAggregate._(
    state: PublicDemoState.aprilStart(runSeed: runSeed),
    workflow: PublicDemoWorkflowState.initial(),
  );

  /// 製品版3モード: 新しいプレイを [playMode] で始める（体験版は
  /// [PublicDemoAggregate.initial] と同じ）.
  factory PublicDemoAggregate.start({
    int? runSeed,
    PublicDemoPlayMode playMode = PublicDemoPlayMode.trial,
  }) {
    final initial = PublicDemoAggregate.initial(runSeed: runSeed);
    return PublicDemoAggregate._(
      state: initial.state.withPlayMode(playMode),
      workflow: initial.workflow,
    );
  }

  final PublicDemoState state;
  final PublicDemoWorkflowState workflow;

  /// The stable per-playthrough seed (SEEDED-RNG-REUSE-1). Lives on [state]
  /// (not a third stored field here — this class's own doc above is
  /// explicit about atomically owning exactly [state] and [workflow], never
  /// a caller-suppliable third value) because it is itself just another
  /// already-authoritative, already-persisted fact about the current
  /// playthrough. Future independently-reproducible content streams
  /// (recruitment candidates, interviews, project generation) derive their
  /// own per-stream seed from this via `PublicDemoRng`
  /// (`public_demo_rng.dart`).
  int get runSeed => state.runSeed;

  /// CORE-GAMEPLAY Phase 4 (Random Projects): Phase 5 (Matching)'s query
  /// entry point for seeded project candidates. Purely derived from
  /// [runSeed]/[month] via [PublicDemoSeededProjectGenerator] — never
  /// stored, never read by [_validateForPersistence] (nothing here is
  /// persisted; the same call after a save/reload reproduces the exact same
  /// candidates).
  ///
  /// 序盤の選択肢を絞る（2026-12-16）: 案件は取引先の帳簿から出る（4月は
  /// 1社・2件）。[count] は旧呼び出しとの互換のためだけに残す.
  List<PublicDemoProjectCandidate> projectCandidatesForMonth(
    int month, {
    int count = PublicDemoSeededProjectGenerator.defaultSlotsPerMonth,
  }) => [
    for (final id in [
      ...state.management.clientBook.projectIdsFor(
        month,
        runSeed: runSeed,
        log: state.management.industryNews,
      ),
      // 製品版 調整1: 条件がそろうと直契約のプライム案件が出る.
      if (month == state.month && directPrimeOpen)
        PublicDemoClientBook.idFor(
          month,
          PublicDemoClientBook.directClientId,
          PublicDemoOfferKind.directPrime,
        ),
    ])
      ?PublicDemoSeededProjectGenerator.regenerate(
        runSeed: runSeed,
        projectId: id,
      ),
  ];

  /// CORE-GAMEPLAY Phase 5 (Matching Decision Gameplay): every engineer
  /// currently eligible for the matching decision flow — every engineer
  /// this workflow knows about, minus whoever [PublicDemoWorkflowState
  /// .assignedEngineerIds] already reports as actively staffed this month,
  /// and minus anyone who has already reached `clientInterviewPassed`/
  /// `ordered` (Codex P1-2 fix, PR #214): such an engineer is done with
  /// Matching for this cycle — their proposal is now permanently locked to
  /// the project they were genuinely interviewed/passed for (see
  /// [PublicDemoWorkflowState.withMatchingProposal]'s own doc), so offering
  /// them here would only ever show a "提案する" that silently does nothing.
  /// Reuses the exact same SSOT sets rather than a second "is this engineer
  /// busy" definition.
  List<PublicDemoEngineerSales> get availableEngineersForMatching {
    final assignedIds = workflow.assignedEngineerIds(month: state.month);
    return [
      for (final engineer in workflow.engineers)
        if (!assignedIds.contains(engineer.id) &&
            engineer.stage != PublicDemoSalesStage.clientInterviewPassed &&
            engineer.stage != PublicDemoSalesStage.ordered &&
            // 受託案件（2026-12-21）: 担当のあいだはSESの案件に出せない.
            !state.management.contractWork.isStaffed(
              engineer.id,
              state.month,
            ) &&
            // 自社開発（2026-12-21）: 開発のあいだも参画に出せない.
            !isInHouseDeveloper(engineer.id) &&
            // 増員の要請に出すと決まった人は、ほかに提案しない.
            staffRequestCommittedId != engineer.id)
          engineer,
    ];
  }

  /// The current proposal for [engineerId] (see
  /// [PublicDemoWorkflowState.matchingProposalFor]), or `null`.
  PublicDemoMatchingProposal? matchingProposalFor(String engineerId) =>
      workflow.matchingProposalFor(engineerId);

  /// Records the player's "提案する" decision for Phase 6 to pick up later
  /// (see [PublicDemoWorkflowState.withMatchingProposal]'s own doc for what
  /// this does and deliberately does not do). A no-op unless [engineerId]
  /// is currently available (per [availableEngineersForMatching]) and
  /// [projectId] actually names one of the candidates currently displayed
  /// for [PublicDemoState.month] (Codex P2 fix, PR #212: checking only that
  /// [PublicDemoSeededProjectGenerator.regenerate] returns non-`null` was
  /// insufficient — `regenerate` happily reconstructs a project for *any*
  /// syntactically valid `project-<month>-<slot>` id, including one from a
  /// different month or a slot index never actually offered this month, so
  /// that alone did not guarantee the id was ever something the player
  /// could have seen/selected). A caller cannot record a proposal for a
  /// fabricated project id, a different month's project, an out-of-range
  /// slot, or for an engineer already staffed elsewhere this month.
  PublicDemoAggregate proposeMatch({
    required String engineerId,
    required String projectId,
    bool padded = false,
  }) {
    final assignedIds = workflow.assignedEngineerIds(month: state.month);
    if (assignedIds.contains(engineerId) ||
        staffRequestCommittedId == engineerId) {
      return this;
    }
    if (workflow.engineers.every((engineer) => engineer.id != engineerId)) {
      return this;
    }
    final currentPoolIds = projectCandidatesForMonth(
      state.month,
    ).map((candidate) => candidate.id).toSet();
    if (!currentPoolIds.contains(projectId)) return this;
    if (proposalBlockReason(engineerId, projectId) != null) return this;
    // スキルシートの「盛り」（2026-12-17）: 帳簿の案件だけで選べる.
    final pad = padded && PublicDemoClientBook.isBookProjectId(projectId);
    // 合格オファー（2026-12-19）: 保持しているオファーの盛り・期待値の印は、
    // 追加の提案で消さない（印は1人1件なので、その間の追加の提案は盛れない）.
    final held = {for (final c in heldOffersFor(engineerId)) c.projectId};
    final current = state.management.clientBook;
    bool keeps(String? id) => id != null && held.contains(id);
    var book = current;
    if (!keeps(current.paddedSkillSheets[engineerId])) {
      book = book.withPadding(engineerId, pad ? projectId : null);
    }
    if (!keeps(current.loweredRates[engineerId])) {
      book = book.withLoweredRate(engineerId, null);
    }
    if (!keeps(current.negotiatedRates[engineerId]) &&
        !keeps(current.failedNegotiations[engineerId])) {
      book = book.withNegotiation(engineerId, null);
    }
    return _copyWith(
      state: state.withManagement(state.management.copyWith(clientBook: book)),
      workflow: workflow.withMatchingProposal(
        engineerId: engineerId,
        projectId: projectId,
        month: state.month,
      ),
    );
  }

  /// Issue #245 Finding #4, Phase 1a (Domain Foundation): every offer
  /// candidate currently held, across every engineer/project — purely
  /// additive, not read by any existing gameplay authority in this phase
  /// (see [PublicDemoWorkflowState.offerCandidates]'s own doc).
  List<PublicDemoOfferCandidate> get offerCandidates =>
      workflow.offerCandidates;

  /// The candidate for this exact `(engineerId, projectId)` pair, if one
  /// exists (see [PublicDemoWorkflowState.offerCandidateFor]).
  PublicDemoOfferCandidate? offerCandidateFor(
    String engineerId,
    String projectId,
  ) => workflow.offerCandidateFor(engineerId, projectId);

  /// Every candidate currently held for [engineerId] (see
  /// [PublicDemoWorkflowState.offerCandidatesForEngineer]) — the read
  /// surface Phase 1c's own comparison screen is built on.
  List<PublicDemoOfferCandidate> offerCandidatesForEngineer(
    String engineerId,
  ) => workflow.offerCandidatesForEngineer(engineerId);

  /// Issue #245 Finding #4, Phase 1c: the real ordered project id for
  /// [engineerId], resolved from `offerCandidates` rather than the
  /// engineer's own coarse [PublicDemoEngineerSales.genuineInterviewProjectId]
  /// (always `null` for an engineer ordered via
  /// [recordOfferCandidateOrder] — see its own doc) — the same fallback
  /// [PublicDemoWorkflowState.assignOrderedForMay]/[recoverLateYearAssignment]
  /// already use internally, exposed read-only for display callers such as
  /// `PublicDemoProjectContextResolver`.
  String? orderedOfferCandidateProjectIdFor(String engineerId) =>
      workflow.orderedOfferCandidateFor(engineerId)?.projectId;

  /// The Phase 1a analogue of [proposeMatch], validated the same way: a
  /// no-op unless [projectId] actually names one of the candidates
  /// currently displayed for [PublicDemoState.month] (the real, seeded
  /// project pool — never a fabricated or stale-month id, same Codex P2
  /// guard [proposeMatch] already applies), and unless [engineerId] names a
  /// known engineer ([PublicDemoWorkflowState.proposeOfferCandidate]'s own
  /// guard). Unlike [proposeMatch], this deliberately does NOT require
  /// [engineerId] to be currently unassigned/unavailable — Finding #4's
  /// entire point is that several candidates can be pursued for one
  /// engineer at once; that eligibility question belongs to whichever later
  /// phase wires this into real UI, not to this Phase 1a domain plumbing.
  PublicDemoAggregate proposeOfferCandidate({
    required String engineerId,
    required String projectId,
  }) {
    final currentPoolIds = projectCandidatesForMonth(
      state.month,
    ).map((candidate) => candidate.id).toSet();
    if (!currentPoolIds.contains(projectId)) return this;
    return _copyWith(
      workflow: workflow.proposeOfferCandidate(
        engineerId: engineerId,
        projectId: projectId,
        month: state.month,
      ),
    );
  }

  /// Codex review fix (PR #254 P1): the Phase 1a analogue of
  /// [recordEngineerInterviewResult], scoped to one offer candidate instead
  /// of the coarse per-engineer stage — the safe production entry point for
  /// a candidate's partner interview.
  ///
  /// [PublicDemoWorkflowState.evaluatePartnerInterviewForCandidate] itself
  /// accepts `profile`/`actualCapability` as plain parameters (it is a
  /// building block, not a production entry point — exactly like
  /// [PublicDemoWorkflowState.recordEngineerInterviewResult] itself, which
  /// this method mirrors one level down): a caller there could supply an
  /// arbitrarily favorable profile/capability with no real evaluation
  /// behind it, and no sales slot would ever be consumed. This method
  /// closes both gaps the same way [recordEngineerInterviewResult] already
  /// does for the per-engineer path: [engineerId]'s own real
  /// [PublicDemoEngineerSales.interviewProfile] and
  /// [PublicDemoEngineerRuntime.actualCapability] are the only sources ever
  /// used (never a caller-supplied profile/capability), and a real sales
  /// slot is checked and consumed before the attempt proceeds — a no-op,
  /// consuming nothing, when none remains.
  PublicDemoAggregate evaluatePartnerInterviewForCandidate({
    required String engineerId,
    required String projectId,
  }) {
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    final target = workflow.offerCandidateFor(engineerId, projectId);
    if (engineer == null || target == null) return this;
    if (target.stage != PublicDemoOfferCandidateStage.proposed &&
        target.stage != PublicDemoOfferCandidateStage.partnerInterviewFailed) {
      return this;
    }
    if (state.fiscalYearCompleted || state.salesRemaining <= 0) return this;
    return _copyWith(
      state: state.useSalesSlot(),
      workflow: workflow.evaluatePartnerInterviewForCandidate(
        engineerId: engineerId,
        projectId: projectId,
        profile: engineer.interviewProfile,
        actualCapability:
            state.runtimeForOrNull(engineerId)?.actualCapability ?? 0,
      ),
    );
  }

  /// The client-interview counterpart of
  /// [evaluatePartnerInterviewForCandidate] — same derivation contract
  /// (never a caller-supplied profile/capability), and, mirroring
  /// [recordEngineerInterviewResult]'s own client branch, consumes no sales
  /// slot (the existing 0-slot client-interview stage this phase reuses
  /// as-is).
  PublicDemoAggregate evaluateClientInterviewForCandidate({
    required String engineerId,
    required String projectId,
  }) {
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    final target = workflow.offerCandidateFor(engineerId, projectId);
    if (engineer == null || target == null) return this;
    if (target.stage != PublicDemoOfferCandidateStage.partnerInterviewPassed &&
        target.stage != PublicDemoOfferCandidateStage.clientInterviewFailed) {
      return this;
    }
    return _copyWith(
      workflow: workflow.evaluateClientInterviewForCandidate(
        engineerId: engineerId,
        projectId: projectId,
        profile: engineer.interviewProfile,
        actualCapability:
            state.runtimeForOrNull(engineerId)?.actualCapability ?? 0,
      ),
    );
  }

  /// 参画が決まっている（営業をやり直す必要がない）か.
  ///
  /// Owner実プレイ指摘 2026-12-19: 参画が決まった後も「{name}を別案件へ再営業」
  /// が出続け、押すと営業をやり直して再提案できてしまった。次のいずれかなら
  /// 再営業は案内もせず、実行もさせない（[beginSelling] も何もしない）:
  ///
  ///  * 今月の参画名簿に入っている（[PublicDemoWorkflowState
  ///    .assignedEngineerIds]）、または次の契約が受注済み（`replacementStage
  ///    == ordered`）.
  ///  * 受注済み・客先面談通過で受注待ち（社員の段階が `clientInterviewPassed`
  ///    / `ordered`）.
  ///  * 並行提案のどれかが客先面談に合格している（段階は別の案件の不合格の
  ///    ままでも、受注できる案件を手元に持っている）.
  ///  * 営業へ配置転換した（営業として働いている）.
  ///
  /// 過去に受注して契約が終わり、待機に戻った人の古い `ordered` 候補は数えない
  /// （[canProposeAdditionalOfferCandidate] の説明と同じ理由）.
  bool hasSecuredPlacement(String engineerId) {
    if (state.management.isTransferredToSales(engineerId)) return true;
    // 自社開発に回っている社員は、営業の対象ではない（2026-12-21）.
    if (isInHouseDeveloper(engineerId)) return true;
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null) return false;
    // 増員の要請に出すと決めた人（契約は今月の締めでできる）.
    if (staffRequestCommittedId == engineerId) return true;
    if (engineer.stage == PublicDemoSalesStage.clientInterviewPassed ||
        engineer.stage == PublicDemoSalesStage.ordered) {
      return true;
    }
    if (workflow.assignedEngineerIds(month: state.month).contains(engineerId)) {
      return true;
    }
    if (workflow.assignments.any(
      (a) =>
          a.engineerId == engineerId &&
          a.replacementStage == PublicDemoReplacementStage.ordered,
    )) {
      return true;
    }
    return workflow.offerCandidates.any(
      (c) =>
          c.engineerId == engineerId &&
          c.stage == PublicDemoOfferCandidateStage.clientInterviewPassed &&
          c.hasGenuineInterviewRecord,
    );
  }

  /// 営業をやり直せるか（不合格のあとの「再営業」）。参画が決まった人は不可.
  bool canResumeSelling(String engineerId) {
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null) return false;
    if (engineer.stage != PublicDemoSalesStage.partnerInterviewFailed &&
        engineer.stage != PublicDemoSalesStage.clientInterviewFailed) {
      return false;
    }
    return !hasSecuredPlacement(engineerId);
  }

  /// Issue #245 Finding #4, Phase 1c (Comparison UI): whether [engineerId]
  /// can be proposed for an ADDITIONAL project — a genuinely second (or
  /// later) parallel [PublicDemoOfferCandidate] — alongside whatever
  /// candidate(s) they already hold, via [proposeAdditionalOfferCandidate].
  ///
  /// Deliberately a NARROWER, separate eligibility check from
  /// [availableEngineersForMatching] (unchanged by this phase, per its own
  /// scope) rather than a relaxation of it: this only ever matters once an
  /// engineer is already actively pursuing sales (not `waiting`/`skillSheet`
  /// — those still funnel through the existing 営業開始/案件紹介 flow
  /// unchanged), not yet genuinely `ordered` for any project, and not
  /// already staffed this month. Never true for a `waiting`/`skillSheet`
  /// engineer, so the existing single-project onboarding flow this task's
  /// own guardrail requires ("既存の受注導線がある場合は、無理に比較操作を
  /// 増やさない") is completely unaffected — this is purely an ADDITIONAL
  /// option once a player already has a live candidate to compare against.
  ///
  /// Codex Broad Review (PR #260) Finding #2 fix: [engineer.stage] alone is
  /// the correct, sufficient "is this engineer CURRENTLY committed" signal —
  /// every real order path ([PublicDemoWorkflowState.recordOrder]/
  /// [recordOfferCandidateOrder]) sets it to [PublicDemoSalesStage.ordered]
  /// in the exact same atomic step it marks a candidate ordered, and
  /// [PublicDemoEngineerSales.releaseFromAssignment] (the sole production
  /// path back out of it, via [PublicDemoWorkflowState.endAssignment])
  /// resets it to `waiting` once a real assignment genuinely ends. An OLDER
  /// version of this method also separately checked
  /// `offerCandidatesForEngineer(...).any(ordered)` — redundant with the
  /// [engineer.stage] check above for a CURRENTLY ordered engineer, and
  /// actively WRONG for one who already completed a full order →
  /// assignment → release cycle: `offerCandidates` never deletes history (by
  /// design — see `public_demo_offer_candidate.dart`'s own doc), so that
  /// historical, already-superseded `ordered` entry permanently blocked
  /// every later sales cycle's own additional-proposal action, even though
  /// the engineer had genuinely returned to `waiting` and started completely
  /// fresh. Removed rather than "fixed", since it added no eligibility case
  /// the [engineer.stage] check does not already cover correctly.
  bool canProposeAdditionalOfferCandidate(String engineerId) {
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null) return false;
    if (workflow.assignedEngineerIds(month: state.month).contains(engineerId)) {
      return false;
    }
    if (engineer.stage == PublicDemoSalesStage.waiting ||
        engineer.stage == PublicDemoSalesStage.skillSheet ||
        engineer.stage == PublicDemoSalesStage.ordered) {
      return false;
    }
    return true;
  }

  /// Issue #245 Finding #4, Phase 1c: the player-facing "別の案件も提案する"
  /// action from the comparison screen — proposes [engineerId] for
  /// [projectId] as a genuinely new, independent
  /// [PublicDemoOfferCandidate] alongside whatever this engineer already
  /// holds, gated by [canProposeAdditionalOfferCandidate] (never bypassed by
  /// calling [proposeOfferCandidate] directly from UI code — that method's
  /// own doc explicitly leaves eligibility to whichever phase wires it into
  /// real UI; this is that wiring). Deliberately reuses [proposeOfferCandidate]
  /// verbatim rather than duplicating its own real-project-pool validation —
  /// never [proposeMatch]/[PublicDemoWorkflowState.withMatchingProposal],
  /// which stay completely untouched by this phase and remain the sole path
  /// for a `waiting`/`skillSheet`/`selling` engineer's FIRST proposal.
  PublicDemoAggregate proposeAdditionalOfferCandidate({
    required String engineerId,
    required String projectId,
  }) {
    if (!canProposeAdditionalOfferCandidate(engineerId)) return this;
    return proposeOfferCandidate(engineerId: engineerId, projectId: projectId);
  }

  /// Issue #245 Finding #4, Phase 1c: the safe production entry point for
  /// the comparison screen's own "この案件を受注" action — lets the player
  /// order ANY of [engineerId]'s several concluded candidates, not only
  /// whichever one [recordOrder] would resolve from the engineer's single
  /// current [PublicDemoWorkflowState.matchingProposalFor]. Re-verifies the
  /// target candidate's own identity/stage/genuine-record independently
  /// (defense in depth alongside
  /// [PublicDemoWorkflowState.recordOfferCandidateOrder]'s own identical
  /// guard — never trusts a caller-supplied outcome) and refuses when
  /// [engineerId] is already staffed this month (mirrors [proposeMatch]/
  /// [recordOrder]'s own "never mutate a currently-assigned engineer's sales
  /// pipeline" precondition).
  PublicDemoAggregate recordOfferCandidateOrder({
    required String engineerId,
    required String projectId,
  }) {
    if (workflow.assignedEngineerIds(month: state.month).contains(engineerId)) {
      return this;
    }
    final target = workflow.offerCandidateFor(engineerId, projectId);
    if (target == null ||
        target.stage != PublicDemoOfferCandidateStage.clientInterviewPassed ||
        !target.hasGenuineInterviewRecord) {
      return this;
    }
    return _copyWith(
      workflow: workflow.recordOfferCandidateOrder(
        engineerId: engineerId,
        projectId: projectId,
      ),
    );
  }

  /// Complete persistence form for the sole Public Demo authoritative root.
  Map<String, dynamic> toJson() => {
    'state': state.toJson(),
    'workflow': workflow.toJson(),
  };

  /// Restores a previously persisted root only when its cross-domain facts
  /// still agree.  This does not replay, reconcile, or repair gameplay; the
  /// caller must discard the whole save when this factory throws.
  factory PublicDemoAggregate.fromJson(Map<String, dynamic> json) {
    final stateRaw = json['state'];
    final workflowRaw = json['workflow'];
    if (stateRaw is! Map || workflowRaw is! Map) {
      throw const FormatException('Invalid Public Demo aggregate');
    }
    final state = PublicDemoState.fromJson(stateRaw.cast<String, dynamic>());
    // Codex Broad Review (PR #269) P1: a legacy active project-interview
    // session can carry a pre-fix ClientInterviewQuestionCategory
    // enum-identifier leak baked into its stored target/answer text — this
    // is the one place with both state.runSeed and the loaded workflow, so
    // it sanitizes once here before anything reads it (see
    // PublicDemoWorkflowState.withSanitizedProjectInterviewSessions's own
    // doc).
    final workflow = PublicDemoWorkflowState.fromJson(
      workflowRaw.cast<String, dynamic>(),
    ).withSanitizedProjectInterviewSessions(runSeed: state.runSeed);
    final aggregate = PublicDemoAggregate._(state: state, workflow: workflow);
    aggregate._validateForPersistence();
    return aggregate;
  }

  void _validateForPersistence() {
    if (state.month < 4 ||
        state.month > state.runEndMonth ||
        state.salesCapacity < 0 ||
        state.salesUsed < 0 ||
        state.salesUsed > state.salesCapacity ||
        state.engineersAssigned < 0 ||
        state.engineersWaiting < 0 ||
        state.engineersAssigned + state.engineersWaiting !=
            state.engineerCount ||
        (state.fiscalYearCompleted && state.month != state.runEndMonth) ||
        state.runSeed < 0) {
      throw const FormatException('Invalid Public Demo state invariants');
    }

    final engineerIds = workflow.engineers
        .map((engineer) => engineer.id)
        .toList();
    final applicantIds = workflow.applicants
        .map((applicant) => applicant.id)
        .toList();
    final runtimeIds = state.engineerRuntimes
        .map((runtime) => runtime.engineerId)
        .toList();
    final assignmentIds = workflow.assignments
        .map((assignment) => assignment.engineerId)
        .toList();
    final interviewSessionApplicantIds = workflow.interviewSessions
        .map((session) => session.applicantId)
        .toList();
    if (!_areUnique(engineerIds) ||
        !_areUnique(applicantIds) ||
        !_areUnique(runtimeIds) ||
        !_areUnique(assignmentIds) ||
        !_areUnique(interviewSessionApplicantIds) ||
        state.engineerCount != engineerIds.length ||
        runtimeIds.toSet().length != engineerIds.length ||
        !runtimeIds.toSet().containsAll(engineerIds) ||
        !engineerIds.toSet().containsAll(assignmentIds)) {
      throw const FormatException('Invalid Public Demo workflow identities');
    }

    final joinedIds = workflow.joinedApplicantIds;
    if (!_sameOrderedStrings(state.joinedApplicantIds, joinedIds)) {
      throw const FormatException('Invalid joined-applicant projection');
    }
    for (final applicant in workflow.applicants) {
      final offer = applicant.bindingOffer;
      if (offer != null && offer.applicantId != applicant.id) {
        throw const FormatException('Invalid applicant binding offer');
      }
    }
    for (final engineer in workflow.engineers) {
      if (engineer.interviewRecord != null &&
          engineer.interviewRecord!.engineerId != engineer.id) {
        throw const FormatException('Invalid engineer interview record');
      }
    }

    // Issue #245 Finding #4, Phase 1a: defense in depth alongside
    // [PublicDemoWorkflowState.fromJson]'s own duplicate-key/unknown-
    // engineerId checks (mirrors this method's own
    // `engineerIds.toSet().containsAll(assignmentIds)` pattern above) — a
    // committed aggregate can never carry an [offerCandidates] entry for an
    // engineer this workflow does not know about, a duplicate
    // (engineerId, projectId) identity, or a candidate whose own
    // [PublicDemoOfferCandidate.interviewRecord] disagrees with its own
    // (engineerId, projectId) — the exact generalization of the per-engineer
    // check just above, one level more specific.
    final offerCandidateKeys = workflow.offerCandidates
        .map((candidate) => candidate.id)
        .toList();
    if (!_areUnique(offerCandidateKeys) ||
        !engineerIds.toSet().containsAll(
          workflow.offerCandidates.map((candidate) => candidate.engineerId),
        )) {
      throw const FormatException('Invalid offer candidate identities');
    }
    for (final candidate in workflow.offerCandidates) {
      final record = candidate.interviewRecord;
      if (record != null &&
          (record.engineerId != candidate.engineerId ||
              record.projectId != candidate.projectId)) {
        throw const FormatException('Invalid offer candidate interview record');
      }
    }

    final assignedIds = workflow.assignedEngineerIds(month: state.month);
    // セーブ読み込み不具合（別原因）の修正: a pre-entry hire who joins at a
    // close from July on with an already-won order gets a contract row
    // ([PublicDemoWorkflowState.appendPreEntryOrderAssignments]) and is
    // counted assigned on the spot ([PublicDemoState.advanceToAugust]'s
    // `joinedWithOrders`), but that row is not yet `accepted`/`ordered`, so
    // [PublicDemoWorkflowState.assignedEngineerIds] leaves it out from July
    // on. The count may therefore sit above the canonical set by at most
    // the number of such rows; anything else is still rejected. Only the
    // loading check is widened — the game's own numbers are unchanged.
    final preEntryJoinRows = state.month >= 7
        ? workflow.assignments
              .where(
                (assignment) =>
                    !assignedIds.contains(assignment.engineerId) &&
                    workflow.applicants.any(
                      (applicant) =>
                          applicant.id == assignment.engineerId &&
                          applicant.hasJoined &&
                          applicant.stage ==
                              PublicDemoApplicantStage.juneOrdered,
                    ),
              )
              .length
        : 0;
    if (state.month >= 6 &&
        (state.engineersAssigned < assignedIds.length ||
            state.engineersAssigned > assignedIds.length + preEntryJoinRows ||
            state.engineersWaiting !=
                state.engineerCount - state.engineersAssigned)) {
      throw const FormatException('Invalid assignment projection');
    }
    if (!state.trainingSelections.keys.every(
      (engineerId) =>
          engineerIds.contains(engineerId) && !assignedIds.contains(engineerId),
    )) {
      throw const FormatException('Invalid training selection');
    }
  }

  static bool _areUnique(Iterable<String> values) {
    final seen = <String>{};
    return values.every(seen.add);
  }

  static bool _sameOrderedStrings(List<String> left, List<String> right) =>
      left.length == right.length &&
      Iterable<int>.generate(
        left.length,
      ).every((index) => left[index] == right[index]);

  /// 再設計 第1段階: every committed transition prices any contract it
  /// created ([PublicDemoAssignmentPricing.priceUnpriced]) under the
  /// transition's own resulting state — so a contract's price is fixed
  /// the moment the assignment exists, and never re-drawn later.
  PublicDemoAggregate _copyWith({
    PublicDemoState? state,
    PublicDemoWorkflowState? workflow,
  }) {
    final nextState = state ?? this.state;
    final nextWorkflow = workflow ?? this.workflow;
    return PublicDemoAggregate._(
      state: nextState,
      workflow: PublicDemoAssignmentPricing.priceUnpriced(
        state: nextState,
        workflow: nextWorkflow,
      ),
    );
  }

  /// This aggregate with every still-unpriced contract priced (only a
  /// legacy save's in-flight assignment can be unpriced here), or `this`
  /// itself when nothing needed pricing.
  PublicDemoAggregate _priced() {
    // 単価交渉（2026-12-18）: 決めないまま締めるなら、提示単価のまま受ける.
    final accepted = _acceptUndecidedOffers();
    if (!identical(accepted, this)) return accepted;
    final priced = PublicDemoAssignmentPricing.priceUnpriced(
      state: state,
      workflow: workflow,
    );
    return identical(priced, workflow)
        ? this
        : PublicDemoAggregate._(state: state, workflow: priced);
  }

  /// [workflow]（この締めで入社した人の配属行を含む）に単価を付ける。
  /// 締めの請求には使わない（入社前受注の人は入社月＝翌月から請求する）.
  /// 新しく入った人の runtime を先に足してから付けるので、入社前受注の単価は
  /// Lv1 ではなく本人の Lv で決まる.
  PublicDemoWorkflowState _priceWithJoiners(
    PublicDemoState joinedState,
    PublicDemoWorkflowState workflow,
    List<PublicDemoApplicant> newlyJoined,
  ) => PublicDemoAssignmentPricing.priceUnpriced(
    state: _withNewEngineerRuntimes(joinedState, newlyJoined),
    workflow: workflow,
  );

  /// Contract rates the month being closed bills
  /// ([PublicDemoAssignmentPricing.assignedRates]) — what a read-only
  /// preview (the summer-bonus dialog, the dashboard) passes so it bills
  /// exactly what the real close will.
  List<int> get billingRates => PublicDemoAssignmentPricing.assignedRates(
    state: state,
    workflow: workflow,
  );

  // ---------------------------------------------------------------------
  // 再設計 第1段階: founding loan (Owner決定 2026-12-15 #2)
  // ---------------------------------------------------------------------

  /// Takes the one-time May founding loan ([PublicDemoFoundingLoan]). A
  /// no-op returning `this` outside May, once already taken, or once the
  /// month can no longer be acted on.
  PublicDemoAggregate takeFoundingLoan() {
    if (!state.canTakeFoundingLoan) return this;
    return _copyWith(state: state.takeFoundingLoan());
  }

  // ---------------------------------------------------------------------
  // 月末の資金ショート（Owner決定 2026-12-20）: 緊急融資 or ゲームオーバー
  // ---------------------------------------------------------------------

  /// 月末の締めで現金がマイナスになり、緊急融資を受けるか／受けずに
  /// ゲームオーバーにするかの判断を待っているか（強制イベント）.
  bool get isRescuePending => state.isRescuePending;

  /// 判断待ちの月が、すでに締めた月（年の変わり目の3月を含む）.
  int get _rescueClosedMonth =>
      state.latestMonthlyCashFlow?.month ?? state.month - 1;

  /// 緊急融資を受ける（[PublicDemoEmergencyLoan]）. 判断待ちでなければ
  /// （または1回使い済みなら）何もしない. 受けたあと、新しい月の月次計画と
  /// （年の変わり目なら）その年の企業価値を、融資後の現金で作り直す.
  PublicDemoAggregate takeEmergencyLoan() {
    if (!state.canTakeEmergencyLoan) return this;
    final closedMonth = _rescueClosedMonth;
    final taken = _copyWith(state: state.takeEmergencyLoan());
    // 月次の見込みは、締めた月の月末直前の値を締めのときに残してある（融資は
    // 「決めたお金」として、結果の見込みに織り込まれる）.
    return taken._withValueScenesRefreshed()._withYearValueRecorded(
      closedMonth,
    );
  }

  /// 緊急融資を受けず、ゲームオーバーにする. 判断待ちのときだけ.
  PublicDemoAggregate declineEmergencyLoan() {
    if (!state.isRescuePending || state.isCloseBlocked) return this;
    return _copyWith(state: state.declineEmergencyLoan());
  }

  // ---------------------------------------------------------------------
  // P1-1: interview authority
  // ---------------------------------------------------------------------

  /// The single sanctioned way to complete an applicant's interview
  /// (WORKFLOW-STATE-1AB FIX3 P1-1). Validates the applicant exists, has
  /// not already been interviewed, and that a real sales slot is available
  /// — consuming it and minting the applicant's
  /// [PublicDemoInterviewRecord] together, atomically, or changing nothing
  /// at all.
  PublicDemoInterviewCompletionResult completeInterview(
    String applicantId, {
    bool revealTraits = true,
  }) {
    final applicant = workflow.applicants
        .where((candidate) => candidate.id == applicantId)
        .firstOrNull;
    if (applicant == null) {
      return PublicDemoInterviewCompletionResult._(
        aggregate: this,
        status: PublicDemoInterviewCompletionStatus.unknownApplicant,
      );
    }
    if (applicant.hasBeenInterviewed) {
      return PublicDemoInterviewCompletionResult._(
        aggregate: this,
        status: PublicDemoInterviewCompletionStatus.alreadyInterviewed,
      );
    }
    // SES First Fun Quarter Mission Phase 4 (Document Screening): checked
    // before any slot consumption below — a pre-interview "見送る" decision
    // (Phase 4 widens [PublicDemoWorkflowState.rejectApplicant] to allow
    // this from `resumeReviewed`) leaves `hasBeenInterviewed` `false` (this
    // applicant genuinely never interviewed), so the check above alone does
    // not stop them from reaching this point. Returning here, before
    // [PublicDemoState.useSalesSlotForInterview] runs, ensures a rejected
    // applicant's interview attempt never consumes a real sales slot for a
    // no-op — the same "no mutation on any rejected path" discipline every
    // other branch in this method already follows.
    if (applicant.stage == PublicDemoApplicantStage.rejected) {
      return PublicDemoInterviewCompletionResult._(
        aggregate: this,
        status: PublicDemoInterviewCompletionStatus.rejected,
      );
    }
    final slotResult = state.useSalesSlotForInterview();
    final proof = slotResult.proof;
    if (proof == null) {
      return PublicDemoInterviewCompletionResult._(
        aggregate: this,
        status: state.fiscalYearCompleted
            ? PublicDemoInterviewCompletionStatus.fiscalYearCompleted
            : PublicDemoInterviewCompletionStatus.noSalesSlot,
      );
    }
    final nextWorkflow = workflow.recordInterviewCompletion(applicantId, proof);
    return PublicDemoInterviewCompletionResult._(
      // 社員パラメータ（2026-12-16）: 採用面接で技術力の一部と社交性が
      // うっすら分かる.
      // 採用面談ミニゲーム（2026-12-18）: ミニゲームでは聞き方しだいで分かる
      // ので、ここでは自動で明かさない（[revealTraits] が false）.
      aggregate: revealTraits
          ? _copyWith(
              state: slotResult.state,
              workflow: nextWorkflow,
            )._revealOnRecruitmentInterview(applicantId)
          : _copyWith(state: slotResult.state, workflow: nextWorkflow),
      status: PublicDemoInterviewCompletionStatus.completed,
    );
  }

  // ---------------------------------------------------------------------
  // CORE-GAMEPLAY Phase 3: interactive recruitment-interview session
  //
  // These commands run entirely AFTER [completeInterview] has already
  // consumed the real sales slot and minted the applicant's genuine
  // [PublicDemoInterviewRecord] above — they never consume another slot and
  // never re-decide `hasBeenInterviewed`. This is the interactive
  // question/answer step a player experiences before deciding whether to
  // actually extend an offer (existing [acceptOffer]/[PublicDemoSalaryOffer]
  // authority, untouched) or decline the candidate outright ([rejectApplicant]
  // wiring the same-named [PublicDemoApplicantStage.rejected] value below).
  // Every draw is reused verbatim from the main game's own
  // [RecruitmentInterviewEngine] via [PublicDemoRecruitmentInterview] —
  // see that file's own doc for the candidate-identity/legacy-fixture and
  // RNG-derivation contracts.
  // ---------------------------------------------------------------------

  /// Starts (or, if one already exists, leaves untouched) the interactive
  /// interview session for [applicantId]. A no-op unless the applicant
  /// genuinely completed the [completeInterview] paperwork step already
  /// (`hasBeenInterviewed`) — there is no way to reach the interactive
  /// question step without first paying its sales-slot cost.
  PublicDemoAggregate startInterviewSession(String applicantId) {
    final applicant = workflow.applicants
        .where((candidate) => candidate.id == applicantId)
        .firstOrNull;
    if (applicant == null || !applicant.hasBeenInterviewed) return this;
    if (workflow.interviewSessions.any(
      (session) => session.applicantId == applicantId,
    )) {
      return this;
    }
    final domainApplicant = PublicDemoRecruitmentInterview.domainApplicantFor(
      runSeed: runSeed,
      applicant: applicant,
    );
    final session = PublicDemoRecruitmentInterview.start(
      state: state,
      applicant: domainApplicant,
      companySize: workflow.engineers.length,
    );
    return _copyWith(workflow: workflow.startInterviewSession(session));
  }

  /// Asks [category] of [applicantId]'s active interview session — a no-op
  /// if that category was already asked, if the 3-question budget is
  /// already spent, or if no active session exists at all (mirrors
  /// [RecruitmentInterviewEngine.ask]'s own guards, applied by
  /// [PublicDemoWorkflowState.updateInterviewSession]'s "no active session"
  /// no-op).
  PublicDemoAggregate askInterviewQuestion(
    String applicantId,
    InterviewQuestionCategory category,
  ) {
    final applicant = workflow.applicants
        .where((candidate) => candidate.id == applicantId)
        .firstOrNull;
    if (applicant == null) return this;
    final domainApplicant = PublicDemoRecruitmentInterview.domainApplicantFor(
      runSeed: runSeed,
      applicant: applicant,
    );
    return _copyWith(
      workflow: workflow.updateInterviewSession(
        applicantId,
        (session) => PublicDemoRecruitmentInterview.ask(
          state: state,
          session: session,
          applicant: domainApplicant,
          category: category,
        ),
      ),
    );
  }

  /// Answers the applicant's own reverse question once all 3 forward
  /// questions have been asked — a no-op otherwise (mirrors
  /// [RecruitmentInterviewEngine.answerReverse]'s own guards).
  PublicDemoAggregate answerInterviewReverseQuestion(
    String applicantId,
    int choiceIndex,
  ) => _copyWith(
    workflow: workflow.updateInterviewSession(
      applicantId,
      (session) =>
          PublicDemoRecruitmentInterview.answerReverse(session, choiceIndex),
    ),
  );

  /// Concludes [applicantId]'s interview session with the player's own
  /// hire/reject read on the conversation — a no-op unless the session is
  /// genuinely conversation-complete (3 questions asked and the reverse
  /// question answered), mirroring the main game's own
  /// `GameEngine.completeRecruitmentInterview` guard.
  ///
  /// [InterviewOutcome.hired] only marks the session decided; the actual
  /// hire is still the existing, untouched [acceptOffer] flow — this phase
  /// does not add a second hiring calculation. [InterviewOutcome.rejected]
  /// additionally moves the applicant to [PublicDemoApplicantStage.rejected]
  /// via [PublicDemoWorkflowState.rejectApplicant], since a rejected
  /// candidate has no further pipeline step to reach on their own.
  ///
  /// AI Replay Audit #3 P1-1 backward-compatibility fix: a `hired` decision
  /// also marks [PublicDemoWorkflowState.markInterviewEvaluationApplied] —
  /// this is the one moment that decides whether
  /// [PublicDemoRecruitmentInterview.finalEvaluationScore] gates this
  /// specific applicant's later offer eligibility on the real Q&A-derived
  /// evaluation (this decision, made by the current code) or grandfathers
  /// them to the original [PublicDemoApplicant.interviewScore] promise (a
  /// decision already recorded by a save written before this evaluation
  /// existed). See that field's own doc for the full rationale.
  PublicDemoAggregate concludeInterviewSession(
    String applicantId,
    InterviewOutcome outcome,
  ) {
    final index = workflow.interviewSessions.indexWhere(
      (session) => session.applicantId == applicantId && !session.completed,
    );
    if (index < 0 || !workflow.interviewSessions[index].conversationComplete) {
      return this;
    }
    var decided = workflow.updateInterviewSession(
      applicantId,
      (session) => session.copyWith(completed: true, outcome: outcome),
    );
    if (outcome == InterviewOutcome.hired) {
      decided = decided.markInterviewEvaluationApplied(applicantId);
    }
    return _copyWith(
      workflow: outcome == InterviewOutcome.rejected
          ? decided.rejectApplicant(applicantId)
          : decided,
    );
  }

  // ---------------------------------------------------------------------
  // P1-2: recruitment atomicity
  // ---------------------------------------------------------------------

  /// Purchases recruitment media for the current month
  /// (WORKFLOW-STATE-1AB FIX3 P1-2). Cash/usage
  /// ([PublicDemoState]) and the generated applicants
  /// ([PublicDemoWorkflowState]) commit together in the returned
  /// [PublicDemoRecruitmentTransactionResult.aggregate] — the single new
  /// authoritative root — or [aggregate] is null and neither changes.
  ///
  /// FINANCE-FAILURE-1A+1B §13/15: rejected by domain authority — before
  /// any cash mutation, usage mutation, or applicant generation — while
  /// [PublicDemoState.isFinanciallyRestricted]. This applies to every
  /// medium, including [PublicDemoRecruitmentMedium.free]: B'.1 finalized
  /// that a zero-cost medium still creates recruitment activity Public
  /// Demo 0.1 must not allow during a cash shortfall, not just a cash
  /// mutation to gate.
  PublicDemoRecruitmentTransactionResult recruit(
    PublicDemoRecruitmentMedium medium, {
    PublicDemoRecruitmentCandidateGenerator? candidateGenerator,
  }) {
    if (state.isFinanciallyRestricted) {
      return PublicDemoRecruitmentTransactionResult._(
        aggregate: null,
        medium: medium,
        chargedAmount: 0,
        generatedApplicants: const [],
        status:
            PublicDemoRecruitmentTransactionStatus.blockedByFinancialShortage,
      );
    }
    final calculation = PublicDemoRecruitmentCalculation(
      candidateGenerator: candidateGenerator,
      openedApplicantCounts: recruitmentUnlocked,
      extraApplicantRollBonus: remoteApplicantRollBonus,
    ).execute(state: state, medium: medium);
    if (!calculation.isSuccess) {
      return PublicDemoRecruitmentTransactionResult._(
        aggregate: null,
        medium: calculation.medium,
        chargedAmount: calculation.chargedAmount,
        generatedApplicants: calculation.generatedApplicants,
        status: calculation.status,
      );
    }
    // 再設計 第2段階: a named candidate (one of the six archetypes) on the
    // market this month takes the last slot of a paid-media batch. Only on
    // the production generator; a test-substituted generator keeps its own
    // applicants.
    var generated = calculation.generatedApplicants;
    var nextState = calculation.state;
    final archetype = candidateGenerator != null
        ? null
        : PublicDemoCandidateArchetype.appearingIn(
            runSeed: state.runSeed,
            month: state.month,
            medium: medium,
            alreadyMet: state.management.metArchetypes,
            // 製品版3モード 調整2: 2年目以降は生成した候補者を混ぜる.
            mixGenerated: state.playMode.isProduct && state.year >= 2,
          );
    if (archetype != null && generated.isNotEmpty) {
      generated = List.unmodifiable([
        ...generated.take(generated.length - 1),
        archetype.toApplicant(month: state.month),
      ]);
      nextState = nextState.withManagement(
        nextState.management.copyWith(
          metArchetypes: [...nextState.management.metArchetypes, archetype.key],
        ),
      );
    }
    // 再設計 第4段階: the company's reputation — a poor one brings one
    // applicant fewer to a paid batch, and moves what applicants ask for.
    if (candidateGenerator == null && PublicDemoReputation.enabled) {
      final reputation = nextState.management.reputation;
      // 評判が低いと有料求人の応募が1人減る。ただし評判が0まで下がっても、
      // 応募を [PublicDemoReputation.guaranteedPaidApplicants] 人より減らさない.
      if (medium != PublicDemoRecruitmentMedium.free &&
          PublicDemoReputation.paidApplicantsAfter(
                reputation,
                generated.length,
              ) <
              generated.length) {
        final dropIndex = generated.indexWhere(
          (a) => PublicDemoCandidateArchetype.forApplicantId(a.id) == null,
        );
        if (dropIndex >= 0) {
          generated = List.unmodifiable([
            for (var i = 0; i < generated.length; i++)
              if (i != dropIndex) generated[i],
          ]);
        }
      }
      final premium = PublicDemoReputation.salaryPremiumFor(reputation);
      if (premium != 0) {
        generated = List.unmodifiable([
          for (final applicant in generated)
            applicant.copyWith(
              requestedMonthlySalary:
                  applicant.requestedMonthlySalary + premium,
            ),
        ]);
        nextState = nextState.withManagement(
          nextState.management.copyWith(
            salaryPremiums: {
              ...nextState.management.salaryPremiums,
              for (final applicant in generated) applicant.id: premium,
            },
          ),
        );
      }
    }
    // 福利厚生パッケージ（2026-12-18）: 手厚いと、応募者の希望給与が5％
    // 下がる（評判の上乗せと同じく salaryPremiums に足して残す）.
    if (candidateGenerator == null) {
      final package = PublicDemoWelfare.packageIn(
        nextState.management,
        state.month,
      );
      if (package.requestedSalaryCutPercent > 0) {
        final cuts = {
          for (final applicant in generated)
            applicant.id: PublicDemoWelfare.requestedSalaryCut(
              applicant.requestedMonthlySalary,
              package,
            ),
        };
        generated = List.unmodifiable([
          for (final applicant in generated)
            applicant.copyWith(
              requestedMonthlySalary:
                  applicant.requestedMonthlySalary - cuts[applicant.id]!,
            ),
        ]);
        final premiums = nextState.management.salaryPremiums;
        nextState = nextState.withManagement(
          nextState.management.copyWith(
            salaryPremiums: {
              ...premiums,
              for (final entry in cuts.entries)
                if (entry.value != 0)
                  entry.key: (premiums[entry.key] ?? 0) - entry.value,
            },
          ),
        );
      }
    }
    final nextWorkflow = workflow.withGeneratedApplicants(generated);
    final book = nextState.management.clientBook;
    nextState = nextState.withManagement(
      nextState.management.copyWith(
        clientBook: book.copyWith(
          appliedMonths: {
            ...book.appliedMonths,
            for (final applicant in generated) applicant.id: state.month,
          },
        ),
      ),
    );
    return PublicDemoRecruitmentTransactionResult._(
      aggregate: _copyWith(state: nextState, workflow: nextWorkflow),
      medium: calculation.medium,
      chargedAmount: calculation.chargedAmount,
      generatedApplicants: generated,
      status: calculation.status,
    );
  }

  /// The single sanctioned way to purchase internal training for one
  /// waiting engineer (WORKFLOW-STATE-1AB FIX4 P1-1). Computes the
  /// engineer's currently-assigned eligibility from this aggregate's own
  /// [workflow] internally via [PublicDemoInternalTrainingTransaction] —
  /// the caller supplies only [engineerId], never a [PublicDemoState] value
  /// to commit. Silently unchanged on any failure (unknown engineer,
  /// already assigned, already selected, insufficient cash, fiscal year
  /// completed), mirroring every other simple no-op-on-failure command on
  /// this class.
  PublicDemoAggregate selectInternalTraining(String engineerId) {
    // 序盤の選択肢を絞る（2026-12-16）: 研修は、面談で落ちたときか待機が
    // 続いたときに開く（5月以降）.
    if (!trainingUnlockedFor(engineerId)) return this;
    final result = const PublicDemoInternalTrainingTransaction().execute(
      state: state,
      engineerId: engineerId,
      assignedEngineerIds: workflow.assignedEngineerIds(month: state.month),
    );
    if (!result.isSuccess) return this;
    final management = result.state.management;
    final book = management.clientBook;
    return _copyWith(
      state: result.state.withManagement(
        management.copyWith(
          satisfactionDeltas: {
            ...management.satisfactionDeltas,
            engineerId:
                management.satisfactionDeltaFor(engineerId) +
                PublicDemoClientBook.trainingSatisfaction,
          },
          clientBook: book.copyWith(
            trainingLanguages: {
              ...book.trainingLanguages,
              engineerId: trainingLanguageFor(engineerId).name,
            },
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Offer / applicant / engineer / assignment value transitions
  // (safe, single-root passthroughs — see class doc for why these remain
  // named methods rather than a generic combinator)
  // ---------------------------------------------------------------------

  /// The single sanctioned way to accept a salary offer for one applicant
  /// (WORKFLOW-STATE-1 §11).
  ///
  /// FINANCE-FAILURE-1A+1B §13/14: rejected by domain authority — not just
  /// a disabled UI control — while
  /// [PublicDemoState.isFinanciallyRestricted], since an accepted offer
  /// mints the [PublicDemoBindingOffer] that is this game's salary-
  /// obligation boundary. A [PublicDemoBindingOffer] already minted before
  /// the shortage began is unaffected: this only ever guards a NEW
  /// acceptance call, never an applicant's already-authoritative offer.
  PublicDemoAggregate acceptOffer({
    required String applicantId,
    required PublicDemoSalaryOffer offer,
    required PublicDemoFiscalCloseId fiscalCloseId,
  }) {
    if (state.isFinanciallyRestricted) return this;
    // 採用面談ミニゲーム（2026-12-18）: 3問が終わるまで提示できない.
    if (hiringInterviewPending(applicantId)) return this;
    // オフィス4段階: 人数が最大を超える採用はできない.
    final alreadyCounted = workflow.applicants.any(
      (a) =>
          a.id == applicantId &&
          (a.hasJoined || PublicDemoOffice.isCommitted(a)),
    );
    if (!alreadyCounted && officeIsFull) return this;
    return _copyWith(
      workflow: workflow.acceptOffer(
        applicantId: applicantId,
        offer: offer,
        fiscalCloseId: fiscalCloseId,
      ),
    );
  }

  // ---------------------------------------------------------------------
  // WORKFLOW-STATE-1AB FIX5 P1: `withEngineerStage(engineerId, stage)` and
  // `withApplicantStage(applicantId, stage)` — a caller-chosen target
  // stage, with no precondition check at all — used to live here as
  // public passthroughs to the (also now-removed)
  // PublicDemoWorkflowState methods of the same name. Independent review
  // found both directly reachable: `withEngineerStage(id,
  // PublicDemoSalesStage.ordered)` followed by `closeMay()` minted an
  // assignment for an engineer whose sales pipeline never ran at all
  // (Attack A), and `withApplicantStage(id,
  // PublicDemoApplicantStage.juneOrdered)` did the same for an applicant
  // with no BindingOffer/join eligibility (Attack B). Both are gone —
  // along with `consumeSlotAndSetApplicantStage`/
  // `applyEngineerInterviewResult`, which had the identical shape one
  // level down (a caller-suppliable `stage`/`score` parameter, not
  // gated on any precondition). Every command below instead names one
  // real sales/pre-entry event; the domain derives the next stage (and,
  // for interview outcomes, the score) itself from already-authoritative
  // facts — this workflow's own current stage, the engineer's interview
  // profile, and (for partner interviews) this aggregate's own sales-slot
  // budget — and changes nothing when the required precondition isn't
  // met. See PublicDemoWorkflowState's own "Engineer sales-pipeline
  // transitions" / "Applicant pre-entry pipeline transitions" sections for
  // the full precondition chain each of these sits on top of.
  // ---------------------------------------------------------------------

  PublicDemoAggregate startSkillSheetReview(String engineerId) =>
      // 自社開発に回っている社員は、営業を始められない（2026-12-21）.
      isInHouseDeveloper(engineerId)
      ? this
      : _copyWith(workflow: workflow.startSkillSheetReview(engineerId));

  /// SES First Fun Quarter Mission Phase 3 (SkillSheet Editing): the sole
  /// production entry point for adjusting [engineerId]'s SkillSheet-facing
  /// "表示経験" (never their actual experience/capability — see
  /// [PublicDemoState.updateDisplayedExperience]'s own doc for the one
  /// field this touches and the inflation ceiling it clamps to). Updates
  /// both halves of the aggregate atomically: [PublicDemoState] carries the
  /// new displayed-experience value on the engineer's own runtime, and
  /// [PublicDemoWorkflowState] records
  /// [PublicDemoEngineerSales.salesProfileEditConfirmed] — the domain fact
  /// [PublicDemoMissionResolver] reads for Mission 2 (技術者のSkillSheetを編集す
  /// る). A no-op on the workflow side for an unknown [engineerId] (mirrors
  /// every other named engineer command in this class); the state-side
  /// update is independently a no-op for an engineer with no runtime/no
  /// primary-language [LanguageSkill] entry (see that method's own doc).
  PublicDemoAggregate confirmSkillSheetEdit({
    required String engineerId,
    required int displayedMonths,
  }) => _copyWith(
    state: state.updateDisplayedExperience(
      engineerId: engineerId,
      displayedMonths: displayedMonths,
    ),
    workflow: workflow.confirmSkillSheetEdit(engineerId),
  );

  PublicDemoAggregate beginSelling(String engineerId) {
    // 不合格からの再営業は、参画が決まった人には何もしない（Owner実プレイ指摘
    // 2026-12-19）。初回の営業開始（skillSheet から）は従来どおり.
    final stage = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull
        ?.stage;
    final isRetry =
        stage == PublicDemoSalesStage.partnerInterviewFailed ||
        stage == PublicDemoSalesStage.clientInterviewFailed;
    if (isRetry && !canResumeSelling(engineerId)) return this;
    var next = workflow.beginSelling(engineerId);
    // 見送られた案件の提案は持ち越さない（2026-12-24: 再営業の「案件紹介」が、
    // 客先で見送られた同じ案件をもう一度紹介していた）.
    // 別の案件の提案は残す.
    if (isRetry && isProposalRejectedThisMonth(engineerId)) {
      next = next.withoutMatchingProposal(engineerId);
    }
    return _copyWith(workflow: next);
  }

  /// 今月見送られた案件は紹介しない（その月の再営業紹介から除外する）.
  PublicDemoAggregate introduceProject(String engineerId) =>
      isProposalRejectedThisMonth(engineerId)
      ? this
      : _copyWith(workflow: workflow.introduceProject(engineerId));

  /// 持っている提案の案件が、今月の見送りで出し直せないものか（佐藤が
  /// 全案件で見送られた月に、ほかの人が同じ案件に出す例外は
  /// [proposalBlockReason] と同じ）.
  bool isProposalRejectedThisMonth(String engineerId) {
    final projectId = workflow.matchingProposalFor(engineerId)?.projectId;
    return projectId != null && isRejectedProjectFor(engineerId, projectId);
  }

  /// 参画を決める。保持していたほかの合格オファーは断り扱いになり、断った
  /// 取引先の信頼度が小さく下がる（2026-12-19）.
  PublicDemoAggregate recordOrder(String engineerId) {
    final chosen = workflow.matchingProposalFor(engineerId)?.projectId;
    final others = [
      for (final c in heldOffersFor(engineerId))
        if (c.projectId != chosen) c,
    ];
    final next = _copyWith(
      workflow: workflow.recordOrder(engineerId),
    )._rememberOrderIfAny(engineerId);
    if (identical(next.workflow, workflow) || others.isEmpty) return next;
    return next._withDeclineStrain(others);
  }

  PublicDemoAggregate reviewResume(String applicantId) =>
      _copyWith(workflow: workflow.reviewResume(applicantId));

  /// SES First Fun Quarter Mission Phase 4 (Document Screening): the single
  /// sanctioned way to decline an applicant, whether pre-interview
  /// ("書類選考で見送る", from `resumeReviewed`) or post-interview (the
  /// existing `見送る` interactive-interview outcome, from `interviewed` —
  /// unchanged, still reachable only via [concludeInterviewSession]).
  /// See [PublicDemoWorkflowState.rejectApplicant]'s own doc for the full
  /// precondition/idempotency contract.
  PublicDemoAggregate rejectApplicant(String applicantId) =>
      _copyWith(workflow: workflow.rejectApplicant(applicantId));

  PublicDemoAggregate beginPreEntrySkillSheet(String applicantId) =>
      _copyWith(workflow: workflow.beginPreEntrySkillSheet(applicantId));

  PublicDemoAggregate beginPreEntrySelling(String applicantId) =>
      _copyWith(workflow: workflow.beginPreEntrySelling(applicantId));

  PublicDemoAggregate introducePreEntryProject(String applicantId) =>
      _copyWith(workflow: workflow.introducePreEntryProject(applicantId));

  /// 入社前提案の受注. 案件はプレイヤーが [selectPreEntryProject] で選んだもの
  /// （Owner決定 2026-12-28: 自動で決めない）. 選ぶ前から進んでいた前のセーブ
  /// だけは、案件のない汎用の受注になる.
  PublicDemoAggregate recordJuneOrder(String applicantId) =>
      _copyWith(workflow: workflow.recordJuneOrder(applicantId));

  /// Records a partner or client interview outcome for an engineer's sales
  /// pipeline (WORKFLOW-STATE-1AB FIX5 P1, replacing
  /// `applyEngineerInterviewResult`; FIX6 P1 moved the actual stage/record
  /// derivation into [PublicDemoWorkflowState.recordEngineerInterviewResult]
  /// so this file no longer needs the now-private `workflow._withEngineer`
  /// directly). [type] selects which real event happened; the resulting
  /// stage, score, and (on a genuine client-interview pass) unforgeable
  /// [PublicDemoEngineerInterviewRecord] are always derived from the
  /// engineer's own [PublicDemoEngineerSales.interviewProfile] and
  /// [PublicDemoEngineerRuntime.actualCapability] (via
  /// [PublicDemoInterviewEvaluator]) — never accepted as a parameter. A
  /// no-op unless [engineerId] is currently at the stage that interview
  /// type requires (`introduced` for partner, `partnerInterviewPassed` for
  /// client) — and, for a partner interview, only if a real sales slot is
  /// actually available (checked before it is consumed, so a rejected
  /// attempt never partially consumes the budget).
  PublicDemoAggregate recordEngineerInterviewResult({
    required String engineerId,
    required PublicDemoInterviewType type,
    bool attended = true,
    List<PublicDemoInterviewMove>? moves,
  }) {
    final before = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    final after = _recordEngineerInterviewResultCore(
      engineerId: engineerId,
      type: type,
      attended: attended,
      moves: moves,
    );
    if (identical(after, this) || before == null) return after;
    final stage = after.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    if (stage == null || stage == before) return after;
    // 賞与の査定（2026-12-21）: 面談の合否は、期内の活躍に数える。合格の
    // 件数は案件ごと（客先まで通った分）で、上位会社面談の通過だけでは数え
    // ない（テストプレイ 2026-12-24 夜: 1案件が「2件連続合格」になっていた）.
    final passed = switch (stage) {
      PublicDemoSalesStage.clientInterviewPassed ||
      PublicDemoSalesStage.ordered => true,
      PublicDemoSalesStage.partnerInterviewFailed ||
      PublicDemoSalesStage.clientInterviewFailed => false,
      _ => null,
    };
    if (passed == null) return after;
    return after._withBonusInterview(engineerId, passed: passed);
  }

  PublicDemoAggregate _recordEngineerInterviewResultCore({
    required String engineerId,
    required PublicDemoInterviewType type,
    bool attended = true,
    List<PublicDemoInterviewMove>? moves,
  }) {
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null) return this;
    final requiredStage = type == PublicDemoInterviewType.partner
        ? PublicDemoSalesStage.introduced
        : PublicDemoSalesStage.partnerInterviewPassed;
    if (engineer.stage != requiredStage) return this;
    // 序盤の選択肢を絞る（2026-12-16）: 取引先の帳簿の案件に提案中なら、
    // 合否は経験と条件の差で決まる（力の点数は使わない）.
    final proposedId = workflow.matchingProposalFor(engineerId)?.projectId;
    final fit = proposedId == null ? null : offerFitFor(engineerId, proposedId);
    // 2026-12-17: 同席しない（本人だけで受ける）なら行動を使わない. 同席
    // しないで受けられるのは帳簿の案件だけ.
    final usesSlot =
        type == PublicDemoInterviewType.partner && (attended || fit == null);
    if (state.fiscalYearCompleted && type == PublicDemoInterviewType.partner) {
      return this;
    }
    if (usesSlot && state.salesRemaining <= 0) return this;
    if (proposedId != null && fit != null) {
      return _recordBookInterview(
        engineer: engineer,
        type: type,
        projectId: proposedId,
        fit: fit,
        attended: attended,
        moves: moves,
      );
    }

    return _copyWith(
      state: type == PublicDemoInterviewType.partner
          ? state.useSalesSlot()
          : state,
      workflow: workflow.recordEngineerInterviewResult(
        engineerId: engineerId,
        type: type,
        actualCapability:
            state.runtimeForOrNull(engineerId)?.actualCapability ?? 0,
      ),
    );
  }

  // ---------------------------------------------------------------------
  // CORE-GAMEPLAY Phase 6 (Project Interview Gameplay): the interactive
  // 案件面談 entered from Phase 5's real matching-proposal handoff. Reuses
  // the existing `partnerInterviewPassed` → client-interview 0-slot stage
  // as-is (no new sales capacity, no double slot consumption) — see
  // `public_demo_workflow_state.dart`'s own section doc.
  // ---------------------------------------------------------------------

  /// Resolves [engineerId]'s current Phase 5 [PublicDemoMatchingProposal]
  /// back to its full [PublicDemoProjectCandidate] — `null` when no
  /// proposal has been made yet (or, in principle, an id this generator did
  /// not mint, which never happens for a genuine proposal). Every Phase 6
  /// screen reads the real project through this single accessor rather than
  /// re-deriving it.
  PublicDemoProjectCandidate? projectInterviewCandidateFor(String engineerId) {
    final proposal = workflow.matchingProposalFor(engineerId);
    if (proposal == null) return null;
    return PublicDemoSeededProjectGenerator.regenerate(
      runSeed: runSeed,
      projectId: proposal.projectId,
    );
  }

  /// The current in-progress/completed project-interview session for
  /// [engineerId], if any — resolved against this engineer's own CURRENT
  /// [PublicDemoMatchingProposal] project (via [projectInterviewCandidateFor]).
  ///
  /// Issue #257 composite-identity widening: [PublicDemoWorkflowState
  /// .projectInterviewSessionFor] itself is now keyed by `(employeeId,
  /// projectId)`, not `employeeId` alone — this accessor's own public
  /// single-argument signature is unchanged (every existing production
  /// caller, including the UI, only ever cares about "the session for
  /// whichever project is currently proposed"), so no caller needs to
  /// change; the composite key now lives entirely underneath this stable
  /// surface. `null` when no proposal resolves at all, or when the
  /// resolved project has no session (a genuinely stale session left over
  /// for a since-replaced proposal's OLD project is correctly no longer
  /// returned here, matching the guard [concludeProjectInterview]/
  /// [concludePartnerProjectInterview] already enforced independently). To
  /// look up a session for a specific, possibly-not-current project
  /// directly, use `workflow.projectInterviewSessionFor(engineerId,
  /// projectId)`.
  ClientInterviewSession? projectInterviewSessionFor(String engineerId) {
    final projectId = projectInterviewCandidateFor(engineerId)?.id;
    if (projectId == null) return null;
    return workflow.projectInterviewSessionFor(engineerId, projectId);
  }

  /// Starts (or resumes) the interactive project interview for
  /// [engineerId] — Phase 6's entry point from Phase 5's matching-proposal
  /// handoff. A no-op unless the engineer is genuinely at
  /// `partnerInterviewPassed` and a real Phase 5 proposal/project/runtime
  /// all resolve (an engineer who reached this stage without ever using
  /// Matching has no proposal at all, and stays on the existing generic
  /// [recordEngineerInterviewResult] path the UI falls back to).
  PublicDemoAggregate startProjectInterview(String engineerId) {
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage != PublicDemoSalesStage.partnerInterviewPassed) {
      return this;
    }
    final candidate = projectInterviewCandidateFor(engineerId);
    final runtime = state.runtimeForOrNull(engineerId);
    if (candidate == null || runtime == null) return this;
    final session = PublicDemoProjectInterview.start(
      state: state,
      runtime: runtime,
      candidate: candidate,
    );
    return _copyWith(workflow: workflow.startProjectInterviewSession(session));
  }

  /// The player's follow-up choices for [engineerId]'s current interview
  /// question — `const []` if no session/candidate/runtime resolves.
  List<ClientInterviewFollowUp> projectInterviewChoicesFor(String engineerId) {
    final session = projectInterviewSessionFor(engineerId);
    if (session == null || session.completed) return const [];
    return PublicDemoProjectInterview.choicesFor(session);
  }

  /// Applies [followUp] to [engineerId]'s question at [questionIndex] and
  /// advances the session — see [PublicDemoProjectInterview.chooseFollowUp].
  /// A no-op unless a real proposal/project/runtime/in-progress session all
  /// resolve **for this exact [candidate]** (Codex P1 fix, PR #214):
  /// [candidate] always names the engineer's *current*
  /// [PublicDemoMatchingProposal] project, and is passed through as the
  /// [PublicDemoWorkflowState.updateProjectInterviewSession] `projectId`
  /// match — a session left over for a since-replaced proposal (a
  /// different project) is never advanced here.
  ///
  /// [questionIndex] (Codex P2 fix, PR #214) must be the index of the
  /// question the caller actually rendered/answered — the UI is required
  /// to capture this from the specific [ClientInterviewSession] snapshot it
  /// built the follow-up buttons from, never re-derive it from whatever the
  /// session's *current* state happens to be when the tap is finally
  /// processed. [PublicDemoProjectInterview.chooseFollowUp] rejects the
  /// call outright once that no longer matches the session's actual current
  /// question — see its own doc for exactly which duplicate/stale-
  /// submission shapes this closes, and why a UI-only disabled-button guard
  /// is insufficient on its own.
  PublicDemoAggregate chooseProjectInterviewFollowUp(
    String engineerId,
    int questionIndex,
    ClientInterviewFollowUp followUp,
  ) {
    final candidate = projectInterviewCandidateFor(engineerId);
    final runtime = state.runtimeForOrNull(engineerId);
    if (candidate == null || runtime == null) return this;
    return _copyWith(
      workflow: workflow.updateProjectInterviewSession(
        engineerId,
        candidate.id,
        (session) => PublicDemoProjectInterview.chooseFollowUp(
          runSeed: runSeed,
          runtime: runtime,
          project: candidate.project,
          session: session,
          questionIndex: questionIndex,
          followUp: followUp,
        ),
      ),
    );
  }

  /// Concludes [engineerId]'s fully-answered project interview and applies
  /// its genuine pass/fail to the sales pipeline — see
  /// [PublicDemoWorkflowState.concludeProjectInterview] for the actual
  /// derivation/precondition contract. A no-op unless a real
  /// proposal/project/runtime resolve.
  PublicDemoAggregate concludeProjectInterview(String engineerId) {
    final candidate = projectInterviewCandidateFor(engineerId);
    final runtime = state.runtimeForOrNull(engineerId);
    if (candidate == null || runtime == null) return this;
    return _copyWith(
      workflow: workflow.concludeProjectInterview(
        engineerId: engineerId,
        runSeed: runSeed,
        currentMonth: state.month,
        runtime: runtime,
        project: candidate.project,
        baseRate: _bookStepRateFor(engineerId, candidate.id, partner: false),
      ),
    )._rememberFailureIfAny(engineerId, candidate.id);
  }

  /// Issue #245 Phase B2 (Partner Interview Gameplay): starts (or resumes)
  /// the interactive partner interview for [engineerId] — the same real
  /// Phase 5 matching-proposal handoff Phase 6 uses, one stage earlier. A
  /// no-op unless the engineer is genuinely at `introduced` and a real
  /// Phase 5 proposal/project/runtime all resolve (an engineer who reached
  /// this stage without ever using Matching, or in a month with no real
  /// candidates, has no proposal at all and stays on the existing generic
  /// [recordEngineerInterviewResult] path the UI falls back to — mirrors
  /// [startProjectInterview]'s own fallback contract).
  ///
  /// Unlike Phase 6's client leg (an existing 0-slot step reusing
  /// `partnerInterviewPassed`), the partner leg still consumes exactly one
  /// real sales slot — the same [PublicDemoState.useSalesSlot] budget the
  /// pre-B2 generic [recordEngineerInterviewResult] partner path always
  /// consumed, never a new/second budget. Charged only on a genuinely NEW
  /// attempt (`workflow.startProjectInterviewSession` actually changed the
  /// session list — a fresh session, or replacing a stale *completed* one
  /// for a retry) — resuming the SAME still-incomplete session (identical
  /// `employeeId`/`projectId`/`startedWeek`, [startProjectInterviewSession]'s
  /// own no-op-resume rule) returns an unchanged `workflow` reference, which
  /// this detects via `identical` and never re-charges. A no-op with no
  /// slot spent when [state.salesRemaining] is already exhausted — mirrors
  /// the existing `上位会社面談` button's own enablement gate.
  PublicDemoAggregate startPartnerInterview(String engineerId) {
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null || engineer.stage != PublicDemoSalesStage.introduced) {
      return this;
    }
    if (state.fiscalYearCompleted || state.salesRemaining <= 0) return this;
    final candidate = projectInterviewCandidateFor(engineerId);
    final runtime = state.runtimeForOrNull(engineerId);
    if (candidate == null || runtime == null) return this;
    final session = PublicDemoProjectInterview.start(
      state: state,
      runtime: runtime,
      candidate: candidate,
    );
    final nextWorkflow = workflow.startProjectInterviewSession(session);
    if (identical(nextWorkflow, workflow)) {
      // A genuine resume of the same in-progress session — no new attempt,
      // no new slot spent.
      return this;
    }
    // 社員パラメータ（2026-12-16）: 面談同席で社交性と提案力が分かる.
    return _copyWith(
      state: state.useSalesSlot(),
      workflow: nextWorkflow,
    )._revealOnAttendance(engineerId);
  }

  /// Issue #245 Phase B2 (Partner Interview Gameplay): concludes
  /// [engineerId]'s fully-answered partner interview and applies its
  /// genuine pass/fail to the sales pipeline — see [PublicDemoWorkflowState
  /// .concludePartnerProjectInterview] for the actual derivation/
  /// precondition contract. A no-op unless a real proposal/runtime resolve.
  PublicDemoAggregate concludePartnerInterview(String engineerId) {
    final candidate = projectInterviewCandidateFor(engineerId);
    final runtime = state.runtimeForOrNull(engineerId);
    if (candidate == null || runtime == null) return this;
    return _copyWith(
      workflow: workflow.concludePartnerProjectInterview(
        engineerId: engineerId,
        runSeed: runSeed,
        currentMonth: state.month,
        runtime: runtime,
        project: candidate.project,
        baseRate: _bookStepRateFor(engineerId, candidate.id, partner: true),
      ),
    )._rememberFailureIfAny(engineerId, candidate.id);
  }

  /// The 1-2 truthful reasons [engineerId]'s failed project interview did
  /// not pass, for the real project their [PublicDemoMatchingProposal]
  /// names — `const []` if no proposal/runtime resolves (should not happen
  /// once a session has actually completed).
  List<String> projectInterviewFailureReasonsFor(String engineerId) {
    final candidate = projectInterviewCandidateFor(engineerId);
    final runtime = state.runtimeForOrNull(engineerId);
    if (candidate == null || runtime == null) return const [];
    final fit = offerFitFor(engineerId, candidate.id);
    if (fit != null) return [fit.failureReason];
    return PublicDemoProjectInterview.failureReasons(
      runtime,
      candidate.project,
    );
  }

  /// Records the pre-entry partner-interview outcome for one applicant
  /// (WORKFLOW-STATE-1AB FIX5 P1, replacing
  /// `consumeSlotAndSetApplicantStage`). Consumes one sales slot (a no-op
  /// past budget/fiscal completion) only when the applicant is genuinely
  /// eligible — currently at `preEntryIntroduced` — and derives pass/fail
  /// itself from the applicant's own [PublicDemoApplicant.salesSkillFit],
  /// never from a caller-supplied stage. FIX6 P1 moved the actual stage
  /// derivation into
  /// [PublicDemoWorkflowState.recordPreEntryPartnerInterviewResult] so this
  /// file no longer needs the now-private `workflow._withApplicant`
  /// directly; this method still owns deciding whether a sales slot is
  /// genuinely available, since only it has [state].
  ///
  /// Issue #241 PR #242 review fix (P1): also requires
  /// `!applicant.hasJoined` here, at the [state]-mutating boundary — not
  /// only inside [PublicDemoWorkflowState.recordPreEntryPartnerInterviewResult].
  /// Without this, an applicant who genuinely joined mid-pipeline (see
  /// that method's own doc: `join` only requires a fiscal-close-matching
  /// offer, never a completed pre-entry chain, so `stage` can still read
  /// `preEntryIntroduced` after a real join) would still pass this method's
  /// `stage`/`salesRemaining` checks, consuming a real sales slot
  /// ([state.useSalesSlot]) even though the workflow-side call is already a
  /// no-op — a non-atomic partial mutation (state changes, workflow does
  /// not) for someone who is already a real employee.
  PublicDemoAggregate recordPreEntryPartnerInterviewResult(String applicantId) {
    final applicant = workflow.applicants
        .where((candidate) => candidate.id == applicantId)
        .firstOrNull;
    if (applicant == null) return this;
    if (applicant.stage != PublicDemoApplicantStage.preEntryIntroduced ||
        applicant.hasJoined) {
      return this;
    }
    if (state.fiscalYearCompleted || state.salesRemaining <= 0) return this;

    return _copyWith(
      state: state.useSalesSlot(),
      workflow: workflow.recordPreEntryPartnerInterviewResult(applicantId),
    );
  }

  /// Records the pre-entry client-interview outcome for one applicant
  /// (WORKFLOW-STATE-1AB FIX5 P1) — mirrors
  /// [recordPreEntryPartnerInterviewResult] but, matching the pre-cutover
  /// widget's own `ci()` handler, consumes no sales slot. A no-op unless
  /// the applicant is currently at `preEntryPartnerPassed` — enforced by
  /// [PublicDemoWorkflowState.recordPreEntryClientInterviewResult]
  /// (FIX6 P1), which this is now a thin passthrough to.
  PublicDemoAggregate recordPreEntryClientInterviewResult(String applicantId) =>
      _copyWith(
        workflow: workflow.recordPreEntryClientInterviewResult(applicantId),
      );

  PublicDemoAggregate withAssignmentUpdate(
    String engineerId, {
    PublicDemoNextOrderStatus? nextOrderStatus,
    PublicDemoReplacementStage? replacementStage,
    int? fieldEvaluation,
  }) => _copyWith(
    workflow: workflow.withAssignmentUpdate(
      engineerId,
      nextOrderStatus: nextOrderStatus,
      replacementStage: replacementStage,
      fieldEvaluation: fieldEvaluation,
    ),
  );

  /// Consumes one sales slot and records a replacement-partner-interview
  /// outcome on the matching assignment together (mirrors the pre-cutover
  /// widget's own `replacementPartner()` handler).
  PublicDemoAggregate consumeSlotAndSetReplacementStage(
    String engineerId,
    PublicDemoReplacementStage replacementStage,
  ) => _copyWith(
    state: state.useSalesSlot(),
    workflow: workflow.withAssignmentUpdate(
      engineerId,
      replacementStage: replacementStage,
    ),
  );

  /// The single sanctioned way to commit a late-year (internal month 7–14)
  /// Recovery order for one economically-waiting engineer
  /// (RECOVERY-LOOP-1 Final Spec). A no-op unless
  /// [PublicDemoRecoveryEligibility.isEligible] holds for [engineerId] —
  /// see its own doc for the full eligibility chain (month window,
  /// non-terminal, genuinely `ordered`, training-unselected, runtime-ready,
  /// not already assigned).
  ///
  /// On success, atomically:
  /// - appends/upserts ONLY [engineerId]'s own assignment via
  ///   [PublicDemoWorkflowState.recoverLateYearAssignment] — every other
  ///   engineer's assignment is carried forward untouched, never rebuilt
  ///   the way [PublicDemoWorkflowState.assignOrderedForMay] rebuilds
  ///   May's whole roster
  /// - sets that assignment's `nextOrderStatus: accepted` /
  ///   `replacementStage: ordered` explicitly, never relying on
  ///   [PublicDemoAssignment]'s own constructor defaults
  /// - re-projects [PublicDemoState.engineersAssigned]/[engineersWaiting]
  ///   from the resulting canonical
  ///   [PublicDemoWorkflowState.assignedEngineerIds] — the same projection
  ///   [_validateForPersistence] already requires to hold for month ≥ 6 —
  ///   rather than a bare +1/-1 delta, so HOME/UI never has to re-derive
  ///   these counts independently
  ///
  /// Finance is untouched by this method itself: [PublicDemoState.cash] and
  /// [PublicDemoState.pendingRevenue] do not change here. The existing
  /// month-end [PublicDemoMonthlyClose]/[PublicDemoRevenuePayment] path
  /// (reached through [closeOrdinaryMonth]/[closeJuly]) picks this engineer
  /// up naturally at the next month-end close, from the now-updated
  /// [PublicDemoState.engineersAssigned] — exactly like every other
  /// assigned engineer — preserving the existing revenue-recognition/AR/
  /// 30-day-collection contract without any Finance-formula change.
  PublicDemoAggregate recoverAssignment(String engineerId) {
    if (!PublicDemoRecoveryEligibility.isEligible(
      state: state,
      workflow: workflow,
      engineerId: engineerId,
    )) {
      return this;
    }
    final nextWorkflow = workflow.recoverLateYearAssignment(
      engineerId,
      month: state.month,
    );
    if (identical(nextWorkflow, workflow)) return this;
    final assignedIds = nextWorkflow.assignedEngineerIds(month: state.month);
    // 新しい受注で行が作り直されると月数は0からになる. それまで働いた月数は
    // 経歴に残す（同じ行を使い回すときは月数が残るので何もしない）.
    final previous = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    final replacedRow =
        previous != null &&
            previous.monthsCredited >
                nextWorkflow.assignments
                    .firstWhere((a) => a.engineerId == engineerId)
                    .monthsCredited
        ? previous
        : null;
    return _copyWith(
      state: state.copyWith(
        engineerRuntimes: replacedRow == null
            ? state.engineerRuntimes
            : _runtimesWithReplacedContracts(state.engineerRuntimes, [
                replacedRow,
              ]),
        engineersAssigned: assignedIds.length,
        engineersWaiting: state.engineerCount - assignedIds.length,
      ),
      workflow: nextWorkflow,
    );
  }

  /// The single sanctioned way to end an assignment and release its
  /// engineer back to the real Sales pipeline (CORE-GAMEPLAY Phase 7A —
  /// see [PublicDemoWorkflowState.endAssignment]'s own doc for the full
  /// precondition/atomicity contract this delegates to). Mirrors
  /// [recoverAssignment]'s own re-projection pattern exactly: on success,
  /// atomically re-projects [PublicDemoState.engineersAssigned]/
  /// [engineersWaiting] from the resulting canonical
  /// [PublicDemoWorkflowState.assignedEngineerIds] (never a bare -1 delta),
  /// so [_validateForPersistence]'s month-≥-6 projection invariant always
  /// holds immediately after this call, exactly like every other
  /// assignment-roster-changing command. Finance is untouched (`cash`/
  /// `pendingRevenue` never change here): [PublicDemoWorkflowState
  /// .endAssignment] itself already guarantees `assignedEngineerIds(month:
  /// state.month)` — the exact set [PublicDemoRevenue
  /// .monthlyRevenueForAssignedCount] is keyed on — reports identically
  /// before and after this call (see that method's own doc for the
  /// month-aware deferred-removal contract this depends on), so
  /// re-projecting the count here can only ever confirm the same number,
  /// never book or drop revenue.
  ///
  /// CORE-GAMEPLAY Phase 7B (Career History / SkillSheet Growth): this is
  /// also the single production writer for [CareerHistoryEntry] — the
  /// "案件終了→案件経歴を記録" step of the growth loop. It fires exactly
  /// once per genuine assignment end: [ended] is captured BEFORE
  /// [PublicDemoWorkflowState.endAssignment] runs, and the write only
  /// happens in the same `!identical(nextWorkflow, workflow)` branch this
  /// method already requires to do anything — the exact guard that already
  /// makes a repeated call for the same ended assignment a structural
  /// no-op (see this method's own doc above), so a second, independent
  /// "already recorded" flag is not needed here.
  ///
  /// Records ONLY facts already authoritative elsewhere: [ended]'s own
  /// [PublicDemoAssignment.monthsCredited] (see its own doc — never a
  /// calendar span, never a lump-sum re-application of growth already
  /// applied monthly by [PublicDemoGrowthEngine]), and, when [ended]
  /// genuinely resolves to a real Phase 4/5 [Project]/[Client] via
  /// [PublicDemoSeededProjectGenerator.regenerate] (the exact same
  /// resolution [_industryByEngineerId] uses), that project's real title/
  /// industry/required-domain footprint and its client's real name. A
  /// `projectId`-less (generic/legacy) assignment still records its own
  /// real [PublicDemoAssignment.projectName] rather than nothing — a
  /// genuine domain fact, never fabricated here — but with no
  /// industry/client/technologies, exactly matching what is actually
  /// known. Skips writing an entry entirely when the recorded
  /// `experienceMonths` (below) is `0`: an assignment that never earned a
  /// single month of real, Growth-credited participation has no truthful
  /// "months of experience" to record, and a `0か月` placeholder would only
  /// be clutter, never a fact worth keeping.
  ///
  /// Codex P1 fix (PR #216): before month 7, [PublicDemoWorkflowState
  /// .endAssignment] deliberately LEAVES the ended row in place (see that
  /// method's own doc) because every assignment still counts toward the
  /// CURRENT month's revenue/Growth regardless of `nextOrderStatus` —
  /// meaning the very next month-end close (`closeApril`/`closeMay`/
  /// `closeJune`) will still credit this same, still-present row one more
  /// time before anything ever removes or supersedes it. Reading
  /// `ended.monthsCredited` alone at this point would freeze the recorded
  /// entry one month short of the truth the moment that close runs. So
  /// [experienceMonths] adds that one still-pending month whenever the
  /// row genuinely survives this call (`nextWorkflow.assignments` still
  /// names [engineerId] — the exact same fact that branch's own atomic
  /// `_copyWith` just decided) and this month's Growth has not already
  /// been applied (`state.growthAppliedMonths` — defensive: in every real
  /// production sequence a surviving row implies month < 7, which always
  /// precedes its own close). From month 7 on the row is always removed
  /// immediately instead (this method's own precondition already excludes
  /// `notOffered` from that month's filtered `assignedEngineerIds`), so
  /// `ended.monthsCredited` is already final there — no adjustment needed.
  PublicDemoAggregate endAssignment(
    String engineerId, {
    String endReason = '契約満了で終了',
  }) {
    final ended = workflow.assignments
        .where((assignment) => assignment.engineerId == engineerId)
        .firstOrNull;
    final nextWorkflow = workflow.endAssignment(engineerId, month: state.month);
    if (identical(nextWorkflow, workflow)) return this;
    final assignedIds = nextWorkflow.assignedEngineerIds(month: state.month);
    final rowSurvives = nextWorkflow.assignments.any(
      (assignment) => assignment.engineerId == engineerId,
    );
    final hasPendingMonthCredit =
        rowSurvives &&
        !state.fiscalYearCompleted &&
        !state.growthAppliedMonths.contains(state.month);
    final experienceMonths =
        (ended?.monthsCredited ?? 0) + (hasPendingMonthCredit ? 1 : 0);
    final runtimes = ended == null || experienceMonths <= 0
        ? state.engineerRuntimes
        : [
            for (final runtime in state.engineerRuntimes)
              if (runtime.engineerId == engineerId)
                runtime.copyWith(
                  careerHistory: [
                    ...runtime.careerHistory,
                    _careerHistoryEntryFor(
                      ended,
                      runtime,
                      experienceMonths,
                      endReason: endReason,
                    ),
                  ],
                )
              else
                runtime,
          ];
    return _copyWith(
      state: state.copyWith(
        engineerRuntimes: runtimes,
        engineersAssigned: assignedIds.length,
        engineersWaiting: state.engineerCount - assignedIds.length,
      ),
      workflow: nextWorkflow,
    );
  }

  /// 新しい契約に置き換わる行 [rows] の働いた月数を、経歴に足した
  /// [runtimes] を返す.
  List<PublicDemoEngineerRuntime> _runtimesWithReplacedContracts(
    List<PublicDemoEngineerRuntime> runtimes,
    Iterable<PublicDemoAssignment> rows,
  ) {
    final byId = {for (final row in rows) row.engineerId: row};
    return [
      for (final runtime in runtimes)
        if (byId[runtime.engineerId] case final row?)
          runtime.copyWith(
            careerHistory: [
              ...runtime.careerHistory,
              _careerHistoryEntryFor(
                row,
                runtime,
                row.monthsCredited,
                endReason: '次の案件へ移るため終了',
                padded:
                    row.projectId != null &&
                    management.clientBook.isPadded(
                      row.engineerId,
                      row.projectId!,
                    ),
              ),
            ],
          )
        else
          runtime,
    ];
  }

  /// See [endAssignment]'s own doc for exactly which facts this may/may not
  /// record. [assignment] is the just-ended [PublicDemoAssignment]
  /// (captured before [PublicDemoWorkflowState.endAssignment] removed or
  /// superseded it); [runtime] is that same engineer's current, pre-write
  /// [PublicDemoEngineerRuntime]. [experienceMonths] is [endAssignment]'s
  /// own already-adjusted figure — [assignment.monthsCredited] plus one
  /// still-pending month when the row survives this call (see
  /// [endAssignment]'s own doc for why `assignment.monthsCredited` alone
  /// can be one short) — never re-derived here. [CareerHistoryEntry
  /// .languages] is always exactly `[runtime.primaryLanguage]` — the one
  /// language [PublicDemoGrowthEngine] actually grew during this
  /// assignment (see its own doc), never [Project.requiredLanguages]
  /// verbatim, which can list a language this engineer never personally
  /// worked in.
  CareerHistoryEntry _careerHistoryEntryFor(
    PublicDemoAssignment assignment,
    PublicDemoEngineerRuntime runtime,
    int experienceMonths, {
    String? endReason,
    bool? padded,
  }) {
    final projectId = assignment.projectId;
    final candidate = projectId == null
        ? null
        : PublicDemoSeededProjectGenerator.regenerate(
            runSeed: state.runSeed,
            projectId: projectId,
          );
    final project = candidate?.project;
    final projectName = project?.title ?? assignment.projectName;
    return CareerHistoryEntry(
      id: 'career-${assignment.engineerId}-${projectId ?? 'generic'}-m${state.month}',
      projectName: projectName,
      experienceMonths: experienceMonths,
      languages: [runtime.primaryLanguage],
      technologies: project == null ? const [] : _technologiesFor(project),
      industry: project?.industry,
      clientNameSnapshot:
          candidate?.client.name ?? clientNameOfAssignment(assignment),
      summary: '$projectNameに$experienceMonthsか月間参画し、実務経験を積んだ。',
      monthlyRate: assignment.monthlyRate,
      endMonth: state.month,
      workStyle: project == null
          ? null
          : PublicDemoWorkStyle.of(project.remotePolicy).name,
      endReason: endReason,
      padded:
          padded ??
          (projectId != null &&
              management.clientBook.isPadded(assignment.engineerId, projectId)),
    );
  }

  /// Real, non-fabricated technology chips for [_careerHistoryEntryFor]:
  /// every skill domain [project] genuinely required at a non-zero level,
  /// under the exact same domain labels the SkillSheet's own tech-skill
  /// section already uses — never a free-text list [Project] has no field
  /// for.
  static List<String> _technologiesFor(Project project) => [
    if (project.requiredDatabase > 0) 'DB',
    if (project.requiredNetwork > 0) 'Network',
    if (project.requiredInfrastructure > 0) 'Infra',
    if (project.requiredFrontend > 0) 'Frontend',
    if (project.requiredBackend > 0) 'Backend',
    if (project.requiredLeader > 0) 'Leader',
    if (project.requiredManager > 0) 'Manager',
  ];

  /// The single sanctioned way to decide a raise for [applicantId]
  /// (POST-12MONTH-1-FIX1 P1-1), via [PublicDemoRaiseTransaction] — reads
  /// [state] for the fiscal-year-completion guard, mutates only [workflow].
  /// FIX6 P1 moved the actual transaction call into
  /// [PublicDemoWorkflowState.applyRaiseDecision] so this file no longer
  /// needs the now-private `workflow._withApplicant` directly.
  PublicDemoAggregate applyRaiseDecision(
    String applicantId, {
    required int decisionMonth,
    required int week,
    required PublicDemoRaiseDecision decision,
  }) => _copyWith(
    workflow: workflow.applyRaiseDecision(
      applicantId,
      state: state,
      decisionMonth: decisionMonth,
      week: week,
      decision: decision,
    ),
  );

  /// The single sanctioned way to decide a founder follow-up for
  /// [engineerId] (Issue #167 FIRST-FUN-YEAR-LATE-GAME-1 Phase 1). A no-op
  /// unless [PublicDemoFounderFollowUp.isEligible] already holds for this
  /// engineer at the current month, the fiscal year is not completed, and —
  /// for [PublicDemoFounderFollowUpDecision.investSupport] specifically —
  /// [PublicDemoFounderFollowUp.investSupportCost] is actually affordable
  /// and not blocked by [PublicDemoState.isFinanciallyRestricted]
  /// (FINANCE-FAILURE-1A+1B), checked before cash is ever deducted, exactly
  /// like [selectInternalTraining] above. This is the only place cash is
  /// touched for this decision — [PublicDemoWorkflowState
  /// .applyFounderFollowUpDecision] only ever mutates the engineer's
  /// mental/trust/guard fields.
  PublicDemoAggregate applyFounderFollowUpDecision({
    required String engineerId,
    required PublicDemoFounderFollowUpDecision decision,
  }) {
    if (state.fiscalYearCompleted) return this;
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null) return this;
    if (!PublicDemoFounderFollowUp.isEligible(
      engineer: engineer,
      month: state.month,
      assignedEngineerIds: workflow.assignedEngineerIds(month: state.month),
    )) {
      return this;
    }
    final cost = PublicDemoFounderFollowUp.costFor(decision);
    if (cost > 0 && (state.cash < cost || state.isFinanciallyRestricted)) {
      return this;
    }
    return _copyWith(
      // Booked as training spend — the same monthly bucket
      // [PublicDemoInternalTrainingTransaction] already uses — rather than a
      // new tracked-spend category: `PublicDemoSaveCodec`'s consistency
      // check requires every discretionary cash deduction to reconcile
      // against `monthOpeningCash - monthTrainingSpent -
      // monthRecruitmentSpent`, and this spend is conceptually the same
      // kind of optional employee-support cost internal training already
      // represents.
      state: cost > 0
          ? state.copyWith(cash: state.cash - cost).recordTrainingSpend(cost)
          : state,
      workflow: workflow.applyFounderFollowUpDecision(
        engineerId,
        month: state.month,
        decision: decision,
      ),
    );
  }

  PublicDemoAggregate selectSummerBonus(PublicDemoSummerBonusPlan plan) =>
      _copyWith(state: state.selectSummerBonus(plan));

  /// Commits the player's explicit July bonus decision into the authoritative
  /// aggregate.  The decision fact is separate from the selected plan so a
  /// confirmed `none` survives persistence just like a paid bonus plan.
  PublicDemoAggregate confirmSummerBonusDecision(
    PublicDemoSummerBonusPlan plan,
  ) => _copyWith(state: state.confirmSummerBonusDecision(plan));

  // ---------------------------------------------------------------------
  // Month-end transitions
  // ---------------------------------------------------------------------

  /// Closes April (finance side; see below for the one workflow write this
  /// now also makes).
  ///
  /// FINANCE-FAILURE-1A+1B §5: the pre-AR-idempotency guard below runs
  /// before Growth, AR, salary, or cash are touched at all — a retry once
  /// [state.month] is no longer 4, or once [PublicDemoState.isCloseBlocked]
  /// (fiscal year completed or a terminal financial status reached), is a
  /// complete no-op returning this exact aggregate, never a partial
  /// mutation. Every other month-end command below follows the same shape.
  ///
  /// Issue #227 P1: also materializes a genuine April order's assignment
  /// here, via [PublicDemoWorkflowState.assignOrderedForMay] — the same
  /// domain authority [closeMay] already used, never a second assignment
  /// formula. Before this fix that call ran only inside [closeMay], so an
  /// engineer who genuinely won an April order (real `ordered` stage plus a
  /// genuine interview record) sat with no [PublicDemoAssignment] at all
  /// through the whole of May: Employee/Office status, training
  /// eligibility, and the active-project view all read
  /// [PublicDemoWorkflowState.assignments]/`assignedEngineerIds` — none of
  /// them agreed with the separate `engineersAssigned` revenue counter,
  /// which already counted this engineer correctly. Calling it here instead
  /// means May opens with that assignment already in place — no separate
  /// revenue/growth/payroll effect, since [orderedEngineers] below (and
  /// therefore [PublicDemoState.advanceToMay]'s own revenue projection)
  /// already read the identical `ordered`-stage fact before this fix, and
  /// [assignOrderedForMay] itself only ever reads engineer/applicant stage
  /// facts to decide the roster — it does not touch cash, growth, or
  /// payroll. [assignOrderedForMay]'s own doc covers why a later call in
  /// [closeMay] no longer discards this one's work.
  PublicDemoAggregate closeApril({required int monthlyExpenses}) {
    if (state.month != 4 || state.isMonthCloseBlocked) return this;
    final priced = _priced();
    if (!identical(priced, this)) {
      return priced.closeApril(monthlyExpenses: monthlyExpenses);
    }
    final grown = _closeGrowth(const {});
    return _afterAprilClose(
      // 福利厚生パッケージ（PR #294 レビュー指摘）: 4月の締めも、その月に
      // 有効な段階の費用を払って welfareCosts に残す（ほかの締めと同じ）.
      _withWelfareCost(
        _copyWith(
          state: _withReceivableShares(
            PublicDemoMonthlyClose.closeApril(
              state: grown.state,
              monthlyExpenses:
                  monthlyExpenses +
                  officeExpenseAdjustmentFor(4) +
                  welfareCostFor(4) +
                  retirementExpenseAdjustmentFor(4),
              assignedRates: billingRates,
              orderedEngineers: workflow.orderedEngineerCount,
            ).state,
            billedState: grown.state,
            billedWorkflow: workflow,
          ),
          workflow: grown.workflow.assignOrderedForMay(),
        ),
      ),
    );
  }

  /// Closes May: joins eligible applicants, adds them as engineers, builds
  /// the domain-computed assignment roster, then closes the finance month
  /// — all as one atomic aggregate transition (WORKFLOW-STATE-1AB FIX3
  /// P1-3, P1-4). There is no `assignments`/`joinedApplicants` parameter
  /// the caller could supply: the roster and the joined-applicant
  /// projection are both derived entirely from this aggregate's own
  /// authoritative facts.
  PublicDemoAggregate closeMay({
    required int week,
    required int monthlyExpenses,
  }) {
    if (state.month != 5 || state.isMonthCloseBlocked) return this;
    final priced = _priced();
    if (!identical(priced, this)) {
      return priced.closeMay(week: week, monthlyExpenses: monthlyExpenses);
    }
    final expenses = monthlyExpenses + managementExpenseAdjustmentFor(5);
    bool accepted(PublicDemoApplicant applicant) => const {
      PublicDemoApplicantStage.offerAccepted,
      PublicDemoApplicantStage.preEntrySkillSheet,
      PublicDemoApplicantStage.preEntrySelling,
      PublicDemoApplicantStage.preEntryIntroduced,
      PublicDemoApplicantStage.preEntryPartnerPassed,
      PublicDemoApplicantStage.preEntryPartnerFailed,
      PublicDemoApplicantStage.preEntryClientPassed,
      PublicDemoApplicantStage.preEntryClientFailed,
      PublicDemoApplicantStage.juneOrdered,
    }.contains(applicant.stage);

    final hires = workflow.applicants.where(accepted).length;
    final ordered = workflow.applicants
        .where(
          (applicant) =>
              applicant.stage == PublicDemoApplicantStage.juneOrdered,
        )
        .length;
    final joinIds = workflow.applicants
        .where(accepted)
        .map((applicant) => applicant.id)
        .toList();
    final lostAtMayClose = [
      for (final applicant in workflow.applicants)
        if (!applicant.hasJoined &&
            const {
              PublicDemoApplicantStage.applied,
              PublicDemoApplicantStage.resumeReviewed,
              PublicDemoApplicantStage.interviewed,
            }.contains(applicant.stage))
          applicant,
    ];
    var nextWorkflow = workflow.joinAndKeepOnly(
      applicantIds: joinIds,
      week: week,
      currentFiscalCloseId: PublicDemoFiscalCloseId.forMonth(state.month),
    );
    final joinedNow = nextWorkflow.applicants
        .where((applicant) => applicant.hasJoined)
        .toList();
    nextWorkflow = nextWorkflow
        .withJoinedEngineers(joinedNow)
        .assignOrderedForMay();

    // Matches the pre-cutover widget exactly: assignedEngineerIds comes
    // from the post-join/post-assignment workflow, while moraleByEngineerId
    // is read from THIS aggregate's own pre-transition workflow — see
    // `_closeGrowth` below and its call site here.
    // 参画の1か月分を数えるのは、5月に実際に稼働して請求した人（5月を始めた
    // 時点の契約の行）だけ。5月中に受注した人・入社前に受注した人は6月から
    // なので数えない。以前は受注済み全員を数えていて、契約期間の開始月が
    // 1か月早い「5月から」になっていた（稼ぐ力の実績・経歴の月数も同じ）.
    final grown = _closeGrowth(
      workflow.assignedEngineerIds(month: state.month),
      workflow: nextWorkflow,
      // 参画した月数を数えるのは、締めの前からあった契約だけ. この締めで
      // できた行（5月に受注した人・入社した人の契約）は、5月は請求して
      // いない. 数えると「参画開始5月」になり、提案時の「6月〜」と食い違う.
      creditableEngineerIds: {
        for (final assignment in workflow.assignments) assignment.engineerId,
      },
    );
    final closedState = _withReceivableShares(
      PublicDemoMonthlyClose.closeMay(
        state: grown.state,
        workflow: grown.workflow,
        monthlyExpenses: expenses,
        assignedRates: billingRates,
        acceptedHires: hires,
        hiredWithOrders: ordered,
      ).state,
      billedState: state,
      billedWorkflow: workflow,
    );
    // 序盤の選択肢を絞る（2026-12-16）: 4月に落ちた人も5月に提案し直して
    // 受注できる。その人の契約の行は [assignOrderedForMay] が作るので、
    // 配属数もその行に合わせる（6月の配属数＝契約の行の数）.
    final assignedInJune = grown.workflow.assignedEngineerIds(month: 6).length;
    final countedState =
        closedState.month == 6 && closedState.engineersAssigned < assignedInJune
        ? closedState.copyWith(
            engineersAssigned: assignedInJune,
            engineersWaiting: closedState.engineerCount - assignedInJune,
          )
        : closedState;
    final finalState = countedState.copyWith(
      engineerRuntimes: [
        ...countedState.engineerRuntimes,
        for (final applicant in joinedNow)
          _runtimeForJoined(
            applicant,
            state.runSeed,
            joinMonth: state.month + 1,
          ),
      ],
    );
    var closed = _afterClose(
      _copyWith(state: finalState, workflow: grown.workflow),
    );
    // 5月の締めで名簿から外れる、返事を待っていた応募者（面接しなかった人・
    // 面接して保留の人）も、他社に決まった通知を1人1行で出す（2026-12-22
    // 確認テストプレイ: 5月に面接しなかった応募者が通知なしで消えた）.
    for (final lost in lostAtMayClose) {
      closed = closed._withStoryEvent(
        state.month,
        PublicDemoClientBook.lostToOtherLine(lost.name),
      );
    }
    return closed;
  }

  /// Closes June: also joins any applicant hired this month (Issue #221
  /// FIRST-FUN-YEAR — see [_joinAcceptedApplicants]) before Growth and the
  /// finance close run.
  PublicDemoAggregate closeJune({
    required int assignedInJuly,
    required int monthlyExpenses,
  }) {
    if (state.month != 6 || state.isMonthCloseBlocked) return this;
    final priced = _priced();
    if (!identical(priced, this)) {
      return priced.closeJune(
        assignedInJuly: assignedInJuly,
        monthlyExpenses: monthlyExpenses,
      );
    }
    final expenses = monthlyExpenses + managementExpenseAdjustmentFor(6);
    final joined = _joinAcceptedApplicants();
    // 締める月に働いた人だけ（この締めで入社する人は翌月から）.
    final grown = _closeGrowth(
      workflow.assignedEngineerIds(month: state.month),
      workflow: joined.workflow,
    );
    final priced6 = _priceWithJoiners(
      grown.state.recordNewJoins(
        joined.newlyJoined,
        joinedWithOrders: joined.newlyJoinedWithOrders,
      ),
      grown.workflow,
      joined.newlyJoined,
    );
    // 請求は入社前の名簿のまま（見込み・プレビューと同じ [billingRates]）.
    // 入社する人は締めた後に足し、翌月から数える.
    final closedState = _withReceivableShares(
      PublicDemoMonthlyClose.closeJune(
        state: grown.state,
        monthlyExpenses: expenses,
        assignedRates: billingRates,
        assignedInJuly: assignedInJuly,
      ).state,
      billedState: grown.state,
      billedWorkflow: workflow,
    ).recordNewJoins(
      joined.newlyJoined,
      joinedWithOrders: joined.newlyJoinedWithOrders,
    );
    return _afterClose(
      _copyWith(
        state: _withNewEngineerRuntimes(closedState, joined.newlyJoined),
        workflow: priced6,
      ),
    );
  }

  /// Closes July (reads `workflow.joinedApplicants` — the full
  /// authoritative derived set, never a caller-chosen subset — for the
  /// summer bonus itself; an applicant hired this same July joins
  /// alongside it, exactly like [closeJune], but starts payroll/bonus
  /// eligibility next month, matching how a new hire never back-dates into
  /// the very month they joined).
  ///
  /// The zero plan always permits the mandatory close, including a negative
  /// result. An unaffordable paid plan is rejected before Growth, AR, or any
  /// expense — or this month's join — is applied: see
  /// [PublicDemoMonthlyClose.closeJuly].
  PublicDemoAggregate closeJuly({required int monthlyExpenses}) {
    if (state.month != 7 || state.isMonthCloseBlocked) return this;
    final priced = _priced();
    if (!identical(priced, this)) {
      return priced.closeJuly(monthlyExpenses: monthlyExpenses);
    }
    final expenses = monthlyExpenses + managementExpenseAdjustmentFor(7);
    final preview = PublicDemoMonthlyClose.previewJuly(
      state: state,
      monthlyExpenses: expenses,
      assignedRates: billingRates,
      applicants: workflow.joinedApplicants,
      plan: state.summerBonusSelection,
      assessedBonus: assessedBonusAmount,
    );
    if (!preview.isEligible) return this;
    final joined = _joinAcceptedApplicants();
    // 締める月に働いた人だけ（この締めで入社する人は翌月から）.
    final grown = _closeGrowth(
      workflow.assignedEngineerIds(month: state.month),
      workflow: joined.workflow,
    );
    final pricedWorkflow = _priceWithJoiners(
      grown.state.recordNewJoins(
        joined.newlyJoined,
        joinedWithOrders: joined.newlyJoinedWithOrders,
      ),
      grown.workflow,
      joined.newlyJoined,
    );
    // 請求は入社前の名簿のまま（見込み・プレビューと同じ [billingRates]）.
    // 入社する人は締めた後に足し、翌月から数える.
    final closedState = _withReceivableShares(
      PublicDemoMonthlyClose.closeJuly(
        state: grown.state,
        monthlyExpenses: expenses,
        assignedRates: billingRates,
        applicants: workflow.joinedApplicants,
        assessedBonus: assessedBonusAmount,
      ).state,
      billedState: grown.state,
      billedWorkflow: workflow,
    ).recordNewJoins(
      joined.newlyJoined,
      joinedWithOrders: joined.newlyJoinedWithOrders,
    );
    return _afterClose(
      _copyWith(
        state: _withNewEngineerRuntimes(closedState, joined.newlyJoined),
        workflow: pricedWorkflow,
      ),
    );
  }

  /// Closes any ordinary month from August through March: also joins any
  /// applicant hired this month (Issue #221 FIRST-FUN-YEAR), exactly like
  /// [closeJune]/[closeJuly] — recruitment media stays legal through month 8
  /// ([PublicDemoState.canUseRecruitmentMediaInMonth]), so an August hire
  /// joins here at month 8's own close; later months keep this generalized
  /// too, since nothing prevents an already-accepted offer from a prior
  /// month reaching this close instead (e.g. a retried/delayed close).
  PublicDemoAggregate closeOrdinaryMonth({required int monthlyExpenses}) {
    if (state.month < 8 ||
        state.month > state.runEndMonth ||
        state.isMonthCloseBlocked) {
      return this;
    }
    final closedMonth = state.month;
    // 製品版3モード: 目的達成モードは、年度の3月の締めで企業価値が目標に
    // 届いていれば、その3月でプレイを終える（届かなければ翌年へ続く）.
    final goal = state.playMode.goal;
    if (goal != null &&
        PublicDemoCalendar.isFiscalYearEnd(closedMonth) &&
        closedMonth < state.runEndMonth) {
      final ending = _copyWith(
        state: state.withPlayMode(state.playMode.endingAt(closedMonth)),
      )._closeOrdinaryMonthOnce(monthlyExpenses: monthlyExpenses);
      if (!ending.state.financialStatus.isTerminal &&
          !ending.state.isRescuePending &&
          ending.enterpriseValue.value >= goal.targetValue) {
        return ending._withYearValueRecorded(closedMonth);
      }
    }
    return _closeOrdinaryMonthOnce(
      monthlyExpenses: monthlyExpenses,
    )._withYearValueRecorded(closedMonth);
  }

  /// 今の企業価値（会計の「評価見込み」と同じ式）.
  PublicDemoEnterpriseValueBreakdown get enterpriseValue =>
      PublicDemoEnterpriseValue.evaluate(
        state: state,
        workflow: workflow,
        departureCount: management.departuresInYearOf(state.month),
      );

  /// 製品版3モード: 年度の3月を締めたら、その年の企業価値を残す（年の
  /// 変わり目の結果と最後の結果に使う）. 体験版は何も足さない.
  PublicDemoAggregate _withYearValueRecorded(int closedMonth) {
    if (!state.playMode.isProduct ||
        !PublicDemoCalendar.isFiscalYearEnd(closedMonth) ||
        state.financialStatus.isTerminal ||
        state.isRescuePending) {
      return this;
    }
    final year = PublicDemoCalendar.yearOf(closedMonth);
    var mode = state.playMode.withYearValue(year, enterpriseValue.value);
    // 年をまたいで続くなら、次の年の期首の現金と採用数も残す（年度結果の
    // 「期首→期末」と「この一年の採用」を、その年だけの数字にする）.
    if (closedMonth < state.runEndMonth) {
      mode = mode.withYearStart(
        year: year + 1,
        cash: state.cash,
        hires: state.joinedApplicantIds.length,
      );
    }
    return _copyWith(state: state.withPlayMode(mode));
  }

  PublicDemoAggregate _closeOrdinaryMonthOnce({required int monthlyExpenses}) {
    final priced = _priced();
    if (!identical(priced, this)) {
      return priced._closeOrdinaryMonthOnce(monthlyExpenses: monthlyExpenses);
    }
    final expenses =
        monthlyExpenses + managementExpenseAdjustmentFor(state.month);
    final joined = _joinAcceptedApplicants();
    // 締める月に働いた人だけ（この締めで入社する人は翌月から）.
    final grown = _closeGrowth(
      workflow.assignedEngineerIds(month: state.month),
      workflow: joined.workflow,
    );
    final pricedWorkflow = _priceWithJoiners(
      grown.state.recordNewJoins(
        joined.newlyJoined,
        joinedWithOrders: joined.newlyJoinedWithOrders,
      ),
      grown.workflow,
      joined.newlyJoined,
    );
    // 請求は入社前の名簿のまま（見込み・プレビューと同じ [billingRates]）.
    // 入社する人は締めた後に足し、翌月から数える.
    final closedState = _withReceivableShares(
      PublicDemoMonthlyClose.closeOrdinaryMonth(
        state: grown.state,
        monthlyExpenses: expenses,
        assignedRates: billingRates,
        bonusAmount: assessedBonusAmount ?? 0,
      ).state,
      billedState: grown.state,
      billedWorkflow: workflow,
    ).recordNewJoins(
      joined.newlyJoined,
      joinedWithOrders: joined.newlyJoinedWithOrders,
    );
    return _afterClose(
      _copyWith(
        state: _withNewEngineerRuntimes(closedState, joined.newlyJoined),
        workflow: pricedWorkflow,
      ),
    );
  }

  /// Joins every applicant with a genuinely accepted offer for this
  /// aggregate's current month and folds them into the authoritative
  /// engineer roster (Issue #221 FIRST-FUN-YEAR: generalizes [closeMay]'s
  /// founding-cohort join step — previously the only month-end close that
  /// ever joined anyone — to every later month-end close, so a June-or-later
  /// hire actually becomes an employee too, not just May's cohort).
  ///
  /// Unlike [closeMay]'s `joinAndKeepOnly`, this never prunes
  /// [PublicDemoWorkflowState.applicants] down to the accepted subset: that
  /// pruning was a one-time founding-cohort cutoff specific to May, and
  /// recruitment keeps running every month after that — see
  /// [PublicDemoWorkflowState.joinAcceptedForFiscalClose]'s own doc.
  ///
  /// A newly joined applicant who also already won a pre-entry order
  /// ([PublicDemoWorkflowState.appendPreEntryOrderAssignments]) gets a real
  /// assignment here too — PR #222 review finding: without this, that
  /// already-earned order was silently discarded, downgrading them to a
  /// plain waiting engineer forced to redo Sales/Matching from scratch.
  /// [newlyJoinedWithOrders] reports how many, so callers can fold them
  /// into the headcount/assigned projection ([PublicDemoState
  /// .recordNewJoins]) exactly like May's own `juneOrdered` cohort.
  ///
  /// Callers below still finish the headcount/roster projection themselves
  /// — via [PublicDemoState.recordNewJoins] and [_withNewEngineerRuntimes]
  /// — using [newlyJoined]/[newlyJoinedWithOrders], because each caller
  /// commits its own [PublicDemoState] at a different point (before/after
  /// Growth, before/after the summer-bonus preview gate).
  ({
    PublicDemoWorkflowState workflow,
    List<PublicDemoApplicant> newlyJoined,
    int newlyJoinedWithOrders,
  })
  _joinAcceptedApplicants() {
    final nextWorkflow = workflow.joinAcceptedForFiscalClose(
      week: state.month * 4,
      currentFiscalCloseId: PublicDemoFiscalCloseId.forMonth(state.month),
    );
    final newlyJoined = nextWorkflow.applicants
        .where(
          (applicant) =>
              applicant.hasJoined &&
              !state.joinedApplicantIds.contains(applicant.id),
        )
        .toList();
    if (newlyJoined.isEmpty) {
      return (
        workflow: nextWorkflow,
        newlyJoined: newlyJoined,
        newlyJoinedWithOrders: 0,
      );
    }
    final newlyJoinedWithOrders = newlyJoined
        .where(
          (applicant) =>
              applicant.stage == PublicDemoApplicantStage.juneOrdered,
        )
        .length;
    return (
      workflow: nextWorkflow
          .withJoinedEngineers(newlyJoined)
          .appendPreEntryOrderAssignments(newlyJoined),
      newlyJoined: newlyJoined,
      newlyJoinedWithOrders: newlyJoinedWithOrders,
    );
  }

  /// Appends an engineer runtime for each of [newlyJoined] to [state]'s own
  /// (already up to date) [PublicDemoEngineerRuntime] list — the same
  /// append [closeMay] already performs for May's cohort, reused here for
  /// every later month-end close.
  PublicDemoState _withNewEngineerRuntimes(
    PublicDemoState state,
    List<PublicDemoApplicant> newlyJoined,
  ) => newlyJoined.isEmpty
      ? state
      : state.copyWith(
          engineerRuntimes: [
            ...state.engineerRuntimes,
            for (final applicant in newlyJoined)
              _runtimeForJoined(
                applicant,
                state.runSeed,
                joinMonth: state.month + 1,
              ),
          ],
        );

  /// This is called only by the month-end commands above, after all
  /// current-month work/contract decisions and before the next month
  /// transition — mirrors the pre-cutover widget's own `_closeGrowth`
  /// helper exactly, including reading `moraleByEngineerId` from THIS
  /// aggregate's own (pre-transition) [workflow], never [workflow]'s
  /// [workflow] parameter override below.
  ///
  /// CORE-GAMEPLAY Phase 7B: also feeds each currently-assigned engineer's
  /// genuine project [Industry] (via [_industryByEngineerId]) into the same
  /// Growth call — see [PublicDemoState.applyMonthlyGrowth]'s own doc — and,
  /// only when Growth actually changed something this month (never on a
  /// fiscalYearCompleted/already-applied-month no-op), credits
  /// [PublicDemoWorkflowState.creditAssignmentMonths] with the exact same
  /// [assignedEngineerIds] set, so [PublicDemoAssignment.monthsCredited]
  /// stays in lockstep with Growth's own once-per-month application — never
  /// a second, independently-gated counter. [workflow] lets [closeMay]
  /// resolve/credit against its own post-join/post-assignment roster
  /// (`nextWorkflow`) rather than this aggregate's pre-transition one, the
  /// same split the pre-existing `moraleByEngineerId` comment above already
  /// documents; every other caller omits it and gets [this.workflow].
  /// Returns both halves atomically — no caller may apply the state half
  /// without the workflow half, or vice versa.
  ({PublicDemoState state, PublicDemoWorkflowState workflow}) _closeGrowth(
    Set<String> assignedEngineerIds, {
    PublicDemoWorkflowState? workflow,
    Set<String>? creditableEngineerIds,
  }) {
    final effectiveWorkflow = workflow ?? this.workflow;
    final grownState = state.applyMonthlyGrowth(
      assignedEngineerIds: assignedEngineerIds,
      moraleByEngineerId: PublicDemoSatisfaction.byEngineerId(
        state: state,
        workflow: this.workflow,
      ),
      industryByEngineerId: _industryByEngineerId(
        assignedEngineerIds,
        workflow: effectiveWorkflow,
      ),
    );
    return (
      state: grownState,
      workflow: identical(grownState, state)
          ? effectiveWorkflow
          : effectiveWorkflow.creditAssignmentMonths(
              creditableEngineerIds == null
                  ? assignedEngineerIds
                  : assignedEngineerIds.intersection(creditableEngineerIds),
            ),
    );
  }

  /// CORE-GAMEPLAY Phase 7B: the real [Industry] of every currently-assigned
  /// engineer's genuine Phase 6 project-bound assignment, resolved purely
  /// from `(state.runSeed, PublicDemoAssignment.projectId)` via
  /// [PublicDemoSeededProjectGenerator.regenerate] — the exact same
  /// resolution [PublicDemoAggregate.endAssignment] uses for its
  /// [CareerHistoryEntry], so both share one derivation instead of two that
  /// could quietly drift apart. Omits any engineer whose assignment has no
  /// `projectId` (the generic, project-agnostic path — see that field's own
  /// doc) or whose id resolves to nothing: never a fabricated industry.
  Map<String, Industry> _industryByEngineerId(
    Set<String> assignedEngineerIds, {
    required PublicDemoWorkflowState workflow,
  }) {
    final result = <String, Industry>{};
    for (final assignment in workflow.assignments) {
      if (!assignedEngineerIds.contains(assignment.engineerId)) continue;
      final projectId = assignment.projectId;
      if (projectId == null) continue;
      final candidate = PublicDemoSeededProjectGenerator.regenerate(
        runSeed: state.runSeed,
        projectId: projectId,
      );
      if (candidate != null) {
        result[assignment.engineerId] = candidate.project.industry;
      }
    }
    return result;
  }
}

/// Result of [PublicDemoAggregate.completeInterview] (WORKFLOW-STATE-1AB
/// FIX3 P1-1). [aggregate] is the new authoritative aggregate on
/// [PublicDemoInterviewCompletionStatus.completed], or the unchanged
/// original aggregate for any other status.
class PublicDemoInterviewCompletionResult {
  const PublicDemoInterviewCompletionResult._({
    required this.aggregate,
    required this.status,
  });

  final PublicDemoAggregate aggregate;
  final PublicDemoInterviewCompletionStatus status;

  bool get isCompleted =>
      status == PublicDemoInterviewCompletionStatus.completed;
}

enum PublicDemoInterviewCompletionStatus {
  completed,
  alreadyInterviewed,
  noSalesSlot,
  fiscalYearCompleted,
  unknownApplicant,

  /// SES First Fun Quarter Mission Phase 4 (Document Screening): the
  /// applicant was already declined (pre- or post-interview) — see
  /// [PublicDemoAggregate.completeInterview]'s own doc for why this is
  /// checked before any sales-slot consumption.
  rejected,
}

/// Generator hook for [PublicDemoAggregate.recruit] — tests substitute a
/// deterministic/failing generator; production uses the default pool-based
/// generator.
typedef PublicDemoRecruitmentCandidateGenerator =
    List<PublicDemoApplicant> Function({
      required int month,
      required PublicDemoRecruitmentMedium medium,
      required int count,
    });

/// Read-only facts about a recruitment-media purchase attempt
/// (WORKFLOW-STATE-1AB FIX3 P1-2). [aggregate] is the single new
/// authoritative root on success — cash and generated applicants always
/// arrive together — or null on failure, when neither changed. There is no
/// way to read a committed [PublicDemoState] or [PublicDemoWorkflowState]
/// independently of the other from this result.
class PublicDemoRecruitmentTransactionResult {
  const PublicDemoRecruitmentTransactionResult._({
    required this.aggregate,
    required this.medium,
    required this.chargedAmount,
    required this.generatedApplicants,
    required this.status,
  });

  final PublicDemoAggregate? aggregate;
  final PublicDemoRecruitmentMedium medium;
  final int chargedAmount;
  final List<PublicDemoApplicant> generatedApplicants;
  final PublicDemoRecruitmentTransactionStatus status;

  bool get isSuccess =>
      status == PublicDemoRecruitmentTransactionStatus.success;
}

enum PublicDemoRecruitmentTransactionStatus {
  success,
  alreadyUsedThisMonth,
  insufficientCash,
  generationFailed,
  blockedByFinancialShortage,
}

/// Pure, all-or-nothing recruitment-media purchase calculation — INTERNAL
/// HELPER tier (WORKFLOW-STATE-1AB FIX4): takes and returns only
/// [PublicDemoState] values (never a [PublicDemoWorkflowState] or a
/// [PublicDemoAggregate]), so it cannot itself commit anything as
/// authoritative. It is public, and directly testable, for the same reason
/// [PublicDemoMonthlyClose] and [PublicDemoState.advanceToJune] are public:
/// exercising pure month/cash/generation validation logic in isolation does
/// not require, and must not require, fabricating a whole authoritative
/// aggregate. [PublicDemoAggregate.recruit] is the sole production caller
/// that actually commits this calculation's output (cash) together with
/// the generated applicants (workflow) into one new aggregate — nothing
/// about this class alone lets a caller retain only one half.
class PublicDemoRecruitmentCalculation {
  const PublicDemoRecruitmentCalculation({
    PublicDemoRecruitmentCandidateGenerator? candidateGenerator,
    this.openedApplicantCounts = false,
    this.extraApplicantRollBonus = 0,
  }) : _candidateGenerator = candidateGenerator;

  /// 序盤の選択肢を絞る（2026-12-16）: 募集が開いた後の本番の応募数
  /// （0〜3人、来ない月もある）を使うか.
  final bool openedApplicantCounts;

  /// 市場の常駐化（2026-12-24）: フルリモート可の分の応募人数の抽選の点.
  final int extraApplicantRollBonus;

  /// Null means "use the production default" -- resolved inside [execute],
  /// not at construction time, because the default (CORE-GAMEPLAY Phase 2:
  /// seeded recruitment) needs [PublicDemoState.runSeed], which is only
  /// available once a [state] is actually supplied to [execute]. This
  /// keeps the public [PublicDemoRecruitmentCandidateGenerator] typedef
  /// itself unchanged (still just `(month, medium, count)`), so every
  /// existing test/caller that substitutes its own generator is unaffected.
  final PublicDemoRecruitmentCandidateGenerator? _candidateGenerator;

  PublicDemoRecruitmentCalculationResult execute({
    required PublicDemoState state,
    required PublicDemoRecruitmentMedium medium,
  }) {
    if (!state.canUseRecruitmentMediaInMonth(state.month)) {
      return PublicDemoRecruitmentCalculationResult._(
        state: state,
        medium: medium,
        chargedAmount: 0,
        generatedApplicants: const [],
        status: PublicDemoRecruitmentTransactionStatus.alreadyUsedThisMonth,
      );
    }
    if (!publicDemoCanAfford(state.cash, medium.cost)) {
      return PublicDemoRecruitmentCalculationResult._(
        state: state,
        medium: medium,
        chargedAmount: 0,
        generatedApplicants: const [],
        status: PublicDemoRecruitmentTransactionStatus.insufficientCash,
      );
    }

    final generator = _candidateGenerator ?? _defaultGenerator(state.runSeed);
    // 再設計 第2段階: 採用は通年（4〜2月）、閑散月は応募が減る.
    // 序盤の選択肢を絞る（2026-12-16）: 募集が開いてから（創業メンバー2人
    // とも参画した後）の本番の応募は0〜3人（来ない月もある）.
    final count = _candidateGenerator == null && openedApplicantCounts
        ? PublicDemoRecruitmentSeason.seededApplicantCountFor(
            runSeed: state.runSeed,
            medium: medium,
            month: state.month,
            rollBonus:
                PublicDemoOffice.stageIn(
                  state.management,
                  state.month,
                ).applicantRollBonus +
                // Pマーク／ISMS（2026-12-20）: 応募が少し増える.
                PublicDemoPrivacy.applicantRollBonusIn(
                  state.management,
                  state.month,
                ) +
                // 市場の常駐化（2026-12-24）: フルリモート可なら応募が集まる.
                extraApplicantRollBonus +
                // 業界ニュース（2026-12-20）: 転職市場・大手の採用で応募が動く.
                PublicDemoIndustryNews.applicantRollIn(
                  state.management,
                  state.runSeed,
                  state.month,
                ),
            extraApplicants: PublicDemoWelfare.packageIn(
              state.management,
              state.month,
            ).extraApplicants,
          )
        : PublicDemoRecruitmentSeason.applicantCountFor(medium, state.month);
    final applicants = generator(
      month: state.month,
      medium: medium,
      count: count,
    );
    if (applicants.length != count) {
      return PublicDemoRecruitmentCalculationResult._(
        state: state,
        medium: medium,
        chargedAmount: 0,
        generatedApplicants: const [],
        status: PublicDemoRecruitmentTransactionStatus.generationFailed,
      );
    }

    final committed = state
        .copyWith(cash: state.cash - medium.cost)
        .recordRecruitmentSpend(medium.cost)
        .markRecruitmentMediaUsed(state.month);
    return PublicDemoRecruitmentCalculationResult._(
      state: committed,
      medium: medium,
      chargedAmount: medium.cost,
      generatedApplicants: List.unmodifiable(applicants),
      status: PublicDemoRecruitmentTransactionStatus.success,
    );
  }

  /// Production default (CORE-GAMEPLAY Phase 2): reuses the main engine's
  /// [ApplicantGenerator] via [PublicDemoSeededRecruitmentGenerator], seeded
  /// from this playthrough's own [PublicDemoState.runSeed], instead of the
  /// fixed/cyclic template pool this generator replaced (see
  /// `docs/reports/SES_CORE-GAMEPLAY_Phase2_Random-Recruitment_Result.md`).
  static PublicDemoRecruitmentCandidateGenerator _defaultGenerator(
    int runSeed,
  ) =>
      ({required month, required medium, required count}) =>
          PublicDemoSeededRecruitmentGenerator.generate(
            runSeed: runSeed,
            month: month,
            medium: medium,
            count: count,
          );
}

/// Read-only result of [PublicDemoRecruitmentCalculation.execute] — a pure
/// [PublicDemoState] value, not connected to any [PublicDemoAggregate].
class PublicDemoRecruitmentCalculationResult {
  const PublicDemoRecruitmentCalculationResult._({
    required this.state,
    required this.medium,
    required this.chargedAmount,
    required this.generatedApplicants,
    required this.status,
  });

  final PublicDemoState state;
  final PublicDemoRecruitmentMedium medium;
  final int chargedAmount;
  final List<PublicDemoApplicant> generatedApplicants;
  final PublicDemoRecruitmentTransactionStatus status;

  bool get isSuccess =>
      status == PublicDemoRecruitmentTransactionStatus.success;
}
