// 資金の見込みと、実際の締めの支出は同じ. 営業担当の給与・引き留めの昇給・
// ひよりの昇給・リーダー手当などが見込みに入らず、退職した人の給与が残り、
// 資金不足の警告・お金の道・賞与の支払い後の現金が甘く（辛く）出ていた.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';

import 'test_support/public_demo_sales_rep_test_helpers.dart';
import 'test_support/public_demo_strategy_bot.dart';

void main() {
  test('雇った営業担当の給与は、この先の月の見込みにも入る', () {
    final may = withSalesRepHired(
      PublicDemoAggregate.initial(runSeed: 1).closeMonthAsPlayed(),
      month: 4,
    );
    final months = may.cashForecast().months;
    final june = may.closeMonthAsPlayed();
    expect(months[0].monthlyExpenses, may.bonusMonthlyExpenses);
    expect(months[1].monthlyExpenses, june.bonusMonthlyExpenses);
    expect(months[0].closingCash, june.state.cash);
    expect(
      months[1].closingCash,
      june.closeMonthAsPlayed().state.cash,
    );
  });

  test('見込みの翌月の支出は、締めたあとに実際に払う支出と同じ', () {
    var checked = 0;
    var departures = 0;
    for (final policy in [
      ...PublicDemoStrategyPolicy.all,
      PublicDemoStrategyPolicy.standard,
      ...PublicDemoStrategyPolicy.redesign,
    ]) {
      for (var seed = 1; seed <= 20; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (a) {
            if (a.state.isCloseBlocked) return;
            final closed = a.closeMonthAsPlayed();
            if (identical(closed, a) ||
                closed.state.isCloseBlocked ||
                closed.state.month == a.state.month) {
              return;
            }
            final months = a.cashForecast().months;
            if (months.length < 2) return;
            // 締めの中で新しく起きる出来事の精算は、締める前には分からない.
            final month = closed.state.month;
            final newEventCash =
                closed.management.eventCashFor(month) -
                a.management.eventCashFor(month);
            expect(
              months[1].monthlyExpenses + newEventCash,
              closed.bonusMonthlyExpenses,
              reason: 'seed $seed ${a.state.month}月',
            );
            checked++;
            if (closed.management.departures.length >
                a.management.departures.length) {
              departures++;
            }
          },
        );
      }
    }
    expect(checked, greaterThan(500));
    expect(departures, greaterThan(0), reason: '今月の締めで辞める盤面を通る');
  });
}
