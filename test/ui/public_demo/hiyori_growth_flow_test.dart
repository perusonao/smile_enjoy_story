// 佐倉ひよりの成長（Owner決定 2026-12-20）: 1年目の途中に出る進路の強制
// イベント。3つのどれかを選ぶまで月は進まず、選ぶと進路が決まる。360×800.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiyori.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_hiyori_decisions.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

PublicDemoAggregate _scene() {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null && a.hiyoriOfferOpen) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

Finder _sheet() =>
    find.byKey(const Key('public-demo-decision-sheet-hiyori-path'));
Finder _option(String id) => find.byKey(Key('public-demo-decision-option-$id'));

void main() {
  setUp(() => PublicDemoHiyoriDecisions.enabledForTesting = true);
  tearDown(() => PublicDemoHiyoriDecisions.enabledForTesting = false);

  test('進路のイベントは強制で、選ぶまで月を進められない判断に並ぶ', () {
    final game = _scene();
    final forced = PublicDemoDecisions.forcedOf(game);
    expect(
      forced.where((d) => d.kind == PublicDemoDecisionKind.hiyoriPath),
      isNotEmpty,
    );
    // 選んだあとは並ばない.
    final chosen = game.chooseHiyoriPath(PublicDemoHiyoriPath.sales);
    expect(
      PublicDemoDecisions.forcedOf(
        chosen,
      ).where((d) => d.kind == PublicDemoDecisionKind.hiyoriPath),
      isEmpty,
    );
  });

  testWidgets('進路のシート: 3つの進路が並び、強制で閉じられず、選ぶと決まる（360×800）', (tester) async {
    final game = _scene();
    final pending = PublicDemoHiyoriDecisions.pending(game)!;
    final spec = PublicDemoHiyoriDecisions.specFor(game, pending);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    String? picked;
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                key: const Key('open'),
                onPressed: () async {
                  picked = await showPublicDemoDecisionSheet(
                    context,
                    spec,
                    forced: true,
                  );
                },
                child: const Text('開く'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    expect(_sheet(), findsOneWidget);
    for (final path in PublicDemoHiyoriPath.values) {
      expect(_option('path:${path.key}'), findsOneWidget);
    }
    // 外を押しても閉じられない（強制）.
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();
    expect(_sheet(), findsOneWidget);
    expect(picked, isNull);
    await tester.tap(_option('path:manager'));
    await tester.pumpAndSettle();
    expect(picked, 'path:manager');
    final result = PublicDemoHiyoriDecisions.apply(game, picked!);
    expect(result.aggregate.hiyori.path, PublicDemoHiyoriPath.manager);
    expect(tester.takeException(), isNull);
  });
}
