import 'public_demo_month_label.dart';

/// 契約期間の言い方（どの画面も同じ数え方にする）.
///
/// 残りの月数は「今月を含めて」数える。以前は参画中のボードが今月を含み、
/// 育成の「契約更新」は含まなかったので、同じ契約が画面によって1か月違った.
class PublicDemoContractPeriod {
  const PublicDemoContractPeriod._();

  /// [month] を含めた、[endMonth] の末までの残り月数（最小1）.
  static int remainingMonths(int month, int endMonth) {
    final left = endMonth - month + 1;
    return left < 1 ? 1 : left;
  }

  /// 「9月末まで」.
  static String endLabel(int endMonth) =>
      '${publicDemoMonthLabel(endMonth)}末まで';

  /// 「あと3か月（9月末まで）」。今月で終わるなら「今月末まで」.
  static String remainingLabel(int month, int endMonth) {
    final left = remainingMonths(month, endMonth);
    return left <= 1 ? '今月末まで' : 'あと$leftか月（${endLabel(endMonth)}）';
  }
}
