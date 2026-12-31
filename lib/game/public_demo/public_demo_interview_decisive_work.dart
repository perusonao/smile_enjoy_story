/// 面談の振り返りの先頭に出す「決め手の仕事」（Owner承認の指摘 2026-12-31）.
///
/// 面談の見込み（[PublicDemoClientBook.fitFor]）が見るのは、案件の技術の経験と
/// 分野経験。その経験を一番支えた仕事を1つ選ぶ。表示だけに使い、合否の計算には
/// 使わない.
library;

import '../../domain/domain.dart';
import 'public_demo_aggregate.dart';
import 'public_demo_client_book.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_project_generator.dart';

abstract final class PublicDemoDecisiveWork {
  /// 仕事がまだない人（実務未経験）の1行.
  static const String noWorkLine = '決め手にできる仕事はまだありません';

  /// 案件の技術の経験が条件の年数に届かない人の1行（届かない経験は決め手に
  /// しない）.
  static const String shortExperienceLine = '条件に届く経験の仕事はまだありません';

  /// 盛った経歴を突っ込まれる面談の仕事.
  static const String paddedWork = 'スキルシートに足した経験';

  /// [engineerId] が [projectId] の面談を受ける前の状態で作る1行. 面談の結果を
  /// 反映したあとは参画や履歴が変わるので、必ず面談の前に呼ぶ.
  static String lineFor(
    PublicDemoAggregate aggregate,
    String engineerId,
    String? projectId,
  ) {
    final work = projectId == null
        ? null
        : workFor(aggregate, engineerId, projectId);
    if (work == null) return noWorkLine;
    if (work != paddedWork &&
        isShort(aggregate.offerFitFor(engineerId, projectId!)!)) {
      return shortExperienceLine;
    }
    return '決め手はこの仕事でした：$work';
  }

  /// スキルシートに書く案件の技術の経験が、案件の条件に届かないか（未経験を
  /// 含む）. 面談の理由の「経験が足りない」と同じ数え方.
  static bool isShort(PublicDemoOfferFit fit) =>
      fit.relevantMonths < fit.requiredYears * 12;

  /// [engineerId] の、面談で見る仕事を選ぶ. 盛った経歴を突っ込まれるなら、その
  /// 足した経験. 仕事がなければ null. 条件に届くかは見ない（[lineFor] が見る）.
  static String? workFor(
    PublicDemoAggregate aggregate,
    String engineerId,
    String projectId,
  ) {
    final runtime = aggregate.state.runtimeForOrNull(engineerId);
    final fit = aggregate.offerFitFor(engineerId, projectId);
    if (runtime == null || fit == null) return null;
    if (aggregate.paddingProbedFor(engineerId, projectId)) return paddedWork;

    Industry? industryOf(String id) =>
        PublicDemoSeededProjectGenerator.regenerate(
          runSeed: aggregate.runSeed,
          projectId: id,
        )?.project.industry;
    return pick(
      runtime: runtime,
      language: fit.language,
      industry: industryOf(projectId),
      // 古い順（終わった仕事 → 今の参画）.
      jobs: [
        ...runtime.careerHistory,
        for (final a in aggregate.workflow.assignments)
          if (a.engineerId == engineerId && a.monthsCredited > 0)
            CareerHistoryEntry(
              id: 'current',
              projectName: aggregate.assignmentTitleOf(a),
              experienceMonths: a.monthsCredited,
              languages: [runtime.primaryLanguage],
              industry: a.projectId == null ? null : industryOf(a.projectId!),
            ),
      ],
    );
  }

  /// 選んだ仕事の表示（「案件名（4か月）」など）. [jobs] は古い順.
  ///
  /// 1. 案件の技術 [language] を使った参画の仕事。分野が同じ → 長い → 新しい の順.
  /// 2. なければ、入社前のその技術の開発.
  /// 3. その技術が未経験なら、一番長い仕事（参画 → 入社前）.
  static String? pick({
    required PublicDemoEngineerRuntime runtime,
    required ProgrammingLanguage language,
    required Industry? industry,
    required List<CareerHistoryEntry> jobs,
  }) {
    int sameField(CareerHistoryEntry job) =>
        industry != null && job.industry == industry ? 1 : 0;
    String? best(Iterable<CareerHistoryEntry> candidates) {
      CareerHistoryEntry? chosen;
      for (final job in candidates) {
        final better =
            chosen == null ||
            sameField(job) > sameField(chosen) ||
            (sameField(job) == sameField(chosen) &&
                job.experienceMonths >= chosen.experienceMonths);
        if (better) chosen = job;
      }
      return chosen == null
          ? null
          : '${chosen.projectName}'
                '（${PublicDemoClientBook.yearsLabel(chosen.experienceMonths)}）';
    }

    int heldMonths(ProgrammingLanguage l) =>
        runtime.languageSkills[l]?.actualExperienceMonths ?? 0;
    String before(ProgrammingLanguage l) =>
        '入社前の${PublicDemoClientBook.languageLabel(l)}の開発'
        '（${PublicDemoClientBook.yearsLabel(heldMonths(l))}）';

    final used = best(jobs.where((j) => j.languages.contains(language)));
    if (used != null) return used;
    if (heldMonths(language) > 0) return before(language);
    final other = best(jobs);
    if (other != null) return other;
    ProgrammingLanguage? longest;
    for (final l in runtime.languageSkills.keys) {
      if (heldMonths(l) > (longest == null ? 0 : heldMonths(longest))) {
        longest = l;
      }
    }
    if (longest != null) return before(longest);
    final total = runtime.totalItExperienceMonths;
    return total > 0
        ? '入社前のITの仕事（${PublicDemoClientBook.yearsLabel(total)}）'
        : null;
  }
}
