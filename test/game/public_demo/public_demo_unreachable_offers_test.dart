// 2027-01-02: 受けられないチーム案件が今月の必須になる／未経験の技術の
// 高単価案件が書類選考で受かる、の再発防止.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_story_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 10月の山場の盤面.
List<PublicDemoAggregate> _octobers() {
  final out = <PublicDemoAggregate>[];
  for (var seed = 0; seed < 12; seed++) {
    for (final policy in PublicDemoStrategyPolicy.redesign) {
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          if (a.state.month == PublicDemoStoryEventKind.teamProject.month) {
            out.add(a);
          }
        },
      );
    }
  }
  return out;
}

void main() {
  test('条件がそろわないチーム案件は、判断・必須・ミッションに出ない', () {
    var unreachable = 0;
    var reachable = 0;
    for (final game in _octobers()) {
      final reason = PublicDemoDecisions.teamStoryBlockReason(game);
      final listed = [
        for (final d in PublicDemoDecisions.of(game))
          if (d.listed) d,
      ];
      final story = listed.where(
        (d) => d.storyKind == PublicDemoStoryEventKind.teamProject,
      );
      final mission = PublicDemoMonthMission.of(game, listed);
      if (reason == null) {
        if (story.isNotEmpty) reachable++;
        continue;
      }
      unreachable++;
      expect(story, isEmpty);
      expect(
        mission.decision?.storyKind,
        isNot(PublicDemoStoryEventKind.teamProject),
      );
      final highlight = PublicDemoHighlight.of(game, listed);
      if (highlight.story == PublicDemoStoryEventKind.teamProject) {
        expect(highlight.body, reason);
        expect(highlight.resolvedLine, '条件がそろっていません');
      }
    }
    expect(unreachable, greaterThan(0));
    // 条件がそろう盤面では、これまでどおり出る.
    expect(reachable, greaterThan(0));
  });

  test('未経験の技術は、単価の高い案件では書類選考の合格点に届かない', () {
    var checked = 0;
    for (final kind in PublicDemoOfferKind.values) {
      final projectId = 'project-5-1${kind.code}';
      // 帳簿の案件 id として読めない組み合わせは除く.
      final parsed = PublicDemoClientBook.parseId(projectId);
      if (parsed == null) continue;
      checked++;
      final score = PublicDemoApplicant.preEntryScoreFor(
        salesSkillFit: 100,
        unexperienced: true,
        projectId: projectId,
      );
      if (parsed.kind.isUpperBand) {
        expect(score, lessThan(PublicDemoWorkflowState.preEntryPassScore));
      } else {
        expect(score, 90);
      }
      // 経験があれば、どの帯でも点はそのまま.
      expect(
        PublicDemoApplicant.preEntryScoreFor(
          salesSkillFit: 80,
          unexperienced: false,
          projectId: projectId,
        ),
        80,
      );
    }
    expect(checked, greaterThan(6));
  });
}
