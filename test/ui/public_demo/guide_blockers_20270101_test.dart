// Owner承認 2027-01-01: ガイドの迷いどころ3件.
// 1. 同じミッションを繰り返し案内しない.
// 2. 月を進める前に必ず決める判断が残れば、ガイドはそれを案内する.
// 3. 月を進められない理由を、月を進めるボタンの上に出す.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import 'public_demo_forced_decision_test_helpers.dart';

class _Service extends PublicDemoSaveService {
  _Service(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

PublicDemoAggregate _may() => withReturnDayAnswered(
  PublicDemoAggregate.initial().closeApril(
    monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
  ),
)!;

const _renewal = PublicDemoPendingDecision(
  id: 'renewal-x',
  kind: PublicDemoDecisionKind.renewal,
  title: '契約の期限',
  detail: '',
  costLabel: '',
  importance: 30,
);

const _mandatory = PublicDemoPendingDecision(
  id: 'return-day-monthly',
  kind: PublicDemoDecisionKind.returnDay,
  title: '今月の帰社日を決める',
  detail: '',
  costLabel: '',
  importance: 40,
);

PublicDemoGuideHint? _hint(
  PublicDemoAggregate game,
  List<PublicDemoPendingDecision> listed, {
  Set<String> seen = const {},
}) => PublicDemoGuide.hintFor(
  game,
  listed: listed,
  mission: PublicDemoMonthMission(
    title: null,
    done: false,
    decision: listed.first,
    waiting: true,
  ),
  seenTips: seen,
);

Future<void> _pump(
  WidgetTester tester,
  PublicDemoAggregate game, {
  bool forcedSales = false,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting = forcedSales;
  addTearDown(
    () => PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting = false,
  );
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _Service(game),
        guideStore: PublicDemoGuideStore(enabledByDefault: true),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  test('ミッションの案内は、一度開いた種類を繰り返さない', () {
    final game = _may();
    final first = _hint(game, const [_renewal]);
    expect(first?.decisionId, _renewal.id);
    expect(first?.tipKey, 'tip-renewal');
    expect(
      _hint(game, const [_renewal], seen: {'tip-renewal'})?.decisionId,
      isNull,
    );
  });

  test('必ず決める判断があれば、ミッションより先に案内する', () {
    final hint = _hint(_may(), const [_renewal, _mandatory]);
    expect(hint?.decisionId, _mandatory.id);
    expect(hint?.text, contains('月を進められません'));
    expect(hint?.requiredText, contains('今月の必須'));
  });

  testWidgets('必須の判断がカードにない月は、「今月の必須」を光らせて案内する', (tester) async {
    await _pump(tester, _may());
    expect(
      _textOf(tester, 'public-demo-guide-text'),
      contains('光っている「今月の必須」を押してください'),
    );
    expect(
      find.ancestor(
        of: find.byKey(const Key('public-demo-more-decisions')),
        matching: find.byKey(const Key('public-demo-guide-glow')),
      ),
      findsOneWidget,
    );

    // 案内を押すと、その必須の判断が開く.
    await tester.tap(find.byKey(const Key('public-demo-guide-text')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-decision-sheet-story-foundingLoan')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('最初の提案が残る間は、理由を月を進めるボタンの上に出す', (tester) async {
    await _pump(tester, PublicDemoAggregate.initial(), forcedSales: true);
    expect(
      _textOf(tester, 'public-demo-undecided-warning'),
      '佐藤さんの案件提案を済ませてから月を進めます',
    );
    expect(tester.takeException(), isNull);
  });
}
