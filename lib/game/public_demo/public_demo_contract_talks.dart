import 'public_demo_position.dart';
import 'public_demo_rng.dart';

/// 撤退・契約終了・相談イベント（Owner決定 2026-12-18）.
///
/// - 「契約を延長しない」: 参画中の社員カードから選ぶ。契約満了の締めで
///   終わり、待機に戻る（契約更新の「契約を終える」を前もって決めておく）.
/// - 途中撤退: 契約の途中で現場から引き上げる。評判と、同じ取引先にいる
///   仲間の客先との関係が下がる.
/// - 相談: 満足度が低い人・案件が合わない人から「現場を抜けたい」
///   「会社を辞めたい」と相談が来る。話を聞けば理由が分かり、現場変更・
///   研修・昇給で引き留められる。放っておく、無理に続けさせると退職予兆、
///   さらに即日退職（退職代行）につながる.
/// - 即日退職で現場に穴が空いたら、翌月中に待機社員かBPを当てる。当てられ
///   ないと契約は終わり、取引先の信頼が大きく下がる。信頼が底を割ると、
///   その取引先の参画メンバー全員の契約が終わる.
class PublicDemoContractTalks {
  const PublicDemoContractTalks({
    this.nonRenewals = const {},
    this.withdrawals = const {},
    this.consultations = const [],
    this.lastConsultMonths = const {},
    this.strainMonths = const {},
    this.raises = const {},
    this.vacancies = const [],
  });

  static const PublicDemoContractTalks empty = PublicDemoContractTalks();

  // ---- 数値（仕様外で決めた値。PR本文に書く） ----

  /// 途中撤退で下がる会社の評判.
  static const int withdrawalReputation = 3;

  /// 途中撤退で、同じ取引先にいる仲間の客先との関係が下がる分.
  static const int withdrawalColleagueRelation = 10;

  /// 相談の「現場を変える」で、同じ取引先の仲間の関係が下がる分
  /// （本人の都合で抜けるので、撤退より軽い）.
  static const int reassignColleagueRelation = 5;

  /// 「会社を辞めたい」が出る満足度（これ未満）.
  static const int quitConsultThreshold = 40;

  /// 「現場を抜けたい」が出る満足度（これ未満、かつ案件が合わない）.
  static const int leaveSiteConsultThreshold = 55;

  static const int quitConsultChance = 50;
  static const int leaveSiteConsultChance = 30;

  /// 同じ人から次の相談が来るまで、最低これだけ月をあける.
  static const int consultCooldownMonths = 4;

  /// 理由に合う手で引き留めたときの満足度.
  static const int matchedRemedyDelta = 20;

  /// 理由に合わない手で引き留めたとき.
  static const int otherRemedyDelta = 8;

  /// 話を聞いただけ（手は打たなかった）.
  static const int heardOnlyDelta = 4;

  /// 「そのまま続けるよう伝える」・放っておいたとき.
  static const int pressedDelta = -8;

  /// 現場から引き上げたとき（本人は楽になる）.
  static const int pulledOutDelta = 10;

  /// 研修を受けさせる費用.
  static const int trainingCost = 50000;

  /// 昇給（翌月から毎月）.
  static const int raiseAmount = 20000;

  /// 無理をさせた（放置・続けるよう伝えた）印が残る月数.
  static const int strainMonthsKept = 3;

  /// 即日退職: 無理をさせた人の満足度がこれ未満.
  static const int suddenQuitStrainThreshold = 25;

  /// 即日退職: 退職予兆が出ている人の満足度がこれ未満（極端に低い）.
  static const int suddenQuitExtremeThreshold = 15;

  static const int suddenQuitChance = 40;

  /// 代わりの人を当てたときの客先との関係（元の関係からの差）.
  static const int replacementRelationPenalty = 5;

  /// 代わりの人を当てたときの契約は、少なくともこの月数.
  static const int replacementMinimumMonths = 3;

  /// 契約を延長しない、と決めた社員.
  final Set<String> nonRenewals;

  /// 今月の締めで現場から引き上げる社員（途中撤退）.
  final Set<String> withdrawals;

  /// 来ている相談（その月のうちに答える）.
  final List<PublicDemoConsultation> consultations;

  /// 最後に相談が来た月.
  final Map<String, int> lastConsultMonths;

  /// 相談を放っておいた・続けるよう伝えた月.
  final Map<String, int> strainMonths;

  /// 引き留めの昇給（社員id → 上がった給与が始まる月）.
  final Map<String, int> raises;

  /// 即日退職で空いた現場（翌月のうちに代わりを当てる）.
  final List<PublicDemoVacancy> vacancies;

  bool get isEmpty =>
      nonRenewals.isEmpty &&
      withdrawals.isEmpty &&
      consultations.isEmpty &&
      lastConsultMonths.isEmpty &&
      strainMonths.isEmpty &&
      raises.isEmpty &&
      vacancies.isEmpty;

  PublicDemoConsultation? consultationIn(String engineerId, int month) =>
      consultations
          .where((c) => c.engineerId == engineerId && c.month == month)
          .firstOrNull;

  PublicDemoVacancy? vacancyIn(String key, int month) =>
      vacancies.where((v) => v.key == key && v.month == month).firstOrNull;

  /// [month] の給与に足す引き留めの昇給.
  int raiseIn(String engineerId, int month) {
    final from = raises[engineerId];
    return from != null && month >= from ? raiseAmount : 0;
  }

  /// [month] に無理をさせた印が残っているか（印をつけた月の翌月から）.
  bool strainedIn(String engineerId, int month) {
    final at = strainMonths[engineerId];
    return at != null && month > at && month - at <= strainMonthsKept;
  }

  PublicDemoContractTalks copyWith({
    Set<String>? nonRenewals,
    Set<String>? withdrawals,
    List<PublicDemoConsultation>? consultations,
    Map<String, int>? lastConsultMonths,
    Map<String, int>? strainMonths,
    Map<String, int>? raises,
    List<PublicDemoVacancy>? vacancies,
  }) => PublicDemoContractTalks(
    nonRenewals: Set.unmodifiable(nonRenewals ?? this.nonRenewals),
    withdrawals: Set.unmodifiable(withdrawals ?? this.withdrawals),
    consultations: List.unmodifiable(consultations ?? this.consultations),
    lastConsultMonths: Map.unmodifiable(
      lastConsultMonths ?? this.lastConsultMonths,
    ),
    strainMonths: Map.unmodifiable(strainMonths ?? this.strainMonths),
    raises: Map.unmodifiable(raises ?? this.raises),
    vacancies: List.unmodifiable(vacancies ?? this.vacancies),
  );

  PublicDemoContractTalks withConsultation(PublicDemoConsultation next) =>
      copyWith(
        consultations: [
          for (final c in consultations)
            if (c.engineerId == next.engineerId && c.month == next.month)
              next
            else
              c,
        ],
      );

  PublicDemoContractTalks withVacancy(PublicDemoVacancy next) => copyWith(
    vacancies: [
      for (final v in vacancies)
        if (v.key == next.key && v.month == next.month) next else v,
    ],
  );

  /// 「現場を抜けたい」「会社を辞めたい」が出るかの抽選.
  static bool rollConsultation({
    required int runSeed,
    required int month,
    required String engineerId,
    required PublicDemoConsultationKind kind,
    required int chance,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.contractTalks,
        identifier: 'consult:${kind.name}:$engineerId',
      ).nextInt(100) <
      chance;

  /// 即日退職が起きるかの抽選.
  static bool rollSuddenQuit({
    required int runSeed,
    required int month,
    required String engineerId,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.contractTalks,
        identifier: 'sudden:$engineerId',
      ).nextInt(100) <
      suddenQuitChance;

  /// 即日退職の見え方（本人から／退職代行から）. 中身は同じ.
  static bool viaAgency({
    required int runSeed,
    required int month,
    required String engineerId,
  }) => PublicDemoRng.random(
    runSeed: runSeed,
    month: month,
    namespace: PublicDemoRngNamespace.contractTalks,
    identifier: 'agency:$engineerId',
  ).nextBool();

  Map<String, dynamic> toJson() => {
    if (nonRenewals.isNotEmpty) 'nonRenewals': [...nonRenewals]..sort(),
    if (withdrawals.isNotEmpty) 'withdrawals': [...withdrawals]..sort(),
    if (consultations.isNotEmpty)
      'consultations': [for (final c in consultations) c.toJson()],
    if (lastConsultMonths.isNotEmpty) 'lastConsultMonths': lastConsultMonths,
    if (strainMonths.isNotEmpty) 'strainMonths': strainMonths,
    if (raises.isNotEmpty) 'raises': raises,
    if (vacancies.isNotEmpty)
      'vacancies': [for (final v in vacancies) v.toJson()],
  };

  factory PublicDemoContractTalks.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid contract talks');
    Set<String> ids(Object? value) {
      if (value == null) return const {};
      if (value is! List || value.any((v) => v is! String)) {
        throw const FormatException('Invalid contract talks ids');
      }
      return Set.unmodifiable(value.cast<String>());
    }

    Map<String, int> months(Object? value) {
      if (value == null) return const {};
      if (value is! Map) {
        throw const FormatException('Invalid contract talks months');
      }
      final result = <String, int>{};
      for (final entry in value.entries) {
        if (entry.key is! String || entry.value is! int) {
          throw const FormatException('Invalid contract talks month');
        }
        result[entry.key as String] = entry.value as int;
      }
      return Map.unmodifiable(result);
    }

    List<Object?> list(Object? value) {
      if (value == null) return const [];
      if (value is! List) {
        throw const FormatException('Invalid contract talks list');
      }
      return value;
    }

    return PublicDemoContractTalks(
      nonRenewals: ids(raw['nonRenewals']),
      withdrawals: ids(raw['withdrawals']),
      consultations: List.unmodifiable(
        list(raw['consultations']).map(PublicDemoConsultation.fromJson),
      ),
      lastConsultMonths: months(raw['lastConsultMonths']),
      strainMonths: months(raw['strainMonths']),
      raises: months(raw['raises']),
      vacancies: List.unmodifiable(
        list(raw['vacancies']).map(PublicDemoVacancy.fromJson),
      ),
    );
  }
}

enum PublicDemoConsultationKind {
  leaveSite('現場を抜けたい'),
  quitCompany('会社を辞めたい');

  const PublicDemoConsultationKind(this.label);

  final String label;

  static PublicDemoConsultationKind? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// 引き留めの手.
enum PublicDemoRetentionRemedy {
  reassign('現場を変える'),
  training('研修を受けさせる'),
  raise('月給を上げる');

  const PublicDemoRetentionRemedy(this.label);

  final String label;

  static PublicDemoRetentionRemedy? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// 相談の理由（話を聞くと分かる）と、効く手.
enum PublicDemoConsultationReason {
  underused('力を持て余している', PublicDemoRetentionRemedy.reassign),
  padded('盛った経歴で無理をしている', PublicDemoRetentionRemedy.reassign),
  underpaid('単価のわりに月給が安いと感じている', PublicDemoRetentionRemedy.raise),
  skillGap('現場の仕事についていけない', PublicDemoRetentionRemedy.training),
  burnout('今の現場がつらい', PublicDemoRetentionRemedy.reassign),
  lowPay('月給が相場より低い', PublicDemoRetentionRemedy.raise),
  longWait('待機が続いて先が見えない', PublicDemoRetentionRemedy.training),
  growth('この会社で成長できるか不安', PublicDemoRetentionRemedy.training);

  const PublicDemoConsultationReason(this.label, this.remedy);

  final String label;
  final PublicDemoRetentionRemedy remedy;

  static PublicDemoConsultationReason? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// 相談への答え（話を聞く・引き留めの手とは別に、最後に選ぶもの）.
enum PublicDemoConsultationResponse {
  /// そのまま続けるよう伝える.
  keepGoing,

  /// 退職を受け入れる（会社を辞めたい）.
  acceptResignation,

  /// 現場から引き上げる（現場を抜けたい）.
  pullOut;

  static PublicDemoConsultationResponse? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// 社員からの相談1件. [month] のうちに答える（その月の締めで決まる）.
class PublicDemoConsultation {
  const PublicDemoConsultation({
    required this.engineerId,
    required this.kind,
    required this.reason,
    required this.month,
    this.heard = false,
    this.remedy,
    this.response,
  });

  final String engineerId;
  final PublicDemoConsultationKind kind;
  final PublicDemoConsultationReason reason;
  final int month;

  /// 話を聞いた（理由が分かった）.
  final bool heard;
  final PublicDemoRetentionRemedy? remedy;
  final PublicDemoConsultationResponse? response;

  /// 引き留めたか、答えを出した.
  bool get answered => remedy != null || response != null;

  PublicDemoConsultation copyWith({
    bool? heard,
    PublicDemoRetentionRemedy? remedy,
    PublicDemoConsultationResponse? response,
  }) => PublicDemoConsultation(
    engineerId: engineerId,
    kind: kind,
    reason: reason,
    month: month,
    heard: heard ?? this.heard,
    remedy: remedy ?? this.remedy,
    response: response ?? this.response,
  );

  Map<String, dynamic> toJson() => {
    'engineerId': engineerId,
    'kind': kind.name,
    'reason': reason.name,
    'month': month,
    if (heard) 'heard': true,
    if (remedy != null) 'remedy': remedy!.name,
    if (response != null) 'response': response!.name,
  };

  factory PublicDemoConsultation.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid consultation');
    final id = raw['engineerId'];
    final kind = PublicDemoConsultationKind.fromName(raw['kind']);
    final reason = PublicDemoConsultationReason.fromName(raw['reason']);
    final month = raw['month'];
    final heard = raw['heard'] ?? false;
    final remedyRaw = raw['remedy'];
    final responseRaw = raw['response'];
    final remedy = PublicDemoRetentionRemedy.fromName(remedyRaw);
    final response = PublicDemoConsultationResponse.fromName(responseRaw);
    if (id is! String ||
        kind == null ||
        reason == null ||
        month is! int ||
        heard is! bool ||
        (remedyRaw != null && remedy == null) ||
        (responseRaw != null && response == null)) {
      throw const FormatException('Invalid consultation');
    }
    return PublicDemoConsultation(
      engineerId: id,
      kind: kind,
      reason: reason,
      month: month,
      heard: heard,
      remedy: remedy,
      response: response,
    );
  }
}

/// 即日退職で空いた現場. [month] のうちに代わりを当てれば、その締めで
/// 翌月からの契約になる.
class PublicDemoVacancy {
  const PublicDemoVacancy({
    required this.key,
    required this.month,
    required this.quitterName,
    required this.projectName,
    required this.rate,
    required this.endMonth,
    required this.termMonths,
    required this.clientRelation,
    this.clientId,
    this.projectId,
    this.tier,
    this.fill,
    this.linkedClientId,
  });

  /// 辞めた社員のid（同じ月に同じ人の穴は1つ）.
  final String key;
  final int month;
  final String quitterName;
  final String projectName;
  final int rate;

  /// もとの契約の期限.
  final int endMonth;
  final int termMonths;
  final int clientRelation;
  final String? clientId;
  final String? projectId;
  final PublicDemoPosition? tier;

  /// 取引先の倒産: 案件の id がない契約（[clientId] なし）の参画先.
  final String? linkedClientId;

  /// 当てた人（'staff:社員id' か 'partner:候補id'）.
  final String? fill;

  String? get staffId =>
      fill != null && fill!.startsWith('staff:') ? fill!.substring(6) : null;

  String? get partnerId =>
      fill != null && fill!.startsWith('partner:') ? fill!.substring(8) : null;

  PublicDemoVacancy withFill(String? fill) => PublicDemoVacancy(
    key: key,
    month: month,
    quitterName: quitterName,
    projectName: projectName,
    rate: rate,
    endMonth: endMonth,
    termMonths: termMonths,
    clientRelation: clientRelation,
    clientId: clientId,
    projectId: projectId,
    tier: tier,
    fill: fill,
    linkedClientId: linkedClientId,
  );

  Map<String, dynamic> toJson() => {
    'key': key,
    'month': month,
    'quitterName': quitterName,
    'projectName': projectName,
    'rate': rate,
    'endMonth': endMonth,
    'termMonths': termMonths,
    'clientRelation': clientRelation,
    if (clientId != null) 'clientId': clientId,
    if (projectId != null) 'projectId': projectId,
    if (tier != null) 'tier': tier!.saveName,
    if (fill != null) 'fill': fill,
    if (linkedClientId != null) 'linkedClientId': linkedClientId,
  };

  factory PublicDemoVacancy.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid vacancy');
    final key = raw['key'];
    final month = raw['month'];
    final quitter = raw['quitterName'];
    final project = raw['projectName'];
    final rate = raw['rate'];
    final end = raw['endMonth'];
    final term = raw['termMonths'];
    final relation = raw['clientRelation'];
    final clientId = raw['clientId'];
    final projectId = raw['projectId'];
    final tierRaw = raw['tier'];
    final tier = PublicDemoPosition.fromName(tierRaw);
    final fill = raw['fill'];
    final linked = raw['linkedClientId'];
    if ((linked != null && linked is! String) ||
        key is! String ||
        month is! int ||
        quitter is! String ||
        project is! String ||
        rate is! int ||
        end is! int ||
        term is! int ||
        relation is! int ||
        (clientId != null && clientId is! String) ||
        (projectId != null && projectId is! String) ||
        (tierRaw != null && tier == null) ||
        (fill != null && fill is! String)) {
      throw const FormatException('Invalid vacancy');
    }
    return PublicDemoVacancy(
      key: key,
      month: month,
      quitterName: quitter,
      projectName: project,
      rate: rate,
      endMonth: end,
      termMonths: term,
      clientRelation: relation,
      clientId: clientId as String?,
      projectId: projectId as String?,
      tier: tier,
      linkedClientId: linked as String?,
      fill: fill as String?,
    );
  }
}
