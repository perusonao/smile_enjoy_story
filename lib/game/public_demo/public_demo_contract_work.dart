import 'public_demo_client_book.dart';
import 'public_demo_rng.dart';

/// 受託案件（Owner決定 2026-12-21）: 一括請負の開発案件.
///
/// ふだんの客先常駐（SES）と違い、取引先から「金額・納期・必要人数」つきの
/// オファーが時々届く。受けると担当の社員を割り当て、数か月かけて開発する。
/// 納品できれば一括で大きな利益と取引先の信頼度、遅れ・炎上すれば違約金と
/// 評判の低下。進捗が遅れたら「残業・増員・納期交渉」のどれかを判断する。
///
/// 担当にした社員はそのあいだSESの案件には出せない（SESで稼げたはずの
/// 月々が機会費用になる）。難度（見積りとのずれ）と月ごとのぶれは隠れていて、
/// 進み具合で初めて分かる。数値は仕様外で決めた（PR本文に記載）。経済検証
/// （1000シード）で、常に受ける・常に断るのどちらも最適にならないことを
/// 確認した.
enum PublicDemoContractOutcome {
  delivered('納品'),
  failed('失敗');

  const PublicDemoContractOutcome(this.label);
  final String label;

  static PublicDemoContractOutcome? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 進捗が遅れたときの判断.
enum PublicDemoContractDelayAction {
  /// 残業で巻き返す（今月の進みが増える。残業代と社員の不満）.
  overtime('残業で巻き返す'),

  /// 増員する（待機の社員を加える。最初の月は慣れるまで進みが半分）.
  addMember('増員する'),

  /// 納期を交渉する（1か月のばす。成功しても報酬が下がる）.
  negotiate('納期を交渉する'),

  /// このまま進める.
  hold('このまま進める');

  const PublicDemoContractDelayAction(this.label);
  final String label;

  static PublicDemoContractDelayAction? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 取引先から届くオファー（保存しない。ゲームの種・月・取引先の関係から
/// いつでも同じものを作り直せる）.
class PublicDemoContractOffer {
  const PublicDemoContractOffer({
    required this.id,
    required this.clientId,
    required this.title,
    required this.fee,
    required this.headcount,
    required this.durationMonths,
    required this.startMonth,
    required this.penalty,
    required this.difficultyPercent,
  });

  /// `cw-<月>`（月に1件まで）.
  final String id;
  final String clientId;
  final String title;

  /// 納品できたときに一括でもらう金額（円）.
  final int fee;

  /// 必要な人数.
  final int headcount;

  /// 開発する月数（受けた月から数える）.
  final int durationMonths;

  /// 受けた月＝開発の1か月目.
  final int startMonth;

  /// 納期に間に合わなかったときの違約金（円）.
  final int penalty;

  /// 隠れた難度（％。100＝見積りどおり。画面には出さない）.
  final int difficultyPercent;

  /// 納期（この月の締めまでに仕上げる）.
  int get deadlineMonth => startMonth + durationMonths - 1;

  /// 納品の入金（納期の翌月の締め）.
  int get payoutMonth => deadlineMonth + 1;

  /// 見積りの工数（人月）.
  int get personMonths => headcount * durationMonths;

  /// 人月あたりの報酬.
  int get feePerPersonMonth => fee ~/ personMonths;

  PublicDemoContractWorkProject toProject(List<String> memberIds) =>
      PublicDemoContractWorkProject(
        id: id,
        clientId: clientId,
        title: title,
        fee: fee,
        headcount: headcount,
        durationMonths: durationMonths,
        startMonth: startMonth,
        penalty: penalty,
        difficultyPercent: difficultyPercent,
        memberIds: List.unmodifiable(memberIds),
      );
}

/// 進めている（または終えた）受託案件.
class PublicDemoContractWorkProject {
  const PublicDemoContractWorkProject({
    required this.id,
    required this.clientId,
    required this.title,
    required this.fee,
    required this.headcount,
    required this.durationMonths,
    required this.startMonth,
    required this.penalty,
    required this.difficultyPercent,
    required this.memberIds,
    this.progressPoints = 0,
    this.monthsWorked = 0,
    this.joinMonths = const {},
    this.overtimeMonths = const [],
    this.answeredMonths = const [],
    this.extensionUsed = false,
    this.extended = false,
    this.outcome,
    this.resolvedMonth,
  });

  final String id;
  final String clientId;
  final String title;

  /// いまの報酬（納期を交渉してのばすと下がる）.
  final int fee;
  final int headcount;

  /// いまの開発月数（のばすと増える）.
  final int durationMonths;
  final int startMonth;
  final int penalty;
  final int difficultyPercent;

  /// 担当の社員（増員で増える）.
  final List<String> memberIds;

  /// 進んだ量（1人が標準の力で1か月 ＝ 100）.
  final int progressPoints;

  /// 開発した月数（締めるたびに1ずつ増える）.
  final int monthsWorked;

  /// 増員で加わった社員 → 加わった月（その月は慣れるまで進みが半分）.
  final Map<String, int> joinMonths;

  /// 残業した月.
  final List<int> overtimeMonths;

  /// 遅れの判断に答えた月（月に1回まで）.
  final List<int> answeredMonths;

  /// 納期交渉をした（成否にかかわらず、交渉は1案件に1回）.
  final bool extensionUsed;

  /// 納期交渉が通って、納期がのびた.
  final bool extended;
  final PublicDemoContractOutcome? outcome;
  final int? resolvedMonth;

  int get deadlineMonth => startMonth + durationMonths - 1;
  int get payoutMonth => deadlineMonth + 1;
  bool get isResolved => outcome != null;

  /// 見積りの工数（人月）に標準の月の量（100）をかけたもの.
  int get workloadPoints => headcount * (durationMonths - (extended ? 1 : 0)) * 100;

  /// 仕上げるのに必要な量（難度をかけた、本当の量）.
  int get requiredPoints => workloadPoints * difficultyPercent ~/ 100;

  /// 進捗（％。仕上がりが100）.
  int get progressPercent => requiredPoints == 0
      ? 100
      : (progressPoints * 100 ~/ requiredPoints).clamp(0, 100);

  /// いま（[monthsWorked] か月ぶん進んだ時点）の、予定の進捗（％）.
  int get scheduledPercent =>
      (monthsWorked * 100 ~/ durationMonths).clamp(0, 100);

  /// [month] に開発している月か（受けた月〜納期）.
  bool worksIn(int month) => month >= startMonth && month <= deadlineMonth;

  bool isOvertimeIn(int month) => overtimeMonths.contains(month);
  bool answeredIn(int month) => answeredMonths.contains(month);

  /// [month] の前まで続けて残業した月数（疲れの度合い）.
  int overtimeStreakBefore(int month) {
    var count = 0;
    var m = month - 1;
    while (overtimeMonths.contains(m)) {
      count++;
      m--;
    }
    return count;
  }

  PublicDemoContractWorkProject copyWith({
    int? fee,
    int? durationMonths,
    List<String>? memberIds,
    int? progressPoints,
    int? monthsWorked,
    Map<String, int>? joinMonths,
    List<int>? overtimeMonths,
    List<int>? answeredMonths,
    bool? extensionUsed,
    bool? extended,
    PublicDemoContractOutcome? outcome,
    int? resolvedMonth,
  }) => PublicDemoContractWorkProject(
    id: id,
    clientId: clientId,
    title: title,
    fee: fee ?? this.fee,
    headcount: headcount,
    durationMonths: durationMonths ?? this.durationMonths,
    startMonth: startMonth,
    penalty: penalty,
    difficultyPercent: difficultyPercent,
    memberIds: List.unmodifiable(memberIds ?? this.memberIds),
    progressPoints: progressPoints ?? this.progressPoints,
    monthsWorked: monthsWorked ?? this.monthsWorked,
    joinMonths: Map.unmodifiable(joinMonths ?? this.joinMonths),
    overtimeMonths: List.unmodifiable(overtimeMonths ?? this.overtimeMonths),
    answeredMonths: List.unmodifiable(answeredMonths ?? this.answeredMonths),
    extensionUsed: extensionUsed ?? this.extensionUsed,
    extended: extended ?? this.extended,
    outcome: outcome ?? this.outcome,
    resolvedMonth: resolvedMonth ?? this.resolvedMonth,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'clientId': clientId,
    'title': title,
    'fee': fee,
    'headcount': headcount,
    'durationMonths': durationMonths,
    'startMonth': startMonth,
    'penalty': penalty,
    'difficultyPercent': difficultyPercent,
    'memberIds': memberIds,
    if (progressPoints != 0) 'progressPoints': progressPoints,
    if (monthsWorked != 0) 'monthsWorked': monthsWorked,
    if (joinMonths.isNotEmpty) 'joinMonths': joinMonths,
    if (overtimeMonths.isNotEmpty) 'overtimeMonths': overtimeMonths,
    if (answeredMonths.isNotEmpty) 'answeredMonths': answeredMonths,
    if (extensionUsed) 'extensionUsed': true,
    if (extended) 'extended': true,
    if (outcome != null) 'outcome': outcome!.name,
    if (resolvedMonth != null) 'resolvedMonth': resolvedMonth,
  };

  factory PublicDemoContractWorkProject.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid contract work');
    int need(String key, {int min = 0, int max = 1000000000}) {
      final value = raw[key];
      if (value is! int || value < min || value > max) {
        throw FormatException('Invalid contract work $key');
      }
      return value;
    }

    String needText(String key) {
      final value = raw[key];
      if (value is! String || value.isEmpty) {
        throw FormatException('Invalid contract work $key');
      }
      return value;
    }

    List<int> intList(String key) {
      final value = raw[key];
      if (value == null) return const [];
      if (value is! List || value.any((e) => e is! int)) {
        throw FormatException('Invalid contract work $key');
      }
      return List<int>.unmodifiable(value.cast<int>());
    }

    final members = raw['memberIds'];
    if (members is! List || members.any((e) => e is! String)) {
      throw const FormatException('Invalid contract work memberIds');
    }
    final joinRaw = raw['joinMonths'];
    final joins = <String, int>{};
    if (joinRaw != null) {
      if (joinRaw is! Map) {
        throw const FormatException('Invalid contract work joinMonths');
      }
      for (final entry in joinRaw.entries) {
        if (entry.key is! String || entry.value is! int) {
          throw const FormatException('Invalid contract work joinMonths');
        }
        joins[entry.key as String] = entry.value as int;
      }
    }
    final outcomeRaw = raw['outcome'];
    final outcome = PublicDemoContractOutcome.fromName(outcomeRaw);
    if (outcomeRaw != null && outcome == null) {
      throw const FormatException('Invalid contract work outcome');
    }
    final resolved = raw['resolvedMonth'];
    if (resolved != null && resolved is! int) {
      throw const FormatException('Invalid contract work resolvedMonth');
    }
    final ext = raw['extensionUsed'];
    final extended = raw['extended'];
    return PublicDemoContractWorkProject(
      id: needText('id'),
      clientId: needText('clientId'),
      title: needText('title'),
      fee: need('fee'),
      headcount: need('headcount', min: 1, max: 20),
      durationMonths: need('durationMonths', min: 1, max: 24),
      startMonth: need('startMonth', min: 1, max: 1000),
      penalty: need('penalty'),
      difficultyPercent: need('difficultyPercent', min: 10, max: 500),
      memberIds: List.unmodifiable(members.cast<String>()),
      progressPoints: raw['progressPoints'] == null
          ? 0
          : need('progressPoints'),
      monthsWorked: raw['monthsWorked'] == null
          ? 0
          : need('monthsWorked', max: 48),
      joinMonths: Map.unmodifiable(joins),
      overtimeMonths: intList('overtimeMonths'),
      answeredMonths: intList('answeredMonths'),
      extensionUsed: ext == true,
      extended: extended == true,
      outcome: outcome,
      resolvedMonth: resolved as int?,
    );
  }
}

/// 受託案件の状態（[PublicDemoManagementState.contractWorkValue] に入る。
/// 何もなければ保存しない）.
class PublicDemoContractWork {
  const PublicDemoContractWork({
    this.active,
    this.history = const [],
    this.declinedMonths = const [],
    this.ledger = const {},
  });

  static const PublicDemoContractWork empty = PublicDemoContractWork();

  /// 進めている受託案件（同時に1件まで）.
  final PublicDemoContractWorkProject? active;

  /// 終えた案件（納品・失敗）.
  final List<PublicDemoContractWorkProject> history;

  /// 断った（見送った）オファーの月.
  final List<int> declinedMonths;

  /// 月 → その月の締めで動くお金（円。正＝出ていく、負＝入る）.
  /// 残業代・違約金は出ていき、納品の報酬は入る.
  final Map<String, int> ledger;

  bool get isEmpty =>
      active == null &&
      history.isEmpty &&
      declinedMonths.isEmpty &&
      ledger.isEmpty;

  /// [month] の締めで動くお金（正＝出ていく、負＝入る）.
  int cashIn(int month) => ledger['$month'] ?? 0;

  /// [engineerId] が [month] に受託案件の担当か（SESの案件には出せない）.
  bool isStaffed(String engineerId, int month) {
    final project = active;
    return project != null &&
        project.worksIn(month) &&
        project.memberIds.contains(engineerId);
  }

  /// [month] のオファーにもう答えた（受けた・断った）か.
  bool answeredOfferIn(int month) =>
      declinedMonths.contains(month) ||
      active?.startMonth == month ||
      history.any((p) => p.startMonth == month);

  int get deliveredCount =>
      history.where((p) => p.outcome == PublicDemoContractOutcome.delivered).length;
  int get failedCount =>
      history.where((p) => p.outcome == PublicDemoContractOutcome.failed).length;

  /// これまでに受けた案件の数（進行中を含む）.
  int get acceptedCount => history.length + (active == null ? 0 : 1);

  PublicDemoContractWork copyWith({
    PublicDemoContractWorkProject? active,
    bool clearActive = false,
    List<PublicDemoContractWorkProject>? history,
    List<int>? declinedMonths,
    Map<String, int>? ledger,
  }) => PublicDemoContractWork(
    active: clearActive ? null : (active ?? this.active),
    history: List.unmodifiable(history ?? this.history),
    declinedMonths: List.unmodifiable(declinedMonths ?? this.declinedMonths),
    ledger: Map.unmodifiable(ledger ?? this.ledger),
  );

  PublicDemoContractWork withCash(int month, int amount) {
    if (amount == 0) return this;
    final next = {...ledger, '$month': cashIn(month) + amount};
    if (next['$month'] == 0) next.remove('$month');
    return copyWith(ledger: next);
  }

  Map<String, dynamic> toJson() => {
    if (active != null) 'active': active!.toJson(),
    if (history.isNotEmpty) 'history': [for (final p in history) p.toJson()],
    if (declinedMonths.isNotEmpty) 'declinedMonths': declinedMonths,
    if (ledger.isNotEmpty) 'ledger': ledger,
  };

  factory PublicDemoContractWork.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid contract work');
    final activeRaw = raw['active'];
    final historyRaw = raw['history'];
    final declinedRaw = raw['declinedMonths'];
    final ledgerRaw = raw['ledger'];
    if (historyRaw != null && historyRaw is! List) {
      throw const FormatException('Invalid contract work history');
    }
    if (declinedRaw != null &&
        (declinedRaw is! List || declinedRaw.any((e) => e is! int))) {
      throw const FormatException('Invalid contract work declined');
    }
    final ledger = <String, int>{};
    if (ledgerRaw != null) {
      if (ledgerRaw is! Map) {
        throw const FormatException('Invalid contract work ledger');
      }
      for (final entry in ledgerRaw.entries) {
        if (entry.key is! String ||
            int.tryParse(entry.key as String) == null ||
            entry.value is! int) {
          throw const FormatException('Invalid contract work ledger');
        }
        ledger[entry.key as String] = entry.value as int;
      }
    }
    return PublicDemoContractWork(
      active: activeRaw == null
          ? null
          : PublicDemoContractWorkProject.fromJson(activeRaw),
      history: List.unmodifiable([
        for (final p in (historyRaw as List?) ?? const [])
          PublicDemoContractWorkProject.fromJson(p),
      ]),
      declinedMonths: List.unmodifiable(
        ((declinedRaw as List?) ?? const []).cast<int>(),
      ),
      ledger: Map.unmodifiable(ledger),
    );
  }
}

/// 受託案件のルール（オファーの作り方・進み方・結果）.
class PublicDemoContractRules {
  const PublicDemoContractRules._();

  /// 解放: エンジニア5名以上、または信頼度が「信頼」の取引先がある.
  static const int unlockEngineerCount = 5;

  /// オファーが届く最初の月（4・5月は立ち上げで手いっぱい）.
  static const int firstOfferMonth = 6;

  /// 解放されていれば、月ごとにオファーが届く確率（％）.
  static const int offerChancePercent = 50;

  /// 納品の信頼度の上がり・失敗の下がり.
  static const int deliveredTrust = 4;
  static const int failedTrust = -10;

  /// 評判の上がり・下がり.
  static const int deliveredReputation = 2;
  static const int failedReputation = -8;

  /// 担当の満足度の上がり・下がり.
  static const int deliveredSatisfaction = 3;
  static const int failedSatisfaction = -5;

  /// 残業: 今月の進みの倍率（％）と、残業代（月給の割合 ％）.
  static const int overtimeOutputPercent = 125;
  static const int overtimePayPercent = 40;

  /// 残業の疲れ: 1か月目は-6、続けるほど重い（-14まで）.
  static int overtimeSatisfactionDelta(int streakBefore) =>
      -(6 + 4 * streakBefore).clamp(6, 14);

  /// 増員した最初の月の進み（％）.
  static const int newMemberRampPercent = 50;

  /// 増員の上限（必要人数にさらに足せる人数）.
  static const int maxExtraMembers = 2;

  /// 納期交渉が通ると、報酬はこの％になる.
  static const int extensionFeePercent = 90;
  static const int extensionTrustOnSuccess = -2;
  static const int extensionTrustOnFailure = -5;

  /// 納期交渉の通りやすさ（％。取引先の信頼度 [points] から）.
  static int extensionChancePercent(int points) =>
      (35 + points ~/ 2).clamp(30, 85);

  /// 解放されているか.
  static bool unlocked({
    required int engineerCount,
    required PublicDemoClientBook book,
  }) =>
      engineerCount >= unlockEngineerCount ||
      book.trust.values.any((t) => t == PublicDemoClientTrust.trusted);

  /// 解放の理由（画面の一行）.
  static String unlockLabel({
    required int engineerCount,
    required PublicDemoClientBook book,
  }) => engineerCount >= unlockEngineerCount
      ? '社員が$unlockEngineerCount名以上'
      : '信頼の取引先がある';

  /// オファーを出す取引先（信頼度40以上。なければ取引のある会社）.
  static List<String> sourceClients(PublicDemoClientBook book) {
    // 取引先の倒産: 兆しの出た会社・倒れた会社からはオファーが来ない.
    final ids = [
      for (final id in book.trust.keys)
        if (!book.omenMonths.containsKey(id)) id,
    ]..sort();
    final trusted = [for (final id in ids) if (book.pointsOf(id) >= 40) id];
    return trusted.isNotEmpty ? trusted : ids;
  }

  /// 社員の進む力（％。標準＝100）. 力が高いほど速い.
  static int productivityPercent(int capability) =>
      (85 + capability * 50 ~/ 100).clamp(65, 125);

  /// チームの人数による効率（％）. 人が増えるほど連携に手間がかかる
  /// （1人増えるごとに-4、-12まで）.
  static int teamEfficiencyPercent(int members) =>
      100 - ((members - 1) * 4).clamp(0, 12);

  /// 単価（人月）から見た、要求の重さの目安（％）. 単価が高い案件ほど
  /// 要求が重い傾向がある（画面には出さない。プレイヤーは単価から察する）.
  static int difficultyHintFromRate(int ratePerPersonMonth, int tier) =>
      90 + (ratePerPersonMonth - 435000 - tier * 20000) ~/ 2000;

  /// 月ごとのぶれ（％。仕様変更・手戻り・順調など。82〜112）.
  static int noisePercent({
    required int runSeed,
    required String projectId,
    required int month,
  }) {
    final rng = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.contractWork,
      identifier: '$projectId:noise',
    );
    return 80 + rng.nextInt(31);
  }

  /// 納期交渉が通るか.
  static bool extensionAccepted({
    required int runSeed,
    required String projectId,
    required int month,
    required int points,
  }) {
    final rng = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.contractWork,
      identifier: '$projectId:extension',
    );
    return rng.nextInt(100) < extensionChancePercent(points);
  }

  static const List<String> _titles = [
    '基幹システムの再構築',
    '予約サイトの新規開発',
    '在庫管理システムの刷新',
    '社内ポータルの開発',
    'データ分析基盤の構築',
    '決済連携APIの開発',
    'モバイルアプリの受託開発',
    '業務自動化ツールの開発',
  ];

  /// [month] に届くオファー（なければ null）. 種・月・取引先の関係だけで決まる.
  static PublicDemoContractOffer? offerFor({
    required int runSeed,
    required int month,
    required int runEndMonth,
    required int engineerCount,
    required PublicDemoClientBook book,
    required PublicDemoContractWork work,
  }) {
    if (month < firstOfferMonth) return null;
    if (!unlocked(engineerCount: engineerCount, book: book)) return null;
    if (work.active != null || work.answeredOfferIn(month)) return null;
    // 納期の翌月の入金までに、プレイが終わらない長さだけ.
    final maxDuration = runEndMonth - month;
    if (maxDuration < 2) return null;
    final clients = sourceClients(book);
    if (clients.isEmpty) return null;
    final rng = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.contractWork,
      identifier: 'offer',
    );
    if (rng.nextInt(100) >= offerChancePercent) return null;
    final clientId = clients[rng.nextInt(clients.length)];
    final points = book.pointsOf(clientId);
    final tier = points >= 70 ? 2 : (points >= 40 ? 1 : 0);
    final headcount = switch (tier) {
      2 => 2 + rng.nextInt(3),
      1 => 1 + rng.nextInt(3),
      _ => 1 + rng.nextInt(2),
    };
    final durations = [for (var d = 2; d <= 4; d++) if (d <= maxDuration) d];
    final duration = durations[rng.nextInt(durations.length)];
    // 隠れた難度（％）. 信頼が高い取引先ほど、無理の少ない依頼になる.
    final difficulty = switch (tier) {
      2 => 96 + rng.nextInt(31),
      1 => 100 + rng.nextInt(34),
      _ => 104 + rng.nextInt(36),
    };
    // 人月単価: 難度が高いほど高い（察せる手がかり）。信頼が高い取引先は
    // 少し上乗せ。SESの単価と同じくらい（50万円台後半〜80万円台前半）.
    final rate =
        410000 +
        tier * 20000 +
        (difficulty - 90) * 2000 +
        rng.nextInt(6) * 10000;
    final fee = (headcount * duration * rate + 50000) ~/ 100000 * 100000;
    final penalty = (fee * 40 ~/ 100 + 50000) ~/ 100000 * 100000;
    return PublicDemoContractOffer(
      id: 'cw-$month',
      clientId: clientId,
      title: _titles[rng.nextInt(_titles.length)],
      fee: fee,
      headcount: headcount,
      durationMonths: duration,
      startMonth: month,
      penalty: penalty,
      difficultyPercent: difficulty,
    );
  }
}
