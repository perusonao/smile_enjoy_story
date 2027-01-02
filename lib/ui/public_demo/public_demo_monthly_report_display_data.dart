import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_numbers.dart';
import '../../game/public_demo/public_demo_money_outlook.dart';
import '../../game/public_demo/public_demo_monthly_report_snapshot.dart';
import '../../game/public_demo/public_demo_recruitment.dart';
import 'frame/public_demo_frame_display.dart' show publicDemoManYen;

/// SES ISSUE-232 Phase B: a pure, read-only presentation projection of one
/// [PublicDemoMonthlyReportSnapshot] (Phase A's authority), built once
/// [PublicDemoMonthlyReportSnapshot.isReady] is confirmed by the caller —
/// see [PublicDemoMonthlyReportDialog]'s own doc for the call site that
/// gates this.
///
/// Every field here is either read verbatim from
/// [PublicDemoMonthlyReportSnapshot.cashFlow] (itself
/// [PublicDemoState.latestMonthlyCashFlow] verbatim, per Phase A) or is a
/// plain, already-existing derived getter on that same class
/// ([PublicDemoMonthlyCashFlow.netCashMovement],
/// [PublicDemoMonthlyCashFlow.totalOutflow],
/// [PublicDemoMonthlyCashFlow.netIncome]) — nothing here recomputes
/// Finance/Payroll/Recruitment/Assignment facts, and nothing here invents a
/// new economic threshold. [assignedCount]/[waitingCount] are plain list
/// lengths of [PublicDemoMonthlyReportSnapshot.assignedEngineers]/
/// [PublicDemoMonthlyReportSnapshot.waitingEngineers].
/// [nextMonthJoinNames] is a display-only join between
/// [PublicDemoMonthlyReportSnapshot.confirmedNextMonthJoinApplicantIds] and
/// the same already-authoritative applicant records the snapshot itself
/// read those ids from ([applicants], the caller's own
/// `workflow.applicants` on the same post-close aggregate) — no new
/// judgment, purely a name lookup for already-decided ids.
///
/// Deliberately excludes every field Issue #232's Fresh Audit/Phase B scope
/// names as unsafe: no in-month application/interview/order count, no
/// "今月の新規参画人数", no month-over-month participation delta. See this
/// class's own Phase B Result Report for the full excluded-field list.
class PublicDemoMonthlyReportDisplayData {
  const PublicDemoMonthlyReportDisplayData({
    required this.closedMonth,
    required this.openingCash,
    required this.closingCash,
    required this.cashDelta,
    required this.revenue,
    required this.cashReceived,
    required this.receivables,
    required this.totalExpenses,
    required this.salaryPaid,
    required this.fixedCostsPaid,
    required this.bonusPaid,
    required this.trainingCost,
    required this.recruitmentCost,
    required this.netIncome,
    required this.assignedCount,
    required this.waitingCount,
    required this.nextMonthJoinNames,
    required this.isFiscalYearCompleted,
    required this.isFinanciallyTerminal,
    required this.nextActionHeadline,
    this.money,
    this.incomeShares = const [],
    this.runEndMonth = 15,
    this.yearEndSummary,
    this.renewalLines = const [],
    this.rateChangeLines = const [],
    this.reputationLines = const [],
    this.lostApplicantLines = const [],
    this.clientAlertLines = const [],
    this.proposableWaitingCount,
    this.waitingLabor = 0,
    this.salesDifference = const [],
    this.previousRevenue = 0,
  });

  /// 先月との売上の差の内訳（誰が・なぜ・いくら）と、先月の売上（円）.
  final List<PublicDemoSalesDifferenceLine> salesDifference;
  final int previousRevenue;

  /// 「売上の差：先月より−4万円（佐藤 精算−2万・鈴木 参画終了−60万）」。
  /// 理由がない月は null.
  String? get salesDifferenceLine {
    if (salesDifference.isEmpty) return null;
    final diff = PublicDemoNumbers.diffYen(revenue, previousRevenue);
    String amountOf(int yen) {
      final man = (yen.abs() / 10000).toStringAsFixed(1);
      final text = man.endsWith('.0') ? man.substring(0, man.length - 2) : man;
      return '${yen < 0 ? '−' : '+'}$text万';
    }

    const limit = 3;
    final parts = [
      for (final line in salesDifference.take(limit))
        '${line.name} ${line.reason.label}${amountOf(line.amount)}',
      if (salesDifference.length > limit) 'ほか${salesDifference.length - limit}件',
    ];
    final head = diff == 0
        ? '売上は先月と同じ'
        : '売上は先月より${publicDemoManYen(diff, signed: true)}';
    return '$head（${parts.join('・')}）';
  }

  /// 締めた月に実際に出た「待機の人の人件費」（円）. 0なら、その月の赤字の
  /// 理由に待機を挙げない（2026-12-31 朝テストプレイ）.
  final int waitingLabor;

  /// 応募者が他社に決まった月の通知（2026-12-22 再テストプレイ）:
  /// 「◯◯さんは他社に決まりました」を1人1行. 流れた人がいない月は空.
  final List<String> lostApplicantLines;

  /// 取引先の倒産: この月の兆し（支払いの遅れ・噂）と倒産の知らせ.
  final List<String> clientAlertLines;

  /// 評判が動いた月の内訳（2026-12-22）: 「評判 52→50：退職1人 −10／…」.
  /// 評判が動かなかった月は空.
  final List<String> reputationLines;

  /// 単価が動いた人の通知（誰・前後の単価・増減・理由）.
  final List<String> rateChangeLines;

  /// 2026-12-20: 今月が期限だった契約更新の成否（「木村 大輔（案件）: 同条件で
  /// 更新」）。期限の契約がなければ空.
  final List<String> renewalLines;

  /// 製品版3モード: 遊び方の最後の月（体験版は3月＝15）.
  final int runEndMonth;

  /// 製品版3モード: 年度末の結果1行（体験版と年度末でない月は null）.
  final String? yearEndSummary;

  /// お金の見込み統一（2026-12-17）: 見込み／実績／差 and the reason line of
  /// the month just closed ([PublicDemoMoneyCommands.latestMoneyResult]),
  /// or null where the caller has none (hand-built fixtures).
  final PublicDemoMoneyResult? money;

  /// 入金の内訳（誰の分か）. 締めたあとの記録には名前が残らないので、締める
  /// 直前の見込み（[PublicDemoMoneyOutlook.incomeThisMonthShares]）を画面が渡す.
  final List<PublicDemoMoneyShare> incomeShares;

  /// 黒字／赤字 follows the cash: 黒字 when the business's own cash grew
  /// (or stayed) this month — [cashDelta] without borrowed money, which the
  /// report shows on its own line. The old sign of [netIncome] (売上 −
  /// 支出) could say 黒字 while the cash fell, because the 売上 arrives a
  /// month later.
  int get operatingCashChange => money?.actual.operatingChange ?? cashDelta;

  bool get isSurplus => operatingCashChange >= 0;

  /// Borrowed money that came in this month (positive), shown beside the
  /// month-end cash.
  int get borrowedThisMonth => money?.actual.borrowed ?? 0;

  /// The cash that came in this month (last month's 売上).
  int get receivedThisMonth => money?.actual.received ?? cashReceived;

  /// The cash that went out this month at the close and during it.
  int get paidOutThisMonth => money?.actual.shownPaidOut ?? totalExpenses;

  /// 画面に出す現金の増減: 月初と月末の現金をそれぞれ万円に丸めた差.
  int get shownCashDelta => PublicDemoNumbers.diffYen(closingCash, openingCash);

  /// 入金・出金と現金の増減の、丸めによる食い違い（万円）.
  int get roundingResidualMan => money?.actual.roundingResidualMan ?? 0;

  /// The internal month number (4-15) this report describes — always the
  /// same value the caller passed as
  /// [PublicDemoMonthlyReportSnapshot.requestedMonth].
  final int closedMonth;

  final int openingCash;
  final int closingCash;

  /// [closingCash] - [openingCash] — [PublicDemoMonthlyCashFlow
  /// .netCashMovement] verbatim.
  final int cashDelta;

  final int revenue;
  final int cashReceived;
  final int receivables;

  /// [PublicDemoMonthlyCashFlow.totalOutflow] verbatim — the sum of every
  /// field below it.
  final int totalExpenses;
  final int salaryPaid;
  final int fixedCostsPaid;
  final int bonusPaid;
  final int trainingCost;
  final int recruitmentCost;

  /// [PublicDemoMonthlyCashFlow.netIncome] verbatim (`revenue -
  /// totalOutflow`) — an accounting-style result, deliberately distinct
  /// from [cashDelta] (see that getter's own doc for why the two figures
  /// legitimately diverge).
  final int netIncome;

  /// [PublicDemoMonthlyReportSnapshot.assignedEngineers]'s length.
  final int assignedCount;

  /// [PublicDemoMonthlyReportSnapshot.waitingEngineers]'s length.
  final int waitingCount;

  /// 待機の人のうち、今月提案できる案件がある人数（null は待機の全員）.
  final int? proposableWaitingCount;

  /// 「案件に入れましょう」と言える人数.
  int get placeableCount => proposableWaitingCount ?? waitingCount;

  /// Names of applicants in
  /// [PublicDemoMonthlyReportSnapshot.confirmedNextMonthJoinApplicantIds],
  /// in that set's iteration order. Never a new pipeline judgment — see
  /// this class's own doc.
  final List<String> nextMonthJoinNames;

  /// Codex Broad Review P2 (PR #237): [PublicDemoState.fiscalYearCompleted]
  /// verbatim, read from the same already-committed aggregate the snapshot
  /// itself was built from — the existing authority
  /// [PublicDemoYearEndResultCard]'s own gate already uses, reused here
  /// verbatim (no new judgment). True only when this close genuinely
  /// completed the fiscal year in success; always false for an ordinary
  /// month, and false for a March close that instead produced
  /// [isFinanciallyTerminal].
  final bool isFiscalYearCompleted;

  /// Codex Broad Review P2 (PR #237): [PublicDemoState.isFinanciallyTerminal]
  /// verbatim — the same existing authority `_bankruptcyTerminalCard`'s own
  /// gate already uses. True for bankruptcy or a March cash-shortage
  /// failure; mutually exclusive with [isFiscalYearCompleted] by
  /// construction ([PublicDemoState.completeFiscalYear]'s own doc).
  final bool isFinanciallyTerminal;

  /// SES ISSUE-250: the single next-month decision to consider, or `null`
  /// when none is currently eligible. This is never a new judgment — the
  /// caller reads it verbatim from its own already-existing
  /// `_recommendedActionSlot` getter (`HomeRecommendedActionAvailable
  /// .candidate.action.headline`), the exact same HOME-RUNTIME-2C authority
  /// that already decides HOME's own recommended-action slot and already
  /// gates on `PublicDemoState.isCloseBlocked` (bankruptcy, a March
  /// cash-shortage failure, or fiscal-year completion) before ever
  /// producing a candidate — so a terminal/year-end close reaches this
  /// report with `null` here for exactly the same reason HOME's own slot is
  /// suppressed then, never a fabricated "no action" sentence. This class
  /// never invokes the action (no button is rendered for it here) — it only
  /// displays the same headline text HOME would show for the same
  /// candidate, so nothing here can mutate any aggregate/state/workflow.
  final String? nextActionHeadline;

  /// Builds this projection from [snapshot] (which must already be
  /// [PublicDemoMonthlyReportSnapshot.isReady] — callers gate on that
  /// before ever constructing this class, exactly like
  /// [PublicDemoYearEndDisplayData] is only ever built once
  /// `fiscalYearCompleted` is confirmed), [applicants] — the same
  /// aggregate's own `workflow.applicants`, used only to resolve
  /// [nextMonthJoinNames] — and [isFiscalYearCompleted]/
  /// [isFinanciallyTerminal], read by the caller from that same
  /// already-committed aggregate's `state` (Codex Broad Review P2, PR
  /// #237): neither is derivable from the snapshot alone, and both are
  /// already-existing authority, never recomputed here.
  factory PublicDemoMonthlyReportDisplayData.fromSnapshot(
    PublicDemoMonthlyReportSnapshot snapshot, {
    required List<PublicDemoApplicant> applicants,
    required bool isFiscalYearCompleted,
    required bool isFinanciallyTerminal,
    required String? nextActionHeadline,
    PublicDemoMoneyResult? money,
    List<PublicDemoMoneyShare> incomeShares = const [],
    int runEndMonth = 15,
    String? yearEndSummary,
    List<String> renewalLines = const [],
    List<String> rateChangeLines = const [],
    List<String> reputationLines = const [],
    List<String> lostApplicantLines = const [],
    List<String> clientAlertLines = const [],
    int? proposableWaitingCount,
    int waitingLabor = 0,
    List<PublicDemoSalesDifferenceLine> salesDifference = const [],
    int previousRevenue = 0,
  }) {
    final flow = snapshot.cashFlow!;
    final nameById = {
      for (final applicant in applicants) applicant.id: applicant.name,
    };
    return PublicDemoMonthlyReportDisplayData(
      closedMonth: snapshot.requestedMonth,
      openingCash: flow.openingCash,
      closingCash: flow.closingCash,
      cashDelta: flow.netCashMovement,
      revenue: flow.revenue,
      cashReceived: flow.cashReceived,
      receivables: flow.receivables,
      totalExpenses: flow.totalOutflow,
      salaryPaid: flow.salaryPaid,
      fixedCostsPaid: flow.fixedCostsPaid,
      bonusPaid: flow.bonusPaid,
      trainingCost: flow.trainingCost,
      recruitmentCost: flow.recruitmentCost,
      netIncome: flow.netIncome,
      assignedCount: snapshot.assignedEngineers.length,
      waitingCount: snapshot.waitingEngineers.length,
      proposableWaitingCount: proposableWaitingCount,
      waitingLabor: waitingLabor,
      salesDifference: salesDifference,
      previousRevenue: previousRevenue,
      nextMonthJoinNames: [
        for (final id in snapshot.confirmedNextMonthJoinApplicantIds)
          nameById[id] ?? id,
      ],
      isFiscalYearCompleted: isFiscalYearCompleted,
      isFinanciallyTerminal: isFinanciallyTerminal,
      nextActionHeadline: nextActionHeadline,
      money: money,
      incomeShares: incomeShares,
      runEndMonth: runEndMonth,
      yearEndSummary: yearEndSummary,
      renewalLines: renewalLines,
      rateChangeLines: rateChangeLines,
      reputationLines: reputationLines,
      lostApplicantLines: lostApplicantLines,
      clientAlertLines: clientAlertLines,
    );
  }
}

/// A short, fact-based comment attributed to ひより, for the Monthly
/// Management Report — the exact same design precedent as
/// [publicDemoYearEndHiyoriSummary] (SES YEAR-END-PHASE-1): every sentence
/// restates a field already on [data], AI-generated text is never used, and
/// nothing here decides what the dialog shows — this only chooses which
/// already-true sentence fits. Branches only on the safe authorities Issue
/// #232's Phase B scope names: [PublicDemoMonthlyReportDisplayData
/// .cashDelta] (`< 0` / `> 0` / `== 0`, mirroring [PublicDemoState
/// .netCashMovement]'s own sign, not a new threshold),
/// [PublicDemoMonthlyReportDisplayData.waitingCount] `> 0`, and
/// [PublicDemoMonthlyReportDisplayData.assignedCount] `> 0` — plus, since
/// Codex Broad Review P2 (PR #237), [PublicDemoMonthlyReportDisplayData
/// .isFinanciallyTerminal]/[PublicDemoMonthlyReportDisplayData
/// .isFiscalYearCompleted], both already-existing authority (never a new
/// threshold) — plus, since SES ISSUE-250,
/// [PublicDemoMonthlyReportDisplayData.netIncome]'s sign (黒字/赤字) and
/// [PublicDemoMonthlyReportDisplayData.nextMonthJoinNames] (already resolved
/// by the presenter). Never comments on an in-month delta (application/
/// interview/order count, or "参画人数が増えた") — no such history is
/// available (Phase A §6.2/§7.2), so no such claim is made.
///
/// Codex Broad Review P2 (PR #237): once this close made the game terminal
/// (bankruptcy/March cash-shortage failure) or genuinely completed the
/// fiscal year, [PublicDemoState.isCloseBlocked] is true and there is no
/// next month to act in — `_bankruptcyTerminalCard`/`PublicDemoYearEndResultCard`
/// take over immediately after this dialog is dismissed (§7 of this Issue's
/// own Fresh Audit). Recommending "営業タブから案件参画を進めましょう" here
/// would send the player toward a Sales tab whose own next-action slot is
/// itself already suppressed for the same [isCloseBlocked] reason
/// (`HomeRecommendedActionSuppressed`) — so this branch is checked first
/// and replaces that recommendation with a backward-looking, terminal-
/// appropriate line instead. The cash-movement sentence above is left
/// exactly as-is in every case (still a true fact about the month that just
/// closed); only this second sentence's content changes.
/// SES ISSUE-250: two sentences were added to the original ISSUE-232 Phase B
/// branches below (cash delta / terminal-or-roster), both still restating an
/// already-computed fact on [data] rather than any new judgment —
/// [PublicDemoMonthlyReportDisplayData.netIncome]'s own sign (黒字/赤字,
/// already a plain derived getter on [PublicDemoMonthlyCashFlow] per Phase
/// A) and [PublicDemoMonthlyReportDisplayData.nextMonthJoinNames] (already
/// resolved by the presenter, unchanged). Both stay short (one clause each)
/// and both are skipped, not fabricated, when they would have nothing true
/// to say: `netIncome == 0` adds no sentence, and the next-month-join
/// sentence never appears once the game is terminal/year-end complete (the
/// same reason [PublicDemoMonthlyReportDisplayData.nextActionHeadline] is
/// `null` there — "次月" no longer exists).
String publicDemoMonthlyReportHiyoriComment(
  PublicDemoMonthlyReportDisplayData data,
) {
  final sentences = <String>[];

  // SES ISSUE-250: the generic advice clauses this sentence used to carry
  // ("支出とのバランスに注意しましょう。"/"良いペースです。") were dropped in
  // favor of the more concrete 黒字/赤字 sentence directly below — both a
  // One-Screen density saving and less repetitive copy, and no existing
  // assertion (`test/ui/public_demo/public_demo_monthly_report_display_data_test.dart`
  // group 3) named that exact wording.
  if (data.cashDelta < 0) {
    sentences.add('今月は資金が${publicDemoManYen(-data.shownCashDelta)}減りました。');
  } else if (data.cashDelta > 0) {
    sentences.add('今月は資金が${publicDemoManYen(data.shownCashDelta)}増えました。');
  } else {
    sentences.add('今月は資金の増減がありませんでした。');
  }

  // お金の見込み統一: 黒字／赤字 follows the cash
  // ([PublicDemoMonthlyReportDisplayData.operatingCashChange]), never the
  // 売上 − 支出 of [netIncome].
  final operating = data.operatingCashChange;
  final lead = data.borrowedThisMonth > 0 ? '借入れを除くと' : '今月は';
  if (operating > 0) {
    sentences.add('$lead黒字でした。');
  } else if (operating < 0) {
    sentences.add('$lead赤字でした。');
  }

  if (data.isFinanciallyTerminal) {
    sentences.add('今月の結果を振り返り、次の経営に活かしましょう。');
  } else if (data.isFiscalYearCompleted) {
    sentences.add('1年間の経営結果を確認しましょう。');
  } else if (data.waitingCount > 0) {
    sentences.add(
      data.placeableCount > 0
          ? '待機中の社員が${data.waitingCount}名います。営業タブから案件参画を進めましょう。'
          : '待機中の社員が${data.waitingCount}名います。今月は提案できる案件がありません。',
    );
  } else if (data.assignedCount > 0) {
    sentences.add('現在、待機中の社員はいません。');
  }

  if (!data.isFinanciallyTerminal &&
      !data.isFiscalYearCompleted &&
      data.nextMonthJoinNames.isNotEmpty) {
    final names = data.nextMonthJoinNames.map((name) => '$nameさん').join('・');
    sentences.add('来月は$namesが入社予定です。');
  }

  return sentences.join('');
}

/// Owner実プレイ指摘: 月末の経営結果に出す、ひよりの一言（1行・万円単位）.
String publicDemoMonthlyReportHiyoriLine(
  PublicDemoMonthlyReportDisplayData data,
) {
  if (data.isFinanciallyTerminal) return '今月の結果を振り返りましょう。';
  if (data.isFiscalYearCompleted) return '1年間の経営結果を確認しましょう。';
  if (data.clientAlertLines.isNotEmpty) {
    return '取引先の知らせがあります。ほかの営業先と、今後の資金を確認しましょう。';
  }
  // 応募者が他社に決まった月は、求人の判断を促す（2026-12-22 再テストプレイ）.
  if (data.lostApplicantLines.isNotEmpty) {
    return '応募者が他社に決まりました。人手が要るなら、求人を出して補充するか決めましょう。';
  }
  final waiting = data.placeableCount;
  // 赤字の主因は金額の大きい順に決める。その月の出費（移転・賞与など）、
  // 待機の人件費（費用が出た月だけ）、毎月の収支の不足を同じ並びで比べる
  // （2027-01-01 朝テストプレイ: 小さい出費が大きい不足より先に出ていた）.
  final money = data.operatingCashChange < 0 ? data.money?.actual : null;
  if (money != null) {
    final factors = _lossFactors(money, waitingLabor: data.waitingLabor);
    // 毎月の収支の不足だけの月は、下の「入金の時間差／支出超過」の一言.
    if (factors.any((f) => !_shortfallLabels.contains(f.$1))) {
      // 毎月の収支が黒字の月は、その月だけの出費が原因。待機の人件費は毎月の
      // 支出の中で賄えているので、出費に並べない（2027-01-02 朝テストプレイ:
      // 「待機の人件費の出費で、毎月の収支は黒字」と矛盾した）.
      final surplus = money.received >= _regularCost(money);
      final oneOff = [
        for (final f in factors)
          if (!surplus || f.$1 != _waitingLaborLabel) f,
      ];
      final listed = [
        for (final f in oneOff.take(2)) '${f.$1}${publicDemoManYen(f.$2)}',
      ].join('・');
      final advice = data.waitingLabor > 0 && waiting > 0
          ? '待機の$waiting人を案件に入れましょう。'
          : '';
      if (surplus && oneOff.isNotEmpty) {
        return '赤字です。原因は大きい順に$listedの出費で、毎月の収支は黒字です。$advice';
      }
      if (!surplus) return '赤字です。大きい原因は順に$listed。$advice';
    }
  }
  // 待機の人に出せる案件がない月は、案件に入れようと言わない（2026-12-26）.
  // 赤字の月は、待機の費用が出ていなければ待機を理由にしない.
  if (waiting == 0 && data.waitingCount > 0 && data.operatingCashChange >= 0) {
    final lead = data.operatingCashChange > 0 ? '黒字です。' : '';
    return '$lead待機の${data.waitingCount}人に出せる案件がありません。';
  }
  // お金の見込み統一: 黒字／赤字 follows the cash ([operatingCashChange]).
  if (data.operatingCashChange < 0) {
    if (money == null) return '赤字です。支出を見直しましょう。';
    // 今月の請求（来月入金）が毎月の支出に届いていれば、入金の時間差.
    return money.billed >= _regularCost(money)
        ? '赤字です。今月の売上が入るのは来月です。入金を待ちましょう。'
        : '赤字です。人件費など毎月の支出が売上を上回っています。';
  }
  if (data.operatingCashChange > 0) {
    return waiting > 0 ? '黒字です。待機の$waiting人も案件に入れましょう。' : '黒字です。この調子でいきましょう。';
  }
  return waiting > 0 ? '待機の$waiting人を案件に入れましょう。' : '現金の増減はありませんでした。';
}

/// その月だけの出費（毎月は出ないもの）. 返済・利息・協力会社・福利厚生・
/// 自社開発・受託は毎月の収支に入れる.
const List<PublicDemoMoneyItemKind> _oneOffKinds = [
  PublicDemoMoneyItemKind.bonus,
  PublicDemoMoneyItemKind.training,
  PublicDemoMoneyItemKind.recruitment,
  PublicDemoMoneyItemKind.event,
  PublicDemoMoneyItemKind.office,
  PublicDemoMoneyItemKind.returnDay,
  PublicDemoMoneyItemKind.referral,
  PublicDemoMoneyItemKind.retirement,
  PublicDemoMoneyItemKind.certification,
];

/// 毎月の支出（借りたお金は含めない）: 出金全体から、その月だけの出費と
/// 退職の費用を除いたもの.
int _regularCost(PublicDemoMoneyMonth money) =>
    money.paidOut -
    money.departureLabor -
    _oneOffKinds.fold(0, (sum, kind) => sum + money.amountOf(kind));

/// 毎月の収支の不足の呼び方: 今月の請求（来月入金）が毎月の支出に届いて
/// いれば入金の時間差、届かなければ支出超過.
const String _timingGapLabel = '入金の時間差';
const String _overspendLabel = '毎月の支出超過';
const String _waitingLaborLabel = '待機の人件費';
const List<String> _shortfallLabels = [_timingGapLabel, _overspendLabel];

/// 赤字の要因（名前と円）を金額の大きい順に. その月だけの出費と退職、費用が
/// 出た場合の待機の人件費、毎月の収支の不足（待機の人件費の分は除く）.
/// 金額のないものは入れない.
List<(String, int)> _lossFactors(
  PublicDemoMoneyMonth money, {
  required int waitingLabor,
}) {
  final factors = <(String, int)>[
    for (final kind in _oneOffKinds) (kind.label, money.amountOf(kind)),
    ('退職', money.departureLabor),
    (_waitingLaborLabel, waitingLabor),
    (
      money.billed >= _regularCost(money) ? _timingGapLabel : _overspendLabel,
      _regularCost(money) - waitingLabor - money.received,
    ),
  ].where((f) => f.$2 > 0).toList();
  // 同じ金額なら上の並び順（List.sort は安定でないので順番を使う）.
  final order = {for (var i = 0; i < factors.length; i++) factors[i].$1: i};
  factors.sort((a, b) {
    final byAmount = b.$2.compareTo(a.$2);
    return byAmount != 0 ? byAmount : order[a.$1]!.compareTo(order[b.$1]!);
  });
  return factors;
}
