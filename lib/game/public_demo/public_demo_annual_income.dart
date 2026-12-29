import 'public_demo_exact_man.dart';
import 'public_demo_salary.dart';

/// 入社時の給与を「年収（賞与込み）」で決めるための計算（Owner決定 2026-12-21）.
///
/// 採用の提示は、希望年収の7割〜13割を10万円刻みのスライダーで選ぶ。月給は
/// 年収から逆算し、賞与は会社として固定（年[bonusPayments]回・各[bonusMonthsEach]
/// か月分＝年収は月給の[totalMonths]か月分）にする。例: 年収420万円＝月給30万円
/// ＋賞与年2回・各30万円.
///
/// セーブには従来どおり月給（[PublicDemoApplicant.acceptedMonthlySalary]）だけを
/// 残す。賞与の内訳は月給から決まるので、保存しない.
///
/// 賞与の実際の支払い（7月の夏の賞与の判断）は従来の仕組みのまま。ここで決める
/// 賞与は「入社時に約束する年収の内訳」の表示用で、粗利目安は年収÷12×1.15を
/// 月あたりの人件費として見せる（実際の月次の人件費は従来どおり月給×1.15）.
class PublicDemoAnnualIncome {
  const PublicDemoAnnualIncome._();

  /// 賞与は年2回.
  static const int bonusPayments = 2;

  /// 賞与は1回あたり月給の1か月分.
  static const int bonusMonthsEach = 1;

  /// 年収＝月給×14（12か月＋賞与2か月）.
  static const int totalMonths = 12 + bonusPayments * bonusMonthsEach;

  /// スライダーの刻み（円）.
  static const int stepYen = 100000;

  /// 希望年収に対する下限・上限（%）.
  static const int minPercent = 70;
  static const int maxPercent = 130;

  /// 希望の8割（%）未満では、ひよりが止める一言を出す（止めはしない）.
  static const int rudeBelowPercent = 80;

  /// 希望月給から求める希望年収.
  static int requestedAnnualOf(int requestedMonthlySalary) =>
      requestedMonthlySalary * totalMonths;

  /// 希望額の表示（どの画面も同じ単位・同じ順）: 「年収420万円（月給30万円）」.
  /// 見出し（「希望」「希望年収」）は画面側で付ける.
  static String requestedAmount(int requestedMonthlySalary) =>
      '${man(requestedAnnualOf(requestedMonthlySalary))}'
      '（月給${publicDemoExactManYen(requestedMonthlySalary)}）';

  /// 「希望年収420万円（月給30万円）」.
  static String requestedLabel(int requestedMonthlySalary) =>
      '希望年収${requestedAmount(requestedMonthlySalary)}';

  /// スライダーで選べる提示年収（昇順）。希望年収そのものは必ず含む.
  static List<int> choices(int requestedAnnual) {
    final low = _ceilToStep(requestedAnnual * minPercent ~/ 100);
    final high = requestedAnnual * maxPercent ~/ 100;
    final values = <int>{requestedAnnual};
    for (var v = low; v <= high; v += stepYen) {
      values.add(v);
    }
    return values.toList()..sort();
  }

  static int _ceilToStep(int yen) => (yen + stepYen - 1) ~/ stepYen * stepYen;

  /// 年収 [annual] の月給. 希望年収ちょうどなら希望月給のまま、それ以外は
  /// 年収÷[totalMonths]を千円単位に丸める.
  static int monthlyFor({
    required int annual,
    required int requestedAnnual,
    required int requestedMonthlySalary,
  }) {
    if (annual == requestedAnnual) return requestedMonthlySalary;
    final raw = annual / totalMonths;
    return (raw / 1000).round() * 1000;
  }

  /// 賞与の1回分. 年収から月給12か月分を引いた残りを[bonusPayments]回で割る.
  static int bonusEachFor({required int annual, required int monthly}) =>
      (annual - monthly * 12) ~/ bonusPayments;

  /// 年収÷12×1.15 ＝ 月あたりの人件費の目安.
  static int monthlyLaborCostFor(int annual) =>
      annual *
      PublicDemoSalary.employerCostPercent ~/
      (12 * 100);

  /// 希望年収に対する提示年収の割合（%）. 100が希望どおり.
  static double percentOf(int annual, int requestedAnnual) =>
      annual * 100 / requestedAnnual;

  /// 前職年収（円）。応募者に決まった値がなければ、希望年収と応募者の
  /// キーから「希望は前職の1.03〜1.15倍」になるように自然な値を決める
  /// （既存セーブの応募者もこれで表示できる）.
  static int previousFor({
    required int requestedMonthlySalary,
    required String key,
  }) {
    final hope = requestedAnnualOf(requestedMonthlySalary);
    var hash = 17;
    for (final unit in key.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    final ratioPercent = 103 + hash % 13; // 103〜115
    return (hope * 100 / ratioPercent / stepYen).round() * stepYen;
  }

  /// 「420万円」.
  static String man(int yen) => '${_trim(yen / 10000)}万円';

  /// 月給の表示（「29.3万円」）. 千円単位まで.
  static String monthlyMan(int yen) => '${_trim(yen / 10000)}万円';

  static String _trim(double value) {
    final rounded = (value * 10).round() / 10;
    return rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toStringAsFixed(1);
  }

  /// 「年収420万円＝月給30万円＋賞与年2回・各30万円」.
  static String breakdownLine({
    required int annual,
    required int monthly,
  }) =>
      '年収${man(annual)}＝月給${monthlyMan(monthly)}'
      '+賞与年$bonusPayments回・各${monthlyMan(bonusEachFor(annual: annual, monthly: monthly))}';
}
