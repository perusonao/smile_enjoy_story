import 'public_demo_contract.dart';
import 'public_demo_employee_traits.dart';
import 'public_demo_nurture.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_management_state.dart';
import 'public_demo_position.dart';
import 'public_demo_price_tier.dart';
import 'public_demo_rng.dart';
import 'public_demo_sales.dart';
import 'public_demo_sales_rep.dart';
import 'public_demo_satisfaction.dart';
import 'public_demo_state.dart';
import 'public_demo_workflow_state.dart';

/// 再設計 第2段階「判断の密度」: 9月のリード案件（2名同時、Lv4を含む）と
/// 10月のチーム案件（3名、Lv4を含む）.
///
/// Both have hard entry conditions ([PublicDemoPriceTierEligibility.judge]
/// on the proposed members' Lv): no Lv4 on the roster, no proposal. The
/// founders never reach Lv4 in the first year, so these rates — the only
/// way past the single-person ceiling — open only to a company that hired
/// and grew someone (「採用しないと天井に当たる」).
///
/// A proposal takes one 手番. The client answers at once; an accepted
/// project starts the next month with every member on a 6-month contract
/// at the lead/team band.
class PublicDemoTeamProject {
  const PublicDemoTeamProject._();

  static PublicDemoPosition tierFor(PublicDemoTeamProjectKind kind) =>
      switch (kind) {
        PublicDemoTeamProjectKind.lead => PublicDemoPosition.tl,
        PublicDemoTeamProjectKind.team => PublicDemoPosition.pl,
      };

  /// Last month a proposal can be made (the project must start before
  /// March).
  static const int lastProposalMonth = 13;

  /// 製品版3モード: プレイの最後の月の2か月前まで（体験版は1月=13）.
  static int lastProposalMonthFor(int runEndMonth) => runEndMonth - 2;

  static const int termMonths = PublicDemoContract.stableTermMonths;

  /// 行動を使い切ったときの理由（来月には解ける）.
  static const String noTurnBlocker = '今月の行動は使い切り（来月回復）';

  /// 受注したチーム案件で [engineerId] に付く単価（[startMonth] からの契約）.
  /// 締めで契約を作るときと、企業価値の参画決定の見込みで同じ値を使う.
  static int contractRateFor({
    required PublicDemoTeamProjectKind kind,
    required int runSeed,
    required int startMonth,
    required String engineerId,
  }) => PublicDemoPriceTierRate.draw(
    tier: tierFor(kind),
    runSeed: runSeed,
    month: startMonth,
    contractIdentity: '${kind.name}:$engineerId',
  );

  /// Base chance (0–100) the client accepts a proposal.
  static int baseChanceFor(PublicDemoTeamProjectKind kind) => switch (kind) {
    PublicDemoTeamProjectKind.lead => 75,
    PublicDemoTeamProjectKind.team => 65,
  };

  static String projectNameFor(PublicDemoTeamProjectKind kind) =>
      switch (kind) {
        PublicDemoTeamProjectKind.lead => '基幹刷新 リード支援',
        PublicDemoTeamProjectKind.team => '新規サービス開発 チーム参画',
      };

  static const _freeStages = {
    PublicDemoSalesStage.waiting,
    PublicDemoSalesStage.skillSheet,
    PublicDemoSalesStage.selling,
    PublicDemoSalesStage.partnerInterviewFailed,
    PublicDemoSalesStage.clientInterviewFailed,
  };

  /// Whether [engineerId] can join a team project starting next month: not
  /// working anywhere next month — either free now, or on a contract that
  /// ends this month — and field-capable.
  static bool isAvailableMember({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required String engineerId,
  }) {
    final engineer = workflow.engineers
        .where((candidate) => candidate.id == engineerId)
        .firstOrNull;
    if (engineer == null) return false;
    // 営業へ配置転換した社員は案件に出ない.
    if (state.management.isTransferredToSales(engineerId)) return false;
    // 自社開発に回っている社員は案件に出ない（2026-12-21）.
    if (state.management.inHouse
        .developerIdsIn(state.month)
        .contains(engineerId)) {
      return false;
    }
    final runtime = state.runtimeForOrNull(engineerId);
    if (runtime == null ||
        runtime.actualCapability <
            PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement) {
      return false;
    }
    final assigned = workflow
        .assignedEngineerIds(month: state.month)
        .contains(engineerId);
    if (!assigned) {
      return _freeStages.contains(engineer.stage) &&
          !workflow.assignments.any((a) => a.engineerId == engineerId);
    }
    final assignment = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    return assignment?.contractEndMonth == state.month &&
        state.month < state.runEndMonth;
  }

  static int levelOf(PublicDemoState state, String engineerId) {
    final runtime = state.runtimeForOrNull(engineerId);
    return runtime == null
        ? 1
        : PublicDemoEngineerLevel.fromCapability(runtime.actualCapability);
  }

  /// The entry judgement for [memberIds] this month.
  static PublicDemoPriceTierJudgement judge({
    required PublicDemoState state,
    required PublicDemoTeamProjectKind kind,
    required List<String> memberIds,
  }) => PublicDemoPriceTierEligibility.judge(
    tierFor(kind),
    PublicDemoPriceTierContext(
      month: state.month,
      engineerLevel: 0,
      companyEngineerCount: state.engineerCount,
      teamMemberLevels: [for (final id in memberIds) levelOf(state, id)],
    ),
  );

  /// Why [kind] can't be proposed right now (empty = it can).
  static List<String> blockersFor({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required PublicDemoTeamProjectKind kind,
    required List<String> memberIds,
  }) {
    final reasons = <String>[];
    final tier = tierFor(kind);
    final management = state.management;
    if (state.isCloseBlocked) reasons.add('年度が終わっている');
    if (state.month < tier.availableFromMonth) {
      reasons.add('${_label(tier.availableFromMonth)}から');
    }
    if (state.month > lastProposalMonthFor(state.runEndMonth)) {
      reasons.add('提案期限（1月）を過ぎた');
    }
    if (management.hasWon(kind)) reasons.add('今年度はすでに受注済み');
    if (management.pendingTeamContract != null) reasons.add('開始待ちの案件がある');
    if (management.proposedIn(kind, state.month)) reasons.add('今月は提案済み');
    if (state.salesRemaining <= 0) reasons.add(noTurnBlocker);
    if (memberIds.toSet().length != memberIds.length) reasons.add('同じ人が重複');
    for (final id in memberIds) {
      if (!isAvailableMember(
        state: state,
        workflow: workflow,
        engineerId: id,
      )) {
        reasons.add('参画できないメンバーがいる');
        break;
      }
    }
    final judgement = judge(state: state, kind: kind, memberIds: memberIds);
    for (final blocker in judgement.blockers) {
      switch (blocker) {
        case PublicDemoPriceTierBlocker.needsMoreMembers:
          reasons.add('${tier.headcount}名必要');
        case PublicDemoPriceTierBlocker.needsLeader:
          reasons.add('Lv4のリーダーが必要');
        case PublicDemoPriceTierBlocker.notYetAvailable:
        case PublicDemoPriceTierBlocker.levelTooLow:
        case PublicDemoPriceTierBlocker.needsCoworkerOrHeadcount:
          break;
      }
    }
    if (memberIds.length > tier.headcount) reasons.add('${tier.headcount}名まで');
    return reasons;
  }

  static String _label(int month) =>
      '${PublicDemoCalendar.calendarMonth(month)}月';

  /// The strongest available team for [kind] (a Lv4 leader plus the next
  /// highest Lv), or `null` when no Lv4 is available. What the UI offers
  /// and what the strategy bots propose.
  static List<String>? suggestedMembers({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required PublicDemoTeamProjectKind kind,
  }) {
    final tier = tierFor(kind);
    final satisfaction = PublicDemoSatisfaction.byEngineerId(
      state: state,
      workflow: workflow,
    );
    final available = [
      for (final engineer in workflow.engineers)
        if (isAvailableMember(
          state: state,
          workflow: workflow,
          engineerId: engineer.id,
        ))
          engineer.id,
    ];
    available.sort((a, b) {
      final byLevel = levelOf(state, b).compareTo(levelOf(state, a));
      if (byLevel != 0) return byLevel;
      return (satisfaction[b] ?? 0).compareTo(satisfaction[a] ?? 0);
    });
    if (available.length < tier.headcount) return null;
    if (levelOf(state, available.first) < tier.requiredLevel) return null;
    return available.take(tier.headcount).toList();
  }

  /// Chance (0–100) the client accepts.
  ///
  /// 社員パラメータ（2026-12-16）: 営業の効きはその人の交渉力で変わり、
  /// [memberIds] の提案力（平均）が効く（リード／チーム案件）.
  static int chanceFor({
    required PublicDemoState state,
    required PublicDemoTeamProjectKind kind,
    List<String> memberIds = const [],
  }) =>
      (baseChanceFor(kind) +
              PublicDemoSalesRep.proposalBonusIn(state, month: state.month) +
              PublicDemoInterviewFactors.teamProposalBonus([
                for (final id in memberIds)
                  PublicDemoEmployeeTraits.of(
                    runSeed: state.runSeed,
                    engineerId: id,
                  ).grown(state.management.nurture.growth[id]).bandOf(
                    PublicDemoTrait.proposal,
                  ),
              ]))
          .clamp(0, 95);

  static bool rollsAccepted({
    required PublicDemoState state,
    required PublicDemoTeamProjectKind kind,
    List<String> memberIds = const [],
  }) {
    final attempt = state.management.teamProposalMonths[kind.key]?.length ?? 0;
    final roll = PublicDemoRng.random(
      runSeed: state.runSeed,
      month: state.month,
      namespace: PublicDemoRngNamespace.teamProject,
      identifier: '${kind.name}:$attempt',
    ).nextInt(100);
    return roll < chanceFor(state: state, kind: kind, memberIds: memberIds);
  }
}
