// オフィス4段階（Owner決定 2026-12-16）: 段階・家賃・移転・人数の上限・
// グレード効果・年度末の敷金.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_office.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_season.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  group('段階の表（Owner決定）', () {
    test('人数・家賃・移転費用', () {
      const one = PublicDemoOfficeStage.oneRoom;
      const two = PublicDemoOfficeStage.smallOffice;
      const three = PublicDemoOfficeStage.stationOffice;
      const four = PublicDemoOfficeStage.buildingFloor;
      expect(
        [one.capacity, two.capacity, three.capacity, four.capacity],
        [5, 8, 12, 20],
      );
      expect(
        [one.monthlyRent, two.monthlyRent, three.monthlyRent, four.monthlyRent],
        [80000, 180000, 320000, 550000],
      );
      expect(two.moveCost, 640000);
      expect(three.moveCost, 1110000);
      expect(four.moveCost, 1900000);
      expect(
        [two.deposit, three.deposit, four.deposit],
        [360000, 640000, 1100000],
      );
    });

    test('家賃は従来の固定費の置き換え（ワンルーム8万円、二重に数えない）', () {
      expect(PublicDemoSalary.otherMonthlyFixedCost, one.monthlyRent);
    });
  });

  group('始まり', () {
    final start = PublicDemoAggregate.initial(runSeed: 7);

    test('ワンルーム・創業2人＋総務で3人', () {
      expect(start.officeStage, PublicDemoOfficeStage.oneRoom);
      expect(start.officeHeadcount, 3);
      expect(start.officeIsFull, isFalse);
    });

    test('4月の締めの家賃は8万円で、給与の行には入らない', () {
      final closed = start.closeMonthAsPlayed();
      final flow = closed.state.latestMonthlyCashFlow!;
      expect(flow.fixedCostsPaid, 80000);
      expect(closed.latestMoneyResult!.actual.rent, 80000);
    });
  });

  group('移転', () {
    final start = PublicDemoAggregate.initial(runSeed: 7);

    test('行動を1回使い、記録とできごとが残る', () {
      final moved = start.moveOffice(PublicDemoOfficeStage.smallOffice);
      expect(moved.state.salesRemaining, start.state.salesRemaining - 1);
      expect(moved.officeStage, PublicDemoOfficeStage.smallOffice);
      expect(moved.management.officeMoves, {'4': 2});
      expect(
        moved.management.events.last.kind,
        PublicDemoManagementEventKind.officeMove,
      );
    });

    test('同じ月に2回は移れない・狭い所には移れない', () {
      final moved = start.moveOffice(PublicDemoOfficeStage.smallOffice);
      expect(
        identical(moved.moveOffice(PublicDemoOfficeStage.stationOffice), moved),
        isTrue,
      );
      expect(
        identical(start.moveOffice(PublicDemoOfficeStage.oneRoom), start),
        isTrue,
      );
    });

    test('移転した月の締め: 新しい家賃と移転費用（見込みと実績が同じ）', () {
      final moved = start.moveOffice(PublicDemoOfficeStage.smallOffice);
      final outlook = moved.moneyOutlook!;
      final closed = moved.closeMonthAsPlayed();
      final actual = closed.latestMoneyResult!.actual;
      expect(actual.rent, 180000);
      expect(actual.amountOf(PublicDemoMoneyItemKind.office), 640000);
      expect(outlook.month.rent, actual.rent);
      expect(
        outlook.month.amountOf(PublicDemoMoneyItemKind.office),
        actual.amountOf(PublicDemoMoneyItemKind.office),
      );
      // 移転しなかった場合との差は、家賃の差＋移転費用だけ.
      final stayed = start.closeMonthAsPlayed();
      expect(stayed.state.cash - closed.state.cash, (180000 - 80000) + 640000);
      // 人件費の行は変わらない.
      expect(actual.labor, stayed.latestMoneyResult!.actual.labor);
    });

    test('次の月からも新しい家賃（移転費用は1回だけ）', () {
      final closed = start
          .moveOffice(PublicDemoOfficeStage.smallOffice)
          .closeMonthAsPlayed();
      expect(PublicDemoOffice.rentFor(closed.management, 5), 180000);
      expect(PublicDemoOffice.moveCashFor(closed.management, 5), 0);
      expect(closed.officeExpenseAdjustmentFor(5), 180000 - 80000);
    });

    test('2回目の移転では前の敷金が戻る', () {
      const management = PublicDemoManagementState(
        officeMoves: {'4': 2, '8': 3},
      );
      expect(PublicDemoOffice.moveCashFor(management, 8), 1110000 - 360000);
      expect(PublicDemoOffice.stageIn(management, 7).level, 2);
      expect(PublicDemoOffice.stageIn(management, 8).level, 3);
    });

    test('現金が足りなければ移れない', () {
      final poor = PublicDemoAggregate.initial(runSeed: 7);
      final broke = poor.moveOffice(PublicDemoOfficeStage.buildingFloor);
      // 最初の現金で足りるかどうかで答えが変わる: 足りないなら理由が出る.
      if (poor.state.cash < PublicDemoOfficeStage.buildingFloor.moveCost) {
        expect(identical(broke, poor), isTrue);
        expect(
          poor.officeMoveBlockers(PublicDemoOfficeStage.buildingFloor),
          contains(startsWith('現金が足りません')),
        );
      } else {
        expect(broke.officeStage, PublicDemoOfficeStage.buildingFloor);
      }
    });

    test('営業担当も人数に数える', () {
      final start = PublicDemoAggregate.initial(runSeed: 7);
      expect(
        PublicDemoOffice.headcount(
          workflow: start.workflow,
          management: start.management.copyWith(salesRepHiredMonth: 4),
        ),
        4,
      );
    });

    test('セーブして戻しても移転は残る', () {
      const codec = PublicDemoSaveCodec();
      final moved = start.moveOffice(PublicDemoOfficeStage.smallOffice);
      final raw = codec.encode(moved);
      final restored = codec.decode(raw);
      expect(restored, isNotNull);
      expect(restored!.management.officeMoves, {'4': 2});
      expect(codec.encode(restored), raw);
    });

    test('移転していないセーブは書き出しが変わらない', () {
      expect(start.management.toJson().containsKey('officeMoves'), isFalse);
    });
  });

  group('グレード効果', () {
    test('応募が増える（同じ乱数でも人数が減らない）', () {
      for (var seed = 1; seed <= 200; seed++) {
        final base = PublicDemoRecruitmentSeason.seededApplicantCountFor(
          runSeed: seed,
          medium: PublicDemoRecruitmentMedium.engineer,
          month: 9,
        );
        final bigger = PublicDemoRecruitmentSeason.seededApplicantCountFor(
          runSeed: seed,
          medium: PublicDemoRecruitmentMedium.engineer,
          month: 9,
          rollBonus: PublicDemoOfficeStage.stationOffice.applicantRollBonus,
        );
        expect(bigger, greaterThanOrEqualTo(base));
      }
      expect(PublicDemoOfficeStage.oneRoom.applicantRollBonus, 0);
    });

    test('満足度の下限が上がる', () {
      final start = PublicDemoAggregate.initial(runSeed: 7);
      final low = start.state.withManagement(
        start.management.copyWith(
          satisfactionDeltas: {'eng-01': -200},
          officeMoves: {'4': 3},
        ),
      );
      final satisfaction = PublicDemoSatisfaction.byEngineerId(
        state: low,
        workflow: start.workflow,
      );
      expect(
        satisfaction['eng-01'],
        PublicDemoOfficeStage.stationOffice.satisfactionFloor,
      );
      expect(PublicDemoOfficeStage.oneRoom.satisfactionFloor, 0);
    });

    test('上位帯の案件だけ通りやすくなる', () {
      expect(PublicDemoOfferKind.trustedPremium.isUpperBand, isTrue);
      expect(PublicDemoOfferKind.firstEasy.isUpperBand, isFalse);
      expect(PublicDemoOfficeStage.oneRoom.upperBandChanceBonus, 0);
      expect(
        PublicDemoOfficeStage.buildingFloor.upperBandChanceBonus,
        greaterThan(PublicDemoOfficeStage.smallOffice.upperBandChanceBonus),
      );
    });
  });

  group('人数の上限', () {
    test('戦略ボットの1年で、人数が上限を超える月はない（必要なら移転する）', () {
      var moves = 0;
      for (final policy in const [
        PublicDemoStrategyPolicy.standard,
        PublicDemoStrategyPolicy.growth,
        PublicDemoStrategyPolicy.growthWithLoan,
      ]) {
        for (var seed = 1; seed <= 20; seed++) {
          final result = PublicDemoStrategyBot.run(
            seed,
            policy,
            onStep: (aggregate) {
              expect(
                aggregate.officeHeadcount,
                lessThanOrEqualTo(aggregate.officeStage.capacity),
                reason:
                    '${policy.name} seed $seed month ${aggregate.state.month}',
              );
            },
          );
          moves += result.finalAggregate.management.officeMoves.length;
        }
      }
      expect(moves, greaterThan(0));
    });
  });

  group('年度末評価', () {
    test('敷金は移転の締めが済んでから資産に数える', () {
      final start = PublicDemoAggregate.initial(runSeed: 7);
      final moved = start.moveOffice(PublicDemoOfficeStage.smallOffice);
      final before = PublicDemoEnterpriseValue.evaluate(
        state: moved.state,
        workflow: moved.workflow,
      );
      expect(before.officeDeposit, 0);
      final closed = moved.closeMonthAsPlayed();
      final after = PublicDemoEnterpriseValue.evaluate(
        state: closed.state,
        workflow: closed.workflow,
      );
      expect(after.officeDeposit, 360000);
      expect(
        after.netCash,
        PublicDemoEnterpriseValue.roundToMan(closed.state.cash) +
            PublicDemoEnterpriseValue.roundToMan(closed.state.pendingRevenue) -
            PublicDemoEnterpriseValue.roundToMan(
              closed.state.foundingLoanBalance,
            ) +
            360000,
      );
    });
  });
}

const one = PublicDemoOfficeStage.oneRoom;
