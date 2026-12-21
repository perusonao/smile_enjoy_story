import 'public_demo_annual_income.dart';
import 'public_demo_hiring_interview.dart';
import 'public_demo_recruitment.dart';
import '../../domain/models/employee_relationship_event.dart';

enum PublicDemoSalaryOfferLevel { belowRequest, requested, aboveRequest }

/// Salary decision used after a Public Demo recruitment interview.
///
/// Phase 2A keeps the decision calculation separate from the existing May
/// progression. The UI and applicant stage flow can adopt it incrementally
/// without changing the current April-June path in the same change.
class PublicDemoSalaryOffer {
  const PublicDemoSalaryOffer({
    required this.requestedMonthlySalary,
    required this.offeredMonthlySalary,
    this.offeredAnnualIncome,
    required this.acceptanceScore,
    required this.motivationDelta,
    required this.trustDelta,
  });

  final int requestedMonthlySalary;
  final int offeredMonthlySalary;

  /// 提示した年収（円・賞与込み）. 保存はしない（月給から決まる）.
  final int? offeredAnnualIncome;
  final int acceptanceScore;
  final int motivationDelta;
  final int trustDelta;

  /// Public Demo's temporary "motivation" wording maps directly to the
  /// shared employee model's morale. Keep this mapping here so a future
  /// applicant-to-[Engineer] conversion does not recreate salary rules.
  int get moraleDelta => motivationDelta;

  bool get accepted => acceptanceScore >= 60;

  PublicDemoSalaryOfferLevel get level {
    if (offeredMonthlySalary < requestedMonthlySalary) {
      return PublicDemoSalaryOfferLevel.belowRequest;
    }
    if (offeredMonthlySalary > requestedMonthlySalary) {
      return PublicDemoSalaryOfferLevel.aboveRequest;
    }
    return PublicDemoSalaryOfferLevel.requested;
  }

  String get relationshipReason => switch (level) {
        PublicDemoSalaryOfferLevel.belowRequest => '希望給与を下回る条件で入社',
        PublicDemoSalaryOfferLevel.requested => '希望給与どおりの条件で入社',
        PublicDemoSalaryOfferLevel.aboveRequest => '希望給与を上回る条件で入社',
      };

  /// The relationship-history entry to apply through [MoraleEngine.applyDelta]
  /// when this accepted applicant is converted into an Engineer.
  EmployeeRelationshipEvent relationshipEvent({required int week}) =>
      EmployeeRelationshipEvent(
        week: week,
        reason: relationshipReason,
        moraleDelta: moraleDelta,
        trustDelta: trustDelta,
      );

  /// Records this salary decision on the applicant while retaining their
  /// recruitment progression. A declined offer is recorded too; callers
  /// decide whether that applicant has actually become a hire.
  PublicDemoApplicant applyTo(PublicDemoApplicant applicant) => applicant.copyWith(
        acceptedMonthlySalary: offeredMonthlySalary,
        salaryMotivationDelta: motivationDelta,
        salaryTrustDelta: trustDelta,
        salaryRelationshipReason: relationshipReason,
      );
}

class PublicDemoSalaryOfferEvaluator {
  const PublicDemoSalaryOfferEvaluator._();

  /// 月給 [offeredMonthlySalary] での提示。年収は月給の14か月分（賞与は会社と
  /// して固定の年2回・各1か月分）として、[evaluateAnnual] と同じ式で評価する.
  static PublicDemoSalaryOffer evaluate({
    required PublicDemoApplicant applicant,
    required int offeredMonthlySalary,
  }) => _evaluate(
    applicant: applicant,
    annual: offeredMonthlySalary * PublicDemoAnnualIncome.totalMonths,
    monthly: offeredMonthlySalary,
  );

  /// 年収（賞与込み）[annualIncome] での提示（Owner決定 2026-12-21）.
  /// 月給は年収から逆算する（[PublicDemoAnnualIncome.monthlyFor]）.
  static PublicDemoSalaryOffer evaluateAnnual({
    required PublicDemoApplicant applicant,
    required int annualIncome,
  }) => _evaluate(
    applicant: applicant,
    annual: annualIncome,
    monthly: PublicDemoAnnualIncome.monthlyFor(
      annual: annualIncome,
      requestedAnnual: applicant.requestedAnnual,
      requestedMonthlySalary: applicant.requestedMonthlySalary,
    ),
  );

  /// 入社時の満足度（士気）の増減: 希望どおりが基準。安いほど低めから始まり
  /// （希望の7割で-17ほど）、高いほど少し高めから始まる（13割で+8ほど）.
  static int moraleDeltaOf(int annual, int requestedAnnual) {
    final percent = PublicDemoAnnualIncome.percentOf(annual, requestedAnnual) -
        100;
    if (annual < requestedAnnual) return -(2 + (-percent * 0.5).round());
    if (annual > requestedAnnual) return 1 + (percent * 0.2).round();
    return 0;
  }

  /// 入社時の会社への信頼の増減（希望の7割で-20ほど、13割で+4ほど）.
  static int trustDeltaOf(int annual, int requestedAnnual) {
    final percent = PublicDemoAnnualIncome.percentOf(annual, requestedAnnual) -
        100;
    if (annual < requestedAnnual) return -(2 + (-percent * 0.6).round());
    if (annual > requestedAnnual) return 1 + (percent * 0.1).round();
    return 0;
  }

  static PublicDemoSalaryOffer _evaluate({
    required PublicDemoApplicant applicant,
    required int annual,
    required int monthly,
  }) {
    final requestedAnnual = applicant.requestedAnnual;
    // Keep the existing applicant acceptanceScore as the candidate-specific
    // baseline. Salary changes that score, but does not replace it, so a high
    // salary is helpful rather than an automatic correct answer.
    final acceptanceScore =
        (applicant.acceptanceScore +
                PublicDemoHiringInterview.scoreShiftOf(annual, requestedAnnual))
            .clamp(0, 100)
            .toInt();

    final motivationDelta = moraleDeltaOf(annual, requestedAnnual);
    final trustDelta = trustDeltaOf(annual, requestedAnnual);

    return PublicDemoSalaryOffer(
      requestedMonthlySalary: applicant.requestedMonthlySalary,
      offeredMonthlySalary: monthly,
      offeredAnnualIncome: annual,
      acceptanceScore: acceptanceScore,
      motivationDelta: motivationDelta,
      trustDelta: trustDelta,
    );
  }
}
