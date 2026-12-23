// 序盤の強制イベント（Owner決定 2026-12-19）: 最初の2人の提案と面談は、
// 選ぶまで閉じられない強制イベントで、選ぶ→進むの繰り返しになる。3人目以降
// は任意. 360×800 で実測する.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_forced_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;
  final saved = <PublicDemoAggregate>[];

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async =>
      saved.add(aggregate);

  @override
  Future<bool> clear() async => true;
}

Future<_FixedSaveService> _pump(
  WidgetTester tester,
  PublicDemoAggregate game,
) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting = true;
  final service = _FixedSaveService(game);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

/// 面談ミニゲームを、結果の画面まで進める.
Future<void> _playInterview(WidgetTester tester) async {
  expect(find.byKey(const Key('public-demo-interview-game')), findsOneWidget);
  final result = find.byKey(const Key('public-demo-interview-result'));
  for (var step = 0; step < 60 && result.evaluate().isEmpty; step++) {
    if (find
        .byKey(const Key('public-demo-interview-move-support'))
        .evaluate()
        .isNotEmpty) {
      await tester.tap(
        find.byKey(const Key('public-demo-interview-move-support')),
      );
    } else {
      await tester.tap(find.byKey(const Key('public-demo-interview-next')));
    }
    await tester.pumpAndSettle();
  }
  expect(result, findsOneWidget);
}

/// ホームのミッションのボタン「案件に提案する」を押す（自動では開かない）.
Future<void> _tapMission(WidgetTester tester) async {
  final button = find.byKey(const Key('public-demo-next-action-button'));
  expect(button, findsOneWidget);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Finder _sheet(String id) => find.byKey(Key('public-demo-decision-sheet-$id'));

void main() {
  group('4月の開始直後: 最初の提案（強制）', () {
    testWidgets('「佐藤健をどちらの案件へ提案しますか？」が出る。案件2件だけで、見送りはない', (tester) async {
      final game = PublicDemoAggregate.initial(runSeed: 4);
      await _pump(tester, game);
      await _tapMission(tester);

      expect(find.text('佐藤健をどちらの案件へ提案しますか？'), findsOneWidget);
      expect(_sheet('forced-propose-eng-01'), findsOneWidget);
      final projects = game.projectCandidatesForMonth(4);
      expect(projects, hasLength(2));
      for (final project in projects) {
        expect(
          find.byKey(Key('public-demo-decision-option-propose:${project.id}')),
          findsOneWidget,
        );
      }
      // 選択肢は案件の2件だけ（見送り・今月は出さない、は存在しない）.
      expect(find.textContaining('見送る'), findsNothing);
      expect(find.textContaining('選ばないと'), findsNothing);
      expect(find.text('最初の提案です。案件を選ぶと、そのまま面談へ進みます'), findsOneWidget);
      // 360×800 に収まる（高さは画面の78%まで・はみ出しなし）.
      final sheet = tester.getRect(_sheet('forced-propose-eng-01'));
      expect(sheet.height, lessThanOrEqualTo(800 * 0.78));
      expect(sheet.left, greaterThanOrEqualTo(0));
      expect(sheet.right, lessThanOrEqualTo(360));
    });

    testWidgets('外を押しても、戻る操作でも閉じられない', (tester) async {
      await _pump(tester, PublicDemoAggregate.initial(runSeed: 4));
      await _tapMission(tester);
      expect(_sheet('forced-propose-eng-01'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(_sheet('forced-propose-eng-01'), findsOneWidget);

      await tester.fling(
        find.byKey(
          const Key('public-demo-decision-sheet-forced-propose-eng-01'),
        ),
        const Offset(0, 500),
        1500,
      );
      await tester.pumpAndSettle();
      expect(_sheet('forced-propose-eng-01'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_sheet('forced-propose-eng-01'), findsOneWidget);
    });

    testWidgets('案件を選ぶと、そのまま面談の判断（同席するかだけ）へ進む', (tester) async {
      final game = PublicDemoAggregate.initial(runSeed: 4);
      final service = await _pump(tester, game);
      await _tapMission(tester);
      final project = game.projectCandidatesForMonth(4).first;
      await tester.tap(
        find.byKey(Key('public-demo-decision-option-propose:${project.id}')),
      );
      await tester.pumpAndSettle();

      // 盛るかどうかの確認は挟まない。提案が保存され、面談の判断が開く.
      expect(
        find.byKey(const Key('public-demo-decision-sheet-skill-sheet-eng-01')),
        findsNothing,
      );
      expect(_sheet('attend-eng-01'), findsOneWidget);
      expect(
        service.saved.last.matchingProposalFor('eng-01')?.projectId,
        project.id,
      );
      // 面談の選択肢は「同席」「本人だけ」の2つだけ。取り下げはない.
      expect(find.text('同席して面談に臨む'), findsOneWidget);
      expect(find.text('同席せず本人だけで受ける'), findsOneWidget);
      expect(find.text('提案を取り下げる'), findsNothing);
      expect(find.textContaining('選ばないと'), findsNothing);

      // 面談の判断も閉じられない.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(_sheet('attend-eng-01'), findsOneWidget);
    });

    testWidgets('面談を選ぶとミニゲームから合否まで進み、次の強制はない（2人目は参画後）', (tester) async {
      final game = PublicDemoAggregate.initial(runSeed: 4);
      final service = await _pump(tester, game);
      await _tapMission(tester);
      final project = game.projectCandidatesForMonth(4).first;
      await tester.tap(
        find.byKey(Key('public-demo-decision-option-propose:${project.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-attend')),
      );
      await tester.pumpAndSettle();
      await _playInterview(tester);

      // 合否のあと、ミニゲームを閉じる.
      await tester.tap(find.byKey(const Key('public-demo-interview-close')));
      await tester.pumpAndSettle();
      final engineer = service.saved.last.workflow.engineers.firstWhere(
        (e) => e.id == 'eng-01',
      );
      expect(PublicDemoForcedSales.hasBeenInterviewed(engineer), isTrue);
    });
  });

  group('強制の判定（既存の記録から導く・新しいセーブ項目なし）', () {
    test('新しい4月: 佐藤健が最初で、案件は相性順に2件', () {
      final game = PublicDemoAggregate.initial(runSeed: 4);
      expect(PublicDemoForcedSales.proposedCount(game), 0);
      final next = PublicDemoForcedSales.nextProposal(game)!;
      expect(next.engineerId, 'eng-01');
      expect(next.projects, hasLength(2));
      expect(PublicDemoForcedSales.nextInterview(game), isNull);
    });

    test('提案が決まったら、強制の提案は止まり、強制の面談に移る', () {
      final game = PublicDemoAggregate.initial(runSeed: 4);
      final project = PublicDemoForcedSales.nextProposal(game)!.projects.first;
      final proposed = game
          .startSkillSheetReview('eng-01')
          .beginSelling('eng-01')
          .proposeMatch(engineerId: 'eng-01', projectId: project.id)
          .introduceProject('eng-01');
      expect(PublicDemoForcedSales.proposedCount(proposed), 1);
      expect(PublicDemoForcedSales.nextProposal(proposed), isNull);
      expect(
        PublicDemoForcedSales.nextInterview(proposed)?.engineerId,
        'eng-01',
      );
    });

    test('戦略ボットの全シード・全月で、3人目以降は強制にならない', () {
      var sawThird = false;
      void look(PublicDemoAggregate game) {
        final proposed = PublicDemoForcedSales.proposedCount(game);
        if (proposed >= PublicDemoForcedSales.forcedCount) {
          sawThird = true;
          expect(PublicDemoForcedSales.nextProposal(game), isNull);
        }
        if (PublicDemoForcedSales.nextInterview(game) != null) {
          // 強制の面談は、ほかに面談済みが2人未満のときだけ.
          final done = game.workflow.engineers
              .where(PublicDemoForcedSales.hasBeenInterviewed)
              .length;
          expect(done, lessThan(PublicDemoForcedSales.forcedCount + 1));
        }
      }

      for (final seed in [0, 1, 2]) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: look,
          onStep: look,
        );
      }
      expect(sawThird, isTrue);
    });

    test('既存セーブ: 提案済み・参画済みの人は強制にならない', () {
      PublicDemoAggregate? may;
      PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (g) {
          if (may == null &&
              g.state.month == 5 &&
              g.clientBook.hasOrdered('eng-01')) {
            may = g;
          }
        },
      );
      expect(may, isNotNull);
      final engineer = may!.workflow.engineers.firstWhere(
        (e) => e.id == 'eng-01',
      );
      expect(PublicDemoForcedSales.hasBeenProposed(may!, engineer), isTrue);
      expect(
        PublicDemoForcedSales.proposedCount(may!),
        greaterThanOrEqualTo(1),
      );
    });
  });

  group('2人目の提案・面談も強制（初回扱い）', () {
    /// 1人目が提案済みで、2人目がまだ提案されていない最初の盤面.
    PublicDemoAggregate? secondScene() {
      PublicDemoAggregate? found;
      void look(PublicDemoAggregate g) {
        if (found == null &&
            PublicDemoForcedSales.proposedCount(g) == 1 &&
            PublicDemoForcedSales.nextProposal(g) != null) {
          found = g;
        }
      }

      PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: look,
        onStep: look,
      );
      return found;
    }

    testWidgets('2人目の提案が強制で出て、選ぶとそのまま面談へ進む', (tester) async {
      final scene = secondScene();
      expect(scene, isNotNull);
      final next = PublicDemoForcedSales.nextProposal(scene!)!;
      expect(next.engineerId, 'eng-02');
      await _pump(tester, scene);
      // 2人目も自動では開かない。ボタン（ここでは「月を進める」）を押してから開く.
      expect(find.textContaining('どちらの案件へ提案しますか？'), findsNothing);
      final cta = find.byKey(const Key('public-demo-monthly-primary-cta'));
      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(find.text('鈴木葵をどちらの案件へ提案しますか？'), findsOneWidget);
      expect(find.text('2人目の提案です。案件を選ぶと、そのまま面談へ進みます'), findsOneWidget);
      await tester.tap(
        find.byKey(
          Key('public-demo-decision-option-propose:${next.projects.first.id}'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_sheet('attend-eng-02'), findsOneWidget);
      expect(find.text('提案を取り下げる'), findsNothing);
    });

    testWidgets('2人とも提案済みなら強制は出ない（3人目以降は任意）', (tester) async {
      PublicDemoAggregate? third;
      void look(PublicDemoAggregate g) {
        if (third == null &&
            PublicDemoForcedSales.proposedCount(g) >= 2 &&
            g.state.month >= 6) {
          third = g;
        }
      }

      PublicDemoStrategyBot.run(
        0,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: look,
      );
      expect(third, isNotNull);
      expect(PublicDemoForcedSales.nextProposal(third!), isNull);
      expect(PublicDemoForcedSales.nextInterview(third!), isNull);
      await _pump(tester, third!);
      expect(find.textContaining('どちらの案件へ提案しますか？'), findsNothing);
      expect(find.byKey(const Key('public-demo-next-action')), findsOneWidget);
    });
  });

  group('自動では開かない（2026-12-23 Owner承認）', () {
    testWidgets('新規開始・再開直後に提案シートは開かず、ホームにミッションが出る', (tester) async {
      await _pump(tester, PublicDemoAggregate.initial(runSeed: 4));

      expect(find.textContaining('どちらの案件へ提案しますか？'), findsNothing);
      expect(
        find.byKey(
          const Key('public-demo-decision-sheet-forced-propose-eng-01'),
        ),
        findsNothing,
      );
      // 一本道の案内（ミッションのカードと「案件に提案する」ボタン）は残る.
      expect(find.byKey(const Key('public-demo-next-action')), findsOneWidget);
      expect(find.text('案件に提案する'), findsOneWidget);
    });

    testWidgets('ミッションのボタンから開ける', (tester) async {
      await _pump(tester, PublicDemoAggregate.initial(runSeed: 4));
      await _tapMission(tester);
      expect(find.text('佐藤健をどちらの案件へ提案しますか？'), findsOneWidget);
    });

    testWidgets('月を進めるボタンでも開く（やらずに月は進められない）', (tester) async {
      final game = PublicDemoAggregate.initial(runSeed: 4);
      final service = await _pump(tester, game);
      expect(find.textContaining('どちらの案件へ提案しますか？'), findsNothing);

      final cta = find.byKey(const Key('public-demo-monthly-primary-cta'));
      await tester.ensureVisible(cta);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(find.text('佐藤健をどちらの案件へ提案しますか？'), findsOneWidget);
      // 閉じられず、月も進まない.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('佐藤健をどちらの案件へ提案しますか？'), findsOneWidget);
      expect(service.saved.where((a) => a.state.month != 4), isEmpty);
    });

    testWidgets('1人目の面談まで済んでも、2人目の提案は続けて開かない', (tester) async {
      final game = PublicDemoAggregate.initial(runSeed: 4);
      await _pump(tester, game);
      await _tapMission(tester);
      final project = game.projectCandidatesForMonth(4).first;
      await tester.tap(
        find.byKey(Key('public-demo-decision-option-propose:${project.id}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-attend')),
      );
      await tester.pumpAndSettle();
      await _playInterview(tester);
      await tester.tap(find.byKey(const Key('public-demo-interview-close')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(
          const Key('public-demo-decision-sheet-forced-propose-eng-02'),
        ),
        findsNothing,
      );
      expect(find.text('鈴木葵をどちらの案件へ提案しますか？'), findsNothing);
    });
  });
}
