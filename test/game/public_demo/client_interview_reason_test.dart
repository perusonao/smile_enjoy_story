// 客先の合格率は結果の前に出し、見送りのあとで%を初めて出すことはしない
// （テストプレイ 2026-12-24 夜。2026-12-22 の「見送りの一言に%」を置き換え）.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

void main() {
  test('結果の前に合格率を出し、見送りの理由には%を出さない', () {
    var outlooks = 0;
    var rejections = 0;
    for (
      var seed = 0;
      seed < 200 && (outlooks < 20 || rejections < 3);
      seed++
    ) {
      final start = PublicDemoAggregate.initial(runSeed: seed);
      for (final project in start.projectCandidatesForMonth(4)) {
        if (start.proposalBlockReason('eng-01', project.id) != null) continue;
        final proposed = PublicDemoSalesDecisions.propose(
          start,
          engineerId: 'eng-01',
          projectId: project.id,
        ).aggregate;
        final current = PublicDemoSalesDecisions.attendPartner(
          proposed,
          'eng-01',
        ).aggregate;
        final stage = current.workflow.engineers.first.stage;
        if (stage != PublicDemoSalesStage.partnerInterviewPassed) continue;
        final line = PublicDemoSalesDecisions.clientOutlookLine(
          current,
          'eng-01',
        );
        if (line == null) continue;
        outlooks++;
        expect(line, matches(RegExp(r'^客先の合格率 \d+%（見送りも100回中\d+回）')));
        final outcome = PublicDemoSalesDecisions.receiveClientResult(
          current,
          'eng-01',
        ).outcome!;
        if (outcome.success) continue;
        rejections++;
        expect(outcome.line, isNot(contains('%')));
      }
    }
    expect(outlooks, greaterThan(0));
    expect(rejections, greaterThan(0));
  });

  test('見込みが高めの見送りは、判定の理由の先頭で外れる回数に入ったと伝える', () {
    expect(PublicDemoSalesDecisions.clientMissLine(null), isNull);
    expect(PublicDemoSalesDecisions.clientMissLine(69), isNull);
    expect(
      PublicDemoSalesDecisions.clientMissLine(88),
      '合格率88%でも100回に12回は見送り。今回はその12回に入った',
    );
  });
}
