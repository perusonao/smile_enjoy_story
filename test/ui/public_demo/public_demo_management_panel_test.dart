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

  testWidgets('hiring the sales rep commits the aggregate the command '
      'returned', (tester) async {
    final committed = await pump(tester, PublicDemoAggregate.initial());
    expect(find.text('営業担当'), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-hire-sales-rep')));
    expect(committed, hasLength(1));
    expect(committed.single.management.salesRepHiredMonth, 4);
  });

  testWidgets('a 1on1 is offered from May and commits once', (tester) async {
    final may = PublicDemoAggregate.initial().closeApril(
      monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
    );
    final committed = await pump(tester, may);
    await tester.tap(find.byKey(const Key('public-demo-one-on-one-eng-01')));
    expect(committed, hasLength(1));
    expect(committed.single.management.hadOneOnOne('eng-01', 5), isTrue);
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
