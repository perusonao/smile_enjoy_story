import 'public_demo_salary.dart';
import 'public_demo_stage4_rules.dart';

/// 再設計 第4段階: 会社の評判（0〜100、50始まり）.
///
/// 月末の締めで動く:
/// * 退職者1名につき [departurePenalty] 下がる.
/// * 満足度が [lowSatisfactionThreshold] 未満の社員1名につき
///   [lowSatisfactionPenalty] 下がる（[maxLowSatisfactionPenalty] まで）.
/// * 退職がなく、平均満足度が [goodAverageSatisfaction] 以上なら
///   [goodMonthBonus] 上がる.
/// * ランダムイベントの判断でも上下する ([PublicDemoRandomEvent]).
///
/// 効き方:
/// * 応募数: [fewerApplicantsBelow] 未満だと、有料求人の応募が1人減る.
/// * 希望給与: [salaryPremiumFor]（評判50で±0、10下がるごとに+1万円、
///   上限+3万円・下限−1万円）。その月の求人で来た応募者の希望給与に乗る.
/// * 退職の損失: 退職1名で評判が [departurePenalty] 下がり、次の採用者の
///   希望給与が1万円上がる。その6か月分の人件費
///   ([departureReputationCost]) を企業価値の退職損失に足す.
class PublicDemoReputation {
  const PublicDemoReputation._();

  static const int initial = 50;
  static const int minimum = 0;
  static const int maximum = 100;

  static const int departurePenalty = 10;
  static const int lowSatisfactionThreshold = 40;
  static const int lowSatisfactionPenalty = 2;
  static const int maxLowSatisfactionPenalty = 6;
  static const int goodAverageSatisfaction = 70;
  static const int goodMonthBonus = 2;

  static const int fewerApplicantsBelow = 40;
  static const int salaryStep = 10000;

  static bool get enabled => PublicDemoStage4Rules.reputationEnabled;

  static int clamp(int value) => value.clamp(minimum, maximum);

  /// Extra requested monthly salary of an applicant who comes while the
  /// reputation is [reputation].
  static int salaryPremiumFor(int reputation) {
    if (!enabled) return 0;
    final steps = ((initial - reputation) / 10).round().clamp(-1, 3);
    return steps * salaryStep;
  }

  /// 退職1名が評判を通じて増やす人件費（希望給与+1万円の6か月分）.
  static int get departureReputationCost =>
      enabled ? PublicDemoSalary.laborCostFor(salaryStep) * 6 : 0;

  /// This month's change at the close.
  static int monthlyDeltaFor({
    required int departures,
    required Iterable<int> satisfaction,
  }) {
    var delta = -departures * departurePenalty;
    var low = 0;
    var sum = 0;
    var count = 0;
    for (final value in satisfaction) {
      if (value < lowSatisfactionThreshold) low += lowSatisfactionPenalty;
      sum += value;
      count++;
    }
    delta -= low > maxLowSatisfactionPenalty ? maxLowSatisfactionPenalty : low;
    if (departures == 0 &&
        count > 0 &&
        sum / count >= goodAverageSatisfaction) {
      delta += goodMonthBonus;
    }
    return delta;
  }

  static String labelFor(int reputation) {
    if (reputation >= 65) return '良い';
    if (reputation >= 45) return 'ふつう';
    if (reputation >= 30) return '下がり気味';
    return '悪い';
  }
}
