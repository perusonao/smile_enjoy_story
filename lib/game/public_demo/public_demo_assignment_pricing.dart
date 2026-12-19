import 'public_demo_assignment.dart';
import 'public_demo_client_book.dart';
import 'public_demo_contract.dart';
import 'public_demo_price_tier.dart';
import 'public_demo_privacy_cert.dart';
import 'public_demo_project_generator.dart';
import 'public_demo_rate_negotiation.dart';
import 'public_demo_sales_rep.dart';
import 'public_demo_skill_sheet_padding.dart';
import 'public_demo_state.dart';
import 'public_demo_workflow_state.dart';

/// 再設計 第1段階（経済構造）: prices every contract by its own price band
/// instead of the old flat ¥600,000 × assigned headcount.
///
/// A contract is priced exactly once, the first time the aggregate commits
/// a transition that contains it (see [priceUnpriced]); its tier is the best
/// single-person band the engineer qualifies for at that moment
/// ([PublicDemoPriceTierEligibility.bestSinglePersonTier]) and its ¥/month
/// is drawn deterministically from `(runSeed, month, contract identity)`.
/// Lead/team bands are defined and judged
/// ([PublicDemoPriceTierEligibility.judge]) but no order path offers them
/// yet — that is stage 2 (team-project events).
class PublicDemoAssignmentPricing {
  const PublicDemoAssignmentPricing._();

  /// Rate used for an assignment that genuinely has no price — only ever a
  /// legacy (pre-stage-1) in-flight assignment that no transition has
  /// re-committed yet, or headcount the revenue counter carries with no
  /// matching assignment row. The entry band's midpoint: the cheapest
  /// honest price, never an inflated one.
  static int get unpricedAssignmentRate =>
      PublicDemoPriceTierRate.midpoint(PublicDemoPriceTier.entry);

  /// Lv of [engineerId] right now, from its runtime capability. An engineer
  /// with no runtime yet (never expected for an assigned engineer once the
  /// close that joins them commits) is treated as Lv1.
  static int levelFor(PublicDemoState state, String engineerId) {
    final runtime = state.runtimeForOrNull(engineerId);
    if (runtime == null) return 1;
    return PublicDemoEngineerLevel.fromCapability(runtime.actualCapability);
  }

  /// Client id the assignment's real project belongs to, or `null` for a
  /// generic (project-agnostic) assignment.
  static String? clientIdFor(PublicDemoState state, PublicDemoAssignment a) {
    final projectId = a.projectId;
    if (projectId == null) return null;
    return PublicDemoSeededProjectGenerator.regenerate(
      runSeed: state.runSeed,
      projectId: projectId,
    )?.client.id;
  }

  /// The tier/context [assignment] would be priced at under [state] and
  /// [workflow] (used both for pricing and for the player-facing
  /// explanation of why a band is or is not open).
  static PublicDemoPriceTierContext contextFor({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required PublicDemoAssignment assignment,
  }) {
    final clientId = clientIdFor(state, assignment);
    final hasCoworker =
        clientId != null &&
        workflow.assignments.any(
          (other) =>
              other.engineerId != assignment.engineerId &&
              clientIdFor(state, other) == clientId,
        );
    return PublicDemoPriceTierContext(
      month: state.month,
      engineerLevel: levelFor(state, assignment.engineerId),
      // Pマーク／ISMS（2026-12-20）: 取得していると、上位・直契約の人数の条件を
      // 少ない人数で満たす.
      companyEngineerCount:
          state.engineerCount +
          PublicDemoPrivacy.headcountReliefIn(state.management, state.month),
      hasCoworkerAtSameClient: hasCoworker,
    );
  }

  /// Prices every still-unpriced assignment of [workflow] under [state].
  /// Returns [workflow] itself (identical) when nothing needed pricing, so
  /// it is safe to call on every committed transition.
  static PublicDemoWorkflowState priceUnpriced({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) => _withTerms(
    state: state,
    workflow: _priceOnly(state: state, workflow: workflow),
  );

  /// 再設計 第2段階（契約期限）: gives every priced contract without a term
  /// its first term — 3 months, or 6 for a stable case — starting in July
  /// for an April–June order (the June continuation check stays its trial
  /// period) and in its own month otherwise. Returns [workflow] itself
  /// (identical) when nothing needed a term.
  static PublicDemoWorkflowState _withTerms({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    if (workflow.assignments.every((a) => !a.isPriced || a.hasContractTerm)) {
      return workflow;
    }
    final terms = <String, (int, int, int)>{};
    for (final assignment in workflow.assignments) {
      if (!assignment.isPriced || assignment.hasContractTerm) continue;
      final start = PublicDemoContract.termStartFor(state.month);
      final term = PublicDemoContract.termFor(
        runSeed: state.runSeed,
        startMonth: start,
        contractIdentity:
            '${assignment.engineerId}:'
            '${assignment.projectId ?? assignment.projectName}',
      );
      // 単価交渉（2026-12-18）: 面談直後の交渉が通らなかった契約は、
      // 客先との関係が少し低いところから始まる.
      final projectId = assignment.projectId;
      final failedNegotiation =
          projectId != null &&
          state.management.clientBook.isNegotiationFailed(
            assignment.engineerId,
            projectId,
          );
      final relation =
          PublicDemoContract.initialRelationFor(assignment, term) -
          (failedNegotiation
              ? PublicDemoRateNegotiation.newContractFailRelationPenalty
              : 0);
      terms[assignment.engineerId] = (
        start + term - 1,
        term,
        relation < 0 ? 0 : relation,
      );
    }
    return workflow.withContractTerms(terms);
  }

  /// 帳簿の案件の契約単価（帳簿の案件でなければ null）: 案件の単価に、
  /// 盛り（+1段）・期待値の下げすぎ（−1段）・営業担当の上乗せを足したもの.
  /// [withNegotiation] が true なら、面談直後の単価交渉が通った分も足す
  /// （単価帯の上限+5万円まで）. 受注の前に「提示単価」を見せるときは false.
  static (PublicDemoPriceTier, int)? bookContractPrice({
    required PublicDemoState state,
    required String engineerId,
    required String? projectId,
    bool withNegotiation = true,
  }) {
    if (projectId == null || !PublicDemoClientBook.isBookProjectId(projectId)) {
      return null;
    }
    final offerRate = PublicDemoSeededProjectGenerator.regenerate(
      runSeed: state.runSeed,
      projectId: projectId,
    )?.monthlyRate;
    if (offerRate == null) return null;
    final book = state.management.clientBook;
    // スキルシートの「盛り」（2026-12-17）: 盛って出した人は単価帯が
    // 1段（5万円）上がる.
    final padded = book.isPadded(engineerId, projectId);
    // 面談ミニゲーム（2026-12-17）: 期待値を下げすぎたら1段下がる.
    final lowered = book.isRateLowered(engineerId, projectId);
    final contractRate =
        offerRate +
        (padded ? PublicDemoSkillSheetPadding.rateBump : 0) -
        (lowered ? PublicDemoSkillSheetPadding.rateBump : 0);
    // 単価が入る帯で契約する（帳簿の案件の単価は、どれかの帯の中にある）.
    final bookTier =
        PublicDemoClientBook.parseId(projectId)?.kind ==
            PublicDemoOfferKind.directPrime
        ? PublicDemoPriceTier.prime
        : PublicDemoPriceTier.singlePersonTiers.lastWhere(
            (t) => contractRate >= t.minRate,
            orElse: () => PublicDemoPriceTier.entry,
          );
    final offered =
        contractRate +
        PublicDemoSalesRep.newContractPremiumIn(state, month: state.month);
    // 単価交渉（2026-12-18）: 面談合格の直後に交渉が通っていれば+5万円.
    final negotiated =
        withNegotiation && book.isRateNegotiated(engineerId, projectId);
    return (
      bookTier,
      negotiated
          ? PublicDemoRateNegotiation.raisedRate(rate: offered, tier: bookTier)
          : offered,
    );
  }

  static PublicDemoWorkflowState _priceOnly({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    if (workflow.assignments.every((a) => a.isPriced)) return workflow;
    final pricing = <String, (PublicDemoPriceTier, int)>{};
    for (final assignment in workflow.assignments) {
      if (assignment.isPriced) continue;
      final tier = PublicDemoPriceTierEligibility.bestSinglePersonTier(
        contextFor(state: state, workflow: workflow, assignment: assignment),
      );
      final identity =
          '${assignment.engineerId}:'
          '${assignment.projectId ?? assignment.projectName}';
      // 序盤の選択肢を絞る（2026-12-16）: 取引先の帳簿の案件は、その案件の
      // 単価で契約する（営業担当の上乗せは同じ）.
      final book = bookContractPrice(
        state: state,
        engineerId: assignment.engineerId,
        projectId: assignment.projectId,
      );
      if (book != null) {
        pricing[assignment.engineerId] = book;
        continue;
      }
      var rate = PublicDemoPriceTierRate.draw(
        tier: tier,
        runSeed: state.runSeed,
        month: state.month,
        contractIdentity: identity,
      );
      // 再設計 第2段階: a sales rep negotiates every new contract — the
      // better of two draws inside the band, plus the rep's premium
      // ([PublicDemoSalesRep.newContractPremium]).
      if (state.management.salesRepActiveIn(state.month)) {
        final second = PublicDemoPriceTierRate.draw(
          tier: tier,
          runSeed: state.runSeed,
          month: state.month,
          contractIdentity: '$identity:salesRep',
        );
        if (second > rate) rate = second;
        rate += PublicDemoSalesRep.newContractPremiumIn(
          state,
          month: state.month,
        );
      }
      pricing[assignment.engineerId] = (tier, rate);
    }
    return workflow.withAssignmentPricing(pricing);
  }

  /// ¥/month of each engineer the revenue counter
  /// ([PublicDemoState.engineersAssigned]) bills for this month, reconciled
  /// to that counter: the rates of [workflow]'s assigned engineers for
  /// [PublicDemoState.month] first, then the other priced assignment rows,
  /// cut to the counter, then padded with [unpricedAssignmentRate] when the
  /// counter exceeds the roster. The
  /// counter stays the single authority on *how many* engineers bill; the
  /// roster only says *at what price*.
  static List<int> assignedRates({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) => [
    for (final billing in assignedBillings(state: state, workflow: workflow))
      billing.rate,
  ];

  /// お金の見込み統一（2026-12-17）: [assignedRates] with the engineer each
  /// rate belongs to, in the same order and reconciled to the same counter
  /// ([PublicDemoState.engineersAssigned]). Padding rows (the counter
  /// billing more engineers than the roster names) have no engineer.
  /// [assignedRates] is built from this, so the two never disagree.
  static List<PublicDemoBilling> assignedBillings({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    final count = state.engineersAssigned < 0 ? 0 : state.engineersAssigned;
    final ids = workflow.assignedEngineerIds(month: state.month);
    // When the counter bills more engineers than the month's filtered
    // roster names (a legacy close path that set the counter directly),
    // the remaining assignment rows' own contract rates come next, before
    // the unpriced fallback: a priced contract is never billed at the
    // fallback just because its next-order answer is still open.
    final billings = <PublicDemoBilling>[
      for (final assignment in workflow.assignments)
        if (ids.contains(assignment.engineerId))
          PublicDemoBilling(
            assignment.engineerId,
            assignment.monthlyRate ?? unpricedAssignmentRate,
          ),
      for (final assignment in workflow.assignments)
        if (!ids.contains(assignment.engineerId) &&
            assignment.monthlyRate != null)
          PublicDemoBilling(assignment.engineerId, assignment.monthlyRate!),
    ];
    if (billings.length > count) return billings.sublist(0, count);
    return [
      ...billings,
      for (var i = billings.length; i < count; i++)
        PublicDemoBilling(null, unpricedAssignmentRate),
    ];
  }
}

/// One engineer's monthly billing ([PublicDemoAssignmentPricing
/// .assignedBillings]); [engineerId] is `null` for a padding row.
class PublicDemoBilling {
  const PublicDemoBilling(this.engineerId, this.rate);

  final String? engineerId;
  final int rate;
}
