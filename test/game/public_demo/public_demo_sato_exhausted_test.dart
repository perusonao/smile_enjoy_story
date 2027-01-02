// Owner実プレイ指摘（2026-12-20）: 佐藤が今月の案件すべてで見送られても、
// 鈴木の提案と新規開拓が開き、詰まない. 再営業は提案先があるときだけ案内する.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import '../../ui/public_demo/public_demo_forced_decision_test_helpers.dart';

const _sato = PublicDemoClientBook.firstEngineerId;

/// 4月に佐藤を、その月の案件へ順に出して、全部見送られた状態にする.
/// 途中で通ってしまったら null（その乱数は使えない）.
PublicDemoAggregate? _satoFailsEverything(int seed) {
  var game = PublicDemoAggregate.initial(runSeed: seed);
  game = game.startSkillSheetReview(_sato);
  game = game.beginSelling(_sato);
  for (final project in game.projectCandidatesForMonth(game.state.month)) {
    if (game.proposalBlockReason(_sato, project.id) != null) continue;
    final proposed = game.proposeMatch(
      engineerId: _sato,
      projectId: project.id,
    );
    var next = proposed.introduceProject(_sato);
    next = next.recordEngineerInterviewResult(
      engineerId: _sato,
      type: PublicDemoInterviewType.partner,
      attended: false,
      moves: const [
        PublicDemoInterviewMove.leave,
        PublicDemoInterviewMove.leave,
        PublicDemoInterviewMove.leave,
      ],
    );
    var stage = next.workflow.engineers.firstWhere((e) => e.id == _sato).stage;
    if (stage == PublicDemoSalesStage.partnerInterviewPassed) {
      next = next.recordEngineerInterviewResult(
        engineerId: _sato,
        type: PublicDemoInterviewType.client,
        moves: const [
          PublicDemoInterviewMove.leave,
          PublicDemoInterviewMove.leave,
          PublicDemoInterviewMove.leave,
        ],
      );
      stage = next.workflow.engineers.firstWhere((e) => e.id == _sato).stage;
    }
    if (stage != PublicDemoSalesStage.partnerInterviewFailed &&
        stage != PublicDemoSalesStage.clientInterviewFailed) {
      return null;
    }
    game = next.beginSelling(_sato);
  }
  return game;
}

void main() {
  PublicDemoAggregate? findStuck() {
    for (var seed = 1; seed <= 200; seed++) {
      final game = _satoFailsEverything(seed);
      if (game != null && game.satoExhaustedThisMonth) return game;
    }
    return null;
  }

  /// 佐藤も鈴木も、今月の全案件で見送られた状態（乱数が合う種を探す）.
  PublicDemoAggregate? findBothStuck() {
    for (var seed = 1; seed <= 400; seed++) {
      final start = _satoFailsEverything(seed);
      if (start == null || !start.satoExhaustedThisMonth) continue;
      var g = start.startSkillSheetReview('eng-02');
      g = g.beginSelling('eng-02');
      var allFailed = true;
      for (final project in g.projectCandidatesForMonth(g.state.month)) {
        if (g.proposalBlockReason('eng-02', project.id) != null) continue;
        var next = g
            .proposeMatch(engineerId: 'eng-02', projectId: project.id)
            .introduceProject('eng-02');
        next = next.recordEngineerInterviewResult(
          engineerId: 'eng-02',
          type: PublicDemoInterviewType.partner,
          attended: false,
          moves: const [
            PublicDemoInterviewMove.leave,
            PublicDemoInterviewMove.leave,
            PublicDemoInterviewMove.leave,
          ],
        );
        final stage = next.workflow.engineers
            .firstWhere((e) => e.id == 'eng-02')
            .stage;
        if (stage == PublicDemoSalesStage.partnerInterviewPassed) {
          allFailed = false;
          break;
        }
        g = next.beginSelling('eng-02');
      }
      if (allFailed) return g;
    }
    return null;
  }

  test('佐藤が全案件で見送られたら、鈴木の提案と新規開拓が開く', () {
    final game = findStuck();
    expect(game, isNotNull, reason: '佐藤が全部落ちる乱数が見つかる');
    final g = game!;
    // 佐藤本人には出せる案件がない.
    expect(PublicDemoSalesDecisions.bestProjectFor(g, _sato), isNull);
    // 鈴木は、参画決定を待たずに提案できる（同じ案件へも）.
    expect(g.canProposeEngineer('eng-02'), isTrue);
    expect(PublicDemoSalesDecisions.bestProjectFor(g, 'eng-02'), isNotNull);
    // 新規開拓も開く（行動が残っているかぎり）.
    expect(g.prospectBlockReason(), isNot('佐藤健が参画すると開拓できる'));
  });

  test('佐藤が見送られていない通常時は、鈴木は参画決定まで待つ（強制の初回導線を保つ）', () {
    final g = PublicDemoAggregate.initial(runSeed: 1);
    expect(g.satoExhaustedThisMonth, isFalse);
    expect(g.canProposeEngineer('eng-02'), isFalse);
    expect(g.prospectBlockReason(), '佐藤健が参画すると開拓できる');
  });

  test('佐藤が全案件で見送られたとき、ガイドとミッションは鈴木の提案を指す', () {
    // 必須の判断が残る間はガイドがそれを先に案内するので、答えた盤面で確かめる.
    final g = withMandatoryAnswered(findStuck()!);
    final listed = PublicDemoDecisions.of(g);
    expect(listed.any((d) => d.id == 'place-eng-02'), isTrue);
    expect(listed.any((d) => d.id == 'place-$_sato'), isFalse);
    final mission = PublicDemoMonthMission.of(g, listed);
    expect(mission.decision?.id, 'place-eng-02');
    final hint = PublicDemoGuide.hintFor(g, listed: listed, mission: mission);
    expect(hint, isNotNull);
    expect(hint!.decisionId, 'place-eng-02');
    expect(hint.text, contains('見送り'));
  });

  test('鈴木まで全部落ちたら、提案できる案件なしの案内になり、再営業は出ない', () {
    final g = findBothStuck();
    expect(g, isNotNull, reason: '佐藤も鈴木も全部落ちる乱数が見つかる');
    final listed = PublicDemoDecisions.of(g!);
    expect(
      listed.any((d) => d.kind == PublicDemoDecisionKind.placeIdle),
      isFalse,
    );
    final mission = PublicDemoMonthMission.of(g, listed);
    final hint = PublicDemoGuide.hintFor(g, listed: listed, mission: mission);
    expect(hint, isNotNull);
    // 待機の人を提案できない理由が、最優先のミッション（2026-12-27）.
    // 開拓は判断の一覧に残る.
    expect(mission.blocked, isTrue);
    expect(mission.decision!.detail, startsWith('理由：'));
    if (g.prospectBlockReason() == null) {
      expect(
        listed.any((d) => d.kind == PublicDemoDecisionKind.prospect),
        isTrue,
      );
    }
    expect(hint!.text, isNot(contains('再営業')));
  });
}
