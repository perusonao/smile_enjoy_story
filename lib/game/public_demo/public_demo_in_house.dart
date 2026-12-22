import 'dart:math';

import 'public_demo_employee_traits.dart';
import 'public_demo_play_mode.dart';

/// 自社開発（ハイリスク・ハイリターン）（Owner決定 2026-12-21）.
///
/// 参画に出せば確実に稼げるエンジニアを、あえて自社プロダクトの開発に回す
/// 賭け. 開発テーマを3つから選び、担当を1〜3名割り当てる。担当は開発期間の
/// 6か月、参画に出せない。毎月、開発費がかかり、手応えが見える。途中で撤退
/// もできる（かかった費用は戻らない）。リリースの結果は大ヒット／そこそこ／
/// 不発の3段階で、大ヒットなら毎月大きな収益が入り企業価値にも乗る。不発
/// なら開発費と人件費（その間の稼ぎ）が消える.
///
/// 成功率は、担当者の技術・向上心とテーマの相性で変わる（画面には高／中／低
/// と理由1行だけ。数字は出さない）。画面に出す見込みは、分かっている
/// パラメータだけで見積もる（分かっていない値は「中」として扱う）。実際の
/// 結果は本当の値で決まるので、見込みが外れることもある。
///
/// 数値は仕様外で決めた（PR本文に記載）。経済検証（1000シード）で、常にやる
/// ・常にやらないのどちらも最適にならないことを確認した.

/// 開発テーマ.
enum PublicDemoInHouseTheme {
  /// 業務ツール: 堅実. 当たりは小さいが、外れにくい.
  businessTool(
    label: '業務ツール',
    pitch: '中小企業向けの管理ツール。堅実だが、当たっても大きくはない',
    primary: PublicDemoTrait.techDev,
    secondary: PublicDemoTrait.techOps,
    hitBase: 8,
    hitSlope: 20,
    modestBase: 44,
    modestSlope: 14,
    hitRevenue: 600000,
    modestRevenue: 300000,
    monthlyFeePerPerson: 80000,
  ),

  /// スマホアプリ: 当たれば大きい. 企画の力が要る.
  mobileApp(
    label: 'スマホアプリ',
    pitch: '一般向けのアプリ。当たれば大きいが、企画の勝負になる',
    primary: PublicDemoTrait.techDev,
    secondary: PublicDemoTrait.proposal,
    hitBase: 4,
    hitSlope: 34,
    modestBase: 28,
    modestSlope: 14,
    hitRevenue: 1100000,
    modestRevenue: 300000,
    monthlyFeePerPerson: 120000,
  ),

  /// AIサービス: 当たれば最大. 当たらなければほぼ不発. 向上心が効く.
  aiService(
    label: 'AIサービス',
    pitch: '生成AIを使ったサービス。大当たりを狙えるが、外れたときの傷も深い',
    primary: PublicDemoTrait.techInfra,
    secondary: PublicDemoTrait.techDev,
    hitBase: 0,
    hitSlope: 46,
    modestBase: 20,
    modestSlope: 16,
    hitRevenue: 1800000,
    modestRevenue: 300000,
    monthlyFeePerPerson: 180000,
  );

  const PublicDemoInHouseTheme({
    required this.label,
    required this.pitch,
    required this.primary,
    required this.secondary,
    required this.hitBase,
    required this.hitSlope,
    required this.modestBase,
    required this.modestSlope,
    required this.hitRevenue,
    required this.modestRevenue,
    required this.monthlyFeePerPerson,
  });

  final String label;

  /// 画面に出す一言.
  final String pitch;

  /// 一番効く技術（相性の主）.
  final PublicDemoTrait primary;

  /// 次に効く力（相性の副）.
  final PublicDemoTrait secondary;

  /// 大ヒットの確率（%）= hitBase + hitSlope × 相性（0〜1）.
  final int hitBase;
  final int hitSlope;

  /// そこそこの確率（%）= modestBase + modestSlope × 相性（0〜1）.
  final int modestBase;
  final int modestSlope;

  /// 1名担当のときの、毎月の収益（円）.
  final int hitRevenue;
  final int modestRevenue;

  /// 担当1人・1か月あたりの開発費（円）.
  final int monthlyFeePerPerson;

  /// 画面の「リスクの高さ」の一言.
  String get riskLabel => switch (this) {
    businessTool => 'ローリスク・ローリターン',
    mobileApp => 'ミドルリスク・ハイリターン',
    aiService => 'ハイリスク・ハイリターン',
  };

  static PublicDemoInHouseTheme? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// リリースの結果（3段階）.
enum PublicDemoInHouseOutcome {
  hit('大ヒット'),
  modest('そこそこ'),
  flop('不発');

  const PublicDemoInHouseOutcome(this.label);

  final String label;
}

/// 成功率の見込み（高／中／低）.
enum PublicDemoInHouseOdds {
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoInHouseOdds(this.label);

  final String label;
}

/// 月ごとの手応え.
enum PublicDemoInHouseFeel {
  great('◎', '手応え大'),
  good('○', '手応えあり'),
  soso('△', 'いまひとつ'),
  bad('×', '手応えなし');

  const PublicDemoInHouseFeel(this.mark, this.label);

  final String mark;
  final String label;
}

/// 見込みの計算に渡す、担当候補の一人分.
class PublicDemoInHouseMember {
  const PublicDemoInHouseMember({
    required this.id,
    required this.name,
    required this.bands,
    this.known = const {},
  });

  final String id;
  final String name;

  /// 本当の値（結果の計算に使う）.
  final Map<PublicDemoTrait, PublicDemoTraitBand> bands;

  /// 分かっているパラメータ（画面の見込みに使う）.
  final Set<PublicDemoTrait> known;

  PublicDemoTraitBand bandOf(PublicDemoTrait trait) =>
      bands[trait] ?? PublicDemoTraitBand.medium;

  /// 分かっている値だけで見た帯（分かっていなければ「中」）.
  PublicDemoTraitBand knownBandOf(PublicDemoTrait trait) =>
      known.contains(trait) ? bandOf(trait) : PublicDemoTraitBand.medium;
}

/// 画面に出す見込み（高／中／低＋理由1行）.
class PublicDemoInHouseOutlook {
  const PublicDemoInHouseOutlook({required this.odds, required this.reason});

  final PublicDemoInHouseOdds odds;
  final String reason;
}

/// 担当・テーマ・開始月・結果の乱数から決まる、1つの開発.
class PublicDemoInHouseProject {
  const PublicDemoInHouseProject({
    required this.theme,
    required this.engineerIds,
    required this.startMonth,
    required this.hitPercent,
    required this.modestPercent,
    required this.roll,
    required this.key,
    this.withdrawnMonth,
  });

  final PublicDemoInHouseTheme theme;
  final List<String> engineerIds;

  /// 開始した月. この月の締めから6回の締めで、開発費がかかる.
  final int startMonth;

  /// 開始したときの、本当の確率（%）. 結果の計算に使う（あとから動かない）.
  final int hitPercent;
  final int modestPercent;

  /// 結果の乱数（0〜99. 画面には出さない）.
  final int roll;

  /// 手応えのゆらぎの種（画面には出さない）.
  final int key;

  /// 撤退を決めた月（その月の締めから開発費はかからない）.
  final int? withdrawnMonth;

  int get teamSize => engineerIds.length;

  bool get isWithdrawn => withdrawnMonth != null;

  /// 最後の開発月（この月の締めでリリースになる）.
  int get lastDevMonth => startMonth + PublicDemoInHouse.devMonths - 1;

  /// 最初に収益が入る月.
  int get firstRevenueMonth => startMonth + PublicDemoInHouse.devMonths;

  /// 結果（撤退したら null）.
  PublicDemoInHouseOutcome? get outcome => isWithdrawn ? null : _plannedOutcome;

  /// [month] に開発中か（担当は参画に出せない月）.
  bool developingIn(int month) =>
      month >= startMonth &&
      month <= lastDevMonth &&
      (withdrawnMonth == null || month < withdrawnMonth!);

  /// [month] の時点でリリース済みか（締めのあと）.
  bool releasedBy(int month) => !isWithdrawn && month >= lastDevMonth;

  /// 開発中で、これから何回の締めが残っているか.
  int closesLeftIn(int month) => developingIn(month) ? lastDevMonth - month : 0;

  /// [month] に払う開発費（円）.
  int feeIn(int month) =>
      developingIn(month) ? theme.monthlyFeePerPerson * teamSize : 0;

  /// 全期間にかかる開発費（円）.
  int get totalFee =>
      theme.monthlyFeePerPerson * teamSize * PublicDemoInHouse.devMonths;

  /// 毎月入る収益（円. 結果が決まっていれば）.
  int get monthlyRevenue {
    final o = outcome;
    if (o == null) return 0;
    final base = switch (o) {
      PublicDemoInHouseOutcome.hit => theme.hitRevenue,
      PublicDemoInHouseOutcome.modest => theme.modestRevenue,
      PublicDemoInHouseOutcome.flop => 0,
    };
    return (base * PublicDemoInHouse.teamRevenueScale(teamSize)).round();
  }

  /// [month] に請求する収益（円）.
  int revenueIn(int month) => month >= firstRevenueMonth ? monthlyRevenue : 0;

  /// 開発 [index] か月目（1〜6）の手応え. 結果に引っ張られ、ゆらぐ.
  PublicDemoInHouseFeel feelAt(int index) {
    final random = Random(key * 31 + index * 7919 + 13);
    final base = switch (_plannedOutcome) {
      PublicDemoInHouseOutcome.hit => 2.2,
      PublicDemoInHouseOutcome.modest => 1.4,
      PublicDemoInHouseOutcome.flop => 0.6,
    };
    // 2つの乱数を足して、中心に寄ったゆらぎにする（±0.9ほど）.
    final noise = (random.nextDouble() + random.nextDouble() - 1) * 1.8;
    final v = base + noise;
    if (v >= 2.0) return PublicDemoInHouseFeel.great;
    if (v >= 1.3) return PublicDemoInHouseFeel.good;
    if (v >= 0.7) return PublicDemoInHouseFeel.soso;
    return PublicDemoInHouseFeel.bad;
  }

  /// 撤退していても手応えが読めるように、乱数だけで決めた結果.
  PublicDemoInHouseOutcome get _plannedOutcome {
    if (roll < hitPercent) return PublicDemoInHouseOutcome.hit;
    if (roll < hitPercent + modestPercent) {
      return PublicDemoInHouseOutcome.modest;
    }
    return PublicDemoInHouseOutcome.flop;
  }

  /// [month] までに見えている手応え（開発1か月目＝開始月の締め）.
  List<PublicDemoInHouseFeel> feelsThrough(int month) {
    final last = min(month, lastDevMonth);
    final until = withdrawnMonth == null
        ? last
        : min(last, withdrawnMonth! - 1);
    return [
      for (var m = startMonth; m <= until; m++) feelAt(m - startMonth + 1),
    ];
  }

  PublicDemoInHouseProject withdrawn(int month) => PublicDemoInHouseProject(
    theme: theme,
    engineerIds: engineerIds,
    startMonth: startMonth,
    hitPercent: hitPercent,
    modestPercent: modestPercent,
    roll: roll,
    key: key,
    withdrawnMonth: month,
  );

  Map<String, dynamic> toJson() => {
    'theme': theme.name,
    'engineerIds': engineerIds,
    'startMonth': startMonth,
    'hit': hitPercent,
    'modest': modestPercent,
    'roll': roll,
    'key': key,
    if (withdrawnMonth != null) 'withdrawnMonth': withdrawnMonth,
  };

  factory PublicDemoInHouseProject.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid in-house project');
    final theme = PublicDemoInHouseTheme.fromName(raw['theme']);
    final ids = raw['engineerIds'];
    final start = raw['startMonth'];
    final hit = raw['hit'];
    final modest = raw['modest'];
    final roll = raw['roll'];
    final key = raw['key'];
    final withdrawn = raw['withdrawnMonth'];
    if (theme == null ||
        ids is! List ||
        ids.isEmpty ||
        ids.length > PublicDemoInHouse.maxTeam ||
        ids.any((id) => id is! String) ||
        start is! int ||
        start < 4 ||
        hit is! int ||
        hit < 0 ||
        hit > 100 ||
        modest is! int ||
        modest < 0 ||
        hit + modest > 100 ||
        roll is! int ||
        roll < 0 ||
        roll > 99 ||
        key is! int ||
        (withdrawn != null && (withdrawn is! int || withdrawn < start))) {
      throw const FormatException('Invalid in-house project');
    }
    return PublicDemoInHouseProject(
      theme: theme,
      engineerIds: List.unmodifiable(ids.cast<String>()),
      startMonth: start,
      hitPercent: hit,
      modestPercent: modest,
      roll: roll,
      key: key,
      withdrawnMonth: withdrawn as int?,
    );
  }
}

/// 自社開発の記録（開始した順）. 空ならセーブに書かない.
class PublicDemoInHouseLog {
  const PublicDemoInHouseLog({this.projects = const []});

  static const PublicDemoInHouseLog empty = PublicDemoInHouseLog();

  final List<PublicDemoInHouseProject> projects;

  bool get isEmpty => projects.isEmpty;

  /// [month] に開発中の開発（なければ null）.
  PublicDemoInHouseProject? developingIn(int month) =>
      projects.where((p) => p.developingIn(month)).firstOrNull;

  /// [month] に開発に回っていて、参画に出せないエンジニア.
  Set<String> developerIdsIn(int month) => {
    for (final p in projects)
      if (p.developingIn(month)) ...p.engineerIds,
  };

  /// [month] の締めで払う開発費（円）.
  int costIn(int month) => projects.fold(0, (sum, p) => sum + p.feeIn(month));

  /// [month] に請求する収益（円）.
  int billingIn(int month) =>
      projects.fold(0, (sum, p) => sum + p.revenueIn(month));

  /// これまでの開発費の合計（[month] の締めまで）.
  int totalFeeThrough(int month) {
    var total = 0;
    for (final p in projects) {
      for (var m = p.startMonth; m <= min(month, p.lastDevMonth); m++) {
        total += p.feeIn(m);
      }
    }
    return total;
  }

  /// 企業価値に数える、収益の見込み（円）. 大ヒットは長く、そこそこは
  /// 短く数える. 締めが済んでいない月は、その月の収益をまだ数えない.
  int valueIn(int month, {required bool monthClosed}) {
    var total = 0;
    for (final p in projects) {
      final o = p.outcome;
      if (o == null || o == PublicDemoInHouseOutcome.flop) continue;
      final released = monthClosed
          ? month >= p.lastDevMonth
          : month > p.lastDevMonth;
      if (!released) continue;
      // 出たばかりのプロダクトは、まだ続くか分からない. リリースから日が
      // 浅いほど短く数える（リリース直後は3か月分、1か月たつごとに1か月ずつ
      // 増え、上限まで）.
      final sinceRelease = max(0, month - p.lastDevMonth);
      final cap = o == PublicDemoInHouseOutcome.hit
          ? PublicDemoInHouse.hitValueMonths
          : PublicDemoInHouse.modestValueMonths;
      final horizon = min(cap, 3 + sinceRelease);
      total += p.monthlyRevenue * horizon;
    }
    return total;
  }

  /// 今ある収益のうち、毎月入る額（[month] の月）.
  int monthlyRevenueIn(int month) => billingIn(month);

  /// これまでに撤退した数.
  int get withdrawnCount => projects.where((p) => p.isWithdrawn).length;

  PublicDemoInHouseLog withProject(PublicDemoInHouseProject project) =>
      PublicDemoInHouseLog(projects: List.unmodifiable([...projects, project]));

  /// いま開発中の開発を撤退にする.
  PublicDemoInHouseLog withWithdrawn(int month) => PublicDemoInHouseLog(
    projects: List.unmodifiable([
      for (final p in projects) p.developingIn(month) ? p.withdrawn(month) : p,
    ]),
  );

  Map<String, dynamic> toJson() => {
    'projects': [for (final p in projects) p.toJson()],
  };

  factory PublicDemoInHouseLog.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid in-house log');
    final list = raw['projects'];
    if (list is! List) throw const FormatException('Invalid in-house log');
    return PublicDemoInHouseLog(
      projects: List.unmodifiable([
        for (final item in list) PublicDemoInHouseProject.fromJson(item),
      ]),
    );
  }
}

/// 自社開発のルール.
class PublicDemoInHouse {
  const PublicDemoInHouse._();

  /// 開く年（製品版の2年目から）.
  static const int unlockYear = 2;

  /// 1年目でも、エンジニアがこの人数以上なら開く.
  static const int unlockEngineerCount = 8;

  /// 開発期間（か月）.
  static const int devMonths = 6;

  static const int minTeam = 1;
  static const int maxTeam = 3;

  /// 大ヒットの収益を企業価値に数える月数／そこそこの月数.
  static const int hitValueMonths = 9;
  static const int modestValueMonths = 6;

  /// 開いていない理由（開いていれば null）.
  static String? unlockReason({required int year, required int engineerCount}) {
    if (year >= unlockYear || engineerCount >= unlockEngineerCount) {
      return null;
    }
    return '2年目から、またはエンジニア$unlockEngineerCount名以上で使える';
  }

  /// 人数ぶんの収益の倍率（人数が増えるほど、1人あたりは小さくなる）.
  static double teamRevenueScale(int teamSize) => switch (teamSize) {
    1 => 1.0,
    2 => 1.5,
    _ => 1.9,
  };

  /// 開始する月から見て、リリースの締めが年度の中に収まるか. 収益が最低
  /// 1か月は入る月まで続く必要がある.
  static bool fitsInRun({
    required int startMonth,
    required PublicDemoPlayMode playMode,
  }) => startMonth + devMonths <= playMode.runEndMonth;

  static int _points(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => 2,
    PublicDemoTraitBand.medium => 1,
    PublicDemoTraitBand.low => 0,
  };

  /// 一人の相性（0〜1）. 主の技術3・副の力2・向上心3の重み.
  static double personFit(
    PublicDemoInHouseTheme theme,
    PublicDemoTraitBand primary,
    PublicDemoTraitBand secondary,
    PublicDemoTraitBand ambition,
  ) =>
      (3 * _points(primary) + 2 * _points(secondary) + 3 * _points(ambition)) /
      16.0;

  /// チームの相性（0〜1+）. 一人ずつの相性の平均に、人数ぶんの上乗せ.
  static double teamFit(
    PublicDemoInHouseTheme theme,
    List<PublicDemoInHouseMember> members, {
    bool knownOnly = false,
  }) {
    if (members.isEmpty) return 0;
    var sum = 0.0;
    for (final m in members) {
      PublicDemoTraitBand band(PublicDemoTrait t) =>
          knownOnly ? m.knownBandOf(t) : m.bandOf(t);
      sum += personFit(
        theme,
        band(theme.primary),
        band(theme.secondary),
        band(PublicDemoTrait.ambition),
      );
    }
    return sum / members.length + 0.05 * (members.length - 1);
  }

  /// 本当の確率（大ヒット・そこそこ、%）.
  static ({int hit, int modest}) chancesFor(
    PublicDemoInHouseTheme theme,
    List<PublicDemoInHouseMember> members,
  ) => chancesForFit(theme, teamFit(theme, members));

  static ({int hit, int modest}) chancesForFit(
    PublicDemoInHouseTheme theme,
    double fit,
  ) {
    final hit = (theme.hitBase + theme.hitSlope * fit).round().clamp(1, 95);
    final modest = (theme.modestBase + theme.modestSlope * fit).round().clamp(
      0,
      100 - hit,
    );
    return (hit: hit, modest: modest);
  }

  /// 画面に出す成功率（高／中／低）の線.
  static PublicDemoInHouseOdds oddsForFit(double fit) {
    if (fit >= 0.62) return PublicDemoInHouseOdds.high;
    if (fit >= 0.38) return PublicDemoInHouseOdds.medium;
    return PublicDemoInHouseOdds.low;
  }

  /// 画面の見込み（分かっているパラメータだけ）と、理由の1行.
  static PublicDemoInHouseOutlook outlookFor(
    PublicDemoInHouseTheme theme,
    List<PublicDemoInHouseMember> members,
  ) {
    final fit = teamFit(theme, members, knownOnly: true);
    final odds = oddsForFit(fit);
    return PublicDemoInHouseOutlook(
      odds: odds,
      reason: _reasonFor(theme, members),
    );
  }

  static String _reasonFor(
    PublicDemoInHouseTheme theme,
    List<PublicDemoInHouseMember> members,
  ) {
    if (members.isEmpty) return '担当を選ぶと見込みが出る';
    double avg(PublicDemoTrait t) =>
        members.map((m) => _points(m.knownBandOf(t))).reduce((a, b) => a + b) /
        members.length;
    bool anyUnknown(PublicDemoTrait t) =>
        members.any((m) => !m.known.contains(t));
    String describe(PublicDemoTrait t, double v) {
      final label = switch (t) {
        PublicDemoTrait.techDev => '開発力',
        PublicDemoTrait.techInfra => 'インフラの力',
        PublicDemoTrait.techOps => '運用・保守の力',
        PublicDemoTrait.proposal => '企画・提案力',
        PublicDemoTrait.ambition => '向上心',
        _ => t.label,
      };
      return label;
    }

    final traits = [theme.primary, theme.secondary, PublicDemoTrait.ambition];
    // 分かっている中で一番高い・一番低いもの.
    PublicDemoTrait? best;
    PublicDemoTrait? worst;
    for (final t in traits) {
      if (anyUnknown(t) && members.every((m) => !m.known.contains(t))) continue;
      if (best == null || avg(t) > avg(best)) best = t;
      if (worst == null || avg(t) < avg(worst)) worst = t;
    }
    final unknown = [
      for (final t in traits)
        if (members.every((m) => !m.known.contains(t))) t,
    ];
    final parts = <String>[];
    if (best != null && avg(best) >= 1.5) {
      parts.add('${describe(best, avg(best))}が高く、${theme.label}と相性がよい');
    } else if (best != null && worst != null && avg(worst) < 1.0) {
      parts.add('${describe(worst, avg(worst))}が低く、${theme.label}には力不足');
    } else if (best != null) {
      parts.add('${theme.label}との相性はふつう');
    }
    if (best != null &&
        worst != null &&
        best != worst &&
        avg(best) >= 1.5 &&
        avg(worst) < 1.0) {
      parts.add('${describe(worst, avg(worst))}は低め');
    }
    if (unknown.isNotEmpty) {
      final names = unknown.map((t) => describe(t, 0)).join('・');
      if (parts.isEmpty) return '$namesがまだ分からず、見込みは当てにならない';
      return '${parts.join('だが')}（$namesはまだ分からない）';
    }
    return parts.join('だが');
  }
}
