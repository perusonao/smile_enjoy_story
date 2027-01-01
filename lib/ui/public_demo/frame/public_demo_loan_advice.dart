import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_month_label.dart';

/// 融資の助言. 文を固定せず、今の決定のまま（新しい採用なし）年度末まで見通した
/// 資金で出し分ける。以前は「採用しないなら借りなくても回ります」と固定で、
/// 実際には8月に現金が足りなくなる盤面でも同じことを言っていた.
class PublicDemoLoanAdvice {
  const PublicDemoLoanAdvice._();

  /// 年度の最後の締め（3月）.
  static const int _lastMonth = 15;

  static int? _shortageMonth(PublicDemoAggregate aggregate) {
    final ahead = _lastMonth - aggregate.state.month + 1;
    if (ahead <= 0) return null;
    return aggregate.cashForecast(monthsAhead: ahead).firstShortageMonth;
  }

  /// 5月の創業融資: ひよりの意見と、「借りる」の結果・借りない場合の一言.
  static ({String hiyori, String borrowOutcome, String ifNotBorrowed}) founding(
    PublicDemoAggregate aggregate,
  ) {
    final without = _shortageMonth(aggregate);
    if (without == null) {
      return (
        hiyori: '今の人数のままなら、借りなくても年度末まで回ります。返済は年度末に250万円残ります。',
        borrowOutcome: '手元が厚くなり、採用する余裕ができる',
        ifNotBorrowed: '採用を増やすと、途中で資金が尽きることがある',
      );
    }
    final short = publicDemoMonthLabel(without);
    final withLoan = _shortageMonth(aggregate.takeFoundingLoan());
    if (withLoan == null) {
      return (
        hiyori: '今の人数でも、$shortに現金が足りなくなる見込みです。借りれば年度末まで回ります。',
        borrowOutcome: '今の人数なら年度末まで資金が足りる',
        ifNotBorrowed: '$shortに現金が足りなくなる見込み',
      );
    }
    final later = publicDemoMonthLabel(withLoan);
    return (
      hiyori: '今のままだと$shortに現金が足りません。借りても$laterまで。参画を増やすことも必要です。',
      borrowOutcome: '足りなくなる月が$shortから$laterに延びる',
      ifNotBorrowed: '$shortに現金が足りなくなる見込み',
    );
  }

  /// 銀行の追加融資の案内（ひより）.
  static String extraLoanHiyori(PublicDemoAggregate aggregate) {
    final short = _shortageMonth(aggregate);
    return short == null
        ? '借りなくても年度末まで回る見込みです。返済が続くので、見送れます。'
        : '今のままだと${publicDemoMonthLabel(short)}に現金が足りなくなる見込みです。借りておくと安心です。';
  }
}
