import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment_pricing.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_position.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_project_generator.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_settlement.dart';

void main() {
  const standard = SettlementRange(140, 180);

  group('SettlementRange.settle の境界', () {
    const price = 600000;

    test('下限ちょうどは単価どおり', () {
      expect(standard.settle(price, 140), price);
    });

    test('上限ちょうどは単価どおり', () {
      expect(standard.settle(price, 180), price);
    });

    test('幅の中は単価どおり', () {
      expect(standard.settle(price, 160), price);
    });

    test('下限より1時間少ない: 単価÷下限を控除（円未満切り捨て）', () {
      // 600,000 ÷ 140 = 4,285.7 → 4,285円
      expect(standard.settle(price, 139), price - 4285);
    });

    test('上限より1時間多い: 単価÷上限を追加（円未満切り捨て）', () {
      // 600,000 ÷ 180 = 3,333.3 → 3,333円
      expect(standard.settle(price, 181), price + 3333);
    });

    test('下限より大きく少ない・上限より大きく多い', () {
      // 時間単価を先に丸めず、合計を切り捨てる: 600,000×20÷140 = 85,714.
      expect(standard.settle(price, 120), price - 85714);
      // 600,000×20÷180 = 66,666.
      expect(standard.settle(price, 200), price + 66666);
    });
  });

  group('精算幅で判断が逆転する', () {
    test('繁忙月(190h): 安くて上限の低い案件が、高くて上限の高い案件を上回る', () {
      const cheap = SettlementRange(140, 160);
      const expensive = SettlementRange(140, 180);
      // 60万: 600,000 + 600,000×30÷160 = 712,500
      // 65万: 650,000 + 650,000×10÷180 = 686,111
      expect(cheap.settle(600000, 190), 712500);
      expect(expensive.settle(650000, 190), 686111);
      expect(
        cheap.settle(600000, 190),
        greaterThan(expensive.settle(650000, 190)),
      );
      // 幅の中の月は、単価の高いほうが上.
      expect(cheap.settle(600000, 160), lessThan(expensive.settle(650000, 160)));
    });

    test('閑散月(144h): 下限の高い高単価案件が、安い案件を下回る', () {
      const narrow = SettlementRange(160, 200);
      // 65万: 650,000 − 650,000×16÷160 = 585,000
      expect(narrow.settle(650000, 144), 585000);
      expect(standard.settle(600000, 144), 600000);
      expect(narrow.settle(650000, 144), lessThan(standard.settle(600000, 144)));
    });
  });

  group('精算幅の分布（140〜180hが多数）', () {
    test('割合の合計は100で、140〜180hは74%', () {
      var total = 0;
      for (final (_, percent) in PublicDemoSettlement.distribution) {
        total += percent;
      }
      expect(total, 100);
      expect(PublicDemoSettlement.distribution.first, (standard, 74));
    });

    test('1000シードの案件で、140〜180hが約74%', () {
      final counts = <SettlementRange, int>{};
      var total = 0;
      for (var seed = 0; seed < 1000; seed++) {
        for (final month in [4, 10]) {
          for (final candidate in PublicDemoSeededProjectGenerator.forMonth(
            runSeed: seed,
            month: month,
          )) {
            final range = candidate.project.settlementRange;
            counts[range] = (counts[range] ?? 0) + 1;
            total++;
          }
        }
      }
      final share = counts[standard]! / total;
      // ignore: avoid_print
      print(
        'settlement ranges over $total offers: '
        '${counts.map((k, v) => MapEntry(k.label, (v * 1000 / total).round() / 10))}',
      );
      expect(share, inInclusiveRange(0.71, 0.77));
      expect(counts.keys.toSet(), {
        for (final (range, _) in PublicDemoSettlement.distribution) range,
      });
    });

    test('帳簿の案件は、月が変わっても精算幅が同じ', () {
      final clientId = PublicDemoClientBook.clientOrder.first;
      final kind = PublicDemoOfferKind.values.first;
      for (var seed = 0; seed < 50; seed++) {
        final ranges = {
          for (final month in [4, 5, 9, 14])
            PublicDemoSeededProjectGenerator.bookOffer(
              runSeed: seed,
              month: month,
              clientId: clientId,
              kind: kind,
            ).project.settlementRange,
        };
        expect(ranges, hasLength(1));
      }
    });
  });

  group('稼働時間', () {
    test('同じ入力なら同じ値で、暦の月の標準時間の近くに出る', () {
      for (var seed = 0; seed < 100; seed++) {
        for (var month = 4; month <= 27; month++) {
          final hours = PublicDemoSettlement.hoursFor(
            runSeed: seed,
            month: month,
            engineerId: 'eng-01',
            caseId: 'project-4-1',
          );
          expect(
            PublicDemoSettlement.hoursFor(
              runSeed: seed,
              month: month,
              engineerId: 'eng-01',
              caseId: 'project-4-1',
            ),
            hours,
          );
          final calendar = (month - 1) % 12 + 1;
          final base =
              PublicDemoSettlement.baseHoursByCalendarMonth[calendar]!;
          expect(hours - base, inInclusiveRange(-8, 24));
        }
      }
    });
  });

  group('月の締めの請求', () {
    PublicDemoAssignment assignment(int rate) => const PublicDemoAssignment(
      engineerId: 'eng-01',
      engineerName: '佐藤 健',
      projectName: '販売管理システム開発',
      deliveryPressure: 45,
      budgetHealth: 75,
      humanity: 70,
    ).withPricing(PublicDemoPosition.se, rate);

    test('assignedBillings は単価と精算後の請求額を分けて持つ', () {
      var sawAdjustment = false;
      for (var seed = 0; seed < 60; seed++) {
        for (var month = 4; month <= 15; month++) {
          final a = assignment(650000);
          final settled = PublicDemoAssignmentPricing.settlementFor(
            runSeed: seed,
            month: month,
            assignment: a,
          )!;
          expect(settled.amount, settled.range.settle(650000, settled.hours));
          if (settled.adjustment != 0) sawAdjustment = true;
        }
      }
      expect(sawAdjustment, isTrue);
    });

    test('単価のない契約は精算しない', () {
      expect(
        PublicDemoAssignmentPricing.settlementFor(
          runSeed: 1,
          month: 4,
          assignment: const PublicDemoAssignment(
            engineerId: 'eng-01',
            engineerName: '佐藤 健',
            projectName: 'x',
            deliveryPressure: 45,
            budgetHealth: 75,
            humanity: 70,
          ),
        ),
        isNull,
      );
    });

    test('締めの売掛金は、精算後の請求額の合計になる', () {
      // 精算が出る締めが見つかるまでシードを探す.
      var checkedAdjusted = false;
      for (var seed = 0; seed < 300 && !checkedAdjusted; seed++) {
        var game = PublicDemoAggregate.initial(runSeed: seed);
        final project = game.projectCandidatesForMonth(4).first;
        game = game
            .proposeOfferCandidate(engineerId: 'eng-01', projectId: project.id)
            .evaluatePartnerInterviewForCandidate(
              engineerId: 'eng-01',
              projectId: project.id,
            )
            .evaluateClientInterviewForCandidate(
              engineerId: 'eng-01',
              projectId: project.id,
            )
            .recordOfferCandidateOrder(
              engineerId: 'eng-01',
              projectId: project.id,
            );
        game = game.closeApril(monthlyExpenses: 0);
        if (game.state.month != 5 || game.state.engineersAssigned == 0) {
          continue;
        }
        final billings = PublicDemoAssignmentPricing.assignedBillings(
          state: game.state,
          workflow: game.workflow,
        );
        final expected = billings.fold(0, (sum, b) => sum + b.amount);
        final closed = game.closeMay(week: 1, monthlyExpenses: 0);
        expect(closed.state.month, 6);
        expect(closed.state.pendingRevenue, expected);
        checkedAdjusted = billings.any((b) => b.amount != b.rate);
      }
      expect(checkedAdjusted, isTrue);
    });
  });

  group('Project.settlementRange の JSON', () {
    test('往復し、欄がない古いJSONは140〜180h', () {
      final project = PublicDemoSeededProjectGenerator.forMonth(
        runSeed: 3,
        month: 4,
      ).first.project;
      expect(
        Project.fromJson(project.toJson()).settlementRange,
        project.settlementRange,
      );
      final legacy = project.toJson()..remove('settlementRange');
      expect(Project.fromJson(legacy).settlementRange, SettlementRange.standard);
    });
  });
}
