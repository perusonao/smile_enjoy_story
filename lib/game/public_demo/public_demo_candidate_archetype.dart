import '../../domain/domain.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_recruitment_medium.dart';
import 'public_demo_rng.dart';

/// 再設計 第2段階「判断の密度」: 候補者アーキタイプ（固定12名の前半6名）.
///
/// Fixed, hand-written candidates that appear in their own season when the
/// player posts on the engineer job board ([PublicDemoRecruitmentSeason]).
/// Each has a résumé (skill sheet) and interview notes concrete enough to
/// make hiring a bet on a person: the résumé can overstate
/// ([boaster]) or understate ([craftsman]), and the truth only shows in the
/// pre-entry sales interviews and on the job — the hidden
/// [PublicDemoApplicant.salesSkillFit] is their real capability.
class PublicDemoCandidateArchetype {
  const PublicDemoCandidateArchetype({
    required this.key,
    required this.label,
    required this.name,
    required this.age,
    required this.resumeSummary,
    required this.skillSheet,
    required this.interviewNotes,
    required this.firstMonth,
    required this.lastMonth,
    required this.experienceMonths,
    required this.actualCapability,
    required this.requestedMonthlySalary,
    required this.interviewScore,
    required this.acceptanceScore,
    required this.joiningMorale,
    required this.growthPotential,
    required this.retention,
    this.fastLearner = false,
  });

  final String key;

  /// The archetype's own name (for the design doc / reports; the player
  /// sees the candidate's name and their skill sheet).
  final String label;
  final String name;
  final int age;
  final String resumeSummary;

  /// Skill-sheet lines shown before the interview.
  final List<String> skillSheet;

  /// What the recruitment interview reveals (shown once interviewed).
  final List<String> interviewNotes;

  /// Internal months the candidate is on the market in.
  final int firstMonth;
  final int lastMonth;

  /// IT experience the résumé claims.
  final int experienceMonths;

  /// Real capability (hidden; becomes the engineer's skill on joining).
  final int actualCapability;
  final int requestedMonthlySalary;
  final int interviewScore;
  final int acceptanceScore;

  /// Satisfaction on joining.
  final int joiningMorale;
  final int growthPotential;
  final int retention;
  final bool fastLearner;

  static const String idPrefix = 'archetype-';

  String get applicantId => '$idPrefix$key';

  bool isOnMarketIn(int month) => month >= firstMonth && month <= lastMonth;

  static const boaster = PublicDemoCandidateArchetype(
    key: 'boaster',
    label: '盛り癖の自信家',
    name: '黒田 翔',
    age: 29,
    resumeSummary: 'Java 5年・29歳 / リーダー経験あり（自己申告）',
    skillSheet: [
      'Java 5年、要件定義〜テストまで一通り（自己申告）',
      '「3名チームのリーダー」と記載。体制図や担当範囲の記載はない',
      '直近2社はいずれも1年半で退職',
    ],
    interviewNotes: [
      '受け答えは早く自信がある。面接官の印象は良い',
      '設計の具体例を聞くと、話が抽象的になって細部が出てこない',
      '「どんな案件でも大丈夫です」と即答',
    ],
    firstMonth: 5,
    lastMonth: 7,
    experienceMonths: 60,
    actualCapability: 62,
    requestedMonthlySalary: 320000,
    interviewScore: 76,
    acceptanceScore: 64,
    joiningMorale: 70,
    growthPotential: 2,
    retention: 2,
  );

  static const craftsman = PublicDemoCandidateArchetype(
    key: 'craftsman',
    label: '謙遜型の職人',
    name: '森下 誠',
    age: 34,
    resumeSummary: 'C# 4年・34歳 / 製造中心（本人談）',
    skillSheet: [
      'C# 4年、製造・単体テスト中心と控えめな記載',
      '前職は業務系パッケージの保守。障害対応の記載が具体的',
      '資格欄は空欄',
    ],
    interviewNotes: [
      '自己PRは短く、面接の印象は地味',
      '障害対応の話になると原因の切り分けが具体的で筋が通っている',
      '「設計もやっていましたが、たいしたことはないです」',
    ],
    firstMonth: 6,
    lastMonth: 8,
    experienceMonths: 96,
    actualCapability: 82,
    requestedMonthlySalary: 330000,
    interviewScore: 50,
    acceptanceScore: 74,
    joiningMorale: 62,
    growthPotential: 3,
    retention: 4,
  );

  static const certHunter = PublicDemoCandidateArchetype(
    key: 'certHunter',
    label: '資格マニア',
    name: '小池 美咲',
    age: 26,
    resumeSummary: 'Java 2年・26歳 / 基本・応用情報、AWS SAA',
    skillSheet: [
      'Java 2年、テストと小規模改修が中心',
      '基本情報・応用情報・AWS SAA を2年で取得',
      '学習記録をブログで毎週公開',
    ],
    interviewNotes: [
      '資格の勉強法は熱心に話す',
      '実務での失敗談を聞くと少し詰まる。現場経験はまだ浅い',
      '研修制度について具体的に質問してきた（伸びしろが大きい）',
    ],
    firstMonth: 5,
    lastMonth: 9,
    experienceMonths: 24,
    actualCapability: 60,
    requestedMonthlySalary: 260000,
    interviewScore: 64,
    acceptanceScore: 72,
    joiningMorale: 68,
    growthPotential: 5,
    retention: 3,
    fastLearner: true,
  );

  static const returner = PublicDemoCandidateArchetype(
    key: 'returner',
    label: 'ブランク明け',
    name: '西村 恵',
    age: 38,
    resumeSummary: 'Java 6年・38歳 / 介護で2年離職、復職希望',
    skillSheet: [
      'Java 6年、金融系の開発・保守',
      '家族の介護で2年間離職。現在は落ち着いている',
      '希望給与は相場より低め',
    ],
    interviewNotes: [
      'ブランクの事情を正直に説明',
      '「勘を戻すまで研修の時間がほしい」と希望',
      '長く働ける会社を探している（定着しやすい）',
    ],
    firstMonth: 7,
    lastMonth: 10,
    experienceMonths: 72,
    actualCapability: 66,
    requestedMonthlySalary: 250000,
    interviewScore: 58,
    acceptanceScore: 82,
    joiningMorale: 74,
    growthPotential: 4,
    retention: 5,
  );

  static const rateSeeker = PublicDemoCandidateArchetype(
    key: 'rateSeeker',
    label: '単価志向の中堅',
    name: '大野 隆之',
    age: 36,
    resumeSummary: 'Java 9年・36歳 / 単価と評価にこだわり',
    skillSheet: [
      'Java 9年、設計〜リリースまで担当',
      '直近は単価80万円台の案件と記載',
      '希望給与38万円',
    ],
    interviewNotes: [
      '「私をいくらの単価で出してもらえますか」と逆質問',
      '技術の説明は的確。実力は確か',
      '単価の低い案件に入れると不満を持ちそう（給与の2倍未満の単価で不満）',
    ],
    firstMonth: 8,
    lastMonth: 11,
    experienceMonths: 108,
    actualCapability: 80,
    requestedMonthlySalary: 380000,
    interviewScore: 70,
    acceptanceScore: 56,
    joiningMorale: 60,
    growthPotential: 2,
    retention: 3,
  );

  static const veteranLead = PublicDemoCandidateArchetype(
    key: 'veteranLead',
    label: 'リーダー候補のベテラン',
    name: '石田 博',
    age: 44,
    resumeSummary: 'Java 14年・44歳 / PL経験3件',
    skillSheet: [
      'Java 14年、PLとして5〜8名体制を3件',
      '顧客折衝・見積もり・進捗管理の記載が具体的',
      '希望給与46万円（リーダー給与帯42〜50万円）',
    ],
    interviewNotes: [
      'ホワイトボードに体制図を書いて説明できる',
      '「チーム案件なら力を出せる。単独常駐は気が進まない」',
      'リード案件・チーム案件の入場条件（Lv4）を満たす',
    ],
    firstMonth: 8,
    lastMonth: 10,
    experienceMonths: 168,
    actualCapability: 91,
    requestedMonthlySalary: 460000,
    interviewScore: 76,
    acceptanceScore: 62,
    joiningMorale: 64,
    growthPotential: 2,
    retention: 4,
  );

  static const all = [
    boaster,
    craftsman,
    certHunter,
    returner,
    rateSeeker,
    veteranLead,
  ];

  static PublicDemoCandidateArchetype? forApplicantId(String applicantId) {
    if (!applicantId.startsWith(idPrefix)) return null;
    return all
        .where((archetype) => archetype.applicantId == applicantId)
        .firstOrNull;
  }

  /// Chance (0–100) that a named candidate is among an engineer
  /// job-board batch, when one is on the market.
  static const int appearanceChancePercent = 50;

  /// The archetype that appears when the engineer job board is used in
  /// [month], given the ones already met: with
  /// [appearanceChancePercent], one of the archetypes on the market that
  /// has not appeared yet (seeded per run and month), or `null`.
  static PublicDemoCandidateArchetype? appearingIn({
    required int runSeed,
    required int month,
    required PublicDemoRecruitmentMedium medium,
    required Iterable<String> alreadyMet,
  }) {
    if (medium != PublicDemoRecruitmentMedium.engineer) return null;
    final onMarket = [
      for (final archetype in all)
        if (archetype.isOnMarketIn(month) && !alreadyMet.contains(archetype.key))
          archetype,
    ];
    if (onMarket.isEmpty) return null;
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.recruitmentCandidate,
      identifier: 'archetype',
    );
    if (random.nextInt(100) >= appearanceChancePercent) return null;
    return onMarket[random.nextInt(onMarket.length)];
  }

  PublicDemoApplicant toApplicant() => PublicDemoApplicant(
    id: applicantId,
    name: name,
    resumeSummary: resumeSummary,
    interviewScore: interviewScore,
    acceptanceScore: acceptanceScore,
    salesSkillFit: actualCapability,
    experienceMonths: experienceMonths,
    requestedMonthlySalary: requestedMonthlySalary,
  );

  /// The joined engineer's runtime: real capability in their main
  /// language, and their own growth/retention traits.
  PublicDemoEngineerRuntime runtime() {
    final language = key == 'craftsman'
        ? ProgrammingLanguage.csharp
        : ProgrammingLanguage.java;
    return PublicDemoEngineerRuntime(
      engineerId: applicantId,
      primaryLanguage: language,
      languageSkills: {
        language: LanguageSkill(
          language: language,
          displayedExperienceMonths: experienceMonths,
          actualExperienceMonths: experienceMonths,
          actualSkill: actualCapability,
        ),
      },
      techSkills: const TechSkillLevels.zero(),
      hidden: HiddenParameters(
        growthPotential: growthPotential,
        stressTolerance: 3,
        retention: retention,
        projectInterviewSkill: 3,
        turnoverIntent: 50,
      ),
      abilities: fastLearner ? {EmployeeAbility.fastLearner} : const {},
      confirmedLanguages: {language},
      totalItExperienceMonths: experienceMonths,
    );
  }
}
