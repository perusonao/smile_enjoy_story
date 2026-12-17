import 'public_demo_recruitment_medium.dart';
import 'public_demo_rng.dart';

/// 営業担当の応募者（2026-12-17 Owner指摘）.
///
/// 営業担当は初月から雇えない。募集が開いた後、求人を出した月に
/// 技術者の応募者とは別に、営業の応募が来ることがある。技術者と同じく
/// 履歴書 → 面接（行動1）→ 採用の提示（成功率つき）→ 翌月入社 で進む.
/// 早川 誠は固定の採用カードではなく、営業の応募者の一人として来る.
class PublicDemoSalesApplicant {
  const PublicDemoSalesApplicant({
    required this.id,
    required this.name,
    required this.background,
    required this.appliedMonth,
    this.interviewed = false,
  });

  final String id;
  final String name;

  /// 履歴書の一行（経歴）. 働きは全員同じ（行動+2、月給は固定）.
  final String background;
  final int appliedMonth;

  /// 面接（行動1）が済んだか.
  final bool interviewed;

  /// 営業の応募者の顔ぶれ. 来た順に、シードでずらして選ぶ.
  static const List<({String name, String background})> pool = [
    (name: '早川 誠', background: '法人営業6年・SES営業の経験あり'),
    (name: '小野 美咲', background: '人材紹介の営業4年・IT業界は2年'),
    (name: '真田 修', background: 'IT商社の営業8年・前職は課長'),
  ];

  /// 有料の求人で営業の応募が来る確率（%）.
  static const int paidArrivalChance = 50;

  /// 無料の求人で営業の応募が来る確率（%）.
  static const int freeArrivalChance = 30;

  /// 採用を提示して、入社を決めてくれる確率（%）.
  static const int baseOfferChance = 70;

  /// 評判が低いとき、入社を決めてくれる確率から引く分（%）.
  static const int lowReputationPenalty = 15;

  /// 求人を出した月に営業の応募が来るか（[runSeed]・[month]・媒体で決まる）.
  static bool arrives({
    required int runSeed,
    required int month,
    required PublicDemoRecruitmentMedium medium,
  }) {
    final roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.recruitmentCandidate,
      identifier: 'sales-applicant:${medium.name}',
    ).nextInt(100);
    final chance = medium == PublicDemoRecruitmentMedium.free
        ? freeArrivalChance
        : paidArrivalChance;
    return roll < chance;
  }

  /// [met] 人目の営業の応募者（0から数える）.
  static PublicDemoSalesApplicant nth({
    required int runSeed,
    required int met,
    required int month,
  }) {
    final offset = runSeed.abs() % pool.length;
    final entry = pool[(offset + met) % pool.length];
    return PublicDemoSalesApplicant(
      id: 'sales-applicant-${met + 1}',
      name: entry.name,
      background: entry.background,
      appliedMonth: month,
    );
  }

  /// 採用の提示を受けて入社するか（[runSeed]・[month]・応募者で決まる）.
  static bool accepts({
    required int runSeed,
    required int month,
    required String applicantId,
    required int chance,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.recruitmentCandidate,
        identifier: 'sales-offer:$applicantId',
      ).nextInt(100) <
      chance;

  /// 顔の絵を決める人のID. 早川 誠はこれまでどおり 'sales-rep'（専用の絵）、
  /// ほかの人は名前から決まる絵（'sales-rep:名前'）.
  static String personIdFor(String name) =>
      name == hayakawa ? 'sales-rep' : 'sales-rep:$name';

  static const String hayakawa = '早川 誠';

  String get personId => personIdFor(name);

  PublicDemoSalesApplicant markInterviewed() => PublicDemoSalesApplicant(
    id: id,
    name: name,
    background: background,
    appliedMonth: appliedMonth,
    interviewed: true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'background': background,
    'appliedMonth': appliedMonth,
    if (interviewed) 'interviewed': true,
  };

  factory PublicDemoSalesApplicant.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid sales applicant');
    final id = raw['id'];
    final name = raw['name'];
    final background = raw['background'];
    final month = raw['appliedMonth'];
    final interviewed = raw['interviewed'] ?? false;
    if (id is! String ||
        name is! String ||
        background is! String ||
        month is! int ||
        interviewed is! bool) {
      throw const FormatException('Invalid sales applicant');
    }
    return PublicDemoSalesApplicant(
      id: id,
      name: name,
      background: background,
      appliedMonth: month,
      interviewed: interviewed,
    );
  }
}
