import '../../domain/models/engineer.dart' show defaultEmployeeMorale;
import 'public_demo_annual_income.dart';
import 'public_demo_numbers.dart';
import 'public_demo_salary.dart';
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

  /// 狙える単価の幅（円/月）. 営業の応募者と、出せる案件がないときは null.
  final int? rateLow;
  final int? rateHigh;

  /// 入社時の満足度の見込み（0〜100）.
  final int joiningSatisfaction;

  /// 昇給要求・退職の予兆の出やすさの一言.
  final String retentionLine;

  /// 希望年収に対する提示年収の割合（%）.
  final int percent;

  /// 参画時の粗利目安（円/月）: 単価の幅 − 月あたりの人件費. 単価がなければ null.
  /// 単価と人件費をそれぞれ万円に丸めてから引く（ほかの画面の粗利と同じ）.
  int? get grossLow => _gross(rateLow);
  int? get grossHigh => _gross(rateHigh);

  int? _gross(int? rate) =>
      rate == null ? null : PublicDemoNumbers.grossYen(rate, monthlyLaborCost);

  /// 参画後の画面（社員カード・稼ぐ力）に出る月の粗利（円）: 単価 − 月給×1.15.
  /// 上の目安は賞与込みの年収を12で割って引くので、こちらより小さい.
  int? get billedGrossLow => _billedGross(rateLow);
  int? get billedGrossHigh => _billedGross(rateHigh);

  int? _billedGross(int? rate) => rate == null
      ? null
      : PublicDemoNumbers.grossYen(
          rate,
          PublicDemoSalary.laborCostFor(monthly),
        );

  /// 希望の8割未満か（ひよりが止める一言を出す）.
  bool get rude => percent < PublicDemoAnnualIncome.rudeBelowPercent;

  static const String hiyoriLine = '「さすがに失礼です。希望の8割を切る額ですよ…」';

  String get satisfactionLabel => joiningSatisfaction >= 70
      ? '高め'
      : joiningSatisfaction >= 55
      ? 'ふつう'
      : '低め';

  /// 提示年収 [annual]（円）の見込み. [rateRange] は入社前提案で狙える単価の幅
  /// （[PublicDemoAggregate.preEntryRateRangeFor]）. 営業と、出せる案件がない
  /// ときは null.
  static PublicDemoHiringOfferOutlook of({
    required int annual,
    required int requestedAnnual,
    required int requestedMonthlySalary,
    (int, int)? rateRange,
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
    return PublicDemoHiringOfferOutlook(
      annual: annual,
      monthly: monthly,
      bonusEach: PublicDemoAnnualIncome.bonusEachFor(
        annual: annual,
        monthly: monthly,
      ),
      monthlyLaborCost: PublicDemoAnnualIncome.monthlyLaborCostFor(annual),
      rateLow: rateRange?.$1,
      rateHigh: rateRange?.$2,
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
