// 朝テストプレイの修正（2026-12-31）: 契約更新の単価表記と、契約期間の言い方.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_period.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  group('契約更新の結果の表示', () {
    String text(
      PublicDemoRenewalOutcome o,
      int before,
      int after, {
      int raise = 0,
      int delta = 0,
    }) => PublicDemoContract.renewalResultText(
      outcome: o,
      before: before * 10000,
      after: after * 10000,
      raise: raise * 10000,
      eventDelta: delta * 10000,
    );

    test('単価が変わらないときだけ「同条件」', () {
      expect(
        text(PublicDemoRenewalOutcome.renewed, 74, 74),
        '同条件で更新（単価74万円→74万円/月）',
      );
    });

    test('出来事で単価が動いたら「同条件」と言わず、前後と理由を出す', () {
      for (final after in [76, 71]) {
        final line = text(
          PublicDemoRenewalOutcome.renewed,
          74,
          after,
          delta: after - 74,
        );
        expect(line, isNot(contains('同条件')));
        expect(line, contains('単価74万円→$after万円/月'));
        expect(line, contains('出来事'));
      }
    });

    test('交渉が通ったときも前後の単価を出す', () {
      expect(
        text(PublicDemoRenewalOutcome.raised, 74, 79, raise: 5),
        contains('単価74万円→79万円/月'),
      );
    });

    test('多数のシードで、記録される更新の文は前後の単価が実際の値と合う', () {
      var checked = 0;
      for (var seed = 0; seed < 100; seed++) {
        final rates = <int, Map<String, int?>>{};
        List<PublicDemoManagementEvent> events = const [];
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: (a) {
            rates[a.state.month] = {
              for (final x in a.workflow.assignments)
                x.engineerId: x.monthlyRate,
            };
            events = a.state.management.events;
          },
        );
        for (final event in events) {
          if (event.kind != PublicDemoManagementEventKind.renewal) continue;
          final match = RegExp(
            r'単価([\d.]+)万円→([\d.]+)万円',
          ).firstMatch(event.text);
          if (match == null) continue;
          final before = (double.parse(match.group(1)!) * 10000).round();
          final after = (double.parse(match.group(2)!) * 10000).round();
          if (event.text.contains('同条件')) expect(after, before);
          final next = rates[event.month + 1]?[event.engineerId];
          if (next == null) continue;
          expect(after, next, reason: 'seed $seed: ${event.text}');
          checked++;
        }
      }
      expect(checked, greaterThan(0));
    });
  });

  group('契約期間の言い方', () {
    test('開始月と終了月を出し、残りは今月を含めて数える', () {
      expect(PublicDemoContractPeriod.range(5, 9), '5月〜9月末');
      expect(PublicDemoContractPeriod.label(7, 5, 9), '5月〜9月末（あと3か月）');
      expect(PublicDemoContractPeriod.label(9, 5, 9), '5月〜9月末（今月まで）');
      expect(PublicDemoContractPeriod.label(4, 5, 9), '5月〜9月末（来月から）');
      expect(PublicDemoContractPeriod.label(10, 5, 9), '5月〜9月末');
    });

    test('開始月は請求した月数からさかのぼる', () {
      expect(
        PublicDemoContractPeriod.startMonth(
          month: 7,
          monthsCredited: 2,
          working: true,
        ),
        5,
      );
      expect(
        PublicDemoContractPeriod.startMonth(
          month: 4,
          monthsCredited: 0,
          working: false,
        ),
        5,
      );
    });
  });
}
