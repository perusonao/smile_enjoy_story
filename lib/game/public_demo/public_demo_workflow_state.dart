import '../../domain/domain.dart';
import '../engine/client_interview_engine.dart';
import '../models/client_interview.dart';
import '../models/recruitment_interview.dart';
import 'public_demo_assignment.dart';
import 'public_demo_binding_offer.dart';
import 'public_demo_client_book.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_fiscal_close_id.dart';
import 'public_demo_founder_follow_up.dart';
import 'public_demo_interview.dart';
import 'public_demo_join.dart';
import 'public_demo_matching_proposal.dart';
import 'public_demo_offer_candidate.dart';
import 'public_demo_position.dart';
import 'public_demo_project_generator.dart';
import 'public_demo_project_interview.dart';
import 'public_demo_raise_transaction.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_sales.dart';
import 'public_demo_salary_offer.dart';
import 'public_demo_state.dart';

/// The single authoritative source for Public Demo 0.1 workflow facts:
/// applicants (and their recruitment/pre-entry stage, offer, binding offer,
/// and join state), engineer sales-pipeline state, and project assignments.
///
/// Before WORKFLOW-STATE-1A+B, [PublicDemo01PlaceholderScreen] held these
/// three lists as mutable `State` fields and mutated them directly by list
/// index. That made the widget itself the workflow SSOT, with no
/// invariant enforcement beyond whatever the UI happened to check before
/// calling `setState`. This class now owns that data; since
/// WORKFLOW-STATE-1AB FIX3, the widget holds exactly one
/// `PublicDemoAggregate` field (public_demo_aggregate.dart) that atomically
/// contains this workflow together with the finance side
/// ([PublicDemoState]), and only ever replaces it wholesale — using the
/// domain methods below (or the dedicated commands in
/// public_demo_binding_offer.dart / public_demo_join.dart /
/// public_demo_aggregate.dart) to compute the next value. UI-only concerns
/// (selected tab, dialog visibility, scroll position, the in-progress July
/// summer-bonus confirmation flag) remain widget-local `State` fields —
/// they are not workflow facts.
class PublicDemoWorkflowState {
  /// Safe production construction (WORKFLOW-STATE-1AB FIX3 P1-3):
  /// deliberately has no `assignments` parameter — an arbitrary assignment
  /// roster must never be accepted while constructing an authoritative
  /// workflow root, only produced by [assignOrderedForMay] below, which
  /// computes it from this workflow's own authoritative engineer/applicant
  /// stage facts. Removing `copyWith(assignments:)` alone (FIX1) was
  /// insufficient while this public factory still accepted one directly
  /// (FIX2's residual gap) — it no longer does.
  factory PublicDemoWorkflowState({
    required List<PublicDemoApplicant> applicants,
    required List<PublicDemoEngineerSales> engineers,
  }) => PublicDemoWorkflowState._(
    applicants: List.unmodifiable(applicants),
    engineers: List.unmodifiable(engineers),
    assignments: const [],
    interviewSessions: const [],
    matchingProposals: const [],
    projectInterviewSessions: const [],
    offerCandidates: const [],
  );

  const PublicDemoWorkflowState._({
    required this.applicants,
    required this.engineers,
    required this.assignments,
    required this.interviewSessions,
    required this.matchingProposals,
    required this.projectInterviewSessions,
    required this.offerCandidates,
  });

  /// Public Demo 0.1's starting workflow: the founding engineer team
  /// (unchanged), and **no** pre-seeded applicants.
  ///
  /// CORE-GAMEPLAY Phase 4.5: before this fix, a new game started with
  /// [publicDemoMayApplicants] (`app-01`/`app-02`) already present from
  /// month 4 — an applicant pool the player never generated, merely hidden
  /// from the Sales-tab pipeline UI until `s.month >= 5` (a UI-only gate,
  /// not a generation event). A player who had genuinely not used any
  /// recruitment medium would still see two ready-to-interview candidates
  /// appear the moment May began, with no action of their own behind it.
  /// Recruitment now has exactly one production source of applicants:
  /// [PublicDemoAggregate.recruit] (CORE-GAMEPLAY Phase 2's
  /// [PublicDemoSeededRecruitmentGenerator]) — "使う求人媒体 → 応募者生成" is
  /// the sole normal-play route, and a bare month transition alone can never
  /// add an applicant. [publicDemoMayApplicants]/[publicDemoFreeApplicants]
  /// remain in `public_demo_recruitment.dart`, but only for legacy-save
  /// `fromJson` round-tripping of a save created before this fix, and for
  /// [PublicDemoRecruitmentInterview]'s pre-existing id-only fallback for
  /// those legacy ids — never as a game-start seed.
  factory PublicDemoWorkflowState.initial() => PublicDemoWorkflowState(
    applicants: const [],
    engineers: publicDemoInitialEngineers,
  );

  final List<PublicDemoApplicant> applicants;
  final List<PublicDemoEngineerSales> engineers;
  final List<PublicDemoAssignment> assignments;

  /// In-progress/completed interactive recruitment-interview sessions
  /// (CORE-GAMEPLAY Phase 3), one per applicant who has started the
  /// question-selection step reused from the main game's own
  /// `RecruitmentInterviewSession`/`RecruitmentInterviewEngine`
  /// (`lib/game/models/recruitment_interview.dart`,
  /// `lib/game/engine/recruitment_interview_engine.dart`). This is
  /// deliberately a separate top-level list rather than a field on
  /// [PublicDemoApplicant] itself: that class is locked down to only
  /// unforgeable terminal facts (see its own class doc), never in-progress,
  /// freely-overwritable session state. Additive to the save schema — see
  /// [fromJson]'s backward-compatible default below.
  final List<RecruitmentInterviewSession> interviewSessions;

  /// CORE-GAMEPLAY Phase 5 (Matching Decision Gameplay): at most one
  /// [PublicDemoMatchingProposal] per `engineerId` — see
  /// [withMatchingProposal]. Additive to the save schema, exactly like
  /// [interviewSessions] above — see [fromJson]'s backward-compatible
  /// default.
  final List<PublicDemoMatchingProposal> matchingProposals;

  /// CORE-GAMEPLAY Phase 6 (Project Interview Gameplay): at most one
  /// in-progress/completed [ClientInterviewSession] per `(employeeId,
  /// projectId)` pair (see [projectInterviewSessionFor]/
  /// [startProjectInterviewSession]) — the interactive project interview
  /// reused from the main game's own
  /// [ClientInterviewEngine]/[ProjectInterviewEngine]
  /// (`public_demo_project_interview.dart`), exactly like
  /// [interviewSessions] reuses [RecruitmentInterviewEngine]. Additive to
  /// the save schema — see [fromJson]'s backward-compatible default below.
  ///
  /// Issue #257 composite-identity widening: unlike [matchingProposals]
  /// (at most one per `engineerId` alone), many sessions can coexist for
  /// the same engineer as long as each names a different `projectId` —
  /// mirrors [offerCandidates]' own `(engineerId, projectId)` identity.
  /// Every entry already carried its own `projectId` even before this
  /// widening (see [ClientInterviewSession.projectId]), so no save-schema
  /// migration is needed: only the in-memory "at most one per employee"
  /// invariant this list's own production callers used to enforce has been
  /// relaxed to "at most one per `(employeeId, projectId)` pair".
  final List<ClientInterviewSession> projectInterviewSessions;

  /// Issue #245 Finding #4, Phase 1a (Domain Foundation): at most one
  /// [PublicDemoOfferCandidate] per `(engineerId, projectId)` pair — see
  /// [offerCandidateFor]/[proposeOfferCandidate]. Unlike [matchingProposals]
  /// (at most one per `engineerId` alone), many candidates can coexist for
  /// the same engineer as long as each names a different project.
  ///
  /// Phase 1a scope only (see `public_demo_offer_candidate.dart`'s own class
  /// doc): purely additive, and not yet read or written by any existing
  /// production transition below — [PublicDemoEngineerSales.stage],
  /// [matchingProposals], [projectInterviewSessions], and the real
  /// order/assignment authority ([recordOrder], [assignOrderedForMay],
  /// [recoverLateYearAssignment]) remain completely unchanged and are the
  /// sole authority for gameplay in this phase. Additive to the save
  /// schema, exactly like [matchingProposals]/[projectInterviewSessions] —
  /// see [fromJson]'s backward-compatible default and legacy-migration
  /// synthesis below.
  final List<PublicDemoOfferCandidate> offerCandidates;

  /// Complete workflow persistence representation.  This is intentionally
  /// separate from the production constructor: an assignment roster is only
  /// restored from a validated aggregate save, never supplied by gameplay
  /// callers.
  Map<String, dynamic> toJson() => {
    'applicants': applicants.map((applicant) => applicant.toJson()).toList(),
    'engineers': engineers.map((engineer) => engineer.toJson()).toList(),
    'assignments': assignments
        .map((assignment) => assignment.toJson())
        .toList(),
    'interviewSessions': interviewSessions
        .map((session) => session.toJson())
        .toList(),
    'matchingProposals': matchingProposals
        .map((proposal) => proposal.toJson())
        .toList(),
    'projectInterviewSessions': projectInterviewSessions
        .map((session) => session.toJson())
        .toList(),
    'offerCandidates': offerCandidates
        .map((candidate) => candidate.toJson())
        .toList(),
  };

  factory PublicDemoWorkflowState.fromJson(Map<String, dynamic> json) {
    List requiredList(String key) {
      final value = json[key];
      if (value is! List) throw FormatException('Invalid workflow $key');
      return value;
    }

    List<T> decodeList<T>(List raw, T Function(Map<String, dynamic>) decode) =>
        raw.map((entry) {
          if (entry is! Map) {
            throw const FormatException('Invalid workflow entry');
          }
          return decode(entry.cast<String, dynamic>());
        }).toList();

    // Additive field (CORE-GAMEPLAY Phase 3): a save written before this
    // change has no 'interviewSessions' key at all. Absent means "no
    // interactive interview was ever in progress" — an empty list, not a
    // rejected/invalid save — exactly like every applicant that save
    // already carries: their (unrelated) `stage`/records round-trip
    // unmodified regardless of this key's presence.
    final interviewSessionsRaw = json['interviewSessions'];
    if (interviewSessionsRaw != null && interviewSessionsRaw is! List) {
      throw const FormatException('Invalid workflow interviewSessions');
    }

    // Additive field (CORE-GAMEPLAY Phase 5): a save written before this
    // change has no 'matchingProposals' key at all. Absent means "no
    // proposal was ever recorded" — an empty list, not a rejected/invalid
    // save, exactly like [interviewSessions] above.
    final matchingProposalsRaw = json['matchingProposals'];
    if (matchingProposalsRaw != null && matchingProposalsRaw is! List) {
      throw const FormatException('Invalid workflow matchingProposals');
    }

    // Additive field (CORE-GAMEPLAY Phase 6): a save written before this
    // change has no 'projectInterviewSessions' key at all. Absent means "no
    // project interview was ever in progress" — an empty list, not a
    // rejected/invalid save, exactly like [interviewSessions]/
    // [matchingProposals] above.
    final projectInterviewSessionsRaw = json['projectInterviewSessions'];
    if (projectInterviewSessionsRaw != null &&
        projectInterviewSessionsRaw is! List) {
      throw const FormatException(
        'Invalid workflow projectInterviewSessions',
      );
    }

    // Additive field (Issue #245 Finding #4, Phase 1a/1b): a save written
    // before this change has no 'offerCandidates' key at all — absent means
    // "no candidate was ever recorded through the new command path", an
    // empty starting point for reconciliation, never a rejected save.
    //
    // Phase 1b (Production Cutover): whether the key is present or absent,
    // [_reconcileOfferCandidates] now ALWAYS runs below — see its own doc.
    // This replaces Phase 1a's one-shot, key-ABSENCE-gated synthesis
    // (`_synthesizeLegacyOfferCandidates`), which a Codex review on PR #254
    // correctly flagged: since [toJson] always writes a present
    // `offerCandidates` key (even `[]`) from the very first save Phase 1a's
    // own code produced, that gate could never fire again for such a save —
    // "key present" was never actually proof of "fully migrated". Real,
    // repeatable reconciliation against legacy authority is required
    // instead, every time a save is loaded, not merely once.
    final offerCandidatesRaw = json['offerCandidates'];
    if (offerCandidatesRaw != null && offerCandidatesRaw is! List) {
      throw const FormatException('Invalid workflow offerCandidates');
    }

    final engineers = List<PublicDemoEngineerSales>.unmodifiable(
      decodeList(requiredList('engineers'), PublicDemoEngineerSales.fromJson),
    );
    final assignments = List<PublicDemoAssignment>.unmodifiable(
      decodeList(requiredList('assignments'), PublicDemoAssignment.fromJson),
    );
    final applicants = List<PublicDemoApplicant>.unmodifiable(
      decodeList(requiredList('applicants'), PublicDemoApplicant.fromJson),
    );
    final matchingProposals = List<PublicDemoMatchingProposal>.unmodifiable(
      matchingProposalsRaw == null
          ? const <PublicDemoMatchingProposal>[]
          : decodeList(
              matchingProposalsRaw,
              PublicDemoMatchingProposal.fromJson,
            ),
    );

    final decodedOfferCandidates = offerCandidatesRaw == null
        ? const <PublicDemoOfferCandidate>[]
        : decodeList(offerCandidatesRaw, PublicDemoOfferCandidate.fromJson);
    // A malformed/corrupted save can assert a duplicate composite key
    // directly in the raw payload — reject that outright, before
    // reconciliation ever runs on it.
    void checkOfferCandidateInvariants(List<PublicDemoOfferCandidate> list) {
      final keys = list.map((candidate) => candidate.id).toList();
      if (keys.toSet().length != keys.length) {
        throw const FormatException(
          'Duplicate offer candidate (engineerId, projectId) identity',
        );
      }
      final knownEngineerIds = engineers.map((engineer) => engineer.id).toSet();
      if (list.any(
        (candidate) => !knownEngineerIds.contains(candidate.engineerId),
      )) {
        throw const FormatException('Invalid offer candidate engineerId');
      }
    }

    checkOfferCandidateInvariants(decodedOfferCandidates);
    final offerCandidates = _reconcileOfferCandidates(
      existing: decodedOfferCandidates,
      engineers: engineers,
      matchingProposals: matchingProposals,
      assignments: assignments,
      preEntryProjectIds: {
        for (final applicant in applicants)
          if (applicant.preEntryProjectId case final projectId?)
            applicant.id: projectId,
      },
    );
    // Defense in depth: reconciliation is trusted domain code, but the
    // invariant is cheap enough to re-verify on its output too, exactly
    // mirroring how [PublicDemoAggregate._validateForPersistence] re-checks
    // this same invariant one layer up.
    checkOfferCandidateInvariants(offerCandidates);

    return PublicDemoWorkflowState._(
      applicants: applicants,
      engineers: engineers,
      assignments: assignments,
      interviewSessions: List.unmodifiable(
        interviewSessionsRaw == null
            ? const <RecruitmentInterviewSession>[]
            : decodeList(
                interviewSessionsRaw,
                RecruitmentInterviewSession.fromJson,
              ),
      ),
      matchingProposals: matchingProposals,
      projectInterviewSessions: List.unmodifiable(
        projectInterviewSessionsRaw == null
            ? const <ClientInterviewSession>[]
            : decodeList(
                projectInterviewSessionsRaw,
                ClientInterviewSession.fromJson,
              ),
      ),
      offerCandidates: List.unmodifiable(offerCandidates),
    );
  }

  /// Codex Broad Review (PR #269) P1: re-derives every [projectInterviewSessions]
  /// entry's display-only `target`/answer text via [ClientInterviewEngine
  /// .sanitized] — see that method's own doc for exactly what it does and
  /// does not touch (never category/mismatch/quality/vague/completed/
  /// result). [runSeed] is needed because a Public Demo session only ever
  /// keys its [Project] by id, never embeds the [Project] itself —
  /// [PublicDemoSeededProjectGenerator.regenerate] is the same pure,
  /// save-independent `(runSeed, projectId)` resolution every other Phase 6
  /// reader already uses (see [PublicDemoAggregate.projectInterviewCandidateFor]'s
  /// own doc). A session whose id this generator no longer recognizes
  /// (should not happen for a genuine save) is left untouched rather than
  /// dropped. [PublicDemoAggregate.fromJson] is the one production caller,
  /// immediately after loading both halves of the aggregate — the only
  /// place with both [runSeed] and this workflow together.
  PublicDemoWorkflowState withSanitizedProjectInterviewSessions({
    required int runSeed,
  }) {
    if (projectInterviewSessions.isEmpty) return this;
    final sanitized = [
      for (final session in projectInterviewSessions)
        switch (PublicDemoSeededProjectGenerator.regenerate(
          runSeed: runSeed,
          projectId: session.projectId,
        )) {
          final candidate? => ClientInterviewEngine.sanitized(
            session,
            candidate.project,
          ),
          null => session,
        },
    ];
    return _copyWith(projectInterviewSessions: sanitized);
  }

  /// Issue #245 Finding #4, Phase 1b (Production Cutover): the real,
  /// repeatable reconciliation this phase's own task explicitly requires —
  /// replacing Phase 1a's one-shot, key-ABSENCE-gated
  /// `_synthesizeLegacyOfferCandidates` (a Codex review on PR #254 correctly
  /// found "key present" was never actually proof of "fully migrated"; see
  /// git history for that method's own doc explaining exactly why a
  /// per-load re-derivation was tried and reverted at Phase 1a time — this
  /// method is the fix that review called for, landing at the point Phase
  /// 1b actually starts trusting/writing this list for real gameplay).
  ///
  /// Runs unconditionally on every [fromJson] call, over whatever
  /// already-decoded [existing] candidates the raw save carried (`[]` for a
  /// save with no `offerCandidates` key at all). For every engineer whose
  /// [PublicDemoEngineerSales.stage] names a resolvable project (via that
  /// engineer's own [PublicDemoMatchingProposal] when one exists, falling
  /// back to [PublicDemoAssignment.projectId] only when already `ordered`
  /// with no proposal on record — identical resolution to the Phase 1a
  /// synthesis this replaces):
  ///
  /// - No candidate yet for that exact (engineerId, projectId) pair: a fresh
  ///   one is synthesized from legacy authority ([PublicDemoOfferCandidate
  ///   .fromLegacyEngineerState]), exactly as Phase 1a did.
  /// - A candidate already exists for that pair, and legacy authority's own
  ///   stage genuinely outranks it (see [_offerCandidateStageRank]): the
  ///   candidate is upgraded in place ([PublicDemoOfferCandidate
  ///   .upgradeFromLegacy]) — this is the actual fix for the Codex-flagged
  ///   staleness gap (a save whose `offerCandidates` key is present but
  ///   empty/behind a legacy pipeline that kept advancing after that first
  ///   post-Phase-1a save).
  /// - A candidate already exists and is at least as advanced as (or
  ///   [PublicDemoOfferCandidateStage.declined], a deliberate terminal
  ///   candidate-level decision legacy authority knows nothing about and
  ///   must never resurrect): left completely untouched — this is the
  ///   "never rewind, never lose more-advanced state" guarantee.
  /// - Every OTHER candidate this engineer holds, for every other project,
  ///   is left completely untouched regardless — legacy authority is a
  ///   single scalar and can only ever speak to the ONE project it
  ///   currently/finally resolves to; every sibling candidate for a
  ///   different project is exactly the multi-candidate state this whole
  ///   Finding exists to preserve.
  /// - If the reconciled/synthesized candidate for that one resolved project
  ///   is now [PublicDemoOfferCandidateStage.ordered], every OTHER live
  ///   sibling candidate for the same engineer is atomically declined too —
  ///   the same real-world fact [recordOfferCandidateOrder] itself encodes
  ///   (an engineer can only ever be genuinely ordered for one project), so
  ///   a legacy `ordered` engineer reconciled for the first time can never
  ///   leave a contradictory "ordered + still-live sibling" candidate state
  ///   behind.
  ///
  /// Deliberately does not run over [existing] entries whose engineer no
  /// longer resolves a legacy project at all (`waiting`/`skillSheet`/
  /// `selling`, or an `ordered` engineer since released back to `waiting` by
  /// [endAssignment]) — those candidates are historical facts about a
  /// concluded pipeline (e.g. an already-`ordered` candidate for an
  /// assignment that has since ended), never invalidated by the engineer's
  /// current, unrelated state.
  ///
  /// Idempotent by construction: a second call over this method's own
  /// output finds every resolvable candidate already at least as advanced
  /// as legacy authority (upgrade is a no-op) and every sibling already
  /// declined (decline is a no-op) — see
  /// `test/game/public_demo/public_demo_parallel_sales_phase1b_test.dart`
  /// for the direct save → load → reconcile → save → reload proof.
  static List<PublicDemoOfferCandidate> _reconcileOfferCandidates({
    required List<PublicDemoOfferCandidate> existing,
    required List<PublicDemoEngineerSales> engineers,
    required List<PublicDemoMatchingProposal> matchingProposals,
    required List<PublicDemoAssignment> assignments,
    required Map<String, String> preEntryProjectIds,
  }) {
    final result = <PublicDemoOfferCandidate>[...existing];

    for (final engineer in engineers) {
      final legacyStage = _legacyOfferCandidateStageFor(engineer.stage);
      if (legacyStage == null) continue;
      final proposal = matchingProposals
          .where((candidate) => candidate.engineerId == engineer.id)
          .firstOrNull;
      final projectId =
          proposal?.projectId ??
          (engineer.stage == PublicDemoSalesStage.ordered
              ? assignments
                    .where((assignment) => assignment.engineerId == engineer.id)
                    .firstOrNull
                    ?.projectId
              : null);
      if (projectId == null) continue;
      // 入社前提案で決まった案件（2026-12-27）は、客先面談のオファーではない.
      // 読み込みのたびに、していない面談の記録を作らない.
      if (proposal == null && preEntryProjectIds[engineer.id] == projectId) {
        continue;
      }

      final index = result.indexWhere(
        (candidate) =>
            candidate.engineerId == engineer.id &&
            candidate.projectId == projectId,
      );
      if (index < 0) {
        result.add(
          _offerCandidateFromLegacy(
            engineer: engineer,
            projectId: projectId,
            proposedMonth: proposal?.decidedMonth ?? 0,
            legacyStage: legacyStage,
          ),
        );
      } else {
        final current = result[index];
        if (current.stage != PublicDemoOfferCandidateStage.declined &&
            _offerCandidateStageRank(legacyStage) >
                _offerCandidateStageRank(current.stage)) {
          result[index] = current.upgradeFromLegacy(
            stage: legacyStage,
            partnerScore: _legacyOfferCandidatePartnerScore(engineer, legacyStage),
            clientScore: _legacyOfferCandidateClientScore(engineer, legacyStage),
            hasGenuineInterviewRecord: _legacyOfferCandidateHasRecord(
              engineer,
              legacyStage,
            ),
          );
        }
      }

      final resolvedIndex = result.indexWhere(
        (candidate) =>
            candidate.engineerId == engineer.id &&
            candidate.projectId == projectId,
      );
      if (resolvedIndex >= 0 &&
          result[resolvedIndex].stage == PublicDemoOfferCandidateStage.ordered) {
        for (var i = 0; i < result.length; i++) {
          final sibling = result[i];
          if (sibling.engineerId == engineer.id &&
              sibling.projectId != projectId &&
              _isLiveOfferCandidateStage(sibling.stage)) {
            result[i] = sibling.decline();
          }
        }
      }
    }
    return result;
  }

  /// The [PublicDemoOfferCandidateStage] legacy authority's own
  /// [PublicDemoSalesStage] maps to for reconciliation purposes — `null` for
  /// `waiting`/`skillSheet`/`selling`, which commit to no project identity
  /// yet (there is nothing a candidate could represent). Every other stage
  /// mirrors 1:1, exactly as [PublicDemoOfferCandidateStage]'s own class doc
  /// says it always does.
  static PublicDemoOfferCandidateStage? _legacyOfferCandidateStageFor(
    PublicDemoSalesStage stage,
  ) => switch (stage) {
    PublicDemoSalesStage.waiting ||
    PublicDemoSalesStage.skillSheet ||
    PublicDemoSalesStage.selling => null,
    PublicDemoSalesStage.introduced => PublicDemoOfferCandidateStage.proposed,
    PublicDemoSalesStage.partnerInterviewFailed =>
      PublicDemoOfferCandidateStage.partnerInterviewFailed,
    PublicDemoSalesStage.partnerInterviewPassed =>
      PublicDemoOfferCandidateStage.partnerInterviewPassed,
    PublicDemoSalesStage.clientInterviewFailed =>
      PublicDemoOfferCandidateStage.clientInterviewFailed,
    PublicDemoSalesStage.clientInterviewPassed =>
      PublicDemoOfferCandidateStage.clientInterviewPassed,
    PublicDemoSalesStage.ordered => PublicDemoOfferCandidateStage.ordered,
  };

  static bool _legacyOfferCandidateHasRecord(
    PublicDemoEngineerSales engineer,
    PublicDemoOfferCandidateStage legacyStage,
  ) =>
      (legacyStage == PublicDemoOfferCandidateStage.clientInterviewPassed ||
          legacyStage == PublicDemoOfferCandidateStage.ordered) &&
      engineer.hasGenuineInterviewRecord;

  static int? _legacyOfferCandidatePartnerScore(
    PublicDemoEngineerSales engineer,
    PublicDemoOfferCandidateStage legacyStage,
  ) =>
      legacyStage == PublicDemoOfferCandidateStage.partnerInterviewPassed ||
          legacyStage == PublicDemoOfferCandidateStage.partnerInterviewFailed
      ? engineer.lastInterviewScore
      : null;

  static int? _legacyOfferCandidateClientScore(
    PublicDemoEngineerSales engineer,
    PublicDemoOfferCandidateStage legacyStage,
  ) =>
      legacyStage == PublicDemoOfferCandidateStage.clientInterviewPassed ||
          legacyStage == PublicDemoOfferCandidateStage.clientInterviewFailed ||
          legacyStage == PublicDemoOfferCandidateStage.ordered
      ? engineer.lastInterviewScore
      : null;

  /// Builds a brand-new [PublicDemoOfferCandidate] for (`engineer.id`,
  /// [projectId]) directly at legacy authority's own current stage/score/
  /// record — the shared derivation both [_reconcileOfferCandidates] (a
  /// missing candidate for a resolvable legacy project) and
  /// [withMatchingProposal] (a fresh candidate for an engineer whose coarse
  /// [PublicDemoSalesStage] already outranks the bare
  /// [PublicDemoOfferCandidateStage.proposed] entry point — e.g. a genuine
  /// partner-interview pass minted through the legacy, project-agnostic
  /// [recordEngineerInterviewResult] path *before* this exact project was
  /// ever proposed) use, so a freshly-visible candidate is never left
  /// transiently behind the very engineer it belongs to. When [legacyStage]
  /// is itself [PublicDemoOfferCandidateStage.proposed] (the common case —
  /// no partner interview has happened yet), every derived score/record is
  /// `null`/`false`, making this produce the exact same result as
  /// [PublicDemoOfferCandidate.propose].
  static PublicDemoOfferCandidate _offerCandidateFromLegacy({
    required PublicDemoEngineerSales engineer,
    required String projectId,
    required int proposedMonth,
    required PublicDemoOfferCandidateStage legacyStage,
  }) => PublicDemoOfferCandidate.fromLegacyEngineerState(
    engineerId: engineer.id,
    projectId: projectId,
    proposedMonth: proposedMonth,
    stage: legacyStage,
    partnerScore: _legacyOfferCandidatePartnerScore(engineer, legacyStage),
    clientScore: _legacyOfferCandidateClientScore(engineer, legacyStage),
    hasGenuineInterviewRecord: _legacyOfferCandidateHasRecord(
      engineer,
      legacyStage,
    ),
  );

  /// Total order over the "in-progress" [PublicDemoOfferCandidateStage]
  /// values used only to compare legacy authority's stage against an
  /// existing candidate's own stage during reconciliation — never used for
  /// any other purpose. `partnerInterviewFailed`/`partnerInterviewPassed`
  /// rank equally (both mean "the partner leg has concluded"), likewise
  /// `clientInterviewFailed`/`clientInterviewPassed` — a pass/fail retry
  /// loop at the same leg must never be treated as "legacy is behind" or
  /// "legacy is ahead" of the other outcome for that same leg.
  /// [PublicDemoOfferCandidateStage.declined] has no legacy equivalent and
  /// is handled separately (skipped entirely) by
  /// [_reconcileOfferCandidates] — its rank here is never consulted.
  static int _offerCandidateStageRank(PublicDemoOfferCandidateStage stage) =>
      switch (stage) {
        PublicDemoOfferCandidateStage.proposed => 0,
        PublicDemoOfferCandidateStage.partnerInterviewFailed => 1,
        PublicDemoOfferCandidateStage.partnerInterviewPassed => 1,
        PublicDemoOfferCandidateStage.clientInterviewFailed => 2,
        PublicDemoOfferCandidateStage.clientInterviewPassed => 2,
        PublicDemoOfferCandidateStage.ordered => 3,
        PublicDemoOfferCandidateStage.declined => -1,
      };

  /// "Live" here means the exact same set [recordOfferCandidateOrder] itself
  /// auto-declines siblings against — a competing candidate still in play,
  /// never one already concluded (failed) or already terminal
  /// (ordered/declined).
  static bool _isLiveOfferCandidateStage(PublicDemoOfferCandidateStage stage) =>
      stage == PublicDemoOfferCandidateStage.proposed ||
      stage == PublicDemoOfferCandidateStage.partnerInterviewPassed ||
      stage == PublicDemoOfferCandidateStage.clientInterviewPassed;

  // WORKFLOW-STATE-1AB FIX4 P1-2: the FIX3 `.restore(...)` reconstruction
  // factory (applicants/engineers/assignments accepted verbatim) was itself
  // still a PUBLIC production-reachable API — commenting it "restore-only"
  // did not actually stop a caller from calling it to inject a fabricated
  // assignment roster. It has been removed entirely, along with the public
  // `copyWith(applicants:, engineers:)` this file used to expose (WORKFLOW-
  // STATE-1AB FIX2 P1-3's own doc comment already noted `assignments` was
  // deliberately absent from it, but the method itself remaining public
  // still let a caller wholesale-replace the applicant/engineer lists,
  // which is enough to omit/duplicate/reorder existing entries). Every
  // caller outside this file must now go through the named, field-specific
  // methods below (`withGeneratedApplicants`, `joinAndKeepOnly`,
  // `withJoinedEngineers`, the named engineer/applicant stage-transition
  // methods (WORKFLOW-STATE-1AB FIX5/FIX6 P1 — see their own section
  // docs), `withAssignmentUpdate`, `assignOrderedForMay`) — [_copyWith] is
  // private, used only by them.
  //
  // WORKFLOW-STATE-1AB FIX6 P1: `withEngineer`/`withApplicant` themselves
  // were PUBLIC generic callback mutators — `workflow.withEngineer(id, (e)
  // => e.copyWith(stage: ordered, lastInterviewScore: 80))` (independent
  // review's confirmed Attack A) could set any authoritative fact on any
  // entity with no precondition check at all, entirely independent of
  // which specific closures this file's own transitions happened to pass
  // it. Both are now private (`_withEngineer`/`_withApplicant`) — every
  // caller outside this file goes through the named transitions below
  // instead, none of which accepts a caller-supplied closure or a whole
  // caller-supplied entity value.
  // There is no test-fixture escape hatch here any more either: test
  // fixtures needing a specific workflow now build it by chaining these
  // same real methods, exactly as production code does.
  PublicDemoWorkflowState _copyWith({
    List<PublicDemoApplicant>? applicants,
    List<PublicDemoEngineerSales>? engineers,
    List<PublicDemoAssignment>? assignments,
    List<RecruitmentInterviewSession>? interviewSessions,
    List<PublicDemoMatchingProposal>? matchingProposals,
    List<ClientInterviewSession>? projectInterviewSessions,
    List<PublicDemoOfferCandidate>? offerCandidates,
  }) => PublicDemoWorkflowState._(
    applicants: List.unmodifiable(applicants ?? this.applicants),
    engineers: List.unmodifiable(engineers ?? this.engineers),
    assignments: List.unmodifiable(assignments ?? this.assignments),
    interviewSessions: List.unmodifiable(
      interviewSessions ?? this.interviewSessions,
    ),
    matchingProposals: List.unmodifiable(
      matchingProposals ?? this.matchingProposals,
    ),
    projectInterviewSessions: List.unmodifiable(
      projectInterviewSessions ?? this.projectInterviewSessions,
    ),
    offerCandidates: List.unmodifiable(
      offerCandidates ?? this.offerCandidates,
    ),
  );

  // ---------------------------------------------------------------------
  // Applicants
  // ---------------------------------------------------------------------

  /// 社員エディット（2026-12-18）: [engineerId] の名前を書き換える。社員・
  /// （同じ id の）応募者・契約の名前だけを変え、段階・契約・日付などは
  /// 何も変えない。名前の付いた人がいなければ何もしない.
  PublicDemoWorkflowState withPersonRenamed(String engineerId, String name) {
    if (!engineers.any((e) => e.id == engineerId && e.name != name) &&
        !applicants.any((a) => a.id == engineerId && a.name != name)) {
      return this;
    }
    return _copyWith(
      applicants: [
        for (final a in applicants)
          // 名前を変えても性別は変えない（前のセーブで記録がない人は、
          // 変える前の名前で決まった性別を残す）.
          if (a.id == engineerId)
            a.copyWith(name: name, gender: a.effectiveGender)
          else
            a,
      ],
      engineers: [
        for (final e in engineers)
          if (e.id == engineerId) e.copyWith(name: name) else e,
      ],
      assignments: [
        for (final a in assignments)
          if (a.engineerId == engineerId) a.renamed(name) else a,
      ],
    );
  }

  /// Replaces the applicant identified by [applicantId] using [update].
  /// A missing id is a no-op — every call site already has the applicant's
  /// current record in hand, so a missing id would indicate a caller bug
  /// rather than a real workflow event.
  ///
  /// Private to this file (WORKFLOW-STATE-1AB FIX6 P1): a caller-supplied
  /// [update] closure could set any authoritative fact — `stage`,
  /// `lastInterviewScore`/`interviewRecord` on the engineer side — with no
  /// precondition check at all. Every caller outside this file goes
  /// through the named, precondition-gated transitions below instead.
  PublicDemoWorkflowState _withApplicant(
    String applicantId,
    PublicDemoApplicant Function(PublicDemoApplicant applicant) update,
  ) => _copyWith(
    applicants: [
      for (final applicant in applicants)
        if (applicant.id == applicantId) update(applicant) else applicant,
    ],
  );

  // ---------------------------------------------------------------------
  // Applicant pre-entry pipeline transitions (WORKFLOW-STATE-1AB FIX5 P1):
  // `withApplicantStage(applicantId, stage)` let the caller pick the
  // resulting stage directly — including `juneOrdered`, the exact stage
  // assignOrderedForMay reads to build an assignment. It is gone. Each
  // method below is a specific, named pre-entry event with its own
  // required current-stage precondition; an applicant not currently at
  // that stage is unchanged. `juneOrdered` is reachable only via
  // [recordJuneOrder], which requires `preEntryClientPassed` — itself
  // reachable only through this same validated chain, starting from a
  // genuine `offerAccepted` (minted only by [PublicDemoOfferAcceptance
  // .accept], which itself requires the genuine [PublicDemoInterviewRecord]
  // only [PublicDemoAggregate.completeInterview] can mint). There is no
  // path from `applied` to `juneOrdered` that skips any of these.
  //
  // Issue #241 FIRST-FUN-YEAR Recruitment Flow / Next Action Clarity
  // (Fresh Audit finding): every transition below additionally requires
  // `!applicant.hasJoined`. [PublicDemoApplicant.join] can mint a
  // [PublicDemoApplicant.hasJoined]-backing record for an applicant who is
  // still genuinely mid-pre-entry-pipeline (accepted an offer, started
  // pre-entry sales, but had not yet reached `juneOrdered` by the time
  // their own [PublicDemoBindingOffer.fiscalCloseId] month closes) — the
  // pre-entry pipeline itself has no month boundary, but a month-end close
  // does, and [join] only requires a valid, fiscal-close-matching offer,
  // never a completed pre-entry chain. Before this guard, such an
  // already-employed applicant could still be walked further through
  // pre-entry sales stages (`beginPreEntrySelling`, `introducePreEntryProject`,
  // ..., even all the way to a second `juneOrdered`) purely because their
  // `stage` had not moved — even though they are already a real employee
  // in [engineers], reachable via completely different (Employee tab)
  // authority. Once genuinely joined, no pre-entry-pipeline transition is
  // ever the correct next step for that applicant again; every caller
  // (production and test) that reaches these methods post-join now
  // no-ops, exactly like reaching them from any other invalid `stage`.
  // ---------------------------------------------------------------------

  PublicDemoWorkflowState reviewResume(String applicantId) =>
      _transitionApplicantStage(
        applicantId,
        from: const {PublicDemoApplicantStage.applied},
        to: PublicDemoApplicantStage.resumeReviewed,
      );

  /// Inexperienced hires (`!canEnterPreJoinSales`) do not participate in
  /// pre-join sales at all (see [PublicDemoApplicant.canEnterPreJoinSales])
  /// — checked here, not just by the widget deciding which button to show.
  PublicDemoWorkflowState beginPreEntrySkillSheet(String applicantId) =>
      _withApplicant(
        applicantId,
        (applicant) =>
            applicant.stage == PublicDemoApplicantStage.offerAccepted &&
                applicant.canEnterPreJoinSales &&
                !applicant.hasJoined
            ? applicant.copyWith(
                stage: PublicDemoApplicantStage.preEntrySkillSheet,
              )
            : applicant,
      );

  PublicDemoWorkflowState beginPreEntrySelling(String applicantId) =>
      _transitionApplicantStage(
        applicantId,
        from: const {PublicDemoApplicantStage.preEntrySkillSheet},
        to: PublicDemoApplicantStage.preEntrySelling,
      );

  /// 入社前の提案で、出す案件・単価を決める。受注（`juneOrdered`）や見送りの
  /// あとは変えられない。値は [PublicDemoAggregate.selectPreEntryProject] が
  /// 案件から求める（呼び出し側の言い値は通さない）.
  PublicDemoWorkflowState choosePreEntryProject(
    String applicantId, {
    required String projectId,
    required int monthlyRate,
    required bool unexperienced,
  }) => _withApplicant(
    applicantId,
    (applicant) =>
        preEntryChoosableStages.contains(applicant.stage) &&
            !applicant.hasJoined
        ? applicant.copyWith(
            preEntryProjectId: projectId,
            preEntryMonthlyRate: monthlyRate,
            preEntryUnexperienced: unexperienced,
          )
        : applicant,
  );

  static const Set<PublicDemoApplicantStage> preEntryChoosableStages = {
    PublicDemoApplicantStage.offerAccepted,
    PublicDemoApplicantStage.preEntrySkillSheet,
    PublicDemoApplicantStage.preEntrySelling,
    PublicDemoApplicantStage.preEntryIntroduced,
    PublicDemoApplicantStage.preEntryPartnerPassed,
    PublicDemoApplicantStage.preEntryClientPassed,
  };

  PublicDemoWorkflowState introducePreEntryProject(String applicantId) =>
      _transitionApplicantStage(
        applicantId,
        from: const {PublicDemoApplicantStage.preEntrySelling},
        to: PublicDemoApplicantStage.preEntryIntroduced,
      );

  /// The only production way an applicant reaches `juneOrdered`. See this
  /// section's class doc above for why that makes it unreachable without a
  /// genuine offer/interview/pre-entry-interview chain.
  PublicDemoWorkflowState recordJuneOrder(String applicantId) => _withApplicant(
    applicantId,
    (applicant) =>
        applicant.stage == PublicDemoApplicantStage.preEntryClientPassed &&
            !applicant.hasJoined
        ? applicant.copyWith(
            stage: PublicDemoApplicantStage.juneOrdered,
          )
        : applicant,
  );

  PublicDemoWorkflowState _transitionApplicantStage(
    String applicantId, {
    required Set<PublicDemoApplicantStage> from,
    required PublicDemoApplicantStage to,
  }) => _withApplicant(
    applicantId,
    (applicant) => from.contains(applicant.stage) && !applicant.hasJoined
        ? applicant.copyWith(stage: to)
        : applicant,
  );

  /// Records a genuine interview completion for [applicantId]
  /// (WORKFLOW-STATE-1AB FIX6 P1, moved out of
  /// `PublicDemoAggregate.completeInterview` so that file no longer needs
  /// the now-private [_withApplicant] directly). [proof] must come from
  /// [PublicDemoState.useSalesSlotForInterview] actually consuming a slot
  /// on this exact call — only [PublicDemoAggregate.completeInterview] can
  /// supply one. Delegates to [PublicDemoApplicant.completeInterview],
  /// which is itself idempotent.
  PublicDemoWorkflowState recordInterviewCompletion(
    String applicantId,
    PublicDemoSalesSlotConsumptionProof proof,
  ) => _withApplicant(
    applicantId,
    (applicant) => applicant.completeInterview(proof),
  );

  /// The single sanctioned way to decline an applicant, wiring up the
  /// `PublicDemoApplicantStage.rejected` value that has existed on the enum
  /// since WORKFLOW-STATE-1. Originally (CORE-GAMEPLAY Phase 3) reachable
  /// only after the interactive interview; SES First Fun Quarter Mission
  /// Phase 4 (Document Screening) widens the precondition to also allow a
  /// pre-interview "書類選考で見送る" decision straight from
  /// `resumeReviewed` — the applicant has been reviewed (SkillSheet/résumé
  /// seen) but never interviewed. A no-op unless the applicant is currently
  /// at one of those two stages — in particular, an applicant who already
  /// has a [PublicDemoApplicant.bindingOffer] or a decided
  /// [PublicDemoApplicantStage.offerDeclined] can never be rejected
  /// retroactively through this method, and (per [_transitionApplicantStage]'s
  /// own `from.contains` check) an already-`rejected` applicant is
  /// unaffected by a second call — reject is idempotent from either
  /// precondition stage.
  PublicDemoWorkflowState rejectApplicant(String applicantId) =>
      _transitionApplicantStage(
        applicantId,
        from: const {
          PublicDemoApplicantStage.resumeReviewed,
          PublicDemoApplicantStage.interviewed,
        },
        to: PublicDemoApplicantStage.rejected,
      );

  /// AI Replay Audit #3 P1-1 backward-compatibility fix: marks
  /// [applicantId]'s [PublicDemoApplicant.qaEvaluationApplies] `true` —
  /// called only by [PublicDemoAggregate.concludeInterviewSession], the
  /// instant a session is decided `hired`, so that (and only that) decision
  /// is gated on the real, Q&A-derived evaluation going forward. Idempotent
  /// (a no-op once already `true`) and never reachable from outside this
  /// file's sanctioned callers — see [qaEvaluationApplies]'s own doc for why
  /// this must never be set any other way, and never reset back to `false`.
  PublicDemoWorkflowState markInterviewEvaluationApplied(
    String applicantId,
  ) => _withApplicant(
    applicantId,
    (applicant) => applicant.qaEvaluationApplies
        ? applicant
        : applicant.copyWith(qaEvaluationApplies: true),
  );

  // ---------------------------------------------------------------------
  // Interactive recruitment-interview sessions (CORE-GAMEPLAY Phase 3)
  // ---------------------------------------------------------------------

  /// Appends [session] as the interview session for its own
  /// [RecruitmentInterviewSession.applicantId] — a no-op if a session for
  /// that applicant already exists (starting one is otherwise idempotent,
  /// matching [PublicDemoApplicant.completeInterview]'s own idempotency
  /// convention), so a caller can always call this unconditionally before
  /// opening the interview UI without double-appending on a resumed session.
  PublicDemoWorkflowState startInterviewSession(
    RecruitmentInterviewSession session,
  ) {
    if (interviewSessions.any(
      (existing) => existing.applicantId == session.applicantId,
    )) {
      return this;
    }
    return _copyWith(interviewSessions: [...interviewSessions, session]);
  }

  /// Replaces the active (not yet [RecruitmentInterviewSession.completed])
  /// session for [applicantId] with [update]'s result. A no-op when no such
  /// session exists — every real call site (asking a question, answering
  /// the reverse question, concluding the interview) only ever follows a
  /// successful [startInterviewSession], exactly mirroring
  /// [_withApplicant]'s own "missing id is a caller bug, not a real
  /// workflow event" contract.
  PublicDemoWorkflowState updateInterviewSession(
    String applicantId,
    RecruitmentInterviewSession Function(RecruitmentInterviewSession session)
    update,
  ) {
    final index = interviewSessions.indexWhere(
      (session) => session.applicantId == applicantId && !session.completed,
    );
    if (index < 0) return this;
    final next = [...interviewSessions];
    next[index] = update(next[index]);
    return _copyWith(interviewSessions: next);
  }

  /// Records the pre-entry partner-interview outcome for one applicant
  /// (WORKFLOW-STATE-1AB FIX6 P1, moved out of
  /// `PublicDemoAggregate.recordPreEntryPartnerInterviewResult`). A no-op
  /// unless the applicant is currently at `preEntryIntroduced` and has not
  /// already joined (Issue #241 — see the pre-entry-pipeline section doc
  /// above for why [PublicDemoApplicant.hasJoined] must gate this too, not
  /// just `stage`). Derives
  /// pass/fail itself from the applicant's own
  /// [PublicDemoApplicant.salesSkillFit] — never from a caller-supplied
  /// stage. Sales-slot consumption is decided by the caller
  /// (`PublicDemoAggregate`, which owns [PublicDemoState]); this method
  /// only ever changes [applicants].
  PublicDemoWorkflowState recordPreEntryPartnerInterviewResult(
    String applicantId,
  ) {
    final applicant = applicants
        .where((candidate) => candidate.id == applicantId)
        .firstOrNull;
    if (applicant == null ||
        applicant.stage != PublicDemoApplicantStage.preEntryIntroduced ||
        applicant.hasJoined) {
      return this;
    }
    final nextStage = applicant.preEntryScore >= preEntryPassScore
        ? PublicDemoApplicantStage.preEntryPartnerPassed
        : PublicDemoApplicantStage.preEntryPartnerFailed;
    return _withApplicant(
      applicantId,
      (candidate) => candidate.copyWith(stage: nextStage),
    );
  }

  /// 入社前の営業の合格点（上位会社面談・客先面談とも）。判断シート・結果の
  /// 画面・判定が同じ値を見る（2026-12-25: シートは65点、結果は60点と出ていた）.
  static const int preEntryPassScore = 65;

  /// Records the pre-entry client-interview outcome for one applicant
  /// (WORKFLOW-STATE-1AB FIX6 P1, moved out of
  /// `PublicDemoAggregate.recordPreEntryClientInterviewResult`). A no-op
  /// unless the applicant is currently at `preEntryPartnerPassed` and has
  /// not already joined (Issue #241 — same [PublicDemoApplicant.hasJoined]
  /// guard as [recordPreEntryPartnerInterviewResult]). Derives
  /// pass/fail itself from the applicant's own
  /// [PublicDemoApplicant.salesSkillFit] — never from a caller-supplied
  /// stage. Matches the pre-cutover widget's own `ci()` handler: no sales
  /// slot is consumed for this interview.
  PublicDemoWorkflowState recordPreEntryClientInterviewResult(
    String applicantId,
  ) {
    final applicant = applicants
        .where((candidate) => candidate.id == applicantId)
        .firstOrNull;
    if (applicant == null ||
        applicant.stage != PublicDemoApplicantStage.preEntryPartnerPassed ||
        applicant.hasJoined) {
      return this;
    }
    final nextStage = applicant.preEntryScore >= preEntryPassScore
        ? PublicDemoApplicantStage.preEntryClientPassed
        : PublicDemoApplicantStage.preEntryClientFailed;
    return _withApplicant(
      applicantId,
      (candidate) => candidate.copyWith(stage: nextStage),
    );
  }

  /// The single sanctioned way to decide a raise for [applicantId]
  /// (POST-12MONTH-1-FIX1 P1-1, moved out of
  /// `PublicDemoAggregate.applyRaiseDecision`), via
  /// [PublicDemoRaiseTransaction]. [state] is read-only context (the
  /// fiscal-year-completion guard) — a value, not an identity, so passing
  /// it does not let a caller fabricate applicant identity/facts; the
  /// applicant transformed is always the genuine current one this
  /// workflow already holds for [applicantId], read internally, never a
  /// caller-supplied entity.
  PublicDemoWorkflowState applyRaiseDecision(
    String applicantId, {
    required PublicDemoState state,
    required int decisionMonth,
    required int week,
    required PublicDemoRaiseDecision decision,
  }) => _withApplicant(
    applicantId,
    (applicant) => const PublicDemoRaiseTransaction()
        .execute(
          state: state,
          applicant: applicant,
          decisionMonth: decisionMonth,
          week: week,
          decision: decision,
        )
        .applicant,
  );

  /// Appends newly generated applicants (JOB-2/3, now atomic via
  /// `PublicDemoAggregate.recruit` in public_demo_aggregate.dart), skipping
  /// any id already present — mirrors the dedup the widget used to do
  /// inline.
  PublicDemoWorkflowState withGeneratedApplicants(
    List<PublicDemoApplicant> generated,
  ) {
    final existingIds = applicants.map((applicant) => applicant.id).toSet();
    return _copyWith(
      applicants: [
        ...applicants,
        for (final applicant in generated)
          if (existingIds.add(applicant.id)) applicant,
      ],
    );
  }

  /// The single sanctioned way to accept a salary offer for one applicant
  /// (WORKFLOW-STATE-1 §11). Delegates to [PublicDemoOfferAcceptance.accept]
  /// so the [PublicDemoBindingOffer] it may mint stays this file's only
  /// caller of that command.
  PublicDemoWorkflowState acceptOffer({
    required String applicantId,
    required PublicDemoSalaryOffer offer,
    required PublicDemoFiscalCloseId fiscalCloseId,
  }) => _withApplicant(
    applicantId,
    (applicant) => PublicDemoOfferAcceptance.accept(
      applicant: applicant,
      offer: offer,
      fiscalCloseId: fiscalCloseId,
    ).applicant,
  );

  /// Joins every applicant in [applicantIds] (WORKFLOW-STATE-1 §12) via
  /// [PublicDemoJoinTransaction], then replaces the applicant list with
  /// exactly that (now-joined-where-eligible) subset, in [applicantIds]
  /// order. This intentionally reproduces the pre-cutover May behavior,
  /// where only applicants who had accepted an offer remained visible past
  /// the May-to-June transition — applicants who were rejected, declined, or
  /// never made it past interview are dropped from the roster at that point,
  /// exactly as before.
  ///
  /// WORKFLOW-STATE-1AB FIX5 P1: [PublicDemoJoinTransaction.join] returns
  /// the *unchanged* applicant on failure (no BindingOffer, wrong
  /// applicant, stale fiscal close, ...) — so a join failure here
  /// deliberately does not clear whatever `stage` the applicant already
  /// carried (e.g. `juneOrdered`). That is safe only because
  /// [assignOrderedForMay] no longer trusts `stage` alone either: it also
  /// requires [PublicDemoApplicant.hasJoined], which a failed join here
  /// never sets. A join failure therefore can never reach an assignment,
  /// regardless of which `stage` employment authority left behind.
  PublicDemoWorkflowState joinAndKeepOnly({
    required List<String> applicantIds,
    required int week,
    required PublicDemoFiscalCloseId currentFiscalCloseId,
  }) {
    final byId = {for (final applicant in applicants) applicant.id: applicant};
    const transaction = PublicDemoJoinTransaction();
    final kept = <PublicDemoApplicant>[
      for (final id in applicantIds)
        if (byId[id] case final applicant?)
          transaction
              .join(
                applicant: applicant,
                week: week,
                currentFiscalCloseId: currentFiscalCloseId,
              )
              .applicant,
    ];
    return _copyWith(applicants: kept);
  }

  /// Joins every applicant with a genuinely accepted offer for
  /// [currentFiscalCloseId] via [PublicDemoJoinTransaction] (Issue #221
  /// FIRST-FUN-YEAR: generalizes [joinAndKeepOnly]'s join step beyond May).
  ///
  /// Unlike [joinAndKeepOnly], this never prunes [applicants] down to the
  /// accepted subset — that pruning was a one-time founding-cohort cutoff
  /// specific to the May-to-June transition. Recruitment keeps running
  /// every month from June onward ([PublicDemoAggregate.recruit] has no
  /// month ceiling), so applicants still mid-pipeline — applied,
  /// interviewing, rejected, or awaiting a later offer — must remain in
  /// [applicants] untouched, not be dropped the way May's cohort cutoff
  /// drops them.
  ///
  /// Safe to call at every month-end close, including repeatedly: each
  /// applicant is passed through [PublicDemoJoinTransaction.join]
  /// independently, which itself is a no-op for anyone already joined,
  /// never offered, declined, or whose offer belongs to a different fiscal
  /// close — so re-processing an already-joined cohort at a later month's
  /// close (or a retried close) never double-joins anyone.
  PublicDemoWorkflowState joinAcceptedForFiscalClose({
    required int week,
    required PublicDemoFiscalCloseId currentFiscalCloseId,
  }) {
    const transaction = PublicDemoJoinTransaction();
    final updated = [
      for (final applicant in applicants)
        transaction
            .join(
              applicant: applicant,
              week: week,
              currentFiscalCloseId: currentFiscalCloseId,
            )
            .applicant,
    ];
    return _copyWith(applicants: updated);
  }

  /// Appends a real assignment for every applicant in [newlyJoined] who
  /// joined this close with an already-won pre-entry order
  /// ([PublicDemoApplicantStage.juneOrdered]) — the exact same
  /// authoritative template [assignOrderedForMay]'s own `juneOrdered`
  /// branch already uses for May's cohort, reused here so a June-or-later
  /// hire's already-earned order (a genuine pass through
  /// `beginPreEntrySkillSheet` → `beginPreEntrySelling` →
  /// `introducePreEntryProject` → `recordPreEntryPartnerInterviewResult` →
  /// `recordPreEntryClientInterviewResult` → `recordJuneOrder`) is not
  /// silently discarded into a plain waiting engineer, forcing them to
  /// redo Sales/Matching/interviews from scratch (Issue #221 PR #222
  /// review finding).
  ///
  /// APPEND-only — mirrors [recoverLateYearAssignment]'s own safety
  /// contract, never [assignOrderedForMay]'s wholesale rebuild: every
  /// assignment already on [assignments] for a different `engineerId` is
  /// left completely untouched. Idempotent: an applicant who already has
  /// an assignment entry — a retried close, or one already handled by an
  /// earlier call this same month — is skipped, so this never double-adds
  /// an assignment (and therefore never double-books revenue/payroll)
  /// for the same applicant.
  PublicDemoWorkflowState appendPreEntryOrderAssignments(
    Iterable<PublicDemoApplicant> newlyJoined,
  ) {
    final existingIds = assignments
        .map((assignment) => assignment.engineerId)
        .toSet();
    final additions = [
      for (final applicant in newlyJoined)
        if (applicant.hasJoined &&
            applicant.stage == PublicDemoApplicantStage.juneOrdered &&
            !existingIds.contains(applicant.id))
          // 入社前受注は入社月に稼働へ直結させる（Owner決定 2026-12-21）:
          // 7月からの稼働は「契約が続く（accepted）か、次の案件が決まった
          // （ordered）行」だけが数えられる。入社前に受注した契約は、入社した
          // その月から稼働中なので、この2つを最初から立てておく（立てないと
          // 契約の行はあっても待機のまま、入社月の売上と成長が付かない）.
          _preEntryOrderRow(
            applicant,
            nextOrderStatus: PublicDemoNextOrderStatus.accepted,
            replacementStage: PublicDemoReplacementStage.ordered,
          ),
    ];
    return additions.isEmpty
        ? this
        : _withAssignments([...assignments, ...additions]);
  }

  Iterable<PublicDemoApplicant> get joinedApplicants =>
      applicants.where((applicant) => applicant.hasJoined);

  /// Derived projection — SOURCE OF TRUTH: [applicants] (specifically
  /// [PublicDemoApplicant.hasJoined]). Kept for compatibility with
  /// [PublicDemoState.joinedApplicantIds] (WORKFLOW-STATE-1 §24); nothing
  /// may write back through this getter into [applicants].
  List<String> get joinedApplicantIds =>
      joinedApplicants.map((applicant) => applicant.id).toList();

  // ---------------------------------------------------------------------
  // Engineers (sales pipeline)
  // ---------------------------------------------------------------------

  /// Private to this file (WORKFLOW-STATE-1AB FIX6 P1) for the same reason
  /// [_withApplicant] is — see its doc.
  PublicDemoWorkflowState _withEngineer(
    String engineerId,
    PublicDemoEngineerSales Function(PublicDemoEngineerSales engineer) update,
  ) => _copyWith(
    engineers: [
      for (final engineer in engineers)
        if (engineer.id == engineerId) update(engineer) else engineer,
    ],
  );

  // ---------------------------------------------------------------------
  // Engineer sales-pipeline transitions (WORKFLOW-STATE-1AB FIX5 P1):
  // `withEngineerStage(engineerId, stage)` let the caller pick the
  // resulting stage directly — including `ordered`, the exact stage
  // assignOrderedForMay reads to build an assignment. It is gone. Each
  // method below is a specific, named sales-pipeline event with its own
  // required current-stage precondition, checked before advancing; an
  // engineer not currently at the required stage is unchanged. `ordered`
  // is reachable only via [recordOrder], which requires
  // `clientInterviewPassed` — itself set only by
  // [PublicDemoAggregate.recordEngineerInterviewResult], which derives the
  // pass/fail outcome itself (from the engineer's own interview profile),
  // never from a caller-supplied stage or score. There is no path from
  // `waiting` to `ordered` that skips either interview.
  // ---------------------------------------------------------------------

  PublicDemoWorkflowState startSkillSheetReview(String engineerId) =>
      _transitionEngineerStage(
        engineerId,
        from: const {PublicDemoSalesStage.waiting},
        to: PublicDemoSalesStage.skillSheet,
      );

  /// SES First Fun Quarter Mission Phase 3 (SkillSheet Editing): records
  /// that [engineerId]'s player-facing SkillSheet edit was genuinely saved
  /// — see [PublicDemoEngineerSales.salesProfileEditConfirmed]'s own doc.
  /// Unlike [_transitionEngineerStage]'s named sales-pipeline events, this
  /// never touches `stage` and has no required-current-stage precondition:
  /// editing the sales-facing profile is not itself a pipeline step, only a
  /// fact this method stamps onto whichever engineer the caller (
  /// [PublicDemoAggregate.confirmSkillSheetEdit], the sole production
  /// caller) already resolved. A no-op for an unknown [engineerId].
  PublicDemoWorkflowState confirmSkillSheetEdit(String engineerId) =>
      _withEngineer(
        engineerId,
        (engineer) => engineer.copyWith(salesProfileEditConfirmed: true),
      );

  PublicDemoWorkflowState beginSelling(String engineerId) =>
      _transitionEngineerStage(
        engineerId,
        from: const {
          PublicDemoSalesStage.skillSheet,
          PublicDemoSalesStage.partnerInterviewFailed,
          PublicDemoSalesStage.clientInterviewFailed,
        },
        to: PublicDemoSalesStage.selling,
      );

  /// [engineerId] の提案（matching proposal）だけを外す。合格オファーなどの
  /// 候補は触らない.
  PublicDemoWorkflowState withoutMatchingProposal(String engineerId) =>
      _copyWith(
        matchingProposals: [
          for (final proposal in matchingProposals)
            if (proposal.engineerId != engineerId) proposal,
        ],
      );

  PublicDemoWorkflowState introduceProject(String engineerId) =>
      _transitionEngineerStage(
        engineerId,
        from: const {PublicDemoSalesStage.selling},
        to: PublicDemoSalesStage.introduced,
      );

  /// The only production way an engineer reaches `ordered`. See this
  /// section's class doc above for why that makes it unreachable without a
  /// genuine partner+client interview pass.
  ///
  /// Phase 1b (Production Cutover), Scope D: also candidate-aware, atomic
  /// with the engineer-level transition in the same [_copyWith] call — the
  /// real production entry point ([PublicDemoAggregate.recordOrder]) is the
  /// "既存受注操作を candidate-aware にする" cutover this task requires. The
  /// project ordered is resolved from this engineer's own (locked, per
  /// [withMatchingProposal]'s own doc, once a genuine client-interview pass
  /// occurs) [PublicDemoMatchingProposal] — never a caller-supplied project
  /// id, and never a UI change, since this method's own signature is
  /// unchanged. When that resolves to a genuine
  /// [PublicDemoOfferCandidateStage.clientInterviewPassed] candidate, it is
  /// ordered and every other live sibling candidate for the same engineer is
  /// declined, atomically — the exact same rule
  /// [recordOfferCandidateOrder] itself encodes. A no-op for the candidate
  /// side (engineer-level transition still proceeds) when no project
  /// resolves at all (the legacy, project-agnostic generic-interview path,
  /// unchanged single-project behavior) or no matching candidate exists.
  PublicDemoWorkflowState recordOrder(String engineerId) {
    final engineer = engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage != PublicDemoSalesStage.clientInterviewPassed) {
      return this;
    }
    final projectId = matchingProposalFor(engineerId)?.projectId;
    final target = projectId == null
        ? null
        : offerCandidateFor(engineerId, projectId);
    final canOrderCandidate =
        target != null &&
        target.stage == PublicDemoOfferCandidateStage.clientInterviewPassed &&
        target.hasGenuineInterviewRecord;
    return _copyWith(
      engineers: [
        for (final candidate in engineers)
          if (candidate.id == engineerId)
            candidate.copyWith(stage: PublicDemoSalesStage.ordered)
          else
            candidate,
      ],
      offerCandidates: !canOrderCandidate
          ? offerCandidates
          : [
              for (final candidate in offerCandidates)
                if (candidate.engineerId == engineerId &&
                    candidate.projectId == projectId)
                  candidate.markOrdered()
                else if (candidate.engineerId == engineerId &&
                    _isLiveOfferCandidateStage(candidate.stage))
                  candidate.decline()
                else
                  candidate,
            ],
    );
  }

  /// 合格オファー（Owner決定 2026-12-19）: [engineerId] の客先面談の合格を
  /// 案件ごとの候補に預けて、営業中に戻す.
  PublicDemoWorkflowState parkClientPass(String engineerId) =>
      _withEngineer(engineerId, (e) => e.parkClientPass());

  /// 同: 保持している合格オファー [projectId] を、この人の現在の提案と合格
  /// として戻す。ほかの途中の候補（面談前・上位面談合格）は断る.
  /// 候補が合格・面談記録つきでなければ何もしない.
  PublicDemoWorkflowState resumeClientPass({
    required String engineerId,
    required String projectId,
    required int month,
  }) {
    final target = offerCandidateFor(engineerId, projectId);
    final score = target?.clientScore;
    if (target == null ||
        score == null ||
        target.stage != PublicDemoOfferCandidateStage.clientInterviewPassed ||
        !target.hasGenuineInterviewRecord) {
      return this;
    }
    return _copyWith(
      engineers: [
        for (final e in engineers)
          if (e.id == engineerId)
            e.resumeClientPass(projectId: projectId, score: score)
          else
            e,
      ],
      matchingProposals: [
        for (final proposal in matchingProposals)
          if (proposal.engineerId != engineerId) proposal,
        PublicDemoMatchingProposal(
          engineerId: engineerId,
          projectId: projectId,
          decidedMonth: month,
        ),
      ],
      offerCandidates: [
        for (final c in offerCandidates)
          if (c.engineerId == engineerId &&
              c.projectId != projectId &&
              (c.stage == PublicDemoOfferCandidateStage.proposed ||
                  c.stage ==
                      PublicDemoOfferCandidateStage.partnerInterviewPassed))
            c.decline()
          else
            c,
      ],
    );
  }

  /// 同: 保持している合格オファーをすべて断る（[projectIds]）。この人が
  /// 合格の段階なら、営業中に戻す.
  PublicDemoWorkflowState declineClientPasses(
    String engineerId,
    Set<String> projectIds,
  ) => _copyWith(
    engineers: [
      for (final e in engineers)
        if (e.id == engineerId) e.abandonClientPass() else e,
    ],
    offerCandidates: [
      for (final c in offerCandidates)
        if (c.engineerId == engineerId && projectIds.contains(c.projectId))
          c.decline()
        else
          c,
    ],
  );

  /// 提案の取り下げ（2026-12-17）: 提案中（`introduced`、まだ面談前）の
  /// [engineerId] を営業中に戻し、その提案と、面談前のままの候補を消す.
  /// 面談が一度でも進んだ提案や、提案中でない人には何もしない.
  PublicDemoWorkflowState withdrawProposal(String engineerId) {
    final engineer = engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null || engineer.stage != PublicDemoSalesStage.introduced) {
      return this;
    }
    final projectId = matchingProposalFor(engineerId)?.projectId;
    return _copyWith(
      engineers: [
        for (final e in engineers)
          if (e.id == engineerId)
            e.copyWith(stage: PublicDemoSalesStage.selling)
          else
            e,
      ],
      matchingProposals: [
        for (final proposal in matchingProposals)
          if (proposal.engineerId != engineerId) proposal,
      ],
      offerCandidates: [
        for (final candidate in offerCandidates)
          if (!(candidate.engineerId == engineerId &&
              candidate.projectId == projectId &&
              candidate.stage == PublicDemoOfferCandidateStage.proposed))
            candidate,
      ],
    );
  }

  PublicDemoWorkflowState _transitionEngineerStage(
    String engineerId, {
    required Set<PublicDemoSalesStage> from,
    required PublicDemoSalesStage to,
  }) => _withEngineer(
    engineerId,
    (engineer) =>
        from.contains(engineer.stage) ? engineer.copyWith(stage: to) : engineer,
  );

  /// Records a partner/client interview outcome for [engineerId]
  /// (WORKFLOW-STATE-1AB FIX6 P1, moved out of
  /// `PublicDemoAggregate.recordEngineerInterviewResult` so that file no
  /// longer needs the now-private [_withEngineer] directly; WORKFLOW-STATE-
  /// 1AB FIX7 P2: the stage precondition, [PublicDemoInterviewEvaluator]
  /// call, and record minting all now live inside
  /// [PublicDemoEngineerSales.evaluateInterview] itself, so this method is a
  /// thin, purely id-routing delegation — [actualCapability] is passed
  /// through unchanged, never inspected here). A no-op for an unknown
  /// [engineerId], or when the engineer is not already at the stage [type]
  /// demands (`introduced` for partner, `partnerInterviewPassed` for
  /// client) — both checked inside [PublicDemoEngineerSales
  /// .evaluateInterview].
  /// 序盤の選択肢を絞る（2026-12-16）: 取引先の帳簿の案件での面談結果を
  /// 反映する。合否は [PublicDemoAggregate] が経験と条件の差から決めた
  /// もの（呼び出し側が勝手に決めた値ではない）.
  PublicDemoWorkflowState applyBookInterviewResult({
    required String engineerId,
    required PublicDemoInterviewType type,
    required bool passed,
    required int score,
    required String projectId,
  }) {
    final partner = type == PublicDemoInterviewType.partner;
    final next = _withEngineer(
      engineerId,
      (candidate) => partner
          ? candidate.applyPartnerProjectInterviewResult(
              passed: passed,
              score: score,
            )
          : candidate.applyProjectInterviewResult(
              passed: passed,
              score: score,
              projectId: projectId,
            ),
    );
    if (identical(next, this) ||
        offerCandidateFor(engineerId, projectId) == null) {
      return next;
    }
    // 提案中の候補にも、同じ結果を写す（セーブの読み込みと揃える）.
    return next._copyWith(
      offerCandidates: [
        for (final candidate in next.offerCandidates)
          if (candidate.engineerId == engineerId &&
              candidate.projectId == projectId)
            partner
                ? candidate.applyPartnerInterviewResult(
                    passed: passed,
                    score: score,
                  )
                : candidate.applyClientInterviewResult(
                    passed: passed,
                    score: score,
                  )
          else
            candidate,
      ],
    );
  }

  PublicDemoWorkflowState recordEngineerInterviewResult({
    required String engineerId,
    required PublicDemoInterviewType type,
    required int actualCapability,
  }) => _withEngineer(
    engineerId,
    (candidate) => candidate.evaluateInterview(
      type: type,
      actualCapability: actualCapability,
    ),
  );

  /// The single sanctioned way to decide a founder follow-up (Issue #167
  /// FIRST-FUN-YEAR-LATE-GAME-1 Phase 1) for [engineerId]. Defense in depth
  /// alongside [PublicDemoAggregate.applyFounderFollowUpDecision]:
  /// re-validates [PublicDemoFounderFollowUp.isEligible] here too, using
  /// this workflow's own authoritative [engineers]/[assignedEngineerIds] —
  /// never the caller-supplied [month] alone — so a stale or
  /// independently-constructed caller can never apply this decision twice,
  /// to a non-founding engineer, or outside its eligible window/roster,
  /// even if the aggregate's own pre-check were ever skipped.
  PublicDemoWorkflowState applyFounderFollowUpDecision(
    String engineerId, {
    required int month,
    required PublicDemoFounderFollowUpDecision decision,
  }) {
    final assigned = assignedEngineerIds(month: month);
    return _withEngineer(engineerId, (engineer) {
      if (!PublicDemoFounderFollowUp.isEligible(
        engineer: engineer,
        month: month,
        assignedEngineerIds: assigned,
      )) {
        return engineer;
      }
      return engineer.copyWith(
        mental:
            (engineer.mental +
                    PublicDemoFounderFollowUp.mentalDeltaFor(decision))
                .clamp(0, 100),
        trust:
            (engineer.trust + PublicDemoFounderFollowUp.trustDeltaFor(decision))
                .clamp(0, 100),
        founderFollowUpMonth: month,
      );
    });
  }

  /// Adds newly joined applicants as engineers (May's join step), skipping
  /// anyone already present by id — mirrors the widget's former inline
  /// dedup exactly.
  PublicDemoWorkflowState withJoinedEngineers(
    Iterable<PublicDemoApplicant> joined,
  ) => _copyWith(
    engineers: [
      ...engineers,
      for (final applicant in joined)
        if (applicant.hasJoined &&
            !engineers.any((engineer) => engineer.id == applicant.id))
          PublicDemoEngineerSales.fromApplicant(applicant),
    ],
  );

  // ---------------------------------------------------------------------
  // Assignments
  // ---------------------------------------------------------------------

  /// Updates only the mutable per-month decision fields of the assignment
  /// matching [engineerId] — [PublicDemoAssignment.copyWith]'s own three
  /// parameters — leaving every other assignment, and every other field of
  /// this one (identity, project, and economic fields:
  /// `engineerId`/`engineerName`/`projectName`/`deliveryPressure`/
  /// `budgetHealth`/`humanity`), untouched.
  ///
  /// WORKFLOW-STATE-1AB FIX3 P1-3: FIX2's `withAssignment` took an update
  /// *function* (`PublicDemoAssignment Function(PublicDemoAssignment)`) —
  /// since a caller-supplied function can simply ignore the real assignment
  /// it is given and return an entirely fabricated
  /// `PublicDemoAssignment(...)` instead (that constructor remains public,
  /// as a value object — see [PublicDemoAssignment]'s own doc), that shape
  /// let a caller substitute a fully fake assignment — including its
  /// economic fields — for a real one already on the authoritative roster,
  /// bypassing [assignOrderedForMay] entirely. Named parameters instead of
  /// a function make that structurally impossible: there is no argument
  /// through which a whole fabricated [PublicDemoAssignment] could pass.
  PublicDemoWorkflowState withAssignmentUpdate(
    String engineerId, {
    PublicDemoNextOrderStatus? nextOrderStatus,
    PublicDemoReplacementStage? replacementStage,
    int? fieldEvaluation,
  }) => _copyWith(
    assignments: [
      for (final assignment in assignments)
        if (assignment.engineerId == engineerId)
          assignment.copyWith(
            nextOrderStatus: nextOrderStatus,
            replacementStage: replacementStage,
            fieldEvaluation: fieldEvaluation,
          )
        else
          assignment,
    ],
  );

  /// CORE-GAMEPLAY Phase 7B: credits exactly one month of real assignment
  /// participation to every assignment whose `engineerId` is in
  /// [engineerIds] — see [PublicDemoAssignment.monthsCredited]'s own doc.
  /// The sole production caller is [PublicDemoAggregate]'s month-end close
  /// helper, which only ever passes this the exact same
  /// `assignedEngineerIds` set it just fed to
  /// [PublicDemoState.applyMonthlyGrowth] for `source: assignment`, and
  /// only when that call actually changed something (never on a
  /// fiscalYearCompleted/already-applied-month no-op) — so this stays in
  /// lockstep with Growth's own once-per-month application without a
  /// second, independent "did growth already run this month" guard here.
  /// A no-op for any assignment whose `engineerId` is not in [engineerIds]
  /// — every other assignment (and its own `monthsCredited`) is carried
  /// forward completely untouched.
  PublicDemoWorkflowState creditAssignmentMonths(Set<String> engineerIds) {
    if (engineerIds.isEmpty) return this;
    return _withAssignments([
      for (final assignment in assignments)
        if (engineerIds.contains(assignment.engineerId))
          assignment.copyWith(
            monthsCredited: assignment.monthsCredited + 1,
          )
        else
          assignment,
    ]);
  }

  /// 再設計 第1段階: records the price of every still-unpriced assignment
  /// named in [pricing] (engineerId → tier and ¥/month). Already-priced
  /// assignments are never re-priced (a contract's price is fixed for its
  /// life), and ids with no assignment are ignored, so this can only set
  /// the two pricing fields of rows that already exist — it cannot add,
  /// remove or otherwise change an assignment. The sole production caller
  /// is [PublicDemoAssignmentPricing.priceUnpriced].
  PublicDemoWorkflowState withAssignmentPricing(
    Map<String, (PublicDemoPosition, int)> pricing,
  ) {
    if (pricing.isEmpty) return this;
    var changed = false;
    final next = [
      for (final assignment in assignments)
        if (!assignment.isPriced && pricing[assignment.engineerId] != null)
          () {
            changed = true;
            final (tier, rate) = pricing[assignment.engineerId]!;
            return assignment.withPricing(tier, rate);
          }()
        else
          assignment,
    ];
    return changed ? _withAssignments(next) : this;
  }

  /// 再設計 第2段階: gives each named, still-termless assignment its first
  /// contract term (engineerId → (end month, term months, client
  /// relation)). The sole production caller is
  /// [PublicDemoAssignmentPricing.priceUnpriced].
  PublicDemoWorkflowState withContractTerms(
    Map<String, (int, int, int)> terms,
  ) {
    if (terms.isEmpty) return this;
    var changed = false;
    final next = [
      for (final assignment in assignments)
        if (!assignment.hasContractTerm && terms[assignment.engineerId] != null)
          () {
            changed = true;
            final (end, term, relation) = terms[assignment.engineerId]!;
            return assignment.withContractTerm(
              endMonth: end,
              termMonths: term,
              clientRelation: relation,
            );
          }()
        else
          assignment,
    ];
    return changed ? _withAssignments(next) : this;
  }

  /// 再設計 第2段階: applies this month's contract changes at a close —
  /// relation drift ([relationDeltas]), renewals ([renewals]: engineerId →
  /// rate raise, extending the contract by its own term) and contracts
  /// that end ([endedIds]: the row is removed and the engineer goes back to
  /// waiting). Only [PublicDemoAggregate]'s close calls this.
  PublicDemoWorkflowState applyContractChanges({
    Map<String, int> relationDeltas = const {},
    Map<String, int> renewals = const {},
    Set<String> endedIds = const {},
    Map<String, int> rateDeltas = const {},
  }) {
    if (relationDeltas.isEmpty &&
        renewals.isEmpty &&
        endedIds.isEmpty &&
        rateDeltas.isEmpty) {
      return this;
    }
    return _copyWith(
      assignments: [
        for (final assignment in assignments)
          if (!endedIds.contains(assignment.engineerId))
            () {
              var next = assignment;
              final delta = relationDeltas[assignment.engineerId];
              if (delta != null && next.clientRelation != null) {
                next = next.withContractChange(
                  clientRelation: next.clientRelation! + delta,
                );
              }
              // 再設計 第4段階: a unit price change mid-contract (予算削減・
              // 資格取得のランダムイベント), term unchanged.
              final rateDelta = rateDeltas[assignment.engineerId];
              if (rateDelta != null && rateDelta != 0) {
                next = next.withContractChange(raise: rateDelta);
              }
              final raise = renewals[assignment.engineerId];
              if (raise != null && next.hasContractTerm) {
                next = next.withContractChange(
                  endMonth: next.contractEndMonth! + next.contractTermMonths!,
                  raise: raise,
                  renewed: true,
                );
              }
              return next;
            }(),
      ],
      engineers: [
        for (final engineer in engineers)
          if (endedIds.contains(engineer.id))
            engineer.releaseFromAssignment()
          else
            engineer,
      ],
    );
  }

  /// 再設計 第2段階: starts a lead/team contract for [memberIds] — each
  /// member's other assignment (if any) is replaced, the member counts as
  /// ordered, and every row carries its own band price and 6-month term.
  PublicDemoWorkflowState startTeamContract({
    required List<String> memberIds,
    required String projectName,
    required PublicDemoPosition tier,
    required Map<String, int> rates,
    required int endMonth,
    required int termMonths,
    required int clientRelation,
    String? projectId,
    String? clientId,
  }) {
    final members = memberIds.toSet();
    final newRows = [
      for (final engineer in engineers)
        if (members.contains(engineer.id))
          PublicDemoAssignment(
            engineerId: engineer.id,
            engineerName: engineer.name,
            projectName: projectName,
            projectId: projectId,
            clientId: projectId == null ? clientId : null,
            deliveryPressure: 55,
            budgetHealth: 80,
            humanity: engineer.interviewProfile.humanity,
            nextOrderStatus: PublicDemoNextOrderStatus.accepted,
            replacementStage: PublicDemoReplacementStage.ordered,
            priceTier: tier,
            monthlyRate: rates[engineer.id],
            contractEndMonth: endMonth,
            contractTermMonths: termMonths,
            clientRelation: clientRelation,
          ),
    ];
    return _copyWith(
      assignments: [
        for (final assignment in assignments)
          if (!members.contains(assignment.engineerId)) assignment,
        ...newRows,
      ],
      engineers: [
        for (final engineer in engineers)
          if (members.contains(engineer.id))
            engineer.orderedByContract()
          else
            engineer,
      ],
      // 序盤の選択肢を絞る（2026-12-16）: 提案の途中でこの契約に決まった人は、
      // その提案を取り下げる（決まったのはこの契約で、提案した案件ではない）.
      matchingProposals: [
        for (final proposal in matchingProposals)
          if (!members.contains(proposal.engineerId)) proposal,
      ],
      offerCandidates: [
        for (final candidate in offerCandidates)
          if (members.contains(candidate.engineerId) &&
              _isLiveOfferCandidateStage(candidate.stage))
            candidate.decline()
          else
            candidate,
        // 案件の決まった契約（空いた現場を埋める）は、案件の候補としても
        // 「受注」で記録する。記録しないと、セーブを読み直したときに
        // 受注の記録が1件増えて、書き戻しが一致しなくなる.
        if (projectId != null)
          for (final engineer in engineers)
            if (members.contains(engineer.id) &&
                !offerCandidates.any(
                  (c) =>
                      c.engineerId == engineer.id && c.projectId == projectId,
                ))
              _offerCandidateFromLegacy(
                engineer: engineer.orderedByContract(),
                projectId: projectId,
                proposedMonth: 0,
                legacyStage: PublicDemoOfferCandidateStage.ordered,
              ),
      ],
    );
  }

  /// 取引先の倒産: 倒れた取引先の案件（[isLost]）の、まだ参画していない
  /// 提案・合格オファー・受注をなくす。その案件を受注・合格していた人は
  /// 待機へ戻る（倒れた会社の案件には、もう入れない）.
  PublicDemoWorkflowState dropPendingWorkFor(
    bool Function(String projectId) isLost,
  ) {
    final billed = {for (final a in assignments) a.engineerId};
    bool lostFor(PublicDemoEngineerSales e) {
      final ids = [
        ?e.genuineInterviewProjectId,
        ?matchingProposalFor(e.id)?.projectId,
        if (e.stage == PublicDemoSalesStage.ordered)
          ?_orderedOfferCandidateFor(e.id)?.projectId,
      ];
      return !billed.contains(e.id) && ids.any(isLost);
    }

    final reset = {
      for (final e in engineers)
        if (const {
              PublicDemoSalesStage.introduced,
              PublicDemoSalesStage.partnerInterviewPassed,
              PublicDemoSalesStage.clientInterviewPassed,
              PublicDemoSalesStage.ordered,
            }.contains(e.stage) &&
            lostFor(e))
          e.id,
    };
    return _copyWith(
      engineers: [
        for (final e in engineers)
          reset.contains(e.id) ? e.withdrawnToWaiting() : e,
      ],
      matchingProposals: [
        for (final p in matchingProposals)
          if (!isLost(p.projectId)) p,
      ],
      // 受注の記録（ordered）は、参画していた人の分は事実として残す.
      offerCandidates: [
        for (final c in offerCandidates)
          if (!(isLost(c.projectId) &&
              (c.stage != PublicDemoOfferCandidateStage.ordered ||
                  reset.contains(c.engineerId))))
            c,
      ],
      projectInterviewSessions: [
        for (final s in projectInterviewSessions)
          if (!isLost(s.projectId)) s,
      ],
    );
  }

  /// 再設計 第2段階: removes a departed engineer from every list that names
  /// them (engineer, assignment, applicant, offer candidates, matching
  /// proposals, interview sessions).
  PublicDemoWorkflowState removeDepartedEngineer(String engineerId) =>
      _copyWith(
        engineers: [
          for (final engineer in engineers)
            if (engineer.id != engineerId) engineer,
        ],
        assignments: [
          for (final assignment in assignments)
            if (assignment.engineerId != engineerId) assignment,
        ],
        applicants: [
          for (final applicant in applicants)
            if (applicant.id != engineerId) applicant,
        ],
        offerCandidates: [
          for (final candidate in offerCandidates)
            if (candidate.engineerId != engineerId) candidate,
        ],
        matchingProposals: [
          for (final proposal in matchingProposals)
            if (proposal.engineerId != engineerId) proposal,
        ],
        projectInterviewSessions: [
          for (final session in projectInterviewSessions)
            if (session.employeeId != engineerId) session,
        ],
      );

  /// Replaces the assignment roster wholesale. Private to this file
  /// (WORKFLOW-STATE-1AB FIX1 P1-3): arbitrary roster replacement is not a
  /// production-sanctioned capability — only [assignOrderedForMay] below,
  /// which computes the replacement roster itself from this workflow's own
  /// authoritative engineer/applicant stage facts, may call it. No UI or
  /// other caller can supply its own roster.
  PublicDemoWorkflowState _withAssignments(
    List<PublicDemoAssignment> assignments,
  ) => _copyWith(assignments: assignments);

  /// The single domain-owned way to build May's assignment roster
  /// (WORKFLOW-STATE-1AB FIX1 P1-3). Reads only the authoritative engineer/
  /// applicant facts already on this workflow, so the caller (the widget)
  /// supplies no roster of its own and cannot fabricate one.
  ///
  /// WORKFLOW-STATE-1AB FIX5/FIX6 P1 (defense in depth): does not trust
  /// `stage` alone, even though FIX5/FIX6 also closed every production path
  /// that could set it without going through a genuine transition —
  /// [PublicDemoSalesStage.ordered]/[PublicDemoApplicantStage.juneOrdered]
  /// are corroborated against a second, independently-authoritative fact
  /// each: an engineer additionally needs
  /// [PublicDemoEngineerSales.hasGenuineInterviewRecord] — the unforgeable
  /// [PublicDemoEngineerInterviewRecord] only a genuine client-interview
  /// pass through [PublicDemoAggregate.recordEngineerInterviewResult] can
  /// mint (WORKFLOW-STATE-1AB FIX6 P1: `lastInterviewScore != null` alone,
  /// FIX5's original check, was insufficient — that field remains publicly
  /// settable via [PublicDemoEngineerSales.copyWith] and proves nothing by
  /// itself) — and an applicant additionally needs
  /// [PublicDemoApplicant.hasJoined] — the unforgeable [PublicDemoJoinRecord]
  /// only a genuine [PublicDemoJoinTransaction.join] can mint. This means a
  /// future bug that lets `stage` alone drift out of sync (e.g. a stage set
  /// before join is attempted, or a join that fails), or even a caller
  /// constructing a whole fabricated engineer/applicant directly via the
  /// public [PublicDemoWorkflowState] factory constructor, still cannot
  /// produce an assignment for a non-eligible engineer or non-joined
  /// applicant — see `joinAndKeepOnly`'s own doc for exactly the
  /// join-failure case.
  /// Reproduces exactly the roster the pre-cutover widget computed inline.
  ///
  /// Issue #227 P1: [PublicDemoAggregate.closeApril] now also calls this —
  /// a genuine April order must materialize its assignment entering May,
  /// not sit un-assigned until June — so this can no longer unconditionally
  /// rebuild every entry from scratch on each call the way a true one-shot
  /// May-only builder could. An engineer/applicant that already has an
  /// entry on [assignments] (built by an earlier call this same method
  /// made, e.g. April's) keeps that exact entry — `nextOrderStatus`,
  /// `replacementStage`, `fieldEvaluation`, `projectId`, and
  /// `monthsCredited` all carried forward untouched — rather than being
  /// silently reset to a fresh [PublicDemoAssignment]'s defaults; only an
  /// engineer/applicant with no existing entry yet gets a newly-built one.
  /// The eligibility SET is still recomputed from current stage facts on
  /// every call, exactly as before: an entry whose engineer/applicant no
  /// longer qualifies is still dropped, and this is still the only way an
  /// entry is ever added.
  PublicDemoWorkflowState assignOrderedForMay() {
    PublicDemoAssignment? existingAssignmentFor(String engineerId) =>
        assignments
            .where((assignment) => assignment.engineerId == engineerId)
            .firstOrNull;

    final nextAssignments = [
      for (final engineer in engineers)
        if (engineer.stage == PublicDemoSalesStage.ordered &&
            engineer.hasGenuineInterviewRecord)
          existingAssignmentFor(engineer.id) ??
              _freshOrderedAssignment(engineer),
      for (final applicant in applicants)
        if (applicant.stage == PublicDemoApplicantStage.juneOrdered &&
            applicant.hasJoined)
          existingAssignmentFor(applicant.id) ?? _preEntryOrderRow(applicant),
    ];
    return _withAssignments(nextAssignments);
  }

  /// 入社前に受注した人の契約の行。提案で案件を選んでいれば、その案件と
  /// 画面に出した単価で契約する（[PublicDemoAssignmentPricing] は単価の
  /// ある行を付け直さない）。選んでいなければ、従来どおりの仮の行.
  static PublicDemoAssignment _preEntryOrderRow(
    PublicDemoApplicant applicant, {
    PublicDemoNextOrderStatus nextOrderStatus =
        PublicDemoNextOrderStatus.undecided,
    PublicDemoReplacementStage replacementStage = PublicDemoReplacementStage.none,
  }) {
    final projectId = applicant.preEntryProjectId;
    final kind = projectId == null
        ? null
        : PublicDemoClientBook.parseId(projectId)?.kind;
    final rate = applicant.preEntryMonthlyRate;
    final chosen = kind != null && rate != null;
    return PublicDemoAssignment(
      engineerId: applicant.id,
      engineerName: applicant.name,
      projectName: chosen ? kind.title : '新規開発支援',
      projectId: chosen ? projectId : null,
      priceTier: chosen ? kind.position : null,
      monthlyRate: chosen ? rate : null,
      deliveryPressure: 50,
      budgetHealth: 70,
      humanity: 70,
      nextOrderStatus: nextOrderStatus,
      replacementStage: replacementStage,
    );
  }

  /// Builds a brand new [PublicDemoAssignment] for [engineer] from this
  /// workflow's own authoritative facts — extracted from
  /// [assignOrderedForMay] so it composes with that method's `??` reuse of
  /// an already-existing entry (an `if`/`case` collection element, the
  /// original inline shape, cannot itself appear as the right-hand side of
  /// `??`).
  ///
  /// CORE-GAMEPLAY Phase 7A: a genuine, project-bound Phase 6 pass always
  /// produces an assignment tied to that exact real project — never the
  /// founding-engineer template/generic placeholder, even when one exists
  /// for this engineer id, so the real project identity Phase 6 already
  /// earned is never silently discarded.
  PublicDemoAssignment _freshOrderedAssignment(
    PublicDemoEngineerSales engineer,
  ) {
    // Issue #245 Finding #4, Phase 1c: a candidate-aware order
    // ([recordOfferCandidateOrder]) deliberately mints the engineer-level
    // record with no project id bound (see
    // [PublicDemoEngineerSales.syncOrderedFromCandidate]'s own doc for why),
    // so [PublicDemoEngineerSales.genuineInterviewProjectId] alone can no
    // longer resolve the real ordered project for such an engineer —
    // [_orderedOfferCandidateFor] is the fallback read of the SAME real
    // project identity from `offerCandidates`' own authority instead. For
    // every pre-Phase-1c order path (`recordOrder`), both sources already
    // agree (Phase 1B's own cutover keeps them atomically in sync), so this
    // changes nothing for existing saves/behavior.
    if ((engineer.genuineInterviewProjectId ??
            _orderedOfferCandidateFor(engineer.id)?.projectId)
        case final projectId?) {
      return PublicDemoAssignment.forOrderedEngineer(
        engineerId: engineer.id,
        engineerName: engineer.name,
        humanity: engineer.interviewProfile.humanity,
        projectId: projectId,
      );
    }
    return publicDemoInitialAssignments
            .where((assignment) => assignment.engineerId == engineer.id)
            .firstOrNull ??
        PublicDemoAssignment.forOrderedEngineer(
          engineerId: engineer.id,
          engineerName: engineer.name,
          humanity: engineer.interviewProfile.humanity,
        );
  }

  /// The single domain-owned way to commit a late-year (internal month
  /// 7–14) Recovery order for one economically-waiting engineer back into
  /// [assignments] (RECOVERY-LOOP-1).
  ///
  /// Unlike [assignOrderedForMay], which rebuilds the ENTIRE roster from
  /// this workflow's own facts every May, this is an employee-specific
  /// APPEND/UPSERT: every assignment already on [assignments] for a
  /// different `engineerId` is carried forward completely untouched, in
  /// place. Reusing [assignOrderedForMay]'s wholesale-rebuild approach here
  /// would risk losing a continuation/replacement assignment already
  /// committed for another engineer earlier in the fiscal year (Final
  /// Spec's CRITICAL ASSIGNMENT REQUIREMENT) — this method never calls
  /// [assignOrderedForMay] and never replaces [assignments] wholesale.
  ///
  /// Defense in depth, mirroring [assignOrderedForMay]: a no-op unless
  /// [engineerId] genuinely reached [PublicDemoSalesStage.ordered] through
  /// the real sales pipeline
  /// ([PublicDemoEngineerSales.hasGenuineInterviewRecord], never `stage`/
  /// `lastInterviewScore` alone) and is not already counted assigned for
  /// [month] — [PublicDemoAggregate.recoverAssignment] is responsible for
  /// this workflow's remaining Final Spec eligibility checks (month
  /// window, non-terminal, training-unselected, runtime-ready) via
  /// [PublicDemoRecoveryEligibility] before calling this.
  ///
  /// `nextOrderStatus`/`replacementStage` are always set explicitly here
  /// (`accepted`/`ordered`) rather than left to [PublicDemoAssignment]'s
  /// own constructor defaults, per Final Spec. When [engineerId] already
  /// has an assignment entry (e.g. a May-era founding-engineer template it
  /// never actually used), that existing entry's identity/project/economic
  /// fields are preserved and only its order-state fields are updated —
  /// this is the UPSERT half; a brand new entry is APPENDED only when none
  /// exists yet.
  PublicDemoWorkflowState recoverLateYearAssignment(
    String engineerId, {
    required int month,
  }) {
    final engineer = engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage != PublicDemoSalesStage.ordered ||
        !engineer.hasGenuineInterviewRecord ||
        assignedEngineerIds(month: month).contains(engineerId)) {
      return this;
    }
    final existing = assignments
        .where((assignment) => assignment.engineerId == engineerId)
        .firstOrNull;
    // See [_freshOrderedAssignment]'s own comment: a candidate-aware order
    // has no engineer-level project id to read, so this falls back to
    // `offerCandidates`' own authority the same way.
    final genuineProjectId =
        engineer.genuineInterviewProjectId ??
        _orderedOfferCandidateFor(engineerId)?.projectId;
    // CORE-GAMEPLAY Phase 7A: a genuine, project-bound Phase 6 pass always
    // produces a FRESH entry tied to that exact real project — never a
    // reused `existing`/founding-engineer template, even when one already
    // sits on [assignments] for this engineer id (a placeholder never
    // activated, or a prior cycle's now-superseded entry): reusing it here
    // would silently keep stale identity/project fields (including a
    // `projectId` for a *different* project, or none at all) under this
    // new genuine order. The generic, project-agnostic path (no real
    // project behind this pass) is unchanged from before this field
    // existed — still an UPSERT of `existing`/the template.
    final recovered = genuineProjectId != null
        ? PublicDemoAssignment.forOrderedEngineer(
            engineerId: engineer.id,
            engineerName: engineer.name,
            humanity: engineer.interviewProfile.humanity,
            projectId: genuineProjectId,
          ).copyWith(
            nextOrderStatus: PublicDemoNextOrderStatus.accepted,
            replacementStage: PublicDemoReplacementStage.ordered,
          )
        : (existing ??
                  publicDemoInitialAssignments
                      .where(
                        (assignment) => assignment.engineerId == engineerId,
                      )
                      .firstOrNull ??
                  PublicDemoAssignment.forOrderedEngineer(
                    engineerId: engineer.id,
                    engineerName: engineer.name,
                    humanity: engineer.interviewProfile.humanity,
                  ))
              .copyWith(
                nextOrderStatus: PublicDemoNextOrderStatus.accepted,
                replacementStage: PublicDemoReplacementStage.ordered,
              )
              // 再設計 第1段階: a late-year re-order is a new contract, so a
              // reused row's old price is cleared and re-priced.
              .withoutPricing();
    return _withAssignments([
      for (final assignment in assignments)
        if (assignment.engineerId == engineerId) recovered else assignment,
      if (existing == null) recovered,
    ]);
  }

  /// The single domain-owned way to end an assignment whose next-month
  /// order was explicitly declined (CORE-GAMEPLAY Phase 7A: real
  /// start→active→end→available lifecycle), releasing [engineerId] back to
  /// the genuine Sales pipeline (`stage: waiting`) so they can pursue an
  /// entirely new real project via [startSkillSheetReview] → ... →
  /// [recordOrder] → [recoverLateYearAssignment]/[assignOrderedForMay],
  /// exactly like any other waiting engineer — never a fake/placeholder
  /// re-entry. This is the acceptance-criteria "ended engineer becomes
  /// available and can re-enter Sales/Matching" path, and the counterpart
  /// to the pre-existing `replacementStage` mini-cycle (which keeps the
  /// SAME assignment slot and never leaves it): a player may choose either
  /// path once `nextOrderStatus == notOffered`, but never both for the same
  /// decision — see the precondition below.
  ///
  /// A no-op (idempotent, so a duplicate/re-sent command is always safe)
  /// unless: an assignment for [engineerId] exists; its
  /// `nextOrderStatus == notOffered` (the current project's continuation
  /// was already explicitly declined via [PublicDemoAssignment
  /// .willOfferNextMonthFor] — this can never fire while a renewal is still
  /// undecided/offered/accepted); its `replacementStage !=
  /// PublicDemoReplacementStage.ordered` (a replacement already secured
  /// through the existing mini-cycle is a continued, genuine assignment —
  /// ending it here would silently discard a real order the player already
  /// won); and the engineer is genuinely `ordered`
  /// ([PublicDemoEngineerSales.releaseFromAssignment]'s own precondition —
  /// see its doc for why this alone makes a second call a true no-op).
  ///
  /// [month] (Codex P1 fix, PR #215) is the current
  /// [PublicDemoState.month] — required so this can tell whether removing
  /// the row from [assignments] would change [assignedEngineerIds] for the
  /// month still in progress. Before month 7, [assignedEngineerIds] is
  /// [assignedEngineerIdsUnfiltered] — every assignment counts toward
  /// *this* month's revenue regardless of `nextOrderStatus`, precisely
  /// because a June `notOffered` decision is about JULY's continuation,
  /// never June's own already-earned revenue (see
  /// [assignedEngineerIdsUnfiltered]'s own doc). Removing the row
  /// immediately in that window would silently shrink
  /// [PublicDemoState.engineersAssigned] — and therefore
  /// [PublicDemoRevenue.monthlyRevenueForAssignedCount] — for revenue this
  /// engineer genuinely still earned this month (Codex P1, PR #215: a real
  /// bug in an earlier version of this method, caught before merge). So the
  /// row is removed immediately only when doing so changes nothing about
  /// [assignedEngineerIds] for [month] — from month 7 on, this method's own
  /// `nextOrderStatus`/`replacementStage` precondition above already
  /// excludes it from the *filtered* [assignedEngineerIds], making removal
  /// safe and redundant-data cleanup, never a revenue change. Before month
  /// 7, the row is deliberately left in place — inert, and safely
  /// superseded in place by a later genuine re-order via
  /// [recoverLateYearAssignment]'s own upsert (never duplicated) — while
  /// the engineer's stage reset below still happens immediately, exactly
  /// satisfying the Issue's "begin searching for the next project during
  /// the current month" requirement without touching this month's
  /// Finance projection.
  ///
  /// Whichever branch applies, the roster/stage change is atomic in one
  /// [_copyWith] call: there is no intermediate, persistable state where
  /// the engineer is off the roster yet still frozen at `ordered` (which
  /// would otherwise permanently lock them out of [startSkillSheetReview],
  /// a genuine dead end), nor one where a *removed* row still exists
  /// alongside a `waiting` engineer.
  PublicDemoWorkflowState endAssignment(String engineerId, {required int month}) {
    final assignment = assignments
        .where((candidate) => candidate.engineerId == engineerId)
        .firstOrNull;
    if (assignment == null ||
        assignment.nextOrderStatus != PublicDemoNextOrderStatus.notOffered ||
        assignment.replacementStage == PublicDemoReplacementStage.ordered) {
      return this;
    }
    final engineer = engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null || engineer.stage != PublicDemoSalesStage.ordered) {
      return this;
    }
    final stillCountedThisMonth = assignedEngineerIds(
      month: month,
    ).contains(engineerId);
    return _copyWith(
      assignments: stillCountedThisMonth
          ? assignments
          : [
              for (final candidate in assignments)
                if (candidate.engineerId != engineerId) candidate,
            ],
      engineers: [
        for (final candidate in engineers)
          if (candidate.id == engineerId)
            candidate.releaseFromAssignment()
          else
            candidate,
      ],
    );
  }

  // ---------------------------------------------------------------------
  // Cross-cutting projections consumed by monthly close / Growth / Revenue
  // ---------------------------------------------------------------------

  /// The engineer count already confirmed, before April's close, to become
  /// May's assigned/revenue-generating headcount — every engineer that has
  /// already reached [PublicDemoSalesStage.ordered] through the real sales
  /// pipeline (reachable only via [recordOrder], itself reachable only
  /// after a genuine client-interview pass — see [recordOrder]'s own doc).
  ///
  /// This is the exact derivation [PublicDemoAggregate.closeApril] already
  /// performs inline to build April's `orderedEngineers` argument to
  /// [PublicDemoMonthlyClose.closeApril]/[PublicDemoState.advanceToMay];
  /// extracted here so both that real close and
  /// [PublicDemoCashForecast] (Issue #148 Phase 1A P1 fix) read the exact
  /// same fact instead of each maintaining its own copy of the `ordered`
  /// stage check. Not clamped to [PublicDemoState.engineerCount] — callers
  /// clamp exactly as [PublicDemoState.advanceToMay] already does.
  int get orderedEngineerCount => engineers
      .where((engineer) => engineer.stage == PublicDemoSalesStage.ordered)
      .length;

  /// Every engineer id [assignments] currently names, regardless of
  /// `nextOrderStatus`/`replacementStage`. Correct through June (see
  /// [assignedEngineerIds] for why this differs from July onward).
  Set<String> get assignedEngineerIdsUnfiltered =>
      assignments.map((assignment) => assignment.engineerId).toSet();

  /// The engineer IDs currently backing [PublicDemoState.engineersAssigned]
  /// — the single SSOT Revenue, Growth, and training eligibility must all
  /// agree on (12MONTH-3-FIX1 P1-1, preserved verbatim by WORKFLOW-STATE-1).
  ///
  /// `assignments` means two different things depending on when it is read.
  /// Through June it is this month's live roster: every entry is currently
  /// assigned regardless of `nextOrderStatus` (June's own decision, about
  /// *next* month, is still pending at that point) —
  /// [assignedEngineerIdsUnfiltered] is correct there. From July onward,
  /// this reflects only whichever entries June's
  /// `decideOrder`/`acceptOrder`/`replacementPartner`/`replacementClient`
  /// flow actually marked `accepted`/`ordered` — exactly what July already
  /// computed inline for Growth — and Public Demo 0.1 formally carries that
  /// same roster forward through the rest of the fiscal year (P1-1 DESIGN
  /// DECISION: "一度案件参画が成立した社員は、第1期終了まで同じ案件へ継続参画する"),
  /// so the filtered subset stays the correct identity set for every month
  /// 7-15, not just July itself.
  Set<String> assignedEngineerIds({required int month}) => month >= 7
      ? assignments
            .where(
              (assignment) =>
                  assignment.nextOrderStatus ==
                      PublicDemoNextOrderStatus.accepted ||
                  assignment.replacementStage ==
                      PublicDemoReplacementStage.ordered,
            )
            .map((assignment) => assignment.engineerId)
            .toSet()
      : assignedEngineerIdsUnfiltered;

  /// Morale-equivalent per engineer/joined-applicant id, the shape
  /// [PublicDemoState.applyMonthlyGrowth] requires.
  Map<String, int> get moraleByEngineerId => {
    for (final engineer in engineers) engineer.id: engineer.motivation,
    for (final applicant in joinedApplicants)
      applicant.id: applicant.employeeMorale!,
  };

  // ---------------------------------------------------------------------
  // CORE-GAMEPLAY Phase 5 (Matching Decision Gameplay): matching proposals.
  // Deliberately independent of the [PublicDemoSalesStage]/`ordered`
  // pipeline above — a proposal only records the player's decision for
  // Phase 6 to pick up; it does not advance `stage`, consume
  // `salesCapacity`/`salesUsed`, or otherwise touch existing sales-pipeline
  // authority.
  // ---------------------------------------------------------------------

  /// The current proposal for [engineerId], if the player has made one and
  /// not since replaced it with another — `null` otherwise.
  PublicDemoMatchingProposal? matchingProposalFor(String engineerId) {
    for (final proposal in matchingProposals) {
      if (proposal.engineerId == engineerId) return proposal;
    }
    return null;
  }

  /// Records the player's "提案する" decision: [engineerId] proposed for
  /// [projectId], made during [month]. At most one proposal is kept per
  /// engineer — a later call for the same [engineerId] replaces the
  /// earlier one rather than accumulating history, since only the current
  /// decision is meaningful input for Phase 6. A no-op unless [engineerId]
  /// actually names a known engineer in [engineers] — this file's own
  /// precondition-gated-transition convention (see this class's own doc),
  /// so a caller cannot record a proposal for a fabricated id.
  ///
  /// Also a no-op once that engineer has already reached
  /// `clientInterviewPassed`/`ordered` (Codex P1-2 fix, PR #214): a genuine
  /// pass is a binding real-world fact — the engineer was actually
  /// interviewed, and evaluated, for the project their proposal named at
  /// that moment. Allowing a later `proposeMatch` to silently swap that
  /// proposal onto a *different*, never-interviewed project would let
  /// [recordOrder] proceed for a project this engineer was never actually
  /// vetted for — a correctness gap Phase 7A's real order/assignment
  /// handoff must never inherit. Once passed, the proposal is permanently
  /// locked to the interviewed project (recoverable at any time via
  /// [PublicDemoEngineerSales.genuineInterviewProjectId]); a *failed*
  /// interview (`clientInterviewFailed`) is unaffected and still freely
  /// re-proposable, exactly as before.
  ///
  /// Phase 1b (Production Cutover), Scope A: also synchronizes the
  /// (engineerId, projectId) [PublicDemoOfferCandidate] for this exact
  /// proposal, atomically, in the same [_copyWith] call — the real
  /// production entry point ([PublicDemoAggregate.proposeMatch]) is the
  /// "既存proposal flow -> candidate synchronization" cutover this task
  /// requires, reusing [PublicDemoOfferCandidate.propose] verbatim (no new
  /// logic/engine). Unlike [matchingProposals] itself (replaced, never
  /// accumulated, per-engineer), a fresh proposal for a *different* project
  /// never removes/replaces an existing candidate for another project —
  /// both coexist, exactly [proposeOfferCandidate]'s own contract. A no-op
  /// for the candidate side when one already exists for this exact pair
  /// (e.g. reconciliation already synthesized it, or a prior proposal for
  /// this same pair already created it).
  ///
  /// A brand-new candidate is seeded directly at this engineer's own
  /// CURRENT legacy stage/score/record ([_offerCandidateFromLegacy]) rather
  /// than always at the bare [PublicDemoOfferCandidateStage.proposed] entry
  /// point — the one edge case this matters for is an engineer who already
  /// passed/failed a partner interview through the legacy, project-agnostic
  /// [recordEngineerInterviewResult] path before this exact project was
  /// ever proposed (this method's own guard above already excludes the
  /// `clientInterviewPassed`/`ordered` legacy stages from ever reaching
  /// here, so this can never fabricate a client-pass or an order for a
  /// project never actually interviewed for). Without this, such a
  /// candidate would start one stage behind the very engineer it belongs
  /// to until the next save/load's [_reconcileOfferCandidates] pass caught
  /// it up — self-healing, but needlessly transient. The common case (no
  /// partner interview has happened yet) is unaffected:
  /// [_offerCandidateFromLegacy] produces the exact same result
  /// [PublicDemoOfferCandidate.propose] would.
  PublicDemoWorkflowState withMatchingProposal({
    required String engineerId,
    required String projectId,
    required int month,
  }) {
    final engineer = engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage == PublicDemoSalesStage.clientInterviewPassed ||
        engineer.stage == PublicDemoSalesStage.ordered) {
      return this;
    }
    return _copyWith(
      matchingProposals: [
        for (final proposal in matchingProposals)
          if (proposal.engineerId != engineerId) proposal,
        PublicDemoMatchingProposal(
          engineerId: engineerId,
          projectId: projectId,
          decidedMonth: month,
        ),
      ],
      offerCandidates: offerCandidateFor(engineerId, projectId) != null
          ? offerCandidates
          : [
              ...offerCandidates,
              // Only inherit this engineer's CURRENT legacy stage when this
              // is the engineer's very first candidate ever (no other
              // (engineerId, *) entry exists yet): in that case the legacy
              // scalar can only ever have been earned for this one project,
              // since nothing else has been proposed for this engineer to
              // attribute it to instead (see this method's own doc). Once a
              // second or later candidate is created for this engineer,
              // legacy authority may already be attributed to a DIFFERENT
              // sibling project (e.g. a genuine partner-interview pass this
              // engineer earned for project A) — reusing it here would
              // fraudulently seed a brand-new, never-interviewed project B
              // candidate already past its own required interview steps.
              // Bug found in PR #258 review: a plain proposeMatch(A) then
              // proposeMatch(B) for the same engineer, with a genuine
              // partner-interview pass recorded on A in between, silently
              // skipped B's own partner interview entirely.
              offerCandidatesForEngineer(engineerId).isEmpty
                  ? _offerCandidateFromLegacy(
                      engineer: engineer,
                      projectId: projectId,
                      proposedMonth: month,
                      legacyStage:
                          _legacyOfferCandidateStageFor(engineer.stage) ??
                          PublicDemoOfferCandidateStage.proposed,
                    )
                  : PublicDemoOfferCandidate.propose(
                      engineerId: engineerId,
                      projectId: projectId,
                      proposedMonth: month,
                    ),
            ],
    );
  }

  // ---------------------------------------------------------------------
  // CORE-GAMEPLAY Phase 6 (Project Interview Gameplay): the interactive
  // 案件面談 that turns a Phase 5 [PublicDemoMatchingProposal] into an
  // actual `clientInterviewPassed`/`clientInterviewFailed` outcome, reusing
  // the existing `partnerInterviewPassed` → client-interview 0-slot stage
  // exactly as-is — nothing here consumes `salesCapacity`/`salesUsed`, and
  // `beginSelling`'s existing `clientInterviewFailed` recovery path already
  // gives a failed attempt a dead-end-free way back to selling.
  // ---------------------------------------------------------------------

  /// The current in-progress/completed project-interview session for the
  /// exact `(engineerId, projectId)` pair, if one exists — `null` otherwise.
  /// At most one is ever kept per pair (see [startProjectInterviewSession]).
  ///
  /// Issue #257 composite-identity widening (independently converged on by
  /// two concurrent sessions — this one and PR #256's own carry-over): before
  /// this fix, a session was identified by [engineerId] alone, so the same
  /// engineer could never hold independent in-flight/concluded interview
  /// sessions for two different projects at once — starting a fresh
  /// interview for project B silently discarded an unfinished (or even
  /// completed-but-not-yet-reconciled) session for project A. [projectId] is
  /// now a required part of this lookup's own identity, mirroring
  /// [offerCandidateFor]'s own `(engineerId, projectId)` key — every
  /// production caller that used to search by [engineerId] alone has been
  /// updated to pass the exact project it means (never an ambiguous
  /// "whichever session this engineer happens to have").
  ClientInterviewSession? projectInterviewSessionFor(
    String engineerId,
    String projectId,
  ) {
    for (final session in projectInterviewSessions) {
      if (session.employeeId == engineerId && session.projectId == projectId) {
        return session;
      }
    }
    return null;
  }

  /// Starts [session] as the project-interview session for its own
  /// `(employeeId, projectId)` pair — a no-op (resume) only when an
  /// incomplete session for that exact pair **already exists with the same
  /// [ClientInterviewSession.startedWeek]** — mirrors
  /// [startInterviewSession]'s own idempotency convention, but additionally
  /// keyed by project (Codex P1 fix, PR #214): resuming an incomplete
  /// session purely by employee id was unsafe — if the player closed an
  /// in-progress interview and then used the Matching screen to replace
  /// that engineer's [PublicDemoMatchingProposal] with a *different*
  /// project, the old session's questions/answers (built for the old
  /// project) would otherwise be resumed and then scored against the new
  /// project's fit/requirements by [chooseFollowUp]/[conclude] — old
  /// questions and new-project scoring must never mix.
  ///
  /// Issue #257 composite-identity widening: only the existing entry for
  /// the exact SAME `(employeeId, projectId)` pair as [session] is ever
  /// replaced — every other project's session for this same engineer is
  /// left completely untouched, so a player who switches Matching focus to
  /// a different project no longer silently loses an unfinished (or
  /// completed) interview for the project they came from. This is the
  /// P2 gap Issue #257's own "必須" item and PR #258's Claude Broad Review
  /// both flagged: sessions used to be identified by [ClientInterviewSession
  /// .employeeId] alone (see git history), so starting a session for ANY
  /// project unconditionally swept away every other entry for the same
  /// employee.
  ///
  /// The entry for the SAME `(employeeId, projectId)` pair is replaced
  /// (never resumed) whenever it is already *completed* (a past pass/fail
  /// attempt — a failed project interview must be retryable after the
  /// engineer returns to selling and is proposed to this same project
  /// again — never a dead end), or when it names a *different*
  /// [ClientInterviewSession.startedWeek] (Codex P2 fix, PR #214): Public
  /// Demo's own engineer runtime only ever changes at a month-close
  /// boundary ([PublicDemoState.applyMonthlyGrowth]/`selectInternalTraining`
  /// itself only records a selection mid-month — the actual capability
  /// change lands at the next close), so [session]'s own freshly-derived
  /// `startedWeek` (always [PublicDemoState.month] at the moment [session]
  /// was built — see [PublicDemoProjectInterview.start]) differing from the
  /// existing incomplete session's `startedWeek` is exactly "the player
  /// closed this interview, let at least one month pass (training/growth
  /// may have changed this engineer's runtime), and reopened it" — resuming
  /// would otherwise let old questions/answers (built from the old-month
  /// capability) sit alongside new-month capability at
  /// [chooseFollowUp]/[conclude] time. No new persisted field is needed —
  /// this compares [ClientInterviewSession.startedWeek], which already
  /// exists — and the stale session is safely discarded for a fresh
  /// restart, never resumed.
  PublicDemoWorkflowState startProjectInterviewSession(
    ClientInterviewSession session,
  ) {
    final hasMatchingIncomplete = projectInterviewSessions.any(
      (existing) =>
          existing.employeeId == session.employeeId &&
          existing.projectId == session.projectId &&
          existing.startedWeek == session.startedWeek &&
          !existing.completed,
    );
    if (hasMatchingIncomplete) return this;
    return _copyWith(
      projectInterviewSessions: [
        for (final existing in projectInterviewSessions)
          if (existing.employeeId != session.employeeId ||
              existing.projectId != session.projectId)
            existing,
        session,
      ],
    );
  }

  /// Replaces the active (not yet completed) project-interview session for
  /// [engineerId] with [update]'s result — mirrors
  /// [updateInterviewSession] exactly, plus a [projectId] match (Codex P1
  /// fix, PR #214, defense in depth alongside [startProjectInterviewSession]
  /// above): a no-op when no such session exists **for this exact
  /// project**, so a stale session left over for a since-replaced proposal
  /// can never be advanced against the wrong project even if some future
  /// caller reached this without going through [startProjectInterviewSession]
  /// first.
  PublicDemoWorkflowState updateProjectInterviewSession(
    String engineerId,
    String projectId,
    ClientInterviewSession Function(ClientInterviewSession session) update,
  ) {
    final index = projectInterviewSessions.indexWhere(
      (session) =>
          session.employeeId == engineerId &&
          session.projectId == projectId &&
          !session.completed,
    );
    if (index < 0) return this;
    final next = [...projectInterviewSessions];
    next[index] = update(next[index]);
    return _copyWith(projectInterviewSessions: next);
  }

  /// Concludes the project interview for [engineerId] and applies its
  /// genuine outcome to the engineer's sales pipeline — the one place the
  /// actual pass/fail is derived (via
  /// [PublicDemoProjectInterview.conclude], itself
  /// [ClientInterviewEngine.finalRate] + [ProjectInterviewEngine.roll]),
  /// mirroring [recordEngineerInterviewResult]/[PublicDemoEngineerSales
  /// .evaluateInterview]'s own "derive, never accept, the outcome"
  /// contract: [runtime]/[project] are real facts the caller
  /// ([PublicDemoAggregate], the only place with both [runSeed] and the
  /// resolved Phase 5 proposal/project) already has in hand — never a
  /// `passed`/`score` assertion.
  ///
  /// A no-op unless: [engineerId] is currently at `partnerInterviewPassed`
  /// (the existing 0-slot client-interview stage this phase reuses as-is);
  /// a genuine, started session exists for it *for this exact [project]*
  /// (Codex P1 fix, PR #214, defense in depth alongside
  /// [startProjectInterviewSession]'s own doc — a session left over for a
  /// since-replaced proposal must never be concluded against a different
  /// project than the one it was actually interviewed for); that session
  /// was also genuinely started *this exact [currentMonth]* (Codex P2 fix,
  /// PR #214, the same defense-in-depth pairing for the month/runtime
  /// freeze — see [startProjectInterviewSession]'s own doc for why a
  /// month-mismatched session must never be concluded either); and every
  /// question in that session has already received a player-chosen
  /// follow-up ([PublicDemoProjectInterview.isReadyToConclude]) — i.e. the
  /// interactive interview genuinely ran to its end, never a shortcut past
  /// the choice sequence.
  PublicDemoWorkflowState concludeProjectInterview({
    required String engineerId,
    required int runSeed,
    required int currentMonth,
    required PublicDemoEngineerRuntime runtime,
    required Project project,
    int? baseRate,
  }) {
    final engineer = engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage != PublicDemoSalesStage.partnerInterviewPassed) {
      return this;
    }
    // Issue #257 composite-identity widening: looked up by the exact
    // `(engineerId, project.id)` pair, never by [engineerId] alone — this
    // engineer may hold other, independent sessions for other projects at
    // the same time, and none of them may ever be picked up here.
    final session = projectInterviewSessionFor(engineerId, project.id);
    if (session == null ||
        session.completed ||
        session.startedWeek != currentMonth ||
        !PublicDemoProjectInterview.isReadyToConclude(session)) {
      return this;
    }

    final outcome = PublicDemoProjectInterview.conclude(
      runSeed: runSeed,
      runtime: runtime,
      project: project,
      baseRate: baseRate,
      session: session,
    );
    final completedSession = session.copyWith(
      completed: true,
      result: outcome.passed
          ? ClientInterviewResult.passed
          : ClientInterviewResult.failed,
    );
    return _copyWith(
      engineers: [
        for (final candidate in engineers)
          if (candidate.id == engineerId)
            candidate.applyProjectInterviewResult(
              passed: outcome.passed,
              score: outcome.score,
              projectId: project.id,
            )
          else
            candidate,
      ],
      // Composite-identity widening: only THIS exact (engineerId,
      // project.id) entry is replaced with the concluded session — every
      // other project's session this engineer holds is left untouched, so
      // concluding project A's interview can never overwrite or discard an
      // independent, unrelated session for project B.
      projectInterviewSessions: [
        for (final existing in projectInterviewSessions)
          if (existing.employeeId == engineerId &&
              existing.projectId == project.id)
            completedSession
          else
            existing,
      ],
      // Phase 1b (Production Cutover), Scope C: syncs the same
      // already-computed [outcome] — never a second, independent
      // evaluation — onto the matching (engineerId, project.id) candidate,
      // atomically alongside the engineer-level update above. A no-op when
      // no such candidate exists (e.g. a save from before the cutover that
      // reconciliation has not yet reached, or an engineer who reached this
      // stage through the legacy generic path with no proposal at all).
      offerCandidates: offerCandidateFor(engineerId, project.id) == null
          ? offerCandidates
          : [
              for (final candidate in offerCandidates)
                if (candidate.engineerId == engineerId &&
                    candidate.projectId == project.id)
                  candidate.applyClientInterviewResult(
                    passed: outcome.passed,
                    score: outcome.score,
                  )
                else
                  candidate,
            ],
    );
  }

  /// Issue #245 Phase B2 (Partner Interview Gameplay): concludes the
  /// interactive partner interview for [engineerId] and applies its genuine
  /// outcome to the engineer's sales pipeline — structurally mirrors
  /// [concludeProjectInterview] one stage earlier (`introduced` →
  /// `partnerInterviewPassed`/`partnerInterviewFailed` instead of
  /// `partnerInterviewPassed` → `clientInterviewPassed`/
  /// `clientInterviewFailed`), reusing the exact same
  /// [projectInterviewSessions] list/[ClientInterviewSession] shape — no new
  /// persisted field. A partner session and a later client session *for the
  /// same project* never coexist: [startProjectInterviewSession]'s own "at
  /// most one entry per `(employeeId, projectId)` pair" replace rule
  /// (invoked identically by both this phase and Phase 6) discards the
  /// completed partner session the moment a fresh client-interview session
  /// starts for that exact project. Issue #257 composite-identity widening:
  /// a partner session for one project and an independent (partner or
  /// client) session for a genuinely *different* project the same engineer
  /// has also been proposed to now DO coexist, by design — see
  /// [startProjectInterviewSession]'s own doc.
  ///
  /// A no-op unless: [engineerId] is currently at `introduced` (the stage
  /// this phase's own interactive mini-game requires); a genuine, started
  /// session exists for it *for this exact [project]* and *this exact
  /// [currentMonth]* (same defense-in-depth pairing
  /// [concludeProjectInterview] already documents); and every question in
  /// that session has already received a player-chosen follow-up.
  PublicDemoWorkflowState concludePartnerProjectInterview({
    required String engineerId,
    required int runSeed,
    required int currentMonth,
    required PublicDemoEngineerRuntime runtime,
    required Project project,
    int? baseRate,
  }) {
    final engineer = engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage != PublicDemoSalesStage.introduced) {
      return this;
    }
    // Issue #257 composite-identity widening: looked up by the exact
    // `(engineerId, project.id)` pair — see [concludeProjectInterview]'s
    // own identical comment.
    final session = projectInterviewSessionFor(engineerId, project.id);
    if (session == null ||
        session.completed ||
        session.startedWeek != currentMonth ||
        !PublicDemoProjectInterview.isReadyToConclude(session)) {
      return this;
    }

    final outcome = PublicDemoProjectInterview.conclude(
      runSeed: runSeed,
      runtime: runtime,
      project: project,
      baseRate: baseRate,
      session: session,
    );
    final completedSession = session.copyWith(
      completed: true,
      result: outcome.passed
          ? ClientInterviewResult.passed
          : ClientInterviewResult.failed,
    );
    return _copyWith(
      engineers: [
        for (final candidate in engineers)
          if (candidate.id == engineerId)
            candidate.applyPartnerProjectInterviewResult(
              passed: outcome.passed,
              score: outcome.score,
            )
          else
            candidate,
      ],
      // Composite-identity widening: only THIS exact (engineerId,
      // project.id) entry is replaced — see [concludeProjectInterview]'s
      // own identical comment.
      projectInterviewSessions: [
        for (final existing in projectInterviewSessions)
          if (existing.employeeId == engineerId &&
              existing.projectId == project.id)
            completedSession
          else
            existing,
      ],
      // Phase 1b (Production Cutover), Scope B: syncs the same
      // already-computed [outcome] — never a second, independent
      // evaluation, and no additional sales slot consumed here (the
      // aggregate layer already charged the one real slot for this attempt
      // when the session started) — onto the matching (engineerId,
      // project.id) candidate, atomically alongside the engineer-level
      // update above. A no-op when no such candidate exists.
      offerCandidates: offerCandidateFor(engineerId, project.id) == null
          ? offerCandidates
          : [
              for (final candidate in offerCandidates)
                if (candidate.engineerId == engineerId &&
                    candidate.projectId == project.id)
                  candidate.applyPartnerInterviewResult(
                    passed: outcome.passed,
                    score: outcome.score,
                  )
                else
                  candidate,
            ],
    );
  }

  // ---------------------------------------------------------------------
  // Issue #245 Finding #4, Phase 1a (Domain Foundation): offer-candidate
  // list plumbing. See `public_demo_offer_candidate.dart`'s own class doc
  // and this file's [offerCandidates] field doc for the Phase 1a scope
  // boundary — everything below is purely additive and not yet called by
  // any existing production transition. [_withOfferCandidate] is private,
  // mirroring [_withEngineer]/[_withApplicant]'s own rationale: a
  // caller-supplied closure could set any field with no precondition check,
  // so every caller outside this file goes through the named,
  // precondition-gated methods below instead.
  // ---------------------------------------------------------------------

  /// The candidate for this exact `(engineerId, projectId)` pair, if one
  /// exists — `null` otherwise. At most one is ever kept per pair (see
  /// [proposeOfferCandidate]).
  PublicDemoOfferCandidate? offerCandidateFor(
    String engineerId,
    String projectId,
  ) {
    for (final candidate in offerCandidates) {
      if (candidate.engineerId == engineerId &&
          candidate.projectId == projectId) {
        return candidate;
      }
    }
    return null;
  }

  /// Every candidate currently held for [engineerId], across every project
  /// — the entire point of this list versus [matchingProposals]' own
  /// one-per-engineer limit.
  List<PublicDemoOfferCandidate> offerCandidatesForEngineer(
    String engineerId,
  ) => [
    for (final candidate in offerCandidates)
      if (candidate.engineerId == engineerId) candidate,
  ];

  /// Public read of [_orderedOfferCandidateFor] — Issue #245 Finding #4,
  /// Phase 1c: lets a read-only display (e.g.
  /// `PublicDemoProjectContextResolver`'s own caller) resolve the real
  /// ordered project for an engineer ordered via
  /// [recordOfferCandidateOrder], whose own
  /// [PublicDemoEngineerSales.genuineInterviewProjectId] is always `null`
  /// (see that method's own doc).
  PublicDemoOfferCandidate? orderedOfferCandidateFor(String engineerId) =>
      _orderedOfferCandidateFor(engineerId);

  /// Replaces the existing candidate for `(engineerId, projectId)` using
  /// [update] — a no-op when no such candidate exists. Private: see this
  /// section's own doc.
  PublicDemoWorkflowState _withOfferCandidate(
    String engineerId,
    String projectId,
    PublicDemoOfferCandidate Function(PublicDemoOfferCandidate candidate)
    update,
  ) {
    final index = offerCandidates.indexWhere(
      (candidate) =>
          candidate.engineerId == engineerId &&
          candidate.projectId == projectId,
    );
    if (index < 0) return this;
    final next = [...offerCandidates];
    next[index] = update(next[index]);
    return _copyWith(offerCandidates: next);
  }

  /// Records a new candidate — this [engineerId], for [projectId], proposed
  /// during [month]. A no-op unless [engineerId] actually names a known
  /// engineer in [engineers] (this file's own precondition-gated-transition
  /// convention — see this class's own doc — so a caller cannot record a
  /// candidate for a fabricated engineer id), and unless no candidate
  /// already exists for this exact `(engineerId, projectId)` pair — a
  /// duplicate call is a safe no-op, never a second entry for the same
  /// identity (the domain invariant [PublicDemoWorkflowState.fromJson]'s own
  /// duplicate-key check also enforces on load). Unlike
  /// [withMatchingProposal], a fresh proposal for a *different* project
  /// never replaces an existing candidate for another project — both
  /// coexist, since this list's entire purpose is holding several
  /// candidates per engineer at once.
  PublicDemoWorkflowState proposeOfferCandidate({
    required String engineerId,
    required String projectId,
    required int month,
  }) {
    if (engineers.every((engineer) => engineer.id != engineerId)) return this;
    if (offerCandidateFor(engineerId, projectId) != null) return this;
    return _copyWith(
      offerCandidates: [
        ...offerCandidates,
        PublicDemoOfferCandidate.propose(
          engineerId: engineerId,
          projectId: projectId,
          proposedMonth: month,
        ),
      ],
    );
  }

  /// Attempts (or retries) the partner interview for the candidate at
  /// `(engineerId, projectId)` — see
  /// [PublicDemoOfferCandidate.evaluatePartnerInterview]'s own doc for the
  /// precondition/derivation contract. A no-op when no such candidate
  /// exists.
  ///
  /// This is a building block, not a production entry point (mirrors
  /// [recordEngineerInterviewResult]'s own doc): [profile]/[actualCapability]
  /// are accepted verbatim, and no sales slot is consumed here. The safe
  /// production caller is [PublicDemoAggregate
  /// .evaluatePartnerInterviewForCandidate], which derives both from this
  /// engineer's own authoritative state and consumes a real sales slot —
  /// exactly like [PublicDemoAggregate.recordEngineerInterviewResult] does
  /// for [recordEngineerInterviewResult] itself.
  PublicDemoWorkflowState evaluatePartnerInterviewForCandidate({
    required String engineerId,
    required String projectId,
    required PublicDemoInterviewProfile profile,
    int? actualCapability,
  }) => _withOfferCandidate(
    engineerId,
    projectId,
    (candidate) => candidate.evaluatePartnerInterview(
      profile: profile,
      actualCapability: actualCapability,
    ),
  );

  /// Attempts (or retries) the client interview for the candidate at
  /// `(engineerId, projectId)` — see
  /// [PublicDemoOfferCandidate.evaluateClientInterview]'s own doc. A no-op
  /// when no such candidate exists.
  ///
  /// Same building-block caveat as [evaluatePartnerInterviewForCandidate]:
  /// the safe production caller is [PublicDemoAggregate
  /// .evaluateClientInterviewForCandidate].
  PublicDemoWorkflowState evaluateClientInterviewForCandidate({
    required String engineerId,
    required String projectId,
    required PublicDemoInterviewProfile profile,
    int? actualCapability,
  }) => _withOfferCandidate(
    engineerId,
    projectId,
    (candidate) => candidate.evaluateClientInterview(
      profile: profile,
      actualCapability: actualCapability,
    ),
  );

  /// Explicitly closes the candidate at `(engineerId, projectId)` without
  /// an order — see [PublicDemoOfferCandidate.decline]'s own doc. A no-op
  /// when no such candidate exists.
  PublicDemoWorkflowState declineOfferCandidate({
    required String engineerId,
    required String projectId,
  }) => _withOfferCandidate(
    engineerId,
    projectId,
    (candidate) => candidate.decline(),
  );

  /// Orders the candidate at `(engineerId, projectId)` and, in the same
  /// atomic step, explicitly closes every *other* live candidate for the
  /// same [engineerId] — the direct analogue of the Main Game's own
  /// `game_engine.dart` auto-decline (see the SSOT design's own
  /// "Recommended design" section) — so accepting one offer always leaves
  /// every sibling candidate in a terminal, visibly-closed state rather
  /// than silently abandoned mid-pipeline. "Live" here means
  /// [PublicDemoOfferCandidateStage.proposed],
  /// [PublicDemoOfferCandidateStage.partnerInterviewPassed], or
  /// [PublicDemoOfferCandidateStage.clientInterviewPassed] — a sibling
  /// already at [PublicDemoOfferCandidateStage.partnerInterviewFailed]/
  /// [PublicDemoOfferCandidateStage.clientInterviewFailed] is left
  /// untouched (not a live competing candidate; already failed on its own).
  ///
  /// A no-op unless the target candidate exists, is currently at
  /// [PublicDemoOfferCandidateStage.clientInterviewPassed], and genuinely
  /// holds its own [PublicDemoOfferCandidate.hasGenuineInterviewRecord] —
  /// checked here too, defense in depth alongside
  /// [PublicDemoOfferCandidate.markOrdered]'s own identical guard, mirroring
  /// [recordOrder]'s own "required current stage, never trusted from a
  /// caller-supplied stage alone" contract.
  ///
  /// Deliberately never touches [assignments] — `ordered != assigned` is
  /// preserved exactly, exactly like [recordOrder] itself; see
  /// [PublicDemoOfferCandidate.markOrdered]'s own doc.
  ///
  /// Issue #245 Finding #4, Phase 1c (Comparison UI): also syncs
  /// [engineers]' own coarse [PublicDemoEngineerSales.stage]/
  /// `interviewRecord` to `ordered`, in the SAME atomic step, via
  /// [PublicDemoEngineerSales.syncOrderedFromCandidate] — the production
  /// entry point for this ([PublicDemoAggregate.recordOfferCandidateOrder])
  /// is Phase 1c's own real "この案件を受注" action, letting a player order
  /// ANY of several concluded candidates, not only whichever one the
  /// engineer's own single-slot [PublicDemoMatchingProposal] happens to
  /// still point at (that remains [recordOrder]'s own, narrower contract,
  /// unchanged). Without this, an engineer ordered through this method would
  /// never satisfy [assignOrderedForMay]/[recoverLateYearAssignment]'s own
  /// `engineer.stage == ordered` eligibility gate — see those methods' own
  /// doc for how they in turn resolve the real ordered project id back out
  /// of `offerCandidates` (never [engineers] alone) once this method has run.
  PublicDemoWorkflowState recordOfferCandidateOrder({
    required String engineerId,
    required String projectId,
  }) {
    final target = offerCandidateFor(engineerId, projectId);
    if (target == null ||
        target.stage != PublicDemoOfferCandidateStage.clientInterviewPassed ||
        !target.hasGenuineInterviewRecord) {
      return this;
    }
    final score = target.clientScore;
    if (score == null) return this;
    return _copyWith(
      engineers: [
        for (final engineer in engineers)
          if (engineer.id == engineerId)
            engineer.syncOrderedFromCandidate(score: score)
          else
            engineer,
      ],
      offerCandidates: [
        for (final candidate in offerCandidates)
          if (candidate.engineerId == engineerId &&
              candidate.projectId == projectId)
            candidate.markOrdered()
          else if (candidate.engineerId == engineerId &&
              _isLiveOfferCandidateStage(candidate.stage))
            candidate.decline()
          else
            candidate,
      ],
    );
  }

  /// The candidate genuinely `ordered` for [engineerId], if one exists — see
  /// [_freshOrderedAssignment]/[recoverLateYearAssignment]'s own doc for why
  /// this is the fallback project-id source a
  /// [recordOfferCandidateOrder]-ordered engineer needs (its own
  /// [PublicDemoEngineerSales.genuineInterviewProjectId] is always `null`).
  /// At most one candidate can ever be `ordered` for the same engineer at
  /// once — every order atomically declines every other live sibling (see
  /// [recordOfferCandidateOrder]/[recordOrder] themselves) — so there is no
  /// ambiguity to resolve here.
  PublicDemoOfferCandidate? _orderedOfferCandidateFor(String engineerId) {
    for (final candidate in offerCandidates) {
      if (candidate.engineerId == engineerId &&
          candidate.stage == PublicDemoOfferCandidateStage.ordered &&
          candidate.hasGenuineInterviewRecord) {
        return candidate;
      }
    }
    return null;
  }
}
