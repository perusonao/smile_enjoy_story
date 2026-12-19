import 'public_demo_employee_traits.dart';
import 'public_demo_rng.dart';

/// 社員の私生活エピソード（Owner決定 2026-12-20）.
///
/// 結婚・出産・実家へ帰る・親の介護・趣味の副業・資格取得など、社員ごとの
/// 暮らしの出来事。良い話と困る話を半々にし、対応（お祝い金・休み・何もしない）
/// で満足度と退職予兆が変わる。困る話は、お金か行動1で軽減できる。
///
/// 同じ人には [cooldownMonths] か月あけ、1か月に最大1件。トラブル（素行・勤怠が
/// 低い人に起きる悪い出来事）とは別物で、誰にでも起きる暮らしの出来事.
enum PublicDemoLifeKind {
  wedding('結婚', good: true, story: '結婚することになった。報告を受けた'),
  birth('出産', good: true, story: '子どもが生まれることになった。報告を受けた'),
  certification('資格取得', good: true, story: '難しい資格に合格した。報告を受けた'),
  homePurchase('マイホーム購入', good: true, story: '家を買うことになった。報告を受けた'),
  homecoming('実家へ帰る話', good: false, story: '「実家に帰ることを考えている」と打ち明けた'),
  caregiving('親の介護', good: false, story: '親の介護が必要になり、時間が取れなくなりそうだ'),
  sideBusiness('趣味の副業', good: false, story: '趣味の副業が軌道に乗り、本業に気持ちが向かなくなっている'),
  spouseTransfer('配偶者の転勤', good: false, story: '配偶者の転勤が決まり、引っ越しを考えている');

  const PublicDemoLifeKind(
    this.label, {
    required this.good,
    required this.story,
  });

  final String label;

  /// 良い話か（困る話ではないか）.
  final bool good;

  /// 判断シートの状況の一文.
  final String story;

  /// 困る話は創業メンバー（社長自身）には起きない.
  bool get skipsFounder => !good;

  /// 起きる確率（1万分率）。向上心が高い人は資格・副業が起きやすい.
  int bpFor(PublicDemoTraitBand ambition) {
    const base = 70;
    if (this == certification || this == sideBusiness) {
      return switch (ambition) {
        PublicDemoTraitBand.low => 35,
        PublicDemoTraitBand.medium => base,
        PublicDemoTraitBand.high => 110,
      };
    }
    return base;
  }

  static PublicDemoLifeKind? fromName(Object? name) =>
      values.where((v) => v.name == name).firstOrNull;

  /// 選べる対応（上から順に、お金・行動・何もしない）.
  List<PublicDemoLifeResponse> get responses => switch (this) {
    wedding => const [
      PublicDemoLifeResponse(
        id: giftId,
        label: '結婚祝い金を出す',
        cash: 50000,
        satisfaction: 7,
      ),
      PublicDemoLifeResponse(
        id: leaveId,
        label: '新婚の休みを認める',
        usesAction: true,
        satisfaction: 9,
      ),
      PublicDemoLifeResponse(id: noneId, label: '何もしない', satisfaction: -2),
    ],
    birth => const [
      PublicDemoLifeResponse(
        id: giftId,
        label: '出産祝い金を出す',
        cash: 100000,
        satisfaction: 8,
      ),
      PublicDemoLifeResponse(
        id: leaveId,
        label: '育児の休みを認める',
        usesAction: true,
        satisfaction: 10,
      ),
      PublicDemoLifeResponse(id: noneId, label: '何もしない', satisfaction: -3),
    ],
    certification => const [
      PublicDemoLifeResponse(
        id: giftId,
        label: '合格祝い金を出す',
        cash: 30000,
        satisfaction: 6,
      ),
      PublicDemoLifeResponse(
        id: leaveId,
        label: '資格の勉強会に出る時間を認める',
        usesAction: true,
        satisfaction: 7,
      ),
      PublicDemoLifeResponse(id: noneId, label: '何もしない', satisfaction: -1),
    ],
    homePurchase => const [
      PublicDemoLifeResponse(
        id: giftId,
        label: '新居のお祝い金を出す',
        cash: 50000,
        satisfaction: 6,
      ),
      PublicDemoLifeResponse(
        id: leaveId,
        label: '引っ越しの休みを認める',
        usesAction: true,
        satisfaction: 7,
      ),
      PublicDemoLifeResponse(id: noneId, label: '何もしない', satisfaction: -2),
    ],
    homecoming => const [
      PublicDemoLifeResponse(
        id: giftId,
        label: '帰省の交通費を出す',
        cash: 30000,
        satisfaction: -4,
      ),
      PublicDemoLifeResponse(
        id: leaveId,
        label: '帰省の休みを認め、じっくり話を聞く',
        usesAction: true,
        satisfaction: 2,
      ),
      PublicDemoLifeResponse(
        id: noneId,
        label: '何もしない',
        satisfaction: -10,
        forcesWarning: true,
      ),
    ],
    caregiving => const [
      PublicDemoLifeResponse(
        id: giftId,
        label: '見舞金を出す',
        cash: 100000,
        satisfaction: -5,
      ),
      PublicDemoLifeResponse(
        id: leaveId,
        label: '介護の休みを認める',
        usesAction: true,
        satisfaction: 1,
      ),
      PublicDemoLifeResponse(
        id: noneId,
        label: '何もしない',
        satisfaction: -12,
        forcesWarning: true,
      ),
    ],
    sideBusiness => const [
      PublicDemoLifeResponse(
        id: giftId,
        label: '副業を認めて応援金を出す',
        cash: 20000,
        satisfaction: 3,
      ),
      PublicDemoLifeResponse(
        id: leaveId,
        label: '時間を取って、本業の話し合いをする',
        usesAction: true,
        satisfaction: 4,
      ),
      PublicDemoLifeResponse(
        id: noneId,
        label: '何もしない',
        satisfaction: -6,
        attendanceIssue: true,
      ),
    ],
    spouseTransfer => const [
      PublicDemoLifeResponse(
        id: giftId,
        label: '引っ越しの支援金を出す',
        cash: 150000,
        satisfaction: -4,
      ),
      PublicDemoLifeResponse(
        id: leaveId,
        label: '在宅で続けられないか相談に乗る',
        usesAction: true,
        satisfaction: -1,
      ),
      PublicDemoLifeResponse(
        id: noneId,
        label: '何もしない',
        satisfaction: -14,
        forcesWarning: true,
      ),
    ],
  };

  PublicDemoLifeResponse get unanswered => responses.last;

  PublicDemoLifeResponse? responseFor(String? id) =>
      responses.where((r) => r.id == id).firstOrNull;

  static const String giftId = 'gift';
  static const String leaveId = 'leave';
  static const String noneId = 'none';
}

/// 対応1つ分. お金と行動は答えた時点で払い、満足度などは月末の締めで効く.
class PublicDemoLifeResponse {
  const PublicDemoLifeResponse({
    required this.id,
    required this.label,
    this.cash = 0,
    this.usesAction = false,
    this.satisfaction = 0,
    this.forcesWarning = false,
    this.attendanceIssue = false,
  });

  final String id;
  final String label;
  final int cash;
  final bool usesAction;
  final int satisfaction;

  /// 退職の予兆が出る.
  final bool forcesWarning;

  /// 勤怠の問題として、案件面談に響く（2か月）.
  final bool attendanceIssue;

  bool get isNone => id == PublicDemoLifeKind.noneId;
}

/// 起きた私生活エピソード1件. [month] のうちに対応を選ぶ（結果はその月の締め）.
class PublicDemoLifeEpisode {
  const PublicDemoLifeEpisode({
    required this.engineerId,
    required this.kind,
    required this.month,
    this.responseId,
  });

  final String engineerId;
  final PublicDemoLifeKind kind;
  final int month;
  final String? responseId;

  bool get answered => responseId != null;

  PublicDemoLifeResponse get response =>
      kind.responseFor(responseId) ?? kind.unanswered;

  PublicDemoLifeEpisode withResponse(String id) => PublicDemoLifeEpisode(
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

  factory PublicDemoLifeEpisode.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid life episode');
    final id = raw['engineerId'];
    final kind = PublicDemoLifeKind.fromName(raw['kind']);
    final month = raw['month'];
    final response = raw['response'];
    if (id is! String ||
        kind == null ||
        month is! int ||
        (response != null &&
            (response is! String || kind.responseFor(response) == null))) {
      throw const FormatException('Invalid life episode');
    }
    return PublicDemoLifeEpisode(
      engineerId: id,
      kind: kind,
      month: month,
      responseId: response as String?,
    );
  }
}

/// 私生活エピソードの帳簿.
class PublicDemoLife {
  const PublicDemoLife({this.items = const [], this.lastMonths = const {}});

  static const PublicDemoLife empty = PublicDemoLife();

  /// 同じ人に次のエピソードが起きるまで、あけるべき月数（数か月に1回まで）.
  static const int cooldownMonths = 6;

  /// 今月（と来月）のエピソード.
  final List<PublicDemoLifeEpisode> items;

  /// 社員id → 最後にエピソードが起きた月.
  final Map<String, int> lastMonths;

  bool get isEmpty => items.isEmpty && lastMonths.isEmpty;

  PublicDemoLifeEpisode? episodeIn(String engineerId, int month) => items
      .where((e) => e.engineerId == engineerId && e.month == month)
      .firstOrNull;

  PublicDemoLife copyWith({
    List<PublicDemoLifeEpisode>? items,
    Map<String, int>? lastMonths,
  }) => PublicDemoLife(
    items: List.unmodifiable(items ?? this.items),
    lastMonths: Map.unmodifiable(lastMonths ?? this.lastMonths),
  );

  PublicDemoLife withResponse(String engineerId, int month, String id) =>
      copyWith(
        items: [
          for (final e in items)
            if (e.engineerId == engineerId && e.month == month)
              e.withResponse(id)
            else
              e,
        ],
      );

  /// [month] に [engineerId] に [kind] が起きるかの抽選.
  static bool roll({
    required int runSeed,
    required int month,
    required String engineerId,
    required PublicDemoLifeKind kind,
    required int bp,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.lifeEvents,
        identifier: 'roll:${kind.name}:$engineerId',
      ).nextInt(10000) <
      bp;

  /// 同じ月に複数が当たったとき、どれを出すかの並び（小さいほど先）.
  static int pickOrder({
    required int runSeed,
    required int month,
    required String engineerId,
    required PublicDemoLifeKind kind,
  }) => PublicDemoRng.random(
    runSeed: runSeed,
    month: month,
    namespace: PublicDemoRngNamespace.lifeEvents,
    identifier: 'pick:${kind.name}:$engineerId',
  ).nextInt(1 << 30);

  Map<String, dynamic> toJson() => {
    if (items.isNotEmpty) 'items': [for (final e in items) e.toJson()],
    if (lastMonths.isNotEmpty) 'lastMonths': lastMonths,
  };

  factory PublicDemoLife.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid life');
    final items = raw['items'];
    final months = raw['lastMonths'];
    if ((items != null && items is! List) ||
        (months != null && months is! Map)) {
      throw const FormatException('Invalid life');
    }
    final last = <String, int>{};
    for (final entry in ((months as Map?) ?? const {}).entries) {
      if (entry.key is! String || entry.value is! int) {
        throw const FormatException('Invalid life month');
      }
      last[entry.key as String] = entry.value as int;
    }
    return PublicDemoLife(
      items: List.unmodifiable([
        for (final item in (items as List?) ?? const [])
          PublicDemoLifeEpisode.fromJson(item),
      ]),
      lastMonths: Map.unmodifiable(last),
    );
  }
}
