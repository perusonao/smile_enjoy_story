import '../../domain/domain.dart';
import 'public_demo_position.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_rng.dart';

/// 外国籍エンジニアの仕組み（Owner依頼 2026-12-20）の数値と判定.
///
/// - 応募者の一定割合が外国籍で、日本語レベル（Lv1〜5＝N5〜N1）が履歴書に出る。
///   国籍で能力は決まらない（日本語レベルと経験で決まる）.
/// - 案件には日本語の要否がある（客先常駐・官公庁・金融は要り、開発中心・
///   リモートは緩い）。足りないと面談で不利になり、理由が1行で出る.
/// - 英語が使える人は、外資系・グローバル案件で有利（国籍は関係ない）.
/// - 日本語研修でレベルを上げられる（費用と期間がかかる）.
/// - 在留資格の更新が数年に1回、強制イベントで出る.
/// - 帰国・母国転職の予兆が退職予兆として出る（満足度が高いと起きにくい）.
///
/// 数値は仕様外で決めた（PR本文に記載）。1000シードの比較で、外国籍を常に
/// 採る・常に採らないのどちらも最適にならないことを確認した.
class PublicDemoForeign {
  const PublicDemoForeign._();

  // -------------------------------------------------------------------------
  // 案件の日本語の要否・面談の不利
  // -------------------------------------------------------------------------

  /// 日本語が1段階足りないごとの、面談の合格見込みの減点（%）。足りない段階が
  /// 増えるほど大きく下がる（0段階＝0）.
  static const List<int> japaneseShortPenalty = [0, 12, 26, 40, 50];

  /// [short] 段階足りないときの減点（%）.
  static int penaltyForShort(int short) => short <= 0
      ? 0
      : japaneseShortPenalty[short.clamp(0, japaneseShortPenalty.length - 1)];

  /// 案件の日本語の要否（Lv1〜5。Lv4＝N2）。客先常駐・官公庁・金融は高く、
  /// 開発中心・リモートは低い。リーダー以上の格の案件は客先との折衝が増えて
  /// 1段階上がる（だから日本語が上がると、単価の高い案件にも提案できる）.
  static int requiredJapaneseLevel({
    required Industry industry,
    required RemotePolicy remotePolicy,
    required WorkCategory workCategory,
    PublicDemoPosition? position,
  }) {
    var level = switch (industry) {
      Industry.finance || Industry.publicSector => 4,
      Industry.healthcare ||
      Industry.telecom ||
      Industry.manufacturing ||
      Industry.logistics ||
      Industry.ecommerce => 3,
      Industry.other => 2,
    };
    level += switch (remotePolicy) {
      RemotePolicy.onsite => 1,
      RemotePolicy.weeklyThree || RemotePolicy.hybrid => 0,
      RemotePolicy.remote => -1,
    };
    if (workCategory == WorkCategory.development) level -= 1;
    if (position != null && position.rank >= PublicDemoPosition.sl.rank) {
      level += 1;
    }
    return level.clamp(1, 5);
  }

  /// 外資系・グローバル案件か（案件の id と分野だけで決まる。セーブには
  /// 持たない）.
  static bool isGlobalProject({
    required String projectId,
    required Industry industry,
  }) {
    final percent = switch (industry) {
      Industry.other => 30,
      Industry.finance => 25,
      Industry.telecom => 20,
      _ => 10,
    };
    return _stableHash('global:$projectId') % 100 < percent;
  }

  /// 英語が使える人が、グローバル案件で得る加点（%）。国籍は関係ない.
  static int englishBonus(int? englishLevel) => switch (englishLevel) {
    5 => 12,
    4 => 8,
    3 => 3,
    _ => 0,
  };

  /// 英語で話せる人（Lv4以上）は、グローバル案件で日本語の要否が1段階下がる.
  static bool englishCoversJapanese(int? englishLevel) =>
      englishLevel != null && englishLevel >= 4;

  // -------------------------------------------------------------------------
  // 入社時の国籍・語学・在留資格
  // -------------------------------------------------------------------------

  /// 在留期間（年）: 1年・3年・5年のどれか（1年が4割・3年が4割・5年が2割）.
  static int residenceYearsFor({
    required int runSeed,
    required int joinMonth,
    required String engineerId,
  }) {
    final roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: joinMonth,
      namespace: PublicDemoRngNamespace.foreign,
      identifier: 'visa:$engineerId',
    ).nextInt(100);
    return roll < 40 ? 1 : (roll < 80 ? 3 : 5);
  }

  /// 入社した人の国籍・語学の状態（履歴書に国籍の記録がない人は null＝
  /// この仕組みより前の人として扱う）。外国籍の人には、入社の月から数えた
  /// 在留期間が終わる月が付く（すでに在留していた分として0〜5か月引く）.
  static PublicDemoLanguageProfile? profileForJoined({
    required PublicDemoApplicant applicant,
    required int runSeed,
    required int joinMonth,
  }) {
    final nationality = applicant.nationality;
    if (nationality == null) return null;
    final english = applicant.englishLevel ?? 3;
    if (!applicant.isForeign) {
      return PublicDemoLanguageProfile(
        nationality: nationality,
        japaneseLevel: nativeJapaneseLevel,
        englishLevel: english,
      );
    }
    final years = residenceYearsFor(
      runSeed: runSeed,
      joinMonth: joinMonth,
      engineerId: applicant.id,
    );
    final used = PublicDemoRng.random(
      runSeed: runSeed,
      month: joinMonth,
      namespace: PublicDemoRngNamespace.foreign,
      identifier: 'visa-used:${applicant.id}',
    ).nextInt(6);
    return PublicDemoLanguageProfile(
      nationality: nationality,
      japaneseLevel: applicant.effectiveJapaneseLevel,
      englishLevel: english,
      visaExpiryMonth: joinMonth + years * 12 - used,
    );
  }

  // -------------------------------------------------------------------------
  // 日本語研修
  // -------------------------------------------------------------------------

  /// 日本語研修の費用（円）。いまのレベルが高いほど重い（Lv1→2は10万円）.
  static int studyCostFor(int fromLevel) => 50000 + 50000 * fromLevel;

  /// 日本語研修の期間（月）。いまのレベルが高いほど長い.
  static int studyMonthsFor(int fromLevel) => fromLevel + 1;

  /// 研修で上げられる最高のレベル（Lv5＝N1）.
  static const int maxLevel = 5;

  // -------------------------------------------------------------------------
  // 在留資格の更新
  // -------------------------------------------------------------------------

  /// 更新の手続き費用（行政書士・印紙。円）.
  static const int visaRenewalCost = 120000;

  /// 期限が切れたあとに更新するときの費用（再申請になる。円）.
  static const int visaReapplyCost = 200000;

  /// 期限の何か月前から更新できる（判断待ちに出る）か.
  static const int visaWindowMonths = 2;

  /// 更新で延びる在留期間（年）. 入社時と同じ分布.
  static int renewalYearsFor({
    required int runSeed,
    required int month,
    required String engineerId,
  }) => residenceYearsFor(
    runSeed: runSeed,
    joinMonth: month,
    engineerId: 'renew:$engineerId',
  );

  // -------------------------------------------------------------------------
  // 帰国・母国転職の予兆
  // -------------------------------------------------------------------------

  /// 毎月の帰国の気持ちの芽（予兆の前の段階）が出る確率（%）。満足度が高い
  /// ほど起きにくく、70以上では起きない.
  static int homeReturnChancePercent(int satisfaction) => satisfaction >= 70
      ? 0
      : satisfaction >= 55
      ? 3
      : satisfaction >= 40
      ? 7
      : 12;

  static bool rollHomeReturn({
    required int runSeed,
    required int month,
    required String engineerId,
    required int satisfaction,
  }) {
    final chance = homeReturnChancePercent(satisfaction);
    if (chance <= 0) return false;
    return PublicDemoRng.random(
          runSeed: runSeed,
          month: month,
          namespace: PublicDemoRngNamespace.foreign,
          identifier: 'home:$engineerId',
        ).nextInt(100) <
        chance;
  }

  /// 気持ちの芽が自然に消える満足度（これ以上なら話さなくても落ち着く）.
  static const int homeReturnFadeSatisfaction = 70;

  /// 芽の月の翌月に1on1で話せていて、これ以上なら予兆にならずに落ち着く.
  static const int homeReturnTalkedSatisfaction = 45;

  /// 予兆（猶予の2か月）のあと、これ以上なら思いとどまる.
  static const int homeReturnKeepSatisfaction = 55;

  /// 予兆のあと、1on1で話していて、これ以上なら思いとどまる.
  static const int homeReturnKeepTalkedSatisfaction = 45;

  /// 日本語レベルの表示（Lv5は「N1」）.
  static String label(int level) => japaneseLevelLabel(level);

  /// プラットフォーム差のない文字列ハッシュ.
  static int _stableHash(String text) {
    var h = 17;
    for (final unit in text.codeUnits) {
      h = (h * 31 + unit) & 0x7fffffff;
    }
    return h;
  }
}

/// 社員ひとりぶんの国籍・語学・在留資格の状態（[PublicDemoEngineerRuntime]
/// に持つ。この仕組みより前に入社した人には無く、そのときは日本語が母語で
/// 在留資格の手続きがない人として扱う。セーブには書かれていれば読み、
/// 無ければ書かない）.
class PublicDemoLanguageProfile {
  const PublicDemoLanguageProfile({
    required this.nationality,
    required this.japaneseLevel,
    required this.englishLevel,
    this.visaExpiryMonth,
    this.visaLapsed = false,
    this.studyTargetLevel,
    this.studyEndMonth,
    this.homeReturnSignalMonth,
  }) : assert(japaneseLevel >= 1 && japaneseLevel <= 5),
       assert(englishLevel >= 1 && englishLevel <= 5);

  final String nationality;

  /// 日本語（Lv1〜5＝N5〜N1）. 研修で上がる.
  final int japaneseLevel;
  final int englishLevel;

  /// 在留期間が終わる月（外国籍だけ。日本人は null）.
  final int? visaExpiryMonth;

  /// 更新を忘れて期限が切れ、参画が止まっている.
  final bool visaLapsed;

  /// 受講中の日本語研修の目標レベルと、終わる月（受講中でなければ null）.
  final int? studyTargetLevel;
  final int? studyEndMonth;

  /// 帰国の予兆が出た月（出ていなければ null）.
  final int? homeReturnSignalMonth;

  bool get isForeign => nationality != nativeNationality;

  bool get isStudying => studyTargetLevel != null;

  PublicDemoLanguageProfile copyWith({
    int? japaneseLevel,
    int? visaExpiryMonth,
    bool? visaLapsed,
    int? studyTargetLevel,
    int? studyEndMonth,
    bool clearStudy = false,
    int? homeReturnSignalMonth,
    bool clearHomeReturnSignal = false,
  }) => PublicDemoLanguageProfile(
    nationality: nationality,
    japaneseLevel: japaneseLevel ?? this.japaneseLevel,
    englishLevel: englishLevel,
    visaExpiryMonth: visaExpiryMonth ?? this.visaExpiryMonth,
    visaLapsed: visaLapsed ?? this.visaLapsed,
    studyTargetLevel: clearStudy
        ? null
        : (studyTargetLevel ?? this.studyTargetLevel),
    studyEndMonth: clearStudy ? null : (studyEndMonth ?? this.studyEndMonth),
    homeReturnSignalMonth: clearHomeReturnSignal
        ? null
        : (homeReturnSignalMonth ?? this.homeReturnSignalMonth),
  );

  Map<String, dynamic> toJson() => {
    'nationality': nationality,
    'japaneseLevel': japaneseLevel,
    'englishLevel': englishLevel,
    if (visaExpiryMonth != null) 'visaExpiryMonth': visaExpiryMonth,
    if (visaLapsed) 'visaLapsed': true,
    if (studyTargetLevel != null) 'studyTargetLevel': studyTargetLevel,
    if (studyEndMonth != null) 'studyEndMonth': studyEndMonth,
    if (homeReturnSignalMonth != null)
      'homeReturnSignalMonth': homeReturnSignalMonth,
  };

  factory PublicDemoLanguageProfile.fromJson(Map<String, dynamic> json) {
    int level(Object? raw, String key) {
      if (raw is! int || raw < 1 || raw > 5) {
        throw FormatException('Invalid language profile $key');
      }
      return raw;
    }

    int? optionalMonth(Object? raw, String key) {
      if (raw == null) return null;
      if (raw is! int || raw < 1) {
        throw FormatException('Invalid language profile $key');
      }
      return raw;
    }

    final nationality = json['nationality'];
    if (nationality is! String || nationality.isEmpty) {
      throw const FormatException('Invalid language profile nationality');
    }
    final visaLapsed = json['visaLapsed'];
    if (visaLapsed != null && visaLapsed is! bool) {
      throw const FormatException('Invalid language profile visaLapsed');
    }
    final targetRaw = json['studyTargetLevel'];
    final endRaw = json['studyEndMonth'];
    if ((targetRaw == null) != (endRaw == null)) {
      throw const FormatException('Invalid language profile study');
    }
    return PublicDemoLanguageProfile(
      nationality: nationality,
      japaneseLevel: level(json['japaneseLevel'], 'japaneseLevel'),
      englishLevel: level(json['englishLevel'], 'englishLevel'),
      visaExpiryMonth: optionalMonth(json['visaExpiryMonth'], 'visaExpiryMonth'),
      visaLapsed: visaLapsed == true,
      studyTargetLevel: targetRaw == null
          ? null
          : level(targetRaw, 'studyTargetLevel'),
      studyEndMonth: optionalMonth(endRaw, 'studyEndMonth'),
      homeReturnSignalMonth: optionalMonth(
        json['homeReturnSignalMonth'],
        'homeReturnSignalMonth',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PublicDemoLanguageProfile &&
      other.nationality == nationality &&
      other.japaneseLevel == japaneseLevel &&
      other.englishLevel == englishLevel &&
      other.visaExpiryMonth == visaExpiryMonth &&
      other.visaLapsed == visaLapsed &&
      other.studyTargetLevel == studyTargetLevel &&
      other.studyEndMonth == studyEndMonth &&
      other.homeReturnSignalMonth == homeReturnSignalMonth;

  @override
  int get hashCode => Object.hash(
    nationality,
    japaneseLevel,
    englishLevel,
    visaExpiryMonth,
    visaLapsed,
    studyTargetLevel,
    studyEndMonth,
    homeReturnSignalMonth,
  );
}
