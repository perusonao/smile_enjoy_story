import 'public_demo_employee_traits.dart';

/// 組織編成（Owner決定 2026-12-20）.
///
/// 社員が6人を超えると組織編成が開く。職種ごとにグループ（開発・営業・総務）
/// を作り、メンバーを割り当て、リーダーを1人決める。単位と役職は人数で開く
/// （課＝主任・課長／部＝部長／本部＝本部長）。
///
/// リーダーの適性は職種ごとの3つのパラメータから決まり、面接・1on1・リーダー
/// としての参画で少しずつ分かる。適性が高いリーダーのグループは好調になり、
/// 適性が低い・人数が多すぎるグループは不調になってリーダーに負荷がかかる.
///
/// 状態は [PublicDemoJourney] の1項目。1度も編成していなければ空で、
/// セーブに1バイトも書かない（以前のセーブはそのまま読める）.

/// グループの職種. 開発部はエンジニア、営業部は営業、総務部は総務.
enum PublicDemoOrgField {
  dev('dev', '開発', 'エンジニア'),
  sales('sales', '営業', '営業'),
  admin('admin', '総務', '総務');

  const PublicDemoOrgField(this.key, this.label, this.memberLabel);

  final String key;
  final String label;
  final String memberLabel;

  /// リーダー適性を決める3つのパラメータ.
  List<PublicDemoTrait> get leaderTraits => switch (this) {
    dev => const [
      PublicDemoTrait.negotiation,
      PublicDemoTrait.sociability,
      PublicDemoTrait.patience,
    ],
    sales => const [
      PublicDemoTrait.negotiation,
      PublicDemoTrait.sociability,
      PublicDemoTrait.proposal,
    ],
    admin => const [
      PublicDemoTrait.sociability,
      PublicDemoTrait.patience,
      PublicDemoTrait.conduct,
    ],
  };

  static PublicDemoOrgField? fromKey(Object? key) =>
      values.where((v) => v.key == key).firstOrNull;
}

/// グループの状態（組織図の色）.
enum PublicDemoOrgState {
  good('好調'),
  normal('普通'),
  bad('不調');

  const PublicDemoOrgState(this.label);

  final String label;
}

/// リーダー適性の帯.
enum PublicDemoLeaderFit {
  high('高'),
  mid('中'),
  low('低');

  const PublicDemoLeaderFit(this.label);

  final String label;
}

/// グループ1つ.
class PublicDemoOrgGroup {
  const PublicDemoOrgGroup({
    required this.id,
    required this.field,
    required this.createdMonth,
    this.rank = 0,
    this.memberIds = const [],
    this.leaderId,
    this.allowance = 0,
    this.leaveUntil,
    this.strain = 0,
    this.mood = PublicDemoOrgRules.initialMood,
    this.leadingMonths = 0,
    this.fit,
  });

  final String id;
  final PublicDemoOrgField field;
  final int createdMonth;

  /// 役職（0=主任・1=課長・2=部長・3=本部長）.
  final int rank;
  final List<String> memberIds;
  final String? leaderId;

  /// リーダー手当（円/月）.
  final int allowance;

  /// リーダーの休職が明ける月（この月の前までは休職中）.
  final int? leaveUntil;

  /// 負荷が高い月が続いた回数.
  final int strain;

  /// 満足度を持たない社員（営業・総務）がリーダーのときの気分（0〜100）.
  final int mood;

  /// リーダーとして参画した月数（適性が少しずつ分かる）.
  final int leadingMonths;

  /// リーダーの適性点（0〜6）の控え. 締めと編成のたびに本人の今のパラメータ
  /// から更新する（効きを計算する側がパラメータを引かなくて済む）.
  final int? fit;

  bool get hasLeader => leaderId != null;

  bool onLeaveIn(int month) => leaveUntil != null && month < leaveUntil!;

  /// 「開発課」「営業部」「開発本部」.
  String get name => '${field.label}${PublicDemoOrgRules.unitLabelOf(rank)}';

  /// 役職名（リーダーがいなければ null）.
  String? get title => hasLeader ? PublicDemoOrgRules.titleOf(rank) : null;

  PublicDemoOrgGroup copyWith({
    int? rank,
    List<String>? memberIds,
    String? leaderId,
    bool clearLeader = false,
    int? allowance,
    int? leaveUntil,
    bool clearLeave = false,
    int? strain,
    int? mood,
    int? leadingMonths,
    int? fit,
    bool clearFit = false,
  }) => PublicDemoOrgGroup(
    id: id,
    field: field,
    createdMonth: createdMonth,
    rank: rank ?? this.rank,
    memberIds: List.unmodifiable(memberIds ?? this.memberIds),
    leaderId: clearLeader ? null : (leaderId ?? this.leaderId),
    allowance: allowance ?? this.allowance,
    leaveUntil: clearLeave ? null : (leaveUntil ?? this.leaveUntil),
    strain: strain ?? this.strain,
    mood: (mood ?? this.mood).clamp(0, 100),
    leadingMonths: leadingMonths ?? this.leadingMonths,
    fit: clearFit ? null : (fit ?? this.fit),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'field': field.key,
    'created': createdMonth,
    if (rank != 0) 'rank': rank,
    'members': memberIds,
    if (leaderId != null) 'leader': leaderId,
    if (allowance != 0) 'allowance': allowance,
    if (leaveUntil != null) 'leave': leaveUntil,
    if (strain != 0) 'strain': strain,
    if (mood != PublicDemoOrgRules.initialMood) 'mood': mood,
    if (leadingMonths != 0) 'leading': leadingMonths,
    if (fit != null) 'fit': fit,
  };

  factory PublicDemoOrgGroup.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid org group');
    final id = raw['id'];
    final field = PublicDemoOrgField.fromKey(raw['field']);
    final created = raw['created'];
    final rank = raw['rank'] ?? 0;
    final members = raw['members'];
    final leader = raw['leader'];
    final allowance = raw['allowance'] ?? 0;
    final leave = raw['leave'];
    final strain = raw['strain'] ?? 0;
    final mood = raw['mood'] ?? PublicDemoOrgRules.initialMood;
    final leading = raw['leading'] ?? 0;
    final fit = raw['fit'];
    if (id is! String ||
        field == null ||
        created is! int ||
        rank is! int ||
        rank < 0 ||
        rank > PublicDemoOrgRules.maxRank ||
        members is! List ||
        (leader != null && leader is! String) ||
        allowance is! int ||
        !PublicDemoOrgRules.allowanceTiers.contains(allowance) ||
        (leave != null && leave is! int) ||
        strain is! int ||
        mood is! int ||
        leading is! int ||
        (fit != null && (fit is! int || fit < 0 || fit > 6))) {
      throw const FormatException('Invalid org group');
    }
    final ids = [
      for (final m in members)
        if (m is String) m else throw const FormatException('Invalid member'),
    ];
    if (leader != null && !ids.contains(leader)) {
      throw const FormatException('Leader is not a member');
    }
    return PublicDemoOrgGroup(
      id: id,
      field: field,
      createdMonth: created,
      rank: rank,
      memberIds: List.unmodifiable(ids),
      leaderId: leader as String?,
      allowance: allowance,
      leaveUntil: leave as int?,
      strain: strain,
      mood: mood.clamp(0, 100),
      leadingMonths: leading,
      fit: fit as int?,
    );
  }
}

/// 組織の帳簿（journey の一部. 空ならセーブに書かない）.
class PublicDemoOrganization {
  const PublicDemoOrganization({this.groups = const [], this.serial = 0});

  static const PublicDemoOrganization empty = PublicDemoOrganization();

  final List<PublicDemoOrgGroup> groups;

  /// グループIDの連番.
  final int serial;

  bool get isEmpty => groups.isEmpty && serial == 0;

  PublicDemoOrgGroup? groupOf(String personId) =>
      groups.where((g) => g.memberIds.contains(personId)).firstOrNull;

  PublicDemoOrgGroup? groupById(String id) =>
      groups.where((g) => g.id == id).firstOrNull;

  PublicDemoOrgGroup? groupLedBy(String personId) =>
      groups.where((g) => g.leaderId == personId).firstOrNull;

  Iterable<PublicDemoOrgGroup> ofField(PublicDemoOrgField field) =>
      groups.where((g) => g.field == field);

  PublicDemoOrganization replace(PublicDemoOrgGroup group) =>
      PublicDemoOrganization(
        groups: List.unmodifiable([
          for (final g in groups) g.id == group.id ? group : g,
        ]),
        serial: serial,
      );

  PublicDemoOrganization withGroup(PublicDemoOrgGroup group) =>
      PublicDemoOrganization(
        groups: List.unmodifiable([...groups, group]),
        serial: serial + 1,
      );

  PublicDemoOrganization without(String groupId) => PublicDemoOrganization(
    groups: List.unmodifiable(groups.where((g) => g.id != groupId)),
    serial: serial,
  );

  Map<String, dynamic> toJson() => {
    'groups': [for (final g in groups) g.toJson()],
    if (serial != 0) 'serial': serial,
  };

  factory PublicDemoOrganization.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid organization');
    final groups = raw['groups'];
    final serial = raw['serial'] ?? 0;
    if (groups is! List || serial is! int) {
      throw const FormatException('Invalid organization');
    }
    final parsed = [for (final g in groups) PublicDemoOrgGroup.fromJson(g)];
    final seen = <String>{};
    for (final g in parsed) {
      for (final id in g.memberIds) {
        if (!seen.add(id)) {
          throw const FormatException('Member in two groups');
        }
      }
    }
    return PublicDemoOrganization(
      groups: List.unmodifiable(parsed),
      serial: serial,
    );
  }
}

/// リーダーの仕事の状態（負荷が変わる）.
enum PublicDemoLeaderWork {
  /// 客先に参画中（客先が忙しい時期は負荷が増える）.
  onSite,

  /// 待機中・営業・マネージャー・総務（負荷が軽い）.
  light,
}

/// グループの今月の様子（画面と締めが同じ値を読む）.
class PublicDemoGroupStatus {
  const PublicDemoGroupStatus({
    required this.group,
    required this.fit,
    required this.state,
    required this.score,
    required this.load,
    required this.over,
    required this.leaderless,
    required this.onLeave,
    required this.leaderDelta,
    required this.memberDelta,
    required this.floorBonus,
    required this.interviewBonus,
    required this.sharesExperience,
    required this.unfair,
  });

  final PublicDemoOrgGroup group;

  /// リーダーの適性（0〜6. リーダーなしは null）.
  final int? fit;
  final PublicDemoOrgState state;
  final int score;

  /// リーダーの負荷（0〜8）.
  final int load;

  /// 役職の目安人数を超えた人数.
  final int over;
  final bool leaderless;
  final bool onLeave;

  /// 月末にリーダー本人の満足度（気分）に足す分.
  final int leaderDelta;

  /// 月末にメンバーの満足度に足す分.
  final int memberDelta;

  /// メンバーの満足度の下限に足す分（定着）.
  final int floorBonus;

  /// 案件面談の見込みに足す分.
  final int interviewBonus;

  /// 分野の経験が共有される.
  final bool sharesExperience;

  /// 手当が他のグループより大きく少ない.
  final bool unfair;

  PublicDemoLeaderFit? get fitBand =>
      fit == null ? null : PublicDemoOrgRules.fitBandOf(fit!);
}

/// 組織編成の決まり（数字はここだけに置く）.
class PublicDemoOrgRules {
  const PublicDemoOrgRules._();

  /// 組織編成が開く社員数（ひより・営業を含む会社の人数）.
  static const int openHeadcount = 6;

  /// グループは全体でこの数まで.
  static const int maxGroups = 4;

  static const int maxRank = 3;
  static const int initialMood = 60;

  /// 役職名.
  static const List<String> titles = ['主任', '課長', '部長', '本部長'];
  static String titleOf(int rank) => titles[rank];

  /// 単位名（課・課・部・本部）.
  static String unitLabelOf(int rank) =>
      rank <= 1 ? '課' : (rank == 2 ? '部' : '本部');

  /// 役職ごとの目安人数（リーダーを含む）. これを超えると逆効果.
  static const List<int> span = [3, 5, 9, 15];
  static int spanOf(int rank) => span[rank];

  /// 役職に上げられる会社の人数・グループの人数.
  /// 課（主任・課長）は最初から、部・本部は会社が大きくなると選べる.
  static const List<int> companyToRank = [6, 6, 10, 16];
  static const List<int> groupToRank = [1, 3, 5, 8];

  static bool rankUnlocked(int rank, {required int company}) =>
      company >= companyToRank[rank];

  static bool rankAllowed(
    int rank, {
    required int company,
    required int groupSize,
  }) => rankUnlocked(rank, company: company) && groupSize >= groupToRank[rank];

  /// 開く条件の文.
  static String rankConditionLabel(int rank) =>
      '${titles[rank]}：会社${companyToRank[rank]}人・グループ${groupToRank[rank]}人から';

  /// リーダー手当の段階（円/月）.
  static const List<int> allowanceTiers = [0, 10000, 30000, 50000];

  /// 手当の差がこれ以上あるグループの、少ない側が不満になる.
  static const int unfairGap = 30000;

  /// リーダー手当の満足度（月）. 払わないと不満がたまる.
  static int allowanceDelta(int allowance) => allowance <= 0
      ? -2
      : allowance <= 10000
      ? 1
      : allowance <= 30000
      ? 3
      : 4;

  /// 降格・解散・昇進のときのリーダー本人の満足度.
  static const int demoteDelta = -14;
  static const int demoteExplainedDelta = -5;
  static const int promoteDelta = 6;
  static const int dissolveDelta = -6;
  static const int leaveDelta = -8;

  /// 好調なグループの効き（開発部）: メンバーの満足度（偶数月に）・満足度の下限・
  /// 案件面談の見込み.
  static const int goodMemberDelta = 1;
  static const int goodFloorBonus = 1;
  static const int goodInterviewBonus = 1;

  /// 客先が忙しい時期（年の中の月）. 参画中のリーダーの負荷が増える.
  static const Set<int> busyMonthsOfYear = {3, 9, 12};

  /// 負荷が高い（休職に近づく）線.
  static const int strainLoad = 5;

  /// 負荷がこの線以上だと、リーダーに退職予兆が出る.
  static const int warningLoad = 7;

  /// 開発部が好調なとき、共有される分野の経験（月）.
  static const int sharedExperienceMonths = 1;

  /// 休職は何か月か（締めの月の翌月から）.
  static const int leaveMonths = 2;

  /// 適性点（0〜6）の帯.
  static PublicDemoLeaderFit fitBandOf(int fit) => fit >= 5
      ? PublicDemoLeaderFit.high
      : (fit >= 3 ? PublicDemoLeaderFit.mid : PublicDemoLeaderFit.low);

  static int _points(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => 2,
    PublicDemoTraitBand.medium => 1,
    PublicDemoTraitBand.low => 0,
  };

  /// 3つのパラメータの帯から適性点（0〜6）.
  static int fitOf(Iterable<PublicDemoTraitBand> bands) =>
      bands.fold<int>(0, (sum, band) => sum + _points(band));

  /// グループの今月の様子を決める.
  ///
  /// [fit] はリーダーの適性点（リーダーなしは null）. [work] はリーダーの仕事.
  /// [otherAllowances] は他のグループ（リーダーがいる）の手当.
  static PublicDemoGroupStatus statusOf({
    required PublicDemoOrgGroup group,
    required int? fit,
    required PublicDemoLeaderWork work,
    required int month,
    required Iterable<int> otherAllowances,
  }) {
    final size = group.memberIds.length;
    final onLeave = group.onLeaveIn(month);
    final leaderless = !group.hasLeader || fit == null;
    final over = leaderless ? 0 : (size - spanOf(group.rank)).clamp(0, 99);
    final band = leaderless ? null : fitBandOf(fit);
    final fitScore = switch (band) {
      null => 0,
      PublicDemoLeaderFit.high => 3,
      PublicDemoLeaderFit.mid => 1,
      PublicDemoLeaderFit.low => -3,
    };
    var load = 0;
    if (!leaderless) {
      load += over * 2;
      load += switch (band!) {
        PublicDemoLeaderFit.high => -1,
        PublicDemoLeaderFit.mid => 1,
        PublicDemoLeaderFit.low => 2,
      };
      if (size >= 4) load += 1;
      if (work == PublicDemoLeaderWork.onSite) {
        load += 1;
        if (busyMonthsOfYear.contains(((month - 1) % 12) + 1)) load += 1;
      }
      load = load.clamp(0, 8);
    }
    final overloaded = load >= strainLoad;
    var score = fitScore - (over > 3 ? 3 : over) - (overloaded ? 1 : 0);
    var state = score >= 3
        ? PublicDemoOrgState.good
        : (score <= -2 ? PublicDemoOrgState.bad : PublicDemoOrgState.normal);
    if (leaderless) {
      state = onLeave && group.hasLeader
          ? PublicDemoOrgState.bad
          : PublicDemoOrgState.normal;
      score = 0;
    }
    final unfair =
        !leaderless &&
        otherAllowances.any((other) => other - group.allowance >= unfairGap);
    final leaderDelta = leaderless
        ? 0
        : allowanceDelta(group.allowance) +
              (load >= 3 ? -(load - 2) : 0) +
              (unfair ? -2 : 0);
    final memberDelta = leaderless
        ? 0
        : switch (state) {
                PublicDemoOrgState.good => month.isEven ? goodMemberDelta : 0,
                PublicDemoOrgState.normal => 0,
                PublicDemoOrgState.bad => -3,
              } -
              (over > 2 ? 2 : over) -
              (unfair ? 1 : 0);
    final floorBonus = leaderless
        ? 0
        : switch (state) {
            PublicDemoOrgState.good => goodFloorBonus,
            PublicDemoOrgState.normal =>
              band == PublicDemoLeaderFit.mid ? 1 : 0,
            PublicDemoOrgState.bad => 0,
          };
    final interviewBonus = leaderless
        ? 0
        : switch (state) {
            PublicDemoOrgState.good => goodInterviewBonus,
            PublicDemoOrgState.normal =>
              band == PublicDemoLeaderFit.mid ? 1 : 0,
            PublicDemoOrgState.bad => -4,
          };
    return PublicDemoGroupStatus(
      group: group,
      fit: leaderless ? null : fit,
      state: state,
      score: score,
      load: load,
      over: over,
      leaderless: leaderless,
      onLeave: onLeave,
      leaderDelta: leaderDelta,
      memberDelta: memberDelta,
      floorBonus: floorBonus,
      interviewBonus: interviewBonus,
      sharesExperience: !leaderless && state == PublicDemoOrgState.good,
      unfair: unfair,
    );
  }

  /// リーダーの月の人件費（手当 × 会社の負担率）は呼び出し側で掛ける.
  static int allowanceCostOf(PublicDemoOrgGroup group, int month) =>
      group.hasLeader && !group.onLeaveIn(month) ? group.allowance : 0;
}
