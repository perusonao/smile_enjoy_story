import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_slots.dart';

import 'test_support/public_demo_recovery_test_helpers.dart';
import 'test_support/public_demo_strategy_bot.dart';

/// 取引先枠の表示と、採用して待機になる見込み（Owner決定 2026-12-29）.
void main() {
  test('枠の数は実際の提案可否と同じ数え方', () {
    PublicDemoAggregate? full;
    for (var seed = 0; seed < 40 && full == null; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: (a) {
          if (full == null && a.slotOverview.free == 0) full = a;
        },
      );
    }
    final a = full!;
    final overview = a.slotOverview;
    expect(overview.used, greaterThanOrEqualTo(overview.capacity));
    for (final client in overview.clients) {
      expect(client.used, a.clientHeadcount(client.clientId).length);
      expect(client.capacity, a.clientCapacity(client.clientId));
    }
    expect(overview.countLine, contains('空き0'));
    final forecast = a.hireSlotForecast(
      inexperienced: true,
      monthlySalary: 250000,
    );
    expect(forecast.warns, isTrue);
    expect(forecast.lines.first, contains('待機になる見込み'));
    expect(forecast.lines.first, contains('28.75万円'));
    expect(forecast.lines.join(), contains('入社前の提案ができず'));
    expect(forecast.lines.last, contains(a.slotOutlookLine));
  });

  test('最初は取引先1社。創業メンバー2人は枠を待っている', () {
    final a = publicDemoAggregateAtMonth(4, runSeed: 5);
    final overview = a.slotOverview;
    expect(overview.clients, hasLength(1));
    expect(overview.capacity, a.clientCapacity(overview.clients.first.clientId));
    expect(overview.waitingNames, hasLength(2));
    expect(overview.hasRoomForNewHire, isFalse);
  });

  test('開拓の見通しに、開通の月と新しい取引先の人数を出す', () {
    final a = publicDemoAggregateAtMonth(4, runSeed: 5);
    expect(a.slotOutlookLine, contains('同時1人'));
    expect(a.slotOutlookLine, contains('か月'));
  });

  test('枠の理由の名前は6つ', () {
    expect(PublicDemoSlotUse.values.map((u) => u.label), [
      '参画中',
      '提案・面談中',
      '合格オファー保持',
      '入社前に決定',
        '増員で参画決定',
      'BP人材',
    ]);
  });
}
