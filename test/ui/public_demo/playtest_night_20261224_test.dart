// 定期テストプレイ夜の回（2026-12-24）の高優先度5件の回帰テスト.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_exact_man.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiyori.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_industry_news.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_work_style.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

void main() {
  test('1. 盛って出して取り下げたあと「そのまま出す」と、盛り表示は出ない', () {
    var checked = 0;
    for (var seed = 0; seed < 20; seed++) {
      final start = PublicDemoAggregate.initial(runSeed: seed);
      for (final project in start.projectCandidatesForMonth(4)) {
        if (!PublicDemoClientBook.isBookProjectId(project.id) ||
            start.proposalBlockReason('eng-01', project.id) != null) {
          continue;
        }
        final padded = PublicDemoSalesDecisions.propose(
          start,
          engineerId: 'eng-01',
          projectId: project.id,
          padded: true,
        ).aggregate.withdrawProposal('eng-01');
        final honest = PublicDemoSalesDecisions.propose(
          padded,
          engineerId: 'eng-01',
          projectId: project.id,
        ).aggregate;
        final decision = PublicDemoSalesDecisions.attendDecisionFor(
          honest,
          'eng-01',
        );
        if (decision == null) continue;
        final spec = PublicDemoSalesDecisions.specFor(honest, decision)!;
        expect(spec.hiyoriOpinion, isNot(contains('盛')));
        expect(spec.options.first.chanceReason, isNot(contains('盛')));
        expect(
          honest.rateBreakdownOf(project.id, engineerId: 'eng-01') ?? '',
          isNot(contains('盛り')),
        );
        expect(honest.activePaddedProjectIdOf('eng-01'), isNull);
        checked++;
      }
    }
    expect(checked, greaterThan(0));
  });

  test('2. 査定文の合格件数は案件の数（上位会社面談の通過は数えない）', () {
    var checked = 0;
    for (var seed = 0; seed < 20 && checked < 5; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign.first,
        onMonthStart: (a) {
          for (final member in a.bonusMembers) {
            expect(member.line, isNot(contains('連続')));
            final rate = a.workflow.assignments
                .where((x) => x.engineerId == member.id)
                .firstOrNull
                ?.monthlyRate;
            if (rate != null && member.line.startsWith('今の単価')) {
              final man = RegExp(
                r'今の単価([\d.]+)万円',
              ).firstMatch(member.line)![1]!;
              expect(double.parse(man) * 10000, rate);
              checked++;
            }
          }
        },
      );
    }
    expect(checked, greaterThan(0));
  });

  test('4. 同じ取引先の同じ種類の案件は、単価と勤務形態が月で変わらない'
      '（業界ニュースの分を除く）', () {
    var newsMonths = 0;
    for (var seed = 0; seed < 50; seed++) {
      for (final clientId in PublicDemoClientBook.clientOrder) {
        for (final kind in PublicDemoOfferKind.values) {
          if (kind == PublicDemoOfferKind.directPrime) continue;
          final rates = <int>{};
          final styles = <PublicDemoWorkStyle>{};
          for (var month = 4; month <= 15; month++) {
            rates.add(
              PublicDemoClientBook.rateFor(
                runSeed: seed,
                month: month,
                clientId: clientId,
                kind: kind,
                withNews: false,
              ),
            );
            styles.add(
              PublicDemoWorkStyle.draw(
                runSeed: seed,
                projectId: PublicDemoClientBook.idFor(month, clientId, kind),
              ),
            );
            if (PublicDemoIndustryNews.ratePercentFor(
                  runSeed: seed,
                  month: month,
                  field: PublicDemoClientBook.specialtyFieldFor(clientId),
                ) !=
                0) {
              newsMonths++;
            }
          }
          expect(rates, hasLength(1), reason: '$seed $clientId ${kind.name}');
          expect(styles, hasLength(1), reason: '$seed $clientId ${kind.name}');
        }
      }
    }
    expect(newsMonths, greaterThan(0));
  });

  test('5. ひよりの行は月給の値から作り、人件費の内訳の合計が合う', () {
    var checked = 0;
    for (var seed = 0; seed < 10; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign[2],
        onMonthStart: (a) {
          final month = a.moneyOutlook?.month;
          if (month == null) return;
          final salary = PublicDemoHiyoriRules.salaryIn(
            a.hiyori,
            a.state.month,
          );
          final line = month.laborParts.first;
          expect(line.amount, PublicDemoSalary.laborCostFor(salary));
          expect(
            line.name,
            contains(
              '月給${publicDemoExactManYen(salary).replaceAll('円', '')}+社保',
            ),
          );
          checked++;
        },
      );
    }
    expect(checked, greaterThan(0));
  });
}
