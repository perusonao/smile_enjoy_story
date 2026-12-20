import 'public_demo_employee_traits.dart';
import 'public_demo_rng.dart';

/// 営業の能力（Owner決定 2026-12-20）: 交渉力・社交性・提案力（既存の社員
/// パラメータと同じ 高／中／低）. 応募者・採用した営業・配置転換した社員が
/// 同じモデルで働く.
///
/// - 交渉力: 単価交渉と、新しい契約の上乗せ
/// - 提案力: 案件面談・リード／チーム案件の通りやすさ
/// - 社交性: 客先担当者との関係の上がり方
/// - 総合（[score]）: 月の行動の増え方と、取引先の開拓の進み
class PublicDemoSalesProfile {
  const PublicDemoSalesProfile({
    required this.negotiation,
    required this.sociability,
    required this.proposal,
  });

  /// これまでの営業担当（月給22万・行動+2）と同じ「標準的な営業」.
  static const PublicDemoSalesProfile standard = PublicDemoSalesProfile(
    negotiation: PublicDemoTraitBand.medium,
    sociability: PublicDemoTraitBand.high,
    proposal: PublicDemoTraitBand.medium,
  );

  final PublicDemoTraitBand negotiation;
  final PublicDemoTraitBand sociability;
  final PublicDemoTraitBand proposal;

  static int _points(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => 2,
    PublicDemoTraitBand.medium => 1,
    PublicDemoTraitBand.low => 0,
  };

  static int pointsOfBand(Object band) => _points(band as PublicDemoTraitBand);

  /// 総合点（0〜6）.
  int get score =>
      _points(negotiation) + _points(sociability) + _points(proposal);

  /// 1人目として働くときの月の行動の増え（1〜3. 標準＝2）.
  int get capacity => score >= 5 ? 3 : (score >= 3 ? 2 : 1);

  /// 総合点に見合う月給の目安（円）. 標準（4点）＝23万円.
  static const List<int> salaryByScore = [
    180000,
    190000,
    205000,
    215000,
    230000,
    300000,
    400000,
  ];

  int get fairSalary => salaryByScore[score];

  /// 社交性 → 客先担当者との関係の上がり方への上乗せ.
  int get contactGainBonus => switch (sociability) {
    PublicDemoTraitBand.high => 5,
    PublicDemoTraitBand.medium => 2,
    PublicDemoTraitBand.low => 0,
  };

  String get summary =>
      '交渉力${negotiation.label}・社交性${sociability.label}・提案力${proposal.label}';

  static PublicDemoSalesProfile fromTraits(PublicDemoEmployeeTraits traits) =>
      PublicDemoSalesProfile(
        negotiation: traits.bandOf(PublicDemoTrait.negotiation),
        sociability: traits.bandOf(PublicDemoTrait.sociability),
        proposal: traits.bandOf(PublicDemoTrait.proposal),
      );

  Map<String, dynamic> toJson() => {
    'neg': negotiation.name,
    'soc': sociability.name,
    'pro': proposal.name,
  };

  static PublicDemoTraitBand _band(Object? raw) =>
      PublicDemoTraitBand.values.where((b) => b.name == raw).firstOrNull ??
      (throw const FormatException('Invalid sales profile'));

  factory PublicDemoSalesProfile.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid sales profile');
    return PublicDemoSalesProfile(
      negotiation: _band(raw['neg']),
      sociability: _band(raw['soc']),
      proposal: _band(raw['pro']),
    );
  }

  /// 応募者の能力（[applicantId] ごとに決まる）.
  static PublicDemoSalesProfile rollFor({
    required int runSeed,
    required String applicantId,
  }) {
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: 0,
      namespace: PublicDemoRngNamespace.salesTeam,
      identifier: 'profile:$applicantId',
    );
    PublicDemoTraitBand roll() {
      final r = random.nextInt(100);
      return r < 30
          ? PublicDemoTraitBand.high
          : r < 80
          ? PublicDemoTraitBand.medium
          : PublicDemoTraitBand.low;
    }

    return PublicDemoSalesProfile(
      negotiation: roll(),
      sociability: roll(),
      proposal: roll(),
    );
  }

  /// 希望月給（円）: 総合点の目安に ±1万円（割安な人も割高な人もいる）.
  static int requestedSalaryFor({
    required int runSeed,
    required String applicantId,
    required PublicDemoSalesProfile profile,
  }) {
    final shift =
        PublicDemoRng.random(
          runSeed: runSeed,
          month: 0,
          namespace: PublicDemoRngNamespace.salesTeam,
          identifier: 'salary:$applicantId',
        ).nextInt(5) -
        2;
    final base = profile.fairSalary + shift * 5000;
    return base < 180000 ? 180000 : (base > 400000 ? 400000 : base);
  }

  @override
  bool operator ==(Object other) =>
      other is PublicDemoSalesProfile &&
      other.negotiation == negotiation &&
      other.sociability == sociability &&
      other.proposal == proposal;

  @override
  int get hashCode => Object.hash(negotiation, sociability, proposal);
}

/// 採用した営業（2人目以降。1人目は今までの営業担当の枠）.
class PublicDemoSalesMember {
  const PublicDemoSalesMember({
    required this.id,
    required this.name,
    required this.hiredMonth,
    required this.salary,
    required this.profile,
  });

  final String id;
  final String name;
  final int hiredMonth;

  /// 月給（円）.
  final int salary;
  final PublicDemoSalesProfile profile;

  /// 入社した翌月から働く.
  bool activeIn(int month) => month > hiredMonth;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'hired': hiredMonth,
    'salary': salary,
    'profile': profile.toJson(),
  };

  factory PublicDemoSalesMember.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid sales member');
    final id = raw['id'];
    final name = raw['name'];
    final hired = raw['hired'];
    final salary = raw['salary'];
    if (id is! String ||
        name is! String ||
        hired is! int ||
        salary is! int ||
        salary < 0) {
      throw const FormatException('Invalid sales member');
    }
    return PublicDemoSalesMember(
      id: id,
      name: name,
      hiredMonth: hired,
      salary: salary,
      profile: PublicDemoSalesProfile.fromJson(raw['profile']),
    );
  }
}

/// 営業チームの帳簿（journey の一部. 空ならセーブに書かない）.
///
/// 1人目（今までの営業担当の枠）の月給と能力は [legacySalary]・
/// [legacyProfile]（なければ 月給22万円・標準）に持つ.
class PublicDemoSalesTeam {
  const PublicDemoSalesTeam({
    this.members = const [],
    this.legacySalary,
    this.legacyProfile,
    this.recruitedMonths = const [],
  });

  static const PublicDemoSalesTeam empty = PublicDemoSalesTeam();

  /// 営業の人は全体で3人まで（採用した人・配置転換した社員の合計）.
  static const int maxStaff = 3;

  /// 2人目以降の効きの割合（%）. 能力の高い順に 100／60／35.
  static const List<int> weightPercent = [100, 60, 35];

  /// 営業の求人を出した月（来た・来ない両方）.
  final List<int> recruitedMonths;

  final List<PublicDemoSalesMember> members;
  final int? legacySalary;
  final PublicDemoSalesProfile? legacyProfile;

  bool get isEmpty =>
      members.isEmpty &&
      legacySalary == null &&
      legacyProfile == null &&
      recruitedMonths.isEmpty;

  /// 1人目（これまでの枠）の月給.
  int get rep1Salary => legacySalary ?? 220000;
  PublicDemoSalesProfile get rep1Profile =>
      legacyProfile ?? PublicDemoSalesProfile.standard;

  PublicDemoSalesTeam copyWith({
    List<PublicDemoSalesMember>? members,
    int? legacySalary,
    PublicDemoSalesProfile? legacyProfile,
    List<int>? recruitedMonths,
  }) => PublicDemoSalesTeam(
    members: List.unmodifiable(members ?? this.members),
    legacySalary: legacySalary ?? this.legacySalary,
    legacyProfile: legacyProfile ?? this.legacyProfile,
    recruitedMonths: List.unmodifiable(recruitedMonths ?? this.recruitedMonths),
  );

  Iterable<PublicDemoSalesMember> activeIn(int month) =>
      members.where((m) => m.activeIn(month));

  /// 能力の高い順に並べた [profiles] の、[index] 番目（0から）の分の
  /// 割合（0〜1）.
  static double weightOf(int index) =>
      (index < weightPercent.length ? weightPercent[index] : 0) / 100;

  /// [index] 番目の人が増やす行動（人数が増えるほど減る. 0以上）.
  static int capacityOf(PublicDemoSalesProfile profile, int index) {
    final v = profile.capacity - index;
    return v < 0 ? 0 : v;
  }

  Map<String, dynamic> toJson() => {
    if (members.isNotEmpty) 'members': [for (final m in members) m.toJson()],
    if (legacySalary != null) 'legacySalary': legacySalary,
    if (legacyProfile != null) 'legacyProfile': legacyProfile!.toJson(),
    if (recruitedMonths.isNotEmpty) 'recruited': recruitedMonths,
  };

  factory PublicDemoSalesTeam.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid sales team');
    final members = raw['members'];
    final salary = raw['legacySalary'];
    final profile = raw['legacyProfile'];
    final recruited = raw['recruited'];
    if ((members != null && members is! List) ||
        (salary != null && (salary is! int || salary < 0)) ||
        (recruited != null && recruited is! List)) {
      throw const FormatException('Invalid sales team');
    }
    return PublicDemoSalesTeam(
      members: List.unmodifiable([
        for (final m in (members as List?) ?? const [])
          PublicDemoSalesMember.fromJson(m),
      ]),
      legacySalary: salary as int?,
      legacyProfile: profile == null
          ? null
          : PublicDemoSalesProfile.fromJson(profile),
      recruitedMonths: List.unmodifiable([
        for (final r in (recruited as List?) ?? const [])
          if (r is int) r else throw const FormatException('Invalid month'),
      ]),
    );
  }
}
