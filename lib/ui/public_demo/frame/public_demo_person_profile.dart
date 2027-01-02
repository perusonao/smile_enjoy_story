import 'dart:math';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_position.dart';
import '../../../game/public_demo/public_demo_employee_traits.dart';
import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import '../../../game/public_demo/public_demo_skill_sheet_padding.dart';
import '../../../game/public_demo/public_demo_price_tier.dart'
    show PublicDemoEngineerLevel;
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

/// スキルシートの案件履歴の1行（Owner決定 2026-12-20）: 客先・案件名・単価・
/// 期間・勤務形態・契約の終わり方. 参画中・参画決定済みの案件も並ぶ.
class PublicDemoCareerRow {
  const PublicDemoCareerRow({
    required this.status,
    required this.clientName,
    required this.title,
    required this.rate,
    required this.period,
    required this.workStyle,
    required this.ending,
    required this.padded,
    this.position = '',
    this.field = '',
    this.current = false,
  });

  /// 募集ポジション（「SE」）と分野（「金融」）.
  final String position;
  final String field;

  /// 「参画中」「参画決定」「終了」.
  final String status;
  final String clientName;
  final String title;

  /// 「70万円/月」（分からなければ空）.
  final String rate;

  /// 「4か月」「〜9月・4か月」.
  final String period;

  /// 「完全常駐」「週3出社」など（分からなければ空）.
  final String workStyle;

  /// 契約の終わり方（「契約満了で終了」「9月まで」など）.
  final String ending;

  /// 盛って出した案件か.
  final bool padded;

  /// 参画中・参画決定済み（終わっていない案件）.
  final bool current;

  /// 360×800 でスクロールなしに収める行数の上限（残りは「ほかN件」）.
  static const int maxRows = 3;

  static String _man(int yen) => '${(yen / 10000).round()}万円/月';

  static String _style(String? name) =>
      PublicDemoWorkStyle.values
          .where((s) => s.name == name)
          .map((s) => s.label)
          .firstOrNull ??
      '';

  /// [engineerId] の履歴を、今の案件 → 新しい順に. 履歴のない社員は空.
  static List<PublicDemoCareerRow> of(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final rows = <PublicDemoCareerRow>[];
    final billed = aggregate.workflow.assignedEngineerIds(
      month: aggregate.state.month,
    );
    for (final a in aggregate.workflow.assignments) {
      if (a.engineerId != engineerId) continue;
      final projectId = a.projectId;
      final project = projectId == null
          ? null
          : PublicDemoSalesDecisions.projectById(aggregate, projectId);
      final rate = a.monthlyRate ?? project?.monthlyRate;
      final end = aggregate.contractShownEndMonthOf(a);
      // 取引先・単価が分からない参画も、欄を欠かさない（2026-12-27）.
      rows.add(
        PublicDemoCareerRow(
          status: billed.contains(engineerId) ? '参画中' : '参画決定',
          clientName:
              project?.clientName ??
              aggregate.clientNameOfAssignment(a) ??
              PublicDemoOrderDisplay.unknownClientLabel,
          title: project?.title ?? a.projectName,
          rate: rate == null ? '単価の記録なし' : _man(rate),
          period: end == null
              ? '${publicDemoMonthLabel(aggregate.contractStartMonthOf(a))}から'
              : '${aggregate.contractPeriodRangeOf(a)!}${aggregate.joinedNoteOf(a)}',
          workStyle: projectId == null
              ? ''
              : _style(
                  PublicDemoWorkStyle.ofProject(
                    runSeed: aggregate.state.runSeed,
                    projectId: projectId,
                  )?.name,
                ),
          ending: end == null
              ? '契約中'
              : end <= aggregate.state.month
              ? '今月まで'
              : 'あと${PublicDemoContractPeriod.remainingMonths(aggregate.state.month, end)}か月',
          padded:
              projectId != null &&
              aggregate.clientBook.isPadded(engineerId, projectId),
          position: rate == null
              ? ''
              : (a.priceTier ??
                        PublicDemoClientBook.positionFor(projectId, rate))
                    .short,
          field: project == null
              ? ''
              : PublicDemoField.label(project.project.industry),
          current: true,
        ),
      );
    }
    final runtime = aggregate.state.runtimeForOrNull(engineerId);
    if (runtime != null) {
      for (final e in runtime.careerHistory.reversed) {
        final end = e.endMonth;
        rows.add(
          PublicDemoCareerRow(
            status: '終了',
            clientName:
                e.clientNameSnapshot ??
                PublicDemoOrderDisplay.unknownClientLabel,
            title: e.projectName,
            rate: e.monthlyRate == null ? '単価の記録なし' : _man(e.monthlyRate!),
            period: end == null
                ? '${e.experienceMonths}か月'
                : '${PublicDemoContractPeriod.range(end - e.experienceMonths + 1, end)}'
                      '（${e.experienceMonths}か月）',
            workStyle: _style(e.workStyle),
            ending: e.endReason ?? '契約終了',
            padded: e.padded,
            position: e.monthlyRate == null
                ? ''
                : PublicDemoPosition.forRate(e.monthlyRate!).short,
            field: e.industry == null ? '' : PublicDemoField.label(e.industry!),
          ),
        );
      }
    }
    return rows;
  }
}

/// 社員のスキルシート欄: エンジニア歴・使える技術と経験年数・盛りの有無.
class PublicDemoSkillSheetSummary {
  const PublicDemoSkillSheetSummary({
    required this.career,
    required this.skills,
    required this.padded,
    required this.paddingLine,
    this.history = const [],
    this.workPreference = '',
    this.positionLine = '',
    this.fieldLine = '',
    this.profileLine = '',
  });

  /// 性別・国籍（「男性・日本」）.
  final String profileLine;

  /// 勤務形態の希望.
  final String workPreference;

  /// 技術者の格（「SE（Lv2）」）. 2026-12-20.
  final String positionLine;

  /// 分野経験（「金融 1年6か月・製造業 6か月」。まだなければ空）.
  final String fieldLine;

  /// 案件の履歴（今の案件 → 新しい順）. 古いセーブの社員は空.
  final List<PublicDemoCareerRow> history;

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
    final projectId = aggregate.activePaddedProjectIdOf(engineerId);
    final title = projectId == null
        ? null
        : PublicDemoSalesDecisions.projectById(aggregate, projectId)?.title;
    return PublicDemoSkillSheetSummary(
      profileLine: aggregate.profileLineOfEngineer(engineerId),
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
      history: PublicDemoCareerRow.of(aggregate, engineerId),
      workPreference: aggregate.workPreferenceFor(engineerId).label,
      positionLine: runtime == null
          ? ''
          : '${PublicDemoEngineerPosition.ofRuntime(runtime, currentAssignedMonths: aggregate.workflow.assignments.where((a) => a.engineerId == engineerId).fold<int>(0, (s, a) => s + a.monthsCredited)).short}'
                '（Lv${PublicDemoEngineerLevel.fromCapability(runtime.actualCapability)}）',
      fieldLine: runtime == null
          ? ''
          : (runtime.industryExperience.entries
                    .where((e) => e.value > 0)
                    .toList()
                  ..sort((a, b) => b.value.compareTo(a.value)))
                .take(3)
                .map(
                  (e) =>
                      '${PublicDemoField.label(e.key)} ${PublicDemoClientBook.yearsLabel(e.value)}',
                )
                .join('・'),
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
    required this.workPreference,
    required this.profileLine,
    required this.reading,
  });

  /// 年齢とエンジニア歴の見立て（面接後は伸びしろも）.
  final String reading;

  /// 性別・国籍（「女性・ベトナム（日本語N3）」）.
  final String profileLine;

  /// 勤務形態の希望（「リモート希望」など）.
  final String workPreference;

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
    final applicant = aggregate.workflow.applicants.firstWhere(
      (a) => a.id == applicantId,
    );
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
      salary: resume.salaryLine,
      personality: resume.impression ?? '自己PR「${resume.selfPr}」',
      interviewed: resume.interviewed,
      workPreference: resume.workPreference.label,
      profileLine: aggregate.profileLineOfApplicant(applicant),
      reading: aggregate.careerReadingOf(applicant),
    );
  }
}
