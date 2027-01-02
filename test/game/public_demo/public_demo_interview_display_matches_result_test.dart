// 2027-01-02: 面談の「減点」表示と実際の点の増減が食い違う／最後の「調整」の
// 内訳が分からない、の再発防止.
//
// 問いごとの点の上げ下げは、合否の手応えに実際に効く分と同じにする。
// 最後の手応えは「始まり・受け答え・案件と経験・運」の足し算で説明できる。
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

void main() {
  const moves = PublicDemoInterviewMove.values;
  final combos = [
    for (final a in moves)
      for (final b in moves)
        for (final c in moves) [a, b, c],
  ];

  Iterable<PublicDemoInterviewPlan> plans() sync* {
    for (var seed = 0; seed < 80; seed++) {
      final start = PublicDemoAggregate.initial(runSeed: seed);
      for (final project in start.projectCandidatesForMonth(4)) {
        if (start.proposalBlockReason('eng-01', project.id) != null) continue;
        final game = PublicDemoSalesDecisions.propose(
          start,
          engineerId: 'eng-01',
          projectId: project.id,
        ).aggregate;
        for (final attended in [true, false]) {
          yield game.interviewPlanFor(
            'eng-01',
            partner: true,
            attended: attended,
          )!;
        }
        final client = game.interviewPlanFor('eng-01', partner: false);
        if (client != null) yield client;
      }
    }
  }

  /// 端（0・100や合格率の0・上限）で切られた盤面は、差が一致しないので除く.
  bool clipped(PublicDemoInterviewRun run) =>
      run.gauge <= 1 ||
      run.gauge >= 99 ||
      run.effectiveRate <= 0 ||
      run.effectiveRate >= run.plan.rateCap;

  test('振る舞いを変えたときの手応えの差は、問いごとの表示の差と同じ', () {
    var compared = 0;
    var different = 0;
    for (final plan in plans()) {
      if (!plan.attended || plan.probed) continue;
      final base = plan.play(plan.bestMoves);
      if (clipped(base)) continue;
      for (final used in combos) {
        final run = plan.play(used);
        if (clipped(run)) continue;
        compared++;
        final shown =
            run.turns.fold(0, (sum, t) => sum + t.delta) -
            base.turns.fold(0, (sum, t) => sum + t.delta);
        if (shown != 0) different++;
        expect(run.gauge - base.gauge, closeTo(shown, 1), reason: '$used');
        // 表示が下がったのに手応えは上がる、が起きない.
        if (shown < -1) expect(run.gauge, lessThan(base.gauge));
        if (shown > 1) expect(run.gauge, greaterThan(base.gauge));
      }
    }
    expect(compared, greaterThan(1000));
    expect(different, greaterThan(500));
  });

  test('手応えは 始まり＋受け答え＋案件と経験＋運 で、各項目は実際の値', () {
    var checked = 0;
    for (final plan in plans()) {
      for (final used in plan.attended ? combos : [plan.autoMoves]) {
        final run = plan.play(used);
        expect(
          PublicDemoInterviewPlan.startGauge +
              (run.answerGauge - PublicDemoInterviewPlan.startGauge) +
              run.fitDelta +
              run.luckDelta,
          run.gauge,
        );
        if (plan.probed || clipped(run)) continue;
        checked++;
        // 「運」の項目は、本当に運（roll）だけの分（四捨五入の1〜2点を除く）.
        expect(run.luckDelta, closeTo((49.5 - plan.roll) / 2, 2));
      }
    }
    expect(checked, greaterThan(1000));
  });
}
