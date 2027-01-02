// 2027-01-02: 12月に契約更新・賞与・引き抜きが重なって行動が0になり、
// 理由と見送りの結果が分からなかった。
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_random_event_decisions.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

void main() {
  test('行動を使える判断が残りより多い月は、回数と見送りの扱いを出す', () {
    var short = 0, empty = 0, enough = 0, eventNoTurn = 0;
    void look(PublicDemoAggregate game) {
      final pending = PublicDemoDecisions.of(game);
      final listed = [
        for (final d in pending)
          if (d.listed) d,
      ];
      final line = PublicDemoHiyoriLines.actionShortageLine(game, listed);
      final left = game.state.salesRemaining;
      if (line == null) {
        enough++;
        return;
      }
      short++;
      expect(line, contains('${game.state.salesCapacity}回'));
      if (left == 0) {
        empty++;
        expect(line, contains('使い切り'));
      } else {
        expect(line, contains('あと$left回'));
        expect(line, contains('見送った場合'));
      }
      expect(
        PublicDemoHiyoriLines.of(game, pending),
        contains(line),
        reason: line,
      );
      final event = pending
          .where((d) => d.kind == PublicDemoDecisionKind.randomEvent)
          .firstOrNull;
      if (left == 0 && event != null) {
        final spec = PublicDemoRandomEventDecisions.specFor(game, event);
        for (final option in spec.options) {
          if (option.disabledReason case final reason?
              when reason.contains('使い切り')) {
            expect(reason, contains('見送りは選べます'));
            eventNoTurn++;
          }
        }
        // 行動がなくても、選べる手が残っている.
        expect(spec.options.any((o) => o.enabled), isTrue);
      }
    }

    for (var seed = 0; seed < 12; seed++) {
      for (final policy in PublicDemoStrategyPolicy.redesign) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: look,
          onStep: look,
        );
      }
    }
    expect(short, greaterThan(0));
    expect(empty, greaterThan(0));
    expect(enough, greaterThan(0));
    // 急な出来事の「行動なし」の盤面も確かめる（出なければ失敗にする）.
    expect(eventNoTurn, greaterThan(0));
  });
}
