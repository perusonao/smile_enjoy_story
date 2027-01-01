part of 'public_demo_aggregate.dart';

/// お金の見込み統一（2026-12-17）: the one place the money outlook comes from.
///
/// The outlook for the month being played is a trial run of that month's
/// real close ([closeMonthAsPlayed], exactly what the 月末 button commits),
/// read back from the cash-flow record that close writes. Nothing here has
/// a money formula of its own, so the home, the 内訳シート, the 会計 tab and
/// the month-end result always agree, and the outlook equals the result
/// whenever the player does nothing more before the close.

/// Trial closes in progress: a trial never keeps its own month plan, and
/// never starts another trial.
int _moneyTrialDepth = 0;

class _OutlookBox {
  const _OutlookBox(this.outlook);
  final PublicDemoMoneyOutlook? outlook;
}

/// Aggregates are immutable, so the outlook is worked out once per
/// aggregate however many widgets read it.
final Expando<_OutlookBox> _outlookCache = Expando('moneyOutlook');

extension PublicDemoMoneyCommands on PublicDemoAggregate {
  /// The `monthlyExpenses` the 月末 button passes for this month's close
  /// (unchanged from the screen's own former per-month formulas).
  int get monthEndExpenses {
    final baseline = PublicDemoSalary.baselineMonthlyExpenses;
    return switch (state.month) {
      4 || 5 => baseline,
      // June charges the hires accepted this month too (as it always has).
      6 => PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: baseline,
        hires: workflow.applicants.where(_acceptedBeforeJoining),
      ),
      _ => PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: baseline,
        hires: workflow.joinedApplicants,
        month: state.month,
      ),
    };
  }

  static bool _acceptedBeforeJoining(PublicDemoApplicant applicant) => const {
    PublicDemoApplicantStage.offerAccepted,
    PublicDemoApplicantStage.preEntrySkillSheet,
    PublicDemoApplicantStage.preEntrySelling,
    PublicDemoApplicantStage.preEntryIntroduced,
    PublicDemoApplicantStage.preEntryPartnerPassed,
    PublicDemoApplicantStage.preEntryPartnerFailed,
    PublicDemoApplicantStage.preEntryClientPassed,
    PublicDemoApplicantStage.preEntryClientFailed,
    PublicDemoApplicantStage.juneOrdered,
  }.contains(applicant.stage);

  /// June's continuation count the 月末 button passes ([closeJune]).
  int get juneAssignedInJuly => workflow.assignments
      .where(
        (a) =>
            a.nextOrderStatus == PublicDemoNextOrderStatus.accepted ||
            a.replacementStage == PublicDemoReplacementStage.ordered,
      )
      .length;

  /// Closes this month exactly the way the 月末 button does (without the
  /// screen's dialogs). Returns `this` when no close can run.
  PublicDemoAggregate closeMonthAsPlayed() => switch (state.month) {
    4 => closeApril(monthlyExpenses: monthEndExpenses),
    5 => closeMay(week: 9, monthlyExpenses: monthEndExpenses),
    6 => closeJune(
      assignedInJuly: juneAssignedInJuly,
      monthlyExpenses: monthEndExpenses,
    ),
    7 => closeJuly(monthlyExpenses: monthEndExpenses),
    _ => closeOrdinaryMonth(monthlyExpenses: monthEndExpenses),
  };

  /// The money outlook of the month being played, or `null` once no close
  /// is ahead (the year is complete or the run has ended).
  PublicDemoMoneyOutlook? get moneyOutlook {
    final cached = _outlookCache[this];
    if (cached != null) return cached.outlook;
    final outlook = _trialOutlook();
    _outlookCache[this] = _OutlookBox(outlook);
    return outlook;
  }

  /// この先の資金の見込み（お金の道・会計・資金不足の案内が同じ値を使う）.
  /// 決定済みの参画の売上を含む（[PublicDemoCashForecast] の `decided`）.
  PublicDemoCashForecastResult cashForecast({
    int monthsAhead = PublicDemoCashForecast.defaultMonthsAhead,
  }) {
    var closed = state.isMonthCloseBlocked ? null : _trialClose();
    // 6月: 継続をまだ確かめていない人は、締めの試算では7月から外れる。
    // 決まっていないことを減収として見せないので、その間は今の人数のまま。
    if (closed != null &&
        state.month == 6 &&
        closed.state.engineersAssigned < state.engineersAssigned &&
        workflow.assignments.any(
          (a) => a.nextOrderStatus == PublicDemoNextOrderStatus.undecided,
        )) {
      closed = null;
    }
    final bonus = _nextBonusEstimate;
    return PublicDemoCashForecast.forecast(
      assumedBonus: bonus == null
          ? null
          : (month: bonus.payMonth, amount: bonus.expected),
      state: state,
      workflow: workflow,
      monthsAhead: monthsAhead,
      decided: closed == null || identical(closed, this)
          ? null
          : (state: closed.state, workflow: closed.workflow),
    );
  }

  /// 何もしないまま今月を締めた場合（試算。画面の状態は変えない）.
  PublicDemoAggregate _trialClose() {
    _moneyTrialDepth++;
    try {
      final closed = closeMonthAsPlayed();
      // July with a paid bonus the cash cannot cover: the close refuses it,
      // so show the month as it would close without the bonus.
      if (identical(closed, this) && state.month == 7) {
        return PublicDemoAggregate._(
          state: state.copyWith(
            summerBonusSelection: PublicDemoSummerBonusPlan.none,
          ),
          workflow: workflow,
        ).closeMonthAsPlayed();
      }
      return closed;
    } finally {
      _moneyTrialDepth--;
    }
  }

  PublicDemoMoneyOutlook? _trialOutlook() {
    if (state.isMonthCloseBlocked) return null;
    _moneyTrialDepth++;
    try {
      final closed = _trialClose();
      final flow = closed.state.latestMonthlyCashFlow;
      if (identical(closed, this) ||
          flow == null ||
          flow.month != state.month) {
        return null;
      }
      final month = _moneyMonthOf(
          flow,
          before: state.management,
          names: this,
          billedShares: closed._sharesOf(closed.management.receivableShares),
          returnDayCash: closed.management.returnDayCostFor(flow.month),
          welfareCost: closed.management.welfareCostPaidIn(flow.month),
          referralCost: referralCostFor(flow.month),
      );
      return PublicDemoMoneyOutlook(
        cashNow: state.cash,
        month: month,
        bonusReserve: bonusReserve(cashAtMonthEnd: month.closingCash),
      );
    } finally {
      _moneyTrialDepth--;
    }
  }

  /// The plan [month] is compared against: the outlook just before its close
  /// (kept at that close). A month closed before 2026-12-23 keeps the
  /// outlook it started with (those saves still read). For April with no
  /// record: the outlook of a new game with this run's seed.
  PublicDemoMoneyPlan? moneyPlanFor(int month) {
    final kept = PublicDemoMoneyPlan.fromEntries(management.monthPlans, month);
    if (kept != null || month != 4) return kept;
    final start = PublicDemoAggregate.initial(runSeed: state.runSeed);
    final outlook = start.moneyOutlook;
    return outlook == null ? null : PublicDemoMoneyPlan.of(outlook.month);
  }

  /// 月末の経営結果 of the month just closed (見込み／実績／差), or `null`
  /// before the first close.
  PublicDemoMoneyResult? get latestMoneyResult {
    final flow = state.latestMonthlyCashFlow;
    if (flow == null) return null;
    return PublicDemoMoneyResult(
      plan: moneyPlanFor(flow.month),
      actual: _moneyMonthOf(
        flow,
        before: management,
        names: this,
        billedShares: _sharesOf(management.receivableShares),
        withReceivedShares: false,
        returnDayCash: management.returnDayCostFor(flow.month),
        welfareCost: management.welfareCostPaidIn(flow.month),
        referralCost: referralCostFor(flow.month),
      ),
    );
  }

  /// [month] の締めの人件費のうち、社員以外の分（[managementExpenseAdjustmentFor]
  /// と基本の総務の給与から）. 社員の給与は社員タブの合計.
  List<PublicDemoMoneyShare> _laborPartsOf(
    PublicDemoManagementState m, {
    required int month,
  }) {
    final hiyori = m.journey.hiyori;
    // ひよりの給与は [PublicDemoHiyoriRules.salaryIn] の1つの値だけから出し、
    // 「月給」と社会保険込みの会社負担を並べて示す（テストプレイ 2026-12-24
    // 夜: 27万円と31万円が説明なしに並んでいた）.
    final hiyoriSalary = PublicDemoHiyoriRules.salaryIn(hiyori, month);
    final hiyoriLabor = PublicDemoSalary.laborCostFor(hiyoriSalary);
    final saving = PublicDemoHiyoriRules.generalSavingIn(hiyori, month);
    var raises = 0;
    for (final id in m.contractTalks.raises.keys) {
      final raise = m.contractTalks.raiseIn(id, month);
      if (raise > 0 && workflow.engineers.any((e) => e.id == id)) {
        raises += PublicDemoSalary.laborCostFor(raise);
      }
    }
    var left = 0;
    for (final departure in m.departures) {
      if (departure.month == month - 1) {
        left += PublicDemoSalary.laborCostFor(departure.monthlySalary);
      }
    }
    final sales =
        PublicDemoSalesRep.hiredLaborIn(m, month: month) +
        (m.secondStaffActiveIn(month) && m.secondStaffKind != null
            ? PublicDemoSecondStaff.monthlyLaborCostFor(m.secondStaffKind!)
            : 0);
    final path = hiyori.stageIn(month) == 0 ? null : hiyori.path;
    final role = switch (path) {
      null || PublicDemoHiyoriPath.general => '総務',
      PublicDemoHiyoriPath.sales => '営業',
      PublicDemoHiyoriPath.manager => 'マネージャー',
    };
    final allowance = PublicDemoOrgEffects.allowanceCostIn(state, month);
    PublicDemoMoneyShare part(String name, int amount) =>
        PublicDemoMoneyShare(engineerId: null, name: name, amount: amount);
    return [
      part(
        'ひより（$role・月給${publicDemoExactManYen(hiyoriSalary).replaceAll('円', '')}+社保）',
        hiyoriLabor,
      ),
      if (saving != 0) part('経費の見直し', -saving),
      if (sales != 0) part('営業担当', sales),
      if (allowance != 0) part('リーダー手当', allowance),
      if (raises != 0) part('引き留めの昇給', raises),
      if (left != 0) part('退職者', left),
    ];
  }

  PublicDemoMoneyMonth _moneyMonthOf(
    PublicDemoMonthlyCashFlow flow, {
    required PublicDemoManagementState before,
    required PublicDemoAggregate names,
    required List<PublicDemoMoneyShare> billedShares,
    bool withReceivedShares = true,
    int returnDayCash = 0,
    int welfareCost = 0,
    int referralCost = 0,
  }) {
    final month = flow.month;
    var departureLabor = 0;
    for (final departure in before.departures) {
      if (departure.month == month - 1) {
        departureLabor += PublicDemoSalary.laborCostFor(
          departure.monthlySalary,
        );
      }
    }
    return PublicDemoMoneyMonth.fromFlow(
      flow,
      eventCash: before.eventCashFor(month),
      officeMoveCash: PublicDemoOffice.moveCashFor(before, month),
      returnDayCash: returnDayCash,
      partnerPaid: PublicDemoPartnerStaff.paymentIn(before, month),
      welfareCost: welfareCost,
      referralCost: referralCost,
      retirementCost: PublicDemoRetirementCost.severanceIn(
        before.retirements,
        month,
      ),
      // Pマーク／ISMS（2026-12-20）: 申請費用と維持費（月と申請の記録だけで決まる）.
      certificationCost: PublicDemoPrivacy.costIn(before, month),
      inHouseCost: before.inHouse.costIn(month),
      // 受託案件（2026-12-21）: 残業代・違約金（正）と納品の報酬（負）.
      contractCash: before.contractWork.cashIn(month),
      // 配置転換した社員の給与はもとのまま（ここに足さない）.
      salesRepLabor:
          PublicDemoSalesRep.hiredLaborIn(before, month: month) +
          (before.secondStaffActiveIn(month) && before.secondStaffKind != null
              ? PublicDemoSecondStaff.monthlyLaborCostFor(
                  before.secondStaffKind!,
                )
              : 0),
      departureLabor: departureLabor,
      laborParts: _laborPartsOf(before, month: month),
      receivedShares: withReceivedShares
          ? names._sharesOf(before.receivableShares)
          : const [],
      billedShares: billedShares,
    );
  }

  List<PublicDemoMoneyShare> _sharesOf(Map<String, int> shares) => [
    for (final entry in shares.entries)
      PublicDemoMoneyShare(
        engineerId: entry.key,
        name: _moneyNameOf(entry.key),
        amount: entry.value,
      ),
  ];

  String _moneyNameOf(String engineerId) =>
      _partnerNameOf(engineerId) ??
      workflow.engineers.where((e) => e.id == engineerId).firstOrNull?.name ??
      workflow.applicants.where((a) => a.id == engineerId).firstOrNull?.name ??
      management.departures
          .where((d) => d.engineerId == engineerId)
          .firstOrNull
          ?.name ??
      engineerId;

  /// BP人材（2026-12-18）: 売掛金の内訳の BP の行（`partner:<候補id>`）の名前.
  String? _partnerNameOf(String id) {
    if (!id.startsWith('partner:')) return null;
    final candidateId = id.substring('partner:'.length);
    final contract = management.partnerContracts
        .where((c) => c.candidateId == candidateId)
        .firstOrNull;
    return contract == null ? null : '${contract.name}（BP）';
  }

  /// [closed] with whose billing its new [PublicDemoState.pendingRevenue]
  /// is ([PublicDemoAssignmentPricing.assignedBillings] of the state the
  /// close billed from).
  PublicDemoState _withReceivableShares(
    PublicDemoState closed, {
    required PublicDemoState billedState,
    required PublicDemoWorkflowState billedWorkflow,
  }) {
    if (closed.month == billedState.month && !closed.fiscalYearCompleted) {
      return closed;
    }
    final shares = <String, int>{};
    for (final billing in PublicDemoAssignmentPricing.assignedBillings(
      state: billedState,
      workflow: billedWorkflow,
    )) {
      final id = billing.engineerId;
      if (id == null || billing.amount <= 0) continue;
      shares[id] = (shares[id] ?? 0) + billing.amount;
    }
    // BP人材（2026-12-18）: 働いていたBPの請求も、その人の行で残す.
    for (final contract in PublicDemoPartnerStaff.activeIn(
      billedState.management,
      billedState.month,
    )) {
      shares['partner:${contract.candidateId}'] = contract.rate;
    }
    final m = closed.management;
    if (shares.isEmpty && m.receivableShares.isEmpty) return closed;
    return closed.withManagement(m.copyWith(receivableShares: shares));
  }

  /// After a real close: keeps the outlook the closed month had just before
  /// the 月末 button ([before]'s own trial close), so the month-end result
  /// compares 見込み with 実績 as of the moment of closing (2026-12-23 Duet
  /// 定期テストプレイ). Everything the player chose during the month — 移転・
  /// 社員旅行・採用・賞与・融資 — is already in that outlook (it is a trial run
  /// of the real close), so only what the close itself adds on top shows as a
  /// ずれ. Money-neutral.
  PublicDemoAggregate _withMonthPlan({required PublicDemoAggregate before}) {
    if (_moneyTrialDepth > 0) return this;
    final outlook = before.moneyOutlook;
    if (outlook == null) return this;
    final m = management;
    return PublicDemoAggregate._(
      state: state.withManagement(
        m.copyWith(
          monthPlans: {
            ...m.monthPlans,
            ...PublicDemoMoneyPlan.of(outlook.month).toEntries(),
          },
        ),
      ),
      workflow: workflow,
    );
  }
}
