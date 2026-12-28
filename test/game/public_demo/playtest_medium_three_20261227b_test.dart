// テストプレイ中優先度3件（2026-12-27 第2弾）: 1万円ずれ・粗利の賞与・
// 案件の言語が未経験なのに見込み「高」.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_engineer_runtime.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_offer_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_numbers.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_partner_staff.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_skill_sheet_padding.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// PHPを使う取引先と種類.
const _phpClient = 'client-bright-solutions';

PublicDemoOfferKind get _phpKind => PublicDemoOfferKind.values.firstWhere(
  (kind) =>
      kind != PublicDemoOfferKind.directPrime &&
      PublicDemoClientBook.languageFor(_phpClient, kind) ==
          ProgrammingLanguage.php,
);

/// IT経験 [totalMonths] か月、言語経験は [language] の [languageMonths] だけ.
PublicDemoEngineerRuntime _engineer({
  required ProgrammingLanguage language,
  required int languageMonths,
  int totalMonths = 180,
}) => publicDemoInitialEngineerRuntimes.first.copyWith(
  primaryLanguage: language,
  totalItExperienceMonths: totalMonths,
  languageSkills: {
    language: LanguageSkill(
      language: language,
      displayedExperienceMonths: languageMonths,
      actualExperienceMonths: languageMonths,
      actualSkill: 70,
    ),
  },
);

/// 加点をすべて積んだ（信頼度100・営業・認証・ニュース・担当者）見込み.
PublicDemoOfferFit _bestCaseFit(
  PublicDemoEngineerRuntime runtime, {
  bool padded = false,
}) => PublicDemoClientBook.fitFor(
  runtime: runtime,
  humanity: 100,
  clientId: _phpClient,
  kind: _phpKind,
  trust: PublicDemoClientTrust.familiar,
  trustPoints: 100,
  salesRepBonus: 10,
  officeUpperBandBonus: 10,
  certTrustBonus: 6,
  certUpperBandBonus: 10,
  newsChanceBonus: 5,
  contactBonus: 10,
  padded: padded,
);

void main() {
  group('案件の言語が未経験の人は、見込み「高」にしない', () {
    test('PHP未経験: IT経験が長く加点を積んでも「中」まで', () {
      final fit = _bestCaseFit(
        _engineer(language: ProgrammingLanguage.java, languageMonths: 180),
      );
      expect(fit.language, ProgrammingLanguage.php);
      expect(fit.holdsLanguage, isFalse);
      expect(fit.hasLanguageExperience, isFalse);
      expect(fit.outlook, PublicDemoOfferOutlook.medium);
      expect(fit.chance, PublicDemoOfferFit.noExperienceChanceCap);
      expect(fit.partnerChance, lessThan(70));
      expect(fit.clientChance, lessThan(70));
    });

    test('PHP未経験: 盛っても実務未経験のままなので「高」にしない', () {
      final fit = _bestCaseFit(
        _engineer(language: ProgrammingLanguage.java, languageMonths: 180),
        padded: true,
      );
      expect(fit.holdsLanguage, isTrue);
      expect(fit.relevantMonths, PublicDemoSkillSheetPadding.paddedMonths);
      expect(fit.outlook, isNot(PublicDemoOfferOutlook.high));
    });

    test('PHP経験者は、これまでどおり「高」になる', () {
      final fit = _bestCaseFit(
        _engineer(language: ProgrammingLanguage.php, languageMonths: 120),
      );
      expect(fit.hasLanguageExperience, isTrue);
      expect(fit.outlook, PublicDemoOfferOutlook.high);
      expect(fit.chance, greaterThanOrEqualTo(70));
    });

    test('1回の面談の合格率が70%以上でも、未経験の札は「中」', () {
      final none = _bestCaseFit(
        _engineer(language: ProgrammingLanguage.java, languageMonths: 180),
      );
      final held = _bestCaseFit(
        _engineer(language: ProgrammingLanguage.php, languageMonths: 120),
      );
      expect(
        PublicDemoSalesDecisions.ratingFor(none, 85),
        PublicDemoChance.medium,
      );
      expect(
        PublicDemoSalesDecisions.ratingFor(none, 20),
        PublicDemoChance.low,
      );
      expect(
        PublicDemoSalesDecisions.ratingFor(held, 85),
        PublicDemoChance.high,
      );
    });

    test('BP人材も、言語が違えば「高」にしない', () {
      int chance(ProgrammingLanguage language) =>
          PublicDemoPartnerStaff.chanceFor(
            candidate: PublicDemoPartnerCandidate(
              id: 'bp',
              name: '試験',
              companyName: '試験会社',
              language: language,
              experienceYears: 20,
              sharePercent: 85,
            ),
            clientId: _phpClient,
            kind: _phpKind,
            trust: PublicDemoClientTrust.familiar,
            salesRepBonus: 20,
            newsChanceBonus: 20,
          );
      expect(chance(ProgrammingLanguage.java), lessThan(70));
      expect(chance(ProgrammingLanguage.php), greaterThanOrEqualTo(70));
    });

    test(
      '1000シード相当の盤面でも、未経験の人の見込み「高」は出ない',
      () {
        var unexperienced = 0;
        var experiencedHigh = 0;
        for (var seed = 0; seed < 1000; seed++) {
          PublicDemoStrategyBot.run(
            seed,
            PublicDemoStrategyPolicy.growth,
            onMonthStart: (a) {
              for (final engineer in a.workflow.engineers) {
                for (final c in a.projectCandidatesForMonth(a.state.month)) {
                  for (final padded in [false, true]) {
                    final fit = a.offerFitFor(
                      engineer.id,
                      c.id,
                      padded: padded,
                    );
                    if (fit == null) continue;
                    if (!fit.hasLanguageExperience) {
                      unexperienced++;
                      expect(
                        fit.outlook,
                        isNot(PublicDemoOfferOutlook.high),
                        reason: 'seed $seed ${engineer.id} ${c.id}',
                      );
                    } else if (fit.outlook == PublicDemoOfferOutlook.high) {
                      experiencedHigh++;
                    }
                  }
                }
              }
            },
          );
        }
        expect(unexperienced, greaterThan(0));
        expect(experiencedHigh, greaterThan(0));
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );
  });

  group('1万円ずれ', () {
    test('差は、画面の2つの金額（万円）の引き算と一致する', () {
      // 36.5万→35.4万: 円のまま丸めると −1万、画面は 37−35 で −2万.
      expect(PublicDemoNumbers.diffYen(354000, 365000), -20000);
      expect(PublicDemoNumbers.sumYen([34500, 34500]), 60000);
    });

    test(
      '月末の経営結果と内訳: 差・合計・端数が、表示の足し引きと合う',
      () {
        var checked = 0;
        var residuals = 0;
        for (var seed = 0; seed < 1000; seed++) {
          PublicDemoStrategyBot.run(
            seed,
            seed.isEven
                ? PublicDemoStrategyPolicy.balanced
                : PublicDemoStrategyPolicy.growth,
            onMonthStart: (a) {
              final outlook = a.moneyOutlook;
              if (outlook == null) return;
              int man(int yen) => PublicDemoNumbers.man(yen);
              expect(
                man(outlook.changeFromNow),
                man(outlook.closingCash) - man(outlook.cashNow),
              );
              expect(
                man(outlook.shownOtherAtClose),
                outlook.otherAtClose.fold<int>(0, (s, i) => s + man(i.amount)),
              );
              expect(
                man(outlook.incomeThisMonth) -
                    man(outlook.labor) -
                    man(outlook.rent) -
                    man(outlook.shownOtherAtClose) +
                    outlook.roundingResidualMan,
                man(outlook.closingCash) - man(outlook.cashNow),
              );
              final m = outlook.month;
              expect(
                man(m.received) +
                    man(m.borrowed) -
                    man(m.shownPaidOut) +
                    m.roundingResidualMan,
                man(m.closingCash) - man(m.openingCash),
              );
              // 端数は丸めの分だけ.
              expect(outlook.roundingResidualMan.abs(), lessThanOrEqualTo(3));
              expect(m.roundingResidualMan.abs(), lessThanOrEqualTo(3));
              if (outlook.roundingResidualMan != 0) residuals++;
              checked++;
            },
          );
        }
        expect(checked, greaterThan(1000));
        // 端数が出る盤面が実際にある（表示に出す意味がある）.
        expect(residuals, greaterThan(0));
      },
      timeout: const Timeout(Duration(minutes: 5)),
    );

    test('ずれた理由の金額は、表の差と同じ値', () {
      const plan = PublicDemoMoneyPlan(
        month: 5,
        openingCash: 3000000,
        received: 0,
        labor: 354000,
        rent: 0,
        other: 0,
        closingCash: 2646000,
      );
      const actual = PublicDemoMoneyMonth(
        month: 5,
        openingCash: 3000000,
        received: 0,
        receivedShares: [],
        labor: 365000,
        salesRepLabor: 0,
        departureLabor: 0,
        rent: 0,
        otherItems: [],
        billed: 0,
        billedShares: [],
        closingCash: 2635000,
      );
      const result = PublicDemoMoneyResult(plan: plan, actual: actual);
      expect(result.reasonLine, contains('人件費が2万円増えた'));
    });

    test('採用画面の粗利の目安は、表示の単価−人件費（万円）と一致する', () {
      for (var annual = 3000000; annual <= 8000000; annual += 10000) {
        final outlook = PublicDemoHiringOfferOutlook.of(
          annual: annual,
          requestedAnnual: annual,
          requestedMonthlySalary: annual ~/ 14,
          rateRange: (600000, 750000),
        );
        expect(
          PublicDemoNumbers.man(outlook.grossLow!),
          60 - PublicDemoNumbers.man(outlook.monthlyLaborCost),
          reason: '$annual',
        );
        expect(
          PublicDemoNumbers.man(outlook.grossHigh!),
          75 - PublicDemoNumbers.man(outlook.monthlyLaborCost),
        );
      }
    });
  });
}
