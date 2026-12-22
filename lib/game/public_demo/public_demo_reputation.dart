import 'public_demo_privacy_cert.dart';
import 'public_demo_salary.dart';
import 'public_demo_stage4_rules.dart';
import 'public_demo_welfare.dart';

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
///
/// 5年・10年テストプレイ（2026-12-21）の改善案1:
/// * 回復手段（小幅）: 契約更新が通った月（[renewalGain]）・賞与の増額
///   （[PublicDemoBonus] の言い伝え）・福利厚生パッケージ（充実は
///   [fulfillingWelfareGainEveryMonths] か月に1回、手厚いは毎月
///   [generousWelfareGain]）・認証の取得（Pマーク [pmarkGain]、ISMS
///   [ismsGain]）。毎月の回復（認証の取得を除く）は [maxMonthlyRecovery] まで.
///   どれも費用か手間がかかるので、常に回復行動を取るのが最適にはならない.
/// * 下限: 評判が [effectFloor] 以下になっても、応募と希望給与への効きは
///   それ以上悪くならない。有料求人の応募は [guaranteedPaidApplicants] 人より
///   減らさない（評判0でも応募は止まらない）.
/// * 下がる理由は、月末の内訳（[PublicDemoReputationPart]）として出来事に残し、
///   評判のシートで読める.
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

  /// 回復手段（2026-12-21）.
  static const int renewalGain = 1;
  static const int fulfillingWelfareGainEveryMonths = 3;
  static const int generousWelfareGain = 1;
  static const int pmarkGain = 5;
  static const int ismsGain = 8;

  /// 毎月の回復（契約更新・福利厚生・賞与の増額）の上限. 認証の取得は別.
  static const int maxMonthlyRecovery = 3;

  /// 評判がこれ以下なら、応募・希望給与・営業の入社確率への効きは
  /// 「この値のとき」と同じ（0まで下がっても、それ以上は悪くならない）.
  static const int effectFloor = 20;

  /// 有料求人の応募は、評判によってこの人数より少なくならない.
  static const int guaranteedPaidApplicants = 1;

  static bool get enabled => PublicDemoStage4Rules.reputationEnabled;

  static int clamp(int value) => value.clamp(minimum, maximum);

  /// Extra requested monthly salary of an applicant who comes while the
  /// reputation is [reputation].
  static int salaryPremiumFor(int reputation) {
    if (!enabled) return 0;
    final effective = reputation < effectFloor ? effectFloor : reputation;
    final steps = ((initial - effective) / 10).round().clamp(-1, 3);
    return steps * salaryStep;
  }

  /// 評判で有料求人の応募が減るか（評判が [fewerApplicantsBelow] 未満）.
  static bool reducesApplicants(int reputation) =>
      enabled && reputation < fewerApplicantsBelow;

  /// 評判による減らしを済ませたあとの、有料求人の応募人数.
  /// [guaranteedPaidApplicants] より少なくはしない（評判0でも止まらない）.
  static int paidApplicantsAfter(int reputation, int count) {
    if (!reducesApplicants(reputation)) return count;
    final reduced = count - 1;
    return reduced < guaranteedPaidApplicants
        ? (count < guaranteedPaidApplicants ? count : guaranteedPaidApplicants)
        : reduced;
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

  /// 月末の内訳（下がる理由・回復の理由を1行ずつ）. 合計は [PublicDemoReputationBreakdown.total].
  ///
  /// [departures]・[satisfaction]は [monthlyDeltaFor] と同じ。[renewals] はその月に
  /// 更新が通った契約の数、[month] は締める月、[acquired] はその月の締めで
  /// 取得になった認証。[bonus]（賞与の査定）と [events]（月の出来事・トラブル）
  /// はほかで決まった増減.
  static PublicDemoReputationBreakdown breakdownFor({
    required int month,
    required int departures,
    required Iterable<int> satisfaction,
    required int renewals,
    required PublicDemoWelfarePackage welfare,
    required Iterable<PublicDemoCertKind> acquired,
    required int bonus,
    required int events,
  }) {
    final parts = <PublicDemoReputationPart>[];
    if (departures > 0) {
      parts.add(
        PublicDemoReputationPart(
          '退職$departures人',
          -departures * departurePenalty,
        ),
      );
    }
    final lowCount = satisfaction
        .where((v) => v < lowSatisfactionThreshold)
        .length;
    if (lowCount > 0) {
      final low = lowCount * lowSatisfactionPenalty;
      parts.add(
        PublicDemoReputationPart(
          '満足度の低い社員$lowCount人',
          -(low > maxLowSatisfactionPenalty ? maxLowSatisfactionPenalty : low),
        ),
      );
    }
    final list = satisfaction.toList();
    if (departures == 0 &&
        list.isNotEmpty &&
        list.reduce((a, b) => a + b) / list.length >= goodAverageSatisfaction) {
      parts.add(const PublicDemoReputationPart('社員の満足度が高い', goodMonthBonus));
    }
    // 回復手段（小幅・毎月の上限つき）.
    var recovery = 0;
    final recoveryParts = <PublicDemoReputationPart>[];
    if (renewals > 0) {
      recoveryParts.add(const PublicDemoReputationPart('契約更新', renewalGain));
    }
    final welfareGain = welfareGainIn(welfare, month);
    if (welfareGain > 0) {
      recoveryParts.add(
        PublicDemoReputationPart('福利厚生（${welfare.label}）', welfareGain),
      );
    }
    for (final part in recoveryParts) {
      if (recovery >= maxMonthlyRecovery) break;
      final room = maxMonthlyRecovery - recovery;
      final value = part.value > room ? room : part.value;
      recovery += value;
      parts.add(PublicDemoReputationPart(part.label, value));
    }
    if (bonus != 0) {
      parts.add(PublicDemoReputationPart(bonus > 0 ? '賞与の増額' : '賞与の査定', bonus));
    }
    for (final kind in acquired) {
      parts.add(
        PublicDemoReputationPart(
          '${kind.label}を取得',
          kind == PublicDemoCertKind.isms ? ismsGain : pmarkGain,
        ),
      );
    }
    if (events != 0) {
      parts.add(PublicDemoReputationPart('月の出来事', events));
    }
    return PublicDemoReputationBreakdown(parts);
  }

  /// 福利厚生による毎月の回復（手厚いは毎月、充実は数か月に1回、基本はなし）.
  static int welfareGainIn(PublicDemoWelfarePackage package, int month) =>
      switch (package) {
        PublicDemoWelfarePackage.basic => 0,
        PublicDemoWelfarePackage.fulfilling =>
          month % fulfillingWelfareGainEveryMonths == 0 ? 1 : 0,
        PublicDemoWelfarePackage.generous => generousWelfareGain,
      };

  /// 「+2」「−8」（増減の表示）.
  static String signedText(int value) =>
      '${value > 0 ? '+' : '−'}${value.abs()}';

  /// 評判の動きの1行（例: 「会社の評判 52→50（退職1人 −10／…）」）を、
  /// 前後の値と理由ごとの行に分ける。読めない形なら null.
  static PublicDemoReputationMove? parseMove(String text) {
    final match = RegExp(r'^会社の評判 (\d+)→(\d+)（(.*)）$').firstMatch(text);
    if (match == null) return null;
    return PublicDemoReputationMove(
      from: int.parse(match.group(1)!),
      to: int.parse(match.group(2)!),
      reasons: match.group(3)!.split('／'),
    );
  }

  static String labelFor(int reputation) {
    if (reputation >= 65) return '良い';
    if (reputation >= 45) return 'ふつう';
    if (reputation >= 30) return '下がり気味';
    return '悪い';
  }
}

/// 評判の増減の1行（理由と増減）.
class PublicDemoReputationPart {
  const PublicDemoReputationPart(this.label, this.value);

  final String label;
  final int value;

  String get text => '$label ${value > 0 ? '+' : '−'}${value.abs()}';
}

/// 月末の評判の内訳.
class PublicDemoReputationBreakdown {
  PublicDemoReputationBreakdown(List<PublicDemoReputationPart> parts)
    : parts = List.unmodifiable(parts);

  final List<PublicDemoReputationPart> parts;

  int get total => parts.fold(0, (sum, part) => sum + part.value);

  /// 「退職1人 −10／契約更新 +1」のように並べる.
  String get reasonText => parts.map((part) => part.text).join('／');
}

/// 評判が1回動いた記録（前後の値と、理由ごとの増減）.
class PublicDemoReputationMove {
  const PublicDemoReputationMove({
    required this.from,
    required this.to,
    required this.reasons,
  });

  final int from;
  final int to;

  /// 「退職1人 −10」のような理由ごとの増減.
  final List<String> reasons;

  int get delta => to - from;

  /// 1行（月次レポート用）: 「評判 52→50：退職1人 −10／満足度の低い社員1人 −2」.
  String get oneLine => '評判 $from→$to：${reasons.join('／')}';
}
