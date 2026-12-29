import '../../game/public_demo/public_demo_play_mode.dart';
import '../../game/public_demo/public_demo_annual_income.dart';
import '../../game/public_demo/public_demo_age.dart';
import '../../game/public_demo/public_demo_recruitment.dart';
import '../widgets/labels.dart';

/// CORE-GAMEPLAY Phase 4.5: a read-only display projection of a
/// **pre-hire candidate's** own SkillSheet content — the same design intent
/// as [PublicDemoSkillSheetDisplayFactory] one file over
/// (public_demo_skill_sheet_display_projection.dart) has for a joined
/// *employee*, but built from [PublicDemoApplicant] instead of
/// [PublicDemoEngineerRuntime], since a candidate has no runtime yet.
///
/// [PublicDemoApplicant] itself only carries flat, résumé-level scalars
/// (see its own class doc) — there is no structured per-language skill
/// breakdown, ability list, or career history to project for a candidate the
/// way there is for an employee. Every field here is one of those existing
/// scalars, read verbatim; nothing is computed or invented.
///
/// Deliberately excludes [PublicDemoApplicant.interviewScore],
/// [PublicDemoApplicant.acceptanceScore], and
/// [PublicDemoApplicant.salesSkillFit]: each is information the player only
/// ever learns by actually running an interview step (採用面談 for the
/// first two; 上位会社面談/客先面談 for the third, via
/// [PublicDemoInterviewResultDialog]'s own `score` display). A pre-hire
/// SkillSheet must not leak what those steps exist to reveal.
class PublicDemoCandidateSkillSheetDisplayData {
  const PublicDemoCandidateSkillSheetDisplayData({
    required this.applicantId,
    required this.name,
    required this.profileLine,
    required this.summaryText,
    required this.experienceLabel,
    required this.requestedMonthlySalaryLabel,
    this.languageLabel,
    this.reading,
  });

  /// 年齢とエンジニア歴の見立て.
  final String? reading;

  final String applicantId;
  final String name;

  /// 性別・国籍（「男性・日本」）.
  final String profileLine;

  /// The candidate's own résumé text — [PublicDemoApplicant.resumeSummary]
  /// verbatim.
  final String summaryText;

  /// [PublicDemoApplicant.experienceMonths], formatted the same way an
  /// employee's SkillSheet formats experience ([formatExperience]).
  final String experienceLabel;

  /// [PublicDemoApplicant.requestedMonthlySalary], formatted the same way
  /// the applicant card's own existing "希望給与" line already renders it.
  final String requestedMonthlySalaryLabel;

  /// 外国籍の仕組み（2026-12-20）: 国籍・日本語・英語の一行（履歴書にある
  /// 事実。無い候補者は null）.
  final String? languageLabel;
}

class PublicDemoCandidateSkillSheetDisplayFactory {
  const PublicDemoCandidateSkillSheetDisplayFactory._();

  static PublicDemoCandidateSkillSheetDisplayData create({
    required PublicDemoApplicant applicant,
    int? age,
    String? reading,
  }) {
    final current =
        age ?? applicant.ageAt(PublicDemoCalendar.firstMonth);
    return PublicDemoCandidateSkillSheetDisplayData(
    reading: reading,
    applicantId: applicant.id,
    name: applicant.name,
    profileLine: '$current歳・${applicant.profileLine}',
    summaryText: PublicDemoAge.summaryAt(applicant.resumeSummary, current),
    experienceLabel: formatExperience(applicant.experienceMonths),
    requestedMonthlySalaryLabel: PublicDemoAnnualIncome.requestedAmount(
      applicant.requestedMonthlySalary,
    ),
    languageLabel: applicant.languageLine,
  );
  }
}
