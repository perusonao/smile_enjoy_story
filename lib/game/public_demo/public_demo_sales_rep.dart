import 'public_demo_employee_traits.dart';
import 'public_demo_hiyori.dart';
import 'public_demo_nurture.dart';
import 'public_demo_organization_effects.dart';
import 'public_demo_management_state.dart';
import 'public_demo_salary.dart';
import 'public_demo_sales_team.dart';
import 'public_demo_state.dart';

/// 再設計 第2段階「判断の密度」: 営業担当の採用（1名まで）.
///
/// The company runs on 3 手番 (sales actions) a month; a sales rep adds 2
/// from the month after hiring. A rep is pure overhead — no contract of
/// their own — so the Muse trial's warning applies: hired in August at a
/// normal salary, the rep was a trap (成長完走率 81%→35.5%). Stage 2 keeps
/// the rep worth it through its own direct earnings rather than through
/// 手番 alone: see [negotiationBonus], [proposalBonus], and the tuning
/// recorded in `docs/reports/SES_ECONOMY-REDESIGN_Stage2_Result.md`.
class PublicDemoSalesRep {
  const PublicDemoSalesRep._();

  /// 以前のセーブで雇った営業担当の名前（名前を残していないセーブ用）.
  /// 2026-12-17から、早川 誠は営業の応募者の一人として来る
  /// ([PublicDemoSalesApplicant]).
  static const String candidateName = '早川 誠';

  /// 顔の色を決める人のID（判断シート・営業の吹き出しで同じ顔になる）.
  static const String personId = 'sales-rep';

  /// 手番 every month without a sales rep.
  static const int baseSalesCapacity = 3;

  /// 手番 a sales rep adds from the month after hiring.
  static const int addedSalesCapacity = 2;

  /// Monthly salary (資料の28〜32万円帯の下端). 固定（歩合なし）.
  static const int monthlySalary = 220000;

  static int get monthlyLaborCost =>
      PublicDemoSalary.laborCostFor(monthlySalary);

  /// First and last internal month a rep can be hired in. 2026-12-17:
  /// 初月（4月）は雇えない。募集が開いてから、応募者として来た人を雇う.
  static const int firstHireMonth = 5;
  static const int lastHireMonth = 12;

  /// Percentage points a rep adds to a +5万円 renewal negotiation.
  static const int negotiationBonus = 40;

  /// Added to the rate of every new contract priced while a rep works here
  /// (the rep sells the engineer above the first quote).
  static const int newContractPremium = 30000;

  /// Percentage points a rep adds to a lead/team project proposal.
  static const int proposalBonus = 10;

  static int salesCapacityFor(PublicDemoState state, {required int month}) =>
      baseSalesCapacity +
      memberCapacityIn(state, month: month) +
      (state.management.secondStaffActiveIn(month)
          ? PublicDemoSecondStaff.addedSalesCapacity
          : 0);

  /// 営業の複数採用（Owner決定 2026-12-20）: [month] に動いている営業の人
  /// （雇った人・配置転換した社員）の能力を、高い順に並べる.
  /// 1人目の月給22万円・標準的な能力の営業担当は、これまでと同じ効き.
  static List<PublicDemoSalesProfile> profilesIn(
    PublicDemoState state, {
    required int month,
  }) {
    final m = state.management;
    final team = m.journey.salesTeam;
    final list = <PublicDemoSalesProfile>[
      if (m.hiredSalesRepActiveIn(month)) team.rep1Profile,
      for (final entry in m.salesTransfers.entries)
        if (month > entry.value &&
            !m.departures.any((d) => d.engineerId == entry.key))
          transferProfile(state, entry.key),
      for (final member in team.activeIn(month)) member.profile,
      // ひよりの成長（営業へ）: ひより本人も営業の人として働く.
      if (PublicDemoHiyoriRules.salesProfileIn(m.journey.hiyori, month)
          case final hiyori?)
        hiyori,
    ];
    list.sort((a, b) => b.score.compareTo(a.score));
    return list;
  }

  /// 営業へ配置転換した（する）社員 [engineerId] の営業としての能力.
  static PublicDemoSalesProfile transferProfile(
    PublicDemoState state,
    String engineerId,
  ) => PublicDemoSalesProfile.fromTraits(
    PublicDemoEmployeeTraits.of(
      runSeed: state.runSeed,
      engineerId: engineerId,
    ).grown(state.management.nurture.growth[engineerId]),
  );

  /// 営業の人が月に増やす行動（人数が増えるほど1人あたりは減る）.
  static int memberCapacityIn(PublicDemoState state, {required int month}) {
    final profiles = profilesIn(state, month: month);
    var sum = 0;
    for (var i = 0; i < profiles.length; i++) {
      sum += PublicDemoSalesTeam.capacityOf(profiles[i], i);
    }
    return sum;
  }

  static int _weighted(
    List<PublicDemoSalesProfile> profiles,
    int Function(PublicDemoSalesProfile) value, {
    List<int> percent = PublicDemoSalesTeam.weightPercent,
  }) {
    var sum = 0.0;
    for (var i = 0; i < profiles.length && i < percent.length; i++) {
      sum += value(profiles[i]) * percent[i] / 100;
    }
    return sum.round();
  }

  /// 取引先の開拓の進みに足す分（営業がいなければ0. 標準＝2）.
  static int developmentBonusIn(PublicDemoState state, {required int month}) {
    final base = memberCapacityIn(state, month: month);
    if (base == 0) return 0;
    // 組織編成: 営業部のリーダーの効き.
    final v =
        base + PublicDemoOrgEffects.salesEffectIn(state, month).development;
    return v < 0 ? 0 : v;
  }

  /// 客先担当者との関係の上がり方への上乗せ（社交性の高い営業ほど大きい）.
  static int contactGainBonusIn(PublicDemoState state, {required int month}) {
    final profiles = profilesIn(state, month: month);
    if (profiles.isEmpty) return 0;
    var best = 0;
    for (final p in profiles) {
      if (p.contactGainBonus > best) best = p.contactGainBonus;
    }
    final v = best + PublicDemoOrgEffects.salesEffectIn(state, month).contact;
    return v < 0 ? 0 : v;
  }

  /// いま動いている・入社が決まっている営業に [profile] の人が加わったとき、
  /// 月の行動が何回増えるか（2人目以降は減る）.
  static int capacityGainFor(
    PublicDemoState state,
    PublicDemoSalesProfile profile,
  ) {
    final now = [...profilesIn(state, month: state.month + 1)];
    final before = _capacityOf(now);
    final after = _capacityOf([...now, profile]);
    return after - before;
  }

  static int _capacityOf(List<PublicDemoSalesProfile> list) {
    final sorted = [...list]..sort((a, b) => b.score.compareTo(a.score));
    var sum = 0;
    for (var i = 0; i < sorted.length; i++) {
      sum += PublicDemoSalesTeam.capacityOf(sorted[i], i);
    }
    return sum;
  }

  /// 営業の人が [month] に動いている人数.
  static int headcountIn(PublicDemoState state, {required int month}) =>
      profilesIn(state, month: month).length;

  /// 案件面談・リード／チーム案件に営業が足す分（いなければ0）.
  static int proposalBonusIn(PublicDemoState state, {required int month}) {
    final profiles = profilesIn(state, month: month);
    final base = _weighted(
      profiles,
      (p) => PublicDemoInterviewFactors.salesRepProposalBonus(p.proposal),
    );
    if (profiles.isEmpty) return base;
    final v = base + PublicDemoOrgEffects.salesEffectIn(state, month).proposal;
    return v < 0 ? 0 : v;
  }

  /// 単価交渉（+5万円）に営業が足す分（いなければ0）.
  static int negotiationBonusIn(PublicDemoState state, {required int month}) {
    final profiles = profilesIn(state, month: month);
    final base = _weighted(
      profiles,
      (p) => PublicDemoInterviewFactors.salesRepNegotiationBonus(p.negotiation),
    );
    if (profiles.isEmpty) return base;
    final v =
        base + PublicDemoOrgEffects.salesEffectIn(state, month).negotiation;
    return v < 0 ? 0 : v;
  }

  /// 新しい契約の単価に営業が上乗せする分（いなければ0。中＝これまでの3万円）.
  static int newContractPremiumIn(
    PublicDemoState state, {
    required int month,
  }) => _weighted(
    profilesIn(state, month: month),
    (p) => switch (p.negotiation) {
      PublicDemoTraitBand.high => 40000,
      PublicDemoTraitBand.medium => newContractPremium,
      PublicDemoTraitBand.low => 20000,
    },
    percent: const [100, 50, 25],
  );

  /// [month] の締めで払う、雇った営業の人件費（1人目の枠＋2人目以降）.
  static int hiredLaborIn(PublicDemoManagementState m, {required int month}) {
    final team = m.journey.salesTeam;
    var sum = m.hiredSalesRepActiveIn(month)
        ? PublicDemoSalary.laborCostFor(team.rep1Salary)
        : 0;
    for (final member in team.activeIn(month)) {
      sum += PublicDemoSalary.laborCostFor(member.salary);
    }
    return sum;
  }

  /// 営業の人を一人雇える（配置転換した社員がいる間は雇えない）.
  static bool canHire(PublicDemoState state) =>
      !state.isCloseBlocked &&
      !state.isFinanciallyRestricted &&
      state.management.salesStaffCount < PublicDemoSalesTeam.maxStaff &&
      PublicDemoCalendar.monthOfYear(state.month) >= firstHireMonth &&
      PublicDemoCalendar.monthOfYear(state.month) <= lastHireMonth;
}

/// 製品版 調整4: 2年目から、営業2人目かマネージャーのどちらか1人を雇える
/// （どちらも行動+2、翌月から）. 1年目と体験版では雇えない.
class PublicDemoSecondStaff {
  const PublicDemoSecondStaff._();

  static const int addedSalesCapacity = 2;

  /// マネージャーがいる月、全員の満足度に毎月足す分.
  static const int managerSatisfactionDelta = 1;

  static int monthlyLaborCostFor(PublicDemoSecondStaffKind kind) =>
      PublicDemoSalary.laborCostFor(kind.monthlySalary);

  /// [month] の締めで払う2人目の人件費（いなければ0）.
  static int laborCostIn(PublicDemoState state, int month) {
    final kind = state.management.secondStaffKind;
    if (kind == null || !state.management.secondStaffActiveIn(month)) return 0;
    return monthlyLaborCostFor(kind);
  }

  /// 雇えない理由（空なら雇える）.
  static String? blockerFor(PublicDemoState state) {
    if (!state.playMode.isProduct || state.year < 2) return '2年目から雇える';
    if (state.management.secondStaffKind != null) return 'もう雇っている';
    if (state.isCloseBlocked) return '今は雇えない';
    if (state.isFinanciallyRestricted) return '資金不足の月は雇えない';
    if (state.month >= state.runEndMonth) return '最後の月は雇えない';
    return null;
  }

  static bool canHire(PublicDemoState state) => blockerFor(state) == null;
}
