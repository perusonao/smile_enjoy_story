import '../../domain/domain.dart';
import 'public_demo_client_book.dart';
import 'public_demo_client_catalog.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_rng.dart';
import 'public_demo_settlement.dart';
import 'public_demo_work_style.dart';

/// A [Project] bundled with the [Client] that offers it (CORE-GAMEPLAY
/// Phase 4: Random Projects) — a thin projection, not a second copy of
/// either model's data: every field below reads straight through to
/// [project]/[client]. [Client] carries no free-text "tendency" field of its
/// own, so [clientTendency] re-exposes [Client.specialty] (its own existing
/// "what kind of work this client mostly deals in" descriptor) under the
/// name the task's field list uses.
///
/// Phase 5 (Matching) is expected to consume [project]/[client] directly for
/// anything beyond this projection's convenience getters — nothing here
/// narrows what Phase 5 can see relative to the real domain [Project].
class PublicDemoProjectCandidate {
  const PublicDemoProjectCandidate({
    required this.project,
    required this.client,
  });

  final Project project;
  final Client client;

  String get id => project.id;
  String get title => project.title;
  List<ProgrammingLanguage> get requiredLanguages => project.requiredLanguages;
  int get requiredExperienceMonths => project.requiredExperienceMonths;
  int get monthlyRate => project.monthlyRate;
  ProjectRank get rank => project.rank;
  int get difficulty => project.difficulty;
  String get clientName => client.name;
  ClientSpecialty get clientTendency => client.specialty;
}

/// Generates [PublicDemoProjectCandidate]s by reusing the main game's
/// [ProjectGenerator]/[Project] (CORE-GAMEPLAY Phase 4: Random Projects)
/// instead of inventing a separate Public-Demo-only project generator —
/// mirrors [PublicDemoSeededRecruitmentGenerator]'s own precedent (Phase 2)
/// for adapting a main-engine generator onto Public Demo.
///
/// Every candidate is a pure function of `(runSeed, month, slot index)` via
/// [PublicDemoRng] — never a shared/live `Random`, never dependent on how
/// many slots were generated before or after it — so:
///  - the same `(runSeed, month, slot)` always produces the same project
///    (reload-safe: nothing about a candidate's content is persisted, it is
///    always re-derived from [PublicDemoState.runSeed] and the requested
///    month/slot)
///  - a different [PublicDemoState.runSeed] (new playthrough) produces a
///    different set of projects
///  - generating slot N never perturbs slot N+1's own draw, and asking for
///    a different total slot count never changes an already-generated
///    slot's own content (generation order independence)
class PublicDemoSeededProjectGenerator {
  const PublicDemoSeededProjectGenerator._();

  /// Default number of project candidates offered per month. Phase 5 may
  /// pass its own `count`; this is only the Phase 4 default.
  static const int defaultSlotsPerMonth = 4;

  /// Slot 0 is regenerated (see [_guaranteedEligibleProject]) until it is
  /// realistically reachable by a founding-caliber engineer profile — the
  /// Balance Guard this phase's task requires. Bounded so a pathological
  /// `(runSeed, month)` can never spin forever; see the Result report's
  /// balance-guard section for why this bound is never actually hit in
  /// practice.
  static const int _guardMaxAttempts = 500;

  /// Every project offered for [month], as `(runSeed, month, slot)`-derived
  /// [PublicDemoProjectCandidate]s. Slot 0 is guaranteed realistically
  /// reachable by a founding-caliber engineer (the Balance Guard); every
  /// other slot is an unconstrained seeded draw.
  static List<PublicDemoProjectCandidate> forMonth({
    required int runSeed,
    required int month,
    int count = defaultSlotsPerMonth,
  }) {
    assert(count >= 1);
    return List.generate(count, (index) {
      final project = index == 0
          ? _guaranteedEligibleProject(runSeed: runSeed, month: month)
          : _generateOne(
              runSeed: runSeed,
              month: month,
              identifier: 'slot:$index',
            );
      return _candidateFor(project, _stableId(month, index), runSeed);
    });
  }

  /// Recovers the exact candidate a given [projectId] (as minted by
  /// [forMonth]) represents, purely from `(runSeed, projectId)` — no
  /// save-data dependency, mirroring [PublicDemoSeededRecruitmentGenerator
  /// .regenerateDomainApplicant]. Returns `null` for an id this generator
  /// did not mint.
  static PublicDemoProjectCandidate? regenerate({
    required int runSeed,
    required String projectId,
  }) {
    final offer = PublicDemoClientBook.parseId(projectId);
    if (offer != null) {
      return bookOffer(
        runSeed: runSeed,
        month: offer.month,
        clientId: offer.clientId,
        kind: offer.kind,
      );
    }
    final parsed = _parseId(projectId);
    if (parsed == null) return null;
    final (month, index) = parsed;
    final project = index == 0
        ? _guaranteedEligibleProject(runSeed: runSeed, month: month)
        : _generateOne(
            runSeed: runSeed,
            month: month,
            identifier: 'slot:$index',
          );
    return _candidateFor(project, projectId, runSeed);
  }

  /// 序盤の選択肢を絞る（2026-12-16）: 取引先の帳簿の案件.
  ///
  /// 会社・技術・単価・求める経験は (runSeed, 月, 取引先, 種類) だけで決まる。
  /// 細かな項目（業種・勤務地など）は既存の生成器の1件を土台に借りる.
  static PublicDemoProjectCandidate bookOffer({
    required int runSeed,
    required int month,
    required String clientId,
    required PublicDemoOfferKind kind,
  }) {
    // 業種・勤務地などの土台も月で変えない（同じ案件は同じ中身）.
    final base = _generateOne(
      runSeed: runSeed,
      month: 4,
      identifier: 'book:$clientId:${kind.name}',
    );
    final client = _clientFor(clientId);
    final language = PublicDemoClientBook.languageFor(clientId, kind);
    final project = Project(
      id: PublicDemoClientBook.idFor(month, clientId, kind),
      clientId: client.id,
      title: '${kind.title}（${PublicDemoClientBook.languageLabel(language)}）',
      type: base.type,
      rank: PublicDemoClientBook.rankFor(kind),
      monthlyRate: PublicDemoClientBook.rateFor(
        runSeed: runSeed,
        month: month,
        clientId: clientId,
        kind: kind,
      ),
      durationWeeks: base.durationWeeks,
      applicationDeadlineWeek: base.applicationDeadlineWeek,
      requiredLanguages: [language],
      requiredDatabase: 0,
      requiredNetwork: 0,
      requiredInfrastructure: 0,
      requiredFrontend: 0,
      requiredBackend: 0,
      requiredLeader: 0,
      requiredManager: 0,
      requiredJapaneseLevel: base.requiredJapaneseLevel,
      remotePolicy: PublicDemoWorkStyle.draw(
        runSeed: runSeed,
        projectId: PublicDemoClientBook.idFor(month, clientId, kind),
      ).policy,
      interviewCount: base.interviewCount,
      selectionFlow: base.selectionFlow,
      competitionLevel: base.competitionLevel,
      difficulty: base.difficulty,
      // 分野（2026-12-20）: 取引先の得意分野の案件を出す.
      industry: PublicDemoClientBook.specialtyFieldFor(clientId),
      location: base.location,
      availableStartWeek: base.availableStartWeek,
      plannedDurationMonths: base.plannedDurationMonths,
      workCategory: base.workCategory,
      commercialFlow: base.commercialFlow,
      contractTermMonths: base.contractTermMonths,
      paymentTermDays: client.paymentTermDays,
      settlementRange: PublicDemoSettlement.rangeFor(
        runSeed: runSeed,
        caseId: PublicDemoClientBook.idFor(month, clientId, kind),
      ),
    );
    return PublicDemoProjectCandidate(project: project, client: client);
  }

  static String _stableId(int month, int index) =>
      'project-$month-${index + 1}';

  static (int, int)? _parseId(String id) {
    final parts = id.split('-');
    if (parts.length != 3 || parts[0] != 'project') return null;
    final month = int.tryParse(parts[1]);
    final slot = int.tryParse(parts[2]);
    if (month == null || slot == null || slot < 1) return null;
    return (month, slot - 1);
  }

  static Project _generateOne({
    required int runSeed,
    required int month,
    required String identifier,
  }) {
    final seed = PublicDemoRng.derivedSeed(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.projectGeneration,
      identifier: identifier,
    );
    return ProjectGenerator(
      seed: seed,
      clients: sampleClients,
    ).generate(1, baseWeek: _baseWeekForMonth(month)).single;
  }

  /// Public Demo has no week-granular calendar of its own (state advances by
  /// month only); this is a stable, deterministic stand-in so
  /// [Project.applicationDeadlineWeek] still carries a coherent value —
  /// unused by any Public Demo authority in this phase, exactly like
  /// several other [Project] fields (`contractTermMonths`, ...) it already
  /// carries without Public Demo acting on them yet.
  static int _baseWeekForMonth(int month) => (month - 4) * 4 + 1;

  /// BALANCE GUARD (task requirement): April's initial project pool must
  /// always contain at least one project a founding employee could
  /// realistically target, so a bad [runSeed] alone can never make the game
  /// effectively unclearable from turn one. Rather than hope this holds
  /// statistically, slot 0 is drawn repeatedly (each attempt a genuine,
  /// unmodified [ProjectGenerator] output — never a fabricated project)
  /// until one satisfies [_isRealisticallyTargetable] for either founding
  /// engineer, or [_guardMaxAttempts] is exhausted. This construction makes
  /// the guarantee hold for every month, not only April; only April is
  /// required/tested by this task.
  static Project _guaranteedEligibleProject({
    required int runSeed,
    required int month,
  }) {
    for (var attempt = 0; attempt < _guardMaxAttempts; attempt++) {
      final candidate = _generateOne(
        runSeed: runSeed,
        month: month,
        identifier: 'slot:0:guard:$attempt',
      );
      if (publicDemoInitialEngineerRuntimes.any(
        (engineer) => _isRealisticallyTargetable(candidate, engineer),
      )) {
        return candidate;
      }
    }
    // Exceedingly unlikely given the generator's own distribution (see the
    // Result report's balance-guard section) — falls back to one further
    // genuine draw rather than fabricating a project.
    return _generateOne(
      runSeed: runSeed,
      month: month,
      identifier: 'slot:0:guard:fallback',
    );
  }

  /// A deliberately simple, Phase-4-owned eligibility heuristic for the
  /// Balance Guard only — NOT the real Matching algorithm (out of this
  /// phase's scope; Phase 5 owns that). Reads only fields
  /// [PublicDemoEngineerRuntime] and [Project] already both carry: primary
  /// language, per-domain [TechSkillLevels], and IT experience months.
  static bool _isRealisticallyTargetable(
    Project project,
    PublicDemoEngineerRuntime engineer,
  ) {
    final primarySkill = engineer.languageSkills[engineer.primaryLanguage];
    final experienceMonths = primarySkill?.actualExperienceMonths ?? 0;
    if (project.requiredExperienceMonths > experienceMonths) return false;
    if (project.requiredLanguages.isNotEmpty &&
        !project.requiredLanguages.contains(engineer.primaryLanguage)) {
      return false;
    }
    final tech = engineer.techSkills;
    final requirements = [
      (project.requiredDatabase, tech.database),
      (project.requiredNetwork, tech.network),
      (project.requiredInfrastructure, tech.infrastructure),
      (project.requiredFrontend, tech.frontend),
      (project.requiredBackend, tech.backend),
      (project.requiredLeader, tech.leader),
      (project.requiredManager, tech.manager),
    ];
    return requirements.every((pair) => pair.$1 <= pair.$2);
  }

  /// Resolves [generated]'s client, then bundles the two together under a
  /// stable [id] (see [_withStableId]) — the single place both halves of a
  /// [PublicDemoProjectCandidate] come together, so the client is resolved
  /// exactly once and its own real [Client.paymentTermDays] can correct the
  /// generated [Project]'s copy of the same fact (see [_withStableId]'s own
  /// doc).
  static PublicDemoProjectCandidate _candidateFor(
    Project generated,
    String id,
    int runSeed,
  ) {
    final client = _clientFor(generated.clientId);
    return PublicDemoProjectCandidate(
      project: _withStableId(
        generated,
        id,
        paymentTermDays: client.paymentTermDays,
        remotePolicy: PublicDemoWorkStyle.draw(
          runSeed: runSeed,
          projectId: id,
        ).policy,
        settlementRange: PublicDemoSettlement.rangeFor(
          runSeed: runSeed,
          caseId: id,
        ),
      ),
      client: client,
    );
  }

  static Client _clientFor(String clientId) =>
      clientId == PublicDemoClientBook.directClientId
      ? directPrimeClient
      : sampleClients.firstWhere(
          (client) => client.id == clientId,
          orElse: () => _catalogClientFor(clientId) ?? sampleClients.first,
        );

  /// 具体的な会社の開拓（2026-12-20）: 追加の上位会社は、最初の4社と同じ作りの
  /// [Client] をカタログから組み立てる（旧プロトタイプの名簿には足さない）.
  static Client? _catalogClientFor(String clientId) {
    final company = PublicDemoCompanyCatalog.byId(clientId);
    if (company == null || company.isPartner) return null;
    return Client(
      id: company.id,
      name: company.name,
      specialty: ClientSpecialty.javaBusiness,
      projectGenerationWeight: 1.0,
      projectTypeWeights: const {ProjectType.javaBusiness: 1.0},
      paymentTermDays: company.scale == PublicDemoCompanyScale.large ? 60 : 30,
    );
  }

  /// 製品版 調整1: 直契約の相手（エンド企業）. ほかの案件の生成には出ない.
  static const Client directPrimeClient = Client(
    id: PublicDemoClientBook.directClientId,
    name: 'エンド直契約',
    specialty: ClientSpecialty.javaBusiness,
    projectGenerationWeight: 1.0,
    projectTypeWeights: {ProjectType.pl: 1.0},
    paymentTermDays: 30,
  );

  /// Reconstructs [project] with [id] in place of the generator's own
  /// `project-<seed>-<sequence>` id — every other field passes through
  /// unchanged, EXCEPT [paymentTermDays]. Needed because the stable id
  /// scheme below (mirroring [PublicDemoSeededRecruitmentGenerator]'s
  /// candidate ids) deliberately does not depend on `runSeed`, only on
  /// `(month, slot)`, so a project's identity is stable across an id-only
  /// lookup regardless of which playthrough produced it — but
  /// [ProjectGenerator] itself has no way to know that convention, since its
  /// own id is a function of the seed it was given.
  ///
  /// [paymentTermDays] is supplied by the caller (the resolved [Client]'s
  /// own value — see [_candidateFor]) rather than read from [project]:
  /// [ProjectGenerator] never populates this field itself (it stays at
  /// [Project]'s own `30` default regardless of which client was picked —
  /// see the identical pre-existing gap/workaround documented at
  /// `lib/ui/engineers/engineer_detail_screen.dart`'s `paymentTermDaysById`
  /// call sites). Passing the client's real term through here means this
  /// adapter's own [Project.paymentTermDays] agrees with
  /// [PublicDemoProjectCandidate.client] instead of silently reproducing
  /// that same main-engine gap for a client with a 60-day term (Future Web,
  /// Nova Infra).
  static Project _withStableId(
    Project project,
    String id, {
    required int paymentTermDays,
    required RemotePolicy remotePolicy,
    required SettlementRange settlementRange,
  }) => Project(
    id: id,
    clientId: project.clientId,
    title: project.title,
    type: project.type,
    rank: project.rank,
    monthlyRate: project.monthlyRate,
    durationWeeks: project.durationWeeks,
    applicationDeadlineWeek: project.applicationDeadlineWeek,
    requiredLanguages: project.requiredLanguages,
    requiredDatabase: project.requiredDatabase,
    requiredNetwork: project.requiredNetwork,
    requiredInfrastructure: project.requiredInfrastructure,
    requiredFrontend: project.requiredFrontend,
    requiredBackend: project.requiredBackend,
    requiredLeader: project.requiredLeader,
    requiredManager: project.requiredManager,
    requiredJapaneseLevel: project.requiredJapaneseLevel,
    remotePolicy: remotePolicy,
    interviewCount: project.interviewCount,
    selectionFlow: project.selectionFlow,
    competitionLevel: project.competitionLevel,
    difficulty: project.difficulty,
    industry: project.industry,
    location: project.location,
    availableStartWeek: project.availableStartWeek,
    plannedDurationMonths: project.plannedDurationMonths,
    workCategory: project.workCategory,
    commercialFlow: project.commercialFlow,
    contractTermMonths: project.contractTermMonths,
    paymentTermDays: paymentTermDays,
    settlementRange: settlementRange,
  );
}
