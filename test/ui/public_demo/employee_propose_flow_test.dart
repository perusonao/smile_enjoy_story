// 社員詳細からの提案導線（Owner決定 2026-12-21）: 待機社員の詳細に提案ボタンを
// 置き、取引先枠が満員の理由をその場で明示する. 360×800 でスクロールなし.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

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

PublicDemoAggregate _satoOrdered() {
  for (var seed = 1; seed < 60; seed++) {
    final a = PublicDemoAggregate.initial(runSeed: seed)
        .startSkillSheetReview('eng-01')
        .beginSelling('eng-01')
        .proposeMatch(engineerId: 'eng-01', projectId: 'project-4-12')
        .introduceProject('eng-01')
        .recordEngineerInterviewResult(
          engineerId: 'eng-01',
          type: PublicDemoInterviewType.partner,
        )
        .recordEngineerInterviewResult(
          engineerId: 'eng-01',
          type: PublicDemoInterviewType.client,
        );
    if (a.workflow.engineers.firstWhere((e) => e.id == 'eng-01').stage ==
        PublicDemoSalesStage.clientInterviewPassed) {
      return a.recordOrder('eng-01');
    }
  }
  throw StateError('no seed');
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _Save(game),
        guideStore: PublicDemoGuideStore(enabledByDefault: false),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openEmployee(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('public-demo-employee-card-$id')));
  await tester.pumpAndSettle();
}

List<double> _extents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState s
        when s.position.axis == Axis.vertical && s.position.hasContentDimensions)
      s.position.maxScrollExtent,
];

/// 待機中の人がいて、出せる案件が取引先枠の満員だけで1件もない盤面.
({PublicDemoAggregate game, String id}) _fullBoard() {
  for (var seed = 0; seed < 60; seed++) {
    ({PublicDemoAggregate game, String id})? found;
    void look(PublicDemoAggregate a) {
      if (found != null) return;
      for (final e in PublicDemoSalesDecisions.idleEngineers(a)) {
        final o = PublicDemoSalesDecisions.idleProposalOutlook(a, e.id);
        if (o.project == null &&
            (o.blocked ?? '').contains('枠が埋まっている') &&
            !a.state.fiscalYearCompleted) {
          found = (game: a, id: e.id);
          return;
        }
      }
    }

    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: look,
      onStep: look,
    );
    if (found != null) return found!;
  }
  fail('取引先枠が満員で出せない盤面が見つからない');
}

void main() {
  testWidgets('待機中の社員詳細に提案ボタンがあり、押すと案件を選べる', (tester) async {
    final game = PublicDemoAggregate.initial(runSeed: 7);
    await _pump(tester, game);
    await _openEmployee(tester, 'eng-01');
    final option = find.byKey(const Key('public-demo-decision-option-propose'));
    expect(option, findsOneWidget);
    expect(find.text('案件を提案する'), findsOneWidget);
    expect(_extents(tester).every((e) => e == 0), isTrue, reason: '詳細');
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-decision-sheet-employee-propose-eng-01')),
      findsOneWidget,
    );
    expect(find.textContaining('提案する案件を選ぶ'), findsOneWidget);
    expect(_extents(tester).every((e) => e == 0), isTrue, reason: '案件選択');
    // 案件を選ぶと、ふだんの提案の流れ（スキルシートの出し方）へ.
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'public-demo-decision-option-project:',
            ),
      ).first,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-decision-sheet-employee-propose-eng-01')),
      findsNothing,
    );
  });

  test('取引先枠が満員だと、誰で埋まっているか・枠の決まり方・空く条件を言う', () {
    final (:game, :id) = _fullBoard();
    final outlook = PublicDemoSalesDecisions.idleProposalOutlook(game, id);
    expect(outlook.project, isNull);
    final blocked = outlook.blocked!;
    expect(blocked, contains('枠が埋まっている'));
    expect(blocked, contains('同時'));
    expect(blocked, contains('契約が終わるか'));
  });

  testWidgets('満員で出せない待機社員は、提案ボタンの下にその場で満員の理由が出る', (tester) async {
    final (:game, :id) = _fullBoard();
    await _pump(tester, game);
    await _openEmployee(tester, id);
    final text = find.byKey(const Key('public-demo-decision-demerit-propose'));
    expect(text, findsOneWidget);
    final shown = (tester.widget(text) as Text).data ?? '';
    expect(shown, contains('枠が埋まっている'));
    expect(_extents(tester).every((e) => e == 0), isTrue, reason: '満員の詳細 ${_extents(tester)} $shown');
  });
}
