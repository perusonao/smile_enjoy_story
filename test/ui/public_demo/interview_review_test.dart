import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_engineer_runtime.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_decisive_work.dart';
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
          decisiveWorkLine: PublicDemoDecisiveWork.lineFor(
            game,
            'eng-01',
            game.workflow.matchingProposalFor('eng-01')!.projectId,
          ),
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

  group('決め手の仕事', () {
    const runtime = PublicDemoEngineerRuntime(
      engineerId: 'eng-01',
      primaryLanguage: ProgrammingLanguage.java,
      languageSkills: {
        ProgrammingLanguage.java: LanguageSkill(
          language: ProgrammingLanguage.java,
          displayedExperienceMonths: 36,
          actualExperienceMonths: 36,
          actualSkill: 70,
        ),
      },
      techSkills: TechSkillLevels.zero(),
      hidden: HiddenParameters(
        growthPotential: 3,
        stressTolerance: 3,
        retention: 3,
        projectInterviewSkill: 3,
        turnoverIntent: 50,
      ),
      totalItExperienceMonths: 36,
    );
    CareerHistoryEntry job(
      String name,
      int months, {
      ProgrammingLanguage language = ProgrammingLanguage.java,
      Industry? industry,
    }) => CareerHistoryEntry(
      id: name,
      projectName: name,
      experienceMonths: months,
      languages: [language],
      industry: industry,
    );
    String? pick(
      List<CareerHistoryEntry> jobs, {
      ProgrammingLanguage language = ProgrammingLanguage.java,
      Industry? industry,
      PublicDemoEngineerRuntime person = runtime,
    }) => PublicDemoDecisiveWork.pick(
      runtime: person,
      language: language,
      industry: industry,
      jobs: jobs,
    );

    test('案件の技術を使った仕事を、分野・長さ・新しさの順で選ぶ', () {
      final jobs = [
        job('会計', 8, industry: Industry.finance),
        job('在庫', 10),
        job('画面', 20, language: ProgrammingLanguage.javascript),
      ];
      expect(pick(jobs), '在庫（10か月）');
      expect(pick(jobs, industry: Industry.finance), '会計（8か月）');
      expect(pick([job('古い', 6), job('新しい', 6)]), '新しい（6か月）');
    });

    test('参画の仕事がなければ入社前、未経験の技術なら一番長い仕事', () {
      expect(pick(const []), '入社前のJavaの開発（3年）');
      expect(
        pick(const [], language: ProgrammingLanguage.php),
        '入社前のJavaの開発（3年）',
      );
      expect(
        pick([job('在庫', 10)], language: ProgrammingLanguage.php),
        '在庫（10か月）',
      );
    });

    test('実務未経験なら仕事を作らない', () {
      const newcomer = PublicDemoEngineerRuntime(
        engineerId: 'new',
        primaryLanguage: ProgrammingLanguage.java,
        languageSkills: {},
        techSkills: TechSkillLevels.zero(),
        hidden: HiddenParameters(
          growthPotential: 3,
          stressTolerance: 3,
          retention: 3,
          projectInterviewSkill: 3,
          turnoverIntent: 50,
        ),
      );
      expect(pick(const [], person: newcomer), isNull);
      expect(
        PublicDemoDecisiveWork.lineFor(
          PublicDemoAggregate.initial(runSeed: 1),
          'eng-01',
          null,
        ),
        PublicDemoDecisiveWork.noWorkLine,
      );
    });
  });

  testWidgets('不合格の結果から振り返りを開ける（360×800）', (tester) async {
    final run = await playThrough(tester, pass: false);
    await openReview(tester);
    expect(find.text('注意：単価は給料ではありません'), findsOneWidget);
    expect(find.textContaining('単価 月60万円'), findsOneWidget);
    expect(find.textContaining('月給は28万円'), findsOneWidget);
    expect(find.textContaining(run.plan.questions.first.text), findsOneWidget);
    expect(find.text('営業の機嫌'), findsOneWidget);

    // 決め手の仕事が一番上の1行で、ゲージはその下の裏付け.
    final line = find.byKey(
      const Key('public-demo-interview-review-decisive-work'),
    );
    final text = tester.widget<Text>(line).data!;
    // この面談の案件は4年必要で、佐藤のJavaは3年。届かない経験は決め手にしない.
    expect(text, PublicDemoDecisiveWork.shortExperienceLine);
    final texts = find.descendant(
      of: find.byType(SingleChildScrollView),
      matching: find.byType(Text),
    );
    expect(tester.widget<Text>(texts.first).data, text);
    expect(tester.getSize(line).height, lessThan(30), reason: '1行');
    final bottom = tester.getBottomLeft(line).dy;
    expect(tester.getTopLeft(find.text('裏付け')).dy, greaterThan(bottom));
    for (final label in ['印象', 'つじつま', '営業の機嫌']) {
      final gauge = find.byKey(
        Key('public-demo-interview-review-gauge-$label'),
      );
      expect(gauge, findsOneWidget);
      expect(tester.getTopLeft(gauge).dy, greaterThan(bottom));
    }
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
