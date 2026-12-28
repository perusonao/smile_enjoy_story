import 'dart:math';

import '../../domain/domain.dart';
import 'public_demo_numbers.dart';
import 'public_demo_client_book.dart';
import 'public_demo_client_catalog.dart';
import 'public_demo_contract.dart';
import 'public_demo_management_state.dart';
import 'public_demo_rng.dart';

/// BP人材（Owner決定 2026-12-18）: 協力会社（BP）の人材を自社の取引先の
/// 案件に提案する.
///
/// - 単価から協力会社への支払いを引いた差額が粗利。自社社員より粗利は薄い
///   が、採用せずに人数を増やせる.
/// - 案件が終われば契約も終わる。待機コストも退職リスクもない.
/// - 面談の通りやすさは自社社員より低め。満足度・育成の対象外で、評判にも
///   ほとんど効かない.
/// - 2年目以降か、エンジニア5名以上で開く.
class PublicDemoPartnerStaff {
  const PublicDemoPartnerStaff._();

  /// 開く年（製品版の2年目から）.
  static const int unlockYear = 2;

  /// 1年目でも、エンジニアがこの人数以上なら開く.
  static const int unlockEngineerCount = 5;

  /// 毎月、協力会社から紹介される候補の数（判断シートは見送りを入れて3択）.
  static const int candidatesPerMonth = 2;

  /// 自社社員より面談が通りにくい分（合格見込み、%）. 社長の同席も、本人の
  /// 社交性の後押しもない.
  static const int interviewPenalty = 12;

  /// 協力会社の取り分の下限（%）。経験1年ごとに1%ずつ上がる.
  static const int baseSharePercent = 80;

  static const List<String> _familyNames = [
    '石川',
    '森',
    '池田',
    '橋本',
    '山崎',
    '阿部',
    '藤田',
    '岡田',
    '後藤',
    '長谷川',
    '村上',
    '近藤',
  ];

  static const List<String> _givenNames = [
    '亮',
    '美咲',
    '大樹',
    '彩',
    '翔太',
    '真由',
    '拓也',
    '恵',
    '健太',
    '由香',
  ];

  /// 開いていない理由（開いていれば null）.
  static String? unlockReason({required int year, required int engineerCount}) {
    if (year >= unlockYear || engineerCount >= unlockEngineerCount) {
      return null;
    }
    return '2年目から、または社員$unlockEngineerCount名以上で使える';
  }

  /// [month] に紹介される候補。技術は今月出ている案件の技術から選ぶ
  /// （[languages] が空なら Java）.
  static List<PublicDemoPartnerCandidate> candidatesFor({
    required int runSeed,
    required int month,
    required List<ProgrammingLanguage> languages,
    Map<String, int> partnerPoints = const {},
  }) {
    final pool = languages.isEmpty
        ? const [ProgrammingLanguage.java]
        : languages;
    return [
      for (var index = 0; index < candidatesPerMonth; index++)
        _candidate(
          runSeed: runSeed,
          month: month,
          index: index,
          pool: pool,
          partnerPoints: partnerPoints,
        ),
    ];
  }

  static PublicDemoPartnerCandidate _candidate({
    required int runSeed,
    required int month,
    required int index,
    required List<ProgrammingLanguage> pool,
    Map<String, int> partnerPoints = const {},
  }) {
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.partnerStaff,
      identifier: 'candidate:$index',
    );
    final years = 2 + random.nextInt(6); // 2〜7年
    final language = pool[random.nextInt(pool.length)];
    final name =
        '${_familyNames[random.nextInt(_familyNames.length)]} '
        '${_givenNames[random.nextInt(_givenNames.length)]}';
    final company = PublicDemoCompanyCatalog
        .partners[random.nextInt(PublicDemoCompanyCatalog.partners.length)];
    return _build(
      id: 'bp-$month-${index + 1}',
      name: name,
      company: company,
      language: language,
      baseYears: years,
      points: partnerPoints[company.id],
    );
  }

  /// 撤退・契約終了・相談（2026-12-18）: 即日退職で空いた現場に、協力会社
  /// が出せる代わりの人（[key] は空いた現場ごとに1人）.
  static PublicDemoPartnerCandidate replacementCandidateFor({
    required int runSeed,
    required int month,
    required String key,
    required ProgrammingLanguage language,
    Map<String, int> partnerPoints = const {},
  }) {
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.contractTalks,
      identifier: 'replacement:$key',
    );
    final years = 3 + random.nextInt(5); // 3〜7年
    final name =
        '${_familyNames[random.nextInt(_familyNames.length)]} '
        '${_givenNames[random.nextInt(_givenNames.length)]}';
    final company = PublicDemoCompanyCatalog
        .partners[random.nextInt(PublicDemoCompanyCatalog.partners.length)];
    return _build(
      id: 'bp-$month-r-$key',
      name: name,
      company: company,
      language: language,
      baseYears: years,
      points: partnerPoints[company.id],
    );
  }

  /// 協力会社の信頼度（2026-12-20）で、紹介される人の経験年数が変わる.
  /// 信頼度20（取引前）は補正なし。50で+1年・80で+2年（取り分は経験1年ごとに
  /// 1%上がる、これまでの式のまま）。会社の単価傾向（[ratePercent]）は、
  /// 高い会社は取り分が上がり、安い会社は紹介される人の経験が1年短い.
  /// 自社社員より粗利が薄い、という設計（2026-12-18）は崩さない.
  static PublicDemoPartnerCandidate _build({
    required String id,
    required String name,
    required PublicDemoCompanyProfile company,
    required ProgrammingLanguage language,
    required int baseYears,
    int? points,
  }) {
    final p = points ?? PublicDemoClientBook.partnerStartPoints;
    final years =
        (baseYears + qualityShiftFor(p) - (company.ratePercent < 0 ? 1 : 0))
            .clamp(1, 9);
    final share = baseSharePercent + years + max(0, company.ratePercent);
    return PublicDemoPartnerCandidate(
      id: id,
      name: name,
      companyName: company.name,
      language: language,
      experienceYears: years,
      sharePercent: share.clamp(baseSharePercent, 98).toInt(),
    );
  }

  /// 信頼度による経験年数の補正（-1〜+2）.
  static int qualityShiftFor(int points) => ((points - 20) / 30).floor();

  /// 単価 [rate] のうち協力会社へ払う額（1万円単位で切り上げ）.
  static int paymentFor(int rate, int sharePercent) {
    final raw = rate * sharePercent / 100;
    return (raw / 10000).ceil() * 10000;
  }

  /// [candidate] を [kind] の案件に出したときの合格見込み（%、5〜95）.
  /// 自社社員と同じ「経験と条件の差」の式から、[interviewPenalty] を引く.
  static int chanceFor({
    required PublicDemoPartnerCandidate candidate,
    required String clientId,
    required PublicDemoOfferKind kind,
    required PublicDemoClientTrust trust,
    int salesRepBonus = 0,
    int officeUpperBandBonus = 0,
    int certTrustBonus = 0,
    int certUpperBandBonus = 0,
    int newsChanceBonus = 0,
  }) {
    final language = PublicDemoClientBook.languageFor(clientId, kind);
    // 技術が違えば、見られる経験は3分の1（自社社員のIT経験の扱いと同じ）.
    final years = candidate.language == language
        ? candidate.experienceYears.toDouble()
        : candidate.experienceYears / 3;
    final gap = kind.requiredYears - years;
    var chance = kind.baseChance.toDouble();
    if (gap > 0) {
      chance -= 16 * gap;
    } else {
      chance += 4 * min(-gap, 2);
    }
    chance += trust.chanceBonus;
    chance += salesRepBonus;
    if (kind.isUpperBand) chance += officeUpperBandBonus;
    chance += certTrustBonus + (kind.isUpperBand ? certUpperBandBonus : 0);
    chance += newsChanceBonus;
    chance -= interviewPenalty;
    // 案件の言語が未経験なら「高」にしない（自社社員と同じ上限）.
    return chance.round().clamp(
      5,
      candidate.language == language
          ? 95
          : PublicDemoOfferFit.noExperienceChanceCap,
    );
  }

  /// 上位会社面談・客先面談それぞれの合格率（二つ続けて通る確率が [chance]）.
  static int stepRateFor(int chance) =>
      (sqrt(chance / 100) * 100).round().clamp(5, 95);

  /// 面談の結果。合否は (runSeed, 月, 候補, 案件, 段階) で決まる.
  static bool rollStep({
    required int runSeed,
    required int month,
    required String candidateId,
    required String projectId,
    required String step,
    required int rate,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.partnerStaff,
        identifier: 'interview:$candidateId:$projectId:$step',
      ).nextInt(100) <
      rate;

  /// 契約の月数（自社社員の契約と同じく3か月か6か月）.
  static int termFor({
    required int runSeed,
    required int startMonth,
    required String candidateId,
  }) => PublicDemoContract.termFor(
    runSeed: runSeed,
    startMonth: startMonth,
    contractIdentity: 'partner:$candidateId',
  );

  /// [month] に働いている契約.
  static Iterable<PublicDemoPartnerContract> activeIn(
    PublicDemoManagementState management,
    int month,
  ) => management.partnerContracts.where((c) => c.worksIn(month));

  /// [month] の締めで請求する額（BPの単価の合計）.
  static int billingIn(PublicDemoManagementState management, int month) =>
      activeIn(management, month).fold(0, (sum, c) => sum + c.rate);

  /// [month] の締めで協力会社へ払う額.
  static int paymentIn(PublicDemoManagementState management, int month) =>
      activeIn(management, month).fold(0, (sum, c) => sum + c.payment);

  /// [month] の粗利（請求−支払い）.
  static int grossIn(PublicDemoManagementState management, int month) =>
      billingIn(management, month) - paymentIn(management, month);

  /// 企業価値の「BPの稼ぐ力」: 残りの契約月（最大6か月）× 粗利.
  /// [monthClosed] なら [month] の分はもう現金・売掛金に入っている.
  static int earningPower(
    PublicDemoManagementState management, {
    required int month,
    required bool monthClosed,
    int horizon = 6,
  }) {
    final from = monthClosed ? month + 1 : month;
    var total = 0;
    for (final contract in management.partnerContracts) {
      final start = max(from, contract.startMonth);
      final months = (contract.endMonth - start + 1).clamp(0, horizon);
      total +=
          months * PublicDemoNumbers.grossYen(contract.rate, contract.payment);
    }
    return total;
  }
}

/// 協力会社から紹介された候補（月ごとに作り直す。セーブには残さない）.
class PublicDemoPartnerCandidate {
  const PublicDemoPartnerCandidate({
    required this.id,
    required this.name,
    required this.companyName,
    required this.language,
    required this.experienceYears,
    required this.sharePercent,
  });

  final String id;
  final String name;
  final String companyName;
  final ProgrammingLanguage language;
  final int experienceYears;

  /// 単価のうち協力会社へ払う割合（%）.
  final int sharePercent;

  /// 「Java 5年」.
  String get experienceLabel =>
      '${PublicDemoClientBook.languageLabel(language)} $experienceYears年';
}

/// 受注したBPの契約. 提案した月の翌月から [endMonth] まで働き、終われば
/// 契約も終わる（更新・待機・退職はない）.
class PublicDemoPartnerContract {
  const PublicDemoPartnerContract({
    required this.candidateId,
    required this.name,
    required this.companyName,
    required this.projectId,
    required this.projectName,
    required this.clientId,
    required this.rate,
    required this.payment,
    required this.startMonth,
    required this.endMonth,
  });

  final String candidateId;
  final String name;
  final String companyName;
  final String projectId;
  final String projectName;
  final String clientId;
  final int rate;
  final int payment;
  final int startMonth;
  final int endMonth;

  /// 受注した月（参画の前の月）.
  int get proposedMonth => startMonth - 1;

  int get gross => rate - payment;

  bool worksIn(int month) => month >= startMonth && month <= endMonth;

  /// 受注してから契約が終わるまで（取引先の受け入れ人数に数える）.
  bool holdsSeatIn(int month) => month >= proposedMonth && month <= endMonth;

  Map<String, dynamic> toJson() => {
    'candidateId': candidateId,
    'name': name,
    'companyName': companyName,
    'projectId': projectId,
    'projectName': projectName,
    'clientId': clientId,
    'rate': rate,
    'payment': payment,
    'startMonth': startMonth,
    'endMonth': endMonth,
  };

  factory PublicDemoPartnerContract.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid partner contract');
    final json = raw.cast<String, dynamic>();
    final strings = [
      for (final key in const [
        'candidateId',
        'name',
        'companyName',
        'projectId',
        'projectName',
        'clientId',
      ])
        json[key],
    ];
    final rate = json['rate'];
    final payment = json['payment'];
    final start = json['startMonth'];
    final end = json['endMonth'];
    if (strings.any((value) => value is! String) ||
        rate is! int ||
        payment is! int ||
        rate < 0 ||
        payment < 0 ||
        start is! int ||
        end is! int ||
        start < 4 ||
        end < start) {
      throw const FormatException('Invalid partner contract');
    }
    return PublicDemoPartnerContract(
      candidateId: strings[0] as String,
      name: strings[1] as String,
      companyName: strings[2] as String,
      projectId: strings[3] as String,
      projectName: strings[4] as String,
      clientId: strings[5] as String,
      rate: rate,
      payment: payment,
      startMonth: start,
      endMonth: end,
    );
  }
}

/// 今月のBPの提案（締めで消す）. 見送られた案件には、その月はBPを出せない.
class PublicDemoPartnerAttempt {
  const PublicDemoPartnerAttempt({
    required this.month,
    required this.candidateId,
    required this.projectId,
    required this.passed,
  });

  final int month;
  final String candidateId;
  final String projectId;
  final bool passed;

  Map<String, dynamic> toJson() => {
    'month': month,
    'candidateId': candidateId,
    'projectId': projectId,
    'passed': passed,
  };

  factory PublicDemoPartnerAttempt.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid partner attempt');
    final month = raw['month'];
    final candidate = raw['candidateId'];
    final project = raw['projectId'];
    final passed = raw['passed'];
    if (month is! int ||
        candidate is! String ||
        project is! String ||
        passed is! bool) {
      throw const FormatException('Invalid partner attempt');
    }
    return PublicDemoPartnerAttempt(
      month: month,
      candidateId: candidate,
      projectId: project,
      passed: passed,
    );
  }
}
