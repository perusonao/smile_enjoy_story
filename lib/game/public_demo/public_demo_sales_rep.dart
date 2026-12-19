import 'public_demo_employee_traits.dart';
import 'public_demo_nurture.dart';
import 'public_demo_management_state.dart';
import 'public_demo_salary.dart';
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
      (state.management.salesRepActiveIn(month) ? addedSalesCapacity : 0) +
      (state.management.secondStaffActiveIn(month)
          ? PublicDemoSecondStaff.addedSalesCapacity
          : 0);

  /// 社員パラメータと配置転換（2026-12-16）: [month] に動いている営業の人の
  /// 交渉力（雇った営業担当は中＝これまでの効きのまま、配置転換した社員は
  /// その人の交渉力）.
  static PublicDemoTraitBand negotiationIn(
    PublicDemoState state, {
    required int month,
  }) {
    final transferId = state.management.activeTransferIdIn(month);
    final traits = transferId == null
        ? PublicDemoEmployeeTraits.hiredSalesRep
        : PublicDemoEmployeeTraits.of(
            runSeed: state.runSeed,
            engineerId: transferId,
          ).grown(state.management.nurture.growth[transferId]);
    return traits.bandOf(PublicDemoTrait.negotiation);
  }

  /// 案件面談・リード／チーム案件に営業が足す分（いなければ0）.
  static int proposalBonusIn(PublicDemoState state, {required int month}) =>
      state.management.salesRepActiveIn(month)
      ? PublicDemoInterviewFactors.salesRepProposalBonus(
          negotiationIn(state, month: month),
        )
      : 0;

  /// 単価交渉（+5万円）に営業が足す分（いなければ0）.
  static int negotiationBonusIn(PublicDemoState state, {required int month}) =>
      state.management.salesRepActiveIn(month)
      ? PublicDemoInterviewFactors.salesRepNegotiationBonus(
          negotiationIn(state, month: month),
        )
      : 0;

  /// 新しい契約の単価に営業が上乗せする分（いなければ0。中＝これまでの3万円）.
  static int newContractPremiumIn(
    PublicDemoState state, {
    required int month,
  }) {
    if (!state.management.salesRepActiveIn(month)) return 0;
    return switch (negotiationIn(state, month: month)) {
      PublicDemoTraitBand.high => 40000,
      PublicDemoTraitBand.medium => newContractPremium,
      PublicDemoTraitBand.low => 20000,
    };
  }

  /// 営業の人を一人雇える（配置転換した社員がいる間は雇えない）.
  static bool canHire(PublicDemoState state) =>
      !state.isCloseBlocked &&
      !state.isFinanciallyRestricted &&
      !state.management.hasSalesStaff &&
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
