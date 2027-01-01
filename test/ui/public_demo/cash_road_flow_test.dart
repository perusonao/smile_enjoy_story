// 序盤の資金繰り「お金の道」（5年・10年テストプレイ 2026-12-21）:
// 参画決定→稼働・売上→入金の順と月、5月の創業融資の札、待機の人件費が
// ホームに出る。数字は新しく作らず、既存の見込みを読むだけ。360×800 でスクロールなし.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_cash_road.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_money_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_forced_decision_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async =>
      withReturnDayAnswered(_aggregate);

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

PublicDemoAggregate _botMonth(int seed, int month) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) captured ??= aggregate;
    },
  );
  return captured!;
}

final _boundaryKey = GlobalKey();
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];
const _outDir = 'docs/reports/screenshots/cash_road';

bool get _shots => Platform.environment['SES_CASH_ROAD_SCREENSHOTS'] == '1';

Future<void> _loadFont() async {
  final path = _fontPaths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return;
  final bytes = File(path).readAsBytesSync();
  for (final family in [SesTheme.fontFamily, 'Roboto']) {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/opt/fl/sdk';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await loader.load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (!_shots) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundaryKey),
  );
  final bytes = await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  final dir = Directory(_outDir)..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      builder: (context, child) =>
          RepaintBoundary(key: _boundaryKey, child: child),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

void main() {
  testWidgets('4月: 今月決める道（決定→稼働→入金）・5月の融資・待機の人件費', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final game = _botMonth(3, 4);
    final data = PublicDemoCashRoadData.of(game)!;
    expect(
      [for (final s in data.stations) s.step],
      [
        PublicDemoRoadStep.decide,
        PublicDemoRoadStep.work,
        PublicDemoRoadStep.pay,
      ],
    );
    // 決定は今月、稼働・売上は来月、入金は再来月末.
    expect([for (final s in data.stations) s.month], [4, 5, 6]);
    expect(data.stations.first.mark, PublicDemoRoadMark.now);
    // 月末の現金は上部バー（内訳シート）の見込みと同じ。決まった人がいなければ
    // 入金は0で、現金は減り続ける.
    expect(data.stations.first.monthEndCash, game.moneyOutlook!.closingCash);
    expect(data.stations[2].amount, 0);
    expect(
      data.stations[2].monthEndCash,
      lessThan(data.stations[1].monthEndCash),
    );
    expect(data.loan, PublicDemoRoadLoan.undecided);
    // 待機の人件費は、既存の人件費（給与×1.15）の合計.
    final waitingFaces = PublicDemoFrameDisplay.facesOf(game).where(
      (f) =>
          f.workState == PublicDemoFaceState.waiting ||
          f.state == PublicDemoFaceState.danger,
    );
    expect(data.waitingCount, waitingFaces.length);
    expect(
      data.waitingLabor,
      waitingFaces.fold<int>(
        0,
        (sum, f) =>
            sum + PublicDemoFrameDisplay.laborCostOf(game, f.engineerId),
      ),
    );

    await _pump(tester, game);
    expect(find.byKey(const Key('public-demo-cash-road')), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('public-demo-cash-road-step-$i')), findsOneWidget);
    }
    expect(find.text('参画を決める'), findsOneWidget);
    expect(find.text('稼働・売上'), findsOneWidget);
    expect(find.text('入金'), findsOneWidget);
    expect(find.textContaining('4月・今ここ'), findsOneWidget);
    expect(find.text('5月'), findsOneWidget);
    expect(find.text('6月末'), findsOneWidget);
    expect(find.byKey(const Key('public-demo-cash-road-loan')), findsOneWidget);
    expect(find.textContaining('5月 創業融資300万円を決める'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-cash-road-waiting')),
      findsOneWidget,
    );
    expect(find.textContaining('人件費−'), findsOneWidget);
    expect(
      _scrollExtents(tester).every((e) => e == 0),
      isTrue,
      reason: '360×800 でスクロールなし',
    );
    expect(tester.takeException(), isNull);
    await _shot(tester, 'm4_home');

    // 押すと内訳シート.
    await tester.tap(find.byKey(const Key('public-demo-cash-road')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-money-sheet')), findsOneWidget);
    expect(find.byType(PublicDemoMoneyBreakdown), findsOneWidget);
  });

  testWidgets('5月: 稼働・売上が今ここ。入金は来月末（金額つき）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final game = _botMonth(3, 5);
    final data = PublicDemoCashRoadData.of(game)!;
    expect(
      [for (final s in data.stations) s.step],
      [PublicDemoRoadStep.work, PublicDemoRoadStep.pay, PublicDemoRoadStep.pay],
    );
    expect([for (final s in data.stations) s.month], [5, 6, 7]);
    expect(data.stations.first.mark, PublicDemoRoadMark.now);
    // 来月末の入金は確定した今月の請求.
    expect(data.stations[1].amount, game.moneyOutlook!.incomeNextMonth);
    expect(data.stations[1].amount, greaterThan(0));
    // この盤面は5月のはじめに借りている（判断ではなく直接借りた）. 借りたあとは
    // 「決める」の案内を出さない（2026-12-22）.
    expect(game.state.foundingLoanTaken, isTrue);
    expect(data.loan, PublicDemoRoadLoan.taken);

    await _pump(tester, game);
    expect(find.byKey(const Key('public-demo-cash-road')), findsOneWidget);
    expect(find.textContaining('5月・今ここ'), findsOneWidget);
    expect(find.textContaining('創業融資300万円を決める'), findsNothing);
    expect(find.textContaining('創業融資 借りた'), findsOneWidget);
    expect(_scrollExtents(tester).every((e) => e == 0), isTrue);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'm5_home');
  });

  testWidgets('5月: 創業融資を借りたあとは「決める」の案内を出さない（会計タブで借りても）', (tester) async {
    final game = _botMonth(3, 5).takeFoundingLoan();
    expect(game.state.foundingLoanTaken, isTrue);
    expect(PublicDemoCashRoadData.of(game)!.loan, PublicDemoRoadLoan.taken);
    await _pump(tester, game);
    expect(find.textContaining('創業融資300万円を決める'), findsNothing);
    expect(find.textContaining('創業融資 借りた'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('6月: 最初の入金の月。融資の札は出ない', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final game = _botMonth(3, 6);
    final data = PublicDemoCashRoadData.of(game)!;
    expect(data.stations.first.step, PublicDemoRoadStep.pay);
    expect(data.stations.first.mark, PublicDemoRoadMark.now);
    expect(data.stations.first.amount, game.moneyOutlook!.incomeThisMonth);
    expect(data.loan, isNull);

    await _pump(tester, game);
    expect(find.byKey(const Key('public-demo-cash-road')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-cash-road-loan')), findsNothing);
    expect(_scrollExtents(tester).every((e) => e == 0), isTrue);
    expect(tester.takeException(), isNull);
    await _shot(tester, 'm6_home');
  });

  testWidgets('7月以降は出ない（最初の入金のあと）', (tester) async {
    for (final month in [7, 9, 12]) {
      final game = _botMonth(3, month);
      expect(PublicDemoCashRoadData.of(game), isNull, reason: '$month月');
    }
    await _pump(tester, _botMonth(3, 7));
    expect(find.byKey(const Key('public-demo-cash-road')), findsNothing);
    expect(_scrollExtents(tester).every((e) => e == 0), isTrue);
  });

  testWidgets('読み上げ: 駅・今ここ・融資・待機を1文にまとめる', (tester) async {
    final label = PublicDemoCashRoadData.of(_botMonth(3, 4))!.semanticLabel;
    expect(label, contains('4月参画を決める（今ここ）'));
    expect(label, contains('6月末入金'));
    expect(label, contains('5月は創業融資300万円を決める月'));
    expect(label, contains('待機'));
  });
}
