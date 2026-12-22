import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_in_house.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_in_house_card.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_in_house_sheet.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

/// 自社開発の画面（Owner決定 2026-12-21）: 360×800で、テーマ3つ・担当の選択・
/// 成功率（高/中/低＋理由）・開発費・開発中の手応えと撤退を確認する.
PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  for (var seed = 0; seed < 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.redesign[1],
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene');
}

void _size(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<List<PublicDemoAggregate>> _pump(
  WidgetTester tester,
  PublicDemoAggregate game,
) async {
  _size(tester);
  final commits = <PublicDemoAggregate>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemoInHouseSheet(game: game, onCommit: commits.add),
    ),
  );
  await tester.pumpAndSettle();
  return commits;
}

void _expectNoScroll(WidgetTester tester, Finder list) {
  final state = tester.state<ScrollableState>(
    find.descendant(of: list, matching: find.byType(Scrollable)).first,
  );
  expect(state.position.maxScrollExtent, 0);
}

void main() {
  late PublicDemoAggregate game;

  setUpAll(() {
    game = _scene(
      (a) =>
          a.state.month >= 16 &&
          a.state.month <= 20 &&
          a.inHouseUnlocked &&
          a.inHouseCandidateIds.isNotEmpty &&
          a.inHouseCandidateIds.length <= 3 &&
          a.state.cash > 3000000,
    );
  });

  testWidgets('開始画面: テーマ3つ・担当の選択・成功率・費用が360×800に収まる', (tester) async {
    await _pump(tester, game);
    for (final theme in PublicDemoInHouseTheme.values) {
      expect(
        find.byKey(Key('public-demo-in-house-theme-${theme.name}')),
        findsOneWidget,
      );
    }
    expect(
      find.byKey(const Key('public-demo-in-house-outlook')),
      findsOneWidget,
    );
    expect(find.textContaining('担当を選ぶと'), findsOneWidget);
    // 担当を選ぶまでは始められない.
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('public-demo-in-house-start')),
          )
          .onPressed,
      isNull,
    );
    final id = game.inHouseCandidateIds.first;
    await tester.tap(find.byKey(Key('public-demo-in-house-candidate-$id')));
    await tester.pump();
    // 成功率は、3つのテーマそれぞれに 高/中/低 で出て、理由が1行ある.
    for (final theme in PublicDemoInHouseTheme.values) {
      expect(
        find.byKey(Key('public-demo-in-house-odds-${theme.name}')),
        findsOneWidget,
      );
    }
    final outlook = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('public-demo-in-house-outlook')),
        matching: find.byType(Text),
      ),
    );
    expect(outlook.data, matches(r'^成功率 [高中低]：'));
    expect(
      find.byKey(const Key('public-demo-in-house-summary')),
      findsOneWidget,
    );
    expect(find.textContaining('参画に出せません'), findsWidgets);
    // 少人数の候補なら、リストもスクロールなし.
    _expectNoScroll(
      tester,
      find.byKey(const Key('public-demo-in-house-candidates')),
    );
    expect(tester.takeException(), isNull);
    // 画面の外にはみ出さない（始めるボタンが見える）.
    final bottom = tester.getBottomLeft(
      find.byKey(const Key('public-demo-in-house-start')),
    );
    expect(bottom.dy, lessThanOrEqualTo(800));
  });

  testWidgets('担当は3名まで。始めると開発中の画面になり、撤退は翌月から', (tester) async {
    final commits = await _pump(tester, game);
    final id = game.inHouseCandidateIds.first;
    await tester.tap(find.byKey(Key('public-demo-in-house-candidate-$id')));
    await tester.pump();
    await tester.tap(
      find.byKey(const Key('public-demo-in-house-theme-mobileApp')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('public-demo-in-house-start')));
    await tester.pumpAndSettle();
    expect(commits, hasLength(1));
    expect(
      commits.single.inHouseCurrent!.theme,
      PublicDemoInHouseTheme.mobileApp,
    );
    expect(commits.single.isInHouseDeveloper(id), isTrue);
    // 開発中の画面.
    expect(
      find.byKey(const Key('public-demo-in-house-progress')),
      findsOneWidget,
    );
    expect(find.textContaining('開発 0 / 6 か月'), findsOneWidget);
    expect(find.byKey(const Key('public-demo-in-house-feels')), findsOneWidget);
    // 始めた月は撤退できない.
    expect(
      tester
          .widget<OutlinedButton>(
            find.byKey(const Key('public-demo-in-house-withdraw')),
          )
          .onPressed,
      isNull,
    );
    expect(
      find.byKey(const Key('public-demo-in-house-withdraw-blocker')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('開発中: 手応えが並び、撤退の確認を経て待機に戻る', (tester) async {
    final id = game.inHouseCandidateIds.first;
    var running = game.startInHouse(PublicDemoInHouseTheme.aiService, [id]);
    running = running.closeMonthAsPlayed();
    if (running.state.isCloseBlocked) return;
    final commits = await _pump(tester, running);
    expect(find.textContaining('開発 1 / 6 か月'), findsOneWidget);
    expect(find.textContaining('手応え'), findsWidgets);
    final withdraw = tester.widget<OutlinedButton>(
      find.byKey(const Key('public-demo-in-house-withdraw')),
    );
    expect(withdraw.onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('public-demo-in-house-withdraw')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-in-house-withdraw-dialog')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('public-demo-in-house-withdraw-ok')));
    await tester.pumpAndSettle();
    expect(commits, hasLength(1));
    expect(commits.single.inHouseCurrent, isNull);
    expect(commits.single.isInHouseDeveloper(id), isFalse);
    // 撤退したあとは、開始画面に戻り、前回の結果が出る.
    expect(
      find.byKey(const Key('public-demo-in-house-latest')),
      findsOneWidget,
    );
    expect(find.textContaining('撤退'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('開かない間は、理由だけが出る', (tester) async {
    final first = PublicDemoAggregate.start(
      runSeed: 3,
      playMode: PublicDemoPlayMode.fixedYears(2),
    );
    await _pump(tester, first);
    expect(find.byKey(const Key('public-demo-in-house-lock')), findsOneWidget);
    expect(find.textContaining('2年目から、またはエンジニア8名以上で使える'), findsOneWidget);
  });

  testWidgets('入口のカード: 開く条件・開発中・前回の結果が出る', (tester) async {
    _size(tester);
    Future<void> show(PublicDemoAggregate a) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(12),
              child: PublicDemoInHouseCard(aggregate: a, onOpen: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final first = PublicDemoAggregate.start(
      runSeed: 3,
      playMode: PublicDemoPlayMode.fixedYears(2),
    );
    await show(first);
    expect(find.textContaining('2年目から、またはエンジニア8名以上で使える'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-in-house-card-open')),
      findsNothing,
    );

    await show(game);
    expect(
      find.byKey(const Key('public-demo-in-house-card-open')),
      findsOneWidget,
    );
    expect(find.text('自社開発を始める'), findsOneWidget);

    final running = game.startInHouse(PublicDemoInHouseTheme.aiService, [
      game.inHouseCandidateIds.first,
    ]);
    await show(running);
    expect(find.textContaining('開発中 0/6か月'), findsOneWidget);
    expect(find.text('進み具合を見る'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
