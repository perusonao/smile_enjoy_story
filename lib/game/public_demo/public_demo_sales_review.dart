import 'public_demo_hiyori.dart';
import 'public_demo_management_state.dart';
import 'public_demo_sales_applicant.dart';
import 'public_demo_sales_rep.dart';
import 'public_demo_sales_team.dart';

/// 営業の成績と評価（Owner決定 2026-12-20）.
///
/// 営業ごとに「新規開拓の件数・提案や面談の通過・単価交渉の成功・客先担当者
/// との関係構築」を記録し、年度末（2月）に評価を出して、給与改定の判断
/// （上げる／据え置き）にする. エンジニアの評価・給与改定と同じく、
/// 成績に見合わない扱いは満足度に響く:
///
/// - 成績がよいのに据え置く → 本人の不満（退職予兆）.
/// - 成績が悪いのに上げる → ほかの社員の満足度が下がる.
/// 成績の3つの軸（Owner決定 2026-12-20）: (1) 新規開拓（開拓した取引先の数と進み）
/// (2) 取引先との信頼関係（信頼度の上昇・客先担当者との関係値）(3) 技術者を
/// 案件に入れる（提案・面談の通過、参画決定）. 記録は
/// [開拓, 信頼, 通過, 参画] の4つの数（信頼は信頼度と関係値の上昇の合計）.
enum PublicDemoSalesCredit { prospect, trust, pass, placement }

enum PublicDemoSalesGrade {
  s('S'),
  a('A'),
  b('B'),
  c('C');

  const PublicDemoSalesGrade(this.label);

  final String label;

  /// よい成績（据え置くと不満になる）.
  bool get isGood => this == s || this == a;

  /// 悪い成績（上げるとほかの社員が不公平に感じる）.
  bool get isPoor => this == c;
}

class PublicDemoSalesReview {
  const PublicDemoSalesReview._();

  /// 評価を出す月（2月）.
  static bool isReviewMonth(int month) => month % 12 == 2;

  /// 点数: 開拓3・信頼2・通過1・参画2.
  static int pointsOf(List<int> record) =>
      record[0] * 3 + record[1] * 2 + record[2] + record[3] * 2;

  static PublicDemoSalesGrade gradeOf(List<int> record) {
    final points = pointsOf(record);
    if (points >= 14) return PublicDemoSalesGrade.s;
    if (points >= 8) return PublicDemoSalesGrade.a;
    if (points >= 3) return PublicDemoSalesGrade.b;
    return PublicDemoSalesGrade.c;
  }

  /// 上げる額（月給）: 成績が高いほど大きい.
  static int raiseAmountFor(PublicDemoSalesGrade grade) => switch (grade) {
    PublicDemoSalesGrade.s => 20000,
    PublicDemoSalesGrade.a => 15000,
    PublicDemoSalesGrade.b => 10000,
    PublicDemoSalesGrade.c => 10000,
  };

  /// 成績が悪いのに上げたときの、ほかの社員の満足度.
  static const int unfairRaiseDelta = -2;

  /// 据え置きで不満になった営業の、退職予兆が出るまでの月数.
  static const int warningAfterMonths = 1;

  static const List<String> creditLabels = [
    '新規開拓',
    '取引先との信頼関係',
    '提案・面談の通過',
    '参画決定',
  ];

  /// 3つの軸の名前（表示用）.
  static const List<String> axisLabels = ['新規開拓', '取引先との信頼関係', '技術者を案件に提案する'];

  /// この成績にいちばん合う営業（得意な能力が高い人）.
  static int weightFor(
    PublicDemoSalesProfile profile,
    PublicDemoSalesCredit c,
  ) {
    int p(Object band) => PublicDemoSalesProfile.pointsOfBand(band);
    return switch (c) {
      PublicDemoSalesCredit.prospect =>
        p(profile.sociability) + p(profile.proposal),
      PublicDemoSalesCredit.trust => p(profile.sociability),
      PublicDemoSalesCredit.pass => p(profile.proposal),
      PublicDemoSalesCredit.placement =>
        p(profile.proposal) + p(profile.negotiation),
    };
  }

  /// [month] に動いている、雇った営業（配置転換した社員は、エンジニアの評価に
  /// 含まれるのでここには入れない）.
  static List<PublicDemoSalesPerson> peopleIn(
    PublicDemoManagementState m,
    int month,
  ) {
    final team = m.journey.salesTeam;
    return [
      if (m.hiredSalesRepActiveIn(month))
        PublicDemoSalesPerson(
          id: PublicDemoSalesApplicant.personIdFor(
            m.salesRepName ?? PublicDemoSalesRep.candidateName,
          ),
          name: m.salesRepName ?? PublicDemoSalesRep.candidateName,
          salary: team.rep1Salary,
          profile: team.rep1Profile,
          memberId: null,
        ),
      for (final member in team.activeIn(month))
        PublicDemoSalesPerson(
          id: PublicDemoSalesApplicant.personIdFor(member.name),
          name: member.name,
          salary: member.salary,
          profile: member.profile,
          memberId: member.id,
        ),
      // ひよりの成長: 進路を選んだあとは、ひよりも評価を受ける（営業へ進んだ
      // ときは営業の成績で、総務・マネージャーは満足度と退職で評価する）.
      if (m.journey.hiyori.stageIn(month) >= 1)
        PublicDemoSalesPerson(
          id: PublicDemoHiyori.personId,
          name: '佐倉 ひより',
          salary: PublicDemoHiyoriRules.salaryIn(m.journey.hiyori, month),
          profile:
              PublicDemoHiyoriRules.salesProfileIn(m.journey.hiyori, month) ??
              PublicDemoSalesProfile.standard,
          memberId: null,
        ),
    ];
  }

  static List<int> recordOf(PublicDemoManagementState m, String id) =>
      m.salesRecords[id] ?? const [0, 0, 0, 0];

  /// 成績を1件つける（いちばん向いている営業の人に. 営業がいなければ何も
  /// しない）.
  static PublicDemoManagementState credit(
    PublicDemoManagementState m, {
    required int month,
    required PublicDemoSalesCredit kind,
  }) {
    // 営業へ進んでいないひよりには、営業の成績はつけない.
    final people = [
      for (final p in peopleIn(m, month))
        if (p.id != PublicDemoHiyori.personId ||
            m.journey.hiyori.path == PublicDemoHiyoriPath.sales)
          p,
    ];
    if (people.isEmpty) return m;
    var best = people.first;
    for (final person in people.skip(1)) {
      if (weightFor(person.profile, kind) > weightFor(best.profile, kind)) {
        best = person;
      }
    }
    final record = [...recordOf(m, best.id)];
    record[kind.index] += 1;
    return m.copyWith(salesRecords: {...m.salesRecords, best.id: record});
  }

  static String reviewKey(int month, String id) => '$month:$id';
}

/// 評価の対象になる営業の人.
class PublicDemoSalesPerson {
  const PublicDemoSalesPerson({
    required this.id,
    required this.name,
    required this.salary,
    required this.profile,
    required this.memberId,
  });

  final String id;
  final String name;
  final int salary;
  final PublicDemoSalesProfile profile;

  /// 2人目以降の営業の id（1人目の枠は null）.
  final String? memberId;
}
