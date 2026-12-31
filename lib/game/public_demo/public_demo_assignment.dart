import 'public_demo_play_mode.dart';
import 'public_demo_position.dart';

enum PublicDemoNextOrderStatus { undecided, offered, accepted, notOffered }

enum PublicDemoReplacementStage {
  none,
  selling,
  introduced,
  partnerPassed,
  partnerFailed,
  clientPassed,
  clientFailed,
  ordered,
}

class PublicDemoAssignment {
  const PublicDemoAssignment({
    required this.engineerId,
    required this.engineerName,
    required this.projectName,
    required this.deliveryPressure,
    required this.budgetHealth,
    required this.humanity,
    this.nextOrderStatus = PublicDemoNextOrderStatus.undecided,
    this.replacementStage = PublicDemoReplacementStage.none,
    this.fieldEvaluation = 50,
    this.projectId,
    this.monthsCredited = 0,
    this.priceTier,
    this.monthlyRate,
    this.contractEndMonth,
    this.contractTermMonths,
    this.clientRelation,
    this.renewalCount = 0,
    this.clientId,
  });
  final String engineerId, engineerName, projectName;
  final int deliveryPressure, budgetHealth, humanity;
  final PublicDemoNextOrderStatus nextOrderStatus;
  final PublicDemoReplacementStage replacementStage;
  final int fieldEvaluation;

  /// CORE-GAMEPLAY Phase 7A (Assignment Lifecycle): the real Phase 4/5/6
  /// [Project] id this assignment actually represents, when it was created
  /// from a genuine, project-bound Phase 6 project-interview pass (see
  /// [PublicDemoEngineerSales.genuineInterviewProjectId]). `null` for every
  /// assignment created before this field existed, and for one still built
  /// from the generic, project-agnostic interview path (a founding-engineer
  /// template, or an `evaluateInterview` pass with no [Project] concept at
  /// all) — a stable identity marker, resolvable back to the full
  /// [Project]/[Client] at any time via
  /// [PublicDemoSeededProjectGenerator.regenerate], exactly like
  /// [PublicDemoMatchingProposal.projectId] already is. Deliberately not a
  /// [copyWith] parameter: like [engineerId]/[projectName], this is
  /// identity fixed at creation, never a mutable per-month decision field.
  final String? projectId;

  /// CORE-GAMEPLAY Phase 7B (Career History / SkillSheet Growth): the exact
  /// number of months [PublicDemoWorkflowState.creditAssignmentMonths] has
  /// credited THIS assignment — incremented by exactly 1, at most once per
  /// month, in lockstep with [PublicDemoGrowthEngine]'s own one-time-per-
  /// month `source: assignment` application (see
  /// [PublicDemoAggregate.endAssignment]'s own doc for why this, not a
  /// calendar month span, is the only honest measure of "months actually
  /// worked" — a player may leave `nextOrderStatus == notOffered` for
  /// several months before finally ending the assignment, and none of
  /// those idle months ever earned assignment-sourced growth). This is the
  /// single source [PublicDemoAggregate.endAssignment] reads for a real,
  /// ended assignment's [CareerHistoryEntry.experienceMonths] — never a
  /// second, independently-computed figure. `0` for every assignment ended
  /// before this field existed (a legacy save's in-flight assignment simply
  /// starts counting from the moment it is loaded under this field, never
  /// retroactively inferred — see [fromJson]'s own doc).
  final int monthsCredited;

  /// 再設計 第1段階: the price band this contract was priced in, fixed
  /// when the order became an assignment (see
  /// [PublicDemoAssignmentPricing.priceUnpriced]). `null` only for an
  /// assignment created before stage 1 (legacy save) or one created in the
  /// same transition that has not been priced yet.
  final PublicDemoPosition? priceTier;

  /// 再設計 第1段階: ¥/month this assignment bills — the revenue this
  /// engineer generates while assigned. Fixed for the contract's life
  /// (contract renewal / re-pricing is stage 2). `null` exactly when
  /// [priceTier] is.
  final int? monthlyRate;

  /// 再設計 第2段階（契約期限）: the last internal month this contract
  /// runs (inclusive). At that month's close the contract is renewed or
  /// ends ([PublicDemoContract]). `null` only for an assignment no
  /// committed transition has given a term yet (a legacy save's in-flight
  /// assignment, given one at its next commit).
  final int? contractEndMonth;

  /// 再設計 第2段階: the contract's length in months — 3 (standard) or 6
  /// (a stable case, and every lead/team case). A renewal runs another
  /// term of the same length.
  final int? contractTermMonths;

  /// 再設計 第2段階: 客先関係 (0–100). Moves every month with the
  /// engineer's satisfaction and drops on a failed price negotiation;
  /// with satisfaction it decides whether a renewal succeeds.
  final int? clientRelation;

  /// 再設計 第2段階: how many times this contract has been renewed.
  final int renewalCount;

  /// 取引先の倒産: 案件の id がない契約（増員の要請など）の参画先の取引先.
  /// [projectId] のある契約では null（取引先は案件の id から分かる）.
  final String? clientId;

  bool get hasContractTerm =>
      contractEndMonth != null &&
      contractTermMonths != null &&
      clientRelation != null;

  bool get isPriced => priceTier != null && monthlyRate != null;

  /// 再設計 第2段階: this contract given its first term.
  PublicDemoAssignment withContractTerm({
    required int endMonth,
    required int termMonths,
    required int clientRelation,
  }) => _rebuild(
    contractEndMonth: endMonth,
    contractTermMonths: termMonths,
    clientRelation: clientRelation,
  );

  /// 再設計 第2段階: this contract after a renewal (another term of the
  /// same length; [raise] is added to the monthly rate when a price
  /// negotiation succeeded) or after a monthly relation change.
  PublicDemoAssignment withContractChange({
    int? endMonth,
    int raise = 0,
    int? clientRelation,
    bool renewed = false,
  }) => _rebuild(
    contractEndMonth: endMonth,
    monthlyRate: raise == 0 || monthlyRate == null
        ? null
        : monthlyRate! + raise,
    clientRelation: clientRelation?.clamp(0, 100),
    renewalCount: renewed ? renewalCount + 1 : null,
  );

  /// Returns this assignment billed at [rate] in [tier]. Identity and
  /// order-state fields are carried forward unchanged.
  PublicDemoAssignment withPricing(PublicDemoPosition tier, int rate) =>
      _rebuild(priceTier: tier, monthlyRate: rate);

  /// Returns this assignment with its price cleared, so the next pricing
  /// pass prices it as a new contract (a late-year re-order that reuses an
  /// existing row).
  PublicDemoAssignment withoutPricing() =>
      isPriced ? _rebuild(clearPricing: true) : this;

  /// 社員エディット（2026-12-18）: 名前だけを変えた同じ契約.
  PublicDemoAssignment renamed(String name) =>
      name == engineerName ? this : _rebuild(engineerName: name);

  PublicDemoAssignment _rebuild({
    String? engineerName,
    PublicDemoPosition? priceTier,
    int? monthlyRate,
    bool clearPricing = false,
    int? contractEndMonth,
    int? contractTermMonths,
    int? clientRelation,
    int? renewalCount,
  }) => PublicDemoAssignment(
    engineerId: engineerId,
    engineerName: engineerName ?? this.engineerName,
    projectName: projectName,
    deliveryPressure: deliveryPressure,
    budgetHealth: budgetHealth,
    humanity: humanity,
    nextOrderStatus: nextOrderStatus,
    replacementStage: replacementStage,
    fieldEvaluation: fieldEvaluation,
    projectId: projectId,
    monthsCredited: monthsCredited,
    priceTier: clearPricing ? null : (priceTier ?? this.priceTier),
    monthlyRate: clearPricing ? null : (monthlyRate ?? this.monthlyRate),
    // 再設計 第2段階: a re-priced (new) contract also gets a new term.
    contractEndMonth: clearPricing
        ? null
        : (contractEndMonth ?? this.contractEndMonth),
    contractTermMonths: clearPricing
        ? null
        : (contractTermMonths ?? this.contractTermMonths),
    clientRelation: clearPricing
        ? null
        : (clientRelation ?? this.clientRelation),
    renewalCount: clearPricing ? 0 : (renewalCount ?? this.renewalCount),
    clientId: clientId,
  );

  bool willOfferNextMonthFor(int actualCapability) =>
      (actualCapability * 35 +
              humanity * 20 +
              budgetHealth * 30 +
              (100 - deliveryPressure) * 15) ~/
          100 >=
      60;
  int replacementPartnerScoreFor(int actualCapability) =>
      (actualCapability * 55 + humanity * 25 + budgetHealth * 20) ~/ 100;
  int replacementClientScoreFor(int actualCapability) =>
      (actualCapability * 60 + humanity * 25 + budgetHealth * 15) ~/ 100;
  PublicDemoAssignment copyWith({
    PublicDemoNextOrderStatus? nextOrderStatus,
    PublicDemoReplacementStage? replacementStage,
    int? fieldEvaluation,
    int? monthsCredited,
  }) => PublicDemoAssignment(
    engineerId: engineerId,
    engineerName: engineerName,
    projectName: projectName,
    deliveryPressure: deliveryPressure,
    budgetHealth: budgetHealth,
    humanity: humanity,
    nextOrderStatus: nextOrderStatus ?? this.nextOrderStatus,
    replacementStage: replacementStage ?? this.replacementStage,
    fieldEvaluation: fieldEvaluation ?? this.fieldEvaluation,
    // Identity, not a mutable per-month decision field (see this field's
    // own doc) — always carried forward unchanged, exactly like
    // engineerId/projectName/deliveryPressure/budgetHealth/humanity above,
    // never one of copyWith's own parameters.
    projectId: projectId,
    // Phase 7B: unlike projectId, this genuinely needs to be settable —
    // [PublicDemoWorkflowState.creditAssignmentMonths] is the sole
    // production caller that ever passes a non-null value here.
    monthsCredited: monthsCredited ?? this.monthsCredited,
    // 再設計 第1段階: a contract's price is fixed for its life — carried
    // forward unchanged, like the identity fields above.
    priceTier: priceTier,
    monthlyRate: monthlyRate,
    // 再設計 第2段階: the contract term is fixed by its own transitions
    // ([withContractTerm]/[withContractChange]), never by a decision field.
    contractEndMonth: contractEndMonth,
    contractTermMonths: contractTermMonths,
    clientRelation: clientRelation,
    renewalCount: renewalCount,
    clientId: clientId,
  );

  Map<String, dynamic> toJson() => {
    'engineerId': engineerId,
    'engineerName': engineerName,
    'projectName': projectName,
    'deliveryPressure': deliveryPressure,
    'budgetHealth': budgetHealth,
    'humanity': humanity,
    'nextOrderStatus': nextOrderStatus.name,
    'replacementStage': replacementStage.name,
    'fieldEvaluation': fieldEvaluation,
    // Additive (CORE-GAMEPLAY Phase 7A): `null` for any assignment with no
    // genuine Phase 6 project-bound pass behind it — never fabricated on
    // encode. See this field's own doc above.
    'projectId': projectId,
    // Additive (CORE-GAMEPLAY Phase 7B): see [monthsCredited]'s own doc.
    'monthsCredited': monthsCredited,
    // Additive (再設計 第1段階): `null` for an unpriced/legacy assignment.
    'priceTier': priceTier?.saveName,
    'monthlyRate': monthlyRate,
    // Additive (再設計 第2段階): omitted for an assignment with no term yet.
    if (contractEndMonth != null) 'contractEndMonth': contractEndMonth,
    if (contractTermMonths != null) 'contractTermMonths': contractTermMonths,
    if (clientRelation != null) 'clientRelation': clientRelation,
    if (renewalCount != 0) 'renewalCount': renewalCount,
    // Additive: only for a contract with a client but no project id.
    if (clientId != null) 'clientId': clientId,
  };

  factory PublicDemoAssignment.fromJson(Map<String, dynamic> json) {
    T required<T>(String key) {
      final value = json[key];
      if (value is! T) throw FormatException('Invalid assignment $key');
      return value;
    }

    final nextOrderName = required<String>('nextOrderStatus');
    final replacementName = required<String>('replacementStage');
    final nextOrder = PublicDemoNextOrderStatus.values
        .where((value) => value.name == nextOrderName)
        .firstOrNull;
    final replacement = PublicDemoReplacementStage.values
        .where((value) => value.name == replacementName)
        .firstOrNull;
    if (nextOrder == null || replacement == null) {
      throw const FormatException('Invalid assignment state');
    }
    // Additive (CORE-GAMEPLAY Phase 7A): absent on any save written before
    // this field existed — `null` there, exactly reproducing the
    // no-genuine-project-link semantics every such assignment already had.
    // Present-but-non-string is rejected as malformed, matching this file's
    // own convention for every other typed field.
    final projectId = json['projectId'];
    if (projectId != null && projectId is! String) {
      throw const FormatException('Invalid assignment projectId');
    }
    // Codex P2 fix (PR #216): a hand-edited/corrupted save could otherwise
    // supply a negative `monthsCredited` (silently suppressing
    // [PublicDemoAggregate.endAssignment]'s CareerHistory write via its own
    // `<= 0` skip guard) or an implausibly large one (fabricating a career
    // duration no real playthrough could ever produce). [_maxMonthsCredited]
    // is the fiscal year's own full internal-month span (4-15 inclusive,
    // 12 months) — the genuine upper bound on how many months any single
    // assignment could ever be credited for, even if it were credited every
    // month from April through March without interruption. Present-but-out-
    // of-range is rejected as malformed, matching this file's own
    // `projectId`/`nextOrderStatus` convention; absent still defaults to `0`
    // exactly as before.
    final monthsCreditedRaw = json['monthsCredited'];
    if (monthsCreditedRaw != null &&
        (monthsCreditedRaw is! int ||
            monthsCreditedRaw < 0 ||
            monthsCreditedRaw > _maxMonthsCredited)) {
      throw const FormatException('Invalid assignment monthsCredited');
    }
    // Additive (再設計 第1段階): absent on any save written before stage 1
    // — unpriced there. Present-but-malformed is rejected, matching this
    // file's own convention; a tier without a rate (or the reverse) is
    // malformed too.
    //
    // 再設計 第4段階: the floor allows the random events' mid-contract cuts
    // ([maxEventRateCutTotal]) — a 予算削減 can leave a contract priced at
    // its band's floor 3万 below it, a state the game itself creates and
    // must be able to save and reload.
    final priceTierRaw = json['priceTier'];
    final priceTier = PublicDemoPosition.fromName(priceTierRaw);
    if (priceTierRaw != null && priceTier == null) {
      throw const FormatException('Invalid assignment priceTier');
    }
    // Additive (再設計 第2段階): absent on any save written before stage 2.
    // The three term fields are all present or all absent.
    final endRaw = json['contractEndMonth'];
    final termRaw = json['contractTermMonths'];
    final relationRaw = json['clientRelation'];
    final renewalRaw = json['renewalCount'] ?? 0;
    final termFields = [endRaw, termRaw, relationRaw];
    if (termFields.any((v) => v != null) &&
        (termFields.any((v) => v is! int) ||
            (endRaw as int) < 4 ||
            endRaw > _maxContractEndMonth ||
            ![3, 6].contains(termRaw) ||
            (relationRaw as int) < 0 ||
            relationRaw > 100)) {
      throw const FormatException('Invalid assignment contract');
    }
    // 製品版3モード: 上の2つの上限は1年分. 年をまたいで続く契約は、終わる
    // 月の年（何年目か）の分だけ広げる（体験版の1年目の契約は1倍のまま）.
    final rateYears = endRaw is int && endRaw >= 4
        ? PublicDemoCalendar.yearOf(endRaw)
        : 1;
    final monthlyRateRaw = json['monthlyRate'];
    if (monthlyRateRaw != null &&
        (monthlyRateRaw is! int ||
            priceTier == null ||
            monthlyRateRaw <
                priceTier.minRate - maxEventRateCutTotal * rateYears ||
            monthlyRateRaw >
                priceTier.maxRate + maxNegotiatedRaiseTotal * rateYears)) {
      throw const FormatException('Invalid assignment monthlyRate');
    }
    if ((priceTier == null) != (monthlyRateRaw == null)) {
      throw const FormatException('Invalid assignment pricing');
    }
    if (renewalRaw is! int || renewalRaw < 0 || renewalRaw > _maxRenewals) {
      throw const FormatException('Invalid assignment renewalCount');
    }
    final clientId = json['clientId'];
    if (clientId != null && clientId is! String) {
      throw const FormatException('Invalid assignment clientId');
    }
    return PublicDemoAssignment(
      engineerId: required<String>('engineerId'),
      engineerName: required<String>('engineerName'),
      projectName: required<String>('projectName'),
      deliveryPressure: required<int>('deliveryPressure'),
      budgetHealth: required<int>('budgetHealth'),
      humanity: required<int>('humanity'),
      nextOrderStatus: nextOrder,
      replacementStage: replacement,
      fieldEvaluation: required<int>('fieldEvaluation'),
      projectId: projectId as String?,
      // Additive (CORE-GAMEPLAY Phase 7B): absent on any save written
      // before this field existed — `0` there, exactly reproducing "no
      // months credited yet under this field's own tracking" for a
      // pre-Phase-7B in-flight assignment (see [monthsCredited]'s own
      // doc) rather than fabricating a retroactive figure. Validated
      // in-range above.
      monthsCredited: monthsCreditedRaw as int? ?? 0,
      priceTier: priceTier,
      monthlyRate: monthlyRateRaw as int?,
      contractEndMonth: endRaw as int?,
      contractTermMonths: termRaw as int?,
      clientRelation: relationRaw as int?,
      renewalCount: renewalRaw,
      clientId: clientId as String?,
    );
  }

  /// 再設計 第2段階: the most a contract's rate can exceed its band's own
  /// ceiling through successful +¥50,000 renewal negotiations within one
  /// fiscal year (at most three renewals of a 3-month contract).
  static const int maxNegotiatedRaiseTotal = 150000;

  /// 再設計 第4段階: the most the random events can lower a contract's rate
  /// within one fiscal year, below its band's own floor. Each event kind
  /// happens at most once a year: 予算削減の打診 −3万 (受け入れ・交渉不調;
  /// 歩み寄りは−1万) and 案件の早期終了の値引き更新 −2万 — both may hit the
  /// same contract. The rate itself is never clamped (display and revenue
  /// keep the cut price); this only widens what [fromJson] accepts.
  static const int maxEventRateCutTotal = 50000;

  /// See [fromJson]'s own `monthsCredited` validation doc: the fiscal
  /// year's full internal-month span (4 through 15 inclusive), the
  /// genuine upper bound on how many months any single assignment could
  /// ever be credited for.
  ///
  /// 製品版3モード: 年をまたいで更新が続く契約もあるので、一番長いプレイ
  /// （破産まで、10年）の月数を上限にする.
  static const int _maxMonthsCredited = 12 * 10;

  /// 製品版3モード: 契約の終わる月は、一番長いプレイの最後の月から
  /// 6か月先まで（体験版の上限30は1年目だけの値だった）.
  static final int _maxContractEndMonth =
      PublicDemoCalendar.lastMonthOfYear(
        PublicDemoPlayMode.untilBankruptcyMaxYears,
      ) +
      6;

  /// 製品版3モード: 更新回数の上限（3か月契約を10年続けても収まる数）.
  static const int _maxRenewals = 4 * 10;

  /// Assignment fallback for any ordered employee, including a post-join hire.
  /// [projectId] (CORE-GAMEPLAY Phase 7A) is the real, genuine Phase 6
  /// project-bound pass this assignment represents, when the caller has one
  /// — see this class's own [projectId] doc; omitted (`null`) for the
  /// generic, project-agnostic path, exactly as before this field existed.
  factory PublicDemoAssignment.forOrderedEngineer({
    required String engineerId,
    required String engineerName,
    required int humanity,
    String? projectId,
  }) => PublicDemoAssignment(
    engineerId: engineerId,
    engineerName: engineerName,
    projectName: '新規開発支援',
    deliveryPressure: 50,
    budgetHealth: 70,
    humanity: humanity,
    projectId: projectId,
  );
}

const publicDemoInitialAssignments = <PublicDemoAssignment>[
  PublicDemoAssignment(
    engineerId: 'eng-01',
    engineerName: '佐藤 健',
    projectName: '販売管理システム開発',
    deliveryPressure: 45,
    budgetHealth: 75,
    humanity: 70,
  ),
  PublicDemoAssignment(
    engineerId: 'eng-02',
    engineerName: '鈴木 葵',
    projectName: '業務アプリ改修',
    deliveryPressure: 72,
    budgetHealth: 48,
    humanity: 66,
  ),
];
