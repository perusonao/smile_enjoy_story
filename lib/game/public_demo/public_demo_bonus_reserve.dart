/// 賞与の積立（表示用. Owner決定 2026-12-29）.
///
/// 賞与は払う月にまとめて現金が出るので、対象期間の月ごとに「積み立てている額」
/// を見せる。現金・会計の計算は変えない（積立は帳簿上の目安で、実際の支払いは
/// これまでどおり賞与の月の締め）. 額は全員が標準（1か月分）で、在籍期間で
/// 按分した見込み。査定を決めた月は、決めた総額.
class PublicDemoBonusReserve {
  const PublicDemoBonusReserve({
    required this.payMonth,
    required this.monthsToPayment,
    required this.expected,
    required this.monthly,
    required this.accrued,
    required this.decided,
    required this.cashAtMonthEnd,
    required this.cashAfterPayment,
    required this.payMonthExpenses,
  });

  /// 支払う月（内部の月番号）.
  final int payMonth;

  /// 今月から支払う月まで（0は今月払う）.
  final int monthsToPayment;

  /// 支払いで資金が足りなくなる・残り少なくなる警告は、支払いの2か月前から
  /// 出す。それより前は確定している入金がまだ少なく、必ず足りなく見える.
  static const int warningWindowMonths = 2;

  bool get _near => monthsToPayment <= warningWindowMonths;

  /// 支払いの見込み額.
  final int expected;

  /// 今月の積立額.
  final int monthly;

  /// 今月末までの積立累計.
  final int accrued;

  /// 査定を決めていて、[expected] が決定額.
  final bool decided;

  /// 今月末の現金の見込み.
  final int cashAtMonthEnd;

  /// 支払う月の締めのあとの現金の見込み（確定している入出金だけ）.
  final int cashAfterPayment;

  /// 支払う月の支出（賞与を除く）.
  final int payMonthExpenses;

  /// 今の現金では積立分を確保できていない.
  bool get isUnderFunded => accrued > 0 && cashAtMonthEnd < accrued;

  /// 支払うと資金が足りない.
  bool get isShortfall => _near && expected > 0 && cashAfterPayment < 0;

  /// 支払うと、残りが1か月分の支出を下回る.
  bool get isTight =>
      _near &&
      expected > 0 &&
      cashAfterPayment >= 0 &&
      cashAfterPayment < payMonthExpenses;

  bool get hasWarning => isUnderFunded || isShortfall || isTight;
}
