import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_cash_road.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

/// 夜テストプレイの高優先度3件: 手応えの上げ下げ・減点表示・4月の最初の画面.
void main() {
  const moves = PublicDemoInterviewMove.values;
  final combos = [
    for (final a in moves)
      for (final b in moves)
        for (final c in moves) [a, b, c],
  ];

  test('手応えは答えのとおりに上下し、減点は下がった問いにだけ出る', () {
    var noted = 0;
    var failed = 0;
    for (var seed = 0; seed < 60; seed++) {
      final start = PublicDemoAggregate.initial(runSeed: seed);
      final project = start
          .projectCandidatesForMonth(4)
          .firstWhere((p) => start.proposalBlockReason('eng-01', p.id) == null);
      final game = PublicDemoSalesDecisions.propose(
        start,
        engineerId: 'eng-01',
        projectId: project.id,
      ).aggregate;
      for (final attended in [true, false]) {
        final plan = game.interviewPlanFor(
          'eng-01',
          partner: true,
          attended: attended,
        )!;
        for (final used in attended ? combos : [plan.autoMoves]) {
          final run = plan.play(used);
          for (final turn in run.turns) {
            final reason = 'seed $seed $attended $used ${turn.question.id}';
            final weak =
                turn.answer == turn.question.weakAnswer && !turn.strong;
            if (weak || turn.answer.startsWith('はい…社長')) {
              expect(turn.gaugeAfter, lessThanOrEqualTo(turn.gaugeBefore));
            }
            if (turn.handled && turn.penaltyNote == null) {
              if (turn.mood != PublicDemoInterviewMood.doubtful) {
                expect(turn.delta, greaterThanOrEqualTo(0), reason: reason);
              }
            }
            if (turn.penaltyNote != null) {
              noted++;
              expect(turn.delta, lessThan(0), reason: reason);
            }
          }
          // 受け答えの分＋見込みが、合否の手応えになる.
          expect(run.answerGauge, run.turns.last.gaugeAfter);
          expect(run.gauge, run.answerGauge + run.outlookDelta);
          expect(
            run.gauge >= PublicDemoInterviewPlan.passLine,
            run.passed,
            reason: 'seed $seed $attended $used',
          );
          if (!run.passed!) {
            failed++;
            expect(run.reasonFactors, isNotEmpty);
          }
        }
      }
    }
    expect(noted, greaterThan(0));
    expect(failed, greaterThan(0));
  });

  test('4月の最初: まだ誰も決まっていないので「参画決定」と言わない', () {
    final data = PublicDemoCashRoadData.of(
      PublicDemoAggregate.initial(runSeed: 1),
    )!;
    expect(PublicDemoCashRoadData.labelOf(data.stations.first), '参画を決める');
    expect(data.semanticLabel, isNot(contains('参画決定')));
  });
}
