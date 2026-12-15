import 'public_demo_price_tier.dart';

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
  final PublicDemoPriceTier? priceTier;

  /// 再設計 第1段階: ¥/month this assignment bills — the revenue this
  /// engineer generates while assigned. Fixed for the contract's life
  /// (contract renewal / re-pricing is stage 2). `null` exactly when
  /// [priceTier] is.
  final int? monthlyRate;

  bool get isPriced => priceTier != null && monthlyRate != null;

  /// Returns this assignment billed at [rate] in [tier]. Identity and
  /// order-state fields are carried forward unchanged.
  PublicDemoAssignment withPricing(PublicDemoPriceTier tier, int rate) =>
      _rebuild(priceTier: tier, monthlyRate: rate);

  /// Returns this assignment with its price cleared, so the next pricing
  /// pass prices it as a new contract (a late-year re-order that reuses an
  /// existing row).
  PublicDemoAssignment withoutPricing() =>
      isPriced ? _rebuild(clearPricing: true) : this;

  PublicDemoAssignment _rebuild({
    PublicDemoPriceTier? priceTier,
    int? monthlyRate,
    bool clearPricing = false,
  }) => PublicDemoAssignment(
    engineerId: engineerId,
    engineerName: engineerName,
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
    'priceTier': priceTier?.name,
    'monthlyRate': monthlyRate,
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
    final priceTierRaw = json['priceTier'];
    final priceTier = PublicDemoPriceTier.fromName(priceTierRaw);
    if (priceTierRaw != null && priceTier == null) {
      throw const FormatException('Invalid assignment priceTier');
    }
    final monthlyRateRaw = json['monthlyRate'];
    if (monthlyRateRaw != null &&
        (monthlyRateRaw is! int ||
            priceTier == null ||
            monthlyRateRaw < priceTier.minRate ||
            monthlyRateRaw > priceTier.maxRate)) {
      throw const FormatException('Invalid assignment monthlyRate');
    }
    if ((priceTier == null) != (monthlyRateRaw == null)) {
      throw const FormatException('Invalid assignment pricing');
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
    );
  }

  /// See [fromJson]'s own `monthsCredited` validation doc: the fiscal
  /// year's full internal-month span (4 through 15 inclusive), the
  /// genuine upper bound on how many months any single assignment could
  /// ever be credited for.
  static const int _maxMonthsCredited = 12;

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
