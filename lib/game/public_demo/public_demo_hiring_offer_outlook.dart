import '../../domain/models/engineer.dart' show defaultEmployeeMorale;
import 'public_demo_annual_income.dart';
import 'public_demo_salary_offer.dart';

/// 採用の提示画面で、スライダーを動かすたびに見せる見込み（Owner決定
/// 2026-12-21）: 月給と賞与の内訳・参画時の粗利目安・入社時の満足度の見込み・
/// ひよりの一言.
///
/// 純粋な計算。成功率そのものは [PublicDemoHiringOfferView] が持つ.
class PublicDemoHiringOfferOutlook {
  const PublicDemoHiringOfferOutlook({
    required this.annual,
    required this.monthly,
    required this.bonusEach,
    required this.monthlyLaborCost,
    required this.rateLow,
    required this.rateHigh,
    required this.joiningSatisfaction,
    required this.retentionLine,
    required this.percent,
  });

  final int annual;
  final int monthly;
  final int bonusEach;

  /// 年収÷12×1.15 ＝ 月あたりの人件費の目安（円）.
  final int monthlyLaborCost;

  /// 想定単価帯（円/月）. 営業の応募者は null（単価を持たない）.
  final int? rateLow;
  final int? rateHigh;

  /// 入社時の満足度の見込み（0〜100）.
  final int joiningSatisfaction;

  /// 昇給要求・退職の予兆の出やすさの一言.
  final String retentionLine;

  /// 希望年収に対する提示年収の割合（%）.
  final int percent;

  /// 参画時の粗利目安（円/月）: 想定単価帯 − 月あたりの人件費. 営業は null.
  int? get grossLow => rateLow == null ? null : rateLow! - monthlyLaborCost;
  int? get grossHigh => rateHigh == null ? null : rateHigh! - monthlyLaborCost;

  /// 希望の8割未満か（ひよりが止める一言を出す）.
  bool get rude => percent < PublicDemoAnnualIncome.rudeBelowPercent;

  static const String hiyoriLine = '「さすがに失礼です。希望の8割を切る額ですよ…」';

  String get satisfactionLabel => joiningSatisfaction >= 70
      ? '高め'
      : joiningSatisfaction >= 55
      ? 'ふつう'
      : '低め';

  /// 経験から見た想定単価帯（円/月）。年齢・性別・学歴は使わない.
  static (int, int) rateBandOf(int experienceMonths) {
    if (experienceMonths < 12) return (400000, 500000);
    if (experienceMonths < 36) return (500000, 650000);
    if (experienceMonths < 72) return (600000, 750000);
    if (experienceMonths < 120) return (700000, 850000);
    return (800000, 950000);
  }

  /// 提示年収 [annual]（円）の見込み. [experienceMonths] が null なら営業.
  static PublicDemoHiringOfferOutlook of({
    required int annual,
    required int requestedAnnual,
    required int requestedMonthlySalary,
    int? experienceMonths,
  }) {
    final monthly = PublicDemoAnnualIncome.monthlyFor(
      annual: annual,
      requestedAnnual: requestedAnnual,
      requestedMonthlySalary: requestedMonthlySalary,
    );
    final percent = PublicDemoAnnualIncome.percentOf(
      annual,
      requestedAnnual,
    ).round();
    final satisfaction =
        (defaultEmployeeMorale +
                PublicDemoSalaryOfferEvaluator.moraleDeltaOf(
                  annual,
                  requestedAnnual,
                ))
            .clamp(0, 100);
    final band = experienceMonths == null ? null : rateBandOf(experienceMonths);
    return PublicDemoHiringOfferOutlook(
      annual: annual,
      monthly: monthly,
      bonusEach: PublicDemoAnnualIncome.bonusEachFor(
        annual: annual,
        monthly: monthly,
      ),
      monthlyLaborCost: PublicDemoAnnualIncome.monthlyLaborCostFor(annual),
      rateLow: band?.$1,
      rateHigh: band?.$2,
      joiningSatisfaction: satisfaction,
      retentionLine: percent < PublicDemoAnnualIncome.rudeBelowPercent
          ? '昇給要求も退職の予兆も出やすい'
          : percent < 95
          ? '昇給要求が出やすい'
          : percent < 110
          ? '定着は並み'
          : '定着しやすく、昇給要求も出にくい',
      percent: percent,
    );
  }
}
