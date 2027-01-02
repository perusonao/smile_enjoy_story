part of 'public_demo_aggregate.dart';

/// 賞与の査定（Owner決定 2026-12-21）の1人分の材料.
class PublicDemoBonusMember {
  const PublicDemoBonusMember({
    required this.id,
    required this.name,
    required this.monthlySalary,
    required this.record,
    required this.standing,
    required this.line,
    required this.suggested,
    required this.cheapPercent,
    required this.tenure,
  });

  final String id;
  final String name;

  /// 賞与の基準になる月給.
  final int monthlySalary;
  final PublicDemoBonusRecord record;
  final PublicDemoBonusStanding standing;

  /// 期内の活躍の1行.
  final String line;

  /// 初期値（標準. 業績が悪い期の活躍していない人は減額の提案）.
  final PublicDemoSummerBonusPlan suggested;

  /// 月給が相場の何%か（安く約束した人ほど減額・なしで下がりやすい）.
  final int cheapPercent;

  /// この回の対象期間のうち、在籍した月数（按分）.
  final PublicDemoBonusTenure tenure;

  int amountFor(PublicDemoSummerBonusPlan plan) =>
      tenure.amountOf(monthlySalary, plan);
}

/// 賞与の査定（7月・12月の強制イベント）.
///
/// 賞与は全員一律ではなく、メンバーごとに「増額1.5か月分・標準1か月分・
/// 減額0.5か月分・なし」を付ける. 決めるまで月を締められない.
/// 入社時年収の約束（賞与年2回・各1か月固定）が標準の1か月分.
extension PublicDemoBonusCommands on PublicDemoAggregate {
  PublicDemoBonusState get bonusState => management.bonus;

  /// この月の賞与の判断がまだ（強制イベント）.
  bool get bonusDecisionPending => state.bonusDecisionPending;

  /// 財務状況のせいで、賞与を出せない（なしだけ選べる）.
  bool get bonusRestricted => state.isFinanciallyRestricted;

  /// この月の締めで払う支出（月給・固定費・経営の調整）.
  int get bonusMonthlyExpenses =>
      monthEndExpenses + managementExpenseAdjustmentFor(state.month);

  /// 賞与の元になる月給。社員カード・会計と同じ給与（再雇用の給与・引き留めの
  /// 昇給を含む）.
  int _bonusSalaryOf(String engineerId) =>
      _bonusSalaryIn(engineerId, state.month);

  /// [month] に払う賞与の元になる月給（来月からの昇給は、支払う月の見込みに
  /// 入る）.
  int _bonusSalaryIn(String engineerId, int month) =>
      PublicDemoSatisfaction.salaryWithRaiseOf(
        state: state,
        workflow: workflow,
        engineerId: engineerId,
        month: month,
      ) ??
      0;

  /// [engineerId] の、[bonusMonth] の賞与に対する在籍.
  PublicDemoBonusTenure bonusTenureOf(String engineerId, {int? bonusMonth}) =>
      PublicDemoBonus.tenureFor(
        bonusMonth:
            bonusMonth ?? PublicDemoBonus.nextBonusMonthFrom(state.month),
        joinCloseMonth: PublicDemoSalary.joinCloseMonthFor(
          engineerId,
          workflow.joinedApplicants,
        ),
      );

  /// 期内の営業利益（賞与を引く前の合計）と、その見立て.
  int get bonusPeriodProfit => management.bonus.periodProfit;

  PublicDemoBonusFortune get bonusFortune =>
      management.bonus.fortuneFor(bonusMonthlyExpenses);

  /// 入社時に約束した年収が、希望年収の何%か（PR #334 の年収スライダー）.
  /// 100が希望どおり。約束がない人（創業メンバーなど）は100.
  int _bonusCheapPercent(String engineerId) {
    for (final applicant in workflow.joinedApplicants) {
      if (applicant.id != engineerId) continue;
      final promised = applicant.acceptedMonthlySalary;
      if (promised == null) return 100;
      final annual = promised * PublicDemoAnnualIncome.totalMonths;
      return PublicDemoAnnualIncome.percentOf(
        annual,
        applicant.requestedAnnual,
      ).round();
    }
    return 100;
  }

  /// 査定の対象と、メンバーごとの活躍（在籍順）.
  List<PublicDemoBonusMember> get bonusMembers {
    final fortune = bonusFortune;
    return [
      for (final engineer in workflow.engineers)
        if (_bonusSalaryOf(engineer.id) > 0)
          () {
            final record = management.bonus.recordOf(engineer.id);
            final standing = PublicDemoBonus.standingOf(record);
            return PublicDemoBonusMember(
              id: engineer.id,
              name: engineer.name,
              monthlySalary: _bonusSalaryOf(engineer.id),
              record: record,
              standing: standing,
              line: PublicDemoBonus.lineFor(
                record,
                currentRate:
                    workflow
                        .assignedEngineerIds(month: state.month)
                        .contains(engineer.id)
                    ? workflow.assignments
                          .where((x) => x.engineerId == engineer.id)
                          .firstOrNull
                          ?.monthlyRate
                    : null,
              ),
              suggested: PublicDemoBonus.suggestedPlan(
                standing: standing,
                fortune: fortune,
              ),
              cheapPercent: _bonusCheapPercent(engineer.id),
              tenure: bonusTenureOf(engineer.id),
            );
          }(),
    ];
  }

  /// 初期値の査定（全員標準. 業績が悪い期の活躍していない人は減額）.
  Map<String, PublicDemoSummerBonusPlan> get suggestedBonusPlans => {
    for (final member in bonusMembers) member.id: member.suggested,
  };

  /// 査定 [plans] の賞与の総額.
  int bonusTotalOf(Map<String, PublicDemoSummerBonusPlan> plans) =>
      PublicDemoBonus.amountFor(
        decision: plans,
        monthlySalaryOf: _bonusSalaryOf,
        tenureOf: bonusTenureOf,
      );

  /// 査定 [plans] で払ったあとの現金の見込み（実際の締めと同じ計算）.
  PublicDemoSummerBonusSettlementPreview previewBonus(
    Map<String, PublicDemoSummerBonusPlan> plans,
  ) {
    final amount = bonusTotalOf(plans);
    if (state.month == 7) {
      return PublicDemoMonthlyClose.previewJuly(
        state: state,
        monthlyExpenses: bonusMonthlyExpenses,
        applicants: workflow.joinedApplicants,
        plan: PublicDemoSummerBonusPlan.one,
        assignedRates: billingRates,
        assessedBonus: amount,
      );
    }
    return PublicDemoMonthlyClose.previewOrdinaryBonus(
      state: state,
      monthlyExpenses: bonusMonthlyExpenses,
      bonusAmount: amount,
      assignedRates: billingRates,
    );
  }

  /// 次の賞与の見込み額と積立（全員が標準。現金の見通しは使わない）. 次の
  /// 賞与がこのプレイの終わりより先なら null. 警告・お金の道・会計の見込みは、
  /// すべてこの額を使う.
  ({int payMonth, int expected, double monthly, double accrued})?
  get _nextBonusEstimate {
    if (state.isMonthCloseBlocked) return null;
    final payMonth = PublicDemoBonus.nextBonusMonthFrom(state.month);
    // [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
    if (payMonth > state.runEndMonth && !state.playMode.canContinueAfterYearEnd) {
      return null;
    }
    return _bonusEstimateFor(payMonth);
  }

  /// [monthsAhead] か月の見通しに入る、すべての賞与の見込み（支払う月 → 額）.
  /// 次の1回だけを入れると、年度末までの見通し（会計の折れ線・創業融資の助言）
  /// から冬の賞与が抜け、足りない年を「足りる」と出す.
  Map<int, int> _assumedBonusesWithin(int monthsAhead) {
    if (state.isMonthCloseBlocked) return const {};
    final last = state.month + monthsAhead - 1;
    return {
      for (
        var payMonth = PublicDemoBonus.nextBonusMonthFrom(state.month);
        payMonth <= last &&
            (payMonth <= state.runEndMonth ||
                state.playMode.canContinueAfterYearEnd);
        payMonth = PublicDemoBonus.nextBonusMonthFrom(payMonth + 1)
      )
        payMonth: _bonusEstimateFor(payMonth).expected,
    };
  }

  /// [payMonth] に払う賞与の見込み（全員が標準）と、今月までの積立.
  ({int payMonth, int expected, double monthly, double accrued})
  _bonusEstimateFor(int payMonth) {
    final month = state.month;
    final periodStart = PublicDemoBonus.periodStartFor(payMonth);
    // 在籍している人と、今月の締めで入社する人（内定を受けた人）.
    final members = <({int salary, int? joinClose})>[
      for (final engineer in workflow.engineers)
        // 定年・再雇用: 支払う月より前に雇用が終わる人には払わない.
        if (_bonusSalaryIn(engineer.id, payMonth) > 0 &&
            (management.retirements[engineer.id]?.endMonth ?? payMonth) >=
                payMonth)
          (
            salary: _bonusSalaryIn(engineer.id, payMonth),
            joinClose: PublicDemoSalary.joinCloseMonthFor(
              engineer.id,
              workflow.joinedApplicants,
            ),
          ),
      for (final applicant in workflow.applicants)
        if (!applicant.hasJoined &&
            applicant.bindingOffer?.fiscalCloseId.internalMonth == month &&
            PublicDemoMoneyCommands._acceptedBeforeJoining(applicant))
          (salary: applicant.acceptedMonthlySalary ?? 0, joinClose: month),
    ];
    var expected = 0;
    var monthly = 0.0;
    var accrued = 0.0;
    for (final member in members) {
      final tenure = PublicDemoBonus.tenureFor(
        bonusMonth: payMonth,
        joinCloseMonth: member.joinClose,
      );
      expected += tenure.amountOf(member.salary, PublicDemoSummerBonusPlan.one);
      final from = payMonth - tenure.workedMonths + 1;
      final elapsed = (month - from + 1).clamp(0, tenure.workedMonths);
      final share = member.salary / (payMonth - periodStart + 1);
      if (elapsed > 0) {
        monthly += share;
        accrued += share * elapsed;
      }
    }
    return (
      payMonth: payMonth,
      expected: expected,
      monthly: monthly,
      accrued: accrued,
    );
  }

  /// 次の賞与の積立（表示用）。今月末の現金の見込みは [cashAtMonthEnd]
  /// （お金の見込みと同じ）. 次の賞与がこのプレイの終わりより先なら null.
  PublicDemoBonusReserve? bonusReserve({required int cashAtMonthEnd}) {
    final estimate = _nextBonusEstimate;
    if (estimate == null) return null;
    final (:payMonth, :expected, :monthly, :accrued) = estimate;
    final month = state.month;
    final decided = month == payMonth ? assessedBonusAmount : null;
    // お金の道・会計と同じ見通し（決定済みの参画の売上と賞与の見込みを含む）.
    final forecast = cashForecast(monthsAhead: payMonth - month + 1);
    var after = cashAtMonthEnd;
    var expenses = bonusMonthlyExpenses;
    final first = forecast.months.firstOrNull;
    final last = forecast.months.where((m) => m.month == payMonth).firstOrNull;
    if (first != null && last != null) {
      // 見通しの起点を、今月の見込みの月末にそろえる（会計タブの折れ線と同じ）.
      after =
          last.closingCash +
          (cashAtMonthEnd - first.closingCash - first.assumedBonus) +
          last.bonusPaid -
          (decided ?? expected);
      expenses = last.monthlyExpenses;
    }
    return PublicDemoBonusReserve(
      payMonth: payMonth,
      monthsToPayment: payMonth - month,
      expected: decided ?? expected,
      monthly: monthly.round(),
      accrued: accrued.round(),
      decided: decided != null,
      cashAtMonthEnd: cashAtMonthEnd,
      cashAfterPayment: after,
      payMonthExpenses: expenses,
    );
  }

  /// 決めた査定の総額（まだ決めていなければ null）.
  int? get assessedBonusAmount {
    final decision = management.bonus.decisionIn(state.month);
    return decision == null ? null : bonusTotalOf(decision);
  }

  /// 賞与の査定を決める（強制イベント）. 払えない査定・財務状況で出せない
  /// 査定（なし以外）は決まらず、今のまま返す.
  PublicDemoAggregate confirmBonusAssessment(
    Map<String, PublicDemoSummerBonusPlan> plans,
  ) {
    if (!PublicDemoBonus.isBonusMonth(state.month) ||
        state.fiscalYearCompleted ||
        (state.month == 7 && state.summerBonusPaid)) {
      return this;
    }
    final cleaned = {
      for (final member in bonusMembers)
        member.id: plans[member.id] ?? PublicDemoSummerBonusPlan.one,
    };
    final amount = bonusTotalOf(cleaned);
    if (amount > 0 && bonusRestricted) return this;
    if (!previewBonus(cleaned).isEligible) return this;
    return _copyWith(
      state: state.withManagement(
        management.copyWith(
          bonus: management.bonus.withDecision(state.month, cleaned),
        ),
      ),
    );
  }

  /// 面談の合否を、期内の活躍に数える.
  PublicDemoAggregate _withBonusInterview(
    String engineerId, {
    required bool passed,
  }) {
    final bonus = management.bonus;
    return _copyWith(
      state: state.withManagement(
        management.copyWith(
          bonus: bonus.withRecord(
            engineerId,
            bonus.recordOf(engineerId).withInterview(passed: passed),
          ),
        ),
      ),
    );
  }

  /// 月末の締めの賞与の査定: 期内の活躍を積み、賞与の月なら決めた査定の
  /// 満足度・退職予兆・評判を反映する. [deltas] と [forcedWarnings] と
  /// [events] はその場で足す.
  ({PublicDemoManagementState m, int reputation}) _bonusClose({
    required PublicDemoManagementState m,
    required int month,
    required PublicDemoAggregate closed,
    required PublicDemoWorkflowState nextWorkflow,
    required Map<String, int> deltas,
    required Set<String> forcedWarnings,
    required List<PublicDemoManagementEvent> events,
  }) {
    var bonus = m.bonus;
    final flow = closed.state.latestMonthlyCashFlow;
    final profit = flow != null && flow.month == month
        ? flow.netIncome + flow.bonusPaid
        : 0;
    final billed = workflow.assignedEngineerIds(month: month);
    final records = {...bonus.records};
    for (final engineer in workflow.engineers) {
      final id = engineer.id;
      var record = bonus.recordOf(id);
      final assignment = workflow.assignments
          .where((a) => a.engineerId == id)
          .firstOrNull;
      if (assignment != null) {
        record = record.withRenewalCount(assignment.renewalCount);
      }
      if (billed.contains(id)) {
        record = record.withWorked(assignment?.monthlyRate ?? 0);
      } else if (engineer.stage != PublicDemoSalesStage.ordered &&
          !m.isTransferredToSales(id)) {
        record = record.withWait();
      }
      for (final trouble in m.troubles.items) {
        if (trouble.month == month && trouble.engineerId == id) {
          record = record.withTrouble();
        }
      }
      records[id] = record;
    }
    bonus = bonus.copyWith(
      records: records,
      periodProfit: bonus.periodProfit + profit,
    );
    final decision = PublicDemoBonus.isBonusMonth(month)
        ? bonus.decisionIn(month)
        : null;
    if (decision == null) {
      return (m: m.copyWith(bonus: bonus), reputation: 0);
    }
    final fortune = bonus.fortuneFor(bonusMonthlyExpenses);
    final outcome = PublicDemoBonus.resolve(
      decision: decision,
      records: bonus.records,
      lastLevels: bonus.lastLevels,
      fortune: fortune,
      cheapPercents: {
        for (final id in decision.keys) id: _bonusCheapPercent(id),
      },
    );
    outcome.deltas.forEach((id, delta) {
      if (!nextWorkflow.engineers.any((e) => e.id == id)) return;
      deltas[id] = (deltas[id] ?? 0) + delta;
    });
    if (outcome.spillover != 0) {
      for (final engineer in nextWorkflow.engineers) {
        if (!decision.containsKey(engineer.id)) continue;
        deltas[engineer.id] = (deltas[engineer.id] ?? 0) + outcome.spillover;
      }
    }
    forcedWarnings.addAll(outcome.forcedWarnings);
    final season = PublicDemoBonus.seasonLabel(month);
    var cuts = 0;
    var raises = 0;
    decision.forEach((id, plan) {
      if (plan.isCut) cuts++;
      if (plan == PublicDemoSummerBonusPlan.oneAndHalf) raises++;
    });
    events.add(
      PublicDemoManagementEvent(
        month: month,
        kind: PublicDemoManagementEventKind.story,
        text:
            '$seasonの賞与を査定して支給（業績は${fortune.label}・'
            '増額$raises人／減額・なし$cuts人）'
            '${outcome.spillover != 0 ? '。待機が長かった人への増額に、ほかの人が引っかかっている' : ''}'
            '${outcome.consecutiveCuts > 0 ? '。2回続けて減額・なしの人がいて、会社の評判が下がった' : ''}',
      ),
    );
    return (
      m: m.copyWith(bonus: bonus.afterPayment),
      reputation: outcome.reputation,
    );
  }
}
