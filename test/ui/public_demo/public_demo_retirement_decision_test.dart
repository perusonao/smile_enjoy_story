// 定年・再雇用（Owner承認）: 60歳の人がいる月は、答えるまで月が進まない.
// 判断シートに再雇用と退職の金額が並び、選ぶと記録される. 360×800.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_retirement.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import 'public_demo_forced_decision_test_helpers.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => withReturnDayAnswered(aggregate);

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;

  @override
  Future<bool> clear() async => true;
}

void main() {
  setUp(() => PublicDemoRetirementRules.ageShiftForTesting = 33);
  tearDown(() => PublicDemoRetirementRules.ageShiftForTesting = 0);

  testWidgets('60歳の人は、再雇用か退職かを選ぶまで月が進まない', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    final service = _MemorySaveService(PublicDemoAggregate.start(runSeed: 1));
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(saveService: service),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('public-demo-monthly-primary-cta')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-decision-sheet-retirement-eng-01')),
      findsOneWidget,
    );
    expect(service.aggregate.state.month, 4);
    expect(find.textContaining('30万円→21万円'), findsWidgets);
    expect(find.textContaining('退職金30万円'), findsWidgets);

    final reemploy = find.byKey(
      const Key('public-demo-decision-option-reemploy'),
    );
    await tester.ensureVisible(reemploy);
    await tester.pumpAndSettle();
    await tester.tap(reemploy);
    await tester.pumpAndSettle();
    expect(
      service.aggregate.management.retirements['eng-01']!.reemployed,
      isTrue,
    );
    expect(service.aggregate.state.month, 4);
    expect(tester.takeException(), isNull);
  });
}
