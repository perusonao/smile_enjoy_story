import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_judgement.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_position.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

/// 面談・判定の分かりにくさの改善（Owner指示）: 表示と計算の一致.
void main() {
  /// `SES_SEEDS=1000` で1000シード.
  final seedCount = int.parse(Platform.environment['SES_SEEDS'] ?? '300');

  /// 佐藤 健を提案して、面談に同席するかの判断を開いたところ.
  Iterable<PublicDemoDecisionSpec> attendSpecs(int seeds) sync* {
    for (var seed = 0; seed < seeds; seed++) {
      final start = PublicDemoAggregate.initial(runSeed: seed);
      for (final project in start.projectCandidatesForMonth(4)) {
        if (start.proposalBlockReason('eng-01', project.id) != null) continue;
        final game = PublicDemoSalesDecisions.propose(
          start,
          engineerId: 'eng-01',
          projectId: project.id,
        ).aggregate;
        final decision = PublicDemoSalesDecisions.pending(game)
            .where(
              (d) =>
                  d.kind == PublicDemoDecisionKind.attendInterview &&
                  d.engineerId == 'eng-01',
            )
            .firstOrNull;
        if (decision == null) continue;
        yield PublicDemoSalesDecisions.specFor(game, decision)!;
      }
    }
  }

  test('同席の％が本人だけより低いときは、下がる理由が必ず出る', () {
    var lower = 0;
    var total = 0;
    for (final spec in attendSpecs(seedCount)) {
      final attend = spec.options.firstWhere((o) => o.id == 'attend');
      final alone = spec.options.firstWhere((o) => o.id == 'alone');
      total++;
      expect(spec.chanceLegendLine, contains('2回とも通る'));
      final a = int.parse(attend.chanceNote!.replaceAll('%', ''));
      final b = int.parse(alone.chanceNote!.replaceAll('%', ''));
      if (a >= b) {
        expect(attend.lowerNote, isNull);
        continue;
      }
      lower++;
      expect(
        '${attend.demerit} ${attend.lowerNote}',
        contains('下がる'),
        reason: '同席$a% / 本人だけ$b%',
      );
    }
    expect(total, greaterThan(0));
    expect(lower, greaterThan(0));
  });

  test('同席の内訳が下げる向きのとき、「上げられる」とは言わない', () {
    final advice = PublicDemoAttendAdvice.build(
      type: PublicDemoInterviewerType.standard,
      strictness: PublicDemoInterviewStrictness.normal,
      prefersAlone: false,
      tilt: -4,
    );
    expect(advice.attendFactors.single.good, isFalse);
    expect(advice.attendFactors.single.text, contains('上積みは小さい'));
  });

  test('振る舞いで手応えを下げた問いには理由が付き、下げない問いには付かない', () {
    var noted = 0;
    for (var seed = 0; seed < seedCount; seed++) {
      final start = PublicDemoAggregate.initial(runSeed: seed);
      final project = start
          .projectCandidatesForMonth(4)
          .firstWhere((p) => start.proposalBlockReason('eng-01', p.id) == null);
      final game = PublicDemoSalesDecisions.propose(
        start,
        engineerId: 'eng-01',
        projectId: project.id,
      ).aggregate;
      final plan = game.interviewPlanFor('eng-01', partner: true)!;
      for (final move in PublicDemoInterviewMove.values) {
        final run = plan.play([move, move, move]);
        for (final turn in run.turns) {
          final penalized = switch (move) {
            PublicDemoInterviewMove.leave => !turn.strong,
            PublicDemoInterviewMove.adjust => turn.strong,
            // 補足は相手と面談形式でも下がる.
            PublicDemoInterviewMove.support => null,
          };
          if (penalized != null) {
            expect(turn.penaltyNote != null, penalized);
          }
          if (turn.penaltyNote != null) noted++;
        }
      }
    }
    expect(noted, greaterThan(0));
  });

  test('「もったいない」は、合否と満足度への影響まで言う', () {
    final note = PublicDemoPositionRules.noteFor(
      PublicDemoPosition.sl,
      PublicDemoPosition.pg,
    );
    expect(note, contains('合否は不利にならない'));
    expect(note, contains('満足度が毎月−2'));
    expect(PublicDemoPositionRules.underusedEffectLine(0), isNull);
    expect(PublicDemoPositionRules.underusedEffectLine(-1), isNull);
  });

  test('％と点数の境目の文は、実際の区切りと一致する', () {
    expect(PublicDemoChance.ofPercent(70), PublicDemoChance.high);
    expect(PublicDemoChance.ofPercent(69), PublicDemoChance.medium);
    expect(PublicDemoChance.ofPercent(40), PublicDemoChance.medium);
    expect(PublicDemoChance.ofPercent(39), PublicDemoChance.low);
    expect(PublicDemoSalesDecisions.chanceOfScore(70), PublicDemoChance.high);
    expect(PublicDemoSalesDecisions.chanceOfScore(60), PublicDemoChance.medium);
    expect(PublicDemoSalesDecisions.chanceOfScore(59), PublicDemoChance.low);
  });

  testWidgets('判断シートに境目の1行が出る（360×800）', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final spec = attendSpecs(20).first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PublicDemoDecisionSheet(spec: spec, onChoose: (_) {}),
        ),
      ),
    );
    expect(
      find.byKey(const Key('public-demo-decision-chance-legend')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
