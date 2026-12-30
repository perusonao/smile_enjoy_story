import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_review.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_client_result_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_interview_game_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_interview_review_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

/// 面談の振り返り（Owner指示 2026-12-30）.
void main() {
  /// `SES_SEEDS=1000` で1000シード.
  final seedCount = int.parse(Platform.environment['SES_SEEDS'] ?? '300');

  PublicDemoAggregate? proposed(int seed) {
    final start = PublicDemoAggregate.initial(runSeed: seed);
    for (final project in start.projectCandidatesForMonth(4)) {
      if (start.proposalBlockReason('eng-01', project.id) != null) continue;
      return PublicDemoSalesDecisions.propose(
        start,
        engineerId: 'eng-01',
        projectId: project.id,
      ).aggregate;
    }
    return null;
  }

  List<List<PublicDemoInterviewMove>> allMoves() => [
    for (final a in PublicDemoInterviewMove.values)
      for (final b in PublicDemoInterviewMove.values)
        for (final c in PublicDemoInterviewMove.values) [a, b, c],
  ];

  test('振り返りは合否と同じ進行から作り、聞かれた3問とゲージ3本を持つ', () {
    var checked = 0;
    for (var seed = 0; seed < seedCount; seed++) {
      final game = proposed(seed);
      if (game == null) continue;
      for (final partner in [true, false]) {
        for (final attended in partner ? [true, false] : [false]) {
          for (final moves in allMoves()) {
            final run = game
                .interviewPlanFor(
                  'eng-01',
                  partner: partner,
                  attended: attended,
                )!
                .play(moves);
            final section = PublicDemoInterviewReviewSection.of(
              run,
              partnerGauge: partner ? null : 75,
            );
            checked++;
            expect(section.passed, run.passed);
            expect(section.mainReason, run.reasonFactors.first.text);
            expect(section.items.map((i) => i.question), [
              for (final q in run.plan.questions) q.text,
            ]);
            expect(section.gauges.map((g) => g.label), ['印象', 'つじつま', '営業の機嫌']);
            for (final gauge in section.gauges) {
              expect(gauge.value, inInclusiveRange(0, 100));
              expect(gauge.reason, isNotEmpty);
            }
            for (var i = 0; i < run.turns.length; i++) {
              // 詰まった問いは「切り抜けた」と出さない.
              if (!run.turns[i].handled) {
                expect(
                  section.items[i].result,
                  PublicDemoReviewResult.stumbled,
                );
              }
              if (run.turns[i].penaltyNote != null) {
                expect(
                  section.items[i].result,
                  isNot(PublicDemoReviewResult.cleared),
                );
              }
            }
          }
        }
      }
    }
    expect(checked, greaterThan(0));
  });

  /// 上位会社面談を最後まで進めて、結果の画面にする.
  Future<PublicDemoInterviewRun> playThrough(
    WidgetTester tester, {
    required bool pass,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    PublicDemoInterviewPlan? found;
    PublicDemoAggregate? game;
    for (var seed = 0; seed < 500 && found == null; seed++) {
      final candidate = proposed(seed);
      final plan = candidate?.interviewPlanFor('eng-01', partner: true);
      if (plan == null) continue;
      if (plan.play([
            for (var i = 0; i < 3; i++) PublicDemoInterviewMove.leave,
          ]).passed ==
          pass) {
        found = plan;
        game = candidate;
      }
    }
    final plan = found!;
    final run = plan.play([
      for (var i = 0; i < 3; i++) PublicDemoInterviewMove.leave,
    ]);
    final client = game!.interviewPlanFor(
      'eng-01',
      partner: false,
      attended: false,
    )!;
    PublicDemoInterviewRun? clientRun;
    await tester.pumpWidget(
      MaterialApp(
        home: PublicDemoInterviewGameView(
          engineerId: 'eng-01',
          partner: plan,
          payNote: const PublicDemoInterviewPayNote(
            engineerName: '佐藤 健',
            monthlyRate: 600000,
            monthlySalary: 280000,
            monthlyLaborCost: 322000,
          ),
          onPartnerFinished: (_) => PublicDemoDecisionOutcome(
            success: pass,
            title: pass ? '合格' : '見送り',
            line: '面談の結果',
          ),
          onReceiveClientResult: () {
            clientRun = client.play(client.autoMoves);
            return PublicDemoDecisionOutcome(
              success: clientRun!.passed!,
              title: '客先の結果',
              line: '経験の説明が足りず、今回は見送りになった。次の案件でまた提案できる',
              basis: const [
                '上位面談の手応え75は並。客先の印象は動かず',
                '詰まる質問が2問あった',
                '客先の現場は厳しい案件で、見込みに届かなかった',
              ],
            );
          },
          clientRun: () => clientRun,
        ),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.tap(
        find.byKey(const Key('public-demo-interview-move-leave')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('public-demo-interview-next')));
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(), isNull);
    return run;
  }

  Future<void> openReview(WidgetTester tester) async {
    await tester.tap(
      find.byKey(const Key('public-demo-interview-review-open')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PublicDemoInterviewReviewView), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  testWidgets('不合格の結果から振り返りを開ける（360×800）', (tester) async {
    final run = await playThrough(tester, pass: false);
    await openReview(tester);
    expect(find.text('注意：単価は給料ではありません'), findsOneWidget);
    expect(find.textContaining('単価 月60万円'), findsOneWidget);
    expect(find.textContaining('月給は28万円'), findsOneWidget);
    expect(find.textContaining(run.plan.questions.first.text), findsOneWidget);
    expect(find.text('営業の機嫌'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('public-demo-interview-review-close')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PublicDemoInterviewReviewView), findsNothing);
  });

  testWidgets('合格の演出と客先の連絡の両方から開け、客先の分は受けたあとだけ出る', (tester) async {
    await playThrough(tester, pass: true);
    expect(find.byType(PublicDemoPartnerPassedScene), findsOneWidget);
    await openReview(tester);
    expect(find.textContaining('客先面談（'), findsNothing);
    await tester.tap(
      find.byKey(const Key('public-demo-interview-review-close')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-receive-client-result')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await openReview(tester);
    expect(find.textContaining('客先面談（'), findsOneWidget);
    expect(find.text('営業の機嫌'), findsNWidgets(2));
  });
}
