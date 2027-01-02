// 賞与の見込み: 見通しに入るすべての賞与を数え、支払う月の月給で見積もる.
// 次の1回だけを入れていたので、年度末までの見通し（会計の折れ線・創業融資の
// 助言）から冬の賞与（12月末）が抜け、足りない年を「足りる」と出していた.
// 月給は今月の額で見ていたので、来月からの昇給も入らなかった.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_talks.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_loan_advice.dart';

import 'test_support/public_demo_strategy_bot.dart';

List<PublicDemoAggregate> _mayBoards() {
  final boards = [PublicDemoAggregate.start(runSeed: 1).closeMonthAsPlayed()];
  for (final policy in [
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
    ...PublicDemoStrategyPolicy.all,
    ...PublicDemoStrategyPolicy.redesign,
  ]) {
    for (var seed = 1; seed <= 30; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          if (a.state.month == 5) boards.add(a);
        },
      );
    }
  }
  return boards;
}

void main() {
  test('年度末までの見通しに、夏と冬の両方の賞与が入る', () {
    for (final board in _mayBoards()) {
      final months = board.cashForecast(monthsAhead: 12).months;
      for (final payMonth in [7, 12]) {
        final month = months.singleWhere((m) => m.month == payMonth);
        expect(month.assumedBonus, greaterThan(0), reason: '$payMonth月');
        expect(month.bonusPaid, month.assumedBonus);
      }
      expect(
        months.where((m) => m.assumedBonus > 0).map((m) => m.month),
        [7, 12],
      );
    }
  });

  test('冬の賞与で足りなくなる盤面を「借りなくても回る」と言わない', () {
    var checked = 0;
    for (final board in _mayBoards()) {
      final forecast = board.cashForecast(monthsAhead: 11);
      final december = forecast.months.singleWhere((m) => m.month == 12);
      // 冬の賞与を除けば年度末まで足りるのに、入れると足りない盤面.
      final winter = december.assumedBonus;
      final safeWithoutWinter = forecast.months.every(
        (m) => m.closingCash + (m.month >= 12 ? winter : 0) >= 0,
      );
      if (forecast.isSafe || !safeWithoutWinter) continue;
      checked++;
      final advice = PublicDemoLoanAdvice.founding(board);
      expect(advice.hiyori, isNot(contains('借りなくても')));
    }
    expect(checked, greaterThan(0), reason: '冬の賞与だけで足りなくなる盤面がある');
  });

  test('来月からの昇給は、支払う月の賞与の見込みに入る', () {
    final may = PublicDemoAggregate.start(runSeed: 1).closeMonthAsPlayed();
    expect(may.state.month, 5);
    final id = may.workflow.engineers.first.id;
    final json = may.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(state['management'] as Map);
    management['contractTalks'] = PublicDemoContractTalks(
      raises: {id: may.state.month + 1},
    ).toJson();
    state['management'] = management;
    final raised = PublicDemoAggregate.fromJson({...json, 'state': state});

    final before = may.moneyOutlook!.bonusReserve!;
    final after = raised.moneyOutlook!.bonusReserve!;
    expect(after.payMonth, 7);
    expect(
      after.expected - before.expected,
      PublicDemoContractTalks.raiseAmount,
    );
    expect(
      raised
          .cashForecast()
          .months
          .singleWhere((m) => m.month == 7)
          .assumedBonus,
      after.expected,
    );
  });
}
