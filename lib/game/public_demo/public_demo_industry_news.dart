import '../../domain/domain.dart';
import 'public_demo_client_catalog.dart';
import 'public_demo_management_state.dart';
import 'public_demo_month_label.dart';
import 'public_demo_rng.dart';

/// 業界ニュース（Owner決定 2026-12-20）: 月の始まりに1件、業界の出来事が出る.
///
/// 見出し＋一言だけ。景気の波・技術ブーム・法改正・大手の採用強化など13種で、
/// 良いニュース7・悪いニュース6。2か月ごとに「良い1・悪い1」を並べ（順番は
/// シードで決まる）、どの年でもほぼ半々になる.
///
/// 影響は2〜4か月続く（出た月を含む）。画面には「あと何か月」と終わりの月を
/// 出す。影響は重なるときは足す（上限あり）:
/// - 単価: 新しく出る案件の単価（%）。全体、または分野の会社だけ.
/// - 案件数: 取引先ごとの案件が1件増える／減る（分野の会社だけの場合もある）.
/// - 応募者数: 求人の応募人数の抽選に足す点.
/// - 分野の需要: 上の3つを、その分野の取引先（[PublicDemoClientBook
///   .specialtyFieldFor]）に絞ってかける.
///
/// - 客先の通りやすさ: 面談の合格見込み・契約更新・単価交渉（%ポイント。需要が
///   冷えると通りにくい。すでに働いている現場の更新にも効く）.
///
/// 悪いニュースは「対応する」（5万円・その月の締めで払う。行動は使わない）で、
/// 案件数の減りを防ぎ、面談の通りにくさと応募者数の落ち込みを半分にできる。
/// 単価の下落は市況なので防げない.
///
/// 正反対のニュース（景気回復と景気後退など。[PublicDemoNewsKind.contradicts]）
/// は同時に効かせない: 効いている間はその種類を後に回す.
///
/// ニュースの種類・月・効果は (runSeed, 月) だけで決まり、セーブには持たない。
/// セーブに残るのは、どのニュースに対応したか（出た月）だけ.
enum PublicDemoNewsKind {
  // ---- 良いニュース ----
  aiBoom(
    title: 'AIブームで開発の依頼が急増',
    short: 'AIブーム',
    isBad: false,
    duration: 3,
    fields: {Industry.ecommerce, Industry.telecom},
    fieldRatePercent: 10,
    offerDelta: 1,
    chancePoints: 5,
  ),
  recovery(
    title: '景気が上向き、IT投資が戻る',
    short: '景気回復',
    isBad: false,
    duration: 3,
    ratePercent: 4,
    offerDelta: 1,
    applicantRoll: -10,
    chancePoints: 4,
  ),
  lawReform(
    title: '法改正で官公庁・金融の更新が進む',
    short: '法改正',
    isBad: false,
    duration: 3,
    fields: {Industry.publicSector, Industry.finance},
    fieldRatePercent: 9,
    offerDelta: 1,
    chancePoints: 5,
  ),
  dxBoom(
    title: '製造・物流でDX投資が加速',
    short: 'DX投資',
    isBad: false,
    duration: 3,
    fields: {Industry.manufacturing, Industry.logistics},
    fieldRatePercent: 7,
    offerDelta: 1,
    chancePoints: 5,
  ),
  careerBoom(
    title: '転職市場が活況、応募が増える',
    short: '転職ブーム',
    isBad: false,
    duration: 3,
    applicantRoll: 30,
  ),
  healthSubsidy(
    title: '医療DXの補助金で医療の依頼が増える',
    short: '医療DX補助金',
    isBad: false,
    duration: 3,
    fields: {Industry.healthcare},
    fieldRatePercent: 8,
    offerDelta: 1,
    chancePoints: 5,
  ),

  onsiteReturn(
    title: '出社回帰で、常駐の案件が増える',
    short: '常駐回帰',
    isBad: false,
    duration: 3,
    onsiteRatePercent: 8,
  ),

  // ---- 悪いニュース ----
  recession(
    title: '景気後退でIT投資を絞る動き',
    short: '景気後退',
    isBad: true,
    duration: 4,
    ratePercent: -6,
    offerDelta: -1,
    chancePoints: -7,
  ),
  bigHiring(
    title: '大手が採用を強化、人材の取り合いに',
    short: '大手の採用強化',
    isBad: true,
    duration: 3,
    applicantRoll: -30,
  ),
  financeRegulation(
    title: '金融の規制強化で案件が凍結',
    short: '金融規制',
    isBad: true,
    duration: 3,
    fields: {Industry.finance},
    fieldRatePercent: -7,
    offerDelta: -1,
    chancePoints: -10,
  ),
  aiReplace(
    title: 'AIで定型の開発が置き換わる',
    short: 'AI置き換え',
    isBad: true,
    duration: 3,
    fields: {Industry.ecommerce, Industry.telecom},
    fieldRatePercent: -8,
    offerDelta: -1,
    applicantRoll: -10,
    chancePoints: -8,
  ),
  logisticsCrunch(
    title: '物流・製造が設備投資を先送り',
    short: '投資の先送り',
    isBad: true,
    duration: 3,
    fields: {Industry.manufacturing, Industry.logistics},
    fieldRatePercent: -7,
    offerDelta: -1,
    chancePoints: -8,
  ),
  budgetFreeze(
    title: '官公庁・医療の予算が凍結',
    short: '予算凍結',
    isBad: true,
    duration: 2,
    fields: {Industry.publicSector, Industry.healthcare},
    fieldRatePercent: -7,
    offerDelta: -1,
    chancePoints: -10,
  );

  const PublicDemoNewsKind({
    required this.title,
    required this.short,
    required this.isBad,
    required this.duration,
    this.fields = const {},
    this.ratePercent = 0,
    this.fieldRatePercent = 0,
    this.offerDelta = 0,
    this.applicantRoll = 0,
    this.chancePoints = 0,
    this.onsiteRatePercent = 0,
  });

  /// 見出し.
  final String title;

  /// 画面の1行に入れる短い名前.
  final String short;
  final bool isBad;

  /// 影響が続く月数（出た月を含む）.
  final int duration;

  /// 分野の需要が動く分野（空なら分野は関係しない）.
  final Set<Industry> fields;

  /// 全体の単価（%）.
  final int ratePercent;

  /// [fields] の会社の単価（%）.
  final int fieldRatePercent;

  /// 案件数: 取引先ごとに ±1件。[fields] があればその分野の会社だけ、なければ
  /// 全ての会社.
  final int offerDelta;

  /// 求人の応募人数の抽選に足す点.
  final int applicantRoll;

  /// 客先の面談・契約更新・単価交渉の通りやすさ（%ポイント）: [fields] があれば
  /// その分野の会社だけ、なければ全ての会社。需要が冷えると客先が慎重になり、
  /// 熱いと通りやすい.
  final int chancePoints;

  /// 市場の常駐化（2026-12-24）: 完全常駐の案件の単価（%）.
  final int onsiteRatePercent;

  bool affects(Industry field) => fields.isEmpty || fields.contains(field);

  /// 見出しが正反対で、同時に効いていると矛盾する組（良い・悪い）.
  static const List<(PublicDemoNewsKind, PublicDemoNewsKind)> _opposites = [
    (recovery, recession),
    (aiBoom, aiReplace),
    (dxBoom, logisticsCrunch),
    (healthSubsidy, budgetFreeze),
    (lawReform, financeRegulation),
    (lawReform, budgetFreeze),
    (careerBoom, bigHiring),
  ];

  /// [other] と正反対か.
  bool contradicts(PublicDemoNewsKind other) => _opposites.any(
    (pair) =>
        (pair.$1 == this && pair.$2 == other) ||
        (pair.$2 == this && pair.$1 == other),
  );

  /// 対応できる（悪いニュースで、防げる効きがある）.
  bool get canRespond =>
      isBad && (offerDelta != 0 || applicantRoll != 0 || chancePoints != 0);

  /// 一言: 何に効くか（見出しの下に出す）.
  String get effectLine {
    final fieldNames = [
      for (final f in fields) PublicDemoCompanyCatalog.fieldLabel(f),
    ].join('・');
    final scope = fieldNames.isEmpty ? '全体' : fieldNames;
    return [
      if (ratePercent != 0) '単価${_signed(ratePercent)}%（全体）',
      if (onsiteRatePercent != 0) '完全常駐の単価${_signed(onsiteRatePercent)}%',
      if (fieldRatePercent != 0) '$scopeの単価${_signed(fieldRatePercent)}%',
      if (offerDelta != 0) '$scopeの案件${_signed(offerDelta)}件',
      if (chancePoints != 0) '$scopeの面談${_signed(chancePoints)}点',
      if (applicantRoll != 0) '応募${applicantRoll > 0 ? '増' : '減'}',
    ].join('・');
  }

  /// ホームの1行に入れる短い効き（例: 「EC・小売・通信 単価+7%・案件+1」）.
  String get brief {
    final names = [
      for (final f in fields) PublicDemoCompanyCatalog.fieldLabel(f),
    ].join('・');
    return [
      if (ratePercent != 0) '単価${_signed(ratePercent)}%',
      if (onsiteRatePercent != 0) '完全常駐 単価${_signed(onsiteRatePercent)}%',
      if (fieldRatePercent != 0) '$names 単価${_signed(fieldRatePercent)}%',
      if (offerDelta != 0) '案件${_signed(offerDelta)}',
      if (chancePoints != 0) '面談${_signed(chancePoints)}',
      if (applicantRoll != 0) '応募${applicantRoll > 0 ? '増' : '減'}',
    ].join('・');
  }

  static String _signed(int v) => v > 0 ? '+$v' : '$v';

  static PublicDemoNewsKind? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;

  static final List<PublicDemoNewsKind> good = [
    for (final k in values)
      if (!k.isBad) k,
  ];
  static final List<PublicDemoNewsKind> bad = [
    for (final k in values)
      if (k.isBad) k,
  ];
}

/// 出ているニュース1件（種類と、出た月）.
class PublicDemoNewsItem {
  const PublicDemoNewsItem({required this.kind, required this.startMonth});

  final PublicDemoNewsKind kind;
  final int startMonth;

  /// 影響が最後に効く月.
  int get lastMonth => startMonth + kind.duration - 1;

  /// [month] を含めて、あと何か月効くか（0なら終わっている）.
  int monthsLeftIn(int month) =>
      month > lastMonth || month < startMonth ? 0 : lastMonth - month + 1;

  bool activeIn(int month) => monthsLeftIn(month) > 0;

  /// 「あと3か月（〜7月）」.
  String remainingLabel(int month) {
    final left = monthsLeftIn(month);
    if (left <= 1) return '今月まで';
    return 'あと$leftか月（〜${publicDemoMonthLabel(lastMonth)}）';
  }
}

/// 対応した月の記録（[PublicDemoManagementState.industryNews]）.
class PublicDemoNewsLog {
  const PublicDemoNewsLog({this.responded = const []});

  static const PublicDemoNewsLog empty = PublicDemoNewsLog();

  /// 対応したニュースの出た月.
  final List<int> responded;

  bool get isEmpty => responded.isEmpty;

  bool hasResponded(int startMonth) => responded.contains(startMonth);

  PublicDemoNewsLog withResponded(int startMonth) => hasResponded(startMonth)
      ? this
      : PublicDemoNewsLog(responded: [...responded, startMonth]..sort());

  Map<String, dynamic> toJson() => {'responded': responded};

  factory PublicDemoNewsLog.fromJson(Map<dynamic, dynamic> json) {
    final raw = json['responded'];
    if (raw is! List || raw.any((m) => m is! int || m < 1 || m > 1000)) {
      throw const FormatException('Invalid industry news');
    }
    return PublicDemoNewsLog(
      responded: List.unmodifiable({...raw.cast<int>()}.toList()..sort()),
    );
  }
}

class PublicDemoIndustryNews {
  const PublicDemoIndustryNews._();

  /// 最初のニュースが出る月（4月は最初の案内で手一杯なので、5月から）.
  static const int firstMonth = 5;

  /// 対応の費用（その月の締めで払う。行動は使わない）.
  static const int responseCost = 50000;

  /// 重なったときの上限.
  static const int maxRatePercent = 18;
  static const int minRatePercent = -15;
  static const int maxApplicantRoll = 35;
  static const int maxChancePoints = 12;

  /// [month] に出るニュース（5月より前は null）.
  static PublicDemoNewsItem? startingIn(int runSeed, int month) {
    if (month < firstMonth) return null;
    return _scheduleUntil(runSeed, month)[month - firstMonth];
  }

  /// [runSeed] の5月から [month] まで（それ以上あることもある）のニュース。
  /// 前の月に何が効いているかで次の種類が変わるので、順番に決める.
  static List<PublicDemoNewsItem> _scheduleUntil(int runSeed, int month) {
    final cached = _schedules[runSeed];
    if (cached != null && cached.length > month - firstMonth) return cached;
    final items = <PublicDemoNewsItem>[];
    // 側（良い・悪い）ごとの、今の一巡でまだ出ていない種類（並び順）.
    final remaining = <bool, List<PublicDemoNewsKind>>{true: [], false: []};
    final cycle = <bool, int>{true: 0, false: 0};
    for (var m = firstMonth; m <= month; m++) {
      final block = (m - firstMonth) ~/ 2;
      final first = (m - firstMonth) % 2 == 0;
      final goodFirst = PublicDemoRng.random(
        runSeed: runSeed,
        month: 0,
        namespace: PublicDemoRngNamespace.industryNews,
        identifier: 'order:$block',
      ).nextBool();
      final isGood = first == goodFirst;
      final pool = isGood ? PublicDemoNewsKind.good : PublicDemoNewsKind.bad;
      final left = remaining[isGood]!;
      // 全件を一巡するまで同じ種類は出ない（巡るごとに並びを入れ替える）.
      if (left.isEmpty) {
        final order = [for (var i = 0; i < pool.length; i++) i]
          ..shuffle(
            PublicDemoRng.random(
              runSeed: runSeed,
              month: 0,
              namespace: PublicDemoRngNamespace.industryNews,
              identifier: '${isGood ? 'good' : 'bad'}:${cycle[isGood]}',
            ),
          );
        left.addAll([for (final i in order) pool[i]]);
        cycle[isGood] = cycle[isGood]! + 1;
      }
      bool fits(PublicDemoNewsKind kind) => !items.any(
        (item) => item.activeIn(m) && item.kind.contradicts(kind),
      );
      // 一巡の残りが全部正反対なら、その月だけ一巡の外から出す（残りは後で）.
      final kind =
          left.where(fits).firstOrNull ??
          pool.firstWhere(
            (k) => fits(k) && !items.any((i) => i.activeIn(m) && i.kind == k),
            orElse: () => left.first,
          );
      left.remove(kind);
      items.add(PublicDemoNewsItem(kind: kind, startMonth: m));
    }
    if (_schedules.length >= _maxCachedSchedules) _schedules.clear();
    _schedules[runSeed] = items;
    return items;
  }

  static final Map<int, List<PublicDemoNewsItem>> _schedules = {};
  static const int _maxCachedSchedules = 32;

  /// [month] に効いているニュース（新しい順）.
  static List<PublicDemoNewsItem> activeIn(int runSeed, int month) {
    final longest = PublicDemoNewsKind.values
        .map((k) => k.duration)
        .reduce((a, b) => a > b ? a : b);
    return [
      for (var m = month; m > month - longest; m--)
        if (startingIn(runSeed, m) case final item?)
          if (item.activeIn(month)) item,
    ];
  }

  static bool _eased(PublicDemoNewsLog log, PublicDemoNewsItem item) =>
      item.kind.isBad && log.hasResponded(item.startMonth);

  /// 新しく出る案件の単価にかける%（会社の分野 [field] で変わる）.
  /// 対応では防げない（市況）ので、セーブがなくても決まる.
  static int ratePercentFor({
    required int runSeed,
    required int month,
    required Industry field,
  }) {
    var sum = 0;
    for (final item in activeIn(runSeed, month)) {
      sum += item.kind.ratePercent;
      if (item.kind.fields.contains(field)) sum += item.kind.fieldRatePercent;
    }
    return sum.clamp(minRatePercent, maxRatePercent);
  }

  /// 完全常駐の案件の単価にだけ足す%（常駐回帰のニュース）.
  static int onsiteRatePercentFor({required int runSeed, required int month}) {
    var sum = 0;
    for (final item in activeIn(runSeed, month)) {
      sum += item.kind.onsiteRatePercent;
    }
    return sum;
  }

  /// 取引先ごとの案件数の増減（-1・0・+1）。対応済みの悪いニュースは外す.
  static int offerDeltaFor({
    required int runSeed,
    required int month,
    required Industry field,
    PublicDemoNewsLog log = PublicDemoNewsLog.empty,
  }) {
    var sum = 0;
    for (final item in activeIn(runSeed, month)) {
      if (item.kind.offerDelta == 0 || !item.kind.affects(field)) continue;
      if (_eased(log, item)) continue;
      sum += item.kind.offerDelta;
    }
    return sum.clamp(-1, 1);
  }

  /// 客先の面談の合格見込みに足す点（会社の分野 [field] で変わる）。対応済みの
  /// 悪いニュースは半分.
  static int chanceBonusFor({
    required int runSeed,
    required int month,
    required Industry field,
    PublicDemoNewsLog log = PublicDemoNewsLog.empty,
  }) {
    var sum = 0;
    for (final item in activeIn(runSeed, month)) {
      final points = item.kind.chancePoints;
      if (points == 0 || !item.kind.affects(field)) continue;
      sum += _eased(log, item) ? (points / 2).truncate() : points;
    }
    return sum.clamp(-maxChancePoints, maxChancePoints);
  }

  /// 状態から読む入口（取引先 [clientId] の面談の合格見込みに足す点）.
  static int chanceBonusIn(
    PublicDemoManagementState m,
    int runSeed,
    int month,
    Industry field,
  ) => chanceBonusFor(
    runSeed: runSeed,
    month: month,
    field: field,
    log: m.industryNews,
  );

  /// 求人の応募人数の抽選に足す点。対応済みの悪いニュースは半分.
  static int applicantRollFor({
    required int runSeed,
    required int month,
    PublicDemoNewsLog log = PublicDemoNewsLog.empty,
  }) {
    var sum = 0;
    for (final item in activeIn(runSeed, month)) {
      final roll = item.kind.applicantRoll;
      sum += _eased(log, item) ? (roll / 2).truncate() : roll;
    }
    return sum.clamp(-maxApplicantRoll, maxApplicantRoll);
  }

  /// 状態から読む入口（応募の抽選に足す点）.
  static int applicantRollIn(
    PublicDemoManagementState m,
    int runSeed,
    int month,
  ) => applicantRollFor(runSeed: runSeed, month: month, log: m.industryNews);

  /// このニュースに今、対応できるか（月・対応済みの確認）.
  static bool canRespondTo(
    PublicDemoNewsItem item,
    int month,
    PublicDemoNewsLog log,
  ) =>
      item.kind.canRespond &&
      item.activeIn(month) &&
      !log.hasResponded(item.startMonth);

  /// 5月より前（ニュースがまだない月）に、ホームに出す案内.
  static const String notYetLine = '業界ニュースは5月から';

  /// 単価を [percent]% 動かす（1万円単位）.
  static int adjustRate(int rate, int percent) => percent == 0
      ? rate
      : ((rate * (100 + percent) / 100) / 10000).round() * 10000;
}
