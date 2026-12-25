import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_annual_income.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_offer_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_applicant.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';

PublicDemoApplicant _applicant({int monthly = 300000, int? previous}) =>
    PublicDemoApplicant(
      id: 'a1',
      name: 'テスト',
      resumeSummary: 'Java 3年',
      interviewScore: 70,
      acceptanceScore: 70,
      salesSkillFit: 60,
      experienceMonths: 40,
      requestedMonthlySalary: monthly,
      previousAnnualIncome: previous,
    );

void main() {
  group('年収（賞与込み）の計算', () {
    test('賞与は会社として固定（年2回・各1か月）: 年収420万円＝月給30万円+賞与30万円×2', () {
      expect(PublicDemoAnnualIncome.totalMonths, 14);
      const annual = 4200000;
      final monthly = PublicDemoAnnualIncome.monthlyFor(
        annual: annual,
        requestedAnnual: 3000000,
        requestedMonthlySalary: 250000,
      );
      expect(monthly, 300000);
      expect(
        PublicDemoAnnualIncome.bonusEachFor(annual: annual, monthly: monthly),
        300000,
      );
      expect(
        PublicDemoAnnualIncome.breakdownLine(annual: annual, monthly: monthly),
        '年収420万円＝月給30万円+賞与年2回・各30万円',
      );
    });

    test('提示の候補は希望年収の7割〜13割・10万円刻みで、希望年収ちょうども含む', () {
      final requested = PublicDemoAnnualIncome.requestedAnnualOf(325000);
      final choices = PublicDemoAnnualIncome.choices(requested);
      expect(choices.first, greaterThanOrEqualTo(requested * 70 ~/ 100));
      expect(choices.first, lessThan(requested * 70 ~/ 100 + 100000));
      expect(choices.last, lessThanOrEqualTo(requested * 130 ~/ 100));
      expect(choices, contains(requested));
      expect(choices, orderedEquals([...choices]..sort()));
      for (final v in choices.where((v) => v != requested)) {
        expect(v % 100000, 0);
      }
      // 希望年収の前後を除き、候補の間隔は10万円.
      for (var i = 1; i < choices.length; i++) {
        expect(choices[i] - choices[i - 1], lessThanOrEqualTo(100000));
      }
    });

    test('希望どおりなら、月給は希望月給のまま（賞与の内訳も月給と同額×2）', () {
      final a = _applicant(monthly: 321000);
      final offer = PublicDemoSalaryOfferEvaluator.evaluateAnnual(
        applicant: a,
        annualIncome: a.requestedAnnual,
      );
      expect(offer.offeredMonthlySalary, 321000);
      expect(offer.motivationDelta, 0);
      expect(offer.trustDelta, 0);
      expect(offer.acceptanceScore, a.acceptanceScore);
    });

    test('安く出すほど成功率の点数と入社時の満足度・信頼が下がり、高く出すほど上がる', () {
      final a = _applicant();
      final offers = [
        for (final annual in PublicDemoAnnualIncome.choices(a.requestedAnnual))
          PublicDemoSalaryOfferEvaluator.evaluateAnnual(
            applicant: a,
            annualIncome: annual,
          ),
      ];
      for (var i = 1; i < offers.length; i++) {
        expect(
          offers[i].acceptanceScore,
          greaterThanOrEqualTo(offers[i - 1].acceptanceScore),
        );
        expect(
          offers[i].motivationDelta,
          greaterThanOrEqualTo(offers[i - 1].motivationDelta),
        );
        expect(
          offers[i].trustDelta,
          greaterThanOrEqualTo(offers[i - 1].trustDelta),
        );
        expect(
          offers[i].offeredMonthlySalary,
          greaterThanOrEqualTo(offers[i - 1].offeredMonthlySalary),
        );
      }
      expect(offers.first.motivationDelta, lessThan(-10));
      expect(offers.last.motivationDelta, greaterThan(0));
      expect(offers.first.accepted, isFalse);
    });

    test('粗利の目安は 想定単価帯 − 年収÷12×1.15（月あたりの人件費）', () {
      expect(PublicDemoAnnualIncome.monthlyLaborCostFor(4200000), 402500);
      final outlook = PublicDemoHiringOfferOutlook.of(
        annual: 4200000,
        requestedAnnual: 4200000,
        requestedMonthlySalary: 300000,
        languageMonths: 40,
      );
      // 技術の経験3年3か月: 求める経験が届く案件（2年・3年）の単価帯 45〜55万円.
      expect(outlook.grossLow, 450000 - 402500);
      expect(outlook.grossHigh, 550000 - 402500);
      expect(outlook.rude, isFalse);
    });

    test('希望の8割未満（79%）ではひよりが止める。8割ちょうどは止めない', () {
      PublicDemoHiringOfferOutlook at(int annual) =>
          PublicDemoHiringOfferOutlook.of(
            annual: annual,
            requestedAnnual: 4000000,
            requestedMonthlySalary: 285000,
          );
      expect(at(3160000).rude, isTrue);
      expect(at(3200000).rude, isFalse);
      expect(at(4000000).rude, isFalse);
      expect(at(2800000).retentionLine, contains('退職'));
    });
  });

  group('前職年収とセーブの互換', () {
    test('前職年収は保存され、読み戻せる。値がなければ書かず、希望から自然な値を決める', () {
      final withPrev = _applicant(previous: 3900000);
      expect(withPrev.previousAnnual, 3900000);
      final json = withPrev.toJson();
      expect(json['previousAnnualIncome'], 3900000);
      expect(
        PublicDemoApplicant.fromJson(json).previousAnnual,
        3900000,
      );
      final legacy = _applicant();
      expect(legacy.toJson().containsKey('previousAnnualIncome'), isFalse);
      final loaded = PublicDemoApplicant.fromJson(legacy.toJson());
      expect(loaded.previousAnnualIncome, isNull);
      // 希望は前職の1.03〜1.15倍ほど.
      final ratio = loaded.requestedAnnual / loaded.previousAnnual;
      expect(ratio, inInclusiveRange(1.0, 1.2));
      expect(loaded.previousAnnual, legacy.previousAnnual);
    });

    test('固定の応募者・営業の応募者にも前職年収がある', () {
      for (final a in [...publicDemoMayApplicants, ...publicDemoFreeApplicants]) {
        expect(a.previousAnnualIncome, isNotNull, reason: a.name);
        final ratio = a.requestedAnnual / a.previousAnnual;
        expect(ratio, inInclusiveRange(1.0, 1.25), reason: a.name);
      }
      final sales = PublicDemoSalesApplicant.nth(
        runSeed: 7,
        met: 0,
        month: 6,
      );
      expect(sales.previousAnnualIncome, isNotNull);
      final back = PublicDemoSalesApplicant.fromJson(sales.toJson());
      expect(back.previousAnnual, sales.previousAnnual);
      final old = PublicDemoSalesApplicant(
        id: 'x',
        name: '旧',
        background: '営業',
        appliedMonth: 5,
      );
      expect(old.toJson().containsKey('previousAnnualIncome'), isFalse);
      expect(old.previousAnnual, greaterThan(0));
    });
  });
}
