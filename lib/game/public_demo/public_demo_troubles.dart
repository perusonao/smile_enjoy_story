import 'public_demo_employee_traits.dart';
import 'public_demo_rng.dart';

/// トラブルイベント（Owner決定 2026-12-18）.
///
/// 社員が起こす問題を、判断待ちに出して対応を選ぶ。7系統・11種.
///
/// - セキュリティインシデント（情報漏洩・端末紛失）: 取引先の信頼度と会社の
///   評判が下がる。対応には行動とお金がかかる。セキュリティ研修を受けて
///   おくと、起きにくく、起きても被害が小さい.
/// - 酒のトラブル（酒席での失言・二日酔いの遅刻欠勤）: 注意する／飲み会を
///   控えさせる／放置する.
/// - 金銭トラブル（前借りの相談・借金の差し押さえ・客先との貸し借り）:
///   立て替えるか、本人に任せるか.
/// - 勤怠不良・客先トラブル・副業バレ・SNS炎上.
///
/// 素行・勤怠が低い人ほど起きやすい。頻度は低めだが少し多め（2026-12-21）で、
/// 同じ人は3か月に1回、月の件数は人数が多いほど増える（1〜3件）。対応を
/// 誤る（放置する・安く済ませる）と取引先の信頼度が下がり、底（初取引）を
/// 割ると、その取引先に参画している全員の契約が終わる。きちんと対応すれば
/// 避けられる形にし、防げない理不尽な発生にはしない.
enum PublicDemoTroubleCategory {
  security('セキュリティ'),
  alcohol('酒'),
  money('お金'),
  attendance('勤怠'),
  client('客先'),
  sideJob('副業'),
  sns('SNS');

  const PublicDemoTroubleCategory(this.label);

  final String label;
}

/// 対応の質. 質で取引先の信頼度の下がり方が決まる.
enum PublicDemoTroubleQuality { good, fair, poor }

/// 本人のどの特性が低いと起きやすいか.
enum PublicDemoTroubleTrigger { conduct, attendance }

enum PublicDemoTroubleKind {
  dataLeak(
    PublicDemoTroubleCategory.security,
    '情報漏洩',
    PublicDemoTroubleTrigger.conduct,
    onSite: true,
    major: true,
    bp: [60, 20, 0],
    story: '客先の資料を私用のメールに送っていたことが分かった',
  ),
  lostDevice(
    PublicDemoTroubleCategory.security,
    '端末紛失',
    PublicDemoTroubleTrigger.conduct,
    onSite: true,
    major: true,
    bp: [60, 20, 5],
    story: '客先から預かったPCを電車に置き忘れた',
  ),
  alcoholSlip(
    PublicDemoTroubleCategory.alcohol,
    '酒席での失言',
    PublicDemoTroubleTrigger.conduct,
    onSite: true,
    major: false,
    bp: [90, 20, 0],
    story: '客先との飲み会で、酔って失礼なことを言った',
  ),
  alcoholAbsence(
    PublicDemoTroubleCategory.alcohol,
    '二日酔いの遅刻・欠勤',
    PublicDemoTroubleTrigger.attendance,
    onSite: true,
    major: false,
    bp: [90, 20, 0],
    story: '飲みすぎで、朝の定例に遅れ、そのまま休んだ',
  ),
  advanceRequest(
    PublicDemoTroubleCategory.money,
    '前借りの相談',
    PublicDemoTroubleTrigger.conduct,
    onSite: false,
    major: false,
    bp: [60, 20, 0],
    story: '「今月ピンチで、給料を前借りさせてほしい」と言ってきた',
  ),
  garnishment(
    PublicDemoTroubleCategory.money,
    '借金の差し押さえ',
    PublicDemoTroubleTrigger.conduct,
    onSite: false,
    major: false,
    bp: [30, 10, 0],
    story: '給与の差し押さえ通知が会社に届いた',
  ),
  clientLending(
    PublicDemoTroubleCategory.money,
    '客先との貸し借り',
    PublicDemoTroubleTrigger.conduct,
    onSite: true,
    major: true,
    bp: [50, 10, 0],
    story: '現場の担当者からお金を借りていたことが分かった',
  ),
  absenteeism(
    PublicDemoTroubleCategory.attendance,
    '勤怠不良',
    PublicDemoTroubleTrigger.attendance,
    onSite: false,
    major: false,
    bp: [150, 30, 0],
    story: '無断の遅刻・欠勤が続いている',
  ),
  clientDispute(
    PublicDemoTroubleCategory.client,
    '客先トラブル',
    PublicDemoTroubleTrigger.conduct,
    onSite: true,
    major: true,
    bp: [70, 20, 0],
    story: '現場の担当者と口論になり、客先から苦情が来た',
  ),
  sideJobExposed(
    PublicDemoTroubleCategory.sideJob,
    '副業バレ',
    PublicDemoTroubleTrigger.conduct,
    onSite: false,
    major: false,
    bp: [60, 20, 0],
    story: '就業規則で禁じている副業をしていることが分かった',
  ),
  snsFlame(
    PublicDemoTroubleCategory.sns,
    'SNS炎上',
    PublicDemoTroubleTrigger.conduct,
    onSite: false,
    major: true,
    bp: [60, 20, 0],
    story: '現場の愚痴をSNSに書いて、拡散してしまった',
  );

  const PublicDemoTroubleKind(
    this.category,
    this.label,
    this.trigger, {
    required this.onSite,
    required this.major,
    required this.bp,
    required this.story,
  });

  final PublicDemoTroubleCategory category;
  final String label;
  final PublicDemoTroubleTrigger trigger;

  /// 参画中の人にだけ起きる（現場に関わる出来事）.
  final bool onSite;

  /// 重い出来事. 対応を誤ると取引先の信頼度が2段、安く済ませても1段下がる
  /// （軽い出来事は誤っても1段、安く済ませれば下がらない）.
  final bool major;

  /// 起きる確率（1万分率）。低い・中・高い人ごと.
  final List<int> bp;

  /// 判断シートの状況の一文.
  final String story;

  bool get isSecurity => category == PublicDemoTroubleCategory.security;

  bool get isAlcohol => category == PublicDemoTroubleCategory.alcohol;

  /// 取引先の信頼度に響く（現場の出来事か、現場が絡みうる出来事）.
  bool get touchesClient => onSite || this == snsFlame;

  static PublicDemoTroubleKind? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;

  /// 選べる対応（最大3つ。上から質のよい順）.
  List<PublicDemoTroubleResponse> get responses => switch (this) {
    dataLeak => const [
      PublicDemoTroubleResponse(
        id: 'apologize',
        label: '調査して謝罪に出向く',
        quality: PublicDemoTroubleQuality.good,
        usesAction: true,
        cash: 200000,
        satisfaction: -5,
        reputation: -1,
      ),
      PublicDemoTroubleResponse(
        id: 'compensate',
        label: '見舞金で収める',
        quality: PublicDemoTroubleQuality.fair,
        cash: 400000,
        satisfaction: -3,
        reputation: -2,
      ),
      PublicDemoTroubleResponse.leave(
        label: '様子を見る',
        satisfaction: -5,
        reputation: -5,
      ),
    ],
    lostDevice => const [
      PublicDemoTroubleResponse(
        id: 'lock',
        label: '紛失届を出して遠隔ロック',
        quality: PublicDemoTroubleQuality.good,
        usesAction: true,
        cash: 50000,
        satisfaction: -2,
      ),
      PublicDemoTroubleResponse(
        id: 'search',
        label: '本人に探させる',
        quality: PublicDemoTroubleQuality.fair,
        satisfaction: -4,
        reputation: -1,
      ),
      PublicDemoTroubleResponse.leave(
        label: '様子を見る',
        satisfaction: -4,
        reputation: -3,
      ),
    ],
    alcoholSlip => const [
      PublicDemoTroubleResponse(
        id: 'warn',
        label: '注意する',
        quality: PublicDemoTroubleQuality.good,
        satisfaction: -3,
      ),
      PublicDemoTroubleResponse(
        id: 'refrain',
        label: '飲み会を控えさせる',
        quality: PublicDemoTroubleQuality.fair,
        satisfaction: -5,
        relation: -5,
        restrains: true,
      ),
      PublicDemoTroubleResponse.leave(
        label: '放置する',
        reputation: -2,
        relation: -8,
      ),
    ],
    alcoholAbsence => const [
      PublicDemoTroubleResponse(
        id: 'warn',
        label: '注意する',
        quality: PublicDemoTroubleQuality.good,
        satisfaction: -3,
      ),
      PublicDemoTroubleResponse(
        id: 'refrain',
        label: '飲み会を控えさせる',
        quality: PublicDemoTroubleQuality.fair,
        satisfaction: -4,
        relation: -3,
        restrains: true,
      ),
      PublicDemoTroubleResponse.leave(
        label: '放置する',
        reputation: -1,
        relation: -8,
        attendanceIssue: true,
      ),
    ],
    advanceRequest => const [
      PublicDemoTroubleResponse(
        id: 'advance',
        label: '立て替える（前借りに応じる）',
        quality: PublicDemoTroubleQuality.good,
        cash: 100000,
        repaidNextMonth: 100000,
        satisfaction: 8,
      ),
      PublicDemoTroubleResponse(
        id: 'selfPay',
        label: '本人に任せる（断る）',
        quality: PublicDemoTroubleQuality.fair,
        satisfaction: -5,
        debtRisk: true,
      ),
    ],
    garnishment => const [
      PublicDemoTroubleResponse(
        id: 'cover',
        label: '債務を立て替える',
        quality: PublicDemoTroubleQuality.good,
        cash: 200000,
        satisfaction: 10,
      ),
      PublicDemoTroubleResponse(
        id: 'selfPay',
        label: '本人に任せる',
        quality: PublicDemoTroubleQuality.fair,
        satisfaction: -10,
        reputation: -1,
        attendanceIssue: true,
      ),
    ],
    clientLending => const [
      PublicDemoTroubleResponse(
        id: 'settle',
        label: '立て替えて精算し、謝罪する',
        quality: PublicDemoTroubleQuality.good,
        cash: 100000,
        satisfaction: -3,
      ),
      PublicDemoTroubleResponse(
        id: 'selfPay',
        label: '本人に任せる',
        quality: PublicDemoTroubleQuality.fair,
        satisfaction: -5,
        reputation: -1,
      ),
      PublicDemoTroubleResponse.leave(
        label: '様子を見る',
        satisfaction: -5,
        reputation: -3,
      ),
    ],
    absenteeism => const [
      PublicDemoTroubleResponse(
        id: 'talk',
        label: '面談で注意する',
        quality: PublicDemoTroubleQuality.good,
        satisfaction: -2,
        warns: true,
      ),
      PublicDemoTroubleResponse(
        id: 'watch',
        label: '様子を見る',
        quality: PublicDemoTroubleQuality.fair,
        relation: -5,
        attendanceIssue: true,
      ),
    ],
    clientDispute => const [
      PublicDemoTroubleResponse(
        id: 'apologize',
        label: '謝罪に出向く',
        quality: PublicDemoTroubleQuality.good,
        cash: 30000,
        satisfaction: -2,
      ),
      PublicDemoTroubleResponse(
        id: 'selfPay',
        label: '本人に任せる',
        quality: PublicDemoTroubleQuality.fair,
        satisfaction: -3,
        relation: -8,
      ),
      PublicDemoTroubleResponse.leave(
        label: '様子を見る',
        satisfaction: -3,
        reputation: -3,
      ),
    ],
    sideJobExposed => const [
      PublicDemoTroubleResponse(
        id: 'permit',
        label: '届け出させて認める',
        quality: PublicDemoTroubleQuality.good,
        satisfaction: 4,
        attendanceIssue: true,
        declares: true,
      ),
      PublicDemoTroubleResponse(
        id: 'ban',
        label: '禁止して注意する',
        quality: PublicDemoTroubleQuality.good,
        satisfaction: -6,
        declares: true,
      ),
      PublicDemoTroubleResponse.leave(
        label: '放置する',
        satisfaction: -3,
        reputation: -2,
        attendanceIssue: true,
      ),
    ],
    snsFlame => const [
      PublicDemoTroubleResponse(
        id: 'statement',
        label: '謝罪文を出す',
        quality: PublicDemoTroubleQuality.good,
        cash: 100000,
        satisfaction: -3,
        reputation: -1,
      ),
      PublicDemoTroubleResponse(
        id: 'delete',
        label: '投稿を消させて注意する',
        quality: PublicDemoTroubleQuality.fair,
        satisfaction: -4,
        reputation: -3,
      ),
      PublicDemoTroubleResponse.leave(
        label: '様子を見る',
        satisfaction: -2,
        reputation: -8,
      ),
    ],
  };

  /// 選ばずに締めたときの対応（選べる対応に「放置」があればそれ）.
  PublicDemoTroubleResponse get unanswered {
    final leave = responses
        .where((r) => r.quality == PublicDemoTroubleQuality.poor)
        .firstOrNull;
    if (leave != null) return leave;
    return switch (this) {
      advanceRequest => const PublicDemoTroubleResponse.leave(
        label: '放っておいた',
        satisfaction: -8,
        debtRisk: true,
      ),
      garnishment => const PublicDemoTroubleResponse.leave(
        label: '放っておいた',
        satisfaction: -14,
        reputation: -2,
        attendanceIssue: true,
        forcesWarning: true,
      ),
      _ => const PublicDemoTroubleResponse.leave(
        label: '放っておいた',
        reputation: -1,
        relation: -8,
        attendanceIssue: true,
      ),
    };
  }

  PublicDemoTroubleResponse? responseFor(String? id) =>
      responses.where((r) => r.id == id).firstOrNull;
}

/// 対応1つ分. 行動とお金は答えた時点で払い、そのほかは月末の締めで効く.
class PublicDemoTroubleResponse {
  const PublicDemoTroubleResponse({
    required this.id,
    required this.label,
    required this.quality,
    this.usesAction = false,
    this.cash = 0,
    this.repaidNextMonth = 0,
    this.satisfaction = 0,
    this.reputation = 0,
    this.relation = 0,
    this.attendanceIssue = false,
    this.restrains = false,
    this.debtRisk = false,
    this.warns = false,
    this.declares = false,
    this.forcesWarning = false,
  });

  /// 「放置する」「様子を見る」「放っておいた」.
  const PublicDemoTroubleResponse.leave({
    required this.label,
    this.satisfaction = 0,
    this.reputation = 0,
    this.relation = 0,
    this.attendanceIssue = false,
    this.debtRisk = false,
    this.forcesWarning = false,
  }) : id = leaveId,
       quality = PublicDemoTroubleQuality.poor,
       usesAction = false,
       cash = 0,
       repaidNextMonth = 0,
       restrains = false,
       warns = false,
       declares = false;

  static const String leaveId = 'leave';

  final String id;
  final String label;
  final PublicDemoTroubleQuality quality;

  /// 行動を1つ使う.
  final bool usesAction;

  /// 会社が払うお金（円）。その月の締めで精算する.
  final int cash;

  /// 立て替えたお金が、翌月の締めで戻る分.
  final int repaidNextMonth;

  /// 本人の満足度（月末に効く）.
  final int satisfaction;

  /// 会社の評判（月末に効く。マイナスが下がる）.
  final int reputation;

  /// 本人が参画している契約の、客先との関係.
  final int relation;

  /// 勤怠の問題として、案件面談に響く（2か月）.
  final bool attendanceIssue;

  /// 飲み会を控えさせた（酒のトラブルが起きにくくなる）.
  final bool restrains;

  /// 本人任せにした借金が、あとで差し押さえになりやすくなる.
  final bool debtRisk;

  /// 注意した（勤怠の問題が起きにくくなる）.
  final bool warns;

  /// 副業の扱いを決めた（もう同じ問題は起きない）.
  final bool declares;

  /// 退職の予兆が出る.
  final bool forcesWarning;

  bool get isLeave => id == leaveId;
}

/// 起きたトラブル1件. [month] のうちに対応を選ぶ（結果はその月の締めで出る）.
class PublicDemoTrouble {
  const PublicDemoTrouble({
    required this.engineerId,
    required this.kind,
    required this.month,
    this.responseId,
  });

  final String engineerId;
  final PublicDemoTroubleKind kind;
  final int month;

  /// 選んだ対応（選んでいなければ null）.
  final String? responseId;

  bool get answered => responseId != null;

  PublicDemoTroubleResponse get response =>
      kind.responseFor(responseId) ?? kind.unanswered;

  PublicDemoTrouble withResponse(String id) => PublicDemoTrouble(
    engineerId: engineerId,
    kind: kind,
    month: month,
    responseId: id,
  );

  Map<String, dynamic> toJson() => {
    'engineerId': engineerId,
    'kind': kind.name,
    'month': month,
    if (responseId != null) 'response': responseId,
  };

  factory PublicDemoTrouble.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid trouble');
    final id = raw['engineerId'];
    final kind = PublicDemoTroubleKind.fromName(raw['kind']);
    final month = raw['month'];
    final response = raw['response'];
    if (id is! String ||
        kind == null ||
        month is! int ||
        (response != null &&
            (response is! String || kind.responseFor(response) == null))) {
      throw const FormatException('Invalid trouble');
    }
    return PublicDemoTrouble(
      engineerId: id,
      kind: kind,
      month: month,
      responseId: response as String?,
    );
  }
}

/// 月末にトラブル1件が決める結果.
class PublicDemoTroubleOutcome {
  const PublicDemoTroubleOutcome({
    required this.response,
    required this.trustDrop,
    required this.reputation,
    required this.satisfaction,
    required this.relation,
  });

  final PublicDemoTroubleResponse response;

  /// 取引先の信頼度が下がる段数（0〜2）.
  final int trustDrop;
  final int reputation;
  final int satisfaction;
  final int relation;
}

/// トラブルの帳簿. 中身があるときだけセーブに書く（前のセーブは1バイトも
/// 変わらない）.
class PublicDemoTroubles {
  const PublicDemoTroubles({
    this.items = const [],
    this.lastMonths = const {},
    this.marks = const {},
    this.trainedMonth,
    this.lastSecurityMonth,
  });

  static const PublicDemoTroubles empty = PublicDemoTroubles();

  // ---- 数値（仕様外で決めた値。PR本文に書く） ----

  /// 同じ人に次のトラブルが起きるまで、あけるべき月数.
  /// （Owner決定 2026-12-21: 5か月→3か月に短くした）.
  static const int cooldownMonths = 3;

  /// 起きる確率にかける倍率（％）。Owner決定 2026-12-21: 少し多めに（1.4倍）.
  static const int chanceScalePercent = 140;

  /// 1か月に出るトラブルの上限. 人数が多いほど増える（10人未満は1件、
  /// 10人以上は2件、25人以上は3件）.
  static int monthlyCap(int headcount) =>
      headcount >= 25 ? 3 : (headcount >= 10 ? 2 : 1);

  /// 起きた月の翌月から、このあいだは「対応した印」が効く.
  static const int markMonths = 6;

  /// セキュリティ研修の費用.
  static const int trainingCost = 150000;

  /// セキュリティ研修が効く月数（受けた月の翌月から）.
  static const int trainingMonths = 12;

  /// 研修を受けていると、セキュリティのトラブルが起きる確率はこの％になる.
  static const int trainedChancePercent = 30;

  /// 研修を受けていると、セキュリティのトラブルの費用・評判の下がりは
  /// この％になる.
  static const int trainedDamagePercent = 50;

  /// セキュリティのトラブルのあと、この月数は研修を勧める.
  static const int trainingOfferAfterIncidentMonths = 3;

  /// 起きた印の種類.
  static const String markRestrain = 'restrain';
  static const String markDebt = 'debt';
  static const String markWarned = 'warned';
  static const String markDeclared = 'declared';

  /// 今月（と来月）のトラブル.
  final List<PublicDemoTrouble> items;

  /// 社員id → 最後にトラブルが起きた月.
  final Map<String, int> lastMonths;

  /// '<印>:<社員id>' → 印をつけた月.
  final Map<String, int> marks;

  /// セキュリティ研修を受けた月.
  final int? trainedMonth;

  /// 最後にセキュリティのトラブルが起きた月.
  final int? lastSecurityMonth;

  bool get isEmpty =>
      items.isEmpty &&
      lastMonths.isEmpty &&
      marks.isEmpty &&
      trainedMonth == null &&
      lastSecurityMonth == null;

  PublicDemoTrouble? troubleIn(String engineerId, int month) => items
      .where((t) => t.engineerId == engineerId && t.month == month)
      .firstOrNull;

  /// [month] にセキュリティ研修が効いているか（受けた月の翌月から1年）.
  bool trainedIn(int month) {
    final at = trainedMonth;
    return at != null && month > at && month - at <= trainingMonths;
  }

  /// [month] に研修を勧めてよいか（効いていない、かつ直近にセキュリティの
  /// トラブルがあった）.
  bool incidentRecentIn(int month) {
    final at = lastSecurityMonth;
    return at != null &&
        month > at &&
        month - at <= trainingOfferAfterIncidentMonths;
  }

  String _markKey(String mark, String id) => '$mark:$id';

  /// 印が [month] に効いているか（つけた月の翌月から [markMonths] か月）.
  /// 副業の扱いを決めた印は、ずっと効く.
  bool markedIn(String mark, String engineerId, int month) {
    final at = marks[_markKey(mark, engineerId)];
    if (at == null) return false;
    if (mark == markDeclared) return true;
    return month > at && month - at <= markMonths;
  }

  PublicDemoTroubles copyWith({
    List<PublicDemoTrouble>? items,
    Map<String, int>? lastMonths,
    Map<String, int>? marks,
    int? trainedMonth,
    int? lastSecurityMonth,
  }) => PublicDemoTroubles(
    items: List.unmodifiable(items ?? this.items),
    lastMonths: Map.unmodifiable(lastMonths ?? this.lastMonths),
    marks: Map.unmodifiable(marks ?? this.marks),
    trainedMonth: trainedMonth ?? this.trainedMonth,
    lastSecurityMonth: lastSecurityMonth ?? this.lastSecurityMonth,
  );

  PublicDemoTroubles withMark(String mark, String engineerId, int month) =>
      copyWith(marks: {...marks, _markKey(mark, engineerId): month});

  PublicDemoTroubles withResponse(String engineerId, int month, String id) =>
      copyWith(
        items: [
          for (final t in items)
            if (t.engineerId == engineerId && t.month == month)
              t.withResponse(id)
            else
              t,
        ],
      );

  /// 起きる確率（1万分率）。[band] は本人の素行か勤怠.
  int chanceBp({
    required PublicDemoTroubleKind kind,
    required PublicDemoTraitBand band,
    required String engineerId,
    required int month,
    int certChancePercent = 100,
  }) {
    var bp =
        kind.bp[switch (band) {
          PublicDemoTraitBand.low => 0,
          PublicDemoTraitBand.medium => 1,
          PublicDemoTraitBand.high => 2,
        }];
    if (kind == PublicDemoTroubleKind.garnishment &&
        markedIn(markDebt, engineerId, month)) {
      // 前借りを断られた人は、借金が膨らんで差し押さえになりやすい.
      bp = bp < 30 ? 30 : bp * 3;
    }
    if (kind.isAlcohol && markedIn(markRestrain, engineerId, month)) {
      bp = bp * 30 ~/ 100;
    }
    if (kind == PublicDemoTroubleKind.absenteeism &&
        markedIn(markWarned, engineerId, month)) {
      bp = bp ~/ 2;
    }
    if (kind == PublicDemoTroubleKind.sideJobExposed &&
        markedIn(markDeclared, engineerId, month)) {
      bp = 0;
    }
    if (kind.isSecurity && trainedIn(month)) {
      bp = bp * trainedChancePercent ~/ 100;
    }
    // Pマーク／ISMS（2026-12-20）: 取得していると、情報漏洩系はさらに起きにくい
    // （研修と重なる）.
    if (kind.isSecurity && certChancePercent < 100) {
      bp = bp * certChancePercent ~/ 100;
    }
    return bp * chanceScalePercent ~/ 100;
  }

  /// [month] に、[engineerId] に [kind] が起きるかの抽選.
  static bool roll({
    required int runSeed,
    required int month,
    required String engineerId,
    required PublicDemoTroubleKind kind,
    required int bp,
  }) =>
      bp > 0 &&
      PublicDemoRng.random(
            runSeed: runSeed,
            month: month,
            namespace: PublicDemoRngNamespace.troubles,
            identifier: 'roll:${kind.name}:$engineerId',
          ).nextInt(10000) <
          bp;

  /// 同じ月に複数が当たったとき、どれを出すかの並び（小さいほど先）.
  static int pickOrder({
    required int runSeed,
    required int month,
    required String engineerId,
    required PublicDemoTroubleKind kind,
  }) => PublicDemoRng.random(
    runSeed: runSeed,
    month: month,
    namespace: PublicDemoRngNamespace.troubles,
    identifier: 'pick:${kind.name}:$engineerId',
  ).nextInt(1 << 30);

  /// 対応のお金（円）。セキュリティ研修を受けていれば被害が小さい.
  static int costOf(
    PublicDemoTroubleKind kind,
    PublicDemoTroubleResponse response, {
    required bool trained,
    int scalePercent = 100,
    int certDamagePercent = 100,
  }) {
    var cost = response.cash;
    if (kind.isSecurity && trained) {
      cost = cost * trainedDamagePercent ~/ 100;
    }
    if (kind.isSecurity && certDamagePercent < 100) {
      cost = cost * certDamagePercent ~/ 100;
    }
    return scalePercent == 100 ? cost : (cost * scalePercent / 100).round();
  }

  /// 月末の結果. [onSite] は本人が参画中の契約を持っているか.
  static PublicDemoTroubleOutcome outcomeOf(
    PublicDemoTrouble trouble, {
    required bool trained,
    required bool onSite,
    int certDamagePercent = 100,
  }) {
    final kind = trouble.kind;
    final response = trouble.response;
    var drop = switch (response.quality) {
      PublicDemoTroubleQuality.good => 0,
      PublicDemoTroubleQuality.fair => kind.major ? 1 : 0,
      PublicDemoTroubleQuality.poor => kind.major ? 2 : 1,
    };
    if (!kind.touchesClient || !onSite) drop = 0;
    var reputation = response.reputation;
    if (kind.isSecurity && trained) {
      drop = drop > 0 ? drop - 1 : 0;
      reputation = reputation * trainedDamagePercent ~/ 100;
    }
    if (kind.isSecurity && certDamagePercent < 100) {
      reputation = reputation * certDamagePercent ~/ 100;
      // 取得していると、取引先の信頼の下がりも1つ軽くなる（研修で軽くなった
      // 分とは重ねない）.
      if (!trained && drop > 0) drop -= 1;
    }
    return PublicDemoTroubleOutcome(
      response: response,
      trustDrop: drop,
      reputation: reputation,
      satisfaction: response.satisfaction,
      relation: onSite ? response.relation : 0,
    );
  }

  Map<String, dynamic> toJson() => {
    if (items.isNotEmpty) 'items': [for (final t in items) t.toJson()],
    if (lastMonths.isNotEmpty) 'lastMonths': lastMonths,
    if (marks.isNotEmpty) 'marks': marks,
    if (trainedMonth != null) 'trainedMonth': trainedMonth,
    if (lastSecurityMonth != null) 'lastSecurityMonth': lastSecurityMonth,
  };

  factory PublicDemoTroubles.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid troubles');
    Map<String, int> months(Object? value) {
      if (value == null) return const {};
      if (value is! Map) throw const FormatException('Invalid troubles map');
      final result = <String, int>{};
      for (final entry in value.entries) {
        if (entry.key is! String || entry.value is! int) {
          throw const FormatException('Invalid troubles month');
        }
        result[entry.key as String] = entry.value as int;
      }
      return Map.unmodifiable(result);
    }

    final items = raw['items'];
    if (items != null && items is! List) {
      throw const FormatException('Invalid troubles items');
    }
    final trained = raw['trainedMonth'];
    final security = raw['lastSecurityMonth'];
    if ((trained != null && trained is! int) ||
        (security != null && security is! int)) {
      throw const FormatException('Invalid troubles month');
    }
    return PublicDemoTroubles(
      items: List.unmodifiable([
        for (final item in (items as List?) ?? const []) ...[
          PublicDemoTrouble.fromJson(item),
        ],
      ]),
      lastMonths: months(raw['lastMonths']),
      marks: months(raw['marks']),
      trainedMonth: trained as int?,
      lastSecurityMonth: security as int?,
    );
  }
}
