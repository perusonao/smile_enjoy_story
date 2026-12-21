// 営業採用で画面が白くフェードしたまま戻らなくなった不具合（Owner報告
// 2026-12-20）の回帰テスト.
//
// 原因: 営業の応募者は採否（提示・見送り）を決めると記録から消える。採用面談
// の画面は、結果の画面でも `hiringSubjectFor(id)!` を読んでいたため null で
// 落ち、閉じられない壊れたダイアログがホームの上に残った。
// ここでは、募集 → 面接 → 提示／見送り → 閉じるまでを実際の画面で操作し、
// 例外が出ないこと、閉じたあとにシート・ダイアログ・バリアが残らないことを
// 確かめる。ほかのシート・モーダルも、開閉のあとに何も残らないことを見る.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'queue_test_helpers.dart';

class _Save extends PublicDemoSaveService {
  _Save(this.a);
  final PublicDemoAggregate a;
  @override
  Future<PublicDemoAggregate?> load() async => a;
  @override
  Future<void> save(PublicDemoAggregate x) async {}
  @override
  Future<bool> clear() async => true;
}

PublicDemoAggregate _juneBoard() {
  PublicDemoAggregate? scene;
  for (final seed in [1, 2, 3, 4, 5, 6]) {
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (a) {
        if (scene == null && a.salesRecruitShown && a.state.month == 6) {
          final next = a.recruitSalesJob(paid: true);
          if (next.management.salesApplicant != null) scene = a;
        }
      },
    );
    if (scene != null) break;
  }
  return scene!;
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate a) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _Save(a),
        guideStore: PublicDemoGuideStore(enabledByDefault: true),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 判断の順番待ち（「3/7件目」）は、閉じたあとに自動で出る正しい画面。
/// 「あとで」で閉じられることを確かめながら、最後に何も残らないことを見る.
Future<void> _expectClean(WidgetTester tester, String reason) async {
  for (var i = 0; i < 12; i++) {
    final later = find.text('あとで');
    final queue = find.textContaining('件目');
    if (queue.evaluate().isEmpty || later.evaluate().isEmpty) break;
    await tester.tap(later.first);
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull, reason: reason);
  final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
  expect(nav.canPop(), isFalse, reason: '$reason: 開いたままの画面が残っている');
  expect(
    find.byType(ModalBarrier).evaluate().length,
    1,
    reason: '$reason: バリアが残っている',
  );
}

void main() {
  setUp(() => PublicDemoStage4Rules.randomEventsEnabled = false);
  tearDown(() => PublicDemoStage4Rules.randomEventsEnabled = true);

  testWidgets('営業を募集して応募が来る: シートを閉じたあとに何も残らない（6月）', (tester) async {
    PublicDemoAggregate? scene;
    for (final seed in [1, 2, 3, 4, 5, 6]) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: (a) {
          if (scene == null && a.salesRecruitShown && a.state.month == 6) {
            scene = a;
          }
        },
      );
      if (scene != null) break;
    }
    await _pump(tester, scene!);
    await tester.tap(find.byKey(const Key('public-demo-nav-sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-sales-recruit-entry')));
    await tester.pumpAndSettle();
    expect(find.text('営業職の求人を出すか'), findsWidgets);
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(nav.canPop(), isTrue);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-recruit:salesPaid')),
    );
    await tester.pumpAndSettle();
    await _expectClean(tester, '求人を出したあと');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _expectClean(tester, 'トーストが消えたあと');
  });

  for (final hire in [true, false]) {
    testWidgets('営業の応募者: 面接 → 3問 → ${hire ? '提示' : '見送り'} → 結果を閉じても何も残らない', (
      tester,
    ) async {
      final board = _juneBoard();
      final next = board.recruitSalesJob(paid: true);
      final applicant = next.management.salesApplicant!;
      await _pump(tester, next);
      await openQueuedDecision(tester, title: '営業の${applicant.name}と面接するか');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-interview')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-hiring-view')), findsOneWidget);
      for (var turn = 0; turn < 3; turn++) {
        await tester.tap(
          find.byKey(const Key('public-demo-hiring-approach-0')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('public-demo-hiring-next')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byKey(const Key('public-demo-hiring-to-offer')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(
          Key(
            hire
                ? 'public-demo-hiring-offer-submit'
                : 'public-demo-hiring-offer-decline',
          ),
        ),
      );
      await tester.pumpAndSettle();
      // 結果の画面: 例外が出ず、名前と結果が出る（以前はここで落ちて壊れた
      // ダイアログが残った）.
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('public-demo-hiring-result')),
        findsOneWidget,
      );
      expect(find.textContaining(applicant.name), findsWidgets);
      await tester.tap(find.byKey(const Key('public-demo-hiring-close')));
      await tester.pumpAndSettle();
      await _expectClean(tester, '結果を閉じたあと');
      await tester.tap(find.byKey(const Key('public-demo-nav-sales')));
      await tester.pumpAndSettle();
      await _expectClean(tester, '営業タブを開いたあと');
    });
  }

  testWidgets('途中で面接を中断しても何も残らない', (tester) async {
    final next = _juneBoard().recruitSalesJob(paid: true);
    final applicant = next.management.salesApplicant!;
    await _pump(tester, next);
    await openQueuedDecision(tester, title: '営業の${applicant.name}と面接するか');
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-hiring-close-top')));
    await tester.pumpAndSettle();
    await _expectClean(tester, '中断したあと');
  });

  testWidgets('判断のシート・一覧・確認を開いて閉じても何も残らない', (tester) async {
    final next = _juneBoard().recruitSalesJob(paid: true);
    await _pump(tester, next);
    // 判断の一覧（「判断が○件」）を開いて、戻る.
    await tester.tap(find.byKey(const Key('public-demo-decisions-count')));
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    expect(nav.canPop(), isTrue);
    await nav.maybePop();
    await tester.pumpAndSettle();
    await _expectClean(tester, '判断の一覧を閉じたあと');
    // 営業タブの取引先一覧を開いて、戻る.
    await tester.tap(find.byKey(const Key('public-demo-nav-sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-sales-clients-entry')));
    await tester.pumpAndSettle();
    expect(nav.canPop(), isTrue);
    await nav.maybePop();
    await tester.pumpAndSettle();
    await _expectClean(tester, '取引先一覧を閉じたあと');
  });
}
