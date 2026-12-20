// 業界ニュース（Owner決定 2026-12-20）: ホームの常駐1行と詳細・対応。360×800。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_industry_news.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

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

const _size = Size(360, 800);

Future<_MemorySaveService> _pump(
  WidgetTester tester,
  PublicDemoAggregate game,
) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  final service = _MemorySaveService(game);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  for (var seed = 0; seed < 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

bool _respondable(PublicDemoAggregate a) {
  final item = a.newsThisMonth;
  return item != null &&
      item.kind.canRespond &&
      a.newsResponseBlockReason(item) == null;
}

void main() {
  testWidgets('5月以降: ホームに今のニュース・影響・あと何か月が1行で出て、スクロールしない', (tester) async {
    final game = _scene((a) => a.newsThisMonth != null && a.state.month >= 6);
    final item = game.newsThisMonth!;
    await _pump(tester, game);
    expect(find.byKey(const Key('public-demo-news-strip')), findsOneWidget);
    final text = tester.widget<Text>(
      find.byKey(const Key('public-demo-news-strip-text')),
    );
    expect(text.data, contains(item.kind.short));
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-news-strip-left')))
          .data,
      anyOf('あと${item.kind.duration}か月', '今月まで'),
    );
    // 1行（高さは1行ぶん）で、画面が縦にスクロールしない.
    final height = tester.getSize(
      find.byKey(const Key('public-demo-news-strip')),
    );
    expect(height.height, lessThan(50));
    expect(_scrollExtents(tester).every((e) => e == 0), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('4月: ニュースはまだなく、案内の1行が出てもスクロールしない', (tester) async {
    final game = _scene((a) => a.state.month == 4);
    await _pump(tester, game);
    expect(find.text(PublicDemoIndustryNews.notYetLine), findsOneWidget);
    expect(_scrollExtents(tester).every((e) => e == 0), isTrue);
  });

  testWidgets('押すと詳細が開き、悪いニュースは対応でき、セーブに残る', (tester) async {
    final game = _scene(_respondable);
    final item = game.newsThisMonth!;
    final service = await _pump(tester, game);
    await tester.tap(find.byKey(const Key('public-demo-news-strip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-news-sheet')), findsOneWidget);
    expect(find.text(item.kind.title), findsOneWidget);
    expect(find.textContaining('あと'), findsWidgets);
    // 詳細も360×800に収まる.
    expect(tester.takeException(), isNull);
    final respond = find.byKey(
      Key('public-demo-news-respond-${item.startMonth}'),
    );
    expect(respond, findsOneWidget);
    expect(find.textContaining('行動1回'), findsOneWidget);
    await tester.tap(respond);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-news-sheet')), findsNothing);
    expect(service.aggregate.newsLog.hasResponded(item.startMonth), isTrue);
    expect(find.textContaining('対応済み'), findsWidgets);
    expect(_scrollExtents(tester).every((e) => e == 0), isTrue);
  });

  testWidgets('良いニュースの詳細には対応のボタンがない', (tester) async {
    final game = _scene(
      (a) =>
          a.newsThisMonth != null &&
          !a.newsThisMonth!.kind.isBad &&
          a.state.month >= 6,
    );
    final item = game.newsThisMonth!;
    await _pump(tester, game);
    await tester.tap(find.byKey(const Key('public-demo-news-strip')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-news-sheet')), findsOneWidget);
    expect(
      find.byKey(Key('public-demo-news-respond-${item.startMonth}')),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('public-demo-news-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-news-sheet')), findsNothing);
  });
}
