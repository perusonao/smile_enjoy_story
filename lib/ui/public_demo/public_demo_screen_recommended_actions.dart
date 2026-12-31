part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: おすすめ行動の候補。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SRecommendedActions on _S {
  // =====================================================================
  // HOME-RUNTIME-2C — Recommended Action: eligibility emission
  // =====================================================================
  //
  // This screen is the eligibility authority, and this is the only place
  // that decides *which* actions are recommendable. HOME ranks and renders
  // what it is given; it never asks a question of its own.
  //
  // The rule every emit site below follows, without exception:
  //
  //   A candidate is emitted only under the exact same condition — a
  //   month `if`, an authority predicate, or both together — as the
  //   production button it triggers.
  //
  // That is not a stylistic preference — it is the whole correctness
  // argument. Most action availability in Public Demo is a predicate
  // *inside a month-gated UI branch*, so a recommendation engine that
  // consulted only the domain predicate would offer the player a button
  // that does not exist in the month's own UI. CORE-GAMEPLAY Phase 4.5's
  // merge-blocker fix retired the standing example of this trap —
  // `canUseRecruitmentMediaInMonth(month)` used to be satisfied across
  // months 4-8 while the 求人媒体 card rendered only in month 5 — by
  // widening the card's own render condition to `_recruitmentMediaCardVisible`
  // (see `_salesNextActionCards` and that getter's own doc), a UI-owned
  // May-August window: a deliberate narrowing of the domain's wider 4-8
  // window, not a re-derivation of it — April is excluded on purpose to
  // keep HOME's existing April layout budget untouched (out of scope for
  // this fix), not because the domain forbids recruiting there.
  // `_addRecruitmentMediaCandidate`'s own emit gate,
  // `_recruitmentMediaCandidateEligible`, is a strict subset of
  // `_recruitmentMediaCardVisible` (visible AND not yet used this month),
  // so wherever the candidate is legal the card is always already
  // rendered *and* enabled — a recommendation can never outrun its own
  // button — while the reverse (card visible, candidate absent because
  // already used) is exactly "nothing disabled is ever emitted" below, not
  // a gap in this invariant. A single shared predicate cannot express both
  // "should the card exist" and "should the CTA be recommended" at once:
  // collapsing them back to one (as this fix originally did) is what
  // regressed the card from a visible-but-disabled "今月は利用済み" state
  // to disappearing outright the instant it was used.
  //
  // Consequences worth stating explicitly:
  //
  //  * Nothing here re-implements a game rule. Every predicate below is
  //    read verbatim off the authority (`s`, `workflow`, the same getters
  //    the buttons already use); none is recombined into a new one.
  //  * Nothing disabled is ever emitted. Where a button has an enablement
  //    condition (`salesRemaining > 0`, affordability, interview score),
  //    the candidate carries that same condition, so the CTA is never a
  //    dead affordance.
  //  * Every domain guard still runs anyway. `invoke` enters
  //    `PublicDemoAggregate` through the same command, so the UI check
  //    below is a second line of defence, never the only one.
  //  * The month close is deliberately never a candidate: MONTH END CTA
  //    PLAN keeps it at the bottom of the scroll, and it belongs to
  //    HOME-RUNTIME-2D.

  /// The recommended-action slot for this build.
  ///
  /// A getter, never a [State] field, for exactly the reason
  /// [_homeDashboardData] is one: it is evaluated while [build] runs, so it
  /// always describes the state of *that* build and can never go stale.
  /// Presentation ranking is not persisted and not authoritative (SAVE
  /// AUTHORITY) — nothing here is written back to [_game].
  HomeRecommendedActionSlot get _recommendedActionSlot {
    // TERMINAL PLAN: bankruptcy, the March cash-shortage failure and fiscal
    // completion all mean the same thing for this slot — there is no next
    // action. `isCloseBlocked` is the authority's own name for exactly that
    // set, so the check reads it rather than restating its three cases.
    //
    // This decision is made here, by the owner that can see
    // `financialStatus` and `fiscalYearCompleted`, and only its *outcome*
    // crosses into HOME. The projection still carries no financial verdict,
    // so HOME remains structurally unable to render one.
    if (s.isCloseBlocked) return const HomeRecommendedActionSuppressed();

    final selected = selectHomeRecommendedAction(_recommendedActionCandidates);
    return selected == null
        ? const HomeRecommendedActionNone()
        : HomeRecommendedActionAvailable(selected);
  }

  /// Every action that is legal *and* on screen right now, in the order
  /// [build] renders it. Ordering matters only as the selector's tie-break
  /// (`workflow.engineers` / `.applicants` / `.assignments` order, per the
  /// design); which one wins is decided by presentation priority.
  List<HomeRecommendedActionCandidate> get _recommendedActionCandidates {
    final candidates = <HomeRecommendedActionCandidate>[];

    void add(
      HomeRecommendedActionKind kind,
      VoidCallback invoke, {
      String? subjectName,
      String? targetId,
    }) {
      candidates.add(
        HomeRecommendedActionCandidate(
          action: HomeRecommendedAction(
            kind: kind,
            subjectName: subjectName,
            targetId: targetId,
          ),
          invoke: invoke,
        ),
      );
    }

    // ---- P0: the shortage card, which build() renders above HOME in
    // every month while this status holds. FINANCE AUTHORITY is untouched:
    // this reads the authoritative status to decide what to show the
    // player. PLAYTEST-BLOCKER-1A: the CTA now opens a dialog that
    // produces visible feedback regardless of scroll position — the former
    // scroll-to-zero was inert when the player was already at the top.
    if (s.financialStatus == PublicDemoFinancialStatus.cashShortage) {
      add(
        HomeRecommendedActionKind.cashShortageResponse,
        () => unawaited(_runRescueEvent()),
      );
    }

    // ---- month 4: `for (...) ec(i)` ----------------------------------
    if (s.month == 4) {
      for (final e in workflow.engineers) {
        _addEngineerStageCandidate(add, e);
      }
    }

    // ---- recruitment media: CORE-GAMEPLAY Phase 4.5 — mirrors
    // `_salesNextActionCards`'s own (no longer month-fixed) render
    // condition, `s.canUseRecruitmentMediaInMonth(s.month)`, the same
    // authority `_addRecruitmentMediaCandidate` itself already reads. Not
    // wrapped in a month `if` here for the same reason the render site no
    // longer is: the domain's real recruiting window is months 4-8, not a
    // single fixed month, and a candidate gated to less than its own
    // button's real availability would under-recommend, not over-recommend.
    _addRecruitmentMediaCandidate(add);

    // ---- applicant funnel: mirrors `_salesApplicantProgressCards`'s own
    // render condition (whenever there is an applicant to act on) — not
    // fixed to May, so a candidate recruited in a later month (June-August,
    // via the same widened recruitment window) is still recommendable.
    //
    // Issue #241: also mirrors that same section's `!a.hasJoined` filter —
    // an already-joined applicant's own pre-entry-pipeline domain
    // transitions now no-op (see `PublicDemoWorkflowState`'s own doc), but
    // without this filter HOME could still surface a stale recommended
    // action (e.g. "入社前スキルシートを確認") pointing at an already-employed
    // person the Sales tab's own funnel no longer shows at all.
    for (final a in workflow.applicants.where((a) => !a.hasJoined)) {
      _addApplicantStageCandidate(add, a);
    }

    // ---- month 6: condition cards, then the assignment cards — unchanged.
    if (s.month == 6) {
      for (final a in _joinedEmployees) {
        _addRaiseCandidate(add, a);
      }
    }

    // ---- months 5-6: Issue #243 FIRST-FUN-YEAR P1 (Fresh Audit Finding
    // 1) — mirrors `_employeeNextActionsSection`'s own widened `ec(i)`
    // render-site loop exactly (same month window, same filter): any
    // engineer not yet `ordered` and not currently assigned, not just a
    // later-joined hire. Kept in the same emission position this single
    // engineer-stage loop already held at month 6 (between the raise
    // candidates above and the assignment candidates below) so tie-break
    // order among same-priority candidates is unchanged for June.
    if (s.month == 5 || s.month == 6) {
      for (final e in workflow.engineers) {
        if (e.stage == PublicDemoSalesStage.ordered) continue;
        if (workflow.assignments.any((x) => x.engineerId == e.id)) continue;
        _addEngineerStageCandidate(add, e);
      }
    }

    if (s.month == 6) {
      for (final a in workflow.assignments) {
        _addAssignmentCandidate(add, a);
      }
    }

    // ---- month 7: the summer-bonus decision --------------------------
    //
    if (PublicDemoBonus.isBonusMonth(s.month)) {
      // The bonus button is rendered (and enabled) all month and doubles
      // as a re-assessment once decided. Only the *undecided* case is
      // recommendable — re-deciding is not the next thing to do.
      if (!s.bonusDecisionConfirmed) {
        add(
          HomeRecommendedActionKind.summerBonusDecision,
          () => unawaited(decideSummerBonus()),
        );
      }
    }

    // ---- month >= 7: the standalone condition cards ------------------
    if (s.month >= 7) {
      for (final a in _joinedEmployees) {
        _addRaiseCandidate(add, a);
      }
    }

    // ---- months 7-14: every economically-waiting engineer's sales-flow
    // card (RECOVERY-LOOP-1's own window), verbatim the same filter the
    // `ec(i, showTrainingCard: false)` render site further down uses
    // (Issue #119 PLAYTHROUGH-BLOCKER-2). Before this, nothing in this
    // window — including the `案件へ復帰` Recovery button once an engineer
    // reaches `ordered` — was ever visible to the recommended-action
    // authority at all, regardless of cash shortage.
    if (s.month >= 7 && s.month < s.runEndMonth) {
      for (final e in workflow.engineers) {
        if (workflow.assignedEngineerIds(month: s.month).contains(e.id)) {
          continue;
        }
        _addEngineerStageCandidate(add, e);
      }
    }

    // ---- months 8-14: founder follow-up (Issue #167
    // FIRST-FUN-YEAR-LATE-GAME-1 Phase 1) — the same
    // `founderFollowUpCard(e)` render site further down in
    // `_buildEmployeesTab` uses this exact eligibility check and binds the
    // exact same handler.
    if (s.month >= publicDemoFounderFollowUpWindowStart &&
        s.month <= publicDemoFounderFollowUpWindowEnd) {
      for (final e in workflow.engineers) {
        _addFounderFollowUpCandidate(add, e);
      }
    }

    return candidates;
  }

  /// Mirrors `founderFollowUpCard`'s button. `PublicDemoFounderFollowUp
  /// .isEligible` is the same authority the card itself re-checks before
  /// rendering.
  void _addFounderFollowUpCandidate(
    _AddCandidate add,
    PublicDemoEngineerSales e,
  ) {
    if (!PublicDemoFounderFollowUp.isEligible(
      engineer: e,
      month: s.month,
      assignedEngineerIds: workflow.assignedEngineerIds(month: s.month),
    )) {
      return;
    }
    add(
      HomeRecommendedActionKind.founderFollowUp,
      () => unawaited(founderFollowUp(e)),
      subjectName: e.name,
      targetId: e.id,
    );
  }

  /// The joined employees `employeeConditionCard` is rendered for — the
  /// same `where` clause, read once so months 6 and 7+ cannot drift.
  Iterable<PublicDemoApplicant> get _joinedEmployees => workflow.applicants
      .where((a) => s.joinedApplicantIds.contains(a.id) && a.hasJoined);

  /// Mirrors `ec(i)`'s stage buttons, branch for branch. The two `Ready`
  /// stages emit nothing when `readyForFieldSales` is false, exactly as the
  /// card renders no button there.
  void _addEngineerStageCandidate(
    _AddCandidate add,
    PublicDemoEngineerSales e,
  ) {
    void emit(HomeRecommendedActionKind kind, VoidCallback invoke) =>
        add(kind, invoke, subjectName: e.name, targetId: e.id);

    // 参画決定済みの人には、営業（スキルシート確認・営業開始・案件紹介・
    // 再営業）を勧めない.
    if (_game.isNextPlacementCommitted(e.id) &&
        e.stage != PublicDemoSalesStage.ordered) {
      return;
    }

    switch (e.stage) {
      case PublicDemoSalesStage.waiting:
        if (readyForFieldSales(e.id) && !_game.isInHouseDeveloper(e.id)) {
          emit(
            HomeRecommendedActionKind.employeeSkillSheetReview,
            () => unawaited(_openSkillSheetReview(e)),
          );
        }
      case PublicDemoSalesStage.skillSheet:
        if (readyForFieldSales(e.id)) {
          emit(
            HomeRecommendedActionKind.employeeBeginSelling,
            () => _beginSelling(e.id),
          );
        }
      case PublicDemoSalesStage.selling:
        if (PublicDemoSalesDecisions.bestProjectFor(_game, e.id) == null) {
          return;
        }
        emit(
          HomeRecommendedActionKind.employeeIntroduceProject,
          () => _introduceProject(e.id),
        );
      case PublicDemoSalesStage.introduced:
        // `上位会社面談` is the one engineer button with an enablement
        // condition; an exhausted sales slot means no candidate, not a
        // disabled CTA.
        if (s.salesRemaining > 0) {
          emit(
            HomeRecommendedActionKind.employeePartnerInterview,
            () => unawaited(
              _startPartnerInterview(
                workflow.engineers.indexWhere((x) => x.id == e.id),
              ),
            ),
          );
        }
      case PublicDemoSalesStage.partnerInterviewPassed:
        emit(
          HomeRecommendedActionKind.employeeClientInterview,
          () => unawaited(
            _startClientInterview(
              workflow.engineers.indexWhere((x) => x.id == e.id),
            ),
          ),
        );
      case PublicDemoSalesStage.clientInterviewPassed:
        emit(
          HomeRecommendedActionKind.employeeAcceptOrder,
          () => unawaited(_recordEngineerOrder(e)),
        );
      case PublicDemoSalesStage.partnerInterviewFailed:
      case PublicDemoSalesStage.clientInterviewFailed:
        // Owner実プレイ指摘 2026-12-19: 参画が決まった人には再営業を案内しない.
        if (!_game.canResumeSelling(e.id)) return;
        // Owner実プレイ指摘 2026-12-20: 出せる案件が1件もない月は、再営業を
        // 案内しない（押しても提案先がない）.
        if (PublicDemoSalesDecisions.bestProjectFor(_game, e.id) == null) {
          return;
        }
        emit(
          HomeRecommendedActionKind.employeeResumeSelling,
          () => _beginSelling(e.id),
        );
      case PublicDemoSalesStage.ordered:
        // Issue #119 PLAYTHROUGH-BLOCKER-2: the same `案件へ復帰` button
        // `ec()` renders (WORKFLOW months 7-14) once
        // `PublicDemoRecoveryEligibility.isEligible` holds — the exact
        // authority the button itself already re-checks before acting.
        // Calling it here for month 4/6 emissions too is safe: it always
        // returns false outside its own month window
        // (`PublicDemoRecoveryEligibility.isMonthEligible`), matching the
        // fact that no such button is rendered there either.
        if (PublicDemoRecoveryEligibility.isEligible(
          state: s,
          workflow: workflow,
          engineerId: e.id,
        )) {
          emit(
            HomeRecommendedActionKind.recoveryAssignment,
            () => _recoverAssignment(e.id),
          );
        }
    }
  }

  /// Mirrors `ac(i)`'s stage buttons, branch for branch.
  void _addApplicantStageCandidate(_AddCandidate add, PublicDemoApplicant a) {
    void emit(HomeRecommendedActionKind kind, VoidCallback invoke) =>
        add(kind, invoke, subjectName: a.name, targetId: a.id);

    final index = workflow.applicants.indexWhere((x) => x.id == a.id);

    switch (a.stage) {
      case PublicDemoApplicantStage.applied:
        emit(
          HomeRecommendedActionKind.applicantReviewResume,
          () => unawaited(_reviewResumeAndOpenSkillSheet(a)),
        );
      case PublicDemoApplicantStage.resumeReviewed:
        if (s.salesRemaining > 0) {
          emit(
            HomeRecommendedActionKind.applicantInterview,
            () => recruit(index),
          );
        }
      case PublicDemoApplicantStage.interviewed:
        // 採用面談ミニゲーム（2026-12-18）: 聞き方の記録がある人の面談と採否は
        // 判断待ちのミニゲームで進める（従来の面談ダイアログは使わない）.
        if (_game.hasHiringInterview(a.id)) break;
        if (_interviewDecidedHired(a.id)) {
          if ((_finalInterviewEvaluation(a) ?? 0) >= 60) {
            emit(
              HomeRecommendedActionKind.applicantSalaryOffer,
              () => unawaited(offer(index)),
            );
          }
        } else {
          emit(
            HomeRecommendedActionKind.applicantContinueInterview,
            () => unawaited(_openInterview(a.id)),
          );
        }
      case PublicDemoApplicantStage.offerAccepted:
        // The card renders a button only for the pre-join sales path; the
        // other branch is the read-only `入社後、研修で育成します` line.
        if (a.canEnterPreJoinSales) _emitPreEntryProposal(emit, a);
      case PublicDemoApplicantStage.preEntrySkillSheet:
      case PublicDemoApplicantStage.preEntrySelling:
      case PublicDemoApplicantStage.preEntryIntroduced:
      case PublicDemoApplicantStage.preEntryPartnerPassed:
      case PublicDemoApplicantStage.preEntryClientPassed:
        _emitPreEntryProposal(emit, a);
      case PublicDemoApplicantStage.rejected:
      case PublicDemoApplicantStage.offerDeclined:
      case PublicDemoApplicantStage.preEntryPartnerFailed:
      case PublicDemoApplicantStage.preEntryClientFailed:
      case PublicDemoApplicantStage.juneOrdered:
        // No button on the card at these stages, so no candidate.
        break;
    }
  }

  /// 入社前の提案（2026-12-25）: 入社前スキルシート〜営業〜案件紹介〜上位会社
  /// 面談〜客先面談〜受注は、段階ごとにボタンのラベルだけが変わり、最後の1押しで
  /// 確認なしに面談を実行していた。判断シート（行動を1回使う確認つき）1画面に
  /// まとめ、ミッションの入口は1つだけにする。今月「見送る」を選んだ人・行動が
  /// 残っていない人は、判断待ちに出ないので、ミッションにも出さない.
  void _emitPreEntryProposal(
    void Function(HomeRecommendedActionKind, VoidCallback) emit,
    PublicDemoApplicant a,
  ) {
    final decision = PublicDemoDecisions.of(
      _game,
      dismissed: _dismissedThisMonth,
    ).where((d) => d.id == 'preentry-${a.id}').firstOrNull;
    if (decision == null) return;
    emit(
      HomeRecommendedActionKind.applicantPreEntryProposal,
      () => unawaited(_openDecision(decision)),
    );
  }

  /// Mirrors `assignmentCard(i)`, branch for branch — including the fact
  /// that the whole replacement chain only exists under `notOffered`.
  void _addAssignmentCandidate(_AddCandidate add, PublicDemoAssignment a) {
    final index = workflow.assignments.indexWhere(
      (x) => x.engineerId == a.engineerId,
    );
    void emit(HomeRecommendedActionKind kind, VoidCallback invoke) =>
        add(kind, invoke, subjectName: a.engineerName, targetId: a.engineerId);

    switch (a.nextOrderStatus) {
      case PublicDemoNextOrderStatus.undecided:
        emit(
          HomeRecommendedActionKind.assignmentConfirmNextOrder,
          () => decideOrder(index),
        );
      case PublicDemoNextOrderStatus.offered:
        emit(
          HomeRecommendedActionKind.assignmentAcceptNextOrder,
          () => acceptOrder(index),
        );
      case PublicDemoNextOrderStatus.accepted:
        // `7月：現案件継続予定` — nothing left to do for this engineer.
        break;
      case PublicDemoNextOrderStatus.notOffered:
        switch (a.replacementStage) {
          case PublicDemoReplacementStage.none:
            emit(
              HomeRecommendedActionKind.assignmentBeginReplacementSelling,
              () => ars(index, PublicDemoReplacementStage.selling),
            );
          case PublicDemoReplacementStage.selling:
            emit(
              HomeRecommendedActionKind.assignmentIntroduceReplacementProject,
              () => ars(index, PublicDemoReplacementStage.introduced),
            );
          case PublicDemoReplacementStage.introduced:
            if (s.salesRemaining > 0) {
              emit(
                HomeRecommendedActionKind.assignmentReplacementPartnerInterview,
                () => replacementPartner(index),
              );
            }
          case PublicDemoReplacementStage.partnerPassed:
            emit(
              HomeRecommendedActionKind.assignmentReplacementClientInterview,
              () => replacementClient(index),
            );
          case PublicDemoReplacementStage.partnerFailed:
          case PublicDemoReplacementStage.clientFailed:
            emit(
              HomeRecommendedActionKind.assignmentResumeReplacementSelling,
              () => ars(index, PublicDemoReplacementStage.selling),
            );
          case PublicDemoReplacementStage.clientPassed:
            emit(
              HomeRecommendedActionKind.assignmentAcceptReplacementOrder,
              () => ars(index, PublicDemoReplacementStage.ordered),
            );
          case PublicDemoReplacementStage.ordered:
            // `7月：新案件参画予定` — nothing left to do.
            break;
        }
    }
  }

  /// Mirrors `employeeConditionCard`'s raise button. `isCloseBlocked` is
  /// already excluded upstream; `canRequestRaiseIn` stays the authority.
  void _addRaiseCandidate(_AddCandidate add, PublicDemoApplicant a) {
    if (!_game.canRequestRaise(a)) return;
    add(
      HomeRecommendedActionKind.raiseRequest,
      () =>
          unawaited(raise(workflow.applicants.indexWhere((x) => x.id == a.id))),
      subjectName: a.name,
      targetId: a.id,
    );
  }

  /// Whether the Sales tab's 求人媒体 card is visible this month at all.
  ///
  /// PR #210 merge-blocker follow-up: [PublicDemoState
  /// .isRecruitmentMediaWindowMonth] is the domain's real recruiting window
  /// (April-August, [PublicDemoState._normalizedRecruitmentMediaMonth]) —
  /// but this UI deliberately narrows it to May-August, not April. The
  /// merge blocker's own ask was "do not keep the entry point artificially
  /// limited to May if domain authority allows *later* recruitment" — a
  /// forward extension past the original one-shot May card, not a backward
  /// one into April. April already has its own truthful "no card yet"
  /// state (`_salesTabEmptyState`) and, more importantly, HOME's own
  /// One-Screen Final Fit layout budget for the initial April view was
  /// authored and verified against April never having a Recommended Action
  /// card at all; the top-level merge-blocker instructions explicitly rule
  /// out HOME layout changes in this fix, so this bound is what keeps that
  /// budget untouched rather than widening into a change nobody asked for.
  /// Domain authority itself is unchanged (`recruit()` still succeeds in
  /// April, exactly as it always could) — only this UI's own entry point
  /// stays narrower than the domain would allow, the same already-accepted
  /// shape [PublicDemoState._normalizedRecruitmentMediaMonth]'s own doc
  /// describes for the domain's 8-15 side of this same window.
  bool get _recruitmentMediaCardVisible =>
      s.month >= 5 &&
      s.isRecruitmentMediaWindowMonth(s.month) &&
      // 再設計 第2段階: recruiting now runs April-February, so a company that
      // has gone bankrupt in autumn must stop being offered the card.
      !s.isCloseBlocked;

  /// Whether recruitment media is both visible ([_recruitmentMediaCardVisible])
  /// and this month's single use is still unspent
  /// ([PublicDemoState.canUseRecruitmentMediaInMonth]) — the HOME
  /// Recommended Action candidate's own eligibility, since a candidate must
  /// never point at a hidden or disabled button (see this file's own
  /// "Nothing disabled is ever recommended" rule).
  bool get _recruitmentMediaCandidateEligible =>
      _recruitmentMediaCardVisible && s.canUseRecruitmentMediaInMonth(s.month);

  /// Mirrors `_RecruitmentMediaCard`'s enablement via
  /// [_recruitmentMediaCandidateEligible] — the card is rendered for every
  /// month [_recruitmentMediaCardVisible] allows, but its own button is
  /// disabled once that month's single use is spent, so only the usable
  /// case is a candidate.
  ///
  /// PR #210 merge-blocker follow-up: called unconditionally (not from a
  /// month-5 branch) — see the call site's own doc — since the card itself
  /// is no longer fixed to May alone either.
  void _addRecruitmentMediaCandidate(_AddCandidate add) {
    if (!_recruitmentMediaCandidateEligible) return;
    add(
      HomeRecommendedActionKind.recruitmentMedia,
      () => unawaited(_openRecruitmentMedia()),
    );
  }
}
