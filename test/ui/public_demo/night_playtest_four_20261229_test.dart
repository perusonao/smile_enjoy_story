// 夜テストプレイ指摘の4件（2026-12-29）:
// 1. 面談の理由は、合否を決めた進行と同じ向き。
// 2. 経営結果・月次の内訳に出金の行がすべて出て、合計が一致する。
// 3. ニュース帯に件数。
// 4. 接待の効果は数字で（+0は出さない）、担当の会社名を出す。
//
// シード数は SES_SEEDS で増やせる（1000シードの検証:
// SES_SEEDS=1000 flutter test このファイル）.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/models/programming_language.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_monthly_cash_flow.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_news_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_cash_flow_card.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

void main() {
  final seeds = int.tryParse(Platform.environment['SES_SEEDS'] ?? '') ?? 6;

  test('1. 面談の理由は、どの進行でも合否と同じ向き', () {
    var passed = 0, failed = 0;
    for (final clientId in [
      'client-bright-solutions',
      'client-axis-soft',
      'client-nova-infra',
      'client-future-web',
    ]) {
      for (var seed = 0; seed < 60; seed++) {
        for (final partner in [true, false]) {
          for (final attended in [true, false]) {
            final plan = PublicDemoInterviewPlan.build(
              runSeed: seed,
              month: 4,
              engineerId: 'eng-01',
              engineerName: '佐藤 健',
              projectId: PublicDemoClientBook.idFor(
                4,
                clientId,
                PublicDemoOfferKind.values[seed %
                    PublicDemoOfferKind.values.length],
              ),
              fit: PublicDemoOfferFit(
                language: ProgrammingLanguage.java,
                relevantMonths: 36,
                holdsLanguage: true,
                requiredYears: 3,
                chance: 20 + seed % 70,
              ),
              traits: const PublicDemoEmployeeTraits(bands: {}),
              partner: partner,
              attended: attended,
              probed: partner && seed % 11 == 0,
            );
            for (final move in PublicDemoInterviewMove.values) {
              final run = plan.play([move, move, move]);
              expect(run.reasonFactors, isNotEmpty);
              for (final f in run.reasonFactors) {
                expect(f.good, run.passed, reason: f.text);
              }
              // 選び方が理由の見送りは、本当に選び方で変わる.
              if (run.playFailureReason != null) {
                expect(run.passed, isFalse);
              }
              run.passed! ? passed++ : failed++;
            }
          }
        }
      }
    }
    expect(passed, greaterThan(0));
    expect(failed, greaterThan(0));
  });

  test('1. 通しプレイの実際の面談でも、理由は記録される合否と同じ向き', () {
    var checked = 0;
    for (var seed = 0; seed < seeds; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onStep: (a) {
          for (final e in a.workflow.engineers) {
            final partner = e.stage == PublicDemoSalesStage.introduced;
            if (!partner &&
                e.stage != PublicDemoSalesStage.partnerInterviewPassed) {
              continue;
            }
            final run = a.bookInterviewRunFor(e.id, partner: partner);
            if (run == null) continue;
            for (final f in run.reasonFactors) {
              expect(f.good, run.passed, reason: 'seed $seed ${f.text}');
            }
            final type = partner
                ? PublicDemoInterviewType.partner
                : PublicDemoInterviewType.client;
            final after = a.recordEngineerInterviewResult(
              engineerId: e.id,
              type: type,
            );
            if (identical(after, a)) continue;
            final stage = after.workflow.engineers
                .firstWhere((x) => x.id == e.id)
                .stage;
            expect(
              stage,
              partner
                  ? (run.passed!
                        ? PublicDemoSalesStage.partnerInterviewPassed
                        : PublicDemoSalesStage.partnerInterviewFailed)
                  : (run.passed!
                        ? PublicDemoSalesStage.clientInterviewPassed
                        : PublicDemoSalesStage.clientInterviewFailed),
              reason: 'seed $seed',
            );
            checked++;
          }
        },
      );
    }
    expect(checked, greaterThan(0));
  });

  test('2. 締めた月の内訳: 出金の行の合計が出金と一致する（認証費を含む）', () {
    var certMonths = 0, months = 0;
    for (var seed = 0; seed < seeds; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard.withPrivacy(
          PublicDemoPrivacyStyle.early,
        ),
        onMonthStart: (a) {
          final money = a.latestMoneyResult?.actual;
          if (money == null) return;
          months++;
          final rows = [
            money.labor,
            money.rent,
            for (final item in money.otherItems)
              if (item.kind != PublicDemoMoneyItemKind.foundingLoan &&
                  item.kind != PublicDemoMoneyItemKind.extraLoan)
                item.amount,
          ];
          expect(rows.fold<int>(0, (x, y) => x + y), money.paidOut);
          // 記録にない支出が「借入れ」に隠れていない.
          expect(money.borrowed, greaterThanOrEqualTo(0));
          expect(
            money.openingCash + money.received + money.borrowed - money.paidOut,
            money.closingCash,
          );
          if (money.amountOf(PublicDemoMoneyItemKind.certification) > 0) {
            certMonths++;
          }
        },
      );
    }
    expect(months, greaterThan(0));
    expect(certMonths, greaterThan(0));
  });

  testWidgets('2. 月次の内訳カード: Pマーク費も行になり、返済を含めて合計が合う', (tester) async {
    const flow = PublicDemoMonthlyCashFlow(
      month: 6,
      openingCash: 4000000,
      cashReceived: 500000,
      salaryPaid: 1250000,
      fixedCostsPaid: 50000,
      bonusPaid: 0,
      trainingCost: 30000,
      recruitmentCost: 0,
      loanRepaid: 100000,
      closingCash: 3070000,
      revenue: 500000,
      receivables: 500000,
    );
    final money = PublicDemoMoneyMonth.fromFlow(
      flow,
      eventCash: 0,
      certificationCost: 500000,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PublicDemoMonthlyCashFlowCard(flow: flow, money: money),
          ),
        ),
      ),
    );
    await tester.tap(find.text('支出の内訳を見る'));
    await tester.pumpAndSettle();
    expect(find.text('Pマーク・ISMS'), findsOneWidget);
    expect(find.text('-¥500,000'), findsOneWidget);
    expect(find.text('-¥750,000'), findsOneWidget); // 給与
    expect(find.text('融資返済'), findsOneWidget);
    // 750,000 + 50,000 + 30,000 + 500,000 + 100,000
    expect(money.paidOut, 1430000);
    expect(find.text('-¥1,430,000'), findsOneWidget);
  });

  testWidgets('3. ニュース帯に件数が出る', (tester) async {
    final runs = <PublicDemoAggregate>[];
    PublicDemoStrategyBot.run(
      1,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (a.newsThisMonth != null) runs.add(a);
      },
    );
    for (final a in runs) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PublicDemoNewsStrip(aggregate: a, onOpen: () {}),
          ),
        ),
      );
      expect(
        tester
            .widget<Text>(find.byKey(const Key('public-demo-news-strip-count')))
            .data,
        '全${a.activeNews.length}件',
      );
    }
    expect(runs, isNotEmpty);
  });

  test('4. 接待の効果は増える分だけを数字で書き、会社名を出す', () {
    var checked = 0, hidden = 0;
    for (var seed = 0; seed < seeds + 2; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          final id = a.entertainCandidate;
          if (id == null || a.entertainBlockReason(id) != null) return;
          final effect = a.entertainEffectOf(id);
          final line = a.entertainEffectLine(id);
          expect(line, isNot(contains('+0')));
          expect(line, contains('担当者との関係+${effect.relation}'));
          expect(line.contains('面談の合格見込み'), effect.proposal > 0);
          expect(line.contains('単価交渉'), effect.negotiation > 0);
          if (effect.proposal == 0) hidden++;
          final done = a.entertainContact(id);
          expect(
            done.contactRelationOf(id) - a.contactRelationOf(id),
            effect.relation,
          );
          expect(a.contactCompanyNameOf(id), isNot(id));
          expect(
            done.management.events.last.text,
            allOf(contains(a.contactCompanyNameOf(id)), contains(line)),
          );
          checked++;
        },
      );
    }
    expect(checked, greaterThan(0));
    expect(hidden, greaterThan(0));
  });
}
