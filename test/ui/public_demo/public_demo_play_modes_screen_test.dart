// 製品版3モード（Owner決定 2026-12-18）: 遊び方の選択と、2年目からの画面.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate? _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

Future<void> _pump(
  WidgetTester tester, {
  PublicDemoAggregate? saved,
  bool modeSelect = true,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(saved),
        modeSelect: modeSelect,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

PublicDemoAggregate _atMonth(PublicDemoPlayMode mode, int month) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    0,
    PublicDemoStrategyPolicy.standard,
    playMode: mode,
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) found ??= aggregate;
    },
  );
  return found!;
}

void main() {
  testWidgets('新しく始めると遊び方を選ぶ（360×800でスクロールなし）', (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('public-demo-mode-select')), findsOneWidget);
    // 低い画面向けのスクロールはあるが、360×800 では動かない.
    expect(
      tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position
          .maxScrollExtent,
      0,
    );
    for (final key in [
      'public-demo-mode-fixed-1',
      'public-demo-mode-fixed-2',
      'public-demo-mode-fixed-3',
      'public-demo-mode-goal-entry',
      'public-demo-mode-goal-main',
      'public-demo-mode-goal-challenge',
      'public-demo-mode-bankruptcy-start',
    ]) {
      final finder = find.byKey(Key(key));
      expect(finder, findsOneWidget, reason: key);
      expect(
        tester.getRect(finder).bottom,
        lessThanOrEqualTo(800),
        reason: key,
      );
    }
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('public-demo-mode-fixed-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-mode-select')), findsNothing);
    expect(find.textContaining('1年目・1/12か月目'), findsOneWidget);
  });

  testWidgets('体験版（既定）は選ぶ画面を出さない', (tester) async {
    await _pump(tester, modeSelect: false);
    expect(find.byKey(const Key('public-demo-mode-select')), findsNothing);
    expect(find.textContaining('年目・'), findsNothing);
  });

  testWidgets('続きから始めるときは選ぶ画面を出さない', (tester) async {
    await _pump(
      tester,
      saved: PublicDemoAggregate.start(
        playMode: PublicDemoPlayMode.untilBankruptcy(),
      ),
    );
    expect(find.byKey(const Key('public-demo-mode-select')), findsNothing);
    expect(find.textContaining('1年目・1/12か月目'), findsOneWidget);
  });

  testWidgets('1年目の3月は「2年目へ」、最後の年の3月は「2年目を完了」', (tester) async {
    final mode = PublicDemoPlayMode.fixedYears(2);
    await _pump(tester, saved: _atMonth(mode, 15));
    expect(find.textContaining('1年目・12/12か月目'), findsOneWidget);
    expect(find.textContaining('3月を終了して2年目へ'), findsWidgets);

    await _pump(tester, saved: _atMonth(mode, 27));
    expect(find.textContaining('2年目・12/12か月目'), findsOneWidget);
    expect(find.textContaining('3月を終了して2年目を完了'), findsWidgets);
  });
}
