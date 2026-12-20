import 'public_demo_rng.dart';

/// 節目演出（Owner決定 2026-12-20）.
///
/// 通算100人月・創業1年・社員10人・企業価値の節目で、小さな演出（ひよりの言葉
/// ＋社員の顔＋数字）を出す。年末の忘年会では、社員の本音が1人1行こぼれる。
/// 数字の達成を祝う場で、ゲームの数字（お金・満足度）は動かさない.
enum PublicDemoMilestoneKind {
  personMonths100('通算100人月', figureLabel: '人月'),
  firstAnniversary('創業1年', figureLabel: '年'),
  staff10('社員10人', figureLabel: '人'),
  valueReached('企業価値の節目', figureLabel: '円'),
  yearEndParty('年末の忘年会', figureLabel: '円'),
  hiyoriGrowth('ひよりの成長', figureLabel: '段階'),

  /// 社員旅行（2026-12-20）: 行った人の本音と私生活の話が1人1行こぼれる.
  companyTrip('社員旅行', figureLabel: '人');

  const PublicDemoMilestoneKind(this.title, {required this.figureLabel});

  final String title;
  final String figureLabel;

  static PublicDemoMilestoneKind? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;
}

/// 演出1件（見せるまで残す）.
class PublicDemoScene {
  const PublicDemoScene({
    required this.kind,
    required this.month,
    this.figure = 0,
    this.lines = const [],
  });

  final PublicDemoMilestoneKind kind;

  /// 達成した月（締めた月）.
  final int month;

  /// 達成した数字（人月・年・人・企業価値の円）.
  final int figure;

  /// 忘年会の本音（社員id → 一言）.
  final List<({String engineerId, String text})> lines;

  /// 同じ演出を二度出さないための鍵.
  String get key => kind == PublicDemoMilestoneKind.valueReached
      ? 'value:$figure'
      : kind == PublicDemoMilestoneKind.yearEndParty
      ? 'party:$month'
      : kind == PublicDemoMilestoneKind.hiyoriGrowth
      ? 'hiyori:$figure'
      : kind == PublicDemoMilestoneKind.companyTrip
      ? 'trip:$month'
      : kind.name;

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'month': month,
    if (figure != 0) 'figure': figure,
    if (lines.isNotEmpty)
      'lines': [
        for (final l in lines) {'id': l.engineerId, 'text': l.text},
      ],
  };

  factory PublicDemoScene.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid scene');
    final kind = PublicDemoMilestoneKind.fromName(raw['kind']);
    final month = raw['month'];
    final figure = raw['figure'] ?? 0;
    final lines = raw['lines'];
    if (kind == null ||
        month is! int ||
        figure is! int ||
        (lines != null && lines is! List)) {
      throw const FormatException('Invalid scene');
    }
    return PublicDemoScene(
      kind: kind,
      month: month,
      figure: figure,
      lines: [
        for (final l in (lines as List?) ?? const [])
          if (l is Map && l['id'] is String && l['text'] is String)
            (engineerId: l['id'] as String, text: l['text'] as String)
          else
            throw const FormatException('Invalid scene line'),
      ],
    );
  }
}

/// 節目の帳簿.
class PublicDemoMilestones {
  const PublicDemoMilestones({
    this.personMonths = 0,
    this.reached = const {},
    this.pending = const [],
  });

  static const PublicDemoMilestones empty = PublicDemoMilestones();

  /// 企業価値の節目（円）.
  static const List<int> valueSteps = [5000000, 10000000, 20000000, 50000000];

  /// 通算の人月（参画している人数の月ごとの合計）.
  final int personMonths;

  /// 達成して演出を出した（出す予定の）節目の鍵.
  final Set<String> reached;

  /// まだ見せていない演出.
  final List<PublicDemoScene> pending;

  bool get isEmpty => personMonths == 0 && reached.isEmpty && pending.isEmpty;

  PublicDemoMilestones copyWith({
    int? personMonths,
    Set<String>? reached,
    List<PublicDemoScene>? pending,
  }) => PublicDemoMilestones(
    personMonths: personMonths ?? this.personMonths,
    reached: Set.unmodifiable(reached ?? this.reached),
    pending: List.unmodifiable(pending ?? this.pending),
  );

  PublicDemoScene? get nextScene => pending.firstOrNull;

  /// 今の演出を見せ終えた.
  PublicDemoMilestones withoutFirstScene() =>
      copyWith(pending: pending.skip(1).toList());

  /// 締めの終わりに、新しく達成した節目の演出を足す（日本語の鍵で重複を避ける）.
  PublicDemoMilestones withScenes(List<PublicDemoScene> scenes) {
    if (scenes.isEmpty) return this;
    final fresh = [
      for (final s in scenes)
        if (!reached.contains(s.key)) s,
    ];
    if (fresh.isEmpty) return this;
    return copyWith(
      reached: {...reached, for (final s in fresh) s.key},
      pending: [...pending, ...fresh],
    );
  }

  /// 企業価値の節目のうち、[value] で届いたもの（まだ出していない最も高い1つ）.
  int? valueStepFor(int value) {
    // すでに出した最も高い節目より下は出さない（いっぺんに越えても1回）.
    var floor = 0;
    for (final step in valueSteps) {
      if (reached.contains('value:$step') && step > floor) floor = step;
    }
    int? best;
    for (final step in valueSteps) {
      if (value >= step && step > floor) best = step;
    }
    return best;
  }

  Map<String, dynamic> toJson() => {
    if (personMonths != 0) 'personMonths': personMonths,
    if (reached.isNotEmpty) 'reached': reached.toList()..sort(),
    if (pending.isNotEmpty) 'pending': [for (final s in pending) s.toJson()],
  };

  factory PublicDemoMilestones.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid milestones');
    final months = raw['personMonths'] ?? 0;
    final reached = raw['reached'];
    final pending = raw['pending'];
    if (months is! int ||
        months < 0 ||
        (reached != null && reached is! List) ||
        (pending != null && pending is! List)) {
      throw const FormatException('Invalid milestones');
    }
    return PublicDemoMilestones(
      personMonths: months,
      reached: Set.unmodifiable({
        for (final r in (reached as List?) ?? const [])
          if (r is String) r else throw const FormatException('Invalid key'),
      }),
      pending: List.unmodifiable([
        for (final s in (pending as List?) ?? const [])
          PublicDemoScene.fromJson(s),
      ]),
    );
  }
}

/// 忘年会で社員がこぼす本音（1人1行）.
class PublicDemoPartyTalk {
  const PublicDemoPartyTalk._();

  /// 満足度・状況から本音の種類を決め、同じ種類の中から(シード, 人)で選ぶ.
  static String lineFor({
    required int runSeed,
    required int month,
    required String engineerId,
    required int satisfaction,
    required bool warned,
    required bool waiting,
    required bool highAmbition,
  }) {
    final pool = warned
        ? _warned
        : satisfaction < 35
        ? _low
        : waiting
        ? _waiting
        : satisfaction >= 75
        ? _high
        : highAmbition
        ? _ambitious
        : satisfaction >= 50
        ? _middle
        : _tired;
    final i = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.milestones,
      identifier: 'party:$engineerId',
    ).nextInt(pool.length);
    return pool[i];
  }

  static const List<String> _high = [
    'この会社で働けて、ほんとによかったです。',
    '来年も、みんなと一緒にやっていきたいな。',
    '正直、毎月の給料日より今日のほうが楽しいです。',
  ];
  static const List<String> _middle = [
    '忙しいけど、なんだかんだ楽しいです。',
    '来年は、もう少し大きな案件をやってみたい。',
    'まあ、悪くない1年でした。',
  ];
  static const List<String> _ambitious = [
    '来年は資格を取って、単価を上げたいです。',
    'もっと上を目指したい。次の現場が楽しみです。',
    '今年の経験を、来年の武器にします。',
  ];
  static const List<String> _tired = [
    '正直、もう少し休みたい…（小声）',
    'ちょっと疲れが溜まってます。でも言えない。',
    '飲まないとやってられない日もありますね。',
  ];
  static const List<String> _waiting = [
    '早く次の現場に入りたいです。',
    '待機が長いと、やっぱり焦ります。',
    '次こそ、いい現場に当たりますように。',
  ];
  static const List<String> _low = [
    '転職サイトを、つい見てしまう夜があります。',
    '今日は楽しいけど、明日からまた不安です。',
    '本音を言うと、このままでいいのか迷ってます。',
  ];
  static const List<String> _warned = [
    '実は…辞めるかどうか、まだ迷っています。',
    'この会社が嫌なわけじゃないんです。ただ、少し疲れました。',
    '社長、あとで少し話を聞いてもらえますか。',
  ];
}
