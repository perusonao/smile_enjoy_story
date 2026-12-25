// テストプレイ朝の回（2026-12-25）高優先度5件＋ひより給与の再現テスト.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/models/language_skill.dart';
import 'package:smile_enjoy_story/domain/models/programming_language.dart';
import 'package:smile_enjoy_story/domain/models/tech_skill_levels.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_candidate_generator.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_numbers.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_engineer_runtime.dart';
import 'package:smile_enjoy_story/domain/models/hidden_parameters.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_offer_outlook.dart';

const _client = PublicDemoClientBook.firstClientId;
const _kind = PublicDemoOfferKind.prospectEasy; // 求める経験1年

PublicDemoEngineerRuntime _runtime({
  required ProgrammingLanguage? holds,
  int months = 0,
  int totalIt = 60,
}) => PublicDemoEngineerRuntime(
  engineerId: 'e',
  primaryLanguage: ProgrammingLanguage.java,
  languageSkills: {
    if (holds != null)
      holds: LanguageSkill(
        language: holds,
        displayedExperienceMonths: months,
        actualExperienceMonths: months,
        actualSkill: 60,
      ),
  },
  techSkills: const TechSkillLevels.zero(),
  hidden: const HiddenParameters(
    growthPotential: 3,
    stressTolerance: 3,
    retention: 3,
    projectInterviewSkill: 3,
    turnoverIntent: 50,
  ),
  totalItExperienceMonths: totalIt,
);

PublicDemoOfferFit _fit(PublicDemoEngineerRuntime r, {bool padded = false}) =>
    PublicDemoClientBook.fitFor(
      runtime: r,
      humanity: 60,
      clientId: _client,
      kind: _kind,
      trust: PublicDemoClientTrust.firstDeal,
      padded: padded,
    );

void main() {
  final language = PublicDemoClientBook.languageFor(_client, _kind);

  group('1. 合格・不合格の理由は提案したスキルシートを見る', () {
    test('未経験で盛っていないなら「経験が条件に届いていた」と言わない', () {
      final fit = _fit(_runtime(holds: null));
      expect(fit.holdsLanguage, isFalse);
      expect(fit.conditionLine, contains('未経験'));
      final line = fit.keyFactorLine(passed: true);
      expect(line, isNot(contains('条件に届いていた')));
      expect(line, contains('未経験'));
    });

    test('経験が条件に届いているスキルシートなら、届いていたと言う', () {
      final fit = _fit(_runtime(holds: language, months: 36));
      expect(fit.keyFactorLine(passed: true), contains('条件に届いていた'));
    });

    test('盛って届いたときは、盛ったシートの年数を見る', () {
      final fit = _fit(_runtime(holds: null), padded: true);
      expect(fit.holdsLanguage, isTrue);
      expect(fit.keyFactorLine(passed: true), contains('条件に届いていた'));
    });
  });

  group('2. 「+1年」は元の年数+1年で表示する', () {
    test('経験ありなら元の年数+1年', () {
      final r = _runtime(holds: language, months: 27);
      expect(_fit(r).relevantMonths, 27);
      final padded = _fit(r, padded: true);
      expect(padded.relevantMonths, 39);
      expect(padded.conditionLine, contains('3年3か月'));
    });

    test('未経験なら0年+1年＝1年（IT経験の一部を足さない）', () {
      final padded = _fit(_runtime(holds: null, totalIt: 81), padded: true);
      expect(padded.relevantMonths, 12);
      expect(padded.conditionLine, contains('1年'));
      expect(padded.conditionLine, isNot(contains('2年')));
    });
  });

  group('4. 採用提示の粗利目安は今出せる案件の単価帯から出す', () {
    test('経験の浅い人は、通算経験が長くても届く案件の帯（45〜49万円）', () {
      final band = PublicDemoHiringOfferOutlook.rateBandOf(0);
      expect(band, (450000, 490000));
    });

    test('届く案件が増えるほど帯が広がり、実際の案件の単価を超えない', () {
      final low = PublicDemoHiringOfferOutlook.rateBandOf(12);
      final mid = PublicDemoHiringOfferOutlook.rateBandOf(36);
      final high = PublicDemoHiringOfferOutlook.rateBandOf(48);
      expect(mid.$2, greaterThanOrEqualTo(low.$2));
      expect(high.$2, greaterThanOrEqualTo(mid.$2));
      for (final months in [0, 12, 24, 36, 48, 120]) {
        final band = PublicDemoHiringOfferOutlook.rateBandOf(months);
        for (final kind in PublicDemoHiringOfferOutlook.reachableKinds(
          months,
        )) {
          expect(band.$1, lessThanOrEqualTo(kind.minRate));
          expect(band.$2, greaterThanOrEqualTo(kind.maxRate));
        }
        // 経験が足りない人に70〜85万円の帯は出さない.
        if (months < 48) expect(band.$2, lessThan(700000));
      }
    });

    test('見込みは人件費を引いた粗利として、帯の両端から出る', () {
      final outlook = PublicDemoHiringOfferOutlook.of(
        annual: 4200000,
        requestedAnnual: 4200000,
        requestedMonthlySalary: 300000,
        languageMonths: 0,
      );
      expect(outlook.rateLow, 450000);
      expect(outlook.rateHigh, 490000);
      expect(outlook.grossLow, 450000 - outlook.monthlyLaborCost);
    });
  });

  group('5. 経験年数は1つの値から表示する', () {
    test('盛った履歴書でも、入社した人の経験は実際の経験の1つの値', () {
      var inflated = 0;
      for (var seed = 0; seed < 300; seed++) {
        for (var slot = 1; slot <= 3; slot++) {
          final id =
              'recruitment-5-${PublicDemoRecruitmentMedium.free.name}-$slot';
          final source =
              PublicDemoSeededRecruitmentGenerator.regenerateDomainApplicant(
                runSeed: seed,
                applicantId: id,
              );
          final projected =
              PublicDemoSeededRecruitmentGenerator.regenerateProjectedApplicant(
                runSeed: seed,
                applicantId: id,
              );
          if (source == null || projected == null) continue;
          if (projected.isInexperienced) continue;
          final skill = source.skillFor(source.mainLanguage);
          if (skill.displayedExperienceMonths > skill.actualExperienceMonths) {
            inflated++;
          }
          final runtime = PublicDemoEngineerRuntime.fromApplicant(
            projected,
            sourceApplicant: source,
          );
          final own = runtime.languageSkills[runtime.primaryLanguage]!;
          expect(own.displayedExperienceMonths, own.actualExperienceMonths);
          // 履歴書の1行の年数も、同じ値から出る.
          expect(
            projected.resumeSummary,
            contains('${(skill.actualExperienceMonths / 12).round()}年'),
          );
          // 以前のセーブ（盛った年数で書いた1行）も同じ人とみなす.
          final legacy = projected.resumeSummary.replaceFirst(
            RegExp(r'\d+年'),
            '${(skill.displayedExperienceMonths / 12).round()}年',
          );
          final old = PublicDemoApplicant(
            id: projected.id,
            name: projected.name,
            resumeSummary: legacy,
            interviewScore: projected.interviewScore,
            acceptanceScore: projected.acceptanceScore,
            salesSkillFit: projected.salesSkillFit,
            experienceMonths: projected.experienceMonths,
            requestedMonthlySalary: projected.requestedMonthlySalary,
            nationality: projected.nationality,
            japaneseLevel: projected.japaneseLevel,
            englishLevel: projected.englishLevel,
          );
          expect(
            PublicDemoSeededRecruitmentGenerator.verifiedSourceApplicantFor(
              runSeed: seed,
              applicant: old,
            ),
            isNotNull,
          );
        }
      }
      expect(inflated, greaterThan(0), reason: '盛った履歴書のサンプルがある');
    });
  });

  group('丸めは合計側に合わせる', () {
    test('1人ずつの表示を足すと、合計から引いた社員の内訳に一致する', () {
      for (var trial = 0; trial < 500; trial++) {
        final yen = [
          for (var i = 0; i < 1 + trial % 7; i++)
            345000 + ((trial * 37 + i * 91) % 300) * 1000 + (i * 3500),
        ];
        final targetMan = PublicDemoNumbers.man(
          yen.fold<int>(0, (a, b) => a + b),
        );
        final shown = PublicDemoNumbers.apportionMan(yen, targetMan);
        expect(shown.fold<int>(0, (a, b) => a + b), targetMan);
        for (var i = 0; i < yen.length; i++) {
          expect((shown[i] * 10000 - yen[i]).abs(), lessThan(10000));
        }
      }
    });
  });
}
