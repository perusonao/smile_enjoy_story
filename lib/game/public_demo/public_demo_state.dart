import 'dart:convert';

import '../../domain/models/sales_profile.dart' show Industry;
import '../engine/rng.dart' show stableHash;
import '../../domain/models/language_skill.dart';
import '../../domain/models/programming_language.dart';
import 'public_demo_bonus.dart';
import 'public_demo_client_book.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_financial_status.dart';
import 'public_demo_emergency_loan.dart';
import 'public_demo_founding_loan.dart';
import 'public_demo_growth_engine.dart';
import 'public_demo_management_state.dart';
import 'public_demo_recruitment_season.dart';
import 'public_demo_sales_rep.dart';
import 'public_demo_monthly_cash_flow.dart';
import 'public_demo_monthly_growth.dart';
import 'public_demo_play_mode.dart';

export 'public_demo_play_mode.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_summer_bonus_plan.dart';
import 'public_demo_summer_bonus_payment.dart';

/// Authoritative, unforgeable proof that
/// [PublicDemoState.useSalesSlotForInterview] actually consumed one sales
/// slot on this exact call (WORKFLOW-STATE-1AB FIX3 P1-1) — not merely that
/// the method was invoked (it is a no-op, minting nothing, once
/// `salesRemaining` is exhausted or the fiscal year is already completed).
///
/// Constructor private to this file: the only place that can construct one
/// is [PublicDemoState.useSalesSlotForInterview] itself. This is what closes
/// WORKFLOW-STATE-1AB FIX2's residual P1-1 gap — `PublicDemoApplicant`
/// alone can never validate its own interview prerequisite (an available
/// sales slot lives on the finance side of the aggregate, not on the
/// applicant) — by making that cross-aggregate fact a locally-checkable,
/// unforgeable parameter instead:
/// [PublicDemoApplicant.completeInterview] (public_demo_recruitment.dart)
/// requires one, so interview authority can never be minted without a real,
/// same-transaction sales-slot consumption. Only the TYPE (not the private
/// constructor) needs to cross that file boundary, which Dart's ordinary
/// cross-file type references allow — `completeInterview` never constructs
/// one itself, only accepts a genuine instance as a parameter.
/// [PublicDemoAggregate.completeInterview] (public_demo_aggregate.dart) is
/// the only production caller of either method.
class PublicDemoSalesSlotConsumptionProof {
  const PublicDemoSalesSlotConsumptionProof._();
}

/// Minimal state for Public Demo 0.1 MVP-A.
class PublicDemoState {
  factory PublicDemoState({
    required int month,
    required int cash,
    required int engineerCount,
    required int adminCount,
    required int salesCapacity,
    required int salesUsed,
    required int engineersWaiting,
    required int engineersAssigned,
    List<String> joinedApplicantIds = const [],
    List<PublicDemoEngineerRuntime> engineerRuntimes =
        publicDemoInitialEngineerRuntimes,
    List<PublicDemoMonthlyGrowth> latestGrowthResults = const [],
    List<int> growthAppliedMonths = const [],
    Map<String, PublicDemoGrowthSource> trainingSelections = const {},
    PublicDemoSummerBonusPlan summerBonusSelection =
        PublicDemoSummerBonusPlan.none,
    bool summerBonusDecisionConfirmed = false,
    bool summerBonusPaid = false,
    int? summerBonusPaidMonth,
    int? summerBonusPaidAmount,
    int? recruitmentMediumUsedMonth,
    int pendingRevenue = 0,
    bool fiscalYearCompleted = false,
    PublicDemoFinancialStatus financialStatus =
        PublicDemoFinancialStatus.normal,
    int? monthOpeningCash,
    int monthTrainingSpent = 0,
    int monthRecruitmentSpent = 0,
    PublicDemoMonthlyCashFlow? latestMonthlyCashFlow,
    int runSeed = 0,
    bool foundingLoanTaken = false,
    int foundingLoanBalance = 0,
    bool emergencyLoanTaken = false,
    int emergencyLoanPrincipal = 0,
    int emergencyLoanBalance = 0,
    PublicDemoManagementState management = PublicDemoManagementState.initial,
    PublicDemoPlayMode playMode = PublicDemoPlayMode.trial,
  }) => PublicDemoState._(
    month: month,
    cash: cash,
    engineerCount: engineerCount,
    adminCount: adminCount,
    salesCapacity: salesCapacity,
    salesUsed: salesUsed,
    engineersWaiting: engineersWaiting,
    engineersAssigned: engineersAssigned,
    joinedApplicantIds: joinedApplicantIds,
    engineerRuntimes: engineerRuntimes,
    latestGrowthResults: latestGrowthResults,
    growthAppliedMonths: growthAppliedMonths,
    trainingSelections: _trainingSelectionsOnly(trainingSelections),
    summerBonusSelection: summerBonusSelection,
    summerBonusDecisionConfirmed: summerBonusDecisionConfirmed,
    summerBonusPaid: _hasValidSummerBonusPayment(
      paid: summerBonusPaid,
      month: summerBonusPaidMonth,
      amount: summerBonusPaidAmount,
    ),
    summerBonusPaidMonth:
        _hasValidSummerBonusPayment(
          paid: summerBonusPaid,
          month: summerBonusPaidMonth,
          amount: summerBonusPaidAmount,
        )
        ? summerBonusPaidMonth
        : null,
    summerBonusPaidAmount:
        _hasValidSummerBonusPayment(
          paid: summerBonusPaid,
          month: summerBonusPaidMonth,
          amount: summerBonusPaidAmount,
        )
        ? summerBonusPaidAmount
        : null,
    recruitmentMediumUsedMonth: _normalizedRecruitmentMediaMonth(
      recruitmentMediumUsedMonth,
      playMode.runEndMonth,
    ),
    pendingRevenue: _normalizedPendingRevenue(pendingRevenue),
    fiscalYearCompleted: fiscalYearCompleted,
    financialStatus: financialStatus,
    monthOpeningCash: monthOpeningCash ?? cash,
    monthTrainingSpent: monthTrainingSpent < 0 ? 0 : monthTrainingSpent,
    monthRecruitmentSpent: monthRecruitmentSpent < 0
        ? 0
        : monthRecruitmentSpent,
    latestMonthlyCashFlow: latestMonthlyCashFlow,
    runSeed: runSeed,
    foundingLoanTaken: foundingLoanTaken,
    foundingLoanBalance: foundingLoanTaken && foundingLoanBalance > 0
        ? foundingLoanBalance
        : 0,
    emergencyLoanTaken: emergencyLoanTaken,
    emergencyLoanPrincipal: emergencyLoanTaken && emergencyLoanPrincipal > 0
        ? emergencyLoanPrincipal
        : 0,
    emergencyLoanBalance: emergencyLoanTaken && emergencyLoanBalance > 0
        ? emergencyLoanBalance
        : 0,
    management: management,
    playMode: playMode,
  );

  const PublicDemoState._({
    required this.month,
    required this.cash,
    required this.engineerCount,
    required this.adminCount,
    required this.salesCapacity,
    required this.salesUsed,
    required this.engineersWaiting,
    required this.engineersAssigned,
    required this.joinedApplicantIds,
    required this.engineerRuntimes,
    required this.latestGrowthResults,
    required this.growthAppliedMonths,
    required this.trainingSelections,
    required this.summerBonusSelection,
    required this.summerBonusDecisionConfirmed,
    required this.summerBonusPaid,
    required this.summerBonusPaidMonth,
    required this.summerBonusPaidAmount,
    required this.recruitmentMediumUsedMonth,
    required this.pendingRevenue,
    required this.fiscalYearCompleted,
    required this.financialStatus,
    required this.monthOpeningCash,
    required this.monthTrainingSpent,
    required this.monthRecruitmentSpent,
    required this.latestMonthlyCashFlow,
    required this.runSeed,
    required this.foundingLoanTaken,
    required this.foundingLoanBalance,
    required this.emergencyLoanTaken,
    required this.emergencyLoanPrincipal,
    required this.emergencyLoanBalance,
    required this.management,
    required this.playMode,
  });

  /// 製品版3モード: 遊び方（体験版・年数・目的達成・破産まで）.
  final PublicDemoPlayMode playMode;

  /// このプレイの最後の月（体験版は3月=15）.
  int get runEndMonth => playMode.runEndMonth;

  /// 何年目か.
  int get year => PublicDemoCalendar.yearOf(month);

  /// 今の月が年度の3月で、まだプレイが続くか（年の変わり目）.
  bool get isIntermediateYearEnd =>
      PublicDemoCalendar.isFiscalYearEnd(month) && month < runEndMonth;

  /// Returns this state with [playMode] replaced (start screen and the
  /// fiscal-year-end close only).
  PublicDemoState withPlayMode(PublicDemoPlayMode playMode) =>
      _copyWith(playMode: playMode);

  /// 再設計 第2段階「判断の密度」: satisfaction changes, departure warnings,
  /// 1on1s, renewal choices, departures, the sales rep and lead/team
  /// projects ([PublicDemoManagementState]).
  final PublicDemoManagementState management;

  /// Returns this state with [management] replaced. Only
  /// [PublicDemoAggregate]'s stage-2 commands and closes call this.
  PublicDemoState withManagement(PublicDemoManagementState management) =>
      _copyWith(management: management);

  /// 再設計 第2段階: removes a departed engineer from the headcount, the
  /// runtimes, training selections and — for a joined hire — the
  /// joined-applicant projection. [assignedIds] is the resulting month's
  /// assignment roster (re-projected, never a bare -1).
  PublicDemoState recordDeparture({
    required String engineerId,
    required int assignedCount,
  }) {
    final nextCount = engineerCount - 1;
    return _copyWith(
      engineerCount: nextCount,
      engineersAssigned: assignedCount,
      engineersWaiting: nextCount - assignedCount,
      engineerRuntimes: [
        for (final runtime in engineerRuntimes)
          if (runtime.engineerId != engineerId) runtime,
      ],
      trainingSelections: {
        for (final entry in trainingSelections.entries)
          if (entry.key != engineerId) entry.key: entry.value,
      },
      joinedApplicantIds: [
        for (final id in joinedApplicantIds)
          if (id != engineerId) id,
      ],
    );
  }

  /// 再設計 第1段階: whether the one-time May founding loan was taken
  /// ([PublicDemoFoundingLoan]).
  final bool foundingLoanTaken;

  /// 再設計 第1段階: founding-loan principal still owed (¥). `0` when the
  /// loan was never taken.
  final int foundingLoanBalance;

  /// Whether the founding loan can be taken right now: May, not yet taken,
  /// and the month still open.
  bool get canTakeFoundingLoan =>
      month == PublicDemoFoundingLoan.offerMonth &&
      !foundingLoanTaken &&
      !isCloseBlocked;

  /// Takes the founding loan: cash +¥3,000,000 and the same amount owed.
  /// A no-op ([this]) whenever [canTakeFoundingLoan] is false.
  PublicDemoState takeFoundingLoan() {
    if (!canTakeFoundingLoan) return this;
    return _copyWith(
      cash: cash + PublicDemoFoundingLoan.principal,
      foundingLoanTaken: true,
      foundingLoanBalance: PublicDemoFoundingLoan.principal,
    );
  }

  /// 再設計 第4段階: the bank's extra loan (a random event) — cash +[amount]
  /// now, owed with the founding loan and repaid the same way. Only once the
  /// founding loan was taken and while the month is open.
  PublicDemoState takeExtraLoan(int amount) {
    if (!foundingLoanTaken || isCloseBlocked || amount <= 0) return this;
    return _copyWith(
      cash: cash + amount,
      foundingLoanBalance: foundingLoanBalance + amount,
    );
  }

  /// Founding-loan repayment due at this month's close.
  int get foundingLoanRepaymentDue => PublicDemoFoundingLoan.repaymentFor(
    month: month,
    balance: foundingLoanBalance,
  );

  /// 月末の資金ショート（Owner決定 2026-12-20）: 緊急融資を受けたか.
  /// 1プレイにつき1回だけ（返し終えても true のまま）.
  final bool emergencyLoanTaken;

  /// 緊急融資の元本（円）. 受けていなければ 0.
  final int emergencyLoanPrincipal;

  /// 緊急融資の残高（円）. 創業融資とは別に持つ.
  final int emergencyLoanBalance;

  /// 創業融資と緊急融資を合わせた借入残.
  int get totalLoanBalance => foundingLoanBalance + emergencyLoanBalance;

  /// 緊急融資の利息（この月の締めで払う. 通常の締め=8月以降だけ）.
  int get emergencyLoanInterestDue => month >= 8
      ? PublicDemoEmergencyLoan.interestFor(emergencyLoanBalance)
      : 0;

  /// 緊急融資の元本返済（この月の締めで払う. 通常の締め=8月以降だけ）.
  int get emergencyLoanRepaymentDue => month >= 8
      ? PublicDemoEmergencyLoan.repaymentFor(
          principal: emergencyLoanPrincipal,
          balance: emergencyLoanBalance,
        )
      : 0;

  /// 月末の締めの結果、現金がマイナスで、緊急融資かゲームオーバーかの判断を
  /// 待っている状態. この間は月の締めが進まない（[isMonthCloseBlocked]）.
  bool get isRescuePending =>
      financialStatus == PublicDemoFinancialStatus.cashShortage;

  /// 緊急融資を今受けられるか（判断待ちで、まだ使っていない）.
  bool get canTakeEmergencyLoan =>
      isRescuePending && !emergencyLoanTaken && !isCloseBlocked;

  /// 判断待ちでこれから受ける緊急融資の額. 判断待ちでなければ 0.
  int get emergencyLoanOffer {
    if (!isRescuePending || emergencyLoanTaken) return 0;
    final flow = latestMonthlyCashFlow;
    return PublicDemoEmergencyLoan.principalFor(
      shortfall: cash < 0 ? -cash : 0,
      monthlyFixedCost: flow == null
          ? 0
          : flow.salaryPaid + flow.fixedCostsPaid,
    );
  }

  /// 判断待ちになった締めが、このプレイの最後の月（3月）の締めか.
  /// 最終月の締めは月が進まず、年度完了も判断のあとまで保留する.
  bool get _pendingAtFinalClose =>
      isRescuePending &&
      month == runEndMonth &&
      latestMonthlyCashFlow?.month == runEndMonth;

  /// 緊急融資を受ける: 現金 +[emergencyLoanOffer]、同額の借入残. 判断待ちの
  /// ときだけ（それ以外は何もしない）. 締めた月の最終結果にも借入として
  /// 載せる（月の初めの現金と一致させる）. 最終月の締めなら、ここで年度が
  /// 完了する.
  PublicDemoState takeEmergencyLoan() {
    if (!canTakeEmergencyLoan) return this;
    final amount = emergencyLoanOffer;
    final flow = latestMonthlyCashFlow;
    final finalClose = _pendingAtFinalClose;
    return _copyWith(
      cash: cash + amount,
      monthOpeningCash: monthOpeningCash + amount,
      emergencyLoanTaken: true,
      emergencyLoanPrincipal: amount,
      emergencyLoanBalance: amount,
      financialStatus: PublicDemoFinancialStatus.normal,
      fiscalYearCompleted: finalClose ? true : fiscalYearCompleted,
      latestMonthlyCashFlow: flow?.withEmergencyLoan(amount),
    );
  }

  /// 緊急融資を受けない: ゲームオーバー（倒産. 最終月の締めなら3月の資金
  /// 不足）になる. 判断待ちのときだけ.
  PublicDemoState declineEmergencyLoan() {
    if (!isRescuePending || isCloseBlocked) return this;
    return _copyWith(
      financialStatus: _pendingAtFinalClose
          ? PublicDemoFinancialStatus.marchCashShortageFailure
          : PublicDemoFinancialStatus.bankruptcy,
    );
  }

  /// 月の締めを進められない状態か: 年度が終わった／ゲームオーバー（
  /// [isCloseBlocked]）か、緊急融資の判断待ち（[isRescuePending]）.
  /// 判断待ちの間は、締め（売上の入金・給与・成長・現金の動き）を一切
  /// 二重に進めない.
  bool get isMonthCloseBlocked => isCloseBlocked || isRescuePending;

  /// Starts a brand-new playthrough (SEEDED-RNG-REUSE-1). [runSeed] is the
  /// stable per-playthrough seed every future independently-reproducible
  /// content stream (recruitment candidates, interviews, project
  /// generation -- see [PublicDemoRngNamespace]) will eventually derive
  /// from via `PublicDemoRng`; when the caller doesn't supply one, a fresh
  /// value is drawn the same way [GameEngine.newGame]/[PrologueEngine
  /// .newGame] already draw the main game's own market seed --
  /// `DateTime.now().millisecondsSinceEpoch & 0x7fffffff` -- so "4月から
  /// もう一度" (a fresh call to this factory) always starts a new,
  /// independent playthrough's seed, never the abandoned one's.
  factory PublicDemoState.aprilStart({int? runSeed}) => PublicDemoState(
    month: 4,
    cash: 4000000,
    engineerCount: 2,
    adminCount: 1,
    // 再設計 第2段階: 手番は月3（営業担当の採用で+2、[PublicDemoSalesRep]）.
    salesCapacity: PublicDemoSalesRep.baseSalesCapacity,
    salesUsed: 0,
    engineersWaiting: 2,
    engineersAssigned: 0,
    runSeed: runSeed ?? (DateTime.now().millisecondsSinceEpoch & 0x7fffffff),
  );
  final int month,
      cash,
      engineerCount,
      adminCount,
      salesCapacity,
      salesUsed,
      engineersWaiting,
      engineersAssigned;

  /// A DERIVED PROJECTION (WORKFLOW-STATE-1 §24), kept here only for the
  /// finance/monthly-close callers already reading it as a plain
  /// `List<String>`. SOURCE OF TRUTH: [PublicDemoWorkflowState.applicants]
  /// (specifically each applicant's `hasJoined`), surfaced as
  /// `PublicDemoWorkflowState.joinedApplicantIds`. This field is only ever
  /// written by passing that already-computed projection in at month-close
  /// time (see `PublicDemoMonthlyClose.closeMay`'s `joinedApplicantIds`
  /// parameter) — nothing here writes back through to the workflow.
  final List<String> joinedApplicantIds;

  /// Actual employee capabilities. Assignments only own project conditions.
  final List<PublicDemoEngineerRuntime> engineerRuntimes;

  /// Most recently closed month's results for EG-4.  Results are historical
  /// facts, not UI text or a prompt to recalculate growth.
  final List<PublicDemoMonthlyGrowth> latestGrowthResults;

  /// Month numbers whose growth has already been applied.  This makes a
  /// repeated month-end command a no-op even outside the normal UI flow.
  final List<int> growthAppliedMonths;

  /// Selected training for each engineer. Values are always training sources,
  /// never assignment or waiting states.
  final Map<String, PublicDemoGrowthSource> trainingSelections;

  /// The player's intended July summer bonus. Selection and payment are
  /// deliberately separate: BONUS-2A will calculate and deduct the payment.
  final PublicDemoSummerBonusPlan summerBonusSelection;

  /// Whether the player has explicitly completed the July bonus decision.
  /// This is distinct from [summerBonusSelection] because `none` is both a
  /// valid confirmed decision and the fresh-state default.
  final bool summerBonusDecisionConfirmed;

  final bool summerBonusPaid;
  final int? summerBonusPaidMonth;
  final int? summerBonusPaidAmount;

  /// The one month in which the company used a recruitment medium.
  ///
  /// Public Demo 0.1 only needs the latest use because a medium may be used
  /// once per company per month. JOB-2 owns the transaction that calls this.
  final int? recruitmentMediumUsedMonth;

  /// Revenue already recognized but not yet collected: it becomes cash at a
  /// future month-end close under the fixed 30-day payment term (REVENUE-0
  /// §15-17). REVENUE-1 only carries this balance; REVENUE-2 generates it
  /// and REVENUE-4 wires it into cash at month-end.
  final int pendingRevenue;

  /// Whether the fiscal year (April through March, internal months 4-15)
  /// has been closed out. This is the minimal signal Public Demo 0.1 needs
  /// to show a year-end state instead of a 16th month; it carries no score,
  /// rank, or other year-end detail (12MONTH-3 scope).
  final bool fiscalYearCompleted;

  /// The single authoritative financial-health status (FINANCE-FAILURE-1A+
  /// 1B) — see [PublicDemoFinancialStatus]'s own class doc for the full
  /// shortage/recovery/bankruptcy/March-failure contract. Never inferred
  /// from [cash]'s sign or from [fiscalYearCompleted] by any caller; this
  /// field is the sole source of truth.
  final PublicDemoFinancialStatus financialStatus;

  /// Whether either terminal financial outcome has been reached —
  /// [PublicDemoFinancialStatus.bankruptcy] or
  /// [PublicDemoFinancialStatus.marchCashShortageFailure]. Terminal once
  /// true: it can never be cleared by any later close.
  bool get isFinanciallyTerminal => financialStatus.isTerminal;

  /// The single authoritative guard every monthly-close command checks
  /// before mutating anything (WORKFLOW-STATE-1AB's pre-AR-idempotency
  /// contract, extended to the financial-terminal case): once the fiscal
  /// year is completed OR a terminal financial status has been reached, no
  /// further monthly close may collect AR, apply Growth, pay salary/fixed
  /// costs/bonus, move cash, or record a cash-flow fact. A retried close
  /// against a [isCloseBlocked] state is a no-op, not a partial mutation.
  bool get isCloseBlocked => fiscalYearCompleted || isFinanciallyTerminal;

  /// Whether an optional, obligation-creating action must be rejected by
  /// domain authority: recruitment media (including free media), accepting
  /// a new salary offer, internal paid training, and selecting a summer
  /// bonus above [PublicDemoSummerBonusPlan.none] (FINANCE-FAILURE-1A+1B
  /// §13-16). True during the [PublicDemoFinancialStatus.cashShortage]
  /// grace period and for either terminal status — sales, interviews,
  /// assignment/order progression, existing payroll, and AR settlement
  /// remain unaffected.
  bool get isFinanciallyRestricted =>
      financialStatus == PublicDemoFinancialStatus.cashShortage ||
      isFinanciallyTerminal;

  /// The cash balance at the moment the current [month] began (FINANCE-UX-1)
  /// — a snapshot taken by the last month-advancing transition, not a
  /// recomputation. Mid-month transactions (training, recruitment media)
  /// change [cash] without touching this, so it stays the true opening
  /// balance for whichever month is currently in progress.
  final int monthOpeningCash;

  /// Actual internal-training charges paid so far this month, accumulated
  /// from each transaction's own already-computed amount. Resets to 0 every
  /// time the month advances.
  final int monthTrainingSpent;

  /// Actual recruitment-media charges paid so far this month, accumulated
  /// the same way as [monthTrainingSpent].
  final int monthRecruitmentSpent;

  /// The cash-flow explanation for the most recently closed month
  /// (FINANCE-UX-1). Historical fact recorded by [PublicDemoMonthlyClose],
  /// not a value the UI recomputes — mirrors [latestGrowthResults]'s role
  /// for growth.
  final PublicDemoMonthlyCashFlow? latestMonthlyCashFlow;

  /// The stable seed for this one playthrough (SEEDED-RNG-REUSE-1),
  /// generated once by [aprilStart] and carried unchanged through every
  /// later [copyWith]/month transition/save-reload -- never regenerated by
  /// any of them. Future independently-reproducible content streams
  /// (recruitment candidates, interviews, project generation) derive their
  /// own per-stream seed from this value via `PublicDemoRng`
  /// (`public_demo_rng.dart`), never by constructing `Random()` directly.
  final int runSeed;

  static int _normalizedPendingRevenue(int value) => value < 0 ? 0 : value;

  static bool _hasValidSummerBonusPayment({
    required bool paid,
    required int? month,
    required int? amount,
  }) => paid && month == 7 && amount != null && amount >= 0;

  /// Recruitment media is only usable through August (8): no month past 5
  /// has a UI flow that can process a generated applicant, and 12MONTH-3
  /// briefly widened this to 4-15 without one, creating a paid dead end for
  /// September-March (12MONTH-3-FIX1 P1-2). Kept at the pre-12MONTH-3 4-8
  /// range rather than narrowed further, since month 7's identical
  /// pre-existing gap is an intentional follow-up, not something this fix
  /// changes (see SES_12MONTH-3_P1_Fixes_Result.md).
  ///
  /// 再設計 第2段階: 採用の通年化 — open April–February
  /// ([PublicDemoRecruitmentSeason]); the Sales tab's applicant flow serves
  /// every month now.
  /// 製品版3モード: 求人の窓は年ごと（暦の4〜2月）に開く. その周回の最後の
  /// 月 [lastMonth] より先は開かない（体験版は今までどおり4〜2月だけ）.
  static int? _normalizedRecruitmentMediaMonth(int? month, int lastMonth) =>
      month != null &&
          month <= lastMonth &&
          PublicDemoRecruitmentSeason.isOpen(month)
      ? month
      : null;

  static Map<String, PublicDemoGrowthSource> _trainingSelectionsOnly(
    Map<String, PublicDemoGrowthSource> selections,
  ) => Map.unmodifiable({
    for (final entry in selections.entries)
      if (_isTrainingSource(entry.value)) entry.key: entry.value,
  });

  static bool _isTrainingSource(PublicDemoGrowthSource source) =>
      source == PublicDemoGrowthSource.internalTraining ||
      source == PublicDemoGrowthSource.externalTraining;

  int get salesRemaining => salesCapacity - salesUsed;

  bool canUseRecruitmentMediaInMonth(int month) =>
      _normalizedRecruitmentMediaMonth(month, runEndMonth) != null &&
      recruitmentMediumUsedMonth != month;

  /// Whether [month] is inside the recruiting window at all — unlike
  /// [canUseRecruitmentMediaInMonth], this ignores this month's own usage.
  ///
  /// PR #210 merge-blocker follow-up: the Sales tab's 求人媒体 card used to
  /// be gated on [canUseRecruitmentMediaInMonth] directly, which meant the
  /// entire card (including its own always-informational "現預金" line)
  /// vanished the instant the player used it, rather than staying visible
  /// with its button disabled ("今月は利用済み") the way the old fixed
  /// `month == 5` gate always displayed it for all of May regardless of
  /// use. A UI *visibility* gate must only ask "are we inside the window",
  /// never "is it still usable this instant" — the latter question belongs
  /// to the button's own `used` state, computed separately (see
  /// `_RecruitmentMediaCard`), exactly as it already was before this fix.
  bool isRecruitmentMediaWindowMonth(int month) =>
      _normalizedRecruitmentMediaMonth(month, runEndMonth) != null;

  /// Records only the company-wide monthly usage guard. It deliberately does
  /// not select a medium, charge cash, or generate applicants.
  PublicDemoState markRecruitmentMediaUsed(int month) {
    if (!canUseRecruitmentMediaInMonth(month)) return this;
    return copyWith(recruitmentMediumUsedMonth: month);
  }

  PublicDemoState selectInternalTraining(String engineerId) =>
      _selectTraining(engineerId, PublicDemoGrowthSource.internalTraining);

  PublicDemoState selectExternalTraining(String engineerId) =>
      _selectTraining(engineerId, PublicDemoGrowthSource.externalTraining);

  /// POST-12MONTH-1: once the fiscal year is closed out, no further
  /// training selection or cancellation may mutate state — Public Demo 0.1
  /// is a read-only terminal state from that point on. This is the single
  /// SSOT guard for both [selectInternalTraining] and
  /// [selectExternalTraining] (which both delegate here).
  PublicDemoState _selectTraining(
    String engineerId,
    PublicDemoGrowthSource source,
  ) {
    if (fiscalYearCompleted) return this;
    return copyWith(
      trainingSelections: {...trainingSelections, engineerId: source},
    );
  }

  PublicDemoState cancelTraining(String engineerId) {
    if (fiscalYearCompleted) return this;
    return copyWith(
      trainingSelections: {
        for (final entry in trainingSelections.entries)
          if (entry.key != engineerId) entry.key: entry.value,
      },
    );
  }

  /// 賞与の査定（2026-12-21）: 今月（7月か12月）の賞与を決めたか. 決めるまで
  /// 月を締められない（強制イベント）. 昔の一律の決定も数える.
  bool get bonusDecisionConfirmed =>
      management.bonus.isDecidedIn(month) ||
      (month == 7 && summerBonusDecisionConfirmed);

  /// 今月が賞与の月で、まだ決めていない.
  bool get bonusDecisionPending =>
      PublicDemoBonus.isBonusMonth(month) &&
      !fiscalYearCompleted &&
      !bonusDecisionConfirmed;

  /// Updates the intended bonus without changing cash, salary, or growth.
  /// Once paid, the historical decision is immutable. Once the fiscal year
  /// is completed, this is a no-op as well (POST-12MONTH-1). A plan above
  /// [PublicDemoSummerBonusPlan.none] is also rejected while
  /// [isFinanciallyRestricted] (FINANCE-FAILURE-1A+1B §13/16) — selecting
  /// [PublicDemoSummerBonusPlan.none] itself always remains available.
  PublicDemoState selectSummerBonus(PublicDemoSummerBonusPlan plan) {
    if (fiscalYearCompleted ||
        summerBonusPaid ||
        plan == summerBonusSelection) {
      return this;
    }
    if (plan != PublicDemoSummerBonusPlan.none && isFinanciallyRestricted) {
      return this;
    }
    return copyWith(summerBonusSelection: plan);
  }

  /// Records an explicit July bonus decision, including a confirmed `none`.
  /// The selected plan remains editable until payment, but the completed
  /// decision fact is preserved for the July-close gate and persistence.
  PublicDemoState confirmSummerBonusDecision(PublicDemoSummerBonusPlan plan) {
    if (month != 7 || fiscalYearCompleted || summerBonusPaid) return this;
    if (plan != PublicDemoSummerBonusPlan.none && isFinanciallyRestricted) {
      return this;
    }
    return copyWith(
      summerBonusSelection: plan,
      summerBonusDecisionConfirmed: true,
    );
  }

  /// Records a completed July payment without applying any cash movement.
  /// BONUS-2A must compose this with its accounting transaction.
  PublicDemoState markSummerBonusPaid({
    required int month,
    required int amount,
  }) {
    if (summerBonusPaid || month != 7 || amount < 0) return this;
    return copyWith(
      summerBonusPaid: true,
      summerBonusPaidMonth: month,
      summerBonusPaidAmount: amount,
    );
  }

  /// A no-op once the fiscal year is completed (POST-12MONTH-1): sales
  /// activity is a game-progression action, not read-only navigation.
  PublicDemoState useSalesSlot() {
    if (fiscalYearCompleted || salesRemaining <= 0) return this;
    return copyWith(salesUsed: salesUsed + 1);
  }

  /// Same slot-budget rule as [useSalesSlot], but also returns unforgeable
  /// proof of genuine consumption when it actually happens
  /// (WORKFLOW-STATE-1AB FIX3 P1-1). [PublicDemoAggregate.completeInterview]
  /// is the only production caller: it passes the proof to
  /// [PublicDemoApplicant.completeInterview], the sole way to mint an
  /// interview record, so that authority can never be minted without a real,
  /// same-transaction sales-slot consumption.
  PublicDemoSalesSlotConsumptionResult useSalesSlotForInterview() {
    if (fiscalYearCompleted || salesRemaining <= 0) {
      return PublicDemoSalesSlotConsumptionResult._(state: this, proof: null);
    }
    return PublicDemoSalesSlotConsumptionResult._(
      state: copyWith(salesUsed: salesUsed + 1),
      proof: const PublicDemoSalesSlotConsumptionProof._(),
    );
  }

  PublicDemoState advanceToMay({
    required int monthlyExpenses,
    required int orderedEngineers,
  }) {
    if (month != 4 || isMonthCloseBlocked) return this;
    final assigned = orderedEngineers.clamp(0, engineerCount);
    final nextCash = cash - monthlyExpenses;
    return copyWith(
      month: 5,
      cash: nextCash,
      salesUsed: 0,
      engineersAssigned: assigned,
      engineersWaiting: engineerCount - assigned,
      financialStatus: PublicDemoFinancialStatus.afterClose(
        previous: financialStatus,
        isMarch: false,
        closingCash: nextCash,
        rescueUsed: emergencyLoanTaken,
      ),
      monthOpeningCash: nextCash,
      monthTrainingSpent: 0,
      monthRecruitmentSpent: 0,
    );
  }

  /// FIX3 P1-4: [joinedApplicants] is no longer a parameter any outward
  /// caller controls — [PublicDemoMonthlyClose.closeMay] is now the only
  /// production caller, and it always passes the complete, authoritative
  /// `PublicDemoWorkflowState.joinedApplicants` for the workflow it was
  /// given, never a caller-chosen subset. This method's own contract
  /// (below) is unchanged: it still trusts nothing beyond each applicant's
  /// own [PublicDemoApplicant.hasJoined] fact.
  ///
  /// WORKFLOW-STATE-1AB FIX1 P1-4: [joinedApplicants] carries the
  /// authoritative applicant records themselves (the same ones
  /// [PublicDemoWorkflowState.joinAndKeepOnly] just joined), not a
  /// caller-supplied id list — [joinedApplicantIds] is derived here from
  /// each applicant's own [PublicDemoApplicant.hasJoined] fact, so a caller
  /// cannot make this projection diverge from actual join state by passing
  /// an id with no correspondingly-joined applicant behind it.
  ///
  /// FIX2 P1-4: [PublicDemoApplicant.hasJoined] itself is now backed by an
  /// unforgeable, identity-bound [PublicDemoJoinRecord] that only
  /// [PublicDemoApplicant.join] can mint — a caller can no longer fabricate
  /// a "joined" applicant by constructing one (or calling `copyWith`) with
  /// `employeeMorale`/`employeeCompanyTrust` set directly, so this method
  /// never has to trust a caller-provided applicant's join status on faith.
  /// Duplicate ids within a single [joinedApplicants] batch are also
  /// deduped before being appended, so passing the same joined applicant
  /// twice cannot duplicate their payroll membership.
  PublicDemoState advanceToJune({
    required int monthlyExpenses,
    required int acceptedHires,
    required int hiredWithOrders,
    Iterable<PublicDemoApplicant> joinedApplicants = const [],
  }) {
    if (month != 5 || isMonthCloseBlocked) return this;
    final hires = acceptedHires < 0 ? 0 : acceptedHires;
    final ordered = hiredWithOrders.clamp(0, hires);
    final nextCash = cash - monthlyExpenses;
    // WORKFLOW-STATE-1AB FIX2 P1-4: dedupe within this batch itself, not
    // just against the already-accumulated `joinedApplicantIds` — passing
    // the same genuinely-joined applicant twice in [joinedApplicants] must
    // not add their id to the payroll projection twice.
    final newlyJoinedIds = <String>{
      for (final applicant in joinedApplicants)
        if (applicant.hasJoined) applicant.id,
    };
    return _copyWith(
      month: 6,
      cash: nextCash,
      salesUsed: 0,
      engineerCount: engineerCount + hires,
      engineersAssigned: engineersAssigned + ordered,
      engineersWaiting: engineersWaiting + (hires - ordered),
      joinedApplicantIds: [
        ...joinedApplicantIds,
        ...newlyJoinedIds.where((id) => !joinedApplicantIds.contains(id)),
      ],
      financialStatus: PublicDemoFinancialStatus.afterClose(
        previous: financialStatus,
        isMarch: false,
        closingCash: nextCash,
        rescueUsed: emergencyLoanTaken,
      ),
      monthOpeningCash: nextCash,
      monthTrainingSpent: 0,
      monthRecruitmentSpent: 0,
    );
  }

  PublicDemoState advanceToJuly({
    required int monthlyExpenses,
    required int assignedInJuly,
  }) {
    if (month != 6 || isMonthCloseBlocked) return this;
    final assigned = assignedInJuly.clamp(0, engineerCount);
    final nextCash = cash - monthlyExpenses;
    return copyWith(
      month: 7,
      cash: nextCash,
      salesUsed: 0,
      engineersAssigned: assigned,
      engineersWaiting: engineerCount - assigned,
      financialStatus: PublicDemoFinancialStatus.afterClose(
        previous: financialStatus,
        isMarch: false,
        closingCash: nextCash,
        rescueUsed: emergencyLoanTaken,
      ),
      monthOpeningCash: nextCash,
      monthTrainingSpent: 0,
      monthRecruitmentSpent: 0,
    );
  }

  /// Closes July atomically: ordinary monthly expenses and the selected summer
  /// bonus either both settle, or neither state nor cash changes.
  PublicDemoSummerBonusPaymentResult advanceToAugust({
    required int monthlyExpenses,
    required Iterable<PublicDemoApplicant> applicants,
    int? assessedBonus,
  }) => PublicDemoSummerBonusPayment.closeJuly(
    state: this,
    monthlyExpenses: monthlyExpenses,
    applicants: applicants,
    assessedBonus: assessedBonus,
  );

  /// Closes any ordinary month from August (8) through February (14) into
  /// the next month.
  ///
  /// September onward introduces no month-specific rule the way July's
  /// bonus does, so this single method serves the rest of the fiscal year
  /// instead of a dedicated `advanceToSeptember`/`advanceToOctober`/...
  /// method per month (12MONTH-3). Only ordinary monthly expenses settle
  /// and sales slots reset; [engineersAssigned]/[engineersWaiting] carry
  /// forward unchanged because Public Demo 0.1 has no per-month
  /// assignment-renewal UI beyond June's.
  ///
  /// 賞与の査定（2026-12-21）: 12月（と2年目以降の7月）は、決めた賞与額
  /// [bonusAmount] を月次の支出と一緒に払う.
  PublicDemoState advanceToNextOrdinaryMonth({
    required int monthlyExpenses,
    int bonusAmount = 0,
  }) {
    // 製品版3モード: 年の変わり目の3月も、この締めで翌年の4月へ進む
    // （体験版は runEndMonth=15 なので今までどおり8〜14月だけ）.
    if (month < 8 || month >= runEndMonth || isMonthCloseBlocked) return this;
    final repayment = foundingLoanRepaymentDue;
    final emergencyInterest = emergencyLoanInterestDue;
    final emergencyRepayment = emergencyLoanRepaymentDue;
    final nextCash =
        cash -
        monthlyExpenses -
        bonusAmount -
        repayment -
        emergencyInterest -
        emergencyRepayment;
    return _copyWith(
      foundingLoanBalance: foundingLoanBalance - repayment,
      emergencyLoanBalance: emergencyLoanBalance - emergencyRepayment,
      month: month + 1,
      cash: nextCash,
      salesUsed: 0,
      financialStatus: PublicDemoFinancialStatus.afterClose(
        previous: financialStatus,
        isMarch: false,
        closingCash: nextCash,
        rescueUsed: emergencyLoanTaken,
      ),
      monthOpeningCash: nextCash,
      monthTrainingSpent: 0,
      monthRecruitmentSpent: 0,
    );
  }

  /// Closes March (internal month 15), the last month of the fiscal year.
  ///
  /// Ordinary monthly expenses still settle exactly as in
  /// [advanceToNextOrdinaryMonth], but the month does not advance to a 16th
  /// value. [fiscalYearCompleted] becomes true only when this close's
  /// resulting [financialStatus] is NOT terminal (FINANCE-FAILURE-1A+1B
  /// §12): a March close that ends in
  /// [PublicDemoFinancialStatus.bankruptcy] or
  /// [PublicDemoFinancialStatus.marchCashShortageFailure] is a real,
  /// committed close (cash/AR/expenses all settle) but is never annual
  /// success — [isCloseBlocked] (via [isFinanciallyTerminal]) then keeps
  /// every later call a no-op exactly the way completed success already
  /// did. Calling this again once already completed (by either outcome) is
  /// a no-op, matching every other idempotent close guard in this class.
  PublicDemoState completeFiscalYear({required int monthlyExpenses}) {
    if (month != runEndMonth || isMonthCloseBlocked) return this;
    final repayment = foundingLoanRepaymentDue;
    final emergencyInterest = emergencyLoanInterestDue;
    final emergencyRepayment = emergencyLoanRepaymentDue;
    final nextCash =
        cash -
        monthlyExpenses -
        repayment -
        emergencyInterest -
        emergencyRepayment;
    final nextStatus = PublicDemoFinancialStatus.afterClose(
      previous: financialStatus,
      isMarch: true,
      closingCash: nextCash,
      rescueUsed: emergencyLoanTaken,
    );
    return _copyWith(
      foundingLoanBalance: foundingLoanBalance - repayment,
      emergencyLoanBalance: emergencyLoanBalance - emergencyRepayment,
      cash: nextCash,
      salesUsed: 0,
      // 資金ショートの判断待ち（融資かゲームオーバーか）の間は、年度の完了を
      // 保留する. 融資を受けた時点で完了する（[takeEmergencyLoan]）.
      fiscalYearCompleted:
          !nextStatus.isTerminal &&
          nextStatus != PublicDemoFinancialStatus.cashShortage,
      financialStatus: nextStatus,
      monthOpeningCash: nextCash,
      monthTrainingSpent: 0,
      monthRecruitmentSpent: 0,
    );
  }

  /// 年度の終わり（3月の締め済み）から、次の年の4月へ進む（公開版でも2年目へ
  /// 続けられる）. 現金・社員・参画などはそのまま引き継ぐ。[playMode] は
  /// 続きの遊び方（年ごとの記録つき）. 締め済みでなければ何もしない.
  PublicDemoState continuedToNextYear({required PublicDemoPlayMode playMode}) {
    if (!fiscalYearCompleted || isFinanciallyTerminal) return this;
    return _copyWith(
      month: month + 1,
      salesUsed: 0,
      fiscalYearCompleted: false,
      monthOpeningCash: cash,
      monthTrainingSpent: 0,
      monthRecruitmentSpent: 0,
      playMode: playMode,
    );
  }

  /// Records applicants who genuinely joined this month into the
  /// authoritative headcount/roster projection (Issue #221 FIRST-FUN-YEAR:
  /// generalizes [advanceToJune]'s join-recording — previously the only
  /// place [engineerCount]/[joinedApplicantIds] ever updated — to every
  /// month-end close from June onward, so an applicant hired after May
  /// actually becomes a counted employee too).
  ///
  /// Like [advanceToJune], trusts nothing beyond each applicant's own
  /// [PublicDemoApplicant.hasJoined] fact: [joinedApplicants] must carry
  /// authoritative applicant records, never a caller-supplied id list.
  /// Anyone already present in [joinedApplicantIds] is skipped, so passing
  /// an already-recorded cohort again — a retried close, or the same
  /// applicant surviving into a later month's call — never double-counts
  /// headcount or duplicates payroll membership.
  ///
  /// [joinedWithOrders] mirrors [advanceToJune]'s own `hiredWithOrders`:
  /// the count, among these same newly joined applicants, who joined with
  /// an already-won pre-entry order (a genuine
  /// [PublicDemoApplicantStage.juneOrdered] pass — see
  /// [PublicDemoWorkflowState.appendPreEntryOrderAssignments]) and
  /// therefore start assigned rather than waiting, exactly like May's
  /// `juneOrdered` cohort — never a plain waiting engineer forced to redo
  /// Sales/Matching for an order they already won (Issue #221 PR #222
  /// review finding). Clamped to [0, newlyJoinedIds.length] so a
  /// caller-miscounted value can never push either bucket negative.
  PublicDemoState recordNewJoins(
    Iterable<PublicDemoApplicant> joinedApplicants, {
    int joinedWithOrders = 0,
  }) {
    final newlyJoinedIds = <String>{
      for (final applicant in joinedApplicants)
        if (applicant.hasJoined && !joinedApplicantIds.contains(applicant.id))
          applicant.id,
    };
    if (newlyJoinedIds.isEmpty) return this;
    final ordered = joinedWithOrders.clamp(0, newlyJoinedIds.length);
    return _copyWith(
      engineerCount: engineerCount + newlyJoinedIds.length,
      engineersAssigned: engineersAssigned + ordered,
      engineersWaiting: engineersWaiting + (newlyJoinedIds.length - ordered),
      joinedApplicantIds: [...joinedApplicantIds, ...newlyJoinedIds],
    );
  }

  /// Records an internal-training charge already computed and applied by
  /// [PublicDemoInternalTrainingTransaction] against [monthTrainingSpent]
  /// (FINANCE-UX-1). This does not itself move cash — the transaction's own
  /// `copyWith(cash: ...)` does that; this only remembers the actual amount
  /// for the closing month's cash-flow summary.
  PublicDemoState recordTrainingSpend(int amount) =>
      copyWith(monthTrainingSpent: monthTrainingSpent + amount);

  /// Records a recruitment-media charge already computed and applied by
  /// PublicDemoRecruitmentWorkflowTransaction, mirroring
  /// [recordTrainingSpend].
  PublicDemoState recordRecruitmentSpend(int amount) =>
      copyWith(monthRecruitmentSpent: monthRecruitmentSpent + amount);

  /// Attaches the cash-flow explanation [PublicDemoMonthlyClose] computed
  /// for the month it just closed. Historical record only — never mutates
  /// [cash] or any other field.
  PublicDemoState recordMonthlyCashFlow(PublicDemoMonthlyCashFlow flow) =>
      copyWith(latestMonthlyCashFlow: flow);

  PublicDemoEngineerRuntime? runtimeForOrNull(String engineerId) {
    for (final runtime in engineerRuntimes) {
      if (runtime.engineerId == engineerId) return runtime;
    }
    return null;
  }

  /// SES First Fun Quarter Mission Phase 3 (SkillSheet Editing): the ONLY
  /// production way to change what an engineer's SkillSheet shows a
  /// prospective client as their experience with their own
  /// [PublicDemoEngineerRuntime.primaryLanguage].
  ///
  /// Touches [LanguageSkill.displayedExperienceMonths] and nothing else —
  /// never [LanguageSkill.actualExperienceMonths]/`actualSkill`
  /// (ground-truth capability), never [PublicDemoEngineerRuntime
  /// .totalItExperienceMonths], never [PublicDemoEngineerRuntime.techSkills]
  /// (Fit/Matching's own inputs, see [PublicDemoEngineerProjectFit]'s own
  /// doc). [displayedMonths] is clamped to
  /// `[0, actualExperienceMonths + PublicDemoEngineerRuntime
  /// .maxDisplayedExperienceInflationMonths]` — the exact same inflation
  /// ceiling the main game's own SkillSheet editor already enforces — so
  /// this can never present a wilder fiction than the main game's existing
  /// mechanic allows, even though Public Demo does not (yet) attach any
  /// trust/risk penalty to it (Phase 3 scope: editing only, see this
  /// feature's own Result Report for why penalties are deliberately
  /// deferred).
  ///
  /// A no-op for an unknown [engineerId], or one whose runtime has no
  /// [LanguageSkill] entry at all for its own primary language (should not
  /// happen post-EG-1, but defensive rather than assumed, matching this
  /// file's own [runtimeFor] vs [runtimeForOrNull] split elsewhere).
  PublicDemoState updateDisplayedExperience({
    required String engineerId,
    required int displayedMonths,
  }) {
    final runtime = runtimeForOrNull(engineerId);
    final currentSkill = runtime?.languageSkills[runtime.primaryLanguage];
    if (runtime == null || currentSkill == null) return this;

    final ceiling =
        currentSkill.actualExperienceMonths +
        PublicDemoEngineerRuntime.maxDisplayedExperienceInflationMonths;
    final clamped = displayedMonths < 0
        ? 0
        : (displayedMonths > ceiling ? ceiling : displayedMonths);

    final updatedRuntime = runtime.copyWith(
      languageSkills: {
        ...runtime.languageSkills,
        runtime.primaryLanguage: currentSkill.copyWith(
          displayedExperienceMonths: clamped,
        ),
      },
    );
    return copyWith(
      engineerRuntimes: [
        for (final candidate in engineerRuntimes)
          if (candidate.engineerId == engineerId) updatedRuntime else candidate,
      ],
    );
  }

  PublicDemoEngineerRuntime runtimeFor(String engineerId) =>
      runtimeForOrNull(engineerId) ??
      (throw ArgumentError.value(engineerId, 'engineerId', 'Unknown runtime'));

  /// Closes growth for the current month exactly once, before its state is
  /// advanced. Assignment IDs and morale are supplied by the live Public Demo
  /// workflow because those transient workflow objects own that information.
  ///
  /// [industryByEngineerId] (CORE-GAMEPLAY Phase 7B) is the real [Industry]
  /// of the genuine Phase 6 project-bound assignment each currently-assigned
  /// engineer is on, when [PublicDemoAssignment.projectId] resolves to one —
  /// see [PublicDemoAggregate]'s own build of this map. Optional and
  /// defaults to empty so any caller that predates this field (including
  /// every existing focused Growth test) keeps its exact prior behavior:
  /// industry experience stays 0 unless a genuine project's industry is
  /// actually supplied. Only ever consulted for an engineer whose [source]
  /// this month is [PublicDemoGrowthSource.assignment] — a waiting/training
  /// engineer never gains industry experience regardless of what this map
  /// carries for their id.
  ///
  /// Also a no-op once [fiscalYearCompleted] is true (POST-12MONTH-1): the
  /// live UI always closes growth before completion is set, so this guard is
  /// defense in depth for any other caller, or a restored state whose
  /// [growthAppliedMonths] doesn't yet include month 15.
  PublicDemoState applyMonthlyGrowth({
    required Set<String> assignedEngineerIds,
    required Map<String, int> moraleByEngineerId,
    Map<String, Industry>? industryByEngineerId,
  }) {
    if (fiscalYearCompleted || growthAppliedMonths.contains(month)) {
      return this;
    }
    final results = <PublicDemoMonthlyGrowth>[];
    final effectiveIndustryByEngineerId = industryByEngineerId ?? const {};
    final runtimes = [
      for (final runtime in engineerRuntimes)
        () {
          final source = assignedEngineerIds.contains(runtime.engineerId)
              ? PublicDemoGrowthSource.assignment
              : trainingSelections[runtime.engineerId] ??
                    PublicDemoGrowthSource.waiting;
          final isAssigned = source == PublicDemoGrowthSource.assignment;
          final Industry? industry = isAssigned
              ? effectiveIndustryByEngineerId[runtime.engineerId]
              : null;
          final result = PublicDemoGrowthEngine.calculate(
            runtime,
            PublicDemoGrowthRequest(
              source: source,
              morale: moraleByEngineerId[runtime.engineerId] ?? 50,
              industry: industry,
            ),
          );
          results.add(
            PublicDemoMonthlyGrowth(
              engineerId: runtime.engineerId,
              source: source,
              primaryLanguage: runtime.primaryLanguage,
              capabilityBefore: result.capabilityChange.before,
              capabilityAfter: result.capabilityChange.after,
              actualExperienceMonthsDelta: result.actualExperienceMonthsDelta,
              industryExperienceMonthsDelta:
                  result.industryExperienceMonthsDelta,
            ),
          );
          if (source == PublicDemoGrowthSource.internalTraining) {
            return _withTrainingExperience(result.after);
          }
          return result.after;
        }(),
    ];
    return copyWith(
      engineerRuntimes: runtimes,
      latestGrowthResults: results,
      growthAppliedMonths: [...growthAppliedMonths, month],
      trainingSelections: const {},
    );
  }

  /// 序盤の選択肢を絞る（2026-12-16）: 社内研修は、対象の技術の経験を1年分
  /// 埋める（[PublicDemoClientBook.trainingExperienceMonths]）。対象は研修を
  /// 決めたときに帳簿へ残した技術（なければ得意な技術）.
  PublicDemoEngineerRuntime _withTrainingExperience(
    PublicDemoEngineerRuntime runtime,
  ) {
    const added = PublicDemoClientBook.trainingExperienceMonths;
    final name = management.clientBook.trainingLanguages[runtime.engineerId];
    final language =
        ProgrammingLanguage.values.where((l) => l.name == name).firstOrNull ??
        runtime.primaryLanguage;
    final skill = runtime.languageSkills[language];
    final updated = skill == null
        ? LanguageSkill(
            language: language,
            displayedExperienceMonths: added,
            actualExperienceMonths: added,
            actualSkill: (runtime.actualCapability * 0.6).round().clamp(0, 100),
          )
        : LanguageSkill(
            language: language,
            displayedExperienceMonths: skill.displayedExperienceMonths + added,
            actualExperienceMonths: skill.actualExperienceMonths + added,
            actualSkill: skill.actualSkill,
          );
    return runtime.copyWith(
      languageSkills: {...runtime.languageSkills, language: updated},
      confirmedLanguages: {...runtime.confirmedLanguages, language},
      totalItExperienceMonths: runtime.totalItExperienceMonths + added,
    );
  }

  /// Safe production copyWith (WORKFLOW-STATE-1AB FIX4 P1-4): deliberately
  /// has no `joinedApplicantIds` parameter — that field is a DERIVED
  /// PROJECTION (see its own doc comment above) and must never be settable
  /// to an arbitrary caller-chosen list directly. [_copyWith] (below) is the
  /// full-field internal version [advanceToJune] uses instead, the sole
  /// place that ever writes this field, always from its own derivation of
  /// genuinely-joined applicants.
  PublicDemoState copyWith({
    int? month,
    int? cash,
    int? engineerCount,
    int? adminCount,
    int? salesCapacity,
    int? salesUsed,
    int? engineersWaiting,
    int? engineersAssigned,
    List<PublicDemoEngineerRuntime>? engineerRuntimes,
    List<PublicDemoMonthlyGrowth>? latestGrowthResults,
    List<int>? growthAppliedMonths,
    Map<String, PublicDemoGrowthSource>? trainingSelections,
    PublicDemoSummerBonusPlan? summerBonusSelection,
    bool? summerBonusDecisionConfirmed,
    bool? summerBonusPaid,
    Object? summerBonusPaidMonth = _unset,
    Object? summerBonusPaidAmount = _unset,
    Object? recruitmentMediumUsedMonth = _unset,
    int? pendingRevenue,
    bool? fiscalYearCompleted,
    PublicDemoFinancialStatus? financialStatus,
    int? monthOpeningCash,
    int? monthTrainingSpent,
    int? monthRecruitmentSpent,
    PublicDemoMonthlyCashFlow? latestMonthlyCashFlow,
  }) => _copyWith(
    month: month,
    cash: cash,
    engineerCount: engineerCount,
    adminCount: adminCount,
    salesCapacity: salesCapacity,
    salesUsed: salesUsed,
    engineersWaiting: engineersWaiting,
    engineersAssigned: engineersAssigned,
    engineerRuntimes: engineerRuntimes,
    latestGrowthResults: latestGrowthResults,
    growthAppliedMonths: growthAppliedMonths,
    trainingSelections: trainingSelections,
    summerBonusSelection: summerBonusSelection,
    summerBonusDecisionConfirmed: summerBonusDecisionConfirmed,
    summerBonusPaid: summerBonusPaid,
    summerBonusPaidMonth: summerBonusPaidMonth,
    summerBonusPaidAmount: summerBonusPaidAmount,
    recruitmentMediumUsedMonth: recruitmentMediumUsedMonth,
    pendingRevenue: pendingRevenue,
    fiscalYearCompleted: fiscalYearCompleted,
    financialStatus: financialStatus,
    monthOpeningCash: monthOpeningCash,
    monthTrainingSpent: monthTrainingSpent,
    monthRecruitmentSpent: monthRecruitmentSpent,
    latestMonthlyCashFlow: latestMonthlyCashFlow,
    // runSeed has no parameter here deliberately: it is fixed for the whole
    // playthrough at [aprilStart] and every ordinary command goes through
    // this public copyWith, never [_copyWith] directly -- [_copyWith]'s own
    // `runSeed` parameter exists only for [fromJson] restoring a persisted
    // value, which always forwards `this.runSeed` below unchanged anyway.
  );

  PublicDemoState _copyWith({
    int? month,
    int? cash,
    int? engineerCount,
    int? adminCount,
    int? salesCapacity,
    int? salesUsed,
    int? engineersWaiting,
    int? engineersAssigned,
    List<String>? joinedApplicantIds,
    List<PublicDemoEngineerRuntime>? engineerRuntimes,
    List<PublicDemoMonthlyGrowth>? latestGrowthResults,
    List<int>? growthAppliedMonths,
    Map<String, PublicDemoGrowthSource>? trainingSelections,
    PublicDemoSummerBonusPlan? summerBonusSelection,
    bool? summerBonusDecisionConfirmed,
    bool? summerBonusPaid,
    Object? summerBonusPaidMonth = _unset,
    Object? summerBonusPaidAmount = _unset,
    Object? recruitmentMediumUsedMonth = _unset,
    int? pendingRevenue,
    bool? fiscalYearCompleted,
    PublicDemoFinancialStatus? financialStatus,
    int? monthOpeningCash,
    int? monthTrainingSpent,
    int? monthRecruitmentSpent,
    PublicDemoMonthlyCashFlow? latestMonthlyCashFlow,
    bool? foundingLoanTaken,
    int? foundingLoanBalance,
    bool? emergencyLoanTaken,
    int? emergencyLoanPrincipal,
    int? emergencyLoanBalance,
    PublicDemoManagementState? management,
    PublicDemoPlayMode? playMode,
  }) => PublicDemoState(
    month: month ?? this.month,
    cash: cash ?? this.cash,
    engineerCount: engineerCount ?? this.engineerCount,
    adminCount: adminCount ?? this.adminCount,
    salesCapacity: salesCapacity ?? this.salesCapacity,
    salesUsed: salesUsed ?? this.salesUsed,
    engineersWaiting: engineersWaiting ?? this.engineersWaiting,
    engineersAssigned: engineersAssigned ?? this.engineersAssigned,
    joinedApplicantIds: joinedApplicantIds ?? this.joinedApplicantIds,
    engineerRuntimes: engineerRuntimes ?? this.engineerRuntimes,
    latestGrowthResults: latestGrowthResults ?? this.latestGrowthResults,
    growthAppliedMonths: growthAppliedMonths ?? this.growthAppliedMonths,
    trainingSelections: trainingSelections ?? this.trainingSelections,
    summerBonusSelection: summerBonusSelection ?? this.summerBonusSelection,
    summerBonusDecisionConfirmed:
        summerBonusDecisionConfirmed ?? this.summerBonusDecisionConfirmed,
    summerBonusPaid: summerBonusPaid ?? this.summerBonusPaid,
    summerBonusPaidMonth: identical(summerBonusPaidMonth, _unset)
        ? this.summerBonusPaidMonth
        : summerBonusPaidMonth as int?,
    summerBonusPaidAmount: identical(summerBonusPaidAmount, _unset)
        ? this.summerBonusPaidAmount
        : summerBonusPaidAmount as int?,
    recruitmentMediumUsedMonth: identical(recruitmentMediumUsedMonth, _unset)
        ? this.recruitmentMediumUsedMonth
        : recruitmentMediumUsedMonth as int?,
    pendingRevenue: pendingRevenue ?? this.pendingRevenue,
    fiscalYearCompleted: fiscalYearCompleted ?? this.fiscalYearCompleted,
    financialStatus: financialStatus ?? this.financialStatus,
    monthOpeningCash: monthOpeningCash ?? this.monthOpeningCash,
    monthTrainingSpent: monthTrainingSpent ?? this.monthTrainingSpent,
    monthRecruitmentSpent: monthRecruitmentSpent ?? this.monthRecruitmentSpent,
    latestMonthlyCashFlow: latestMonthlyCashFlow ?? this.latestMonthlyCashFlow,
    foundingLoanTaken: foundingLoanTaken ?? this.foundingLoanTaken,
    foundingLoanBalance: foundingLoanBalance ?? this.foundingLoanBalance,
    emergencyLoanTaken: emergencyLoanTaken ?? this.emergencyLoanTaken,
    emergencyLoanPrincipal:
        emergencyLoanPrincipal ?? this.emergencyLoanPrincipal,
    emergencyLoanBalance: emergencyLoanBalance ?? this.emergencyLoanBalance,
    management: management ?? this.management,
    playMode: playMode ?? this.playMode,
    // Always this.runSeed, never a parameter: every ordinary transition
    // reaches [PublicDemoState] construction only through here, so this is
    // what actually guarantees runSeed survives unchanged across every
    // month/command -- see [runSeed]'s own doc.
    runSeed: runSeed,
  );
  static const Object _unset = Object();
  Map<String, dynamic> toJson() => {
    'month': month,
    'cash': cash,
    'engineerCount': engineerCount,
    'adminCount': adminCount,
    'salesCapacity': salesCapacity,
    'salesUsed': salesUsed,
    'engineersWaiting': engineersWaiting,
    'engineersAssigned': engineersAssigned,
    'joinedApplicantIds': joinedApplicantIds,
    'engineerRuntimes': engineerRuntimes
        .map((runtime) => runtime.toJson())
        .toList(),
    'latestGrowthResults': latestGrowthResults
        .map((result) => result.toJson())
        .toList(),
    'growthAppliedMonths': growthAppliedMonths,
    'trainingSelections': trainingSelections.map(
      (engineerId, source) => MapEntry(engineerId, source.name),
    ),
    'summerBonusSelection': summerBonusSelection.name,
    'summerBonusDecisionConfirmed': summerBonusDecisionConfirmed,
    'summerBonusPaid': summerBonusPaid,
    'summerBonusPaidMonth': summerBonusPaidMonth,
    'summerBonusPaidAmount': summerBonusPaidAmount,
    'recruitmentMediumUsedMonth': recruitmentMediumUsedMonth,
    'pendingRevenue': pendingRevenue,
    'fiscalYearCompleted': fiscalYearCompleted,
    'financialStatus': financialStatus.name,
    'monthOpeningCash': monthOpeningCash,
    'monthTrainingSpent': monthTrainingSpent,
    'monthRecruitmentSpent': monthRecruitmentSpent,
    'latestMonthlyCashFlow': latestMonthlyCashFlow?.toJson(),
    'runSeed': runSeed,
    // 再設計 第1段階: emitted only once the loan exists, so every save
    // without a loan (including every save written before this field)
    // round-trips byte-for-byte through the strict save codec.
    if (foundingLoanTaken) 'foundingLoanTaken': true,
    if (foundingLoanTaken) 'foundingLoanBalance': foundingLoanBalance,
    // 月末の資金ショート（2026-12-20）: 緊急融資を受けたときだけ書く（受けて
    // いないセーブは今までとバイト一致）.
    if (emergencyLoanTaken) 'emergencyLoanTaken': true,
    if (emergencyLoanTaken) 'emergencyLoanPrincipal': emergencyLoanPrincipal,
    if (emergencyLoanTaken) 'emergencyLoanBalance': emergencyLoanBalance,
    // 再設計 第2段階: emitted only once something stage 2 tracks happened,
    // so a save without it round-trips byte-for-byte.
    if (!management.isInitial) 'management': management.toJson(),
    // 製品版3モード: 体験版（古いセーブを含む）は書かない.
    if (playMode.isProduct) 'playMode': playMode.toJson(),
  };
  factory PublicDemoState.fromJson(Map<String, dynamic> json) =>
      _withConvertedLegacySalesCapacity(PublicDemoState._decodeJson(json));

  /// The fixed monthly sales slots every save carried before the Owner's
  /// 手番 decision (stage 1 and earlier: `salesCapacity` 4/月).
  static const int legacySalesCapacity = 4;

  /// Owner決定（手番の正本）: 手番 are 3 a month (+2 with a sales rep, no
  /// carry-over). A save still on the old fixed 4 is converted on load: the
  /// capacity becomes the current rule's value, and slots already used this
  /// month are kept but capped at it (a month that had used all 4 opens
  /// with none left, never with a negative balance).
  static PublicDemoState _withConvertedLegacySalesCapacity(
    PublicDemoState decoded,
  ) {
    if (decoded.salesCapacity != legacySalesCapacity) {
      // プレイ検証の指摘1: a save made after hiring the rep in April kept
      // 3 actions a month (April's close never added the rep's 2). Restore
      // the rule's value; used slots stay as they are.
      final expected = PublicDemoSalesRep.salesCapacityFor(
        decoded,
        month: decoded.month,
      );
      if (decoded.management.salesRepActiveIn(decoded.month) &&
          decoded.salesCapacity < expected) {
        return decoded.copyWith(salesCapacity: expected);
      }
      return decoded;
    }
    final capacity = PublicDemoSalesRep.salesCapacityFor(
      decoded,
      month: decoded.month,
    );
    if (capacity == legacySalesCapacity) return decoded;
    return decoded.copyWith(
      salesCapacity: capacity,
      salesUsed: decoded.salesUsed > capacity ? capacity : decoded.salesUsed,
    );
  }

  factory PublicDemoState._decodeJson(
    Map<String, dynamic> json,
  ) => PublicDemoState(
    month: json['month'] as int,
    cash: json['cash'] as int,
    engineerCount: json['engineerCount'] as int,
    adminCount: json['adminCount'] as int,
    salesCapacity: json['salesCapacity'] as int,
    salesUsed: json['salesUsed'] as int,
    engineersWaiting: json['engineersWaiting'] as int,
    engineersAssigned: json['engineersAssigned'] as int,
    joinedApplicantIds: (json['joinedApplicantIds'] as List? ?? const [])
        .cast<String>(),
    engineerRuntimes:
        (json['engineerRuntimes'] as List? ?? publicDemoInitialEngineerRuntimes)
            .map(
              (runtime) => runtime is PublicDemoEngineerRuntime
                  ? runtime
                  : PublicDemoEngineerRuntime.fromJson(
                      runtime as Map<String, dynamic>,
                    ),
            )
            .toList(),
    latestGrowthResults: (json['latestGrowthResults'] as List? ?? const [])
        .map(
          (result) =>
              PublicDemoMonthlyGrowth.fromJson(result as Map<String, dynamic>),
        )
        .toList(),
    growthAppliedMonths: (json['growthAppliedMonths'] as List? ?? const [])
        .cast<int>(),
    trainingSelections: _trainingSelectionsFromJson(json['trainingSelections']),
    summerBonusSelection: _summerBonusPlanFromJson(
      json['summerBonusSelection'],
    ),
    summerBonusDecisionConfirmed: json['summerBonusDecisionConfirmed'] is bool
        ? json['summerBonusDecisionConfirmed'] as bool
        : false,
    summerBonusPaid: json['summerBonusPaid'] is bool
        ? json['summerBonusPaid'] as bool
        : false,
    summerBonusPaidMonth: json['summerBonusPaidMonth'] is int
        ? json['summerBonusPaidMonth'] as int
        : null,
    summerBonusPaidAmount: json['summerBonusPaidAmount'] is int
        ? json['summerBonusPaidAmount'] as int
        : null,
    recruitmentMediumUsedMonth: json['recruitmentMediumUsedMonth'] is int
        ? json['recruitmentMediumUsedMonth'] as int
        : null,
    pendingRevenue: json['pendingRevenue'] is int
        ? json['pendingRevenue'] as int
        : 0,
    fiscalYearCompleted: json['fiscalYearCompleted'] is bool
        ? json['fiscalYearCompleted'] as bool
        : false,
    financialStatus: PublicDemoFinancialStatus.fromJson(
      json['financialStatus'],
    ),
    monthOpeningCash: json['monthOpeningCash'] is int
        ? json['monthOpeningCash'] as int
        : json['cash'] as int,
    monthTrainingSpent: json['monthTrainingSpent'] is int
        ? json['monthTrainingSpent'] as int
        : 0,
    monthRecruitmentSpent: json['monthRecruitmentSpent'] is int
        ? json['monthRecruitmentSpent'] as int
        : 0,
    latestMonthlyCashFlow: json['latestMonthlyCashFlow'] is Map
        ? PublicDemoMonthlyCashFlow.fromJson(
            (json['latestMonthlyCashFlow'] as Map).cast<String, dynamic>(),
          )
        : null,
    runSeed: json['runSeed'] is int
        ? json['runSeed'] as int
        : _legacyRunSeedFallback(json),
    foundingLoanTaken: json['foundingLoanTaken'] == true,
    foundingLoanBalance: json['foundingLoanBalance'] is int
        ? json['foundingLoanBalance'] as int
        : 0,
    emergencyLoanTaken: json['emergencyLoanTaken'] == true,
    emergencyLoanPrincipal: json['emergencyLoanPrincipal'] is int
        ? json['emergencyLoanPrincipal'] as int
        : 0,
    emergencyLoanBalance: json['emergencyLoanBalance'] is int
        ? json['emergencyLoanBalance'] as int
        : 0,
    management: json['management'] is Map
        ? PublicDemoManagementState.fromJson(
            (json['management'] as Map).cast<String, dynamic>(),
          )
        : PublicDemoManagementState.initial,
    playMode: PublicDemoPlayMode.fromJson(json['playMode']),
  );

  /// SEEDED-RNG-REUSE-1: a save persisted before [runSeed] existed carries
  /// no `runSeed` key (or, if hand-corrupted, a non-int one) at all. Rather
  /// than reject the whole save the way a genuinely inconsistent field
  /// would be, this derives a stable replacement from the save's own other
  /// fields via [stableHash] -- the same primitive `lib/game/engine/rng.dart`
  /// already uses for every other derived seed, never a new hash -- so the
  /// exact same legacy payload always resolves to the exact same runSeed on
  /// every future reload, even before this migrated value is first written
  /// back by a save. [PublicDemoSaveCodec] relies on this being a pure
  /// function of [json] to accept such a save without otherwise weakening
  /// its own strict round-trip check for every other field.
  static int _legacyRunSeedFallback(Map<String, dynamic> json) =>
      stableHash(jsonEncode(json));

  static PublicDemoSummerBonusPlan _summerBonusPlanFromJson(Object? raw) {
    if (raw is! String) return PublicDemoSummerBonusPlan.none;
    return PublicDemoSummerBonusPlan.values
            .where((plan) => plan.name == raw)
            .firstOrNull ??
        PublicDemoSummerBonusPlan.none;
  }

  static Map<String, PublicDemoGrowthSource> _trainingSelectionsFromJson(
    Object? raw,
  ) {
    if (raw is! Map) return const {};
    final selections = <String, PublicDemoGrowthSource>{};
    for (final entry in raw.entries) {
      if (entry.key is! String || entry.value is! String) continue;
      final source = PublicDemoGrowthSource.values
          .where((candidate) => candidate.name == entry.value)
          .firstOrNull;
      if (source != null && _isTrainingSource(source)) {
        selections[entry.key] = source;
      }
    }
    return selections;
  }
}

/// Result of [PublicDemoState.useSalesSlotForInterview]: the resulting
/// [state] always reflects whatever actually happened (unchanged when no
/// slot was consumed), and [proof] is non-null exactly when a slot really
/// was consumed on this call (WORKFLOW-STATE-1AB FIX3 P1-1).
class PublicDemoSalesSlotConsumptionResult {
  const PublicDemoSalesSlotConsumptionResult._({
    required this.state,
    required this.proof,
  });

  final PublicDemoState state;
  final PublicDemoSalesSlotConsumptionProof? proof;

  bool get consumed => proof != null;
}
