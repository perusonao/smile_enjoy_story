part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: ゲーム操作（スキルシート・営業・採用・受注・資金不足・倒産・開発メニュー・最初から）。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SCommands on _S {
  int capabilityFor(String engineerId) =>
      s.runtimeForOrNull(engineerId)?.actualCapability ?? 0;

  /// 序盤の選択肢を絞る（Owner決定 2026-12-16）: 鈴木葵は佐藤健が参画する
  /// まで提案できないので、それまでは営業に出せる人として数えない.
  bool readyForFieldSales(String engineerId) =>
      (s.runtimeForOrNull(engineerId)?.isReadyForFieldSales ?? false) &&
      _game.canProposeEngineer(engineerId);

  /// The engineer IDs currently backing [PublicDemoState.engineersAssigned]
  /// — the single SSOT [Revenue], [Growth], and training eligibility must
  /// all agree on (12MONTH-3-FIX1 P1-1). WORKFLOW-STATE-1 moved the actual
  /// computation onto [PublicDemoWorkflowState.assignedEngineerIds]; see its
  /// doc comment for why this differs before/from July.
  Set<String> get _currentlyAssignedEngineerIds =>
      workflow.assignedEngineerIds(month: s.month);

  void _selectInternalTraining(String engineerId) {
    _commitAggregate(_game.selectInternalTraining(engineerId));
  }

  /// RECOVERY-LOOP-1: the single entry point for committing a late-year
  /// Recovery order into an assignment. The button this is bound to
  /// (`ec(i)`'s `ordered`-stage branch) only ever renders when
  /// [PublicDemoRecoveryEligibility.isEligible] already holds, but
  /// [PublicDemoAggregate.recoverAssignment] re-checks the same
  /// eligibility itself — never relying on the UI alone, exactly like
  /// every other command on this screen.
  void _recoverAssignment(String engineerId) {
    _commitAggregate(_game.recoverAssignment(engineerId));
  }

  // HOME-RUNTIME-2C: the engineer/applicant stage commands below were
  // inline `onPressed:` closures until this phase. They are named methods
  // now for exactly one reason: the HOME Recommended Action CTA and the
  // employee card's own button must be the *same* binding, not two closures
  // that happen to call the same command today. Each is bound once, at the
  // single site that emits the candidate and renders the button together,
  // so the two can never drift apart. No command, guard, or key changed.
  void _startSkillSheetReview(String engineerId) =>
      _commitAggregate(_game.startSkillSheetReview(engineerId));

  /// SKILLSHEET-UX-2A Phase A: the mobile-first SkillSheet sheet
  /// ([PublicDemoSkillSheetSheet]) that replaced PUBLIC-DEMO-UX-1A's
  /// AlertDialog. Still deliberately read-only: it only displays facts the
  /// Public Demo already owns (via [PublicDemoSkillSheetDisplayFactory]),
  /// and the existing authoritative stage transition is committed only
  /// after an explicit confirmation. Back/cancel/dismiss therefore leaves
  /// the workflow untouched — see [PublicDemoSkillSheetSheet]'s doc comment
  /// for the preserved key/return-value contract.
  Future<void> _openSkillSheetReview(PublicDemoEngineerSales engineer) async {
    final confirmed = await PublicDemoSkillSheetSheet.show(
      context,
      engineer: engineer,
      // SES Employee Status Unified Display: the same resolved display the
      // roster badge shows, not raw `engineerStatus` — see
      // [_employeeStatusDisplayFor]'s own doc for why (Fresh Audit §3).
      statusLabel: _employeeStatusDisplayFor(engineer).label,
      runtime: s.runtimeForOrNull(engineer.id),
      currentAssignment: _assignmentForOrNull(engineer.id),
      currentProjectTitle: _projectTitleOrNull(engineer.id),
      currentContractPeriod: _contractPeriodOrNull(engineer.id),
      profileLine: _game.profileLineOfEngineer(engineer.id),
      age: _game.ageOfEngineer(engineer.id),
    );
    if (!mounted || confirmed != true) return;
    _startSkillSheetReview(engineer.id);
  }

  /// SES First Fun Quarter Mission Phase 3 (SkillSheet Editing): opens
  /// [PublicDemoSkillSheetEditSheet] for [engineer] and, only on an
  /// explicit save (a non-null result), commits
  /// [PublicDemoAggregate.confirmSkillSheetEdit] — the sole place this
  /// screen calls that command. A no-op when this engineer's runtime or its
  /// own primary-language [LanguageSkill] entry is missing (should not
  /// happen post-EG-1, but this method never assumes it, mirroring
  /// [PublicDemoState.updateDisplayedExperience]'s own defensive doc);
  /// Back/barrier-dismiss commits nothing, exactly like every other Public
  /// Demo sheet's own cancel path.
  Future<void> _openSkillSheetEdit(PublicDemoEngineerSales engineer) async {
    final runtime = s.runtimeForOrNull(engineer.id);
    final skill = runtime?.languageSkills[runtime.primaryLanguage];
    if (runtime == null || skill == null) return;

    final result = await PublicDemoSkillSheetEditSheet.show(
      context,
      engineerId: engineer.id,
      engineerName: engineer.name,
      languageLabel:
          languageLabels[runtime.primaryLanguage] ??
          runtime.primaryLanguage.name,
      actualMonths: skill.actualExperienceMonths,
      initialDisplayedMonths: skill.displayedExperienceMonths,
      maxDisplayedMonths:
          skill.actualExperienceMonths +
          PublicDemoEngineerRuntime.maxDisplayedExperienceInflationMonths,
    );
    if (!mounted || result == null) return;
    _commitAggregate(
      _game.confirmSkillSheetEdit(
        engineerId: engineer.id,
        displayedMonths: result,
      ),
    );
  }

  /// CORE-GAMEPLAY Phase 4.5: a pure, always-available view of an already-
  /// joined employee's SkillSheet — unlike [_openSkillSheetReview] (bound to
  /// the one-time `waiting`-stage gate that also commits
  /// [_startSkillSheetReview] on confirm), this never commits anything
  /// regardless of the returned value, so it is safe to call for an employee
  /// at *any* [PublicDemoSalesStage] ("社員タブから在籍社員のスキルシートを
  /// 常時確認できること"). Same underlying [PublicDemoSkillSheetSheet]/
  /// [PublicDemoSkillSheetDisplayFactory] as the gated flow — same
  /// authoritative data, same widget — so this is also the one call this
  /// screen's Sales tab or a future Phase 5 (Matching) surface needs to
  /// reuse the identical SkillSheet presentation for an employee, from
  /// anywhere else in this same State class.
  Future<void> _viewEmployeeSkillSheet(PublicDemoEngineerSales engineer) async {
    await PublicDemoSkillSheetSheet.show(
      context,
      engineer: engineer,
      // SES Employee Status Unified Display (Fresh Audit §3): this is the
      // exact call site the audit found showing a stale '翌月参画予定' for an
      // already-`ordered`+currently-assigned engineer while the roster/HOME
      // already said '参画中' — reading the same resolved display the
      // roster badge shows fixes it by construction (see
      // [_employeeStatusDisplayFor]'s own doc).
      statusLabel: _employeeStatusDisplayFor(engineer).label,
      runtime: s.runtimeForOrNull(engineer.id),
      currentAssignment: _assignmentForOrNull(engineer.id),
      currentProjectTitle: _projectTitleOrNull(engineer.id),
      currentContractPeriod: _contractPeriodOrNull(engineer.id),
      profileLine: _game.profileLineOfEngineer(engineer.id),
      age: _game.ageOfEngineer(engineer.id),
    );
  }

  /// CORE-GAMEPLAY Phase 5 (Matching Decision Gameplay): opens the
  /// `案件を見る → 社員を選ぶ → スキルシートを見る → 強み/不足を見る →
  /// 提案する/見送る` flow. Every project/engineer/fit value the pushed
  /// screens read comes from this screen's own already-authoritative
  /// sources ([PublicDemoAggregate.projectCandidatesForMonth]/
  /// [PublicDemoAggregate.availableEngineersForMatching]/
  /// [PublicDemoEngineerProjectFit.compute]/[_viewEmployeeSkillSheet]) —
  /// this method only wires them together, it computes nothing itself.
  void _openProjectMatching() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicDemoProjectMatchingScreen(
          candidates: _game.projectCandidatesForMonth(s.month),
          availableEngineers: _game.availableEngineersForMatching,
          runtimeFor: (engineerId) => s.runtimeForOrNull(engineerId),
          proposalFor: (engineerId) => _game.matchingProposalFor(engineerId),
          fitFor: (runtime, candidate) => PublicDemoEngineerProjectFit.compute(
            runtime: runtime,
            project: candidate.project,
          ),
          onViewSkillSheet: _viewEmployeeSkillSheet,
          onPropose: (engineerId, projectId) => _commitAggregate(
            _game.proposeMatch(engineerId: engineerId, projectId: projectId),
          ),
        ),
      ),
    );
  }

  /// Mirrors [_engineerName]'s lookup shape. Deliberately loop-based rather
  /// than a `firstWhereOrNull` helper — no assumption made about which
  /// collection-extension packages/imports are already in scope elsewhere
  /// in this file.
  String? _contractPeriodOrNull(String engineerId) {
    final assignment = _assignmentForOrNull(engineerId);
    return assignment == null ? null : _game.contractPeriodLabelOf(assignment);
  }

  /// 参画中の案件の本当の名前（なければ null）. 保存された仮名は出さない.
  String? _projectTitleOrNull(String engineerId) {
    final assignment = _assignmentForOrNull(engineerId);
    return assignment == null ? null : _game.assignmentTitleOf(assignment);
  }

  PublicDemoAssignment? _assignmentForOrNull(String engineerId) {
    for (final assignment in workflow.assignments) {
      if (assignment.engineerId == engineerId) return assignment;
    }
    return null;
  }

  void _beginSelling(String engineerId) =>
      _commitAggregate(_game.beginSelling(engineerId));

  /// Issue #219 (Fresh Audit / Fix: 案件面談の通常プレイ到達性): before this
  /// fix, `案件紹介` was a pure stage flip with no real project behind it —
  /// [PublicDemoAggregate.projectInterviewCandidateFor] (the switch
  /// `_startClientInterview` uses to decide whether `客先面談` opens the
  /// real interactive Phase 6 mini-game, [PublicDemoProjectInterviewDialog],
  /// or falls back to the pre-Phase-6 generic pass/fail dialog) only ever
  /// resolves when a [PublicDemoMatchingProposal] already exists for this
  /// engineer, and the only way to create one was to separately discover
  /// and use the "案件を見る" Matching entry on 営業 — never part of the
  /// game's own guided per-engineer flow (`スキルシート確認 → 営業開始 →
  /// 案件紹介 → 上位会社面談 → 客先面談`) or any HOME recommended action. A
  /// player who only ever follows that guided flow (exactly what
  /// `public_demo_01_success_playthrough_test.dart` exercises) therefore
  /// never sees the mini-game at all, even after genuinely passing both
  /// interviews.
  ///
  /// `案件紹介` now genuinely introduces one of this month's real Phase 4
  /// project candidates — [_bestFitProjectIdFor] picks the one this
  /// engineer's own visible fit prospect (◎○△×, the exact same
  /// [PublicDemoEngineerProjectFit] the Matching screen itself shows the
  /// player) already ranks highest — via the same production
  /// [PublicDemoAggregate.proposeMatch] authority the Matching screen's own
  /// "提案する" button calls; no new formula, no fabricated result. A
  /// player who never opens Matching now still has a real proposal by the
  /// time they reach `partnerInterviewPassed`, so `客先面談` naturally opens
  /// the real mini-game. This never overrides an existing proposal
  /// ([matchingProposalFor] guard below), so a player who *did* use
  /// Matching first keeps their own conscious pick untouched, and a
  /// proposal [PublicDemoWorkflowState.withMatchingProposal] has already
  /// locked (a genuine `clientInterviewPassed`) is never reachable here in
  /// the first place ([introduceProject] itself requires `selling`, long
  /// before that stage). A month with no real candidates at all (should not
  /// happen — [PublicDemoSeededProjectGenerator] always offers a full slate
  /// from April on) leaves this a no-op propose, exactly matching the old
  /// pure-stage-flip behavior.
  /// Issue #245 Finding #2: 案件紹介 previously changed only the stage badge
  /// text, with no visible event — a player could not tell anything had
  /// happened. This now surfaces the same real [PublicDemoProjectCandidate]
  /// [_bestFitProjectIdFor] already resolves into a genuine
  /// [PublicDemoMatchingProposal] (existing Issue #219 authority — no new
  /// formula, no fabricated project) via a SnackBar naming the real
  /// project/client/rate — deliberately non-blocking (unlike
  /// [_recordEngineerOrder]'s 受注 [PublicDemoEventDialog]) since 案件紹介
  /// carries no decision of its own here; the player's next real decision is
  /// 上位会社面談. When no real candidate resolves (should not happen in
  /// normal play — see [_bestFitProjectIdFor]'s own doc), nothing is shown,
  /// exactly matching the prior silent behavior rather than fabricating one.
  ///
  /// Codex review (PR #246, thread PRRT_kwDOT2htY86hiMIf): a proposal made
  /// in an earlier month and only acted on (案件紹介) after the month
  /// advanced — the engineer stays in `selling` across a month boundary,
  /// nothing forces 案件紹介 in the same month as the proposal — used to
  /// look up the candidate in `projectCandidatesForMonth(s.month)`, i.e.
  /// THIS month's pool. Project ids encode their origin month
  /// (`project-<month>-<slot>`), so a proposal from a prior month is simply
  /// absent from that pool and the SnackBar silently never appeared. Fixed
  /// by resolving through the existing [PublicDemoAggregate
  /// .projectInterviewCandidateFor] — the same accessor Phase 6 itself uses
  /// — which regenerates the proposal's own `projectId` via
  /// [PublicDemoSeededProjectGenerator.regenerate] (month-independent: the
  /// id already carries its origin month) instead of re-deriving it from
  /// whatever month happens to be current.
  Future<void> _introduceProject(String engineerId) async {
    // 2026-12-20 テストプレイ: 見込みが一番高い案件を黙って選ぶのをやめ、
    // 出せる案件の一覧（見込みの高い順）から選ぶ。選んだ案件で提案し、
    // 次の面談へ進む（旧: 見込み最大を自動で選んでいた）.
    // すでに提案済みの案件がある（別の月から続いている等）ときは、それを
    // 変えずに紹介だけ進める.
    String? projectId;
    // 今月見送られた案件の提案が残っている（前のセーブ）ときは、選び直す.
    if (_game.matchingProposalFor(engineerId) == null ||
        _game.isProposalRejectedThisMonth(engineerId)) {
      final projects = PublicDemoForcedSales.candidateProjects(
        _game,
        engineerId,
        limit: 99,
      );
      if (projects.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          publicDemoSnackBar(content: Text('いま提案できる案件がありません。来月の案件を待ちましょう')),
        );
        return;
      }
      final choice = await showPublicDemoDecisionSheet(
        context,
        PublicDemoForcedSales.proposalSpec(
          _game,
          engineerId: engineerId,
          projects: projects,
          situation:
              '提案できる案件は${projects.length}件。見込みの高い順です。'
              '見込み◎高・○中・△低（案件カードと同じ）',
        ),
      );
      if (!mounted || choice == null || !choice.startsWith('propose:')) return;
      projectId = choice.substring('propose:'.length);
    }
    var next = _game;
    if (projectId != null) {
      next = next.proposeMatch(engineerId: engineerId, projectId: projectId);
    }
    next = next.introduceProject(engineerId);
    _commitAggregate(next);

    if (next.matchingProposalFor(engineerId) == null) return;
    final candidate = next.projectInterviewCandidateFor(engineerId);
    if (candidate == null) return;
    final engineerName = _engineerName(engineerId);
    ScaffoldMessenger.of(context).showSnackBar(
      publicDemoSnackBar(
        key: const Key('public-demo-project-introduced-snackbar'),
        duration: const Duration(seconds: 4),
        content: Text(
          '$engineerNameさんに「${candidate.title}」（${candidate.clientName}・'
          '月額${formatYen(candidate.monthlyRate)}'
          '${PublicDemoSettlement.suffix(candidate.project.settlementRange)}）が紹介されました。',
        ),
      ),
    );
  }

  void _reviewResume(String applicantId) =>
      _commitAggregate(_game.reviewResume(applicantId));

  /// SES First Fun Quarter Mission Phase 4 (Document Screening): the
  /// "見送る" action on a `resumeReviewed`-stage applicant card — commits
  /// straight through [PublicDemoAggregate.rejectApplicant], the same
  /// domain command the post-interview interactive-interview "見送る"
  /// outcome already uses. No confirmation dialog, matching every other
  /// stage-transition button on this screen (e.g. [_reviewResume]).
  void _rejectApplicant(String applicantId) =>
      _commitAggregate(_game.rejectApplicant(applicantId));

  void _beginPreEntrySkillSheet(String applicantId) =>
      _commitAggregate(_game.beginPreEntrySkillSheet(applicantId));

  /// CORE-GAMEPLAY Phase 4.5: "スキルシートを確認" must actually show the
  /// candidate's own SkillSheet content, not merely flip an internal stage —
  /// see [PublicDemoCandidateSkillSheetSheet]'s own doc for what it does and
  /// does not include. The stage transition itself ([_reviewResume]) commits
  /// first, unchanged from before this phase; the sheet is a read-only
  /// addition on top, using the pre-commit [a] snapshot (every field the
  /// sheet reads — name/résumé/experience/requested salary — is stage-
  /// independent, so this is not stale).
  Future<void> _reviewResumeAndOpenSkillSheet(PublicDemoApplicant a) async {
    _reviewResume(a.id);
    if (!mounted) return;
    await PublicDemoCandidateSkillSheetSheet.show(
      context,
      applicant: a,
      age: _game.ageOfApplicant(a),
      reading: _game.careerReadingOf(a),
    );
  }

  /// Same reasoning as [_reviewResumeAndOpenSkillSheet], for the
  /// "入社前スキルシートを確認" button.
  Future<void> _beginPreEntrySkillSheetAndOpen(PublicDemoApplicant a) async {
    _beginPreEntrySkillSheet(a.id);
    if (!mounted) return;
    await PublicDemoCandidateSkillSheetSheet.show(
      context,
      applicant: a,
      age: _game.ageOfApplicant(a),
      reading: _game.careerReadingOf(a),
    );
  }

  void _beginPreEntrySelling(String applicantId) =>
      _commitAggregate(_game.beginPreEntrySelling(applicantId));

  /// 「案件紹介」: 案件・単価・見込み粗利を見せて選んでもらう（自動では
  /// 決めない）。閉じる・見送るなら何も変えない.
  Future<void> _introducePreEntryProject(String applicantId) async {
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return;
    final choice = await showPublicDemoDecisionSheet(
      context,
      PublicDemoSalesDecisions.specFor(
        _game,
        PublicDemoPendingDecision(
          id: 'preentry-$applicantId',
          kind: PublicDemoDecisionKind.preEntrySales,
          title: '入社前の${applicant.name}を案件に提案する',
          detail: '書類選考のみ（面談なし）。入社と同時に稼働できる',
          costLabel: '行動1',
          importance: 16,
          applicantId: applicantId,
          personId: applicantId,
          buttonLabel: '案件に提案するか決める',
        ),
      )!,
    );
    const prefix = PublicDemoSalesDecisions.preEntryOptionPrefix;
    if (!mounted || choice == null || !choice.startsWith(prefix)) return;
    final selected = _game.selectPreEntryProject(
      applicantId,
      choice.substring(prefix.length),
    );
    if (identical(selected, _game)) return;
    _commitAggregate(selected.introducePreEntryProject(applicantId));
  }

  /// 赤字の参画を確定する前の確認（[warning] が null なら聞かずに true）.
  Future<bool> _confirmDeficit(String? warning) async {
    if (warning == null) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('public-demo-deficit-confirm'),
        title: const Text('赤字ですが受注しますか？'),
        content: PublicDemoDeficitBanner(warning),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const Key('public-demo-deficit-confirm-yes'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('受注する'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  /// Records the engineer's order, then shows the order event. Extracted
  /// verbatim from the `受注` button's own closure.
  Future<void> _recordEngineerOrder(PublicDemoEngineerSales e) async {
    final projectId = workflow.matchingProposalFor(e.id)?.projectId;
    if (projectId != null &&
        !await _confirmDeficit(
          PublicDemoSalesDecisions.deficitWarningFor(_game, e.id, projectId),
        )) {
      return;
    }
    if (!mounted) return;
    _commitAggregate(_game.recordOrder(e.id));
    if (!mounted) return;
    await _precacheEventImage(AssetPaths.eventOrderDecision);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => PublicDemoEventDialog(
        title: '案件を受注しました',
        imageAsset: AssetPaths.eventOrderDecision,
        imageKey: const Key('public-demo-order-decision-image'),
        message: '${e.name}さんの5月分の案件が決まりました。',
        nextAction: '翌月からの参画に備え、残りの営業状況も確認しましょう。',
      ),
    );
  }

  /// Issue #245 Finding #4, Phase 1c: opens "候補案件を比較" — the real
  /// player-facing loop this Finding exists for (技術者 → 候補案件一覧 →
  /// 案件ごとの面談結果 → 条件比較 → 受注案件を選択). Every callback below
  /// wraps an existing, unchanged [PublicDemoAggregate] production method
  /// (never a new order/interview authority) and re-commits through
  /// [_commitAggregate] exactly like every other action on this screen, so
  /// save/reload, month-boundary, and every other cross-cutting invariant
  /// this screen already enforces apply unchanged. `_setState(() {})` after
  /// each action re-reads the LIVE `_game`/`s` fields the callbacks close
  /// over (never a snapshot), so the pushed screen reflects the just-
  /// committed state on its very next rebuild — the same pattern
  /// [_openProjectMatching]'s own pushed screen already relies on.
  void _openOfferComparison(PublicDemoEngineerSales engineer) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicDemoOfferComparisonScreen(
          engineerId: engineer.id,
          engineerName: engineer.name,
          deficitWarningFor: (projectId) =>
              PublicDemoSalesDecisions.deficitWarningFor(
                _game,
                engineer.id,
                projectId,
              ),
          runSeed: s.runSeed,
          candidatesFor: () => _game.offerCandidatesForEngineer(engineer.id),
          canProposeAdditional: () =>
              _game.canProposeAdditionalOfferCandidate(engineer.id),
          additionalProjectPoolFor: () {
            final heldProjectIds = _game
                .offerCandidatesForEngineer(engineer.id)
                .map((candidate) => candidate.projectId)
                .toSet();
            return [
              for (final project in _game.projectCandidatesForMonth(s.month))
                if (!heldProjectIds.contains(project.id)) project,
            ];
          },
          onProposeAdditional: (projectId) => _commitAggregate(
            _game.proposeAdditionalOfferCandidate(
              engineerId: engineer.id,
              projectId: projectId,
            ),
          ),
          onInterviewPartner: (projectId) => _commitAggregate(
            _game.evaluatePartnerInterviewForCandidate(
              engineerId: engineer.id,
              projectId: projectId,
            ),
          ),
          onInterviewClient: (projectId) => _commitAggregate(
            _game.evaluateClientInterviewForCandidate(
              engineerId: engineer.id,
              projectId: projectId,
            ),
          ),
          onOrder: (projectId) => _recordOfferCandidateOrder(
            engineer: engineer,
            projectId: projectId,
          ),
        ),
      ),
    );
  }

  /// Records a Phase 1c (候補案件を比較) order, then shows the same
  /// order-decision celebration the single-candidate `受注` flow
  /// (`_recordEngineerOrder`) has always shown. SES First Fun Quarter
  /// Fresh Audit: before this method existed,
  /// [PublicDemoOfferComparisonScreen.onOrder] committed the aggregate
  /// with no image/dialog at all — the only order path in the game with no
  /// "受注成功" moment. Reuses `AssetPaths.eventOrderDecision`
  /// (`order_decision.jpg`) verbatim; no new asset or event authority.
  Future<void> _recordOfferCandidateOrder({
    required PublicDemoEngineerSales engineer,
    required String projectId,
  }) async {
    _commitAggregate(
      _game.recordOfferCandidateOrder(
        engineerId: engineer.id,
        projectId: projectId,
      ),
    );
    if (!mounted) return;
    await _precacheEventImage(AssetPaths.eventOrderDecision);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => PublicDemoEventDialog(
        title: '案件を受注しました',
        imageAsset: AssetPaths.eventOrderDecision,
        imageKey: const Key(
          'public-demo-offer-comparison-order-decision-image',
        ),
        message: '${engineer.name}さんが参画する案件が決まりました。',
        nextAction: '翌月からの参画に備え、残りの営業状況も確認しましょう。',
      ),
    );
  }

  /// Records the applicant's June order, then shows the order event.
  /// Extracted verbatim from the `6月受注` button's own closure.
  Future<void> _recordApplicantJuneOrder(PublicDemoApplicant a) async {
    _commitAggregate(_game.recordJuneOrder(a.id));
    if (!mounted) return;
    await _precacheEventImage(AssetPaths.eventOrderDecision);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => PublicDemoEventDialog(
        title: '案件を受注しました',
        imageAsset: AssetPaths.eventOrderDecision,
        imageKey: const Key('public-demo-order-decision-image'),
        message:
            '${a.name}さんの6月分の案件が決まりました。'
            '\n${_game.preEntryOrderLine(a.id) ?? ''}',
        nextAction: '入社と初参画に向けて6月へ進みましょう。',
      ),
    );
  }

  /// PLAYTEST-BLOCKER-1A: a prominent card that communicates the terminal
  /// financial state (bankruptcy or March cash-shortage failure) and
  /// provides the only safe exit — restarting the playthrough.
  ///
  /// Reads [s] read-only. Does not infer the terminal condition from cash
  /// sign; the authoritative [PublicDemoFinancialStatus.isTerminal] check
  /// is the entry guard on [PublicDemoState.isFinanciallyTerminal].
  Widget _bankruptcyTerminalCard() {
    final isBankruptcy =
        s.financialStatus == PublicDemoFinancialStatus.bankruptcy;
    final title = isBankruptcy ? '倒産' : '3月資金不足';
    final reason = PublicDemoGameOverScreen.causeOf(s);

    return Card(
      key: const Key('public-demo-bankruptcy-card'),
      color: Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.business_outlined, color: Colors.red.shade800),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: Colors.red.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'このプレイスルーは終了しました。',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(reason),
            const SizedBox(height: 10),
            Text(
              '最終現金：${formatYen(s.cash)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (s.latestMonthlyCashFlow != null)
              Text(
                '最終決算月：${publicDemoMonthLabel(s.latestMonthlyCashFlow!.month)}',
              ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('public-demo-game-over-open'),
                onPressed: _openGameOverFromCard,
                child: const Text('ゲームオーバー画面を見る'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('public-demo-restart-button'),
                onPressed: _isRestarting ? null : _restartGame,
                child: Text(_isRestarting ? '再開準備中…' : '最初からやり直す'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// SES-FIRST-FUN-YEAR-UI-PHASE-2: the collapsed home for
  /// [_publicDemoTestControlsCard]. Real-device testing found the test-only
  /// restart control sitting in the middle of the normal monthly game flow
  /// (between the Recommended Action and the Office Stage), where it read
  /// as if it were part of ordinary play. It is moved to the very bottom of
  /// the screen, folded behind an explicit "開発・テストメニュー" toggle that
  /// starts closed, so a normal player scrolling through a month's cards
  /// never sees it unless they deliberately open this section. Nothing
  /// about the control itself — its key, its confirmation dialog, or what
  /// it does — changed; only where it is mounted did.
  ///
  /// SES MENU VISUAL COMPLETE: the toggle itself is now
  /// [PublicDemoMenuListRow] — an icon-led, bordered list-row matching the
  /// Canonical Visual Reference's list-item treatment instead of a plain
  /// [TextButton.icon] — but it keeps the exact same key and the exact same
  /// [onTap] callback, so [_isDevMenuExpanded] and every existing regression
  /// test that taps `public-demo-dev-menu-toggle` are unaffected.
  Widget _publicDemoDevMenuSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionHeader('開発・テスト', icon: Icons.build_outlined),
      PublicDemoMenuListRow(
        key: const Key('public-demo-dev-menu-toggle'),
        icon: Icons.science_outlined,
        label: '開発・テストメニュー',
        expanded: _isDevMenuExpanded,
        onTap: () => _setState(() => _isDevMenuExpanded = !_isDevMenuExpanded),
      ),
      if (_isDevMenuExpanded) ...[
        const SizedBox(height: 10),
        _publicDemoTestControlsCard(),
      ],
    ],
  );

  /// Public Demo-only test control for repeatable human QA. The destructive
  /// confirmation is intentionally separate from [_restartGame], which also
  /// serves the already-terminal recovery card.
  ///
  /// PUBLIC-DEMO-HOME-UI-3A moved [BuildInfoLabel] here, out of the AppBar
  /// title. QA-MICRO-FIX (post-#173/#174) moved it again, out of this
  /// collapsed card and up to [_buildMenuTab]'s always-visible header —
  /// deployed Screen Verification needs the deploy SHA without expanding
  /// "開発・テストメニュー" first — so only the destructive restart/test
  /// controls remain collapsed here.
  ///
  /// SES MENU VISUAL COMPLETE: re-shelled as [PublicDemoMenuWarningCard] (a
  /// warning-toned card matching the amber "caution" treatment
  /// Accounting Visual Complete already established) instead of a plain
  /// amber [Card] — same key, same text, same restart button/key/handler.
  Widget _publicDemoTestControlsCard() => PublicDemoMenuWarningCard(
    key: const Key('public-demo-test-controls'),
    icon: Icons.warning_amber_outlined,
    title: 'テスト用操作',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Public Demo 0.1の進行だけを初期状態へ戻します。'),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const Key('public-demo-restart-april-button'),
            onPressed: _isRestarting ? null : _confirmRestartFromApril,
            icon: const Icon(Icons.restart_alt),
            label: Text(_isRestarting ? '再開準備中…' : '4月からやり直す'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFB3261E),
              side: const BorderSide(color: Color(0xFFB3261E)),
            ),
          ),
        ),
      ],
    ),
  );

  Future<void> _confirmRestartFromApril() async {
    if (_isRestoring || _isRestarting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('public-demo-restart-april-dialog'),
        title: Text(
          _modeSelectEnabled ? '遊び方を選び直しますか？' : 'Public Demoを4月からやり直しますか？',
        ),
        content: Text(
          _modeSelectEnabled
              ? '今の会社の進行と保存データを削除して、遊び方の選択に戻ります。'
              : '現在のPublic Demo 0.1の進行と保存データを削除し、'
                    '1年目4月の初期状態へ戻します。通常ゲームの保存データは変更しません。',
        ),
        actions: [
          TextButton(
            key: const Key('public-demo-restart-april-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const Key('public-demo-restart-april-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_modeSelectEnabled ? '選び直す' : '4月からやり直す'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _restartGame();
  }

  /// 年度結果の「2年目へ進む」: 現金・社員・参画・取引先・信頼度を引き継いで、
  /// 次の年の4月へ進む（Owner決定 2026-12-20: 公開版でも2年目へ進める）.
  void _continueToNextYear() {
    if (_isRestoring || _isRestarting || !_game.canContinueToNextYear) return;
    _commitAggregate(_game.continueToNextYear());
    ScaffoldMessenger.of(context).showSnackBar(
      publicDemoSnackBar(content: Text('${_game.state.year}年目の4月が始まりました')),
    );
  }

  /// 年度結果の「新しい会社を最初から始める」: 今の遊び方のまま、引き継ぎなしで
  /// 新しい会社を1年目4月から始める（遊び方の選び直しは出さない）.
  /// 今のプレイの保存は消えるので確認する.
  Future<void> _confirmStartNextTerm() async {
    if (_isRestoring || _isRestarting) return;
    final mode = s.playMode.freshRun;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('public-demo-next-term-dialog'),
        title: const Text('新しい会社を最初から始めますか？'),
        content: Text(
          '今の結果を閉じて、引き継ぎなしで「${mode.label}」を'
          '1年目4月から新規開始します。今のプレイの保存データは消えます。',
        ),
        actions: [
          TextButton(
            key: const Key('public-demo-next-term-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const Key('public-demo-next-term-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('始める'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _restartGame(nextMode: mode);
  }

  /// Clears Public Demo storage only after every earlier queued save. The
  /// terminal aggregate remains visible until clear succeeds; otherwise a
  /// failed browser write cannot silently turn into a pretend fresh session.
  Future<void> _restartGame({PublicDemoPlayMode? nextMode}) async {
    if (_isRestoring || _isRestarting) return;
    _setState(() => _isRestarting = true);
    var cleared = false;
    try {
      cleared = await _enqueuePersistence<bool>(widget.saveService.clear);
    } catch (_) {
      cleared = false;
    }
    if (!mounted) return;
    if (!cleared) {
      _setState(() => _isRestarting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        publicDemoSnackBar(content: Text('保存データを削除できませんでした。現在のプレイを続けます。')),
      );
      return;
    }
    // FIRST-FUN-YEAR P1 (Issue #229): a restart is a brand-new playthrough,
    // so it clears any recorded Opening Context dismissal too — for the
    // inert default [PublicDemoOpeningMarker] both calls are no-ops and
    // `hasSeenOpening` still resolves `true`, so `_showOpening` stays false
    // exactly as before this screen existed (every existing restart test
    // keeps passing unmodified); the real persisted marker instead shows the
    // Opening Context again on the next fresh playthrough.
    await widget.openingMarker.clear();
    final showOpening = await _resolveShowOpening(hasRestoredSave: false);
    // 1年目のガイド: やり直し・次の期は新しいゲーム（ガイドはオンで始まる）.
    await _guideStore.startNewRun();
    await _agendaStore.save(null);
    final guide = await _guideStore.load();
    if (!mounted) return;
    _setState(() {
      _guideEnabled = guide.enabled;
      _guideSeenTips = guide.seenTips;
      _guideFailureLine = null;
      // A fresh runSeed every time (SEEDED-RNG-REUSE-1): "4月からもう一度"
      // is a brand-new playthrough, never a replay of the abandoned one's
      // seed — matches [PublicDemoState.aprilStart]'s own doc.
      _game = PublicDemoAggregate.initial(runSeed: widget.debugSeed);
      _isRestarting = false;
      // A fresh playthrough starts back on HOME, whether restart was
      // triggered from the bankruptcy terminal card (already on HOME) or
      // from the Menu tab's test-only restart control.
      _selectedTabIndex = _S._homeTabIndex;
      _showOpening = showOpening;
      // 年度結果の「次の期を始める」: 遊び方はそのまま（選び直さない）.
      if (nextMode != null) {
        _game = PublicDemoAggregate.start(
          runSeed: widget.debugSeed,
          playMode: nextMode,
        );
      }
      _showModeSelect = nextMode == null && _modeSelectEnabled;
      _modeSelectOverGame = false;
      _hiyoriExpanded = false;
      _tabDetails = false;
      _dismissedDecisionKeys.clear();
      _agendaLedger.reset();
      _gameOverPending = false;
    });
    _resetMonthScroll();
  }
}
