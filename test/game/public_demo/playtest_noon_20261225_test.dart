// テストプレイ朝の回（2026-12-25）高優先度5件＋ひより給与の再現テスト.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/models/language_skill.dart';
import 'package:smile_enjoy_story/domain/models/programming_language.dart';
import 'package:smile_enjoy_story/domain/models/tech_skill_levels.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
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
        for (final kind in PublicDemoHiringOfferOutlook.reachableKinds(months)) {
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
}
