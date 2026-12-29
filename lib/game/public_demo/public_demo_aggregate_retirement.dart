part of 'public_demo_aggregate.dart';

/// 定年・再雇用の判断に出す数字（判断の画面と実際の処理が同じ値を使う）.
class PublicDemoRetirementTerms {
  const PublicDemoRetirementTerms({
    required this.engineerId,
    required this.name,
    required this.age,
    required this.tenureMonths,
    required this.salaryBefore,
    required this.salaryAfter,
    required this.severance,
    required this.month,
    required this.endMonth,
    required this.monthlyRate,
  });

  final String engineerId;
  final String name;
  final int age;
  final int tenureMonths;

  /// 今の月給（引き留めの昇給を含む）.
  final int salaryBefore;

  /// 再雇用の月給.
  final int salaryAfter;

  /// 退職金（断れば今月末、再雇用なら満了のときに払う）.
  final int severance;

  /// 判断する月.
  final int month;

  /// 再雇用の最後の月（65歳になる前の年度末）. 65歳以上は null.
  final int? endMonth;

  /// 今参画している案件の単価（待機中は null）.
  final int? monthlyRate;

  bool get canReemploy => endMonth != null;

  /// 再雇用で雇う月数（この月を含む）.
  int get reemploymentMonths => endMonth == null ? 0 : endMonth! - month + 1;

  /// 再雇用の月給の合計.
  int get reemploymentSalaryTotal => salaryAfter * reemploymentMonths;

  /// 会社の負担（給与×1.15）の合計.
  int get reemploymentLaborTotal =>
      PublicDemoSalary.laborCostFor(salaryAfter) * reemploymentMonths;

  /// 再雇用した場合の支出の合計（人件費＋65歳の退職金）.
  int get reemploymentCostTotal => reemploymentLaborTotal + severance;

  /// 断った場合の支出の合計（退職金＋退職の翌月の人件費1か月分）.
  int get declineCostTotal =>
      severance + PublicDemoSalary.laborCostFor(salaryBefore);

  /// 今の単価が65歳まで続いた場合の売上（待機中は0）.
  int get reemploymentRevenueTotal => (monthlyRate ?? 0) * reemploymentMonths;
}

/// 定年・再雇用（判断と記録）.
extension PublicDemoRetirementCommands on PublicDemoAggregate {
  /// 昇給の相談を出せるか（再雇用中の社員には出さない）.
  bool canRequestRaise(PublicDemoApplicant applicant) =>
      !management.isReemployed(applicant.id) &&
      applicant.canRequestRaiseIn(state.month);

  /// 定年の判定に使う年齢.
  int retirementAgeOf(String engineerId) =>
      ageOfEngineer(engineerId) + PublicDemoRetirementRules.ageShiftForTesting;

  /// 定年の判断が必要な在籍エンジニア（60歳以上で、まだ決めていない人）.
  List<String> get retirementDueIds => state.isCloseBlocked
      ? const []
      : [
          for (final engineer in workflow.engineers)
            if (!management.retirements.containsKey(engineer.id) &&
                retirementAgeOf(engineer.id) >=
                    PublicDemoRetirementRules.retirementAge)
              engineer.id,
        ];

  /// [engineerId] が働き始めた月（分からなければ今月）.
  int _tenureStartOf(String engineerId) {
    final joined = management.joinMonths[engineerId];
    if (joined != null) return joined;
    if (PublicDemoSatisfaction.isFounder(engineerId)) {
      return PublicDemoCalendar.firstMonth;
    }
    final offerMonth = workflow.applicants
        .where((a) => a.id == engineerId)
        .firstOrNull
        ?.bindingOffer
        ?.fiscalCloseId
        .internalMonth;
    return offerMonth == null ? state.month : offerMonth + 1;
  }

  /// [engineerId] の定年の条件（在籍していなければ null）.
  PublicDemoRetirementTerms? retirementTermsOf(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return null;
    final month = state.month;
    final age = retirementAgeOf(engineerId);
    final salary =
        PublicDemoSatisfaction.salaryWithRaiseOf(
          state: state,
          workflow: workflow,
          engineerId: engineerId,
          month: month,
        ) ??
        0;
    final tenure = month - _tenureStartOf(engineerId) + 1;
    final yearsLeft = PublicDemoRetirementRules.reemploymentEndAge - age;
    final assigned = workflow
        .assignedEngineerIds(month: month)
        .contains(engineerId);
    return PublicDemoRetirementTerms(
      engineerId: engineerId,
      name: engineer.name,
      age: age,
      tenureMonths: tenure < 1 ? 1 : tenure,
      salaryBefore: salary,
      salaryAfter: PublicDemoRetirementRules.reducedSalaryOf(salary),
      severance: PublicDemoRetirementRules.severanceFor(
        monthlySalary: salary,
        tenureMonths: tenure,
      ),
      month: month,
      endMonth: yearsLeft <= 0
          ? null
          : PublicDemoCalendar.lastMonthOfYear(
              PublicDemoCalendar.yearOf(month) + yearsLeft - 1,
            ),
      monthlyRate: assigned
          ? workflow.assignments
                .where((a) => a.engineerId == engineerId)
                .firstOrNull
                ?.monthlyRate
          : null,
    );
  }

  /// 定年の判断（1人1回）. [reemploy] なら再雇用、そうでなければ今月末で
  /// 定年退職. 判断の対象でなければ `this`.
  PublicDemoAggregate decideRetirement(
    String engineerId, {
    required bool reemploy,
  }) {
    if (!retirementDueIds.contains(engineerId)) return this;
    final terms = retirementTermsOf(engineerId)!;
    if (reemploy && !terms.canReemploy) return this;
    final month = state.month;
    final end = reemploy ? terms.endMonth! : month;
    final record = PublicDemoRetirement(
      engineerId: engineerId,
      reemployed: reemploy,
      decidedMonth: month,
      salaryBefore: terms.salaryBefore,
      salaryAfter: reemploy ? terms.salaryAfter : terms.salaryBefore,
      severance: terms.severance,
      endMonth: end,
      payMonth: end,
    );
    var m = management.copyWith(
      retirements: {...management.retirements, engineerId: record},
    );
    // 引き留めの昇給は、定年時の月給に含めて計算し直したので外す.
    if (reemploy && m.contractTalks.raises.containsKey(engineerId)) {
      m = m.copyWith(
        contractTalks: m.contractTalks.copyWith(
          raises: {...m.contractTalks.raises}..remove(engineerId),
        ),
      );
    }
    return _copyWith(
      state: state.withManagement(
        m.withEvent(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.retirement,
            engineerId: engineerId,
            text: reemploy
                ? '${terms.name}を再雇用した（月給'
                      '${terms.salaryBefore ~/ 10000}万円→'
                      '${terms.salaryAfter ~/ 10000}万円）'
                : '${terms.name}の定年退職を決めた（今月末で退職・退職金'
                      '${terms.severance ~/ 10000}万円）',
          ),
        ),
      ),
    );
  }
}
