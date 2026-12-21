import 'public_demo_organization.dart';
import 'public_demo_salary.dart';
import 'public_demo_state.dart';
import 'public_demo_welfare.dart';
import 'public_demo_workflow_state.dart';

/// 組織編成の効き（Owner決定 2026-12-20）. グループの状態は、帳簿に控えた
/// リーダーの適性とその月の仕事から毎回同じ値として決まる.
///
/// - 開発部: メンバーの満足度・定着（満足度の下限）・案件面談の通りやすさ・
///   分野経験の共有.
/// - 営業部: 取引先の開拓・関係構築・単価交渉・案件の提案.
/// - 総務部: 制度・福利厚生・帰社日の効果と、満足度の下支え.
class PublicDemoOrgEffects {
  const PublicDemoOrgEffects._();

  /// [month] の全グループの様子. [workflow] があれば参画中のリーダーの
  /// 負荷（客先が忙しい時期）を見る.
  static List<PublicDemoGroupStatus> statusesIn(
    PublicDemoState state,
    int month, {
    PublicDemoWorkflowState? workflow,
  }) {
    final org = state.management.journey.organization;
    if (org.groups.isEmpty) return const [];
    final assigned = workflow?.assignedEngineerIds(month: month) ?? const {};
    return [
      for (final group in org.groups)
        PublicDemoOrgRules.statusOf(
          group: group,
          fit: group.hasLeader && !group.onLeaveIn(month) ? group.fit : null,
          work:
              group.field == PublicDemoOrgField.dev &&
                  group.leaderId != null &&
                  assigned.contains(group.leaderId)
              ? PublicDemoLeaderWork.onSite
              : PublicDemoLeaderWork.light,
          month: month,
          otherAllowances: [
            for (final other in org.groups)
              if (other.id != group.id &&
                  other.hasLeader &&
                  !other.onLeaveIn(month))
                other.allowance,
          ],
        ),
    ];
  }

  static PublicDemoGroupStatus? _statusOfMember(
    List<PublicDemoGroupStatus> statuses,
    String personId,
  ) => statuses
      .where((s) => s.group.memberIds.contains(personId))
      .firstOrNull;

  /// 総務部のグループ（リーダーのいる）の様子.
  static PublicDemoGroupStatus? adminStatus(
    List<PublicDemoGroupStatus> statuses,
  ) => statuses
      .where(
        (s) => s.group.field == PublicDemoOrgField.admin && !s.leaderless,
      )
      .firstOrNull;

  /// 総務部のリーダーが、会社全体の満足度の下限に足す点（福利厚生が充実
  /// 以上のときは、制度が活きてさらに足す）.
  static int adminFloorBonus(
    PublicDemoState state,
    int month, {
    PublicDemoWorkflowState? workflow,
  }) {
    final status = adminStatus(statusesIn(state, month, workflow: workflow));
    if (status == null) return 0;
    final welfareLevel = PublicDemoWelfare.packageIn(
      state.management,
      month,
    ).level;
    final base = status.floorBonus ~/ 2;
    return base +
        (status.state == PublicDemoOrgState.good && welfareLevel >= 2 ? 2 : 0);
  }

  /// 総務部のリーダーが、帰社日の満足度の増減に足す点.
  static int adminReturnDayBonus(PublicDemoState state, int month) {
    final status = adminStatus(statusesIn(state, month));
    return status != null && status.state == PublicDemoOrgState.good ? 1 : 0;
  }

  /// [engineerId] の満足度の下限に足す点（開発部の定着＋総務部の下支え）.
  static int floorBonusFor(
    PublicDemoState state,
    PublicDemoWorkflowState workflow,
    String engineerId,
  ) {
    final month = state.month;
    final statuses = statusesIn(state, month, workflow: workflow);
    if (statuses.isEmpty) return 0;
    final mine = _statusOfMember(statuses, engineerId);
    var bonus = 0;
    if (mine != null && mine.group.field == PublicDemoOrgField.dev) {
      bonus += mine.floorBonus;
    }
    final admin = adminStatus(statuses);
    if (admin != null) {
      final welfareLevel = PublicDemoWelfare.packageIn(
        state.management,
        month,
      ).level;
      bonus +=
          admin.floorBonus ~/ 2 +
          (admin.state == PublicDemoOrgState.good && welfareLevel >= 2 ? 2 : 0);
    }
    return bonus;
  }

  /// [engineerId] が案件面談で受ける、グループの状態の分.
  static int interviewBonusFor(
    PublicDemoState state,
    PublicDemoWorkflowState workflow,
    String engineerId,
  ) {
    final statuses = statusesIn(state, state.month, workflow: workflow);
    final mine = _statusOfMember(statuses, engineerId);
    return mine != null && mine.group.field == PublicDemoOrgField.dev
        ? mine.interviewBonus
        : 0;
  }

  /// 営業部のリーダーの効き（開拓・関係構築・単価交渉・提案）.
  static ({int development, int contact, int proposal, int negotiation})
  salesEffectIn(PublicDemoState state, int month) {
    final statuses = statusesIn(state, month);
    final sales = statuses
        .where(
          (s) => s.group.field == PublicDemoOrgField.sales && !s.leaderless,
        )
        .firstOrNull;
    if (sales == null) {
      return (development: 0, contact: 0, proposal: 0, negotiation: 0);
    }
    return switch (sales.state) {
      PublicDemoOrgState.good => (
        development: 1,
        contact: 3,
        proposal: 4,
        negotiation: 8,
      ),
      PublicDemoOrgState.normal => (
        development: 0,
        contact: 0,
        proposal: 0,
        negotiation: 0,
      ),
      PublicDemoOrgState.bad => (
        development: -1,
        contact: -2,
        proposal: -3,
        negotiation: -5,
      ),
    };
  }

  /// [month] の締めで払うリーダー手当（人件費. 会社の負担率つき）.
  static int allowanceCostIn(PublicDemoState state, int month) {
    var sum = 0;
    for (final group in state.management.journey.organization.groups) {
      sum += PublicDemoOrgRules.allowanceCostOf(group, month);
    }
    return PublicDemoSalary.laborCostFor(sum);
  }
}
