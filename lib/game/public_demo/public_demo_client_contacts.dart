import 'public_demo_client_persona.dart';
import 'public_demo_rng.dart';

/// 客先担当者との関係（Owner決定 2026-12-20）.
///
/// 取引先ごとに担当者（名前・顔）がいて、関係値（0〜100）が上がると、その
/// 取引先の案件の面談に通りやすく（優先紹介）、単価交渉が通りやすくなる。
/// 帰社日（担当者への報告）や接待（行動1＋費用）で上がる。担当者が異動すると、
/// 新しい担当者との関係は0から。顔は取引先の既存の絵を使う.

/// 関係の段階.
enum PublicDemoContactTier {
  stranger('面識なし', 0, 0, 0),
  acquaintance('顔見知り', 20, 2, 5),
  close('懇意', 45, 4, 10),
  ally('盟友', 70, 6, 15);

  const PublicDemoContactTier(
    this.label,
    this.from,
    this.proposalBonus,
    this.negotiationBonus,
  );

  final String label;

  /// この関係値から.
  final int from;

  /// 案件の面談の合格見込みに足す分（優先紹介）.
  final int proposalBonus;

  /// 単価交渉の成功率に足す分.
  final int negotiationBonus;

  static PublicDemoContactTier of(int relation) => values.lastWhere(
    (t) => relation >= t.from,
    orElse: () => PublicDemoContactTier.stranger,
  );
}

/// 取引先ごとの担当者の今の状態. 初めの担当者で関係値0のときは持たない.
class PublicDemoContactState {
  const PublicDemoContactState({
    this.generation = 0,
    this.relation = 0,
    this.sinceMonth = 0,
    this.lastEntertainMonth,
  });

  /// 何人目の担当者か（0が最初）.
  final int generation;
  final int relation;

  /// 今の担当者になった月（最初は0）.
  final int sinceMonth;

  /// 最後に接待した月.
  final int? lastEntertainMonth;

  bool get isDefault =>
      generation == 0 &&
      relation == 0 &&
      sinceMonth == 0 &&
      lastEntertainMonth == null;

  PublicDemoContactState copyWith({
    int? generation,
    int? relation,
    int? sinceMonth,
    int? lastEntertainMonth,
  }) => PublicDemoContactState(
    generation: generation ?? this.generation,
    relation: relation ?? this.relation,
    sinceMonth: sinceMonth ?? this.sinceMonth,
    lastEntertainMonth: lastEntertainMonth ?? this.lastEntertainMonth,
  );

  Map<String, dynamic> toJson() => {
    if (generation != 0) 'generation': generation,
    if (relation != 0) 'relation': relation,
    if (sinceMonth != 0) 'sinceMonth': sinceMonth,
    if (lastEntertainMonth != null) 'lastEntertainMonth': lastEntertainMonth,
  };

  factory PublicDemoContactState.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid contact');
    int field(String key, {int fallback = 0}) {
      final v = raw[key];
      if (v == null) return fallback;
      if (v is! int || v < 0) throw const FormatException('Invalid contact');
      return v;
    }

    final relation = field('relation');
    if (relation > PublicDemoContacts.maxRelation) {
      throw const FormatException('Invalid contact');
    }
    final entertained = raw['lastEntertainMonth'];
    if (entertained != null && entertained is! int) {
      throw const FormatException('Invalid contact');
    }
    return PublicDemoContactState(
      generation: field('generation'),
      relation: relation,
      sinceMonth: field('sinceMonth'),
      lastEntertainMonth: entertained as int?,
    );
  }
}

/// 担当者の帳簿.
class PublicDemoContacts {
  const PublicDemoContacts({this.byClient = const {}});

  static const PublicDemoContacts empty = PublicDemoContacts();

  static const int maxRelation = 100;

  // ---- 数値（仕様外で決めた値。PR本文に書く） ----

  /// 接待: 費用（円）・関係値の上がり・同じ取引先は月に1回まで.
  static const int entertainCost = 30000;
  static const int entertainGain = 15;

  /// 帰社日に、社員が来ている現場の担当者に報告して上がる関係値.
  static const int returnDayGain = 3;

  /// 異動: 1か月ごとの確率（1万分率）. 今の担当者になって [minTenureMonths]
  /// か月は異動しない.
  static const int transferBp = 250;
  static const int minTenureMonths = 6;

  final Map<String, PublicDemoContactState> byClient;

  bool get isEmpty => byClient.isEmpty;

  PublicDemoContactState stateOf(String clientId) =>
      byClient[clientId] ?? const PublicDemoContactState();

  int relationOf(String clientId) => stateOf(clientId).relation;

  PublicDemoContactTier tierOf(String clientId) =>
      PublicDemoContactTier.of(relationOf(clientId));

  /// 案件の面談の合格見込みに足す分（優先紹介）.
  int proposalBonusOf(String clientId) => tierOf(clientId).proposalBonus;

  /// 単価交渉の成功率に足す分.
  int negotiationBonusOf(String clientId) => tierOf(clientId).negotiationBonus;

  PublicDemoContacts withState(String clientId, PublicDemoContactState s) {
    final next = {...byClient};
    if (s.isDefault) {
      next.remove(clientId);
    } else {
      next[clientId] = s;
    }
    return PublicDemoContacts(byClient: Map.unmodifiable(next));
  }

  PublicDemoContacts withRelationDelta(String clientId, int delta) {
    final s = stateOf(clientId);
    final value = (s.relation + delta).clamp(0, maxRelation);
    return withState(clientId, s.copyWith(relation: value));
  }

  /// 担当者の名前.
  String nameOf(String clientId, {required int runSeed}) {
    final generation = stateOf(clientId).generation;
    final persona = PublicDemoClientPersona.forClientId(clientId);
    if (generation == 0) return persona?.contactName ?? '担当者';
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: 0,
      namespace: PublicDemoRngNamespace.clientContacts,
      identifier: 'name:$clientId:$generation',
    );
    final own = persona?.contactName;
    final pool = [
      for (final n in successorNames)
        if (n != own) n,
    ];
    return pool[random.nextInt(pool.length)];
  }

  /// 異動で来る担当者の名前の候補（表示専用）.
  static const List<String> successorNames = [
    '石田 恭平',
    '森本 彩',
    '長谷川 隼',
    '菊地 理恵',
    '村上 陽介',
    '内田 千尋',
    '松岡 悠',
    '西川 麻衣',
  ];

  /// [month] に [clientId] の担当者が異動するか.
  bool transfers({
    required int runSeed,
    required int month,
    required String clientId,
  }) {
    final s = stateOf(clientId);
    if (month - s.sinceMonth < minTenureMonths) return false;
    return PublicDemoRng.random(
          runSeed: runSeed,
          month: month,
          namespace: PublicDemoRngNamespace.clientContacts,
          identifier: 'transfer:$clientId',
        ).nextInt(10000) <
        transferBp;
  }

  /// 異動後: 担当者が替わり、関係値は0に戻る.
  PublicDemoContacts transferred(String clientId, int month) {
    final s = stateOf(clientId);
    return withState(
      clientId,
      PublicDemoContactState(generation: s.generation + 1, sinceMonth: month),
    );
  }

  Map<String, dynamic> toJson() => {
    for (final e in byClient.entries) e.key: e.value.toJson(),
  };

  factory PublicDemoContacts.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid contacts');
    final map = <String, PublicDemoContactState>{};
    for (final e in raw.entries) {
      if (e.key is! String) throw const FormatException('Invalid contacts');
      final s = PublicDemoContactState.fromJson(e.value);
      if (!s.isDefault) map[e.key as String] = s;
    }
    return PublicDemoContacts(byClient: Map.unmodifiable(map));
  }
}
