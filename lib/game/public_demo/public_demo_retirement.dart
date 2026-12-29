import 'public_demo_annual_income.dart';
import 'public_demo_numbers.dart';
import 'public_demo_salary.dart';
import 'public_demo_workflow_state.dart';

/// 定年・再雇用（Owner承認）: 在籍エンジニアが60歳になったら、会社は再雇用
/// するか定年退職にするかを1回だけ選ぶ.
///
/// * 再雇用: 給与を [reemploymentSalaryPercent]% に下げて、65歳になる前の
///   年度末まで雇う。退職金は65歳の退職のとき（それより前に辞めたらその
///   翌月の締め）に払う.
/// * 断る: 今月の締めで退職し、同じ締めで退職金を払う.
///
/// 年齢は雇用の終了と再雇用の条件にだけ使う。採用の合否には使わない.
abstract final class PublicDemoRetirementRules {
  static const int retirementAge = 60;

  /// この年齢になる前の年度末で、再雇用は終わる.
  static const int reemploymentEndAge = 65;

  /// 再雇用の給与の割合. 入社時の提示で会社が示せる下限（希望年収の70%,
  /// [PublicDemoAnnualIncome.minPercent]）と同じ幅にそろえる.
  static const int reemploymentSalaryPercent =
      PublicDemoAnnualIncome.minPercent;

  /// 退職金の最低の勤続月数（1年未満でも月給1か月分）.
  static const int minimumSeveranceMonths = 12;

  /// 開発用の検証だけで使う年齢の上乗せ（通常のプレイは0）。生成される
  /// 応募者は45歳以下で、60歳に達するには15年以上かかるので、定年の仕組みを
  /// シードで回すときに使う。定年の判定だけに効く.
  static int ageShiftForTesting = 0;

  /// 再雇用の月給（万円に四捨五入）.
  static int reducedSalaryOf(int monthlySalary) =>
      PublicDemoNumbers.man(monthlySalary * reemploymentSalaryPercent ~/ 100) *
      10000;

  /// 退職金 = 定年時の月給 × 勤続年数（月数÷12）。最低は月給1か月分。万円に
  /// 四捨五入.
  static int severanceFor({
    required int monthlySalary,
    required int tenureMonths,
  }) {
    final months = tenureMonths < minimumSeveranceMonths
        ? minimumSeveranceMonths
        : tenureMonths;
    return PublicDemoNumbers.man(monthlySalary * months ~/ 12) * 10000;
  }
}

/// 定年の判断の記録（社員1人に1回）.
class PublicDemoRetirement {
  const PublicDemoRetirement({
    required this.engineerId,
    required this.reemployed,
    required this.decidedMonth,
    required this.salaryBefore,
    required this.salaryAfter,
    required this.severance,
    required this.endMonth,
    required this.payMonth,
  });

  final String engineerId;

  /// 再雇用したか（false は定年退職）.
  final bool reemployed;

  /// 判断した月（内部の月）. この月の給与から再雇用の月給になる.
  final int decidedMonth;

  /// 定年時の月給（引き留めの昇給を含む）.
  final int salaryBefore;

  /// 再雇用の月給（定年退職なら [salaryBefore]）.
  final int salaryAfter;

  /// 退職金（円）.
  final int severance;

  /// この月の締めで雇用が終わる.
  final int endMonth;

  /// 退職金を払う月の締め.
  final int payMonth;

  PublicDemoRetirement payingAt(int month) => PublicDemoRetirement(
    engineerId: engineerId,
    reemployed: reemployed,
    decidedMonth: decidedMonth,
    salaryBefore: salaryBefore,
    salaryAfter: salaryAfter,
    severance: severance,
    endMonth: month - 1,
    payMonth: month,
  );

  Map<String, dynamic> toJson() => {
    'engineerId': engineerId,
    'reemployed': reemployed,
    'decidedMonth': decidedMonth,
    'salaryBefore': salaryBefore,
    'salaryAfter': salaryAfter,
    'severance': severance,
    'endMonth': endMonth,
    'payMonth': payMonth,
  };

  factory PublicDemoRetirement.fromJson(Object? raw) {
    if (raw case {
      'engineerId': final String engineerId,
      'reemployed': final bool reemployed,
      'decidedMonth': final int decidedMonth,
      'salaryBefore': final int salaryBefore,
      'salaryAfter': final int salaryAfter,
      'severance': final int severance,
      'endMonth': final int endMonth,
      'payMonth': final int payMonth,
    } when salaryBefore >= 0 && salaryAfter >= 0 && severance >= 0) {
      return PublicDemoRetirement(
        engineerId: engineerId,
        reemployed: reemployed,
        decidedMonth: decidedMonth,
        salaryBefore: salaryBefore,
        salaryAfter: salaryAfter,
        severance: severance,
        endMonth: endMonth,
        payMonth: payMonth,
      );
    }
    throw const FormatException('Invalid retirement');
  }
}

/// 定年・再雇用が月の締めの支出を動かす分. 締め・資金の見込み・内訳が同じ
/// 値を使う.
abstract final class PublicDemoRetirementCost {
  /// [month] の締めで払う退職金.
  static int severanceIn(
    Map<String, PublicDemoRetirement> retirements,
    int month,
  ) => retirements.values
      .where((r) => r.payMonth == month)
      .fold(0, (sum, r) => sum + r.severance);

  /// [month] の締めで、再雇用の社員の給与が下がる分（人件費 = 給与×1.15）.
  static int salarySavingIn(
    Map<String, PublicDemoRetirement> retirements,
    PublicDemoWorkflowState workflow,
    int month,
  ) {
    var saving = 0;
    for (final r in retirements.values) {
      if (!r.reemployed ||
          month < r.decidedMonth ||
          !workflow.engineers.any((e) => e.id == r.engineerId)) {
        continue;
      }
      final base = PublicDemoSalary.currentMonthlySalaryFor(
        r.engineerId,
        applicants: workflow.joinedApplicants,
        month: month,
      );
      if (base == null) continue;
      saving +=
          PublicDemoSalary.laborCostFor(base) -
          PublicDemoSalary.laborCostFor(r.salaryAfter);
    }
    return saving;
  }
}
