// 単価の変更の通知（2027-01-01 朝テストプレイ）: 参画中の人の単価が動いた月は、
// 誰の単価がいくらからいくらへ、なぜ動いたかが残る.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  test('通知の文に、前後の単価・増減・理由が入る', () {
    expect(
      PublicDemoContract.rateChangeText(
        name: '佐藤 健',
        before: 740000,
        after: 710000,
        causes: const [('客先の予算削減（交渉は不調）', -30000)],
      ),
      '佐藤 健：単価74万円→71万円/月（−3万円）。理由：客先の予算削減（交渉は不調）',
    );
    expect(
      PublicDemoContract.rateChangeText(
        name: '鈴木 葵',
        before: 600000,
        after: 670000,
        causes: const [('単価交渉が成立', 50000), ('資格試験に合格', 20000)],
      ),
      '鈴木 葵：単価60万円→67万円/月（+7万円）。'
      '理由：単価交渉が成立 +5万円・資格試験に合格 +2万円',
    );
  });

  test('続いている契約の単価が動いた月は、必ず通知か更新の結果が残る', () {
    var changed = 0;
    var noticed = 0;
    for (var seed = 0; seed < 300; seed++) {
      for (final policy in [
        PublicDemoStrategyPolicy.standard,
        PublicDemoStrategyPolicy.growthWithLoan,
      ]) {
        final starts = <PublicDemoAggregate>[];
        PublicDemoStrategyBot.run(seed, policy, onMonthStart: starts.add);
        for (var i = 1; i < starts.length; i++) {
          final month = starts[i - 1].state.month;
          final events = starts[i].state.management.eventsFor(month);
          for (final before in starts[i - 1].workflow.assignments) {
            final after = starts[i].workflow.assignments
                .where(
                  (a) =>
                      a.engineerId == before.engineerId &&
                      a.projectName == before.projectName &&
                      a.monthsCredited == before.monthsCredited + 1,
                )
                .firstOrNull;
            final from = before.monthlyRate;
            final to = after?.monthlyRate;
            if (from == null || to == null || from == to) continue;
            changed++;
            final notice = events.where(
              (e) =>
                  e.engineerId == before.engineerId &&
                  (e.kind == PublicDemoManagementEventKind.rateChange ||
                      e.kind == PublicDemoManagementEventKind.renewal),
            );
            expect(notice, isNotEmpty, reason: '$seed $month');
            final rate = notice.where(
              (e) => e.kind == PublicDemoManagementEventKind.rateChange,
            );
            if (rate.isEmpty) continue;
            noticed++;
            expect(
              rate.single.text,
              contains(PublicDemoContract.rateLine(from, to)),
            );
            expect(rate.single.text, contains('理由：'));
            // 保存して読み直しても残る.
            expect(
              PublicDemoManagementEvent.fromJson(rate.single.toJson()).text,
              rate.single.text,
            );
          }
        }
      }
    }
    expect(changed, greaterThan(0));
    expect(noticed, greaterThan(0));
  });
}
