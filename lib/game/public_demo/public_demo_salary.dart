import 'public_demo_raise.dart';
import 'public_demo_recruitment.dart';

/// Immutable payroll master data for the Public Demo's founding team.
///
/// Hired engineers intentionally remain backed by their accepted/raised
/// applicant salary, which is already the source of truth for that workflow.
class PublicDemoSalary {
  const PublicDemoSalary._();

  static const int satoMonthlySalary = 300000;
  static const int suzukiMonthlySalary = 250000;
  static const int adminMonthlySalary = 200000;
  /// オフィス4段階（Owner決定 2026-12-16）: 最初のオフィス（ワンルーム）の
  /// 家賃8万円。従来の固定費5万円をこれに置き換えた（二重に数えない）。
  /// 移転したあとの家賃の差は `PublicDemoAggregate.officeExpenseAdjustmentFor`
  /// が締めのたびに足す.
  static const int otherMonthlyFixedCost = 80000;

  static const Map<String, int> _initialEngineerMonthlySalaries = {
    'eng-01': satoMonthlySalary,
    'eng-02': suzukiMonthlySalary,
  };

  static int get initialEngineerMonthlySalaryTotal =>
      _initialEngineerMonthlySalaries.values.fold(
        0,
        (sum, salary) => sum + salary,
      );

  static int get initialTotalMonthlySalary =>
      initialEngineerMonthlySalaryTotal + adminMonthlySalary;

  /// 再設計 第1段階 (Owner決定 2026-12-15): 人件費は給与×1.15 — the
  /// company's share of social insurance on top of every monthly salary.
  /// Applies to every employee on payroll (engineers and general affairs);
  /// the summer bonus stays an unloaded amount.
  static const int employerCostPercent = 115;

  /// Monthly company cost of paying [monthlySalary] (給与×1.15, floored to
  /// the yen).
  static int laborCostFor(int monthlySalary) =>
      monthlySalary * employerCostPercent ~/ 100;

  /// Founding engineers + general affairs at 給与×1.15, plus
  /// [otherMonthlyFixedCost]. Hired engineers are added by
  /// [PublicDemoSalaryFinance], at the same 給与×1.15.
  static int get baselineMonthlyExpenses =>
      laborCostFor(initialTotalMonthlySalary) + otherMonthlyFixedCost;

  /// Current salary for an initial or joined hired engineer, or null when the
  /// ID does not identify an employee currently on payroll.
  static int? currentMonthlySalaryFor(
    String employeeId, {
    required Iterable<PublicDemoApplicant> applicants,
    int? month,
  }) {
    final initialSalary = _initialEngineerMonthlySalaries[employeeId];
    if (initialSalary != null) return initialSalary;
    for (final applicant in applicants) {
      if (applicant.id == employeeId && applicant.hasJoined) {
        return month == null
            ? applicant.acceptedMonthlySalary
            : applicant.salaryForMonth(month);
      }
    }
    return null;
  }

  /// [employeeId] が入社した月末の締め（内定の締め月と同じ）. 創業メンバーと、
  /// まだ入社していない応募者は null.
  static int? joinCloseMonthFor(
    String employeeId,
    Iterable<PublicDemoApplicant> applicants,
  ) {
    for (final applicant in applicants) {
      if (applicant.id == employeeId && applicant.hasJoined) {
        return applicant.bindingOffer?.fiscalCloseId.internalMonth;
      }
    }
    return null;
  }

  /// Salary total used by the future engineer-only bonus calculation.
  /// General affairs is deliberately excluded.
  static int bonusEligibleMonthlySalaryTotal({
    required Iterable<PublicDemoApplicant> applicants,
    int? month,
  }) =>
      initialEngineerMonthlySalaryTotal +
      applicants.fold<int>(
        0,
        (sum, applicant) =>
            sum +
            (currentMonthlySalaryFor(
                  applicant.id,
                  applicants: [applicant],
                  month: month,
                ) ??
                0),
      );
}
