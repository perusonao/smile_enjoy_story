import '../../domain/models/engineer.dart' show defaultEmployeeMorale;
import 'public_demo_annual_income.dart';
import 'public_demo_client_book.dart';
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

  /// 今出せる案件の単価帯（円/月）。入社した人を最初に出す案件は、取引先の
  /// 案件の種類（[PublicDemoOfferKind]）のうち、求める経験が [languageMonths]
  /// （その人の主な技術の経験月数）に届くもの。実際の案件と同じ帯から出す
  /// （2026-12-25: 経験だけで決めた固定の帯は、案件の単価と大きく違った）.
  /// 年齢・性別・学歴は使わない.
  static (int, int) rateBandOf(int languageMonths) {
    final kinds = reachableKinds(languageMonths);
    var low = kinds.first.minRate;
    var high = kinds.first.maxRate;
    for (final kind in kinds) {
      if (kind.minRate < low) low = kind.minRate;
      if (kind.maxRate > high) high = kind.maxRate;
    }
    return (low, high);
  }

  /// 最初の取引先で出せる案件（直契約・リード・新規開拓は除く）のうち、
  /// 求める経験が届くもの。1つも届かないときは、求める経験が一番短いもの.
  static List<PublicDemoOfferKind> reachableKinds(int languageMonths) {
    const base = [
      PublicDemoOfferKind.firstEasy,
      PublicDemoOfferKind.familiarExtra,
      PublicDemoOfferKind.firstStrict,
      PublicDemoOfferKind.prospectEasy,
    ];
    final reachable = [
      for (final kind in base)
        if (kind.requiredYears * 12 <= languageMonths) kind,
    ];
    if (reachable.isNotEmpty) return reachable;
    return [base.reduce((a, b) => a.requiredYears <= b.requiredYears ? a : b)];
  }

  /// 提示年収 [annual]（円）の見込み. [languageMonths] が null なら営業.
  static PublicDemoHiringOfferOutlook of({
    required int annual,
    required int requestedAnnual,
    required int requestedMonthlySalary,
    int? languageMonths,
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
    final band = languageMonths == null ? null : rateBandOf(languageMonths);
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
