import '../../domain/models/sales_profile.dart' show Industry;
import 'public_demo_engineer_runtime.dart';
import 'public_demo_price_tier.dart';

/// 案件の募集ポジションと、技術者の格（Owner決定 2026-12-20）.
///
/// 下から PG（プログラマ）→ SE → SL（サブリーダー）→ TL（チームリーダー）→
/// PL（プロジェクトリーダー）→ PM（プロジェクトマネージャー）. 案件の
/// ポジションは単価帯の主軸で、単価（円/月）だけで決まる（二重の帯にしない）.
/// 技術者の格は Lv・経験年数・参画実績から決まり、保存はしない（毎回、今の
/// 状態から求める。古いセーブでもそのまま出る）.
enum PublicDemoPosition {
  pg('PG', 'プログラマ', 450000, 600000),
  se('SE', 'システムエンジニア', 600000, 750000),
  sl('SL', 'サブリーダー', 700000, 850000),
  tl('TL', 'チームリーダー', 800000, 900000),
  pl('PL', 'プロジェクトリーダー', 900000, 1000000),
  pm('PM', 'プロジェクトマネージャー', 1000000, 1100000);

  const PublicDemoPosition(
    this.short,
    this.fullName,
    this.minRate,
    this.maxRate,
  );

  /// 「SE」.
  final String short;

  /// 「システムエンジニア」.
  final String fullName;

  /// 単価の目安（円/月）.
  final int minRate;
  final int maxRate;

  /// 低い順の番号（PG=0 … PM=5）.
  int get rank => index;

  /// 「60〜75万円」.
  String get bandLabel => '${minRate ~/ 10000}〜${maxRate ~/ 10000}万円';

  /// 単価 [rate] の案件のポジション（60／70／80／90／100万円で切る）.
  static PublicDemoPosition forRate(int rate) {
    if (rate >= 1000000) return pm;
    if (rate >= 900000) return pl;
    if (rate >= 800000) return tl;
    if (rate >= 700000) return sl;
    if (rate >= 600000) return se;
    return pg;
  }

  /// 「SE／単価70万円」（案件カード・提案・面談・オファー比較の短い表示）.
  static String lineFor(int rate) =>
      '${forRate(rate).short}／単価${(rate / 10000).round()}万円';

  /// 技術者の格を、単価帯の最低ラインにそろえた単価（格が上の案件に通れば
  /// この単価帯が付く）.
  int get typicalRate => minRate;
}

/// 技術者の格（現在のポジション）.
class PublicDemoEngineerPosition {
  const PublicDemoEngineerPosition._();

  /// Lv（1〜4）から: Lv1=PG, Lv2=SE, Lv3=SL, Lv4=TL.
  /// 経験年数が足りなければ上限で止まる（1年未満=PG、3年未満=SE、6年未満=SL、
  /// 10年未満=TL）。Lv4で経験10年以上かつ参画1年以上でPL、経験15年以上・
  /// 参画2年以上・能力95以上でPM.
  static PublicDemoPosition of({
    required int capability,
    required int experienceMonths,
    required int assignedMonths,
  }) {
    final level = PublicDemoEngineerLevel.fromCapability(capability);
    var rank = level - 1; // PG..TL
    final cap = experienceMonths < 12
        ? 0
        : experienceMonths < 36
        ? 1
        : experienceMonths < 72
        ? 2
        : 3;
    if (rank > cap) rank = cap;
    if (level >= PublicDemoEngineerLevel.maxLevel &&
        experienceMonths >= 120 &&
        assignedMonths >= 12) {
      rank = 4;
      if (experienceMonths >= 180 && assignedMonths >= 24 && capability >= 95) {
        rank = 5;
      }
    }
    return PublicDemoPosition.values[rank];
  }

  /// [runtime] の格. 参画実績は、終わった案件の月数＋今の案件の月数
  /// （[currentAssignedMonths]）.
  static PublicDemoPosition ofRuntime(
    PublicDemoEngineerRuntime runtime, {
    int currentAssignedMonths = 0,
  }) => of(
    capability: runtime.actualCapability,
    experienceMonths: runtime.totalItExperienceMonths,
    assignedMonths:
        runtime.careerHistory.fold<int>(
          0,
          (sum, e) => sum + e.experienceMonths,
        ) +
        currentAssignedMonths,
  );
}

/// 格と募集ポジションの差が面談に効く強さ.
class PublicDemoPositionRules {
  const PublicDemoPositionRules._();

  /// 格が募集ポジションより1つ低いごとの減点（%）。格が上なら有利にも不利にも
  /// しない（持て余しは満足度の「力を持て余している」で表す）.
  static const int shortPenaltyPerRank = 5;
}

/// 案件の分野（既存の [Industry]）の表示と、面談への効き.
class PublicDemoField {
  const PublicDemoField._();

  /// 面談で「経験がないと少し厳しい」分野.
  static const Set<Industry> strict = {Industry.finance, Industry.publicSector};

  /// 分野経験が面談に効く上限（%）と、何か月で1%効くか.
  static const int maxBonus = 8;
  static const int monthsPerPoint = 3;

  /// 経験がない厳しい分野の減点（%）.
  static const int strictPenalty = 3;

  static String label(Industry industry) => switch (industry) {
    Industry.finance => '金融',
    Industry.manufacturing => '製造業',
    Industry.logistics => '物流',
    Industry.publicSector => '官公庁',
    Industry.telecom => '通信',
    Industry.ecommerce => '流通・小売',
    Industry.healthcare => '医療',
    Industry.other => 'Web・IT',
  };

  /// [months] か月の分野経験が面談に効く点（0〜[maxBonus]）.
  static int bonusFor(int months) {
    final points = months ~/ monthsPerPoint;
    return points > maxBonus ? maxBonus : points;
  }
}
