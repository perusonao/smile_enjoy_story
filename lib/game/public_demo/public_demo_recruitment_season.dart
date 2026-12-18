import 'public_demo_recruitment_medium.dart';
import 'public_demo_play_mode.dart';
import 'public_demo_rng.dart';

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

  /// 製品版3モード: 季節は暦の月で読む（2年目以降も4〜2月に開く）.
  static bool isOpen(int month) {
    final inYear = PublicDemoCalendar.monthOfYear(month);
    return inYear >= firstMonth && inYear <= lastMonth;
  }

  static const _quietMonths = {9, 11, 12};
  static const _busyMonths = {5, 6, 7, 10};

  static bool isBusy(int month) =>
      _busyMonths.contains(PublicDemoCalendar.monthOfYear(month));
  static bool isQuiet(int month) =>
      _quietMonths.contains(PublicDemoCalendar.monthOfYear(month));

  static int applicantCountFor(PublicDemoRecruitmentMedium medium, int month) {
    if (medium == PublicDemoRecruitmentMedium.engineer && isQuiet(month)) {
      return 1;
    }
    return medium.applicantCount;
  }

  /// 序盤の選択肢を絞る（2026-12-16）: 実際に来る応募者の数（0〜3人、来ない
  /// 月もある）。(runSeed, 月, 媒体) で決まる.
  static int seededApplicantCountFor({
    required int runSeed,
    required PublicDemoRecruitmentMedium medium,
    required int month,
    int rollBonus = 0,
    int extraApplicants = 0,
  }) {
    return _seededBaseCount(
          runSeed: runSeed,
          medium: medium,
          month: month,
          rollBonus: rollBonus,
        ) +
        // 福利厚生パッケージ（2026-12-18）: 充実+1・手厚い+2.
        extraApplicants;
  }

  static int _seededBaseCount({
    required int runSeed,
    required PublicDemoRecruitmentMedium medium,
    required int month,
    required int rollBonus,
  }) {
    // オフィス4段階: 広いオフィスほど応募が増える（[rollBonus] を足す）.
    final rolled = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.recruitmentCandidate,
      identifier: 'applicant-count:${medium.name}',
    ).nextInt(100);
    final roll = rolled + rollBonus > 99 ? 99 : rolled + rollBonus;
    if (medium == PublicDemoRecruitmentMedium.free) {
      return roll < 30 ? 0 : (roll < 80 ? 1 : 2);
    }
    if (isQuiet(month)) return roll < 30 ? 0 : 1;
    return roll < 10 ? 0 : (roll < 35 ? 1 : (roll < 70 ? 2 : 3));
  }

  /// Candidates the engineer board compares to pick its most experienced
  /// applicant.
  static int qualityBatchSizeFor(int month) =>
      PublicDemoCalendar.monthOfYear(month) >= 13 ? 5 : 3;

  static String labelFor(int month) {
    if (isBusy(month)) return '採用の繁忙期（応募が多い）';
    if (isQuiet(month)) return '採用の閑散期（応募が少ない）';
    if (PublicDemoCalendar.monthOfYear(month) >= 13) return '即戦力が動く時期';
    return '通常期';
  }
}
