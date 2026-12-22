// 2026-12-22 テストプレイ指摘2: 客先に見送られたとき、合格率を一言添える.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  test('客先の見送りの理由に、合格率（％）が添えられる', () {
    final lines = <String>{};
    for (var seed = 0; seed < 6 && lines.length < 2; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign.first,
        onMonthStart: (a) {
          for (final e in a.workflow.engineers) {
            final line = PublicDemoSalesDecisions.clientChanceReason(a, e.id);
            if (line != null) lines.add(line);
          }
        },
      );
    }
    expect(lines, isNotEmpty);
    for (final line in lines) {
      expect(line, matches(RegExp(r'^客先の合格率は\d+%')));
      final rate = int.parse(RegExp(r'(\d+)%').firstMatch(line)![1]!);
      expect(
        line.contains('通る見込みの側だった'),
        rate >= 50,
        reason: '50%以上は「通る見込みの側」、未満は「低く」: $line',
      );
    }
  });
}
