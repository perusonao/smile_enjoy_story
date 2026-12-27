// テストプレイ中優先度3件の 360×800 の画面確認.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;

  @override
  Future<bool> clear() async => true;
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('稼ぐ力の数字を押すと内訳が開く（360×800）', (tester) async {
    _phone(tester);
    PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting = false;
    addTearDown(
      () => PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting = true,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(
          saveService: _MemorySaveService(
            PublicDemoAggregate.initial(runSeed: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-earning-breakdown-button')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-earning-sheet')), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-earning-sheet-total')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('案件を選ぶシートに条件との差が出る（360×800）', (tester) async {
    _phone(tester);
    final a = PublicDemoAggregate.initial(runSeed: 1);
    final spec = PublicDemoSalesDecisions.employeeProposeSpec(
      a,
      a.workflow.engineers.first.id,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPublicDemoDecisionSheet(context, spec),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) => w.key.toString().contains('public-demo-decision-chance-note-'),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });
}
