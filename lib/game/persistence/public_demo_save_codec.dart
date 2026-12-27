import 'dart:convert';

import '../engine/client_interview_engine.dart';
import '../models/client_interview.dart';
import '../public_demo/public_demo_founding_loan.dart';
import '../public_demo/public_demo_random_event.dart';
import '../public_demo/public_demo_aggregate.dart';
import '../public_demo/public_demo_state.dart';
import '../public_demo/public_demo_engineer_runtime.dart';
import '../public_demo/public_demo_matching_fit.dart';
import '../public_demo/public_demo_rng.dart';

/// Versioned, self-contained persistence envelope for Public Demo 0.1.
///
/// This deliberately has no dependency on normal [GameState] persistence.
/// A payload is restored exactly as saved or rejected as a whole; decoding
/// never invokes gameplay reconciliation. The sole exception
/// (SEEDED-RNG-REUSE-1) is `aggregate.state.runSeed`: a save from before
/// that field existed gets one derived deterministically from its own
/// content — see [fromJson]'s own doc — every other field is still
/// required to match exactly or the whole save is rejected.
class PublicDemoSaveCodec {
  static const schemaVersion = 1;
  static const _experience = 'public-demo-01';

  const PublicDemoSaveCodec();

  String encode(PublicDemoAggregate aggregate) => jsonEncode(toJson(aggregate));

  Map<String, dynamic> toJson(PublicDemoAggregate aggregate) => {
    'schemaVersion': schemaVersion,
    'experience': _experience,
    'aggregate': aggregate.toJson(),
  };

  /// Returns null for corrupt, foreign, incomplete, or incompatible saves.
  /// The caller can safely fall back to a new Public Demo session.
  PublicDemoAggregate? decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return fromJson(decoded.cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  PublicDemoAggregate? fromJson(Map<String, dynamic> json) {
    try {
      if (json.keys.toSet().length != 3 ||
          !json.keys.toSet().containsAll(const {
            'schemaVersion',
            'experience',
            'aggregate',
          }) ||
          json['schemaVersion'] != schemaVersion ||
          json['experience'] != _experience ||
          json['aggregate'] is! Map ||
          !_hasConsistentAuthorityFacts(json)) {
        return null;
      }
      final aggregate = PublicDemoAggregate.fromJson(
        (json['aggregate'] as Map).cast<String, dynamic>(),
      );

      // Codex P2 fix (PR #214) "Validate restored accumulated interview
      // evaluation": [ClientInterviewSession.fromJson] casts
      // `accumulatedEvaluation`'s five integers verbatim — a shape-valid
      // save can carry ANY values there, and the strict round-trip
      // comparison below only ever detects a value that decoding itself
      // would normalize away, which this is not (any int round-trips
      // byte-identical). [ClientInterviewEngine.finalRate] then trusts
      // `session.accumulatedEvaluation.total.clamp(-15, 15)` as a genuine
      // player-choice-derived adjustment to the pass/fail rate — a
      // corrupted save could shift that by the full ±15 range without
      // touching anything else this method already checks. Reusing
      // [ClientInterviewEngine.evaluate] itself (never a second formula) to
      // replay every recorded follow-up from the session's own
      // authoritative `questions`/`employeeAnswers`/`playerFollowUps` closes
      // this: a stored total that disagrees with what those facts actually
      // produce did not come from any real [PublicDemoProjectInterview
      // .chooseFollowUp] call.
      if (!_hasConsistentProjectInterviewEvaluations(aggregate)) {
        return null;
      }

      // PublicDemoState's legacy decoder intentionally supplies defaults for
      // old normal-game data.  A Public Demo envelope must be stricter: this
      // round-trip comparison rejects missing fields, unknown enums, and any
      // payload that would otherwise be normalized during restoration —
      // EXCEPT for `runSeed` (SEEDED-RNG-REUSE-1): a save persisted before
      // that field existed must go on being playable rather than being
      // discarded as a whole new game, so a missing/invalid `runSeed` is
      // spliced into the comparison baseline using the exact deterministic
      // fallback `PublicDemoState.fromJson` already derived for it — every
      // other field is still required to match exactly, unchanged from
      // before this field existed.
      // Codex P1 fix (PR #212): CORE-GAMEPLAY Phase 5 added two more
      // additive, fallback-defaulted fields — [PublicDemoWorkflowState
      // .matchingProposals] and [PublicDemoEngineerRuntime
      // .totalItExperienceMonths] — exactly like `runSeed`
      // (SEEDED-RNG-REUSE-1) before them: a save written before either
      // field existed decodes fine (their own `fromJson` supplies a
      // backward-compatible default), but without splicing that resolved
      // default into [baseline] here too, the strict round-trip below would
      // find the re-encoded aggregate now carrying a key the original
      // payload never had, fail the comparison, and reject the ENTIRE
      // legacy save — silently discarding real player progress. Both
      // splices are no-ops (return their input unchanged) once a save
      // genuinely already has these keys.
      //
      // PR #214 main-integration fix: the exact same class of gap was found
      // to still apply, unfixed, to TWO more additive
      // [PublicDemoWorkflowState] fields — [interviewSessions] (CORE-
      // GAMEPLAY Phase 3, present since before Phase 5's own Codex P1 fix
      // above but never itself spliced here) and [projectInterviewSessions]
      // (CORE-GAMEPLAY Phase 6). Both were verified, before this fix, to
      // make `fromJson` reject an otherwise-valid save missing either key
      // outright (a legacy save predating Phase 3, or any save predating
      // Phase 6) — exactly the same "reject the ENTIRE legacy save" failure
      // mode this comment already documents for `matchingProposals`/
      // `totalItExperienceMonths`. Spliced the same way, for the same
      // reason.
      //
      // Codex P1-2 fix (PR #214): the same gap again, for a THIRD kind —
      // not a whole additive top-level field this time, but a new,
      // always-emitted key (`interviewRecordProjectId`) inside each
      // `workflow.engineers` entry. Every save written before this fix has
      // no such key on any engineer entry at all (`null` for one every
      // engineer already had — see [_withMigratedInterviewRecordProjectId]'s
      // own doc), so it is spliced in the same per-entry way
      // [_withMigratedEngineerRuntimeExperience] already splices
      // `totalItExperienceMonths`.
      var baseline = _withMigratedRunSeed(json, aggregate.state.runSeed);
      baseline = _withMigratedMatchingProposals(
        baseline,
        aggregate.workflow.matchingProposals
            .map((proposal) => proposal.toJson())
            .toList(),
      );
      baseline = _withMigratedEngineerRuntimeExperience(
        baseline,
        aggregate.state.engineerRuntimes,
      );
      baseline = _withMigratedInterviewSessions(
        baseline,
        aggregate.workflow.interviewSessions
            .map((session) => session.toJson())
            .toList(),
      );
      baseline = _withMigratedProjectInterviewSessions(
        baseline,
        aggregate.workflow.projectInterviewSessions
            .map((session) => session.toJson())
            .toList(),
      );
      baseline = _withMigratedInterviewRecordProjectId(baseline);
      // Issue #245 Finding #4, Phase 1b (Production Cutover): unlike every
      // other splice in this method, this one is UNCONDITIONAL — see
      // [_withMigratedOfferCandidates]'s own doc for why. [offerCandidates]
      // is now reconciled against legacy authority on every load (
      // [PublicDemoWorkflowState._reconcileOfferCandidates]), a real,
      // repeatable content change this strict byte-exact round-trip
      // comparison must not reject as "corruption" — the actual integrity
      // gate for this field is [_hasConsistentAuthorityFacts] (raw-level,
      // below) plus [PublicDemoAggregate._validateForPersistence]
      // (post-decode), not this comparison.
      baseline = _withMigratedOfferCandidates(
        baseline,
        aggregate.workflow.offerCandidates
            .map((candidate) => candidate.toJson())
            .toList(),
      );
      // CORE-GAMEPLAY Phase 7A: the same additive-new-key-inside-each-entry
      // gap as `interviewRecordProjectId` above, this time for
      // `workflow.assignments[*].projectId` (see [PublicDemoAssignment
      // .projectId]'s own doc) — every save written before this field
      // existed has no such key on any assignment entry at all.
      baseline = _withMigratedAssignmentProjectId(baseline);
      // CORE-GAMEPLAY Phase 7B: the same additive-new-key-inside-each-entry
      // gap as `projectId` above, this time for
      // `workflow.assignments[*].monthsCredited` (see [PublicDemoAssignment
      // .monthsCredited]'s own doc) — every save written before this field
      // existed has no such key on any assignment entry at all, and
      // [_withMigratedEngineerRuntimeExperience] above already splices
      // `careerHistory` the same way for `state.engineerRuntimes[*]`.
      baseline = _withMigratedAssignmentMonthsCredited(baseline);
      // AI Replay Audit #3 P1-1 backward-compatibility fix: the same
      // additive-new-key-inside-each-entry gap as `interviewRecordProjectId`/
      // `projectId`/`monthsCredited` above, this time for
      // `workflow.applicants[*].qaEvaluationApplies` (see
      // [PublicDemoApplicant.qaEvaluationApplies]'s own doc). Without this
      // splice, every save written before this field existed would be
      // missing the key entirely, the re-encoded aggregate would carry
      // `qaEvaluationApplies: false` the original never had, this strict
      // round-trip comparison would fail, and [fromJson] would reject the
      // ENTIRE save as corrupt -- silently discarding every existing
      // player's progress the instant this PR ships, which is a strictly
      // worse outcome than the eligibility bug this field exists to fix in
      // the first place.
      baseline = _withMigratedApplicantQaEvaluationApplies(baseline);
      // 再設計 第1段階: the same additive-new-key-inside-each-entry gap,
      // for `workflow.assignments[*].priceTier`/`monthlyRate`. A save
      // written before contracts carried a price decodes every assignment
      // unpriced (`null`), exactly what the re-encoded aggregate emits.
      baseline = _withMigratedAssignmentPricing(baseline);
      // Owner決定（手番の正本）: a save on the old fixed 4 sales slots a month
      // decodes onto the 3 (+2 with a sales rep) 手番 rule — see
      // [PublicDemoState.legacySalesCapacity]. The baseline takes the
      // converted values so the strict comparison below accepts it.
      baseline = _withMigratedSalesCapacity(baseline, aggregate.state);
      if (_canonicalJson(baseline) != _canonicalJson(toJson(aggregate))) {
        return null;
      }
      return aggregate;
    } catch (_) {
      return null;
    }
  }

  /// Codex P2 fix (PR #214) "Validate restored accumulated interview
  /// evaluation": recomputes each [ClientInterviewSession]'s
  /// `accumulatedEvaluation` from its own authoritative
  /// `questions`/`employeeAnswers`/`playerFollowUps` — via
  /// [ClientInterviewEngine.evaluate], the exact same call
  /// [PublicDemoProjectInterview.chooseFollowUp] itself makes, never a
  /// second formula — and rejects the save if the recomputed total
  /// disagrees with the stored one. Runs on the already-decoded
  /// [aggregate] (not raw JSON, unlike [_hasConsistentAuthorityFacts]
  /// above) because it needs real [Engineer]/[ClientInterviewSession]
  /// values, not just their JSON shape.
  ///
  /// Every index this walks (`questions[i]`/`employeeAnswers[i]` for
  /// `i < playerFollowUps.length`) is already guaranteed in-bounds by the
  /// P2-1 structural checks in [_hasConsistentAuthorityFacts] (which always
  /// runs first — see [fromJson]) — `employeeAnswers.length ==
  /// currentQuestionIndex + 1` and `playerFollowUps.length` is either
  /// `currentQuestionIndex` or, only once fully answered, `questions.length`
  /// — so `playerFollowUps.length` never exceeds `employeeAnswers.length`
  /// or `questions.length` in a save that reached this point.
  ///
  /// Codex P2 fix (PR #214) "Reject restored follow-ups that were never
  /// offered": before replaying each `playerFollowUps[i]` through
  /// [ClientInterviewEngine.evaluate], it must be one of
  /// [ClientInterviewEngine.choices] for `questions[i]` — the exact same
  /// membership check [PublicDemoProjectInterview.chooseFollowUp] itself
  /// already enforces at write time (never a new choice-validity rule
  /// invented here). `evaluate` has no such guard of its own — it accepts
  /// any [ClientInterviewFollowUp] value — so a shape-valid save that
  /// swaps a recorded follow-up for one `choices` never actually offered
  /// for that question (with `accumulatedEvaluation` doctored to match
  /// `evaluate`'s own output for the substituted value) would otherwise
  /// replay "successfully" and round-trip clean, even though live gameplay
  /// can never produce that combination.
  static bool _hasConsistentProjectInterviewEvaluations(
    PublicDemoAggregate aggregate,
  ) {
    for (final session in aggregate.workflow.projectInterviewSessions) {
      if (session.playerFollowUps.isEmpty) continue;
      final runtime = aggregate.state.runtimeForOrNull(session.employeeId);
      if (runtime == null) return false;
      final engineer = PublicDemoEngineerProjectFit.engineerFor(runtime);
      final seed = PublicDemoRng.derivedSeed(
        runSeed: aggregate.state.runSeed,
        month: session.startedWeek,
        namespace: PublicDemoRngNamespace.projectInterview,
        identifier: '${session.employeeId}:${session.projectId}',
      );
      var recomputed = const ClientInterviewEvaluation();
      for (var i = 0; i < session.playerFollowUps.length; i++) {
        final question = session.questions[i];
        final followUp = session.playerFollowUps[i];
        if (!ClientInterviewEngine.choices(question).contains(followUp)) {
          return false;
        }
        final outcome = ClientInterviewEngine.evaluate(
          engineer,
          question,
          session.employeeAnswers[i],
          followUp,
          seed,
          session.id,
        );
        recomputed = recomputed.add(
          technical: outcome.evaluation.technical,
          experience: outcome.evaluation.experience,
          communication: outcome.evaluation.communication,
          credibility: outcome.evaluation.credibility,
          clientFit: outcome.evaluation.clientFit,
        );
      }
      final stored = session.accumulatedEvaluation;
      if (recomputed.technical != stored.technical ||
          recomputed.experience != stored.experience ||
          recomputed.communication != stored.communication ||
          recomputed.credibility != stored.credibility ||
          recomputed.clientFit != stored.clientFit) {
        return false;
      }
    }
    return true;
  }

  /// Rejects combinations that are individually serializable but impossible
  /// to obtain from the authoritative Public Demo command path. Persistence
  /// must restore authority, not mint it from caller-controlled JSON fields.
  static bool _hasConsistentAuthorityFacts(Map<String, dynamic> envelope) {
    final aggregateRaw = envelope['aggregate'];
    if (aggregateRaw is! Map) return false;
    final aggregate = aggregateRaw.cast<String, dynamic>();
    final stateRaw = aggregate['state'];
    final workflowRaw = aggregate['workflow'];
    if (stateRaw is! Map || workflowRaw is! Map) return false;
    final state = stateRaw.cast<String, dynamic>();
    final workflow = workflowRaw.cast<String, dynamic>();

    final cash = state['cash'];
    final status = state['financialStatus'];
    final month = state['month'];
    final fiscalYearCompleted = state['fiscalYearCompleted'];
    final monthOpeningCash = state['monthOpeningCash'];
    final trainingSpent = state['monthTrainingSpent'];
    final recruitmentSpent = state['monthRecruitmentSpent'];
    final pendingRevenue = state['pendingRevenue'];
    if (cash is! int ||
        status is! String ||
        month is! int ||
        fiscalYearCompleted is! bool ||
        monthOpeningCash is! int ||
        trainingSpent is! int ||
        recruitmentSpent is! int ||
        pendingRevenue is! int) {
      return false;
    }

    const negativeStatuses = {
      'cashShortage',
      'bankruptcy',
      'marchCashShortageFailure',
    };
    if (cash < 0) {
      if (!negativeStatuses.contains(status)) return false;
    } else if (status != 'normal') {
      return false;
    }
    // 製品版3モード: 終わる月はモードで決まる（体験版は3月=15）.
    final runEndMonth = PublicDemoPlayMode.fromJson(state['playMode']).runEndMonth;
    if (fiscalYearCompleted && (month != runEndMonth || status != 'normal')) {
      return false;
    }
    // 再設計 第1段階: the founding loan is the one in-month cash inflow — it
    // can only be taken in May (see [PublicDemoState.takeFoundingLoan]), so
    // May's cash may sit exactly its principal above the opening balance.
    final loanTaken = state['foundingLoanTaken'] == true;
    final loanBalance = state['foundingLoanBalance'];
    if (state.containsKey('foundingLoanTaken') &&
        (!loanTaken || loanBalance is! int || loanBalance < 0)) {
      return false;
    }
    // 月末の資金ショート（2026-12-20）: 緊急融資の事実は、書かれていれば
    // 一貫していること（受けた印・元本・残高. 残高は元本を超えない）.
    if (state.containsKey('emergencyLoanTaken') ||
        state.containsKey('emergencyLoanPrincipal') ||
        state.containsKey('emergencyLoanBalance')) {
      final principal = state['emergencyLoanPrincipal'];
      final balance = state['emergencyLoanBalance'];
      if (state['emergencyLoanTaken'] != true ||
          principal is! int ||
          balance is! int ||
          principal <= 0 ||
          balance < 0 ||
          balance > principal) {
        return false;
      }
    }
    var inMonthLoan = loanTaken && month == PublicDemoFoundingLoan.offerMonth
        ? PublicDemoFoundingLoan.principal
        : 0;
    // 再設計 第4段階: the bank's extra loan (a random event) is paid in on
    // the spot too, in the month it was chosen.
    final managementRaw = state['management'];
    if (loanTaken && _borrowedExtraLoanIn(managementRaw, month)) {
      inMonthLoan += PublicDemoRandomEvent.extraLoanPrincipal;
    }
    if (trainingSpent < 0 ||
        recruitmentSpent < 0 ||
        cash !=
            monthOpeningCash - trainingSpent - recruitmentSpent + inMonthLoan) {
      return false;
    }

    final latestFlowRaw = state['latestMonthlyCashFlow'];
    if (latestFlowRaw != null) {
      if (latestFlowRaw is! Map) return false;
      final flow = latestFlowRaw.cast<String, dynamic>();
      final openingCash = flow['openingCash'];
      final cashReceived = flow['cashReceived'];
      final salaryPaid = flow['salaryPaid'];
      final fixedCostsPaid = flow['fixedCostsPaid'];
      final bonusPaid = flow['bonusPaid'];
      final trainingCost = flow['trainingCost'];
      final recruitmentCost = flow['recruitmentCost'];
      final interestPaid = flow['interestPaid'] is int
          ? flow['interestPaid'] as int
          : 0;
      final closingCash = flow['closingCash'];
      final revenue = flow['revenue'];
      final receivables = flow['receivables'];
      if (openingCash is! int ||
          cashReceived is! int ||
          salaryPaid is! int ||
          fixedCostsPaid is! int ||
          bonusPaid is! int ||
          trainingCost is! int ||
          recruitmentCost is! int ||
          closingCash is! int ||
          revenue is! int ||
          receivables is! int) {
        return false;
      }
      if (openingCash +
                  cashReceived -
                  salaryPaid -
                  fixedCostsPaid -
                  bonusPaid -
                  trainingCost -
                  recruitmentCost -
                  interestPaid +
                  (flow['loanReceived'] is int
                      ? flow['loanReceived'] as int
                      : 0) -
                  (flow['loanRepaid'] is int ? flow['loanRepaid'] as int : 0) +
                  // セーブ読み込み不具合（別原因）の修正: the bank's extra
                  // loan (a random event) is paid in during the month it
                  // was chosen, but [PublicDemoMonthlyClose]'s cash-flow
                  // record has no line for it (`loanReceived` is the
                  // founding loan only) — so that month's record is short
                  // by exactly its principal. The record itself is left as
                  // the game writes it; only this check counts the loan.
                  (loanTaken &&
                          _borrowedExtraLoanIn(managementRaw, flow['month'])
                      ? PublicDemoRandomEvent.extraLoanPrincipal
                      : 0) !=
              closingCash ||
          closingCash != monthOpeningCash ||
          revenue != receivables ||
          pendingRevenue != receivables) {
        return false;
      }
    }

    final engineersRaw = workflow['engineers'];
    final assignmentsRaw = workflow['assignments'];
    if (engineersRaw is! List || assignmentsRaw is! List) return false;
    final assignmentEngineerIds = <String>{};
    // CORE-GAMEPLAY Phase 7A: [PublicDemoAssignment.projectId], keyed by
    // its own `engineerId` — cross-checked below against each engineer's
    // `interviewRecordProjectId`, mirroring the proposal/session
    // cross-checks already performed for that same field further down.
    final assignmentProjectIdByEngineer = <String, String?>{};
    for (final entry in assignmentsRaw) {
      if (entry is! Map) return false;
      final engineerId = entry['engineerId'];
      if (engineerId is! String) return false;
      // [_validateForPersistence] already rejects a duplicate `engineerId`
      // across [PublicDemoWorkflowState.assignments] post-decode; a save
      // reaching that check with two entries for the same id would fail
      // there regardless, but a `Map` build here would otherwise silently
      // let the second entry's `projectId` overwrite the first's for this
      // cross-check specifically — reject outright instead, exactly like
      // the duplicate-matching-proposal case below.
      if (assignmentEngineerIds.contains(engineerId)) return false;
      assignmentEngineerIds.add(engineerId);
      final assignmentProjectId = entry['projectId'];
      if (assignmentProjectId != null && assignmentProjectId is! String) {
        return false;
      }
      assignmentProjectIdByEngineer[engineerId] =
          assignmentProjectId as String?;
    }
    // 入社前提案で決まった案件（2026-12-27）: 面談の記録を持たない契約の行が
    // 案件を持つ、もう1つの正しい経路. 受注して入社した応募者の記録と一致する
    // ときだけ認める.
    final preEntryProjectIdByApplicant = <String, String>{};
    final applicantsRaw = workflow['applicants'];
    if (applicantsRaw is List) {
      for (final entry in applicantsRaw) {
        if (entry is! Map) return false;
        final id = entry['id'];
        final projectId = entry['preEntryProjectId'];
        if (id is String &&
            projectId is String &&
            entry['stage'] == 'juneOrdered' &&
            entry['joinRecordApplicantId'] == id) {
          preEntryProjectIdByApplicant[id] = projectId;
        }
      }
    }
    final engineerIds = <String>{};

    // Codex P2 fix (PR #214): "Validate restored passes against their
    // proposals". A genuine Phase 6 pass (`interviewRecordProjectId !=
    // null`) can only ever exist because [PublicDemoProjectInterview.start]
    // read a real [PublicDemoMatchingProposal] for this exact engineer and
    // interviewed for precisely that proposal's `projectId` —
    // [PublicDemoWorkflowState.withMatchingProposal] then refuses to ever
    // replace that proposal once the engineer reaches
    // `clientInterviewPassed`/`ordered` (the Codex P1-2 fix's own "proposal
    // lock"), so for any real save the two must always still agree. The
    // proposal-lock check above only prevents a NEW mismatch from being
    // produced going forward — it does nothing to stop a corrupted/
    // hand-edited save from simply asserting `interviewRecordProjectId: A`
    // on an engineer whose (equally hand-edited) `matchingProposals` entry
    // still names a different, never-interviewed project `B`. Restoring
    // such a save would let `recordOrder`/`projectInterviewCandidateFor`
    // resolve project `B` for an engineer whose only real, derived
    // authority fact is a pass on project `A` — exactly the
    // never-interviewed-project handoff the runtime lock exists to
    // prevent. Cross-checking both facts here, at restore time, closes the
    // gap the runtime-only lock cannot: a corrupted save is rejected
    // instead of silently resurrecting a broken authority chain.
    final matchingProposalsRaw = workflow['matchingProposals'];
    final proposalProjectIdByEngineer = <String, String>{};
    if (matchingProposalsRaw != null) {
      if (matchingProposalsRaw is! List) return false;
      for (final entry in matchingProposalsRaw) {
        if (entry is! Map) return false;
        final proposal = entry.cast<String, dynamic>();
        final proposalEngineerId = proposal['engineerId'];
        final proposalProjectId = proposal['projectId'];
        if (proposalEngineerId is! String || proposalProjectId is! String) {
          return false;
        }
        // Codex P2 fix (PR #214) "Reject duplicate proposals before
        // validating pass bindings": [PublicDemoWorkflowState
        // .withMatchingProposal] always filters out any existing entry for
        // `engineerId` before appending the new one — at most one proposal
        // per engineer is the only shape any real command path can ever
        // produce, exactly like [projectInterviewSessions]'s own
        // one-per-employeeId invariant above. Building this lookup as a
        // plain `Map` assignment silently let a SECOND, later entry for the
        // same `engineerId` overwrite the first one here, while
        // [PublicDemoWorkflowState.matchingProposalFor] (the one production
        // code actually calls) returns the FIRST match instead — so a
        // corrupted save with e.g. `[project B, project A]` would validate
        // the pass record against A (this map's last-write) while runtime
        // resolves B (the real first-match lookup), letting `recordOrder`
        // proceed for the project the engineer was actually bound to (B)
        // while this check believed A was cross-checked. A second entry for
        // the same engineer is rejected outright rather than resolved by
        // either "first wins" or "last wins" — neither can be produced by
        // any real command path, so there is no correct value to prefer.
        if (proposalProjectIdByEngineer.containsKey(proposalEngineerId)) {
          return false;
        }
        proposalProjectIdByEngineer[proposalEngineerId] = proposalProjectId;
      }
    }
    // A *completed* [ClientInterviewSession] used to be the other real,
    // derived fact of which SINGLE project an engineer was actually
    // interviewed for (see [PublicDemoWorkflowState.concludeProjectInterview]
    // 's own `session.projectId != project.id` guard) — cross-checked here,
    // when present, against the proposal above.
    //
    // Issue #257 composite-identity widening: [projectInterviewSessions] is
    // now keyed by `(employeeId, projectId)`, not `employeeId` alone (see
    // the dedicated structural-validation block below, which now dedupes on
    // that same composite pair). A completed session's own `projectId` is
    // therefore *always* exactly the project that specific entry belongs
    // to — there is no longer a distinct "employeeId → single completed
    // project" fact this cross-check could ever disagree with: a
    // genuinely different, independently-completed session for a SECOND
    // project is an expected, legitimate shape now (the entire point of
    // this widening), not a contradiction of `recordProjectId`. The
    // structural block below (composite-key dedup + `engineerIds.contains`)
    // is what still rejects a forged/duplicate session; no separate
    // per-employee lookup is needed here any more.

    for (final entry in engineersRaw) {
      if (entry is! Map) return false;
      final engineer = entry.cast<String, dynamic>();
      final id = engineer['id'];
      final stage = engineer['stage'];
      final score = engineer['lastInterviewScore'];
      final recordId = engineer['interviewRecordEngineerId'];
      // Additive (Codex P1-2 fix, PR #214): absent on any save predating
      // that fix — `null` there, exactly the generic-path semantics such a
      // record already had. A non-null value here means this pass was
      // genuinely minted by CORE-GAMEPLAY Phase 6's own stochastic
      // `ClientInterviewEngine.finalRate` + seeded roll
      // (`public_demo_project_interview.dart`), never
      // `PublicDemoInterviewEvaluator`'s fixed `>= 60` threshold — see the
      // score-floor logic below (Codex P1-1 fix, PR #214).
      final recordProjectId = engineer['interviewRecordProjectId'];
      if (id is! String ||
          stage is! String ||
          (recordProjectId != null && recordProjectId is! String)) {
        return false;
      }
      engineerIds.add(id);

      final clientPassStage =
          stage == 'clientInterviewPassed' || stage == 'ordered';
      // Codex P1-1 fix (PR #214): a genuine Phase 6 pass (`recordProjectId
      // != null`) can legitimately carry ANY `ClientInterviewEngine
      // .finalRate` value in its own clamped `[5, 95]` range — the seeded
      // roll can pass at any rate in that range, not only `>= 60` — so the
      // `>= 60` floor (and, symmetrically, the `<= 95` ceiling that range
      // implies) applies ONLY to a genuine Phase 6 record. A record with no
      // project binding at all (`recordProjectId == null`) is the legacy,
      // project-agnostic `PublicDemoInterviewEvaluator` path, whose own
      // `passed = score >= 60` really is a hard, unconditional floor — this
      // never weakens that check: every pre-Phase-6 save, and every
      // legacy-path pass minted since, still requires `score >= 60`,
      // unchanged, with no new upper bound imposed on it either.
      final isStochasticPass = recordProjectId != null;
      final scoreFloor = isStochasticPass ? 5 : 60;
      bool validScore(Object? value) =>
          value is int &&
          value >= scoreFloor &&
          (!isStochasticPass || value <= 95);
      if (recordId != null) {
        if (recordId is! String ||
            recordId != id ||
            !clientPassStage ||
            !validScore(score)) {
          return false;
        }
      }
      // セーブ読み込み不具合（別原因）の修正: an `ordered` engineer reaches
      // that stage by one of exactly two real paths, and the save must load
      // after either one.
      //
      // 1. Their own client interview: [recordEngineerInterviewResult] mints
      //    the interview record, [recordOrder] moves them to `ordered`. The
      //    contract row comes later — [assignOrderedForMay] at April's close,
      //    or the player's own [PublicDemoAggregate.recoverAssignment] (late
      //    year), or a joined pre-entry hire's row. Until then the engineer
      //    is `ordered` with no row, a normal in-between state the game
      //    saves on every command, so a record alone is enough here. (This
      //    method used to require a row from May on, which rejected every
      //    such save.)
      // 2. A lead/team contract or 増員の要請 ([PublicDemoWorkflowState
      //    .startTeamContract]) — the client takes the engineer without an
      //    interview, so there is no record, but that same call writes the
      //    contract row. A row is enough here. (This method used to demand a
      //    record for every `ordered` engineer, which rejected every save
      //    holding a team contract.)
      //
      // `ordered` with neither a record nor a row still has no real source
      // and is still rejected, and `clientInterviewPassed` still needs its
      // record exactly as before.
      final orderedByContract =
          stage == 'ordered' &&
          recordId == null &&
          assignmentEngineerIds.contains(id);
      if (clientPassStage &&
          !orderedByContract &&
          (recordId != id || !validScore(score))) {
        return false;
      }
      // Codex P2 fix (PR #214) "Validate restored passes against their
      // proposals": having survived every check above, this is a genuine
      // project-bound pass — its own recorded project must agree with the
      // (locked, never-replaceable-post-pass) proposal for this same
      // engineer. Legacy generic-path records (`recordProjectId == null`)
      // have no project to cross-check at all and are left exactly as
      // before. (Issue #257 composite-identity widening: the completed-
      // session cross-check that used to also run here was removed — see
      // this method's own "Issue #257 composite-identity widening" comment
      // above, just before this `for` loop, for why it is now structurally
      // vacuous rather than silently dropped.)
      if (recordProjectId != null &&
          proposalProjectIdByEngineer[id] != recordProjectId) {
        return false;
      }
      // CORE-GAMEPLAY Phase 7A: "projectId / engineerId / assignment
      // identity不一致を許可しない" — a present [PublicDemoAssignment
      // .projectId] can only ever have been minted from this exact
      // engineer's own `genuineInterviewProjectId` (see
      // [PublicDemoWorkflowState.assignOrderedForMay]/
      // [recoverLateYearAssignment]'s own doc), so it must agree with
      // `recordProjectId` whenever it is present. Deliberately one-way: a
      // `null` assignment `projectId` is never rejected here even when
      // `recordProjectId` is non-null — that is exactly the legacy-save
      // shape every real save written before this field existed has (a
      // genuine Phase 6 pass already existed pre-Phase-7A; the assignment
      // simply never captured its project link yet), and remains fully
      // loadable.
      final assignmentProjectId = assignmentProjectIdByEngineer[id];
      // 空いた現場を埋める契約（[PublicDemoWorkflowState.startTeamContract] の
      // projectId つき）は面談の記録がなく、行だけが案件を持つ。記録があるときだけ
      // 突き合わせる（以前は記録なしの行まで不一致にして、セーブを壊れたものと
      // 見なしていた）。面談の記録のある人（一般の面談の経路を含む）は、これまでどおり突き合わせる.
      if (!orderedByContract &&
          assignmentProjectId != null &&
          assignmentProjectId != recordProjectId &&
          assignmentProjectId != preEntryProjectIdByApplicant[id]) {
        return false;
      }
    }

    // Codex P2-1 fix (PR #214): [ClientInterviewSession.fromJson] only casts
    // fields — it never checks that they describe a coherent interview
    // (non-empty questions, an in-range `currentQuestionIndex`, parallel
    // lists that actually stay in lockstep with it). A hand-edited or
    // otherwise corrupted save with, say, an empty `questions` list or an
    // out-of-range `currentQuestionIndex` decodes without error and
    // round-trips byte-for-byte identical (nothing here is normalized away),
    // so the strict comparison above this method's caller performs would
    // accept it — only for `PublicDemoProjectInterviewDialog`'s own
    // `session.questions[session.currentQuestionIndex]`/
    // `session.employeeAnswers[session.currentQuestionIndex]` indexing to
    // crash the first time the player reopens that interview. Every
    // invariant checked below is a genuine structural fact of every session
    // [PublicDemoProjectInterview.start]/[chooseFollowUp] can ever produce —
    // not a new restriction, just enforcing here what production code
    // already guarantees, so no real save is ever rejected by this.
    final projectInterviewSessionsRaw = workflow['projectInterviewSessions'];
    if (projectInterviewSessionsRaw != null) {
      if (projectInterviewSessionsRaw is! List) return false;
      final seenSessionKeys = <String>{};
      for (final entry in projectInterviewSessionsRaw) {
        if (entry is! Map) return false;
        final session = entry.cast<String, dynamic>();
        final id = session['id'];
        final applicationId = session['applicationId'];
        final employeeId = session['employeeId'];
        final projectId = session['projectId'];
        final startedWeek = session['startedWeek'];
        final currentQuestionIndex = session['currentQuestionIndex'];
        final questionsRaw = session['questions'];
        final employeeAnswersRaw = session['employeeAnswers'];
        final playerFollowUpsRaw = session['playerFollowUps'];
        final interviewerReactionsRaw = session['interviewerReactions'];
        final completed = session['completed'];
        final result = session['result'];
        if (id is! String ||
            applicationId is! String ||
            employeeId is! String ||
            projectId is! String ||
            startedWeek is! int ||
            currentQuestionIndex is! int ||
            questionsRaw is! List ||
            employeeAnswersRaw is! List ||
            playerFollowUpsRaw is! List ||
            interviewerReactionsRaw is! List ||
            completed is! bool) {
          return false;
        }

        // Identity (Codex P2-1 "employee/project identity"):
        // [PublicDemoProjectInterview.start] always sets
        // `applicationId == projectId` and derives `id` from
        // `employeeId:projectId` — a save with mismatched identity fields
        // did not come from that command, whatever its individual field
        // types check out as.
        if (applicationId != projectId ||
            id != 'public-demo-project-interview:$employeeId:$projectId') {
          return false;
        }
        // Duplicate session identity: [projectInterviewSessionFor]/
        // [startProjectInterviewSession] both assume at most one session per
        // `(employeeId, projectId)` pair (Issue #257 composite-identity
        // widening — see [PublicDemoWorkflowState.projectInterviewSessions]'
        // own field doc); a second entry for the same PAIR is unreachable
        // from any real command path. Two entries for the same `employeeId`
        // with DIFFERENT `projectId`s are now a normal, expected shape (the
        // same engineer holding independent sessions for two projects at
        // once) and must not be rejected here.
        if (!seenSessionKeys.add('$employeeId::$projectId')) return false;
        // The engineer this session belongs to must actually exist in this
        // same save.
        if (!engineerIds.contains(employeeId)) return false;
        // A session cannot have started after the month this save itself
        // records having reached.
        if (startedWeek < 1 || startedWeek > month) return false;

        final questionCount = questionsRaw.length;
        if (questionCount == 0) return false;
        if (currentQuestionIndex < 0 || currentQuestionIndex >= questionCount) {
          return false;
        }
        // [ClientInterviewEngine.answer] always pre-computes exactly one
        // answer ahead of, and including, the current question — see
        // [PublicDemoProjectInterview.start]/[chooseFollowUp].
        if (employeeAnswersRaw.length != currentQuestionIndex + 1) {
          return false;
        }
        // [chooseFollowUp] advances `currentQuestionIndex` in lockstep with
        // `playerFollowUps.length` for every question except the last (which
        // never advances past itself): `playerFollowUps.length` is either
        // exactly `currentQuestionIndex` (this question not yet answered) or,
        // only once `currentQuestionIndex` is the final index, exactly
        // `questionCount` (every question answered, ready for
        // [PublicDemoProjectInterview.conclude]).
        final followUpCount = playerFollowUpsRaw.length;
        final readyToConclude =
            currentQuestionIndex == questionCount - 1 &&
            followUpCount == questionCount;
        if (followUpCount != currentQuestionIndex && !readyToConclude) {
          return false;
        }
        // [interviewerReactions] is appended exactly once per
        // [playerFollowUps] entry, in the same [chooseFollowUp] call.
        if (interviewerReactionsRaw.length != followUpCount) return false;
        // completed/incomplete session invariants: only [conclude] ever sets
        // `completed`, and only once [isReadyToConclude] holds, always
        // together with a genuine `result`.
        if (completed) {
          if (!readyToConclude || (result != 'passed' && result != 'failed')) {
            return false;
          }
        } else if (result != null) {
          return false;
        }
      }
    }

    // Codex review fix (PR #254 P2) "Reject unbacked interview records
    // during restore": the composite-key generalization of this method's
    // own engineer-record checks above. Without this, a hand-edited save
    // could assert `interviewRecordEngineerId`/`interviewRecordProjectId`
    // matching a candidate's own identity, with an invented `clientScore`
    // and no real evaluation ever having produced it — [PublicDemoAggregate
    // ._validateForPersistence] only checks identity agreement (candidate
    // vs. its own record), never plausibility, so this is the one place
    // that check belongs, mirroring exactly where the equivalent
    // engineer-level `validScore` check already lives (this same method,
    // not `_validateForPersistence`).
    //
    // Issue #245 Finding #4, Phase 1c (self-hardening fix): Phase 1a's own
    // original floor here was `clientScore >= 60` — correct ONLY while
    // [PublicDemoOfferCandidate.evaluateClientInterview]'s fixed
    // [PublicDemoInterviewEvaluator] threshold (`passed = score >= 60`) was
    // this list's one and only evaluation path. Phase 1b's own production
    // cutover (`PublicDemoWorkflowState.concludeProjectInterview` ->
    // [PublicDemoOfferCandidate.applyClientInterviewResult]) added a SECOND,
    // genuinely stochastic path — the same interactive Project Interview
    // Gameplay `ClientInterviewEngine`/`ProjectInterviewEngine.roll` the
    // engineer-level check above already special-cases — which can
    // genuinely PASS at any `rate` in its own `[5, 95]` clamp (`roll` is a
    // probability check, `rng.nextInt(100) < rate`, not a `>= 60`
    // threshold), never adjusted here. Unlike the engineer-level record,
    // [PublicDemoOfferInterviewRecord] carries no field distinguishing
    // which of the two evaluation paths produced a given [candidateClientScore]
    // (both mint an identically-shaped, project-bound record), so this
    // floor cannot special-case by path the way the engineer-level check
    // does — it must instead accept the union of both paths' genuinely
    // reachable ranges. The deterministic path's own `>= 60` threshold
    // already implies `>= 5`, so the union collapses to the stochastic
    // path's own floor alone: `clientScore >= 5`. Found and fixed in this
    // session after this exact reachable-through-ordinary-gameplay
    // sequence (propose -> genuine interactive Partner+Client Interview
    // pass at a low stochastic roll) produced a real save
    // [PublicDemoSaveCodec.fromJson] then silently rejected outright —
    // discarding the entire game, not merely this one candidate. No upper
    // bound is imposed here either, for the same reason the engineer-level
    // check's own upper bound is conditional: the deterministic path's own
    // weighted-average formula can itself reach 100, which the stochastic
    // path's own `<= 95` clamp does not (and, again, cannot be told apart
    // here) — imposing a `<= 95` ceiling unconditionally would falsely
    // reject a genuine deterministic pass scoring 96-100.
    final offerCandidatesRaw = workflow['offerCandidates'];
    if (offerCandidatesRaw != null) {
      if (offerCandidatesRaw is! List) return false;
      final seenOfferCandidateKeys = <String>{};
      for (final entry in offerCandidatesRaw) {
        if (entry is! Map) return false;
        final candidate = entry.cast<String, dynamic>();
        final candidateEngineerId = candidate['engineerId'];
        final candidateProjectId = candidate['projectId'];
        final candidateStage = candidate['stage'];
        if (candidateEngineerId is! String ||
            candidateProjectId is! String ||
            candidateStage is! String) {
          return false;
        }
        // Duplicate composite identity: [PublicDemoWorkflowState
        // .proposeOfferCandidate] assumes at most one candidate per
        // `(engineerId, projectId)` pair; a second entry for the same pair
        // is unreachable from any real command path — mirrors the
        // duplicate-proposal/duplicate-session checks already above.
        if (!seenOfferCandidateKeys.add(
          '$candidateEngineerId::$candidateProjectId',
        )) {
          return false;
        }
        if (!engineerIds.contains(candidateEngineerId)) return false;
        // Issue #245 Finding #4, Phase 1b originally added a check here
        // requiring the candidate's own engineer to currently BE
        // `ordered` too, whenever `candidateStage == 'ordered'` —
        // reasoning that both authorities must always agree "this engineer
        // was actually ordered at all". Codex Broad Review (PR #260)
        // Finding #2's own required verification ("save/reloadを途中に入れた
        // ケースも確認") caught that this was already too strict the moment
        // Phase 1c gave a HISTORICAL `ordered` candidate any real meaning:
        // an engineer who genuinely completed order → assignment →
        // [PublicDemoWorkflowState.endAssignment] release is correctly back
        // at `waiting` (or later `selling`/`introduced`/... for a fresh
        // cycle) — [PublicDemoEngineerSales.releaseFromAssignment] only
        // ever resets the ENGINEER side, by design (`offerCandidates` never
        // deletes history, exactly like the projectId relaxation just above
        // this comment already established) — while that earlier cycle's
        // own candidate correctly, permanently stays `ordered`. The OLD
        // check rejected this entirely real, non-forged save outright.
        //
        // Removed rather than narrowed further: the residual risk (a
        // candidate falsely claiming `ordered` for an engineer who was
        // NEVER actually ordered through any real command) is inert for the
        // same reason Phase 1b's own self-hardening finding #3 already
        // reasoned about a related case — [PublicDemoWorkflowState
        // .assignOrderedForMay]/[recoverLateYearAssignment] (including
        // Phase 1c's own `_orderedOfferCandidateFor` fallback) still gate
        // exclusively on `engineer.stage == ordered` as their FIRST,
        // unconditional precondition; a candidate-level `ordered` entry can
        // never materialize an assignment for an engineer whose own current
        // stage disagrees. `hasGenuineInterviewRecord`/identity/score
        // plausibility (checked below and via [PublicDemoAggregate
        // ._validateForPersistence]) remain the actual anti-forgery
        // boundary for the candidate's own claimed outcome.
        final recordEngineerId = candidate['interviewRecordEngineerId'];
        final recordProjectId = candidate['interviewRecordProjectId'];
        if (recordEngineerId == null) continue;
        final candidateClientScore = candidate['clientScore'];
        // Issue #245 Finding #4, Phase 1c (self-hardening fix): a genuine
        // record is also legitimately present on a `declined` candidate —
        // [PublicDemoOfferCandidate.decline] never clears [interviewRecord]
        // (only [PublicDemoOfferCandidateStage.clientInterviewPassed]/
        // [ordered] ever mint one in the first place, and `decline` is
        // reachable directly FROM `clientInterviewPassed`, both by the
        // player and automatically whenever a sibling candidate is ordered
        // instead — see [PublicDemoWorkflowState.recordOrder]/
        // [recordOfferCandidateOrder]'s own "decline every other live
        // sibling" step). The ORIGINAL version of this check only accepted
        // `clientInterviewPassed`/`ordered`, so the single most ordinary
        // outcome of this entire Finding — two candidates both genuinely
        // reach `clientInterviewPassed`, the player orders one, the other
        // is auto-declined while still carrying its own genuine record —
        // made the resulting save unloadable. Found and fixed in this
        // session via this exact sequence, through the real production
        // API, not a forged save.
        final hasPlausibleRecordStage =
            candidateStage == 'clientInterviewPassed' ||
            candidateStage == 'ordered' ||
            candidateStage == 'declined';
        if (recordEngineerId != candidateEngineerId ||
            recordProjectId != candidateProjectId ||
            !hasPlausibleRecordStage ||
            candidateClientScore is! int ||
            candidateClientScore < 5) {
          return false;
        }
      }
    }

    return true;
  }

  /// Whether the player took the bank's extra loan (再設計 第4段階 random
  /// event) in [month], read from the raw `state.management` map.
  static bool _borrowedExtraLoanIn(Object? managementRaw, Object? month) {
    if (managementRaw is! Map || month is! int) return false;
    final choices = managementRaw['randomEventChoices'];
    final events = managementRaw['randomEvents'];
    return choices is Map &&
        events is Map &&
        choices['$month'] == 'borrow' &&
        events['$month'] is Map &&
        (events['$month'] as Map)['kind'] ==
            PublicDemoRandomEventKind.extraLoan.name;
  }

  /// Splices [resolvedRunSeed] into a copy of [envelope]'s
  /// `aggregate.state.runSeed` only when it isn't already an int there —
  /// i.e. only for a save that predates that field (SEEDED-RNG-REUSE-1) or
  /// carries a corrupted one. Returns [envelope] itself, unchanged,
  /// otherwise — a save that already has a genuine `runSeed` must still
  /// match it exactly on the strict round trip like every other field.
  static Map<String, dynamic> _withMigratedRunSeed(
    Map<String, dynamic> envelope,
    int resolvedRunSeed,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final state = (aggregate['state'] as Map).cast<String, dynamic>();
    if (state['runSeed'] is int) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'state': {...state, 'runSeed': resolvedRunSeed},
      },
    };
  }

  /// Splices [resolvedMatchingProposals] (the already-decoded, defaulted
  /// value — `[]` for a save predating CORE-GAMEPLAY Phase 5) into a copy of
  /// [envelope]'s `aggregate.workflow.matchingProposals` only when that key
  /// is absent there. Mirrors [_withMigratedRunSeed]'s own shape/doc.
  static Map<String, dynamic> _withMigratedMatchingProposals(
    Map<String, dynamic> envelope,
    List<Map<String, dynamic>> resolvedMatchingProposals,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    if (workflow.containsKey('matchingProposals')) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {
          ...workflow,
          'matchingProposals': resolvedMatchingProposals,
        },
      },
    };
  }

  /// Splices [resolvedInterviewSessions] (the already-decoded, defaulted
  /// value — `[]` for a save predating CORE-GAMEPLAY Phase 3) into a copy of
  /// [envelope]'s `aggregate.workflow.interviewSessions` only when that key
  /// is absent there. Mirrors [_withMigratedMatchingProposals]'s own
  /// shape/doc (PR #214 main-integration fix: this additive field predates
  /// `matchingProposals` but was never itself spliced here until now).
  static Map<String, dynamic> _withMigratedInterviewSessions(
    Map<String, dynamic> envelope,
    List<Map<String, dynamic>> resolvedInterviewSessions,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    if (workflow.containsKey('interviewSessions')) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {
          ...workflow,
          'interviewSessions': resolvedInterviewSessions,
        },
      },
    };
  }

  /// Splices [resolvedProjectInterviewSessions] (the already-decoded,
  /// defaulted value — `[]` for a save predating CORE-GAMEPLAY Phase 6)
  /// into a copy of [envelope]'s
  /// `aggregate.workflow.projectInterviewSessions` only when that key is
  /// absent there. Mirrors [_withMigratedMatchingProposals]'s own shape/doc.
  static Map<String, dynamic> _withMigratedProjectInterviewSessions(
    Map<String, dynamic> envelope,
    List<Map<String, dynamic>> resolvedProjectInterviewSessions,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    if (workflow.containsKey('projectInterviewSessions')) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {
          ...workflow,
          'projectInterviewSessions': resolvedProjectInterviewSessions,
        },
      },
    };
  }

  /// Splices [resolvedOfferCandidates] (the already-decoded,
  /// already-RECONCILED value — see [PublicDemoWorkflowState
  /// ._reconcileOfferCandidates]'s own doc) into a copy of [envelope]'s
  /// `aggregate.workflow.offerCandidates` UNCONDITIONALLY — the one
  /// deliberate exception to every other per-field splice in this file,
  /// which only ever fill in a backward-compatible DEFAULT for a key a
  /// legacy save never had, never override a key the save already carries.
  ///
  /// [offerCandidates] is different: Phase 1b's own task requires a real,
  /// repeatable one-time reconciliation against legacy authority on every
  /// load (Issue #245 Finding #4's own "既存candidateを不用意に巻き戻さない...
  /// key present == migrated にしない" mandate, and the Codex review on PR
  /// #254 this replaces — see [PublicDemoWorkflowState
  /// ._reconcileOfferCandidates]'s own doc for the full history), not merely
  /// a default for an absent key. That reconciliation can genuinely change
  /// a save's own `offerCandidates` content even when the raw key was
  /// already present (upgrading a stale/behind candidate, or synthesizing
  /// one for a project a save's `offerCandidates` never recorded at all) —
  /// exactly the class of change this method's caller's strict
  /// byte-for-byte comparison exists to catch as "corruption" for every
  /// OTHER field. Always splicing in the resolved value here means this
  /// one field is deliberately excluded from that byte-exact comparison;
  /// its own integrity is instead enforced by [_hasConsistentAuthorityFacts]
  /// (raw-level, structural/plausibility/ordered-cross-check) and
  /// [PublicDemoAggregate._validateForPersistence] (post-decode identity
  /// checks) — both of which still run, unchanged in strictness, on
  /// whatever this field's final reconciled value is.
  static Map<String, dynamic> _withMigratedOfferCandidates(
    Map<String, dynamic> envelope,
    List<Map<String, dynamic>> resolvedOfferCandidates,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {...workflow, 'offerCandidates': resolvedOfferCandidates},
      },
    };
  }

  /// Splices each already-decoded [PublicDemoEngineerRuntime
  /// .totalItExperienceMonths]/[PublicDemoEngineerRuntime.careerHistory]
  /// (per [resolvedRuntimes], in the same order as
  /// `aggregate.state.engineerRuntimes`) into a copy of [envelope]'s own
  /// `engineerRuntimes` entries, but only for a key an entry doesn't
  /// already carry — a save from before CORE-GAMEPLAY Phase 5's Codex P1
  /// fix (`totalItExperienceMonths`) or Phase 7B (`careerHistory`). Mirrors
  /// [_withMigratedRunSeed]'s own shape/doc. `careerHistory`'s
  /// backward-compatible value is always `[]` here — see
  /// [PublicDemoEngineerRuntime.careerHistory]'s own doc: a save from
  /// before this field existed genuinely had no recorded history, never a
  /// value worth resolving per-entry the way `totalItExperienceMonths`
  /// is. Deliberately does not handle `engineerRuntimes` being entirely
  /// absent (a save predating EG-1) or having a different length than
  /// [resolvedRuntimes] — neither is a scenario either field's own
  /// backward-compatible default was written for.
  static Map<String, dynamic> _withMigratedEngineerRuntimeExperience(
    Map<String, dynamic> envelope,
    List<PublicDemoEngineerRuntime> resolvedRuntimes,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final state = (aggregate['state'] as Map).cast<String, dynamic>();
    final runtimesRaw = state['engineerRuntimes'];
    if (runtimesRaw is! List || runtimesRaw.length != resolvedRuntimes.length) {
      return envelope;
    }
    var changed = false;
    final migratedRuntimes = <Map<String, dynamic>>[];
    for (var i = 0; i < runtimesRaw.length; i++) {
      var entry = (runtimesRaw[i] as Map).cast<String, dynamic>();
      if (!entry.containsKey('totalItExperienceMonths')) {
        changed = true;
        entry = {
          ...entry,
          'totalItExperienceMonths':
              resolvedRuntimes[i].totalItExperienceMonths,
        };
      }
      if (!entry.containsKey('careerHistory')) {
        changed = true;
        entry = {...entry, 'careerHistory': const <Object?>[]};
      }
      migratedRuntimes.add(entry);
    }
    if (!changed) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'state': {...state, 'engineerRuntimes': migratedRuntimes},
      },
    };
  }

  /// Splices a `null` `interviewRecordProjectId` into each
  /// `aggregate.workflow.engineers` entry that doesn't already carry that
  /// key — a save from before CORE-GAMEPLAY Phase 6's Codex P1-2 fix.
  /// Mirrors [_withMigratedEngineerRuntimeExperience]'s own per-entry
  /// shape/doc, but the backward-compatible value is always `null` here
  /// (never a value resolved per-entry): every
  /// [PublicDemoEngineerInterviewRecord] minted before this fix existed was
  /// necessarily the generic, project-agnostic
  /// [PublicDemoEngineerSales.evaluateInterview] kind — see
  /// [PublicDemoEngineerInterviewRecord.projectId]'s own doc — so `null` is
  /// the genuinely correct value for every one of them, not a placeholder.
  /// Deliberately does not handle `engineers` being entirely absent — no
  /// save predates that field.
  static Map<String, dynamic> _withMigratedInterviewRecordProjectId(
    Map<String, dynamic> envelope,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    final engineersRaw = workflow['engineers'];
    if (engineersRaw is! List) return envelope;
    var changed = false;
    final migratedEngineers = <Map<String, dynamic>>[];
    for (final raw in engineersRaw) {
      final entry = (raw as Map).cast<String, dynamic>();
      if (entry.containsKey('interviewRecordProjectId')) {
        migratedEngineers.add(entry);
      } else {
        changed = true;
        migratedEngineers.add({...entry, 'interviewRecordProjectId': null});
      }
    }
    if (!changed) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {...workflow, 'engineers': migratedEngineers},
      },
    };
  }

  /// Splices a `null` `projectId` into each `aggregate.workflow.assignments`
  /// entry that doesn't already carry that key — a save from before
  /// CORE-GAMEPLAY Phase 7A. Mirrors
  /// [_withMigratedInterviewRecordProjectId]'s own per-entry shape/doc: the
  /// backward-compatible value is always `null` here too — every assignment
  /// persisted before this field existed was necessarily built without any
  /// notion of a real Phase 6 project link (see [PublicDemoAssignment
  /// .projectId]'s own doc), so `null` is the genuinely correct value for
  /// every one of them, not a placeholder. Deliberately does not handle
  /// `assignments` being entirely absent — no save predates that field.
  static Map<String, dynamic> _withMigratedAssignmentProjectId(
    Map<String, dynamic> envelope,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    final assignmentsRaw = workflow['assignments'];
    if (assignmentsRaw is! List) return envelope;
    var changed = false;
    final migratedAssignments = <Map<String, dynamic>>[];
    for (final raw in assignmentsRaw) {
      final entry = (raw as Map).cast<String, dynamic>();
      if (entry.containsKey('projectId')) {
        migratedAssignments.add(entry);
      } else {
        changed = true;
        migratedAssignments.add({...entry, 'projectId': null});
      }
    }
    if (!changed) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {...workflow, 'assignments': migratedAssignments},
      },
    };
  }

  /// Splices a `0` `monthsCredited` into each
  /// `aggregate.workflow.assignments` entry that doesn't already carry
  /// that key — a save from before CORE-GAMEPLAY Phase 7B. Mirrors
  /// [_withMigratedAssignmentProjectId]'s own per-entry shape/doc: `0` is
  /// the genuinely correct value for every assignment persisted before
  /// this field existed — see [PublicDemoAssignment.monthsCredited]'s own
  /// doc — never a fabricated retroactive figure. Deliberately does not
  /// handle `assignments` being entirely absent — no save predates that
  /// field.
  static Map<String, dynamic> _withMigratedAssignmentMonthsCredited(
    Map<String, dynamic> envelope,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    final assignmentsRaw = workflow['assignments'];
    if (assignmentsRaw is! List) return envelope;
    var changed = false;
    final migratedAssignments = <Map<String, dynamic>>[];
    for (final raw in assignmentsRaw) {
      final entry = (raw as Map).cast<String, dynamic>();
      if (entry.containsKey('monthsCredited')) {
        migratedAssignments.add(entry);
      } else {
        changed = true;
        migratedAssignments.add({...entry, 'monthsCredited': 0});
      }
    }
    if (!changed) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {...workflow, 'assignments': migratedAssignments},
      },
    };
  }

  /// Splices `null` `priceTier`/`monthlyRate` into each
  /// `aggregate.workflow.assignments` entry that lacks them — a save from
  /// before 再設計 第1段階. `null` is the genuine value: that contract was
  /// never priced (see [PublicDemoAssignment.priceTier]).
  static Map<String, dynamic> _withMigratedSalesCapacity(
    Map<String, dynamic> envelope,
    PublicDemoState decoded,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final state = (aggregate['state'] as Map).cast<String, dynamic>();
    // Splices whatever [PublicDemoState] converted on load: the old fixed 4
    // slots, or (プレイ検証の指摘1) a rep's +2 that April's close missed.
    if (state['salesCapacity'] == decoded.salesCapacity &&
        state['salesUsed'] == decoded.salesUsed) {
      return envelope;
    }
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'state': {
          ...state,
          'salesCapacity': decoded.salesCapacity,
          'salesUsed': decoded.salesUsed,
        },
      },
    };
  }

  static Map<String, dynamic> _withMigratedAssignmentPricing(
    Map<String, dynamic> envelope,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    final assignmentsRaw = workflow['assignments'];
    if (assignmentsRaw is! List) return envelope;
    var changed = false;
    final migratedAssignments = <Map<String, dynamic>>[];
    for (final raw in assignmentsRaw) {
      final entry = (raw as Map).cast<String, dynamic>();
      if (entry.containsKey('priceTier') && entry.containsKey('monthlyRate')) {
        migratedAssignments.add(entry);
      } else {
        changed = true;
        migratedAssignments.add({
          'priceTier': null,
          'monthlyRate': null,
          ...entry,
        });
      }
    }
    if (!changed) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {...workflow, 'assignments': migratedAssignments},
      },
    };
  }

  /// Splices a `false` `qaEvaluationApplies` into each
  /// `aggregate.workflow.applicants` entry that doesn't already carry that
  /// key — a save from before the AI Replay Audit #3 P1-1 backward-
  /// compatibility fix. Mirrors [_withMigratedInterviewRecordProjectId]'s
  /// own per-entry shape/doc: `false` is the genuinely correct value for
  /// every applicant persisted before this field existed — see
  /// [PublicDemoApplicant.qaEvaluationApplies]'s own doc, which is exactly
  /// why `false` is also this field's own hand-authored default — never a
  /// fabricated retroactive figure. Deliberately does not handle
  /// `applicants` being entirely absent — no save predates that field.
  static Map<String, dynamic> _withMigratedApplicantQaEvaluationApplies(
    Map<String, dynamic> envelope,
  ) {
    final aggregate = (envelope['aggregate'] as Map).cast<String, dynamic>();
    final workflow = (aggregate['workflow'] as Map).cast<String, dynamic>();
    final applicantsRaw = workflow['applicants'];
    if (applicantsRaw is! List) return envelope;
    var changed = false;
    final migratedApplicants = <Map<String, dynamic>>[];
    for (final raw in applicantsRaw) {
      final entry = (raw as Map).cast<String, dynamic>();
      if (entry.containsKey('qaEvaluationApplies')) {
        migratedApplicants.add(entry);
      } else {
        changed = true;
        migratedApplicants.add({...entry, 'qaEvaluationApplies': false});
      }
    }
    if (!changed) return envelope;
    return {
      ...envelope,
      'aggregate': {
        ...aggregate,
        'workflow': {...workflow, 'applicants': migratedApplicants},
      },
    };
  }

  static String _canonicalJson(Object? value) =>
      jsonEncode(_canonicalize(value));

  static Object? _canonicalize(Object? value) {
    if (value is Map) {
      final entries = value.entries.map((entry) {
        if (entry.key is! String) {
          throw const FormatException('Save object keys must be strings');
        }
        return MapEntry(entry.key as String, _canonicalize(entry.value));
      }).toList()..sort((left, right) => left.key.compareTo(right.key));
      return {for (final entry in entries) entry.key: entry.value};
    }
    if (value is List) return value.map(_canonicalize).toList();
    if (value is String || value is num || value is bool || value == null) {
      return value;
    }
    throw const FormatException('Unsupported save value');
  }
}
