/// 再設計 第1段階（2026-12-15 Owner決定 2）: 創業融資.
///
/// In May (internal month 5) the player may take a one-time founding loan
/// of ¥3,000,000, interest-free. It is repaid ¥100,000 per month at every
/// month-end close from November (internal month 11) through March, so
/// five repayments fall inside the first fiscal year and ¥2,500,000 is
/// still owed at year end — which the year-end enterprise value deducts
/// from net cash ([PublicDemoEnterpriseValue]).
class PublicDemoFoundingLoan {
  const PublicDemoFoundingLoan._();

  static const int principal = 3000000;

  /// The only month the loan can be taken (May).
  static const int offerMonth = 5;

  /// First month whose close repays (November).
  static const int firstRepaymentMonth = 11;

  static const int monthlyRepayment = 100000;

  /// Repayment due at the close of [month] with [balance] still owed.
  static int repaymentFor({required int month, required int balance}) {
    if (balance <= 0 || month < firstRepaymentMonth) return 0;
    return balance < monthlyRepayment ? balance : monthlyRepayment;
  }
}
