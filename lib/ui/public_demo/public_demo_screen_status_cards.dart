part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: 状態ラベルと共通カード。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SStatusCards on _S {
  int engineerStep(PublicDemoEngineerSales e) => switch (e.stage) {
    PublicDemoSalesStage.waiting || PublicDemoSalesStage.skillSheet => 0,
    PublicDemoSalesStage.selling => 1,
    PublicDemoSalesStage.introduced => 2,
    PublicDemoSalesStage.partnerInterviewPassed ||
    PublicDemoSalesStage.partnerInterviewFailed => 3,
    PublicDemoSalesStage.clientInterviewPassed ||
    PublicDemoSalesStage.clientInterviewFailed => 4,
    PublicDemoSalesStage.ordered => 5,
  };

  /// SES EMPLOYEE STATUS UNIFIED DISPLAY (Fresh Audit,
  /// docs/reports/SES_FIRST-FUN-YEAR_Employee-Status-Unified-Display_Fresh-Audit.md):
  /// the single place this screen resolves an engineer's player-facing
  /// status (label + badge tone together), delegating to the pure
  /// [PublicDemoEmployeeStatusResolver]. Replaces the three independently
  /// hand-maintained functions the Fresh Audit found: the former
  /// `_currentEmployeeStatusLabel` (社員タブ label), the former
  /// `_employeeStatusTone` (社員タブ badge color), and each SkillSheet call
  /// site ([_openSkillSheetReview]/[_viewEmployeeSkillSheet]) passing raw
  /// `engineerStatus(engineer)` straight through as `statusLabel`.
  ///
  /// This fixes both inconsistencies the Fresh Audit confirmed by tracing
  /// the code (§3), plus the PR #238 review follow-up below:
  ///  * An already-`ordered`+currently-assigned engineer's SkillSheet used
  ///    to keep showing the stale '翌月参画予定' while the roster/HOME
  ///    already said '参画中' for the same person — SkillSheet now reads
  ///    this same resolved display, so it cannot disagree.
  ///  * A field-sales-ready `waiting` engineer (or any other non-training
  ///    status) with this month's training also selected
  ///    (`PublicDemoState.trainingSelections`) used to show the correct
  ///    '営業可能' text painted in the training (red) tone — the resolver
  ///    never lets `trainingSelections` override label or tone at all (see
  ///    [PublicDemoEmployeeStatusResolver.resolve]'s own doc), so text and
  ///    color can no longer disagree.
  ///  * (found during this consolidation, not by the original audit) the
  ///    former `_employeeStatusTone` treated *any* currently-assigned
  ///    engineer as the 参画中 tone, without the label's own
  ///    `stage == ordered` requirement — an engineer whose assignment was
  ///    just ended mid-month while this month's revenue still counts them
  ///    (`PublicDemoWorkflowState.endAssignment`'s documented pre-July
  ///    "row kept, stage reset to waiting" case) is genuinely back at
  ///    `waiting` and could show a green 参画中 tone next to a
  ///    研修が必要/営業可能 label. One shared condition for both label and
  ///    tone closes this too.
  ///  * PR #238 review follow-up (P1): the first version of this resolver
  ///    still fell back to the caller-supplied raw `engineerStatus` label
  ///    for every sales-pipeline sub-stage and for an `ordered`-but-not-yet-
  ///    assigned engineer, so the roster/SkillSheet kept showing the
  ///    un-collapsed raw text (営業準備/案件紹介済/各選考通過・不合格/翌月参画予定)
  ///    instead of Fresh Audit §4's actual six-value taxonomy. Fixed inside
  ///    [PublicDemoEmployeeStatusResolver.resolve] itself — see that
  ///    method's own doc — with no change needed here beyond dropping the
  ///    now-removed `rawStageLabel` argument below.
  ///
  /// Reads only existing authoritative facts already used elsewhere on this
  /// screen ([_currentlyAssignedEngineerIds], [readyForFieldSales],
  /// [_fieldSalesActionReachableThisMonth]) — no new domain authority, enum,
  /// or persisted field. `engineerStatus`'s own raw 9-stage switch is
  /// unchanged and still backs the sales-pipeline detail views that
  /// legitimately keep showing it verbatim ([engineerStep]'s
  /// `PublicDemoSalesProgress` stepper, the Sales tab) — only the
  /// card-level player-facing status this resolver computes now differs
  /// from it on purpose.
  ///
  /// HOME Freeze: HOME's own [_officeStageStatusFor] is deliberately NOT
  /// routed through this resolver in this change. Every prior consolidation
  /// touching this same status logic (#231, Employee UI Phase 1; #235/#236)
  /// explicitly left `_officeStageStatusFor` byte-for-byte untouched rather
  /// than share even logically-equivalent code with it, treating any diff
  /// inside HOME-owned code as HOME Freeze risk regardless of behavior
  /// preservation. This change follows that same established precedent:
  /// HOME's Office Stage keeps its own separate, unchanged implementation,
  /// still built on the raw `engineerStatus` switch. On the 参画中/参画予定
  /// split, HOME reads the exact same underlying fact this resolver does
  /// (`stage == ordered && isCurrentlyAssigned`) and shows the same '参画中'
  /// text, so the two cannot disagree there. On every sales-pipeline
  /// sub-stage (and on the exact wording of an `ordered`-but-not-yet-
  /// assigned engineer — HOME still says '翌月参画予定', the roster/SkillSheet
  /// now say '参画予定'), HOME intentionally still shows the raw, un-
  /// collapsed `engineerStatus` label rather than this resolver's unified
  /// 営業中/参画予定 buckets — a known, tracked cross-surface wording gap
  /// (see the governing plan's own Update history entry for this Issue),
  /// not a regression this PR introduced. Routing HOME through this
  /// resolver is a safe, ready-to-do follow-up once HOME Freeze is lifted or
  /// explicitly confirmed to allow a behavior-preserving internal refactor.
  PublicDemoEmployeeStatusDisplay _employeeStatusDisplayFor(
    PublicDemoEngineerSales engineer,
  ) => PublicDemoEmployeeStatusResolver.resolve(
    stage: engineer.stage,
    isCurrentlyAssigned: _currentlyAssignedEngineerIds.contains(engineer.id),
    isReadyForFieldSales: readyForFieldSales(engineer.id),
    fieldSalesActionReachableThisMonth: _fieldSalesActionReachableThisMonth(
      engineer,
    ),
    // SES First Fun Quarter AI Replay Audit #2 P1-2 Fresh Audit fix: see
    // [_officeStageStatusFor]'s own doc and
    // [PublicDemoEmployeeStatusResolver.resolve]'s `isActivelyAssignedAtWaitingStage`
    // doc for the exact case this covers (a pre-entry-order joiner, still
    // `stage == waiting`). Reads the same shared, non-HOME-owned helper HOME
    // itself now reads — one authoritative fact, not two.
    isActivelyAssignedAtWaitingStage:
        engineer.stage == PublicDemoSalesStage.waiting &&
        _hasActiveAssignmentDespiteWaitingStage(engineer.id),
    isNextPlacementCommitted: _game.isNextPlacementCommitted(engineer.id),
  );

  /// PR #233 Codex review (P2): [_employeeStatusDisplayFor]'s '営業可能'
  /// must only be shown in a month where `_employeeNextActionsSection`'s
  /// `ec(i)` card — the only control that can actually start selling
  /// (スキルシート確認/営業開始) — is reachable for THIS engineer; otherwise the
  /// roster would name an action with no control anywhere on screen to take
  /// it (a new dead end this Issue explicitly forbids). Mirrors `ec(i)`'s
  /// own render conditions in `_employeeNextActionsSection` exactly,
  /// simplified using the facts already established by the `waiting`-stage
  /// caller (never `ordered`, never currently assigned):
  ///  * April (4) through February (14): `ec(i)` renders every month in
  ///    this range for every not-yet-`ordered`, not-currently-assigned
  ///    engineer — April unconditionally, May-June per Issue #243
  ///    FIRST-FUN-YEAR P1 (Fresh Audit Finding 1: previously May rendered
  ///    `ec(i)` for nobody and June only for a later-joined hire, leaving
  ///    a founding engineer stuck mid-pipeline with no reachable action for
  ///    two months), and July-February via RECOVERY-LOOP-1.
  ///  * March (15): `ec(i)` is never rendered at all this screen, in any
  ///    branch — so '営業可能' falls back to the plain, pre-existing
  ///    [engineerStatus] label there instead (the fiscal year's final,
  ///    no-recovery month).
  /// '研修が必要' needs no such gating: `_employeeGrowthSection`'s internal-
  /// training card is unconditionally reachable every month from May
  /// through March (`s.month >= 5`), independently of `ec(i)`.
  bool _fieldSalesActionReachableThisMonth(PublicDemoEngineerSales engineer) {
    return s.month >= 4 && s.month < s.runEndMonth;
  }

  String applicantStatus(PublicDemoApplicant a) => switch (a.stage) {
    PublicDemoApplicantStage.applied => '応募',
    PublicDemoApplicantStage.resumeReviewed => '書類確認済',
    PublicDemoApplicantStage.interviewed => '採用面接済',
    PublicDemoApplicantStage.rejected => '不採用',
    PublicDemoApplicantStage.offerAccepted => '内定承諾',
    PublicDemoApplicantStage.offerDeclined => '内定辞退',
    PublicDemoApplicantStage.preEntrySkillSheet => '入社前営業準備',
    PublicDemoApplicantStage.preEntrySelling => '入社前営業中',
    PublicDemoApplicantStage.preEntryIntroduced => '案件紹介済',
    PublicDemoApplicantStage.preEntryPartnerPassed => '上位会社の書類選考通過',
    PublicDemoApplicantStage.preEntryPartnerFailed => '上位会社の書類選考不合格',
    PublicDemoApplicantStage.preEntryClientPassed => '客先の書類選考通過',
    PublicDemoApplicantStage.preEntryClientFailed => '客先の書類選考不合格',
    PublicDemoApplicantStage.juneOrdered => '入社・参画予定',
  };

  /// SES SALES Visual Complete: the badge color for [applicantStatus]'s own
  /// verbatim label — a closed/won stage (内定承諾, 各選考通過,
  /// 入社・参画予定) reads positive, a closed/lost stage (不採用, 内定辞退,
  /// 各選考不合格) reads negative, and everything still moving through the
  /// pipeline reads inProgress. Reads only [a.stage] — the same fact
  /// [applicantStatus] itself switches on — so the two can never disagree.
  PublicDemoSalesStatusTone _applicantStatusTone(PublicDemoApplicant a) =>
      switch (a.stage) {
        PublicDemoApplicantStage.rejected ||
        PublicDemoApplicantStage.offerDeclined ||
        PublicDemoApplicantStage.preEntryPartnerFailed ||
        PublicDemoApplicantStage.preEntryClientFailed =>
          PublicDemoSalesStatusTone.negative,
        PublicDemoApplicantStage.offerAccepted ||
        PublicDemoApplicantStage.preEntryPartnerPassed ||
        PublicDemoApplicantStage.preEntryClientPassed ||
        PublicDemoApplicantStage.juneOrdered =>
          PublicDemoSalesStatusTone.positive,
        _ => PublicDemoSalesStatusTone.inProgress,
      };
  int applicantStep(PublicDemoApplicant a) => switch (a.stage) {
    PublicDemoApplicantStage.applied ||
    PublicDemoApplicantStage.resumeReviewed ||
    PublicDemoApplicantStage.interviewed ||
    PublicDemoApplicantStage.rejected ||
    PublicDemoApplicantStage.offerAccepted ||
    PublicDemoApplicantStage.offerDeclined ||
    PublicDemoApplicantStage.preEntrySkillSheet => 0,
    PublicDemoApplicantStage.preEntrySelling => 1,
    PublicDemoApplicantStage.preEntryIntroduced => 2,
    PublicDemoApplicantStage.preEntryPartnerPassed ||
    PublicDemoApplicantStage.preEntryPartnerFailed => 3,
    PublicDemoApplicantStage.preEntryClientPassed ||
    PublicDemoApplicantStage.preEntryClientFailed => 4,
    PublicDemoApplicantStage.juneOrdered => 5,
  };

  /// Issue #245 Finding #13 (採用応募者 lifecycle / 所在の可視化): purely a
  /// presentation-time grouping of the same [PublicDemoApplicantStage] every
  /// other label/tone/step helper on this screen already switches on — no
  /// new stage, persisted field, or hiring-decision rule. Buckets applicants
  /// by whether `ac(i)`/[_addApplicantStageCandidate] currently offer them
  /// an actionable button (`active`), by whether they are genuinely done
  /// moving but not yet an employee (`awaitingJoin` — an accepted-but-not-
  /// yet-entered inexperienced hire, a `juneOrdered` hire waiting for the
  /// month-end join boundary, or a `preEntryPartnerFailed`/
  /// `preEntryClientFailed` hire — see below), or by whether no legal next
  /// action exists at all and the outcome (employment, for the pre-entry
  /// case; the interview's own decided outcome, for the case just below) is
  /// already final and unsuccessful (`closed`).
  ///
  /// PR #252 Codex review (P2, thread `r3995465859`):
  /// `preEntryPartnerFailed`/`preEntryClientFailed` were originally grouped
  /// into `closed` alongside `rejected`/`offerDeclined` — reusing
  /// [_applicantStatusTone]'s "negative" set, which is about the *sales*
  /// outcome (this pre-entry interview failed), not the *employment*
  /// outcome. [PublicDemoApplicant.join] only excludes `hasJoined` and
  /// `stage == offerDeclined`; a failed pre-entry partner/client interview
  /// does not touch [PublicDemoApplicant.bindingOffer] at all (it is minted
  /// once, at [PublicDemoOfferAcceptance.accept], well before the pre-entry
  /// sales chain even starts), so
  /// [PublicDemoWorkflowState.joinAcceptedForFiscalClose] still joins such an
  /// applicant at month-end exactly like any other accepted offer — closing
  /// their card under "結果確定（不採用・辞退）" falsely told the player their
  /// employment outcome was final and negative when they were, in truth,
  /// still `入社予定` (their pre-entry sales attempt failed to line up a
  /// project in advance; the offer itself was never at risk). Moved to
  /// `awaitingJoin`, which already covers "no button, not closed, will
  /// become an employee". The card's own sales-failure status/tone
  /// (`applicantStatus`'s "上位会社の書類選考不合格"/"客先の書類選考不合格",
  /// [_applicantStatusTone]'s negative tone, [applicantStep]'s progress
  /// position) is deliberately left byte-for-byte unchanged — that label is
  /// still a true statement about the sales attempt, only which lifecycle
  /// *group header* it renders under changes.
  ///
  /// PR #252 Codex review (P2, thread `r3995477975`): a second, genuinely
  /// different dead end at `interviewed`. [_interviewDecidedHired] true (the
  /// player chose "採用候補として進める" in the interactive interview) with
  /// the real, post-interview evaluation ([_finalInterviewEvaluation],
  /// AI Replay Audit #3 P1 fix: no longer the pre-interview
  /// `interviewScore` alone) below 60 leaves `ac(i)`'s own offer button
  /// rendered but permanently `onPressed: null` and
  /// [_addApplicantStageCandidate]'s identical `interviewed` branch emits no
  /// [HomeRecommendedActionKind] at all for this exact combination —
  /// genuinely no legal action anywhere on screen, and this never changes on
  /// its own: [PublicDemoAggregate.concludeInterviewSession] locks the
  /// interview session once `completed`, so "面談を行う"/"面談を続ける" (the
  /// *other* `interviewed` branch, for a not-yet-decided session) never
  /// reappears either. Every other `interviewed` applicant — not yet
  /// decided, or decided-hired with a real offer button available — is
  /// unaffected and still falls through to `active` below, exactly as
  /// before.
  ///
  /// Mirrors `ac(i)`'s own per-stage button conditions exactly, so this
  /// grouping can never disagree with the card content it groups.
  _ApplicantLifecycleBucket _applicantLifecycleBucket(PublicDemoApplicant a) =>
      switch (a.stage) {
        PublicDemoApplicantStage.rejected ||
        PublicDemoApplicantStage.offerDeclined =>
          _ApplicantLifecycleBucket.closed,
        PublicDemoApplicantStage.interviewed
            when _interviewDecidedHired(a.id) &&
                (_finalInterviewEvaluation(a) ?? 0) < 60 =>
          _ApplicantLifecycleBucket.closed,
        PublicDemoApplicantStage.juneOrdered ||
        PublicDemoApplicantStage.preEntryPartnerFailed ||
        PublicDemoApplicantStage.preEntryClientFailed =>
          _ApplicantLifecycleBucket.awaitingJoin,
        PublicDemoApplicantStage.offerAccepted when !a.canEnterPreJoinSales =>
          _ApplicantLifecycleBucket.awaitingJoin,
        _ => _ApplicantLifecycleBucket.active,
      };
  // HOME-RUNTIME-2A: `monthGoal()` and `stat()` are gone from this screen.
  //
  //  * The month-goal `switch` MOVED to
  //    `HomeDashboardDisplayData.monthGoalText` and is rendered once, by the
  //    HOME section's `今月やること` slot. It was not copied — there is still
  //    exactly one month-goal table in the app.
  //  * The 現預金/参画/待機/営業残 stat row is deleted: all four values are in
  //    the merged compact KPI, which reads them from the same authoritative
  //    fields. Note the cash tile keeps HOME-RUNTIME-READ-1's truncating
  //    `~/` semantics rather than this row's old `floor()`.
  //
  // What is left here is the post-close detail this phase does not touch.
  /// PUBLIC-DEMO-HOME-UI-3B: the former `dashboard()` split in two along the
  /// tab boundary — the monthly cash-flow card is finance detail (会計), the
  /// growth results are per-employee status (社員). Splitting only changed
  /// which Column a widget renders inside; neither widget's own content,
  /// key, or authority changed.
  Widget _monthlyCashFlowSection() => s.latestMonthlyCashFlow == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: KeyedSubtree(
            key: _monthlyCashFlowKey,
            child: PublicDemoMonthlyCashFlowCard(
              flow: s.latestMonthlyCashFlow!,
              money: _game.latestMoneyResult?.actual,
            ),
          ),
        );

  // SES First Fun Quarter AI Replay Audit #2 P1-1 Fresh Audit fix:
  // [PublicDemoState.latestGrowthResults] is only ever written by
  // [PublicDemoState.applyMonthlyGrowth] at the PRIOR month's close (see that
  // method's own doc — "called only by the month-end commands ... before the
  // next month transition"), so every month this section renders, it is
  // always showing last month's already-closed record, never a live
  // computation for the month currently in progress. The old heading "今月の
  // 成長" ("this month's growth") sat directly above this month's still-open
  // `internalTrainingCard` selection in the same section (Section 4), so a
  // player who selected training this month and then read a stale prior
  // month's flat (`+0`) result directly above it reasonably mistook it for a
  // preview of their just-made choice that failed to update — a
  // misunderstanding, not a stale-data or wrong-number bug: every number
  // shown was already true for the month it actually described.
  // [PublicDemoGrowthEngine]/[PublicDemoState.applyMonthlyGrowth] (the real
  // growth calculation) and [PublicDemoMonthlyGrowth] (its persisted record,
  // part of the save schema) are unchanged — only this heading's wording, so
  // the section can no longer be misread as describing the in-progress
  // month. This also resolves Audit #2 P2-6 (a currently-assigned engineer's
  // still-visible prior-month record reading "社内研修を通じて成長"): that
  // label was always accurate for the month it recorded, and misreading it
  // as describing the engineer's current status was the same "今月の成長"
  // heading ambiguity, not a second, independent resolver bug.
  Widget _growthResultsSection() {
    if (s.latestGrowthResults.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('先月の成長結果', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        for (final result in s.latestGrowthResults)
          PublicDemoGrowthResultCard(
            engineerName: _engineerName(result.engineerId),
            result: result,
          ),
      ],
    );
  }

  String _engineerName(String engineerId) {
    for (final engineer in workflow.engineers) {
      if (engineer.id == engineerId) return engineer.name;
    }
    for (final applicant in workflow.applicants) {
      if (applicant.id == engineerId) return applicant.name;
    }
    return '社員';
  }

  Widget employeeConditionCard(PublicDemoApplicant a) {
    final morale = a.employeeMorale!, trust = a.employeeCompanyTrust!;
    final reason = a.relationshipHistory.last.reason;
    return Card(
      key: Key('public-demo-employee-condition-${a.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // SES HUMAN-REPLAY PRE-FIX P1-1/P1-3: same duplicate-name
            // demotion as `ec(i)` above — this employee's name is already
            // shown, at full weight, in Section 1's roster row.
            Text(
              a.name,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            const Text('社員の満足度', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('満足度：${PublicDemoEmployeeCondition.label(morale)}'),
            Text('会社への信頼：${PublicDemoEmployeeCondition.label(trust)}'),
            const SizedBox(height: 4),
            Text(reason, style: Theme.of(context).textTheme.bodySmall),
            if (!s.isCloseBlocked && _game.canRequestRaise(a)) ...const [
              SizedBox(height: 8),
            ],
            if (!s.isCloseBlocked && _game.canRequestRaise(a))
              FilledButton(
                key: Key('public-demo-raise-request-${a.id}'),
                onPressed: () =>
                    raise(workflow.applicants.indexWhere((x) => x.id == a.id)),
                child: const Text('昇給要求を確認'),
              ),
          ],
        ),
      ),
    );
  }

  /// Issue #167 FIRST-FUN-YEAR-LATE-GAME-1 Phase 1: the card for a
  /// currently-assigned founding engineer whose follow-up decision is still
  /// outstanding. Rendered only where [PublicDemoFounderFollowUp.isEligible]
  /// already holds (see the call site in `_buildEmployeesTab`); the button
  /// re-runs the exact same check via [PublicDemoAggregate
  /// .applyFounderFollowUpDecision] before it does anything, never relying
  /// on the UI alone.
  Widget founderFollowUpCard(PublicDemoEngineerSales e) => Card(
    key: Key('public-demo-founder-follow-up-card-${e.id}'),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // SES HUMAN-REPLAY PRE-FIX P1-1/P1-3: same duplicate-name
          // demotion as `ec(i)` above — this employee's name is already
          // shown, at full weight, in Section 1's roster row.
          Text(
            e.name,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          const Text(
            '案件への参画が続いています。しばらくフォローの機会がありません。',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: Key('public-demo-founder-follow-up-${e.id}'),
            onPressed: () => unawaited(founderFollowUp(e)),
            child: const Text('フォローする'),
          ),
        ],
      ),
    ),
  );

  /// SES ACTIVE-PROJECT-VISIBILITY Phase 1: a read-only per-engineer card
  /// showing which project a currently-assigned engineer is in and its
  /// state, using only [PublicDemoAssignment]'s existing
  /// `engineerName`/`projectName`/`deliveryPressure`/`budgetHealth` fields
  /// — the authoritative facts [PublicDemoWorkflowState.assignments] /
  /// [PublicDemoWorkflowState.assignedEngineerIds] already hold. No new
  /// domain field, persisted value, or client/company/pricing/contract
  /// data is introduced. `fieldEvaluation` is deliberately not shown here:
  /// today it is always its constructed default (50) for every assignment
  /// in every reachable game state, so surfacing it would present a
  /// constant as a meaningful evaluation.
  ///
  /// SES FIRST-FUN-YEAR P1 (Project/Order/Assignment Continuous Visibility):
  /// the project line now reads [_realProjectNameFor] instead of `a
  /// .projectName` verbatim — the real [Project.title] when this assignment
  /// carries a genuine Phase 6 `projectId`, else `a.projectName` itself
  /// unchanged (still the exact same generic placeholder this card always
  /// showed before). No new fact: this is the identical `project?.title ??
  /// assignment.projectName` resolution [PublicDemoAggregate
  /// ._careerHistoryEntryFor] already performs for the same assignment when
  /// it ends, now also read here so a still-active, genuinely project-bound
  /// assignment shows its real project's name instead of the generic
  /// template a fresh order always starts with (see
  /// [PublicDemoAssignment.forOrderedEngineer]'s own doc).
  ///
  /// SES FIRST-FUN-QUARTER AI Replay Audit #2 P1-2: no longer purely
  /// read-only — carries the same "スキルシートを編集" action `ec(i)` has
  /// always offered a not-yet-assigned engineer, calling the exact same
  /// [_openSkillSheetEdit] (same command, same
  /// [PublicDemoEngineerSales.salesProfileEditConfirmed] authority, same
  /// cancel-commits-nothing behavior). `ec(i)`'s own render sites (Section 2)
  /// stop covering an engineer the moment `assignOrderedForMay`/the
  /// RECOVERY-LOOP-1 window put them in [PublicDemoWorkflowState
  /// .assignedEngineerIds] — this is the one and only remaining site that
  /// does, and it renders precisely opposite that same membership, so the
  /// two edit buttons never coexist for one engineer in one month.
  Widget activeProjectStatusCard(PublicDemoAssignment a) => Card(
    key: Key('public-demo-active-project-status-${a.engineerId}'),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.work_outline,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: PublicDemoPersonName(
                  a.engineerName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const PublicDemoEmployeeStatusBadge(
                label: '参画中',
                tone: PublicDemoEmployeeStatusTone.assigned,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '参画中案件：${_realProjectNameFor(a)}',
            style: const TextStyle(fontSize: 13),
            overflow: TextOverflow.ellipsis,
          ),
          if (_game.contractPeriodLabelOf(a) case final period?)
            Text(
              '契約期間：$period',
              key: Key('public-demo-active-project-period-${a.engineerId}'),
              style: const TextStyle(fontSize: 13),
            ),
          const SizedBox(height: 8),
          _assignmentMetricBar(label: '納期プレッシャー', value: a.deliveryPressure),
          const SizedBox(height: 6),
          _assignmentMetricBar(label: '予算健全度', value: a.budgetHealth),
          if (_engineerById(a.engineerId) case final engineer?)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                key: Key(
                  'public-demo-skill-sheet-edit-open-active-${a.engineerId}',
                ),
                onPressed: () => unawaited(_openSkillSheetEdit(engineer)),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('スキルシートを編集'),
              ),
            ),
        ],
      ),
    ),
  );

  /// A compact 0-100 metric bar for [activeProjectStatusCard] —
  /// [value] is read verbatim from [PublicDemoAssignment]; a fixed 0-100
  /// rendering scale is not a fabricated number, only a display choice.
  Widget _assignmentMetricBar({required String label, required int value}) {
    final scheme = Theme.of(context).colorScheme;
    final fraction = (value / 100).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
          width: 90,
          child: Text(label, style: const TextStyle(fontSize: 11)),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 6,
              backgroundColor: scheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text('$value', style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget internalTrainingCard({
    required String engineerId,
    required String engineerName,
    bool showEngineerName = true,
  }) {
    final selected = s.trainingSelections.containsKey(engineerId);
    final assigned = _currentlyAssignedEngineerIds.contains(engineerId);
    final affordable = s.cash >= PublicDemoInternalTrainingTransaction.cost;
    if (assigned) return const SizedBox.shrink();
    // POST-12MONTH-1 / FINANCE-FAILURE-1A+1B: once the fiscal year is
    // completed, or a terminal financial status (BANKRUPTCY / MARCH
    // CASH-SHORTAGE FAILURE) is reached, Public Demo 0.1 is a read-only
    // terminal state — the training action is hidden rather than shown
    // disabled, while the card itself stays visible as read-only info. This
    // mirrors the domain-level guard already enforced by
    // PublicDemoInternalTrainingTransaction regardless of this UI check
    // (WORKFLOW-STATE-1's "never rely on UI alone" contract).
    //
    // SES First Fun Quarter P1-3 Fresh Audit fix: `s.isFinanciallyRestricted`
    // (the FINANCE-FAILURE-1A+1B cash-shortage grace period) was missing
    // from this gate even though
    // [PublicDemoInternalTrainingTransaction.execute] already rejects a
    // purchase attempted during it
    // (`PublicDemoInternalTrainingStatus.blockedByFinancialShortage`) —
    // and [PublicDemoAggregate.selectInternalTraining] is a silent no-op on
    // that rejection (by design, "mirroring every other simple
    // no-op-on-failure command on this class"), so a player who tapped
    // 研修する during a cash shortage saw the button do nothing with zero
    // feedback. This is not a training-rule change: it makes the already
    // enabled/disabled prediction the button's own visibility gives match
    // the domain rule that already existed, exactly like the `isCloseBlocked`
    // check right above it.
    final financiallyRestricted = s.isFinanciallyRestricted;
    // 序盤の選択肢を絞る（2026-12-16）: 研修は面談で落ちた時や待機が
    // 続いた時に開く。ドメイン側（selectInternalTraining）と同じ条件で
    // ボタンを出し、押しても何も起きないボタンを見せない.
    final trainingOpen = _game.trainingUnlockedFor(engineerId);
    final showAction =
        !selected &&
        !s.isCloseBlocked &&
        !financiallyRestricted &&
        trainingOpen;
    return Card(
      key: Key('public-demo-internal-training-$engineerId'),
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Whose card this is only needs saying when the card
                  // stands on its own (the month >= 6 list). Nested inside
                  // an employee card the name is already the line above,
                  // and repeating it is what made this a full-height card.
                  if (showEngineerName)
                    Text(
                      '$engineerName（待機）',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  Text(
                    selected ? '社内研修 ¥30,000（今月は社内研修）' : '社内研修 ¥30,000',
                    style: const TextStyle(fontSize: 13),
                  ),
                  // Issue #168 FIRST-FUN-YEAR-ONBOARDING-1 Finding D: states
                  // only facts already true and authoritative elsewhere in
                  // this file/class — who it's for (this card only ever
                  // renders for a waiting, unassigned engineer; see the
                  // `assigned` check above), when the cost is charged
                  // (`PublicDemoInternalTrainingTransaction.execute` deducts
                  // cash the same transaction that records the selection,
                  // immediately on tapping 研修する), when the effect lands
                  // (`PublicDemoGrowthEngine`'s `internalTraining` source is
                  // applied at month-end close, not immediately), and that
                  // `trainingSelections` is a per-month map (re-chosen, not
                  // persisted forward). Deliberately makes no claim about a
                  // specific capability gain, success rate, or sales
                  // eligibility outcome — none of those are safe to state as
                  // a fixed number, and Finding B's own lock-banner copy
                  // already states the truthful, month-agnostic version of
                  // this: reaching the threshold reopens sales from around
                  // that point on, but this card promises neither how many
                  // months of training that takes nor which month it lands
                  // in.
                  const Text(
                    '待機中の社員が対象です。費用は今すぐ支払い（選ぶと現金が減ります）、効果は月末に反映されます'
                    '（毎月選び直しが必要です）。',
                    style: TextStyle(fontSize: 11),
                  ),
                  // The training action's own affordability guard is
                  // unchanged (`s.cash >= PublicDemoInternalTrainingTransaction.cost`);
                  // only the ¥-preview line that restated cash a fourth
                  // time on this screen is gone.
                  if (showAction && !affordable)
                    const Text('現金が不足しています。', style: TextStyle(fontSize: 11)),
                  // SES First Fun Quarter P1-3: states why the button is
                  // hidden (not just that it is) and when it comes back —
                  // the same cash-shortage grace period every other
                  // optional-spending action on this screen already names
                  // with this exact phrase (`_openRecruitmentMedia`'s
                  // `blockedByFinancialShortage` message).
                  if (!selected &&
                      !trainingOpen &&
                      !financiallyRestricted &&
                      !s.isCloseBlocked)
                    const Text(
                      '面談で落ちた時や、待機が2か月続いた時に選べます。',
                      style: TextStyle(fontSize: 11),
                    ),
                  if (!selected && financiallyRestricted && !s.isCloseBlocked)
                    const Text(
                      '資金繰りが悪化しているため、今月は社内研修を利用できません。'
                      '現金が回復すると再び利用できます。',
                      style: TextStyle(fontSize: 11),
                    ),
                ],
              ),
            ),
            if (showAction) ...[
              const SizedBox(width: 8),
              FilledButton(
                key: Key('public-demo-internal-training-action-$engineerId'),
                style: _publicDemoCompactFilledButtonStyle(context),
                onPressed: affordable
                    ? () => _selectInternalTraining(engineerId)
                    : null,
                child: const Text('研修する'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The Public Demo screen widens every FilledButton's padding (see
  /// [_publicDemoFilledButtonStyle]); the one-line training action opts back
  /// out of that so a secondary action does not set the height of the row
  /// it sits in. Purely visual — it changes no command, guard, or key.
  ButtonStyle? _publicDemoCompactFilledButtonStyle(BuildContext c) =>
      Theme.of(c).filledButtonTheme.style?.copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        ),
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );
}
