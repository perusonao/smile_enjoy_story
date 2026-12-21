/// Authoritative financial-health status for Public Demo 0.1
/// (FINANCE-FAILURE-1A+1B, approved Candidate B'.1 contract).
///
/// [PublicDemoState.financialStatus] is the single authoritative source for
/// this fact — no caller may infer financial health from cash sign,
/// [PublicDemoState.fiscalYearCompleted] alone, or any UI-local
/// recomputation. [bankruptcy] and [marchCashShortageFailure] are TERMINAL
/// (see [isTerminal]): once either is reached, every monthly-close command
/// on [PublicDemoAggregate] becomes a no-op
/// (`PublicDemoState.isCloseBlocked`), and every optional obligation-
/// creating action (recruitment media, offer acceptance, paid training, a
/// bonus above [PublicDemoSummerBonusPlan.none]) is rejected while either
/// terminal status or [cashShortage] holds
/// (`PublicDemoState.isFinanciallyRestricted`).
enum PublicDemoFinancialStatus {
  /// No open shortage and no terminal failure.
  normal,

  /// 資金ショート（Owner決定 2026-12-20）: 月末の締めで現金がマイナスに
  /// なった直後の、**判断待ち**. 締めは確定済みで（マイナスはそのまま）、
  /// 次の月へ進む前に「緊急融資を受ける／受けずにゲームオーバー」を必ず
  /// 選ぶ（[PublicDemoEmergencyLoan]）. 選ぶまで月の締めは進まない
  /// （[PublicDemoState.isMonthCloseBlocked]）. 融資を受けると [normal] に
  /// 戻り、受けないと [bankruptcy]（3月の最終締めでは
  /// [marchCashShortageFailure]）になる.
  ///
  /// 以前は「1回だけ猶予の月がある」状態だった（次の締めで回復か倒産）.
  /// 古いセーブにこの状態が残っていても、読み込み後に同じ判断が出る.
  cashShortage,

  /// Terminal: a monthly close that began already in [cashShortage] still
  /// ended with negative cash. The close itself still committed exactly
  /// once — bankruptcy is the *result* of that completed transaction, not a
  /// rollback of it.
  bankruptcy,

  /// Terminal: March (the fiscal year's last month) closed with negative
  /// cash while the company entered March in [normal] status. Distinct
  /// from [bankruptcy] (which requires entering March already in
  /// [cashShortage]) and from successful fiscal completion.
  marchCashShortageFailure;

  bool get isTerminal =>
      this == PublicDemoFinancialStatus.bankruptcy ||
      this == PublicDemoFinancialStatus.marchCashShortageFailure;

  /// Computes the financial status after one completed monthly close.
  /// [previous] is the status entering the close — every production call
  /// site is guarded so this is never [isTerminal] nor [cashShortage] (both
  /// block the close before this is ever reached). [isMarch] is kept for
  /// call-site compatibility: since 2026-12-20 a negative March close is
  /// also a [cashShortage] decision, like any other month. [closingCash] is
  /// the cash balance the close actually produced — the same value
  /// committed to [PublicDemoState.cash] and to that close's
  /// [PublicDemoMonthlyCashFlow.closingCash].
  ///
  /// 月末の資金ショート（Owner決定 2026-12-20）:
  /// * マイナスでなければ [normal].
  /// * マイナスで、まだ緊急融資を使っていなければ [cashShortage]（融資か
  ///   ゲームオーバーかの判断待ち）.
  /// * マイナスで、すでに緊急融資を使っていれば、その時点で [bankruptcy]
  ///   （[rescueUsed]. 猶予は無い）.
  static PublicDemoFinancialStatus afterClose({
    required PublicDemoFinancialStatus previous,
    required bool isMarch,
    required int closingCash,
    bool rescueUsed = false,
  }) {
    if (closingCash >= 0) return PublicDemoFinancialStatus.normal;
    if (previous == PublicDemoFinancialStatus.cashShortage || rescueUsed) {
      return PublicDemoFinancialStatus.bankruptcy;
    }
    return PublicDemoFinancialStatus.cashShortage;
  }

  static PublicDemoFinancialStatus fromJson(Object? raw) {
    if (raw is! String) return PublicDemoFinancialStatus.normal;
    return PublicDemoFinancialStatus.values
            .where((status) => status.name == raw)
            .firstOrNull ??
        PublicDemoFinancialStatus.normal;
  }
}
