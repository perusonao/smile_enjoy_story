import 'public_demo_bonus.dart';
import 'public_demo_assignment_pricing.dart';
import 'public_demo_emergency_loan.dart';
import 'public_demo_fiscal_close_id.dart';
import 'public_demo_founding_loan.dart';
import 'public_demo_revenue.dart';
import 'public_demo_office.dart';
import 'public_demo_partner_staff.dart';
import 'public_demo_privacy_cert.dart';
import 'public_demo_salary.dart';
import 'public_demo_satisfaction.dart';
import 'public_demo_salary_finance.dart';
import 'public_demo_state.dart';
import 'public_demo_summer_bonus_payment.dart';
import 'public_demo_referral.dart';
import 'public_demo_retirement.dart';
import 'public_demo_welfare.dart';
import 'public_demo_workflow_state.dart';

/// Pure, confirmed-information-only cash forecast for Public Demo 0.1
/// (Issue #148 Phase 1A).
///
/// This projects future monthly closes using only facts [PublicDemoState]
/// and [PublicDemoWorkflowState] already carry as SSOT:
///
///  * current cash and [PublicDemoState.pendingRevenue] (the existing
///    fixed 30-day collection lag — see [PublicDemoRevenuePayment]),
///  * revenue for the currently assigned engineer count, held constant
///    EXCEPT across the one month-boundary transition Public Demo 0.1's
///    real close already applies unconditionally from already-confirmed
///    workflow facts: April's close installs
///    [PublicDemoWorkflowState.orderedEngineerCount] — every engineer that
///    has already reached [PublicDemoSalesStage.ordered] through a genuine
///    sales-pipeline pass — as May's assigned count (see
///    [PublicDemoState.advanceToMay]). A forecast that starts in April
///    (or earlier) applies that exact same transition once its projected
///    April close resolves, using the identical pure fact
///    [PublicDemoAggregate.closeApril] itself reads — never a
///    forecast-local reinterpretation of "ordered". Every other month
///    boundary (May onward) still holds the assigned count constant: no
///    other transition in this range is a plain, already-confirmed fact
///    derivable without also simulating join/assignment-roster mechanics
///    that have not actually run yet, which would cross into predicting
///    uncertain future success,
///  * payroll and fixed costs for the currently joined roster, read from
///    [PublicDemoWorkflowState.joinedApplicants] (never a caller-chosen
///    subset — see below) and computed with the exact same
///    [PublicDemoSalaryFinance.monthlyExpenses] the real monthly close
///    uses (including any already-decided, month-dated raise —
///    [PublicDemoApplicant.salaryForMonth] — since that is a fixed future
///    obligation, not an uncertain success),
///  * the currently selected July summer bonus
///    ([PublicDemoState.summerBonusSelection]), calculated with the exact
///    same [PublicDemoSummerBonusPayment.calculateSummerBonus] the real
///    July close uses.
///
/// 自分で決めた支出・採用（2026-12-23 Duet定期テストプレイ）: プレイヤーが
/// すでに決めた採用（受け入れ済みのオファー）は、確定した情報として見込みに
/// 入れる. 入社は実際の締めと同じ [PublicDemoWorkflowState
/// .joinAcceptedForFiscalClose] で進め、その月の締めで入社した人の人件費は
/// 翌月の締めから入る（入社月に遡って払わない. 本番の締めと同じ）. 月の途中で
/// 決めた出来事・社員旅行などの精算（[PublicDemoManagementState.eventCashFor]）
/// も、その月の締めの見込みに入れる.
///
/// 決定済み売上: [forecast] の `decided` に「今の決定のまま今月を締めた状態」を
/// 渡すと、来月以降の請求はその名簿で見込む（参画が決まった人の売上が、お金の
/// 道と資金の見込みに入る）. 画面は [PublicDemoMoneyCommands.cashForecast] を
/// 使う.
///
/// Deliberately excluded: any future recruitment, interview, offer, or
/// sales-success outcome, and any hire whose offer is not yet accepted.
/// Those are uncertain future player/game outcomes, not confirmed
/// information, and mixing them in would make this a probability model
/// rather than a confirmed-information projection (see Issue #148 Phase 1
/// design principle).
///
/// [forecast] deliberately has no `joinedApplicants`/`hires` parameter of
/// its own — only the whole authoritative [workflow] — matching
/// [PublicDemoMonthlyClose.closeMay]'s authority contract exactly. A
/// caller-supplied subset of joined applicants (a stale snapshot, an
/// accidentally-empty list, one employee omitted) would make the
/// forecasted payroll/bonus diverge from what the real close actually
/// charges; deriving [PublicDemoWorkflowState.joinedApplicants] internally
/// from the complete authoritative roster closes that off entirely — there
/// is no parameter through which a caller could shrink, empty, or
/// stale-date the set.
///
/// This model never reads or writes any UI state and never mutates
/// [state] or [workflow] — [forecast] is a pure function over its
/// arguments. It also never re-derives monthly expense/revenue/bonus
/// formulas of its own: it calls the exact same pure helpers
/// [PublicDemoMonthlyClose] and [PublicDemoSummerBonusPayment] already
/// call, so a forecast can never diverge from what the real monthly close
/// would charge for the same confirmed facts.
class PublicDemoCashForecast {
  const PublicDemoCashForecast._();

  /// "当月末から次の3回の月次精算" (Issue #148 Phase 1A minimum scope).
  static const int defaultMonthsAhead = 3;

  /// Public Demo 0.1's last fiscal month (March); no close ever targets a
  /// month past this.
  static const int _lastFiscalMonth = 15;

  static PublicDemoCashForecastResult forecast({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    int monthsAhead = defaultMonthsAhead,
    ({PublicDemoState state, PublicDemoWorkflowState workflow})? decided,
    // まだ査定を決めていない賞与の見込み（支払う月 → 全員が標準の額）. 次の
    // 賞与は賞与不足の警告と同じ額. 見通しの中の後の賞与（冬の賞与など）も入れる.
    Map<int, int> assumedBonuses = const {},
    // 締めが足す人の費用（営業担当・引き留めの昇給・退職など。[PublicDemoAggregate]
    // の staffExpenseAdjustmentFor）。渡さなければ0.
    int Function(int month)? staffExpenses,
    int Function(int month)? decidedStaffExpenses,
  }) {
    assert(monthsAhead > 0, 'monthsAhead must be positive');
    // 入社した人の名簿は、受け入れ済みのオファーが入社する締めのたびに進める.
    var roster = workflow;
    final months = <PublicDemoCashForecastMonth>[];

    // A close-blocked state (fiscal year completed, or a terminal financial
    // status already reached) has no further monthly close ahead of it —
    // an empty, safe forecast is the correct, honest answer, not a
    // recomputation of a close that will never run (mirrors
    // PublicDemoState.isCloseBlocked, the same guard every real close
    // checks first).
    if (!state.isCloseBlocked) {
      // 製品版3モード: 年をまたいで続くプレイは、プレイの最後の月まで見通す.
      final lastMonth = state.playMode.isTrial
          ? _lastFiscalMonth
          : state.runEndMonth;
      final remainingMonths = lastMonth - state.month + 1;
      final steps = monthsAhead < remainingMonths
          ? monthsAhead
          : remainingMonths;

      var cash = state.cash;
      var pendingRevenue = state.pendingRevenue;
      var bonusSettled = state.summerBonusPaid;
      // Confirmed-transition tracking (P1 fix): starts at the current,
      // already-settled assigned count and only ever changes at the one
      // month boundary (April -> May) where the real close already
      // installs a new value from already-confirmed workflow facts — see
      // this class's own doc comment.
      var assignedCount = state.engineersAssigned;
      var loanBalance = state.foundingLoanBalance;
      // 月末の資金ショート（2026-12-20）: 緊急融資の残高（8月の締めから利息と返済）.
      var emergencyBalance = state.emergencyLoanBalance;
      // 再設計 第1段階: the contract rates already on the roster. The one
      // later change (April's close installing May's ordered count) has no
      // priced contracts yet, so it falls back to the unpriced rate.
      final pricedWorkflow = PublicDemoAssignmentPricing.priceUnpriced(
        state: state,
        workflow: workflow,
      );
      // 精算幅（2026-12-27）: 稼働時間は月ごとに決まっているので、先の月も
      // その月の締めと同じ精算後の額で見込む.
      var billedWorkflow = pricedWorkflow;
      // BP・自社開発の記録（穴埋めのBPは、締めのあとの記録に入る）.
      var billingManagement = state.management;
      var staffExpensesIn = staffExpenses;
      // 今月の締めで辞める人. 翌月からは給与を払わない.
      var departedIds = const <String>{};
      for (var step = 0; step < steps; step++) {
        final closedMonth = state.month + step;
        // 決定済み売上: 来月以降の請求は、今の決定のまま今月を締めた名簿で
        // 見込む（参画決定・入社前の受注・チーム案件・増員・穴埋め）.
        if (step == 1 && decided != null) {
          assignedCount = decided.state.engineersAssigned;
          billingManagement = decided.state.management;
          staffExpensesIn = decidedStaffExpenses ?? staffExpensesIn;
          departedIds = {
            for (final d in decided.state.management.departures) d.engineerId,
          };
          billedWorkflow = PublicDemoAssignmentPricing.priceUnpriced(
            state: decided.state,
            workflow: decided.workflow,
          );
        }
        final applicants = [
          for (final applicant in roster.joinedApplicants)
            if (!departedIds.contains(applicant.id)) applicant,
        ];
        final openingCash = cash;
        final assignedRates = PublicDemoAssignmentPricing.assignedRates(
          state: state.copyWith(
            month: closedMonth,
            engineersAssigned: assignedCount,
          ),
          workflow: billedWorkflow,
        );
        final cashReceived = pendingRevenue;
        final revenueRecognized =
            PublicDemoRevenue.monthlyRevenue(
              assignedCount: assignedCount,
              rates: assignedRates,
            ) +
            // BP人材（2026-12-18）: 受注済みのBPの契約は確定した売上.
            PublicDemoPartnerStaff.billingIn(billingManagement, closedMonth) +
            // 自社開発（2026-12-21）: リリースした自社プロダクトの収益.
            state.management.inHouse.billingIn(closedMonth);
        final monthlyExpenses =
            PublicDemoSalaryFinance.monthlyExpenses(
              baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
              hires: applicants,
              month: closedMonth,
            ) +
            // オフィス4段階: rent after a move (and the move's own money).
            PublicDemoOffice.rentFor(state.management, closedMonth) -
            PublicDemoSalary.otherMonthlyFixedCost +
            PublicDemoOffice.moveCashFor(state.management, closedMonth) +
            // BP人材: 協力会社への支払い.
            PublicDemoPartnerStaff.paymentIn(billingManagement, closedMonth) +
            // 福利厚生パッケージ: 1人あたりの費用（今の人数で見込む）.
            PublicDemoWelfare.costFor(
              state.management,
              closedMonth,
              headcount:
                  workflow.engineers
                      .where((e) => !departedIds.contains(e.id))
                      .length +
                  roster.joinedApplicants.length -
                  workflow.joinedApplicants.length,
            ) +
            // 紹介手当（2026-12-27）: 紹介で入社した人の手当.
            PublicDemoReferralCost.of(
              state.management,
              workflow,
              closedMonth,
              currentMonth: state.month,
            ) +
            // 定年・再雇用: この締めで払う退職金と、再雇用の給与の下がり分.
            PublicDemoRetirementCost.severanceIn(
              state.management.retirements,
              closedMonth,
            ) -
            PublicDemoRetirementCost.salarySavingIn(
              // 辞めた人は給与ごと外しているので、再雇用の下がり分は引かない.
              {
                for (final entry in state.management.retirements.entries)
                  if (!departedIds.contains(entry.key)) entry.key: entry.value,
              },
              workflow,
              closedMonth,
            ) +
            // Pマーク／ISMS（2026-12-20）: 申請費用・維持費.
            PublicDemoPrivacy.costIn(state.management, closedMonth) +
            // 自社開発（2026-12-21）: 開発費.
            state.management.inHouse.costIn(closedMonth) +
            // 受託案件（2026-12-21）: 残業代・違約金（出）と納品の報酬（入）.
            state.management.contractWork.cashIn(closedMonth) +
            // 締めと同じ、人にかかる費用（営業担当・昇給・退職など）.
            (staffExpensesIn?.call(closedMonth) ?? 0) +
            // 決めた出来事・社員旅行・トラブル対応などの精算（その月の締めで払う）.
            state.management.eventCashFor(closedMonth);
        // 賞与の査定（2026-12-21）: 決めた査定があればそれ、昔の一律の選択は
        // 7月だけ. 決めていない賞与の月は、確定した情報ではないので見込まない.
        final decidedBonus = state.management.bonus.decisionIn(closedMonth);
        // すでに払った7月賞与と、決めてある査定は見込みで置き換えない.
        final assumed =
            decidedBonus == null && !(closedMonth == 7 && bonusSettled)
            ? assumedBonuses[closedMonth] ?? 0
            : 0;
        final bonusPaid = decidedBonus != null
            ? PublicDemoBonus.amountFor(
                decision: decidedBonus,
                monthlySalaryOf: (id) =>
                    PublicDemoSatisfaction.salaryWithRaiseOf(
                      state: state,
                      workflow: workflow,
                      engineerId: id,
                      month: closedMonth,
                    ) ??
                    0,
                tenureOf: (id) => PublicDemoBonus.tenureFor(
                  bonusMonth: closedMonth,
                  joinCloseMonth: PublicDemoSalary.joinCloseMonthFor(
                    id,
                    applicants,
                  ),
                ),
              )
            : assumed > 0
            ? assumed
            : closedMonth == 7 && !bonusSettled
            ? PublicDemoSummerBonusPayment.calculateSummerBonus(
                plan: state.summerBonusSelection,
                applicants: applicants,
                month: 7,
              )
            : 0;
        // 再設計 第1段階: founding-loan repayment at this close.
        final loanRepaid = PublicDemoFoundingLoan.repaymentFor(
          month: closedMonth,
          balance: loanBalance,
        );
        final emergencyInterest = closedMonth >= 8
            ? PublicDemoEmergencyLoan.interestFor(emergencyBalance)
            : 0;
        final emergencyRepaid = closedMonth >= 8
            ? PublicDemoEmergencyLoan.repaymentFor(
                principal: state.emergencyLoanPrincipal,
                balance: emergencyBalance,
              )
            : 0;
        final closingCash =
            openingCash +
            cashReceived -
            monthlyExpenses -
            bonusPaid -
            loanRepaid -
            emergencyRepaid -
            emergencyInterest;
        loanBalance -= loanRepaid;
        emergencyBalance -= emergencyRepaid;

        months.add(
          PublicDemoCashForecastMonth(
            month: closedMonth,
            openingCash: openingCash,
            cashReceived: cashReceived,
            revenueRecognized: revenueRecognized,
            monthlyExpenses: monthlyExpenses,
            bonusPaid: bonusPaid,
            assumedBonus: assumed,
            loanRepaid: loanRepaid + emergencyRepaid,
            interestPaid: emergencyInterest,
            closingCash: closingCash,
          ),
        );

        cash = closingCash;
        pendingRevenue = revenueRecognized;
        // この締めで入社する人（受け入れ済みのオファー）. 人件費は翌月から.
        if (closedMonth >= 5) {
          roster = roster.joinAcceptedForFiscalClose(
            week: closedMonth * 4,
            currentFiscalCloseId: PublicDemoFiscalCloseId.forMonth(closedMonth),
          );
        }
        if (closedMonth == 7) bonusSettled = true;
        // April's close (closedMonth 4) always installs
        // workflow.orderedEngineerCount as the following month's assigned
        // count — see PublicDemoState.advanceToMay and
        // PublicDemoAggregate.closeApril, which read the exact same fact.
        if (closedMonth == 4) {
          assignedCount = workflow.orderedEngineerCount.clamp(
            0,
            state.engineerCount,
          );
          // The same May roster April's close builds, priced the way the
          // committed close prices it (contract start month 5).
          final mayState = state.copyWith(
            month: 5,
            engineersAssigned: assignedCount,
          );
          billedWorkflow = PublicDemoAssignmentPricing.priceUnpriced(
            state: mayState,
            workflow: workflow.assignOrderedForMay(),
          );
        }
      }
    }

    int? firstShortageMonth;
    for (final monthResult in months) {
      if (monthResult.isNegative) {
        firstShortageMonth = monthResult.month;
        break;
      }
    }

    return PublicDemoCashForecastResult(
      startMonth: state.month,
      months: List.unmodifiable(months),
      firstShortageMonth: firstShortageMonth,
    );
  }
}

/// One forecasted month-end close, shaped like
/// [PublicDemoMonthlyCashFlow]'s already-established fields so a later UI
/// can reuse the same rendering it uses for a historical closed month.
class PublicDemoCashForecastMonth {
  const PublicDemoCashForecastMonth({
    required this.month,
    required this.openingCash,
    required this.cashReceived,
    required this.revenueRecognized,
    required this.monthlyExpenses,
    required this.bonusPaid,
    this.assumedBonus = 0,
    this.loanRepaid = 0,
    this.interestPaid = 0,
    required this.closingCash,
  });

  /// 月末の資金ショート（2026-12-20）: 緊急融資の利息.
  final int interestPaid;

  /// 再設計 第1段階: founding-loan repayment at this close.
  final int loanRepaid;

  /// The internal month number (4-15) this projected close targets.
  final int month;
  final int openingCash;
  final int cashReceived;
  final int revenueRecognized;
  final int monthlyExpenses;
  final int bonusPaid;

  /// [bonusPaid] のうち、査定前の見込み（全員が標準）の額. 決まっていなければ
  /// 0。今月の見込み（締めの試算）には入らないので、そちらに合わせるときは
  /// この分を戻す.
  final int assumedBonus;
  final int closingCash;

  bool get isNegative => closingCash < 0;
}

/// Result of [PublicDemoCashForecast.forecast]: a confirmed-information-only
/// projection, never a recomputation of uncertain future success.
///
/// [basis] is a stable, explicit marker later UI can read to label this
/// data as confirmed-information-based, without inferring that fact from
/// the shape of the result.
class PublicDemoCashForecastResult {
  const PublicDemoCashForecastResult({
    required this.startMonth,
    required this.months,
    required this.firstShortageMonth,
  });

  /// The month the forecast was generated from (the first projected close
  /// targets this exact month).
  final int startMonth;

  /// One entry per projected monthly close, in chronological order.
  final List<PublicDemoCashForecastMonth> months;

  /// The first projected month whose closing cash is negative, or `null`
  /// when every projected month in [months] stays non-negative.
  final int? firstShortageMonth;

  /// Every projected month in this result is derived only from confirmed
  /// current-state facts (see [PublicDemoCashForecast]'s class doc) —
  /// never a projected recruitment, interview, or sales success.
  PublicDemoCashForecastBasis get basis =>
      PublicDemoCashForecastBasis.confirmedOnly;

  bool get hasShortage => firstShortageMonth != null;

  /// True when no projected month in [months] goes cash-negative. This is
  /// the forecast's own explicit safety signal — it never depends on
  /// whether [months] happens to be non-empty (an empty forecast, from an
  /// already close-blocked state, is also safe: there is no further close
  /// left to run out of cash).
  bool get isSafe => !hasShortage;
}

/// The information basis a [PublicDemoCashForecastResult] was computed
/// from. Public Demo 0.1 Phase 1A only ever produces [confirmedOnly].
enum PublicDemoCashForecastBasis {
  /// Cash, accounts-receivable collection, payroll, fixed costs, and any
  /// already-decided bonus/raise — never a projected recruitment,
  /// interview, or sales outcome.
  confirmedOnly,
}
