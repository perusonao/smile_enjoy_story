import 'public_demo_recruitment_medium.dart';

/// 再設計 第2段階「判断の密度」: 採用の通年化と季節変動.
///
/// The job boards are open every month April–February (stage 1: April–
/// August only). How many people answer, and how experienced they are,
/// follows the hiring season:
/// - 5〜7月・10月: 多い — the regular count plus that season's archetype
///   candidate ([PublicDemoCandidateArchetype]).
/// - 9・11・12月: 閑散期 — the engineer board brings one applicant.
/// - 1〜2月（13・14）: 即戦力が多い — the board picks from a larger batch.
class PublicDemoRecruitmentSeason {
  const PublicDemoRecruitmentSeason._();

  static const int firstMonth = 4;

  /// Last month a job board can be used (a March hire would join after the
  /// year ends).
  static const int lastMonth = 14;

  static bool isOpen(int month) => month >= firstMonth && month <= lastMonth;

  static const _quietMonths = {9, 11, 12};
  static const _busyMonths = {5, 6, 7, 10};

  static bool isBusy(int month) => _busyMonths.contains(month);
  static bool isQuiet(int month) => _quietMonths.contains(month);

  static int applicantCountFor(PublicDemoRecruitmentMedium medium, int month) {
    if (medium == PublicDemoRecruitmentMedium.engineer && isQuiet(month)) {
      return 1;
    }
    return medium.applicantCount;
  }

  /// Candidates the engineer board compares to pick its most experienced
  /// applicant.
  static int qualityBatchSizeFor(int month) => month >= 13 ? 5 : 3;

  static String labelFor(int month) {
    if (isBusy(month)) return '採用の繁忙期（応募が多い）';
    if (isQuiet(month)) return '採用の閑散期（応募が少ない）';
    if (month >= 13) return '即戦力が動く時期';
    return '通常期';
  }
}
