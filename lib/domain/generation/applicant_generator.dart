import 'dart:math';

import '../models/applicant.dart';
import '../models/applicant_type.dart';
import '../models/education.dart';
import '../models/gender.dart';
import '../models/hidden_parameters.dart';
import '../models/language_skill.dart';
import '../models/personality_traits.dart';
import '../models/programming_language.dart';
import '../models/tech_skill_levels.dart';
import 'applicant_distribution.dart';
import 'int_range.dart';
import 'name_pool.dart';
import 'weighted_pick.dart';

/// Generates [Applicant]s per the Phase 0 design doc.
///
/// Deterministic: constructing two generators with the same [seed] and
/// calling [generate] the same number of times produces identical
/// applicants, in the same order. Never reads `DateTime.now()` or any other
/// non-deterministic source.
class ApplicantGenerator {
  final int seed;
  final Random _rng;
  int _sequence = 0;

  ApplicantGenerator({
    required this.seed,
    this.ageRanges = ageRangeByType,
    this.legacyAgeCappedExperience = false,
  }) : _rng = Random(seed);

  /// 年齢の抽選の幅。能力・給与に影響しないことをテストで確かめるために
  /// 差し替えられる.
  final Map<ApplicantType, IntRange> ageRanges;

  /// 以前の規則（エンジニア歴を「年齢−20年」で打ち切る）。その規則で作られて
  /// セーブに残っている応募者を、同じ人として作り直すときだけ使う。新しい
  /// 応募者には使わない.
  final bool legacyAgeCappedExperience;

  /// Generates [count] applicants in sequence.
  List<Applicant> generate(int count) {
    return List.generate(count, (_) => _generateOne());
  }

  Applicant _generateOne() {
    _sequence++;
    final id = 'applicant-$seed-$_sequence';

    final type = pickWeighted(applicantTypeWeights, _rng);
    final drawnAge = ageRanges[type]!.pick(_rng);
    // 年齢はエンジニア歴・能力・給与を決めない（Owner指示）。経歴が先に
    // 決まり、表示する年齢のほうを経歴と矛盾しないように合わせる.
    final totalItExperienceMonths = _pickTotalItExperienceMonths(
      type,
      capMonths: legacyAgeCappedExperience
          ? (drawnAge - itExperienceStartAge) * 12
          : null,
    );
    final age = legacyAgeCappedExperience
        ? drawnAge
        : max(
            drawnAge,
            itExperienceStartAge + (totalItExperienceMonths / 12).ceil(),
          );

    final mainLanguage = pickWeighted(languageWeightsByType[type]!, _rng);
    final subLanguageCount = pickWeighted(subLanguageCountWeights, _rng);
    final subLanguagePool = Map<ProgrammingLanguage, double>.from(
      languageWeightsByType[type]!,
    )..remove(mainLanguage);
    final subLanguages = pickWeightedDistinct(
      subLanguagePool,
      subLanguageCount,
      _rng,
    );

    final personality = _pickPersonality(type);

    final languageSkills = _buildLanguageSkills(
      mainLanguage: mainLanguage,
      subLanguages: subLanguages,
      totalItExperienceMonths: totalItExperienceMonths,
      dishonesty: personality.dishonesty,
    );

    final techSkills = _pickTechSkills(type);
    final hidden = _pickHiddenParameters();

    final desiredMonthlySalary = _pickSalary(
      type: type,
      mainLanguageActualSkill: languageSkills[mainLanguage]!.actualSkill,
      techSkills: techSkills,
      totalItExperienceMonths: totalItExperienceMonths,
    );

    final education = pickWeighted(educationWeights, _rng);
    final major =
        education == Education.university ||
            education == Education.graduateSchool
        ? pickWeighted(higherEducationMajorWeights, _rng)
        : Major.informationTechnology;

    // 国籍・日本語レベル・希望給与は、上の乱数列を1つも動かさずに決める
    // （外国籍の仕組み 2026-12-20）: 以前と同じ回数だけ引いた値は捨て、
    // 外国籍かどうかは [seed] と連番だけから決まる別の乱数で決める。
    // 能力（経験・スキル・性格）は国籍で決まらない.
    // 引く順番は以前のコンストラクタ呼び出しと同じ（名前→国籍→転職回数→
    // 働き方→日本語→英語→資格）.
    final native = _pickName();
    _rng.nextInt(nationalityPool.length); // 以前の国籍の抽選（値は使わない）
    final jobChangeCount = jobChangeCountRange.pick(_rng);
    final desiredWorkStyle = pickWeighted(workStyleWeights, _rng);
    pickWeighted(japaneseLevelDistribution, _rng); // 以前の日本語の抽選（値は使わない）
    final englishLevel = pickWeighted(englishLevelDistribution, _rng);
    final qualifications = _pickQualifications();

    final profile = _pickForeignProfile(id: id, fallback: native);

    return Applicant(
      id: id,
      type: type,
      name: profile.name,
      gender: profile.gender,
      age: age,
      nationality: profile.nationality,
      education: education,
      major: major,
      totalItExperienceMonths: totalItExperienceMonths,
      jobChangeCount: jobChangeCount,
      desiredMonthlySalary: profile.isForeign
          ? foreignDesiredSalary(desiredMonthlySalary)
          : desiredMonthlySalary,
      desiredWorkStyle: desiredWorkStyle,
      japaneseLevel: profile.japaneseLevel,
      englishLevel: englishLevel,
      qualifications: qualifications,
      languageSkills: languageSkills,
      mainLanguage: mainLanguage,
      subLanguages: subLanguages,
      techSkills: techSkills,
      personality: personality,
      hidden: hidden,
    );
  }

  /// 外国籍の仕組み（2026-12-20）: 一定割合が外国籍になり、日本語レベルが
  /// 付く。決めるのは別の乱数（[seed]・連番だけが元）で、能力の乱数列には
  /// 触れない。外国籍でない人は日本語が母語（Lv5）.
  ({
    String name,
    Gender gender,
    String nationality,
    int japaneseLevel,
    bool isForeign,
  })
  _pickForeignProfile({
    required String id,
    required ({String name, Gender gender}) fallback,
  }) {
    final rng = Random(seed * 1000003 + _sequence * 7919 + 20261220);
    if (rng.nextDouble() >= foreignApplicantChance) {
      return (
        name: fallback.name,
        gender: fallback.gender,
        nationality: nativeNationality,
        japaneseLevel: nativeJapaneseLevel,
        isForeign: false,
      );
    }
    final nationality =
        foreignNationalityPool[rng.nextInt(foreignNationalityPool.length)];
    final japaneseLevel = pickWeighted(foreignJapaneseLevelDistribution, rng);
    final names = foreignNamePools[nationality]!;
    final surname = names.surnames[rng.nextInt(names.surnames.length)];
    // 性別を先に決めてから名前を選ぶ. 抽選は1回のまま（乱数列を変えない）で、
    // 引いた位置が性別を決め、名前はその性別のもの.
    final pick = rng.nextInt(names.givenNames.length);
    final gender = genderOfPersonName(names.givenNames[pick]);
    final given = names.givenNames[pick];
    return (
      name: '$surname $given',
      gender: gender,
      nationality: nationality,
      japaneseLevel: japaneseLevel,
      isForeign: true,
    );
  }

  int _pickTotalItExperienceMonths(ApplicantType type, {int? capMonths}) {
    final typeRange = itExperienceYearsRangeByType[type]!;
    final minMonths = typeRange.min * 12;
    final maxMonths = min(typeRange.max * 12, capMonths ?? typeRange.max * 12);
    final clampedMinMonths = min(minMonths, maxMonths);
    if (clampedMinMonths >= maxMonths) return maxMonths;
    return clampedMinMonths + _rng.nextInt(maxMonths - clampedMinMonths + 1);
  }

  PersonalityTraits _pickPersonality(ApplicantType type) {
    int trait(String name) {
      final overrides = personalityOverridesByType[type]?[name];
      return pickWeighted(overrides ?? basePersonalityDistribution, _rng);
    }

    return PersonalityTraits(
      looks: trait('looks'),
      cleanliness: trait('cleanliness'),
      communication: trait('communication'),
      alcoholTolerance: trait('alcoholTolerance'),
      seriousness: trait('seriousness'),
      dishonesty: trait('dishonesty'),
    );
  }

  Map<ProgrammingLanguage, LanguageSkill> _buildLanguageSkills({
    required ProgrammingLanguage mainLanguage,
    required List<ProgrammingLanguage> subLanguages,
    required int totalItExperienceMonths,
    required int dishonesty,
  }) {
    final result = <ProgrammingLanguage, LanguageSkill>{};
    for (final language in ProgrammingLanguage.values) {
      int actualMonths;
      if (language == mainLanguage) {
        final pct = mainLanguageExperiencePercentRange.pick(_rng);
        actualMonths = (totalItExperienceMonths * pct / 100).round();
      } else if (subLanguages.contains(language)) {
        final pct = subLanguageExperiencePercentRange.pick(_rng);
        actualMonths = (totalItExperienceMonths * pct / 100).round();
      } else {
        actualMonths = 0;
      }
      actualMonths = actualMonths.clamp(0, totalItExperienceMonths);

      var displayedMonths = actualMonths;
      if (actualMonths > 0) {
        final inflationChance =
            dishonestyInflationChanceByLevel[dishonesty] ?? 0;
        if (_rng.nextDouble() < inflationChance) {
          final inflationPct = dishonestyInflationPercentRange.pick(_rng);
          displayedMonths = (actualMonths * inflationPct / 100).round();
        }
      }
      // Never let a padded résumé exceed the applicant's declared total IT
      // experience, and never display less than the true experience.
      displayedMonths = displayedMonths.clamp(
        actualMonths,
        totalItExperienceMonths,
      );

      result[language] = LanguageSkill(
        language: language,
        displayedExperienceMonths: displayedMonths,
        actualExperienceMonths: actualMonths,
        actualSkill: _computeActualSkill(actualMonths),
      );
    }
    return result;
  }

  int _computeActualSkill(int actualExperienceMonths) {
    final years = actualExperienceMonths / 12.0;
    final base = actualSkillBase + years * actualSkillExperienceYearMultiplier;
    final variance = actualSkillVarianceRange.pick(_rng);
    return (base + variance).round().clamp(0, 100);
  }

  TechSkillLevels _pickTechSkills(ApplicantType type) {
    final ranges = techSkillRangesByType[type]!;
    return TechSkillLevels(
      database: ranges.database.pick(_rng),
      network: ranges.network.pick(_rng),
      infrastructure: ranges.infrastructure.pick(_rng),
      frontend: ranges.frontend.pick(_rng),
      backend: ranges.backend.pick(_rng),
      leader: ranges.leader.pick(_rng),
      manager: ranges.manager.pick(_rng),
    );
  }

  HiddenParameters _pickHiddenParameters() {
    final retention = pickWeighted(basePersonalityDistribution, _rng);
    // Turnover intent skews lower for high-retention applicants and higher
    // for low-retention ones, without ever losing its 0-100 range.
    final baseTurnover = _rng.nextInt(101);
    final turnoverIntent = (baseTurnover - (retention - 3) * 10).clamp(0, 100);

    return HiddenParameters(
      growthPotential: pickWeighted(basePersonalityDistribution, _rng),
      stressTolerance: pickWeighted(basePersonalityDistribution, _rng),
      retention: retention,
      projectInterviewSkill: pickWeighted(basePersonalityDistribution, _rng),
      turnoverIntent: turnoverIntent,
    );
  }

  int _pickSalary({
    required ApplicantType type,
    required int mainLanguageActualSkill,
    required TechSkillLevels techSkills,
    required int totalItExperienceMonths,
  }) {
    final range = salaryRangeByType[type]!;
    final typeExpMaxMonths = itExperienceYearsRangeByType[type]!.max * 12;

    final skillFactor = mainLanguageActualSkill / 100.0;
    final techAvg =
        (techSkills.database +
            techSkills.network +
            techSkills.infrastructure +
            techSkills.frontend +
            techSkills.backend +
            techSkills.leader +
            techSkills.manager) /
        7.0 /
        5.0;
    final expFactor = (totalItExperienceMonths / typeExpMaxMonths).clamp(
      0.0,
      1.0,
    );

    var abilityFactor = skillFactor * 0.5 + techAvg * 0.3 + expFactor * 0.2;
    final noise = _rng.nextDouble() * 0.3 - 0.15;
    abilityFactor = (abilityFactor + noise).clamp(0.0, 1.0);

    var salary = range.min + ((range.max - range.min) * abilityFactor).round();

    if (_rng.nextDouble() < bargainApplicantChance) {
      final discountPct = bargainDiscountPercentRange.pick(_rng);
      salary = (salary * (100 - discountPct) / 100).round();
    }

    salary = max(salary, 50000);
    return (salary / 1000).round() * 1000;
  }

  List<String> _pickQualifications() {
    final count = qualificationCountRange.pick(_rng);
    if (count == 0) return const [];
    final pool = List<String>.from(qualificationPool)..shuffle(_rng);
    return pool.take(count).toList();
  }

  /// 性別を先に決め、その性別の名前を付ける. 抽選は姓と名の2回のままで
  /// （同じ種からは以前と同じ名前）、名の抽選の位置が性別を決める.
  ({String name, Gender gender}) _pickName() {
    final surname = surnamePool[_rng.nextInt(surnamePool.length)];
    final pick = _rng.nextInt(givenNamePool.length);
    final gender = genderOfPersonName(givenNamePool[pick]);
    final given = givenNamePool[pick];
    return (name: '$surname $given', gender: gender);
  }
}
