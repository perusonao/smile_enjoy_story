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

  /// Owner実プレイ指摘: 採用を決める前に顔と名前を出す（営業担当は1名だけ）.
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

  /// First and last internal month a rep can be hired in.
  static const int firstHireMonth = 4;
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
      (state.management.salesRepActiveIn(month) ? addedSalesCapacity : 0);

  static bool canHire(PublicDemoState state) =>
      !state.isCloseBlocked &&
      !state.isFinanciallyRestricted &&
      state.management.salesRepHiredMonth == null &&
      state.month >= firstHireMonth &&
      state.month <= lastHireMonth;
}
