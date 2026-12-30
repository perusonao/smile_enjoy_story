import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  test('その月に出来事がある人は、ランダム出来事の主役にならない（2026-12-29）', () {
    const personal = {
      PublicDemoRandomEventKind.poachRumor,
      PublicDemoRandomEventKind.illness,
      PublicDemoRandomEventKind.certification,
      PublicDemoRandomEventKind.lifeEvent,
      PublicDemoRandomEventKind.certPassed,
    };
    var withoutBusy = 0;
    PublicDemoStage4Rules.withRules(
      events: true,
      reputation: true,
      body: () {
        for (var seed = 0; seed < 20; seed++) {
          PublicDemoStrategyBot.run(
            seed,
            PublicDemoStrategyPolicy.redesign.first,
            playMode: PublicDemoPlayMode.fixedYears(2),
            onMonthStart: (a) {
              PublicDemoRandomEventInstance? draw(Set<String> busy) =>
                  PublicDemoRandomEvent.draw(
                    state: a.state,
                    workflow: a.workflow,
                    alreadyHappened: const [],
                    reputation: 50,
                    busyIds: busy,
                  );
              final free = draw(const {});
              if (personal.contains(free?.kind)) withoutBusy++;
              final busy = draw({for (final e in a.workflow.engineers) e.id});
              expect(
                personal.contains(busy?.kind),
                isFalse,
                reason: 'seed $seed month ${a.state.month} ${busy?.kind}',
              );
            },
          );
        }
      },
    );
    expect(withoutBusy, greaterThan(0), reason: '主役のある出来事が実際に出る盤面で確かめる');
  });
}
