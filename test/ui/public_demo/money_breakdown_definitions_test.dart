// Owner決定 2026-12-28: 1万円単位の数字の食い違い. 月末の経営結果は、入金の
// 内訳・表の行の合計・定義と丸めの注記が、画面の数字どうしで合う.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_numbers.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_dialog.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

/// 締めの結果（お金の内訳）を、自動プレイの各月から集める.
List<PublicDemoMoneyResult> _results() {
  final out = <PublicDemoMoneyResult>[];
  for (var seed = 0; seed < 20; seed++) {
    for (final policy in PublicDemoStrategyPolicy.redesign) {
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (PublicDemoAggregate a) {
          if (a.latestMoneyResult case final money?) out.add(money);
        },
      );
    }
  }
  return out;
}

void main() {
  test('出金は、表に行がある項目の合計と一致する（認証・受託も行がある）', () {
    final results = _results();
    expect(results, isNotEmpty);
    for (final money in results) {
      final m = money.actual;
      final rows = PublicDemoNumbers.sumYen([
        m.labor,
        m.rent,
        for (final kind in publicDemoMonthlyReportOtherKinds) m.amountOf(kind),
      ]);
      expect(rows, m.shownPaidOut, reason: '${m.month}月');
    }
  });

  test('入金の内訳（締める直前の見込み）を足すと、締めの入金になる', () {
    var checked = 0;
    for (var seed = 0; seed < 20; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign[1],
        onMonthStart: (a) {
          final outlook = a.moneyOutlook;
          if (outlook == null || outlook.incomeThisMonthShares.isEmpty) return;
          checked++;
          final total = PublicDemoNumbers.man(outlook.incomeThisMonth);
          final man = PublicDemoNumbers.apportionMan([
            for (final share in outlook.incomeThisMonthShares) share.amount,
          ], total);
          expect(man.fold<int>(0, (x, y) => x + y), total);
          final closed = a.closeMonthAsPlayed();
          if (!identical(closed, a)) {
            expect(
              closed.latestMoneyResult!.actual.received,
              outlook.incomeThisMonth,
            );
          }
        },
      );
    }
    expect(checked, greaterThan(50));
  });

  test('出金の項目は、借入れ以外すべて表の行にある', () {
    expect(
      {
        ...publicDemoMonthlyReportOtherKinds,
        PublicDemoMoneyItemKind.foundingLoan,
        PublicDemoMoneyItemKind.extraLoan,
      },
      PublicDemoMoneyItemKind.values.toSet(),
    );
  });
}
