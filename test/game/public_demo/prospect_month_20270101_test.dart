// 開拓の月の表示の統一（2027-01-01 朝テストプレイ）: 開通の月（月末）と
// 提案できる月の2つを並べず、どの文も「提案できる月」を出す. 予告した月に
// 実際にその会社の案件が出る.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_month_label.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  test('予告した月から、開拓した会社の案件が出る', () {
    var checked = 0;
    for (var seed = 0; seed < 200; seed++) {
      final starts = <PublicDemoAggregate>[];
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: starts.add,
      );
      for (var i = 0; i < starts.length; i++) {
        final a = starts[i];
        final prospect = a.clientBook.prospect;
        if (prospect == null || !a.prospectOpensInTime) continue;
        final id = prospect.clientId;
        if (a.clientBook.trust.containsKey(id)) continue;
        final month = a.prospectProposableMonth;
        final later = starts
            .skip(i + 1)
            .where((b) => b.state.month == month)
            .firstOrNull;
        if (later == null || later.clientBook.omenMonths.containsKey(id)) {
          continue;
        }
        // 営業担当が増えると早まることはあるが、予告より遅くはならない.
        if (!later.clientBook.trust.containsKey(id)) continue;
        checked++;
        expect(
          later.clientBook
              .projectIdsFor(month)
              .map((p) => PublicDemoClientBook.parseId(p)!.clientId),
          contains(id),
          reason: 'seed $seed month $month',
        );
      }
    }
    expect(checked, greaterThan(0));
  });

  test('開拓の文は、開通の月ではなく提案できる月を出す', () {
    final a = PublicDemoAggregate.initial(runSeed: 5);
    final from = publicDemoMonthLabel(a.prospectProposableMonth);
    final open = publicDemoMonthLabel(a.prospectOpenMonth);
    expect(a.prospectProposableMonth, a.prospectOpenMonth + 1);
    expect(a.prospectProposableLabel, '$fromから提案できる');
    for (final line in [a.slotOutlookLine, a.prospectConditionLine]) {
      expect(line, isNot(contains('$open末')));
    }
    expect(a.prospectConditionLine, contains('翌月から'));
  });
}
