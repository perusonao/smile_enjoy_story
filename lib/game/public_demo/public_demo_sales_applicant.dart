import '../../domain/generation/name_pool.dart';
import 'public_demo_play_mode.dart';
import '../../domain/models/gender.dart';
import 'public_demo_annual_income.dart';
import 'public_demo_recruitment_medium.dart';
import 'public_demo_rng.dart';
import 'public_demo_sales_team.dart';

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
    this.salary,
    this.profile,
    this.previousAnnualIncome,
  });

  final String id;
  final String name;

  /// [month] 時点の年齢. 応募した月の年齢は、営業の経験年数に合わせる.
  int ageAt(int month) {
    final years = int.parse(
      RegExp(r'(\d+)年').firstMatch(background)?.group(1) ?? '3',
    );
    final extra = id.codeUnits.fold<int>(0, (a, b) => a + b) % 4;
    return 23 +
        years +
        extra +
        PublicDemoCalendar.yearOf(month) -
        PublicDemoCalendar.yearOf(appliedMonth);
  }

  /// 性別（名前から決まる。営業の応募者は決まった顔ぶれ）.
  Gender get gender => genderOfPersonName(name);

  /// 履歴書の一行（経歴）. 働きは全員同じ（行動+2、月給は固定）.
  final String background;
  final int appliedMonth;

  /// 面接（行動1）が済んだか.
  final bool interviewed;

  /// 希望月給（円）. null は以前のセーブの応募者＝月給22万円.
  final int? salary;

  /// 能力（交渉力・社交性・提案力）. null は以前のセーブの応募者＝標準.
  /// 画面には面接が済むまで出さない.
  final PublicDemoSalesProfile? profile;

  /// 前職の年収（円・賞与込み）. null は以前のセーブの応募者＝希望月給から
  /// 自然な値を決める（[previousAnnual]）. 保存は値があるときだけ.
  final int? previousAnnualIncome;

  /// 以前のセーブの営業担当の月給（22万円）.
  static const int legacySalary = 220000;

  int get requestedSalary => salary ?? legacySalary;

  /// 前職年収（円）.
  int get previousAnnual =>
      previousAnnualIncome ??
      PublicDemoAnnualIncome.previousFor(
        requestedMonthlySalary: requestedSalary,
        key: id,
      );

  /// 希望年収（円・賞与込み）.
  int get requestedAnnual =>
      PublicDemoAnnualIncome.requestedAnnualOf(requestedSalary);
  PublicDemoSalesProfile get abilities =>
      profile ?? PublicDemoSalesProfile.standard;

  /// 営業の応募者の顔ぶれ. 来た順に、シードでずらして選ぶ.
  static const List<String> names = [
    '早川 誠',
    '小野 美咲',
    '真田 修',
    '吉田 茜',
    '森 大輔',
    '川口 彩',
    '石井 健',
    '松岡 里奈',
    '宮下 悠',
    '岡田 慎',
  ];

  /// 経歴の職種.
  static const List<String> careers = [
    '法人営業',
    '人材紹介の営業',
    'IT商社の営業',
    'SES営業',
    '広告代理店の営業',
    '不動産の営業',
  ];

  /// 有料の求人で営業の応募が来る確率（%）.
  static const int paidArrivalChance = 85;

  /// 無料の求人で営業の応募が来る確率（%）.
  static const int freeArrivalChance = 55;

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

  /// [met] 人目の営業の応募者（0から数える）. 能力（交渉力・社交性・提案力）
  /// と希望月給は人ごとに決まる（経歴の年数は総合点に少し沿う）.
  static PublicDemoSalesApplicant nth({
    required int runSeed,
    required int met,
    required int month,
    List<String> takenNames = const [],
  }) {
    final id = 'sales-applicant-${met + 1}';
    final offset = runSeed.abs() % names.length;
    var name = names[(offset + met) % names.length];
    for (var i = 1; takenNames.contains(name) && i < names.length; i++) {
      name = names[(offset + met + i) % names.length];
    }
    final profile = PublicDemoSalesProfile.rollFor(
      runSeed: runSeed,
      applicantId: id,
    );
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: 0,
      namespace: PublicDemoRngNamespace.salesTeam,
      identifier: 'career:$id',
    );
    final career = careers[random.nextInt(careers.length)];
    final years = 1 + profile.score + random.nextInt(3);
    final salary = PublicDemoSalesProfile.requestedSalaryFor(
      runSeed: runSeed,
      applicantId: id,
      profile: profile,
    );
    return PublicDemoSalesApplicant(
      id: id,
      name: name,
      background: '$career$years年',
      appliedMonth: month,
      salary: salary,
      profile: profile,
      previousAnnualIncome: PublicDemoAnnualIncome.previousFor(
        requestedMonthlySalary: salary,
        key: id,
      ),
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
    salary: salary,
    profile: profile,
    previousAnnualIncome: previousAnnualIncome,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'background': background,
    'appliedMonth': appliedMonth,
    if (interviewed) 'interviewed': true,
    if (salary != null) 'salary': salary,
    if (profile != null) 'profile': profile!.toJson(),
    if (previousAnnualIncome != null)
      'previousAnnualIncome': previousAnnualIncome,
  };

  factory PublicDemoSalesApplicant.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid sales applicant');
    final id = raw['id'];
    final name = raw['name'];
    final background = raw['background'];
    final month = raw['appliedMonth'];
    final interviewed = raw['interviewed'] ?? false;
    final salary = raw['salary'];
    final profile = raw['profile'];
    final previous = raw['previousAnnualIncome'];
    if (previous != null && (previous is! int || previous < 0)) {
      throw const FormatException('Invalid sales applicant');
    }
    if (salary != null && (salary is! int || salary < 0)) {
      throw const FormatException('Invalid sales applicant');
    }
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
      salary: salary as int?,
      profile: profile == null ? null : PublicDemoSalesProfile.fromJson(profile),
      previousAnnualIncome: previous as int?,
    );
  }
}
