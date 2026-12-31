import '../../../game/public_demo/public_demo_enterprise_value.dart';

/// 企業価値の内訳の文（2026-12-23 Duet定期テストプレイ）.
///
/// 企業価値は [PublicDemoEnterpriseValue.evaluate] の1か所で決まり、
/// [PublicDemoEnterpriseValueBreakdown.value] はこの内訳の足し引きそのもの.
/// どの画面も、この文で「何が足され、何が引かれたか」を同じ順で出す。
/// 称号（[PublicDemoEnterpriseValueBreakdown.title]）も同じ値で決まる.
class PublicDemoValueBreakdownText {
  const PublicDemoValueBreakdownText._();

  /// 純資金の内訳: 現金・売掛金・借入残（引く）・敷金.
  /// 例: 「現金 400万円+売掛金 250万円−借入残 300万円」.
  static String netCashDetail(
    PublicDemoEnterpriseValueBreakdown v,
    String Function(int yen) fmt,
  ) => [
    '現金 ${fmt(v.cash)}',
    if (v.pendingRevenue != 0) '+売掛金 ${fmt(v.pendingRevenue)}',
    if (v.loanBalance != 0) '−借入残 ${fmt(v.loanBalance)}',
    if (v.officeDeposit != 0) '+敷金 ${fmt(v.officeDeposit)}',
  ].join();

  /// 稼ぐ力の月額の内訳: 参画決定の人がいれば、今月の分と分けて出す.
  static String monthlyDetail(
    PublicDemoEnterpriseValueBreakdown v,
    String Function(int yen) fmt,
  ) => v.monthlyPendingGross == 0
      ? '月${fmt(v.monthlyEarningPower)}'
      : '月（今月${fmt(v.monthlyEarningPower)}+参画決定'
            '${fmt(v.monthlyPendingGross)}）';

  /// 企業価値の内訳（1文）: 純資金（内訳）+稼ぐ力（月額×6）−実績の浅い分
  /// −定着の割引−待機−固定費−賞与の積立−退職−資金ショート歴.
  /// 0の項目は出さない（純資金・稼ぐ力・待機は常に出す）.
  static String line(
    PublicDemoEnterpriseValueBreakdown v,
    String Function(int yen) fmt,
  ) =>
      '純資金 ${fmt(v.netCash)}（${netCashDetail(v, fmt)}）'
      ' + 稼ぐ力 ${fmt(v.earningPower)}（${monthlyDetail(v, fmt)}×6）'
      '${v.unprovenDiscount != 0 ? ' − 実績の浅い分 ${fmt(v.unprovenDiscount)}' : ''}'
      '${v.retentionDiscount != 0 ? ' − 定着の割引 ${fmt(v.retentionDiscount)}' : ''}'
      '${v.partnerShortfall != 0 ? ' − BP契約の残り分 ${fmt(v.partnerShortfall)}' : ''}'
      '${v.inHouseValue != 0 ? ' + 自社開発 ${fmt(v.inHouseValue)}' : ''}'
      ' − 待機 ${fmt(v.waitingCost)}'
      '${v.fixedCost != 0 ? ' − 固定費 ${fmt(v.fixedCost)}' : ''}'
      '${v.bonusReserve != 0 ? ' − 賞与の積立 ${fmt(v.bonusReserve)}' : ''}'
      '${v.departureLoss != 0 ? ' − 退職 ${fmt(v.departureLoss)}' : ''}'
      '${v.creditPenalty != 0 ? ' − 資金ショート歴 ${fmt(v.creditPenalty)}' : ''}';
}
