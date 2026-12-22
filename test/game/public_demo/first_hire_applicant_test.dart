// 6月の「はじめての採用面接」（2026-12-22 テストプレイ指摘1）: ミッションが
// 出た時点で、社員タブに応募者のカードが必ず存在する.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_candidate_generator.dart';

import 'test_support/public_demo_strategy_bot.dart';

bool _hasCard(PublicDemoAggregate a) => a.workflow.applicants.any(
  (x) =>
      x.stage == PublicDemoApplicantStage.applied ||
      x.stage == PublicDemoApplicantStage.resumeReviewed ||
      x.stage.index >= PublicDemoApplicantStage.interviewed.index,
);

void main() {
  test('どの方針でも、6月の初めに応募者のカードがある（求人を出していなくても）', () {
    var checked = 0;
    for (final policy in PublicDemoStrategyPolicy.redesign) {
      for (var seed = 0; seed < 40; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (a) {
            if (a.state.month != 6) return;
            checked++;
            // 実際の月送り（画面）は、5月の締めのあとに withFirstHireApplicant を通す.
            expect(
              _hasCard(a.withFirstHireApplicant()),
              isTrue,
              reason: '$policy seed $seed: 6月に応募者のカードがない',
            );
          },
        );
      }
    }
    expect(checked, greaterThan(0));
  });

  test('5月までに応募者が1人もいなくても、5月の締めで6月の応募者が1人増える', () {
    var introduced = 0;
    for (var seed = 0; seed < 60; seed++) {
      var a = PublicDemoAggregate.start(runSeed: seed);
      // 4月・5月を、求人を出さずに締める.
      a = a.closeMonthAsPlayed();
      if (a.state.month != 5) continue;
      expect(a.workflow.applicants, isEmpty);
      a = a.closeMonthAsPlayed();
      if (a.state.month != 6) continue;
      expect(a.workflow.applicants, isEmpty, reason: '経済の計算には入らない');
      a = a.withFirstHireApplicant();
      final cards = a.workflow.applicants
          .where((x) => x.stage == PublicDemoApplicantStage.applied)
          .toList();
      expect(cards, hasLength(1), reason: 'seed $seed');
      expect(
        cards.single.id,
        'recruitment-6-free-${PublicDemoSeededRecruitmentGenerator.introducedSlot + 1}',
      );
      // 面接のために同じ人を作り直せる.
      expect(
        PublicDemoSeededRecruitmentGenerator.regenerateDomainApplicant(
          runSeed: seed,
          applicantId: cards.single.id,
        ),
        isNotNull,
      );
      introduced++;
    }
    expect(introduced, greaterThan(0));
  });

  test('すでに応募者がいる・面接済みなら、6月に足さない', () {
    PublicDemoStrategyBot.run(
      3,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (board) {
        if (board.state.month != 6) return;
        final a = board.withFirstHireApplicant();
        final slot = PublicDemoSeededRecruitmentGenerator.introducedSlot + 1;
        final extra = a.workflow.applicants.where(
          (x) => x.id == 'recruitment-6-free-$slot',
        );
        final others = a.workflow.applicants.where(
          (x) => x.id != 'recruitment-6-free-$slot',
        );
        if (others.any((x) => x.stage == PublicDemoApplicantStage.applied)) {
          expect(extra, isEmpty);
        }
      },
    );
  });
}
