import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_management_panel.dart';

/// 再設計 第2段階: the compact 経営判断 panel only calls the aggregate's
/// own commands and hands the result back.
void main() {
  Future<List<PublicDemoAggregate>> pump(
    WidgetTester tester,
    PublicDemoAggregate aggregate,
  ) async {
    final committed = <PublicDemoAggregate>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PublicDemoManagementPanel(
              aggregate: aggregate,
              onCommit: committed.add,
            ),
          ),
        ),
      ),
    );
    return committed;
  }

  // 2026-12-17: 営業担当は初月から雇えない。経営パネルには採用ボタンを
  // 置かず、応募者は判断シート（面接→採用の提示）で雇う.
  testWidgets('the sales rep block explains how a rep is hired and has no '
      'hire button', (tester) async {
    final committed = await pump(tester, PublicDemoAggregate.initial());
    expect(find.text('営業担当'), findsOneWidget);
    expect(find.textContaining('営業職の求人を出すと応募が来ることがある'), findsOneWidget);
    expect(find.byKey(const Key('public-demo-hire-sales-rep')), findsNothing);
    expect(committed, isEmpty);
  });

  testWidgets('a 1on1 is offered from May and commits once', (tester) async {
    final may = PublicDemoAggregate.initial().closeApril(
      monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
    );
    final committed = await pump(tester, may);
    await tester.tap(find.byKey(const Key('public-demo-one-on-one-eng-01')));
    await tester.pumpAndSettle();
    // 1on1ミニゲーム（2026-12-19）: 画面を開いただけでは何も確定しない.
    expect(committed, isEmpty);
    expect(find.byKey(const Key('public-demo-oneonone-view')), findsOneWidget);
    // 最初の質問に答えたときに1回だけ確定（行動1）し、そのあとも答えるたびに渡る.
    await tester.tap(find.byKey(const Key('public-demo-oneonone-approach-0')));
    await tester.pumpAndSettle();
    expect(committed, hasLength(1));
    expect(committed.single.management.hadOneOnOne('eng-01', 5), isTrue);
    expect(committed.single.oneOnOnePending('eng-01'), isTrue);
  });

  testWidgets('lead and team projects are listed with why they cannot be '
      'proposed yet', (tester) async {
    await pump(tester, PublicDemoAggregate.initial());
    expect(find.textContaining('リード案件'), findsWidgets);
    expect(find.textContaining('チーム案件'), findsWidgets);
    final propose = tester.widget<TextButton>(
      find.byKey(const Key('public-demo-propose-team')),
    );
    expect(propose.onPressed, isNull);
  });
}
