part of 'public_demo_aggregate.dart';

/// 公開版でも2年目へ（Owner決定 2026-12-20）: 年度の終わりから、現金・社員・
/// 参画・取引先・信頼度をそのまま引き継いで次の年の4月へ進む.
///
/// 体験版と「年数を決める」モードは、3年目まで続けられる（年数別の称号で
/// 評価される. 2年目のSは3500万円から）. 目的達成・破産までは、もともと
/// 年をまたいで続くので対象外.
extension PublicDemoContinueCommands on PublicDemoAggregate {
  /// 「2年目へ進む」を出せるか.
  bool get canContinueToNextYear =>
      state.fiscalYearCompleted &&
      !state.isFinanciallyTerminal &&
      state.month == state.runEndMonth &&
      // [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
      state.playMode.canContinueAfterYearEnd;

  /// 次の年（[PublicDemoState.year] + 1 年目）の4月へ進む. 進めなければ `this`.
  ///
  /// 年度末の3月は更新の判断をしないので（年度末の締めの決まり）、期限が
  /// 来ている契約は、ここで「更新しない」と決めた人だけ終え、それ以外は同じ
  /// 条件で更新する.
  PublicDemoAggregate continueToNextYear() {
    if (!canContinueToNextYear) return this;
    final year = state.year;
    final month = state.month;
    final value = enterpriseValue.value;
    final assigned = workflow.assignedEngineerIds(month: month);
    final renewals = <String, int>{};
    final ended = <String>{};
    for (final assignment in workflow.assignments) {
      final end = assignment.contractEndMonth;
      if (!assignment.hasContractTerm ||
          end == null ||
          end > month ||
          !assigned.contains(assignment.engineerId)) {
        continue;
      }
      if (management.renewalChoices[assignment.engineerId] ==
          PublicDemoRenewalChoice.end) {
        ended.add(assignment.engineerId);
      } else {
        renewals[assignment.engineerId] = 0;
      }
    }
    final nextMode = state.playMode.continuedFrom(
      year: year,
      value: value,
      startCash: state.cash,
      startHires: state.joinedApplicantIds.length,
    );
    var next = _copyWith(
      state: state.continuedToNextYear(playMode: nextMode),
      workflow: workflow.applyContractChanges(renewals: renewals),
    );
    for (final id in ended) {
      next = next.endAssignment(id, endReason: '更新せず契約満了');
    }
    return next;
  }
}
