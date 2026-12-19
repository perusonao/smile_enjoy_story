import 'dart:math';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_employee_traits.dart';
import '../../../game/public_demo/public_demo_skill_sheet_padding.dart';
import 'public_demo_ability_rank.dart';
import 'public_demo_nurture_card.dart';
import 'public_demo_sales_decisions.dart';

/// 社員詳細のパラメータ欄とスキルシート欄、候補者の履歴書（Owner決定
/// 2026-12-18）. 表示専用で、ゲームの状態は何も変えない.

/// パラメータ欄の1行.
///
/// 分かったものは「開発 高 経験年数以上の腕」、うっすらは「高？」、
/// まだ分からないものは「？」と、何をすれば分かるか.
class PublicDemoParamRow {
  const PublicDemoParamRow({
    required this.label,
    required this.mark,
    required this.line,
    this.band,
    this.faint = false,
  });

  /// 「開発」「健康・勤怠・素行」（分からないものは条件ごとにまとめる）.
  final String label;

  /// 「高」「中」「低」「高？」「？」.
  final String mark;

  /// 一言、または分かる条件.
  final String line;

  /// 分かった帯（まだ分からなければ null）.
  final PublicDemoTraitBand? band;

  /// 採用面接の印象だけで、まだはっきりしない.
  final bool faint;

  bool get known => band != null;
}

/// まだ分からないパラメータが、何をすれば分かるか.
class PublicDemoParamConditions {
  const PublicDemoParamConditions._();

  static const String tech = 'その分野の案件に1か月参画で分かる';
  static const String attendance = '案件の面談に同席すると分かる';
  static const String oneOnOne = '1on1で話すと分かる';
  static const String negotiation = '営業に回して1か月で分かる';
  static const String problems = '休み・遅刻など問題が起きると分かる';

  static String of(PublicDemoTrait trait) => switch (trait) {
    PublicDemoTrait.techDev ||
    PublicDemoTrait.techInfra ||
    PublicDemoTrait.techOps => tech,
    PublicDemoTrait.sociability || PublicDemoTrait.proposal => attendance,
    PublicDemoTrait.patience || PublicDemoTrait.ambition => oneOnOne,
    PublicDemoTrait.negotiation => negotiation,
    PublicDemoTrait.health ||
    PublicDemoTrait.attendance ||
    PublicDemoTrait.conduct => problems,
  };

  /// うっすら分かったものが、はっきりする条件.
  static String sharpen(PublicDemoTrait trait) => switch (of(trait)) {
    tech => '採用面接の印象・参画1か月で確定',
    attendance => '採用面接の印象・面談の同席で確定',
    _ => '採用面接の印象',
  };
}

/// スキルシート欄（社員）と履歴書（候補者）で使う、技術1つと経験.
class PublicDemoSkillLine {
  const PublicDemoSkillLine({required this.language, required this.years});

  final String language;
  final String years;

  @override
  String toString() => '$language $years';
}

/// 社員のスキルシート欄: エンジニア歴・使える技術と経験年数・盛りの有無.
class PublicDemoSkillSheetSummary {
  const PublicDemoSkillSheetSummary({
    required this.career,
    required this.skills,
    required this.padded,
    required this.paddingLine,
  });

  /// 「3年」「なし」.
  final String career;
  final List<PublicDemoSkillLine> skills;

  /// 経験を盛ったスキルシートで出しているか.
  final bool padded;
  final String paddingLine;

  static const int maxSkills = 3;

  static PublicDemoSkillSheetSummary of(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final runtime = aggregate.state.runtimeForOrNull(engineerId);
    final skills = <(String, int)>[];
    var longest = 0;
    if (runtime != null) {
      final languages = [
        runtime.primaryLanguage,
        for (final language in runtime.languageSkills.keys)
          if (language != runtime.primaryLanguage) language,
      ];
      for (final language in languages) {
        final skill = runtime.languageSkills[language];
        if (skill == null) continue;
        // 客先の面談が見る経験（[PublicDemoClientBook.fitFor] と同じ実際の
        // 経験）. 実際の経験が記録されていない人は履歴書の経験を出す.
        final months = skill.actualExperienceMonths > 0
            ? skill.actualExperienceMonths
            : skill.displayedExperienceMonths;
        if (months <= 0) continue;
        longest = max(longest, months);
        skills.add((PublicDemoClientBook.languageLabel(language), months));
      }
    }
    final careerMonths = max(runtime?.totalItExperienceMonths ?? 0, longest);
    final projectId = aggregate.clientBook.paddedSkillSheets[engineerId];
    final title = projectId == null
        ? null
        : PublicDemoSalesDecisions.projectById(aggregate, projectId)?.title;
    return PublicDemoSkillSheetSummary(
      career: careerMonths <= 0
          ? 'なし'
          : PublicDemoClientBook.yearsLabel(careerMonths),
      skills: [
        for (final (language, months) in skills.take(maxSkills))
          PublicDemoSkillLine(
            language: language,
            years: PublicDemoClientBook.yearsLabel(months),
          ),
      ],
      padded: projectId != null,
      paddingLine: projectId == null
          ? 'なし（経歴どおりに出している）'
          : 'あり：${title ?? '今の案件'}に経験'
                '+${PublicDemoSkillSheetPadding.paddedMonths ~/ 12}年で出している',
    );
  }
}

/// 社員詳細シートの中身（パラメータ欄・スキルシート欄）.
class PublicDemoPersonProfile {
  const PublicDemoPersonProfile({
    required this.params,
    required this.knownCount,
    required this.sheet,
    required this.ability,
    this.nurture,
  });

  final List<PublicDemoParamRow> params;

  /// 育成とエピソード（2026-12-18）:「育成」タブの内容. null なら出さない.
  final PublicDemoNurtureCard? nurture;

  /// 能力ランク表示（2026-12-18）: ランク・特徴名とタイル.
  final PublicDemoAbilityProfile ability;

  /// 分かった項目の数（本音を含む12項目のうち）.
  final int knownCount;
  final PublicDemoSkillSheetSummary sheet;

  static const int itemCount = 12;

  static PublicDemoPersonProfile ofEmployee(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) => PublicDemoPersonProfile(
    params: paramRows(aggregate, engineerId),
    knownCount: _knownCount(aggregate, engineerId),
    sheet: PublicDemoSkillSheetSummary.of(aggregate, engineerId),
    ability: PublicDemoAbilityProfile.ofEmployee(aggregate, engineerId),
    nurture: PublicDemoNurtureCard.of(aggregate, engineerId),
  );

  static int _knownCount(PublicDemoAggregate aggregate, String engineerId) {
    final known = aggregate.traitKnowledgeOf(engineerId);
    return PublicDemoTrait.values
            .where((t) => known.clarityOf(t) == PublicDemoTraitClarity.clear)
            .length +
        (known.knowsFeelings ? 1 : 0);
  }

  /// パラメータ欄の行. 分かったものは1つずつ、まだ分からないものは
  /// 分かる条件ごとにまとめる（条件の最初の項目の位置に並べる）.
  static List<PublicDemoParamRow> paramRows(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final traits = aggregate.traitsOf(engineerId);
    final known = aggregate.traitKnowledgeOf(engineerId);
    final rows = <PublicDemoParamRow>[];
    final unknownGroups = <String, List<String>>{};
    final groupIndex = <String, int>{};
    void unknown(String condition, String label) {
      final group = unknownGroups[condition];
      if (group != null) {
        group.add(label);
        return;
      }
      unknownGroups[condition] = [label];
      groupIndex[condition] = rows.length;
      rows.add(PublicDemoParamRow(label: label, mark: '？', line: condition));
    }

    for (final trait in PublicDemoTrait.displayOrder) {
      final clarity = known.clarityOf(trait);
      final band = traits.bandOf(trait);
      switch (clarity) {
        case PublicDemoTraitClarity.clear:
          rows.add(
            PublicDemoParamRow(
              label: trait.label,
              mark: band.label,
              line: PublicDemoTraitWords.phrase(trait, band),
              band: band,
            ),
          );
        case PublicDemoTraitClarity.faint:
          rows.add(
            PublicDemoParamRow(
              label: trait.label,
              mark: '${band.label}？',
              line: PublicDemoParamConditions.sharpen(trait),
              band: band,
              faint: true,
            ),
          );
        case null:
          unknown(PublicDemoParamConditions.of(trait), trait.label);
      }
    }
    if (known.knowsFeelings) {
      rows.add(
        PublicDemoParamRow(
          label: '本音',
          mark: traits.dislikesEngineering ? '△' : '○',
          line: PublicDemoTraitWords.feelings(traits.dislikesEngineering),
          band: traits.dislikesEngineering
              ? PublicDemoTraitBand.low
              : PublicDemoTraitBand.high,
        ),
      );
    } else {
      unknown(PublicDemoParamConditions.oneOnOne, '本音');
    }
    // まとめた行の名前を「忍耐力・向上心・本音」にする.
    for (final entry in unknownGroups.entries) {
      final index = groupIndex[entry.key]!;
      rows[index] = PublicDemoParamRow(
        label: entry.value.join('・'),
        mark: '？',
        line: entry.key,
      );
    }
    return rows;
  }
}

/// 候補者の履歴書シート（パラメータ11種は見せない）.
class PublicDemoResumeData {
  const PublicDemoResumeData({
    required this.applicantId,
    required this.name,
    required this.career,
    required this.skills,
    required this.salary,
    required this.personality,
    required this.interviewed,
  });

  final String applicantId;
  final String name;

  /// 「エンジニア歴3年」「なし」.
  final String career;
  final List<PublicDemoSkillLine> skills;

  /// 「月37万円」.
  final String salary;

  /// 人柄の手がかり1行（面接前は自己PR、面接後は面接の印象）.
  final String personality;
  final bool interviewed;

  static PublicDemoResumeData? of(
    PublicDemoAggregate aggregate,
    String applicantId,
  ) {
    final resume = aggregate.resumeFor(applicantId);
    if (resume == null) return null;
    final careerMonths = resume.careerMonths;
    final skillMonths = resume.languageMonths > 0
        ? resume.languageMonths
        : careerMonths;
    return PublicDemoResumeData(
      applicantId: applicantId,
      name: resume.name,
      career: careerMonths <= 0
          ? 'なし'
          : PublicDemoClientBook.yearsLabel(careerMonths),
      skills: [
        PublicDemoSkillLine(
          language: PublicDemoClientBook.languageLabel(resume.language),
          years: skillMonths <= 0
              ? '学習中（実務なし）'
              : PublicDemoClientBook.yearsLabel(skillMonths),
        ),
      ],
      salary: '月${resume.requestedMonthlySalary ~/ 10000}万円',
      personality: resume.impression ?? '自己PR「${resume.selfPr}」',
      interviewed: resume.interviewed,
    );
  }
}
