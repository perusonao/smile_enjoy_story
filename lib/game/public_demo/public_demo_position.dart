import '../../domain/models/sales_profile.dart' show Industry;
import 'public_demo_settlement.dart';
import '../../domain/models/settlement_range.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_price_tier.dart';
import 'public_demo_state.dart';
import 'public_demo_workflow_state.dart';

/// 募集ポジション ＝ 単価帯（Owner決定 2026-12-20）.
///
/// 下から PG（プログラマ）→ SE → SL（サブリーダー）→ TL（チームリーダー）→
/// PL（プロジェクトリーダー）→ PM（プロジェクトマネージャー）. 単価帯は
/// このポジションだけ（以前の入門／標準／上位／リード／チーム／直契約の帯は
/// ポジションに統合した。二重の帯にしない）.
///
/// | ポジション | 単価（万円） | 入れる条件                                     |
/// |-----------|-------------|-----------------------------------------------|
/// | PG        | 45〜60      | なし                                           |
/// | SE        | 60〜75      | Lv2以上                                        |
/// | SL        | 70〜85      | Lv3以上 かつ（同客先稼働者あり or 5名以上）     |
/// | TL        | 80〜90 ×2名 | Lv4を含む2名、9月〜（リード案件）               |
/// | PL        | 90〜100 ×3名| Lv4を含む3名、10月公募（チーム案件）            |
/// | PM        | 100〜110    | Lv4、8名以上かつLv4が2名、2年目〜（直契約）     |
///
/// 技術者の格は Lv・経験年数・参画実績から決まり、保存はしない（毎回、今の
/// 状態から求める。古いセーブでもそのまま出る）. 格より上のポジションに通れば
/// そのポジションの単価が付き、下のポジションに入れば単価も下がる.
enum PublicDemoPosition {
  pg(
    'PG',
    'プログラマ',
    450000,
    600000,
    requiredLevel: 1,
    headcount: 1,
    availableFromMonth: 4,
  ),
  se(
    'SE',
    'システムエンジニア',
    600000,
    750000,
    requiredLevel: 2,
    headcount: 1,
    availableFromMonth: 4,
  ),
  sl(
    'SL',
    'サブリーダー',
    700000,
    850000,
    requiredLevel: 3,
    headcount: 1,
    availableFromMonth: 4,
  ),

  /// リード案件（2名同時）の帯.
  tl(
    'TL',
    'チームリーダー',
    800000,
    900000,
    requiredLevel: 4,
    headcount: 2,
    availableFromMonth: 9,
  ),

  /// チーム案件（3名）の帯.
  pl(
    'PL',
    'プロジェクトリーダー',
    900000,
    1000000,
    requiredLevel: 4,
    headcount: 3,
    availableFromMonth: 10,
  ),

  /// 直契約のプライム案件（2年目から）の帯.
  pm(
    'PM',
    'プロジェクトマネージャー',
    1000000,
    1100000,
    requiredLevel: 4,
    headcount: 1,
    availableFromMonth: 16,
  );

  const PublicDemoPosition(
    this.short,
    this.fullName,
    this.minRate,
    this.maxRate, {
    required this.requiredLevel,
    required this.headcount,
    required this.availableFromMonth,
  });

  /// 「SE」.
  final String short;

  /// 「システムエンジニア」.
  final String fullName;

  /// 単価の帯（円/月）.
  final int minRate;
  final int maxRate;

  /// このポジションに入る人のLv（リード／チームは、リーダー1人のLv）.
  final int requiredLevel;

  /// 1つの契約で同時に入る人数（TL 2名、PL 3名）.
  final int headcount;

  /// ポジションが初めて出る月（内部の月: 4=4月 … 15=3月）.
  final int availableFromMonth;

  bool get isMultiPerson => headcount > 1;

  /// 表示名（旧「帯の名前」。以前は 入門／標準／上位…）.
  String get label => short;

  /// 低い順の番号（PG=0 … PM=5）.
  int get rank => index;

  /// 「60〜75万円」.
  String get bandLabel => '${minRate ~/ 10000}〜${maxRate ~/ 10000}万円';

  /// 普通の1人の注文で入れるポジション.
  static const singlePersonPositions = [pg, se, sl];

  /// 上位（SL）が、同じ客先の稼働者なしで開く会社のエンジニア人数.
  static const int slCompanyHeadcount = 5;

  /// 直契約（PM）が開くエンジニアの人数と、Lv4の人数.
  static const int pmCompanyHeadcount = 8;
  static const int pmLevel4Count = 2;

  /// 帯の中の単価の刻み（1万円）: 単価は「68万」と読め、「68.3万」にならない.
  static const int rateStep = 10000;

  /// 単価 [rate] のポジション（60／70／80／90／100万円で切る）。案件の
  /// ポジションが分からないとき（履歴・BP人材など）の目安.
  static PublicDemoPosition forRate(int rate) {
    if (rate >= 1000000) return pm;
    if (rate >= 900000) return pl;
    if (rate >= 800000) return tl;
    if (rate >= 700000) return sl;
    if (rate >= 600000) return se;
    return pg;
  }

  /// 「SE／単価70万円」（案件カード・提案・面談・オファー比較の短い表示）.
  /// [position] を渡すと、単価ではなく、その案件のポジションで出す.
  /// [range] を渡すと、単価のすぐ横に精算幅を並べる.
  static String lineFor(
    int rate, {
    PublicDemoPosition? position,
    SettlementRange? range,
  }) =>
      '${(position ?? forRate(rate)).short}／単価${(rate / 10000).round()}万円/月'
      '${range == null ? '' : PublicDemoSettlement.suffix(range)}';

  /// セーブに書く名前. 以前の帯の名前（entry／standard／upper／lead／team／
  /// prime）のまま書く: 古いセーブは1バイトも変えずに書き戻せ、前の版でも読める.
  String get saveName => switch (this) {
    pg => 'entry',
    se => 'standard',
    sl => 'upper',
    tl => 'lead',
    pl => 'team',
    pm => 'prime',
  };

  /// セーブの名前から読む。以前の帯の名前（入門／標準／上位／リード／
  /// チーム／直契約）も、新しいポジション名も、対応するポジションに読む.
  static PublicDemoPosition? fromName(Object? raw) {
    if (raw is! String) return null;
    const legacy = {
      'entry': pg,
      'standard': se,
      'upper': sl,
      'lead': tl,
      'team': pl,
      'prime': pm,
    };
    return values.where((p) => p.name == raw).firstOrNull ?? legacy[raw];
  }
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

  /// 社員 [engineerId] の今の格（保存しない。今の状態から求める）.
  static PublicDemoPosition? forEngineer({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required String engineerId,
  }) {
    final runtime = state.runtimeForOrNull(engineerId);
    if (runtime == null) return null;
    return ofRuntime(
      runtime,
      currentAssignedMonths: workflow.assignments
          .where((a) => a.engineerId == engineerId)
          .fold<int>(0, (sum, a) => sum + a.monthsCredited),
    );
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

/// 格と募集ポジションの差が面談・満足度に効く強さ.
class PublicDemoPositionRules {
  const PublicDemoPositionRules._();

  /// 格が募集ポジションより1つ低いごとの減点（%）。格が上なら有利にも不利にも
  /// しない（持て余しは満足度の「力を持て余している」で表す）.
  static const int shortPenaltyPerRank = 5;

  /// 格が入っているポジションより [gap] 段上のとき（もったいない使い方）の、
  /// 月ごとの満足度の増減。1段はごく小さく、2段で従来の −2、3段以上で −3.
  static int underusedDeltaFor(int gap) => switch (gap) {
    <= 0 => 0,
    1 => -1,
    2 => -2,
    _ => -3,
  };

  /// 格の差の短い言葉（画面の注記）: 格より上のポジションは「挑戦」、同じは
  /// 「格どおり」、下は「もったいない」.
  static String gapLabel(int gap) => gap < 0
      ? '格より上に挑戦'
      : gap == 0
      ? '格どおり'
      : 'もったいない（格が上）';

  /// 「もったいない」の意味（格が上でないなら null）: 合否には影響せず、
  /// 参画中の満足度が毎月下がる（[underusedDeltaFor]）.
  static String? underusedEffectLine(int gap) => gap <= 0
      ? null
      : '面談の合否は不利にならない・参画中は満足度が毎月−${-underusedDeltaFor(gap)}';

  /// 「格SE → PG：もったいない（格が上）」（交渉・更新の判断に添える一行）.
  static String noteFor(PublicDemoPosition engineer, PublicDemoPosition project) {
    final difference = gap(engineer, project);
    final effect = underusedEffectLine(difference);
    return '格${engineer.short} → ${project.short}：${gapLabel(difference)}'
        '${effect == null ? '' : '。$effect'}';
  }

  /// 社員が相談に来る（「力を持て余している」）段数の下限.
  static const int underusedConsultGap = 2;

  /// 格 [engineer] の人が [project] のポジションに入るときの、格の差
  /// （正なら格が上＝もったいない、負なら格が足りない）.
  static int gap(PublicDemoPosition engineer, PublicDemoPosition project) =>
      engineer.rank - project.rank;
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
