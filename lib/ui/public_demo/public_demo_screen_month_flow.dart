part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: 月の流れ（面談・面接・4〜7月の締め・月送り確認）。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SMonthFlow on _S {
  void _resetMonthScroll() {
    // 前の月までの見送り履歴は自動で掃除する.
    final prefix = '${s.month}:';
    _dismissedDecisionKeys.removeWhere((k) => !k.startsWith(prefix));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    });
    // 月が進んだあと（新しい月の最初）にも、序盤の強制イベントを確認する.
    _scheduleForcedSales();
  }

  void ars(int i, PublicDemoReplacementStage x) => _commitAggregate(
    _game.withAssignmentUpdate(
      workflow.assignments[i].engineerId,
      replacementStage: x,
    ),
  );
  // Best-effort decode of an event-modal image before its dialog opens, so
  // the first painted frame already has pixels instead of a blank
  // AspectRatio box that pops in and shifts the dialog's layout once decode
  // finishes (investigation report §3C). A decode/network failure (e.g. a
  // corrupt asset) must never block game progression — each dialog's own
  // Image.errorBuilder is the only place that handles the visual fallback,
  // so failures here are swallowed silently.
  // precacheImage() catches its own decode/network errors internally and
  // never rejects the returned Future for them (it resolves the Future
  // regardless, then reports the error via FlutterError.reportError) — a
  // bare try/catch around the await does not see a corrupt asset like
  // order_decision.jpg. Passing `onError` intercepts it at the source
  // instead, so a broken image never surfaces as an unhandled framework
  // error. The outer try/catch only guards truly unexpected synchronous
  // failures (e.g. a bad BuildContext), keeping this best-effort no matter
  // what goes wrong.
  Future<void> _precacheEventImage(String asset) async {
    if (!mounted) return;
    try {
      await precacheImage(
        AssetImage(asset),
        context,
        onError: (exception, stackTrace) {},
      );
    } catch (_) {}
  }

  /// FIRST-FUN-QUARTER-VISUAL-POLISH P1-A: the single place every
  /// 上位会社面談/客先面談 surface (the legacy [PublicDemoInterviewResultDialog] path
  /// and the interactive [PublicDemoProjectInterviewDialog]) picks its scene
  /// image from, so the two events can never drift back to sharing one
  /// indistinguishable photo. [partner] `true` is 上位会社面談 (the boardroom
  /// negotiation with the prime/partner company); `false` is 客先面談 (the
  /// end client).
  String _interviewSceneAsset(bool partner) =>
      partner ? AssetPaths.locationMeetingRoom : AssetPaths.locationCafeMeeting;

  /// Companion to [_interviewSceneAsset] — the icon each scene's own
  /// `errorBuilder` falls back to if the real photo ever fails to decode.
  IconData _interviewSceneFallbackIcon(bool partner) =>
      partner ? Icons.meeting_room_outlined : Icons.storefront_outlined;

  Future<void> ei(int i, PublicDemoInterviewType t) async {
    if (t == PublicDemoInterviewType.partner && s.salesRemaining <= 0) return;
    final e = workflow.engineers[i],
        r = PublicDemoInterviewEvaluator.evaluate(
          type: t,
          profile: e.interviewProfile,
          actualCapability: capabilityFor(e.id),
        );
    // WORKFLOW-STATE-1AB FIX5 P1: the domain derives the resulting stage
    // (and score) itself, from this engineer's own authoritative
    // interview profile/capability — `r` above is computed identically,
    // from the same (unchanged-in-between) `state`, purely for this
    // dialog's own display text; it is never passed in as the outcome.
    _commitAggregate(
      _game.recordEngineerInterviewResult(engineerId: e.id, type: t),
    );
    if (!mounted) return;
    final partner = t == PublicDemoInterviewType.partner;
    await _precacheEventImage(_interviewSceneAsset(partner));
    if (!mounted) return;
    // Issue #245 Finding #3 (HIDDEN-PARAMS-1): the raw `r.score`/a numeric
    // "基準点60点" threshold are never shown to the player — only the
    // truthful, qualitative pass/fail explanation below. `r` above still
    // drives every commit/points/nextAction decision; only what is *shown*
    // changed.
    await showDialog<void>(
      context: context,
      builder: (context) => PublicDemoInterviewResultDialog(
        interviewName: partner ? '上位会社面談' : '客先面談',
        personName: e.name,
        passed: r.passed,
        imageAsset: _interviewSceneAsset(partner),
        fallbackIcon: _interviewSceneFallbackIcon(partner),
        points: [
          partner ? '経歴・スキルの案件適合度を確認' : '技術力と現場での適合度を確認',
          r.passed ? '総合的な適性が評価されました' : '総合的な適性が基準に届きませんでした',
        ],
        nextAction: r.passed
            ? (partner ? '次は客先面談へ進みます' : '面談通過。案件を受注できます')
            : '別案件へ再営業しましょう',
      ),
    );
  }

  /// CORE-GAMEPLAY Phase 6 (Project Interview Gameplay): the `客先面談`
  /// entry point. When [engineer] has a real Phase 5
  /// [PublicDemoMatchingProposal] — [PublicDemoAggregate
  /// .projectInterviewCandidateFor] resolves it back to a genuine Phase 4
  /// project — this opens the interactive project interview instead of the
  /// pre-Phase-6 generic [ei] evaluation. An engineer who reached
  /// `partnerInterviewPassed` without ever using Matching (including every
  /// pre-Phase-6 save) has no proposal at all and keeps the exact existing
  /// [ei] behavior unchanged.
  /// 帳簿の案件の面談は、どの入口からも同じ判断シート→面談の場面で進める.
  /// 帳簿の案件でなければ false（従来の面談ダイアログへ）.
  Future<bool> _openLedgerInterview(String engineerId) async {
    if (_game.proposedOfferFitFor(engineerId) == null) return false;
    final decision = PublicDemoSalesDecisions.attendDecisionFor(
      _game,
      engineerId,
    );
    if (decision == null) return false;
    await _openDecision(decision);
    return true;
  }

  Future<void> _startClientInterview(int i) async {
    final engineer = workflow.engineers[i];
    // 2026-12-20: 判断シートの面談と同じ流れに統一する（同席の選択 → 面談の
    // 場面 → 結果連絡）。以前はここだけ別の面談ダイアログが開いていた.
    if (await _openLedgerInterview(engineer.id)) return;
    if (_game.projectInterviewCandidateFor(engineer.id) != null) {
      await _openProjectInterview(
        engineer.id,
        type: PublicDemoInterviewType.client,
      );
    } else {
      await ei(i, PublicDemoInterviewType.client);
    }
  }

  /// Issue #245 Phase B2 (Partner Interview Gameplay): the `上位会社面談`
  /// entry point — mirrors [_startClientInterview] exactly, one pipeline
  /// stage earlier. `案件紹介` ([_introduceProject]) already proposes a real
  /// Phase 5 [PublicDemoMatchingProposal] for this engineer before the
  /// player can ever reach `introduced`, so in normal play
  /// [PublicDemoAggregate.projectInterviewCandidateFor] always resolves here
  /// and the interactive mini-game opens; the legacy generic [ei] evaluation
  /// remains only as the fallback for a save/month with no real candidate at
  /// all (should not happen in normal play — see [_bestFitProjectIdFor]'s
  /// own doc).
  Future<void> _startPartnerInterview(int i) async {
    final engineer = workflow.engineers[i];
    if (await _openLedgerInterview(engineer.id)) return;
    if (_game.projectInterviewCandidateFor(engineer.id) != null) {
      await _openProjectInterview(
        engineer.id,
        type: PublicDemoInterviewType.partner,
      );
    } else {
      await ei(i, PublicDemoInterviewType.partner);
    }
  }

  /// Codex P2-2 fix (PR #214): activating `客先面談` twice in quick
  /// succession — before this method's first `await` yields and any
  /// `setState`-driven button disable could even repaint — used to be able
  /// to push [PublicDemoProjectInterviewDialog] twice. Each pushed dialog
  /// captures its own `aggregate: _game` snapshot at build time and only
  /// ever writes back through [_commitAggregate] when it closes; with two
  /// independent dialogs alive at once, closing the top one commits its
  /// result, but the still-open dialog underneath still holds the *older*
  /// pre-result snapshot — interacting with it (or it simply also
  /// completing) then commits that stale snapshot over the first result,
  /// silently undoing it and replacing it with a second, independently
  /// chosen outcome for the same interview.
  ///
  /// [_projectInterviewLaunchInProgress] closes this by making a second
  /// activation a no-op for as long as any one project-interview route is
  /// in flight, from the moment this method is entered — set **before** the
  /// `await _precacheEventImage(...)` below, since that await is exactly
  /// the window the race above exploited, not after it returns — until the
  /// route is fully gone, via `try`/`finally` so the guard is released
  /// whether the dialog resolves normally (pass or fail), the player
  /// dismisses/backs out of it, or this widget is disposed while the
  /// `await`s here are still pending (a `finally` block still runs after
  /// disposal; it only ever mutates this plain field, never calls
  /// `setState`, so that is safe). This does not depend on, or replace, any
  /// button-level `setState` disable — the field is checked and set
  /// synchronously, before any such disable could even take visual effect.
  /// [type] (Issue #245 Phase B2 addition) selects which leg of the
  /// interactive mini-game to open — see [PublicDemoProjectInterviewDialog]'s
  /// own doc for why partner/client share this exact same launch path,
  /// double-tap guard included: [_projectInterviewLaunchInProgress] is one
  /// shared in-flight flag for both legs, since only one project-interview
  /// route (of either kind) can ever be on screen for this widget at a time.
  Future<void> _openProjectInterview(
    String engineerId, {
    required PublicDemoInterviewType type,
  }) async {
    if (_projectInterviewLaunchInProgress) return;
    _projectInterviewLaunchInProgress = true;
    try {
      await _precacheEventImage(
        _interviewSceneAsset(type == PublicDemoInterviewType.partner),
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => PublicDemoProjectInterviewDialog(
          engineerId: engineerId,
          aggregate: _game,
          onCommit: _commitAggregate,
          type: type,
        ),
      );
    } finally {
      _projectInterviewLaunchInProgress = false;
    }
  }

  // april()/may() used to setState the month advance *before* awaiting the
  // event dialog. showDialog's fade-in transition runs for Material's
  // default 150ms, so for that whole window the ListView behind the modal
  // barrier was already rebuilt for the next month (new cards, new button
  // labels) while the dialog itself was still fading in on top of it — two
  // unrelated text changes animating at once, which on iPhone Safari reads
  // as a momentary garbled/overlapping frame. Reordered so the month
  // (and any state it gates, e.g. `assignments`) is only committed via
  // setState *after* `await showDialog(...)` returns, i.e. after the user
  // has taken the confirm action and the dialog has fully closed — the
  // background never repaints while a dialog transition is in flight.
  // `workflow` never changes during the (non-interactive) awaited dialog, so
  // `_game.closeApril` computing `orderedEngineers` from it at commit time
  // (below) is identical to a pre-dialog snapshot — this only changes when
  // the transition is committed, not what is computed or in what order
  // events fire.
  Future<void> april() async {
    if (await _stoppedByForcedDecision()) return;
    // Issue #168 FIRST-FUN-YEAR-ONBOARDING-1: April is the first month this
    // guard fires for — mirrors `closeOrdinaryMonth()`'s own check (August-
    // March) and `july()`'s required-only check, wiring the same existing
    // `PublicDemoMonthGuard`/`PublicDemoMonthGuardWarningDialog` authority
    // into the one remaining ungated close path this Issue names. No new
    // guard rule: `_monthGuardRecommendedCandidates` already reads from the
    // same `_recommendedActionCandidates` HOME's own recommended-action slot
    // uses, so April only warns about an engineer who is genuinely
    // `readyForFieldSales` and has not yet started (see
    // `_addEngineerStageCandidate`'s own `waiting`/`skillSheet` branches).
    if (!await _confirmMonthCloseIfRecommendedOutstanding()) return;
    await _precacheEventImage(AssetPaths.eventRecruitmentApplication);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => const PublicDemoEventDialog(
        // CORE-GAMEPLAY Phase 4.5: superseded Issue #168 Finding C's
        // "既存の候補者プールが確認できる" copy. That copy was itself already
        // a truthfulness fix over the original ("新しい応募が届きました") for
        // the applicants `publicDemoMayApplicants` used to pre-seed into
        // `PublicDemoWorkflowState.initial()` from game start — but Phase
        // 4.5 removes that pre-seed entirely (a new game now starts with
        // zero applicants), so there is no longer any candidate pool of any
        // kind to "確認できます" the moment April closes. This copy states
        // the one thing that stays true on every playthrough regardless of
        // what the player did in April: recruiting is a real action
        // (求人媒体) the player takes on 営業, not something that happens on
        // its own.
        title: '採用は求人媒体から始まります',
        imageAsset: AssetPaths.eventRecruitmentApplication,
        imageKey: Key('public-demo-recruitment-application-image'),
        message: '募集をしないと、応募者は来ません。',
        nextAction: '5月からホームで求人を出すか決められます。',
      ),
    );
    if (!mounted) return;
    final closedMonth = s.month;
    _commitAggregate(_game.closeApril(monthlyExpenses: _game.monthEndExpenses));
    await _maybeShowMonthlyReport(closedMonth);
    _resetMonthScroll();
  }

  void recruit(int i) {
    // WORKFLOW-STATE-1AB FIX3 P1-1: completeInterview validates and
    // consumes the real sales-slot prerequisite and mints the applicant's
    // genuine interview record atomically — there is no longer a
    // zero-argument `markInterviewed`/`markApplicantInterviewed` a caller
    // could reach independently of that check.
    final result = _game.completeInterview(workflow.applicants[i].id);
    if (!result.isCompleted) return;
    _commitAggregate(result.aggregate);
  }

  /// The active (not yet decided) interactive interview session for
  /// [applicantId], if one has been started (CORE-GAMEPLAY Phase 3).
  RecruitmentInterviewSession? _activeInterviewSession(String applicantId) =>
      workflow.interviewSessions
          .where(
            (session) =>
                session.applicantId == applicantId && !session.completed,
          )
          .firstOrNull;

  /// [applicantId]'s finished interactive interview session, if the player
  /// has completed one (AI Replay Audit #3 P1 fix). `null` while a session
  /// is still in progress or has never been started -- callers use this to
  /// find the real Q&A data [PublicDemoRecruitmentInterview
  /// .finalEvaluationScore] needs; they must never fall back to displaying
  /// or gating on anything before this exists.
  RecruitmentInterviewSession? _completedInterviewSession(String applicantId) =>
      workflow.interviewSessions
          .where(
            (session) =>
                session.applicantId == applicantId && session.completed,
          )
          .firstOrNull;

  /// The real, post-interview evaluation for [applicant] (AI Replay Audit
  /// #3 P1 fix) -- `null` until their interactive interview session is
  /// actually completed, so a caller can never reveal or act on an
  /// evaluation before the Q&A genuinely concludes. See
  /// [PublicDemoRecruitmentInterview.finalEvaluationScore] for how the
  /// candidate's actual answer credibility now moves this away from the
  /// pre-interview [PublicDemoApplicant.interviewScore] baseline.
  int? _finalInterviewEvaluation(PublicDemoApplicant applicant) =>
      PublicDemoRecruitmentInterview.finalEvaluationScore(
        applicant: applicant,
        session: _completedInterviewSession(applicant.id),
      );

  /// Whether [applicantId]'s interview was decided "採用候補として進める" —
  /// the point at which the pre-existing 合格・給与提示 offer flow becomes
  /// this card's action again, exactly as it always has been. A session
  /// decided "見送る" never reaches this: [PublicDemoAggregate
  /// .concludeInterviewSession] moves that applicant to
  /// `PublicDemoApplicantStage.rejected` in the same commit, so this
  /// `interviewed`-stage branch never renders for them again.
  bool _interviewDecidedHired(String applicantId) =>
      workflow.interviewSessions.any(
        (session) =>
            session.applicantId == applicantId &&
            session.completed &&
            session.outcome == InterviewOutcome.hired,
      );

  Future<void> _openInterview(String applicantId) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => PublicDemoRecruitmentInterviewDialog(
        applicantId: applicantId,
        aggregate: _game,
        onCommit: _commitAggregate,
      ),
    );
  }

  Future<void> offer(int i) async {
    final a = workflow.applicants[i];
    final slot = _game.hireSlotForecast(
      inexperienced: !a.canEnterPreJoinSales,
      monthlySalary: a.requestedMonthlySalary,
    );
    final result = await showDialog(
      context: context,
      builder: (context) => PublicDemoSalaryOfferDialog(
        applicant: a,
        slotWarns: slot.warns,
        slotLines: slot.lines,
      ),
    );
    if (!mounted || result == null) return;
    // WORKFLOW-STATE-1 §11: the UI only chose which candidate salary to
    // evaluate (`result` is already a pure PublicDemoSalaryOffer). Whether
    // it becomes authoritative — and whether a BindingOffer is minted at
    // all — is decided entirely inside PublicDemoOfferAcceptance.accept.
    _commitAggregate(
      _game.acceptOffer(
        applicantId: a.id,
        offer: result,
        fiscalCloseId: PublicDemoFiscalCloseId.forMonth(s.month),
      ),
    );
    if (!mounted) return;
    await _showOfferResultIfDecided(a.id);
  }

  /// SES First Fun Quarter AI Replay Audit #2 P1-3 Fresh Audit fix: shown
  /// after [offer] commits, identically whether `offer(i)` was reached
  /// through HOME's guided "次にやること" card
  /// ([_addApplicantStageCandidate]'s `applicantSalaryOffer` emission,
  /// `unawaited(offer(index))`) or 営業's own `合格・給与提示` button — one
  /// call site, one dialog, no per-entry-point special case.
  ///
  /// Purely reads back the applicant's already-committed
  /// [PublicDemoApplicantStage]/[PublicDemoApplicant.acceptedMonthlySalary]/
  /// [PublicDemoApplicant.salaryRelationshipReason] — every one of those
  /// fields was already written by [PublicDemoOfferAcceptance.accept] before
  /// this method is ever called (see [offer]'s own `_commitAggregate` call
  /// just above), so this never re-runs or duplicates that judgement, and
  /// closing the dialog cannot change or recompute it. Silently does
  /// nothing when [applicantId]'s stage is not (yet) `offerAccepted`/
  /// `offerDeclined` — the one real case being
  /// [PublicDemoAggregate.acceptOffer]'s existing
  /// `state.isFinanciallyRestricted` no-op guard, where nothing was
  /// actually decided and showing a result would be fabricating one.
  /// Reusing `context` after the `await showDialog` above is guarded by the
  /// same `if (!mounted) return` every other post-await call site on this
  /// screen already uses.
  Future<void> _showOfferResultIfDecided(String applicantId) async {
    final applicant = workflow.applicants
        .where((candidate) => candidate.id == applicantId)
        .firstOrNull;
    if (applicant == null) return;
    final accepted = switch (applicant.stage) {
      PublicDemoApplicantStage.offerAccepted => true,
      PublicDemoApplicantStage.offerDeclined => false,
      _ => null,
    };
    if (accepted == null) return;
    final salary = applicant.acceptedMonthlySalary;
    if (salary == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => PublicDemoOfferResultDialog(
        applicantName: applicant.name,
        portraitAssetPath: homeOfficeStagePortraitFor(applicant.id),
        accepted: accepted,
        offeredMonthlySalary: salary,
        reason: applicant.salaryRelationshipReason ?? '給与条件で入社',
      ),
    );
  }

  static const int _preEntryPassScore =
      PublicDemoWorkflowState.preEntryPassScore;

  Future<void> pi(int i) async {
    if (s.salesRemaining <= 0) return;
    final a = workflow.applicants[i];
    final score = a.salesSkillFit;
    final passed = score >= PublicDemoWorkflowState.preEntryPassScore;
    // WORKFLOW-STATE-1AB FIX5 P1: the domain derives pass/fail itself from
    // this applicant's own authoritative salesSkillFit — `passed` above is
    // computed identically, purely for this dialog's own display text.
    _commitAggregate(_game.recordPreEntryPartnerInterviewResult(a.id));
    if (!mounted) return;
    await _precacheEventImage(_interviewSceneAsset(true));
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => PublicDemoInterviewResultDialog(
        interviewName: '上位会社の書類選考',
        personName: a.name,
        score: score,
        passed: passed,
        imageAsset: AssetPaths.eventRecruitmentApplication,
        fallbackIcon: Icons.description_outlined,
        points: [
          '面談はなく、入社前スキルシートと案件要件の適合度で判定',
          passed
              ? '基準点$_preEntryPassScore点をクリア'
              : '基準点$_preEntryPassScore点に届かず',
        ],
        nextAction: passed ? '次は客先の書類選考へ進みます' : '別案件へ再営業しましょう',
      ),
    );
  }

  Future<void> ci(int i) async {
    final a = workflow.applicants[i];
    final score = a.salesSkillFit;
    final passed = score >= PublicDemoWorkflowState.preEntryPassScore;
    // WORKFLOW-STATE-1AB FIX5 P1: the domain derives pass/fail itself from
    // this applicant's own authoritative salesSkillFit — `passed` above is
    // computed identically, purely for this dialog's own display text.
    _commitAggregate(_game.recordPreEntryClientInterviewResult(a.id));
    if (!mounted) return;
    await _precacheEventImage(_interviewSceneAsset(false));
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => PublicDemoInterviewResultDialog(
        interviewName: '客先の書類選考',
        personName: a.name,
        score: score,
        passed: passed,
        imageAsset: AssetPaths.eventRecruitmentApplication,
        fallbackIcon: Icons.description_outlined,
        points: [
          '面談はなく、入社前の技術力と案件適合度で判定',
          passed
              ? '入社前営業の通過基準$_preEntryPassScore点をクリア'
              : '入社前営業の通過基準$_preEntryPassScore点に届かず',
        ],
        nextAction: passed ? '書類選考通過。6月受注へ進めます' : '別案件へ再営業しましょう',
      ),
    );
  }

  bool accepted(PublicDemoApplicant a) => {
    PublicDemoApplicantStage.offerAccepted,
    PublicDemoApplicantStage.preEntrySkillSheet,
    PublicDemoApplicantStage.preEntrySelling,
    PublicDemoApplicantStage.preEntryIntroduced,
    PublicDemoApplicantStage.preEntryPartnerPassed,
    PublicDemoApplicantStage.preEntryPartnerFailed,
    PublicDemoApplicantStage.preEntryClientPassed,
    PublicDemoApplicantStage.preEntryClientFailed,
    PublicDemoApplicantStage.juneOrdered,
  }.contains(a.stage);
  Future<void> may() async {
    if (await _stoppedByForcedDecision()) return;
    // Issue #168 FIRST-FUN-YEAR-ONBOARDING-1: same Month Guard wiring as
    // `april()` above — checked before this handler's own event dialog and
    // `closeMay` commit, exactly mirroring `closeOrdinaryMonth()`'s ordering.
    if (!await _confirmMonthCloseIfRecommendedOutstanding()) return;
    final first = workflow.applicants
        .where((a) => a.stage == PublicDemoApplicantStage.juneOrdered)
        .toList();
    if (!mounted) return;
    if (first.isNotEmpty) {
      // 入社する本人の顔を出す（固定の場面絵だと、別の人に見えた）.
      PublicDemoPortraits.rememberNames({first.first.id: first.first.name});
      PublicDemoPortraits.rememberGenders({
        first.first.id: first.first.effectiveGender,
      });
      PublicDemoPortraits.rememberApplicants([first.first]);
      final joinImage =
          PublicDemoPortraits.forPersonId(first.first.id) ??
          AssetPaths.eventFirstAssignment;
      await _precacheEventImage(joinImage);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => PublicDemoEventDialog(
          title: '入社・初参画！',
          imageAsset: joinImage,
          imageKey: const Key('public-demo-first-assignment-image'),
          message: [
            '${[for (final a in first) '${a.name}さん'].join('と')}が入社し、案件への参画を開始しました。',
            // 決まった取引先・案件・単価（Owner決定 2026-12-27）.
            for (final a in first)
              '${first.length > 1 ? '${a.name}さん\n' : ''}'
                  '${_game.preEntryOrderLine(a.id)}',
          ].join('\n'),
          nextAction: '参画中の社員の翌月発注を確認しましょう。',
        ),
      );
      if (!mounted) return;
    }
    // WORKFLOW-STATE-1 §12, WORKFLOW-STATE-1AB FIX3 P1-3/P1-4: join,
    // engineer creation, assignment-roster computation, growth, and the
    // finance close all happen inside one atomic `closeMay` aggregate
    // command — there is no `assignments`/`joinedApplicants` parameter for
    // this widget to supply; both are derived entirely from the
    // aggregate's own authoritative facts.
    final closedMonth = s.month;
    // 6月の採用ミッションのために、応募者カードを必ず置く（指摘1）. 経済の
    // 計算（月末の締め・ボット）には入らず、実際の画面の月送りだけで置く.
    _commitAggregate(
      _game
          .closeMay(week: 9, monthlyExpenses: _game.monthEndExpenses)
          .withFirstHireApplicant(),
    );
    await _maybeShowMonthlyReport(closedMonth);
    _resetMonthScroll();
  }

  void decideOrder(int i) {
    final a = workflow.assignments[i];
    _commitAggregate(
      _game.withAssignmentUpdate(
        a.engineerId,
        nextOrderStatus: a.willOfferNextMonthFor(capabilityFor(a.engineerId))
            ? PublicDemoNextOrderStatus.offered
            : PublicDemoNextOrderStatus.notOffered,
      ),
    );
  }

  void acceptOrder(int i) {
    _commitAggregate(
      _game.withAssignmentUpdate(
        workflow.assignments[i].engineerId,
        nextOrderStatus: PublicDemoNextOrderStatus.accepted,
      ),
    );
  }

  void replacementPartner(int i) {
    if (s.salesRemaining <= 0) return;
    final a = workflow.assignments[i];
    _commitAggregate(
      _game.consumeSlotAndSetReplacementStage(
        a.engineerId,
        a.replacementPartnerScoreFor(capabilityFor(a.engineerId)) >= 60
            ? PublicDemoReplacementStage.partnerPassed
            : PublicDemoReplacementStage.partnerFailed,
      ),
    );
  }

  void replacementClient(int i) {
    final a = workflow.assignments[i];
    ars(
      i,
      a.replacementClientScoreFor(capabilityFor(a.engineerId)) >= 60
          ? PublicDemoReplacementStage.clientPassed
          : PublicDemoReplacementStage.clientFailed,
    );
  }

  /// CORE-GAMEPLAY Phase 7A (Assignment Lifecycle): ends the current
  /// project's assignment and releases the engineer back to the real Sales
  /// pipeline (`PublicDemoSalesStage.waiting`) — see
  /// [PublicDemoWorkflowState.endAssignment]'s own doc for the full
  /// precondition/atomicity contract. `_commitAggregate` here is a true
  /// no-op unless [PublicDemoAggregate.endAssignment]'s own precondition
  /// holds, so a stray double-tap (or a resend after an already-processed
  /// press) can never end the same assignment twice.
  void endAssignment(int i) {
    final a = workflow.assignments[i];
    _commitAggregate(_game.endAssignment(a.engineerId));
  }

  Future<void> june() async {
    if (await _stoppedByForcedDecision()) return;
    // Issue #168 FIRST-FUN-YEAR-ONBOARDING-1: same Month Guard wiring as
    // `april()`/`may()` above. `june()` was synchronous before this change
    // (no event dialog of its own); it becomes `Future<void> async` solely
    // to await this check, mirroring `closeOrdinaryMonth()`'s ordering — its
    // own commit/reset logic below is otherwise unchanged.
    if (!await _confirmMonthCloseIfRecommendedOutstanding()) return;
    // お金の見込み統一: the same expenses and continuation count the money
    // outlook's trial close uses ([PublicDemoMoneyCommands]).
    final closedMonth = s.month;
    _commitAggregate(
      _game.closeJune(
        assignedInJuly: _game.juneAssignedInJuly,
        monthlyExpenses: _game.monthEndExpenses,
      ),
    );
    await _maybeShowMonthlyReport(closedMonth);
    _resetMonthScroll();
  }

  /// プレイ検証の指摘5: 昇給相談は判断シートで決める（旧ダイアログから移行）.
  Future<void> raise(int i) async {
    final a = workflow.applicants[i];
    final choice = await showPublicDemoDecisionSheet(
      context,
      PublicDemoRaiseSheet.spec(
        a,
        salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(_game),
      ),
    );
    final decision = PublicDemoRaiseSheet.decisionFor(choice);
    if (!mounted || decision == null) return;
    _commitAggregate(
      _game.applyRaiseDecision(
        a.id,
        decisionMonth: s.month,
        week: s.month * 4,
        decision: decision,
      ),
    );
  }

  /// Issue #167 FIRST-FUN-YEAR-LATE-GAME-1 Phase 1: the single entry point
  /// for the founder follow-up decision, bound identically from the
  /// employees-tab card and the HOME recommended-action CTA. プレイ検証の
  /// 指摘5: the choice and its result are judgement sheets now. The result is
  /// never shown when the commit was silently rejected
  /// (`identical(next, _game)`), so the player is never told an effect
  /// happened when it did not.
  Future<void> founderFollowUp(PublicDemoEngineerSales e) async {
    final canAffordInvestSupport =
        s.cash >= PublicDemoFounderFollowUp.investSupportCost &&
        !s.isFinanciallyRestricted;
    final choice = await showPublicDemoDecisionSheet(
      context,
      PublicDemoFollowUpSheet.spec(
        e,
        canAffordInvestSupport: canAffordInvestSupport,
        salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(_game),
      ),
    );
    final decision = PublicDemoFollowUpSheet.decisionFor(choice);
    if (!mounted || decision == null) return;
    final next = _game.applyFounderFollowUpDecision(
      engineerId: e.id,
      decision: decision,
    );
    final applied = !identical(next, _game);
    _commitAggregate(next);
    if (!applied || !mounted) return;
    await showPublicDemoOutcomeSheet(
      context,
      success: decision != PublicDemoFounderFollowUpDecision.holdBack,
      title: decision == PublicDemoFounderFollowUpDecision.holdBack
          ? '今回は任せました'
          : '${e.name}をフォローしました',
      line: PublicDemoFollowUpSheet.effectLine(decision),
      personId: e.id,
    );
  }

  int get _julyMonthlyExpenses => _game.monthEndExpenses;

  /// The outstanding actions the Month Guard should warn about for the
  /// current month-close attempt (Issue #119), built from the SAME
  /// `_recommendedActionCandidates` HOME's one recommended-action slot
  /// already uses — never a second, widget-local re-derivation of which
  /// actions are outstanding.
  ///
  /// Two kinds are deliberately excluded before the guard ever sees them:
  ///
  ///  * [HomeRecommendedActionKind.cashShortageResponse] — purely
  ///    informational (`HomeRecommendedActionKind.isInformational`); an
  ///    informational item must never produce a warning.
  ///  * [HomeRecommendedActionKind.summerBonusDecision] — already owned
  ///    exclusively by the `required` rule above; `july()` never reaches
  ///    this getter while it is outstanding (it returns from
  ///    `decideSummerBonus` first), so this exclusion is defense in depth,
  ///    not load-bearing.
  ///  * [HomeRecommendedActionKind.founderFollowUp] — Issue #167
  ///    FIRST-FUN-YEAR-LATE-GAME-1 Phase 1's design principle #1 is
  ///    explicit that this decision "does not need to be a forced modal
  ///    every month": it stays eligible across the whole August-February
  ///    window (`PublicDemoFounderFollowUp.isEligible`), so warning on
  ///    every single month-close attempt during that stretch would turn an
  ///    optional, player-paced decision into exactly the nag this feature
  ///    exists to avoid. The card and HOME CTA remain visible and available
  ///    the whole window regardless of this exclusion.
  ///  * [HomeRecommendedActionKind.recruitmentMedia] — CORE-GAMEPLAY Phase
  ///    4.5's merge-blocker fix widened this from a one-time May card to
  ///    every month the domain's own `canUseRecruitmentMediaInMonth` allows
  ///    and this month has not yet used it (April-August). Recruiting is a
  ///    discretionary, costed economic choice, not an outstanding decision
  ///    the player forgot — the same "does not need to be a forced modal
  ///    every month" principle [founderFollowUp] states above applies
  ///    identically here, and without this exclusion the guard would nag on
  ///    literally every close in that window, including a run where the
  ///    player has genuinely finished everything else. The card and HOME
  ///    CTA remain visible and available regardless of this exclusion.
  List<PublicDemoMonthGuardCandidate> get _monthGuardRecommendedCandidates => [
    // 期限つきの契約更新（2026-12-20）: 決めずに月を進めると、同条件で更新を
    // 申し込む。あとから知って驚かないよう、月末警告で先に示す.
    for (final decision in PublicDemoDecisions.of(
      _game,
      dismissed: _dismissedThisMonth,
    ))
      if (decision.kind == PublicDemoDecisionKind.renewal)
        PublicDemoMonthGuardCandidate(
          id: decision.id,
          actionName: decision.title,
          note: decision.ratePriceChanges
              ? '決めないと更新を申し込みます（${decision.rateLine}）'
              : '決めないと、同条件で更新を申し込みます（${decision.rateLine}）',
        ),
    for (final candidate in _recommendedActionCandidates)
      if (!candidate.action.kind.isInformational &&
          candidate.action.kind !=
              HomeRecommendedActionKind.summerBonusDecision &&
          candidate.action.kind != HomeRecommendedActionKind.founderFollowUp &&
          candidate.action.kind != HomeRecommendedActionKind.recruitmentMedia)
        PublicDemoMonthGuardCandidate(
          id: candidate.action.targetId == null
              ? candidate.action.kind.name
              : '${candidate.action.kind.name}:${candidate.action.targetId}',
          actionName: candidate.action.headline,
          note: _isContinuationAction(candidate.action.kind)
              ? '確かめないと、6月末で参画が終わります'
              : null,
        ),
  ];

  /// 6月末までの試用を7月以降も続けるかの行動.
  bool _isContinuationAction(HomeRecommendedActionKind kind) =>
      s.month == 6 &&
      (kind == HomeRecommendedActionKind.assignmentConfirmNextOrder ||
          kind == HomeRecommendedActionKind.assignmentAcceptNextOrder);

  /// The Domain-owned Month Guard's outstanding items for the current
  /// month-close attempt (Issue #119). This is the single source of truth
  /// for "is a required decision still outstanding" and "which recommended
  /// actions remain" — callers must consult it instead of independently
  /// re-deriving either condition (e.g. reading
  /// `s.summerBonusDecisionConfirmed` directly).
  List<PublicDemoMonthGuardItem> get _monthGuardItems =>
      PublicDemoMonthGuard.evaluate(
        month: s.month,
        monthCloseApplicable: !s.isCloseBlocked,
        summerBonusDecisionConfirmed: s.bonusDecisionConfirmed,
        outstandingRecommendedActions: _monthGuardRecommendedCandidates,
        outstandingForcedDecisions: [
          for (final decision in PublicDemoDecisions.forcedOf(
            _game,
            dismissed: _dismissedThisMonth,
          ))
            PublicDemoMonthGuardCandidate(
              id: decision.id,
              actionName: decision.title,
            ),
        ],
      );

  bool get _summerBonusDecisionRequired => _monthGuardItems.any(
    (item) => PublicDemoMonthGuard.isBonusDecisionItem(item.id),
  );

  /// 賞与の査定（Owner決定 2026-12-21）: 7月と12月に、月を進める前に必ず開く.
  /// メンバーごとに期内の活躍を読んで、増額・標準・減額・なしを付ける.
  Future<void> decideSummerBonus() async {
    final plans = await Navigator.of(context)
        .push<Map<String, PublicDemoSummerBonusPlan>>(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (context) => PublicDemoBonusAssessmentSheet(game: _game),
          ),
        );
    if (!mounted || plans == null) return;
    final next = _game.confirmBonusAssessment(plans);
    // 払えない査定などで決まらなかったときは、何も変えずに終える.
    if (identical(next, _game)) return;
    final season = PublicDemoBonus.seasonLabel(s.month);
    final total = next.assessedBonusAmount ?? 0;
    _commitAggregate(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      publicDemoSnackBar(
        content: Text(
          total == 0
              ? '$seasonの賞与は出さないことに決めました。'
              : '$seasonの賞与を決めました（総額 ${formatYen(total)}）。',
        ),
      ),
    );
  }

  /// 強制判断（Owner決定 2026-12-19）: 月を進める前に必ず選ばせる判断が
  /// 残っていれば、その判断シートを開いて月末進行を止める（`true`）。
  /// 選ばずにシートを閉じても月は進まない。ぜんぶ選び終えたら `false` を返し、
  /// 同じ押下でそのまま月末へ進む（2027-01-02 朝テストプレイ: もう一度「月を
  /// 進める」を押させていた）。判断で新しい対応（応募者など）が出たときは、
  /// 先にそれを見られるようにここで止める。判断待ちに残して見送れるのは、
  /// 後回し自体が選択になるものだけ.
  Future<bool> _stoppedByForcedDecision() async {
    // 月末の資金ショート（2026-12-20）: 現金がマイナスで締めた直後は、緊急融資か
    // ゲームオーバーかを選ぶまで、どの月も進めない.
    if (_game.isRescuePending) {
      await _runRescueEvent();
      return true;
    }
    // 最初の2人の提案・面談（2026-12-23）: 開始直後には自動で開かないが、
    // やらずに月は進められない。「月を進める」を押したら、そのシートを開く.
    if (_forcedSalesPending) {
      await _runForcedSales();
      return true;
    }
    final forced = PublicDemoDecisions.forcedOf(
      _game,
      dismissed: _dismissedThisMonth,
    ).firstOrNull;
    if (forced == null) return false;
    final month = s.month;
    final before = _openDecisionIds();
    // 2026-12-20: 必須の判断が複数残っていれば、1件ずつ（n/N件目）処理する.
    if (!await _runDecisionQueue(mustOnly: true)) {
      // 一覧に出ない必須の判断（念のため）は、直接シートを開く.
      await _openDecision(forced);
    }
    return !mounted || !_canContinueClosing(month, before);
  }

  /// 見送り可ではない、いま残っている判断の id.
  Set<String> _openDecisionIds() => {
    for (final d in PublicDemoDecisions.of(
      _game,
      dismissed: _dismissedThisMonth,
    ))
      if (d.listed &&
          publicDemoDecisionTierOf(d) != PublicDemoDecisionTier.optional)
        d.id,
  };

  /// 「月を進める」で開いた判断に答え終えて、そのまま月末へ進めるか.
  bool _canContinueClosing(int month, Set<String> before) =>
      s.month == month &&
      !s.isCloseBlocked &&
      _selectedTabIndex == _S._homeTabIndex &&
      PublicDemoDecisions.forcedOf(
        _game,
        dismissed: _dismissedThisMonth,
      ).isEmpty &&
      _openDecisionIds().difference(before).isEmpty;

  /// Issue #119 PLAYTHROUGH-BLOCKER-1: asks before a month-close attempt
  /// proceeds while `recommended`-level items are outstanding. Returns
  /// `true` when the caller may close the month — either nothing is
  /// outstanding, or the player chose to proceed anyway. A `required` item
  /// is never passed to this: the caller (`july()`) resolves it first and
  /// never reaches this check while one remains.
  Future<bool> _confirmMonthCloseIfRecommendedOutstanding() async {
    // 任意の判断しか残っていなければ、1回の押下で月を進める（Owner指示
    // 2027-01-01）:
    //  * 今月見送りにした行動は、聞き直さない.
    //  * 「今月の必須」が空（残りは「任意・繰越」と見送りだけ）なら聞かない。
    //    見送る内容は、月を進めるボタンの上の「未決定（…）は今月見送り」で
    //    先に出ている.
    final dismissed = _dismissedThisMonth;
    final recommended = _monthGuardItems
        .where(
          (item) =>
              item.level == PublicDemoMonthGuardLevel.recommended &&
              !dismissed.contains('month-task:${item.id}'),
        )
        .toList();
    // 継続の確認は、見送りにしていても、残したまま6月を締めると参画が終わる
    // ので確かめる.
    final losesAssignment = recommended.any(
      (item) =>
          item.id.startsWith(
            '${HomeRecommendedActionKind.assignmentConfirmNextOrder.name}:',
          ) ||
          item.id.startsWith(
            '${HomeRecommendedActionKind.assignmentAcceptNextOrder.name}:',
          ),
    );
    if (recommended.isEmpty ||
        (_agendaPlan.required.isEmpty &&
            !(s.month == 6 && losesAssignment))) {
      return true;
    }
    final proceed = await showPublicDemoMonthGuardSheet(context, recommended);
    if (!mounted) return false;
    return proceed;
  }

  Future<void> july() async {
    if (await _stoppedByForcedDecision()) return;
    // Month Guard enforcement lives here, above `closeJuly` — the aggregate
    // entry point itself stays ungated (Issue #119 PR1).
    //
    // Issue #119 PLAYTHROUGH-BLOCKER-1 deliberately does NOT add the new
    // `recommended`-level confirmation here: July already has its own
    // required decision gate above, and July's canonical CTA closing into
    // August on a single, unconditional tap (once that decision is made)
    // is an existing, heavily-pinned contract across this suite (#118's
    // single-CTA guarantee, #133's "none" route, and every trajectory
    // helper that closes July as one atomic step). The gap this issue
    // names ("7月以外でも…警告なしで月末処理できる") is `closeOrdinaryMonth`
    // below, which had no Month Guard check of any kind before this change
    // — that is where the new `recommended` confirmation lives.
    if (_summerBonusDecisionRequired) {
      await decideSummerBonus();
      // 査定を決めたら、同じ押下で月末へ進む（2027-01-02）.
      if (!mounted || _summerBonusDecisionRequired) return;
    }
    final closedMonth = s.month;
    _commitAggregate(_game.closeJuly(monthlyExpenses: _julyMonthlyExpenses));
    await _maybeShowMonthlyReport(closedMonth);
    _resetMonthScroll();
  }

  int get _ordinaryMonthlyExpenses => _game.monthEndExpenses;

  /// Closes any ordinary month from August through March (12MONTH-3). It
  /// mirrors [june]/[july]'s shape (grow, then close) but delegates to the
  /// common `PublicDemoAggregate.closeOrdinaryMonth` entry point instead of
  /// a dedicated per-month handler, since September onward has no
  /// month-specific event the way July's bonus does.
  ///
  /// Issue #119 PLAYTHROUGH-BLOCKER-1: unlike July, August-March never had
  /// any Month Guard check at all before this — this is the extension that
  /// closes that gap, at the `recommended` level only (there is no required
  /// rule outside July).
  Future<void> closeOrdinaryMonth() async {
    if (await _stoppedByForcedDecision()) return;
    // 賞与の査定（Owner決定 2026-12-21）: 12月（と2年目以降の7月）も、決めるまで
    // 月を締められない.
    if (_summerBonusDecisionRequired) {
      await decideSummerBonus();
      if (!mounted || _summerBonusDecisionRequired) return;
    }
    if (!await _confirmMonthCloseIfRecommendedOutstanding()) return;
    final closedMonth = s.month;
    _commitAggregate(
      _game.closeOrdinaryMonth(monthlyExpenses: _ordinaryMonthlyExpenses),
    );
    await _maybeShowMonthlyReport(closedMonth);
    _resetMonthScroll();
  }

  String julyResult(PublicDemoAssignment a) {
    if (a.nextOrderStatus == PublicDemoNextOrderStatus.accepted) {
      return '現案件を継続';
    }
    if (a.replacementStage == PublicDemoReplacementStage.ordered) {
      return '新案件へ切替';
    }
    return '待機（営業が必要）';
  }

  /// SES SALES Visual Complete: the badge color for [julyResult]'s own
  /// verbatim string — a staffed outcome (継続/切替) reads positive; the
  /// truthful "not yet staffed" outcome reads caution (never negative — it
  /// is not a failure, just a still-open action on 社員/営業).
  PublicDemoSalesStatusTone _julyResultTone(PublicDemoAssignment a) =>
      a.nextOrderStatus == PublicDemoNextOrderStatus.accepted ||
          a.replacementStage == PublicDemoReplacementStage.ordered
      ? PublicDemoSalesStatusTone.positive
      : PublicDemoSalesStatusTone.caution;
}
