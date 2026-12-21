import 'public_demo_management_state.dart';
import 'public_demo_play_mode.dart';
import 'public_demo_position.dart';

/// Pマーク（プライバシーマーク）とISMS（ISO27001）の取得（Owner決定 2026-12-20）.
///
/// 取得は任意の投資。申請に費用と数か月の審査期間がかかり、審査中は毎月の
/// 行動が1回減る。取得後は年に1回の維持費がかかる。効果は、取引先の信頼
/// （面談の通りやすさ）・上位の単価帯と直契約に入りやすいこと・情報漏洩系
/// トラブルの減少・応募者の増加。ISMSは2年目以降、Pマーク取得済みなら
/// 申請できる上位版（費用も効果も大きい）。
///
/// 数値は仕様外で決めた（PR本文に記載）。経済検証（1000シード）で、
/// 取る・取らないのどちらも成り立ち、常に取るのが最適にならないことを確認した.
enum PublicDemoCertKind {
  /// Pマーク. 費用50万円・審査3か月・維持費年15万円.
  pmark(
    label: 'Pマーク',
    fullName: 'プライバシーマーク',
    applyCost: 500000,
    reviewMonths: 3,
    annualCost: 150000,
    level: 1,
    trustBonus: 6,
    upperBandBonus: 10,
    headcountRelief: 2,
    primeLevel4Relief: 0,
    applicantRollBonus: 10,
    leakChancePercent: 50,
    leakDamagePercent: 60,
  ),

  /// ISMS（ISO27001）. 費用150万円・審査6か月・維持費年40万円.
  isms(
    label: 'ISMS',
    fullName: 'ISMS（ISO27001）',
    applyCost: 1500000,
    reviewMonths: 6,
    annualCost: 400000,
    level: 2,
    trustBonus: 10,
    upperBandBonus: 18,
    headcountRelief: 3,
    primeLevel4Relief: 1,
    applicantRollBonus: 15,
    leakChancePercent: 25,
    leakDamagePercent: 35,
  );

  const PublicDemoCertKind({
    required this.label,
    required this.fullName,
    required this.applyCost,
    required this.reviewMonths,
    required this.annualCost,
    required this.level,
    required this.trustBonus,
    required this.upperBandBonus,
    required this.headcountRelief,
    required this.primeLevel4Relief,
    required this.applicantRollBonus,
    required this.leakChancePercent,
    required this.leakDamagePercent,
  });

  final String label;
  final String fullName;

  /// 申請した月の締めで払う費用（円）.
  final int applyCost;

  /// 審査の月数（申請の翌月から。そのあいだ毎月、行動が1回減る）.
  final int reviewMonths;

  /// 取得した月から12か月ごとに、その月の締めで払う維持費（円）.
  final int annualCost;

  /// 1＝Pマーク、2＝ISMS.
  final int level;

  /// すべての客先面談の合格見込みに足す点（取引先の信頼）.
  final int trustBonus;

  /// 上位の帯（上位・信頼の案件など）の面談に、さらに足す点.
  final int upperBandBonus;

  /// 上位の単価帯・直契約の入場条件の「エンジニア人数」を、この人数ぶん
  /// 少ないものとして数える（条件の緩和）.
  final int headcountRelief;

  /// 直契約（プライム帯）に必要なLv4の人数を、この人数ぶん少ないものとして数える.
  final int primeLevel4Relief;

  /// 求人の応募人数の抽選に足す点（応募が少し増える）.
  final int applicantRollBonus;

  /// 情報漏洩・端末紛失が起きる確率は、この％になる.
  final int leakChancePercent;

  /// 情報漏洩・端末紛失の費用と評判の下がりは、この％になる.
  final int leakDamagePercent;

  /// 画面に出す効果の一行.
  String get effectLabel => switch (this) {
    pmark => '面談の合格見込み+6点（上位帯の案件は+16点）・上位の単価帯に入りやすい・情報漏洩が起きる確率は半分・求人の応募が増えやすい',
    isms =>
      '面談の合格見込み+10点（上位帯の案件は+28点）・直契約と上位帯にさらに入りやすい・情報漏洩が起きる確率は4分の1・求人の応募がさらに増えやすい',
  };

  static PublicDemoCertKind? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 取得の状態の読み方（[PublicDemoManagementState.privacyValue] から）.
///
/// 申請した月 m に、申請費用を m の締めで払う。審査は m+1〜m+審査月数。
/// 審査の最後の月の締めで取得となり、その翌月から効く（維持費は効き始めた
/// 月から12か月ごと）.
class PublicDemoPrivacyCert {
  const PublicDemoPrivacyCert({
    this.applied = const {},
    this.offerAnswered = false,
  });

  static const PublicDemoPrivacyCert empty = PublicDemoPrivacyCert();

  /// 種類の名前 → 申請した月.
  final Map<String, int> applied;

  /// 「Pマーク取得を考える」判断イベントに答えた（申請した・見送った）.
  final bool offerAnswered;

  bool get isEmpty => applied.isEmpty && !offerAnswered;

  int? appliedMonthOf(PublicDemoCertKind kind) => applied[kind.name];

  /// [kind] が効き始める月（申請していなければ null）.
  int? effectiveMonthOf(PublicDemoCertKind kind) {
    final at = appliedMonthOf(kind);
    return at == null ? null : at + kind.reviewMonths + 1;
  }

  /// [month] に [kind] が取得済みで効いているか.
  bool holdsIn(PublicDemoCertKind kind, int month) {
    final from = effectiveMonthOf(kind);
    return from != null && month >= from;
  }

  /// [month] に審査中の種類（審査中でなければ null）.
  PublicDemoCertKind? reviewingIn(int month) {
    for (final kind in PublicDemoCertKind.values) {
      final at = appliedMonthOf(kind);
      if (at != null && month > at && month <= at + kind.reviewMonths) {
        return kind;
      }
    }
    return null;
  }

  /// [month] に効いている一番上の種類（なければ null）.
  PublicDemoCertKind? heldIn(int month) {
    if (holdsIn(PublicDemoCertKind.isms, month)) return PublicDemoCertKind.isms;
    if (holdsIn(PublicDemoCertKind.pmark, month)) {
      return PublicDemoCertKind.pmark;
    }
    return null;
  }

  /// [month] の締めで払う費用（申請費用＋維持費）.
  /// ISMSが効いてからは、ISMSの維持費だけを払う（Pマークの分を含む）.
  int costIn(int month) {
    var cost = 0;
    for (final kind in PublicDemoCertKind.values) {
      final at = appliedMonthOf(kind);
      if (at == null) continue;
      if (month == at) cost += kind.applyCost;
      final from = effectiveMonthOf(kind)!;
      if (month > from && (month - from) % 12 == 0) {
        final superseded =
            kind == PublicDemoCertKind.pmark &&
            holdsIn(PublicDemoCertKind.isms, month);
        if (!superseded) cost += kind.annualCost;
      }
    }
    return cost;
  }

  /// 申請に使った費用と維持費の、[month] までの合計.
  int totalCostThrough(int month) {
    var total = 0;
    for (var m = 1; m <= month; m++) {
      total += costIn(m);
    }
    return total;
  }

  PublicDemoPrivacyCert withApplied(PublicDemoCertKind kind, int month) =>
      PublicDemoPrivacyCert(
        applied: Map.unmodifiable({...applied, kind.name: month}),
        offerAnswered: true,
      );

  PublicDemoPrivacyCert withOfferAnswered() =>
      PublicDemoPrivacyCert(applied: applied, offerAnswered: true);

  Map<String, dynamic> toJson() => {
    if (applied.isNotEmpty) 'applied': applied,
    if (offerAnswered) 'offerAnswered': true,
  };

  factory PublicDemoPrivacyCert.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid privacy cert');
    final appliedRaw = raw['applied'];
    final applied = <String, int>{};
    if (appliedRaw != null) {
      if (appliedRaw is! Map) {
        throw const FormatException('Invalid privacy cert applied');
      }
      for (final entry in appliedRaw.entries) {
        final kind = PublicDemoCertKind.fromName(entry.key);
        final month = entry.value;
        if (kind == null || month is! int || month < 4) {
          throw const FormatException('Invalid privacy cert entry');
        }
        applied[kind.name] = month;
      }
    }
    final answered = raw['offerAnswered'];
    if (answered != null && answered is! bool) {
      throw const FormatException('Invalid privacy cert offerAnswered');
    }
    return PublicDemoPrivacyCert(
      applied: Map.unmodifiable(applied),
      offerAnswered: answered == true,
    );
  }
}

/// 取得の効果と申請の条件（[PublicDemoManagementState] と月から求める）.
class PublicDemoPrivacy {
  const PublicDemoPrivacy._();

  /// 判断イベントを出す目安: エンジニア3名以上、または7月以降.
  static const int offerEngineerCount = 3;
  static const int offerMonthOfYear = 7;

  /// 申請できる最初の月（4月は創業の準備で申請できない）.
  static const int firstApplyMonth = 5;

  /// ISMSを申請できる最初の年.
  static const int ismsFirstYear = 2;

  /// 審査中は毎月、行動がこの回数減る.
  static const int reviewActionLoad = 1;

  /// 情報漏洩系トラブルの確率・被害の％（取得していなければ100）.
  static int leakChancePercentIn(PublicDemoManagementState m, int month) =>
      m.privacy.heldIn(month)?.leakChancePercent ?? 100;

  static int leakDamagePercentIn(PublicDemoManagementState m, int month) =>
      m.privacy.heldIn(month)?.leakDamagePercent ?? 100;

  /// すべての客先面談に足す点（取引先の信頼）.
  static int trustBonusIn(PublicDemoManagementState m, int month) =>
      m.privacy.heldIn(month)?.trustBonus ?? 0;

  /// 上位の帯の面談に、さらに足す点.
  static int upperBandBonusIn(PublicDemoManagementState m, int month) =>
      m.privacy.heldIn(month)?.upperBandBonus ?? 0;

  /// 上位の単価帯・直契約の入場条件で、エンジニア人数に足して数える数.
  static int headcountReliefIn(PublicDemoManagementState m, int month) =>
      m.privacy.heldIn(month)?.headcountRelief ?? 0;

  /// 直契約に必要なLv4の人数（取得していると少ない）.
  static int primeLevel4CountIn(PublicDemoManagementState m, int month) =>
      PublicDemoPosition.pmLevel4Count -
      (m.privacy.heldIn(month)?.primeLevel4Relief ?? 0);

  /// 求人の応募人数の抽選に足す点.
  static int applicantRollBonusIn(PublicDemoManagementState m, int month) =>
      m.privacy.heldIn(month)?.applicantRollBonus ?? 0;

  /// [month] の行動の減り（審査中）.
  static int actionLoadIn(PublicDemoManagementState m, int month) =>
      m.privacy.reviewingIn(month) == null ? 0 : reviewActionLoad;

  /// [month] の締めで払う費用.
  static int costIn(PublicDemoManagementState m, int month) =>
      m.privacy.costIn(month);

  /// 取得の状況を一行で（会計・会社情報用）.
  static String statusLabelIn(PublicDemoManagementState m, int month) {
    final held = m.privacy.heldIn(month);
    final reviewing = m.privacy.reviewingIn(month);
    if (reviewing != null) {
      final left =
          m.privacy.appliedMonthOf(reviewing)! + reviewing.reviewMonths - month;
      final base = held == null ? '' : '${held.label}取得済み・';
      return '$base${reviewing.label}の審査中（あと$left回の締めで取得）';
    }
    if (held != null) return '${held.label}取得済み';
    final at = m.privacy.appliedMonthOf(PublicDemoCertKind.pmark);
    if (at != null && month <= at) return 'Pマークを申請した月';
    return '未取得';
  }

  /// 次に維持費を払う月（取得していなければ null）.
  static int? nextMaintenanceMonthAfter(
    PublicDemoManagementState m,
    int month,
  ) {
    final kind = m.privacy.heldIn(month);
    if (kind == null) return null;
    final from = m.privacy.effectiveMonthOf(kind)!;
    var next = from + 12;
    while (next <= month) {
      next += 12;
    }
    return next;
  }

  /// 年の中の月（4〜3）.
  static int monthOfYear(int month) => PublicDemoCalendar.monthOfYear(month);
}
