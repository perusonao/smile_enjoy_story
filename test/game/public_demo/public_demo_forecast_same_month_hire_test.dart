// お金の道（確定情報だけの資金見込み）に、同じ月に採用した人の人件費が入らない
// （Duet 定期テストプレイ 2026-12-23）. 受け入れ済みのオファーは確定した情報:
// その月の締めで入社し、人件費は翌月の締めから入る（本番の締めと同じ）.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_cash_forecast.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_finance.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _policies = [
  PublicDemoStrategyPolicy.balanced,
  PublicDemoStrategyPolicy.growth,
  PublicDemoStrategyPolicy.growthWithLoan,
];

void main() {
  test('同じ月に入社が決まった人の人件費は、翌月の締めの見込みに入る（締めたあとの見込みと同じ）', () {
    var checked = 0;
    for (final policy in _policies) {
      for (var seed = 1; seed <= 10; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onStep: (a) {
            if (a.state.isCloseBlocked) return;
            final closed = a.closeMonthAsPlayed();
            if (identical(closed, a) ||
                closed.state.isCloseBlocked ||
                closed.state.financialStatus.isTerminal) {
              return;
            }
            final joinedBefore = {
              for (final x in a.workflow.joinedApplicants) x.id,
            };
            // 締める前にオファー受諾が確定していて、この締めで入社する人.
            final newlyJoined = a.workflow.applicants
                .where(
                  (x) => x.stage == PublicDemoApplicantStage.offerAccepted,
                )
                .where((x) => !joinedBefore.contains(x.id))
                .where(
                  (x) => closed.workflow.joinedApplicants.any(
                    (y) => y.id == x.id,
                  ),
                )
                .length;
            // 受諾が確定済みの人が入社する盤面だけ見る.
            if (newlyJoined <= 0) return;
            final before = PublicDemoCashForecast.forecast(
              state: a.state,
              workflow: a.workflow,
            );
            final after = PublicDemoCashForecast.forecast(
              state: closed.state,
              workflow: closed.workflow,
            );
            if (before.months.length < 2 || after.months.isEmpty) return;
            // 締めの中で新しく決まる出来事の精算は、締める前には分からない
            // （見込みに入らないのが正しい）. それ以外は同じになる.
            final newEventCash =
                closed.management.eventCashFor(a.state.month + 1) -
                a.management.eventCashFor(a.state.month + 1);
            expect(
              before.months[1].monthlyExpenses + newEventCash,
              after.months[0].monthlyExpenses,
              reason:
                  '$policy seed $seed ${a.state.month}月: 翌月の人件費に、今月入社が決まった$newlyJoined人が入る',
            );
            // 入社した人の人件費は、実際に増えている（0円ではない）.
            final next = a.state.month + 1;
            final hireLabor =
                PublicDemoSalaryFinance.monthlyExpenseAdjustment(
                  closed.workflow.joinedApplicants,
                  month: next,
                ) -
                PublicDemoSalaryFinance.monthlyExpenseAdjustment(
                  a.workflow.joinedApplicants,
                  month: next,
                );
            expect(hireLabor, greaterThan(0));
            checked++;
          },
        );
      }
    }
    expect(checked, greaterThan(5));
  });
}
