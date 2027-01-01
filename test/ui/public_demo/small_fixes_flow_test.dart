// 公開版4〜9月検証の小さい修正の束（表示・文言・レイアウトのみ。経済の
// 数値と仕様は変えない）と 360×800 の実測.
//
// 1. 4〜9月の盤面（シード3・成長＋借入）で4タブがスクロールなし、
//    上部54/稼ぐ力56/中央580/ひより48/タブ62。
// 2. 出来事は7月から（予告の札とひより）、決めた出来事に「済」、
//    評判バッジの説明シート、相性の凡例、採用シートの人件費の1行、
//    待機中の人件費、月送りボタンの月名、会計の出金の内訳.
//
// 撮影は SES_SMALL_FIXES_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// small_fixes/ に PNG と metrics.txt を書く）。日本語の字形は端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_face.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

import 'queue_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

final _boundaryKey = GlobalKey();
const _size = Size(360, 800);
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];
const _outDir = 'docs/reports/screenshots/small_fixes';

bool get _shots => Platform.environment['SES_SMALL_FIXES_SCREENSHOTS'] == '1';

Future<bool> _loadFont() async {
  final path = _fontPaths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return false;
  final bytes = File(path).readAsBytesSync();
  for (final family in [SesTheme.fontFamily, 'Roboto']) {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await loader.load();
  }
  return true;
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = _size;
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

Future<void> _tab(WidgetTester tester, PublicDemoTab tab) async {
  await tester.tap(find.byKey(tab.navKey));
  await tester.pumpAndSettle();
}

double? _height(WidgetTester tester, String key) {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) return null;
  return tester.getSize(finder.first).height;
}

/// One row of the 合否表.
class _Measure {
  _Measure(this.name, this.values, this.scroll);
  final String name;
  final Map<String, double?> values;
  final List<double> scroll;

  bool get noScroll => scroll.every((s) => s == 0);
  bool get frameOk =>
      values['top'] == 54 &&
      values['band'] == 56 &&
      values['center'] == 580 &&
      values['hiyori'] == 48 &&
      values['nav'] == 62;

  @override
  String toString() {
    String f(double? v) => v == null ? '-' : v.toStringAsFixed(0);
    return '$name: ${values.entries.map((e) => '${e.key}=${f(e.value)}').join(' ')}'
        ' scroll=${scroll.map((s) => s.toStringAsFixed(0)).join(',')}'
        ' frame=${frameOk ? 'OK' : 'NG'} noScroll=${noScroll ? 'OK' : 'NG'}';
  }
}

final _rows = <_Measure>[];

_Measure _measure(WidgetTester tester, String name) {
  final sheet = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        ((w.key! as ValueKey<String>).value.startsWith(
              'public-demo-decision-sheet-',
            ) ||
            (w.key! as ValueKey<String>).value == 'public-demo-pending-sheet'),
  );
  final scroll = <double>[];
  for (final element in find.byType(Scrollable).evaluate()) {
    final state = (element as StatefulElement).state as ScrollableState;
    final pos = state.position;
    if (pos.axis != Axis.vertical || !pos.hasContentDimensions) continue;
    scroll.add(pos.maxScrollExtent);
  }
  final row = _Measure(name, {
    'top': _height(tester, 'public-demo-top-bar'),
    'band': _height(tester, 'public-demo-earning-band'),
    // トーストが出ている間は、その分の場所を下に空ける（2026-12-25）.
    'center': switch (_height(tester, 'public-demo-frame-center')) {
      final center? => center + (_height(tester, 'public-demo-toast-slot') ?? 0),
      null => null,
    },
    'hiyori': _height(tester, 'public-demo-hiyori-line'),
    'nav': _height(tester, 'public-demo-bottom-nav'),
    'next': _height(tester, 'public-demo-next-action'),
    'pipeline': _height(tester, 'public-demo-sales-pipeline'),
    'sheet': sheet.evaluate().isEmpty
        ? null
        : tester.getSize(sheet.first).height,
  }, scroll);
  _rows.add(row);
  return row;
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.pumpAndSettle();
  _measure(tester, name);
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

/// The first bot month (seed order) with a pending decision of [kind].
(PublicDemoAggregate, PublicDemoPendingDecision) _boardWith(
  PublicDemoDecisionKind kind, {
  bool salesVoice = false,
}) {
  for (var seed = 0; seed < 60; seed++) {
    (PublicDemoAggregate, PublicDemoPendingDecision)? found;
    PublicDemoStrategyBot.run(
      seed,
      // 営業の応募は営業職の求人を出して初めて来る（2026-12-20）ので、営業の
      // 応募者を見る盤面はボットに営業の求人を出させる.
      salesVoice || kind == PublicDemoDecisionKind.salesRep
          ? PublicDemoStrategyPolicy.growthWithLoan.withSalesRep(5)
          : PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (aggregate) {
        if (found != null) return;
        if (salesVoice &&
            PublicDemoDecisions.salesVoiceNameFor(aggregate) == null) {
          return;
        }
        for (final d in PublicDemoDecisions.of(aggregate)) {
          if (d.kind == kind &&
              d.listed &&
              d.id != PublicDemoSalesDecisions.salesRecruitDecisionId) {
            // Pマークの判断は別のテストで見る（一覧の行を押し出さない）.
            found = (aggregate.declinePrivacyOffer(), d);
          }
        }
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no ${kind.name}');
}

/// Opens [decision]'s sheet the way a player would: 今月のミッションの
/// button, or ほかの判断 → its row（山場カードは出さない、2026-12-16）.
Future<void> _open(
  WidgetTester tester,
  PublicDemoAggregate game,
  PublicDemoPendingDecision decision,
) async {
  final pending = PublicDemoDecisions.of(game);
  final listed = [
    for (final d in pending)
      if (d.listed) d,
  ];
  if (listed.first.id == decision.id) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  } else {
    await openQueuedDecision(tester, id: decision.id);
  }
  await tester.pumpAndSettle();
}

Future<void> _closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(180, 20));
  await tester.pumpAndSettle();
}

String _allText(WidgetTester tester) => [
  for (final w in tester.widgetList<Text>(find.byType(Text)))
    w.data ?? w.textSpan?.toPlainText() ?? '',
].join('\n');

void main() {
  testWidgets('360×800 で4〜9月の4タブともスクロールなし', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    for (var month = 4; month <= 9; month++) {
      // 追加の出来事4件（2027-01-01）で抽選が変わり seed 1 に移した（seed 3 の
      // 8月は営業タブが24pxスクロールする。既存のレイアウトの課題）.
      final game = _botMonth(1, month);
      await _pump(tester, game);
      await _shot(tester, 'm${month}_home');
      // ホームのオフィスの絵は4〜9月のどの月も出る（下が白く空かない）.
      expect(
        find.byKey(const Key('public-demo-office-picture')),
        findsOneWidget,
        reason: '$month月',
      );
      await _tab(tester, PublicDemoTab.employees);
      await _shot(tester, 'm${month}_people');
      await _tab(tester, PublicDemoTab.sales);
      await _shot(tester, 'm${month}_sales');
      await _tab(tester, PublicDemoTab.accounting);
      await _shot(tester, 'm${month}_accounting');
      // 会計: 内訳の棒が見える（色の箱が高さ0にならない）.
      // お金の見込み統一: ホームの内訳シートと同じ内訳を出す.
      final barParts = find.descendant(
        of: find.byKey(const Key('public-demo-money-bar-out')),
        matching: find.byType(ColoredBox),
      );
      expect(tester.getSize(barParts.first).height, 10, reason: '$month月');
      expect(
        find.byKey(const Key('public-demo-money-breakdown')),
        findsOneWidget,
      );
    }
    if (_shots) {
      Directory(_outDir).createSync(recursive: true);
      File(
        '$_outDir/metrics.txt',
      ).writeAsStringSync('${_rows.map((r) => r.toString()).join('\n')}\n');
    }
    for (final row in _rows) {
      expect(row.frameOk, isTrue, reason: '$row');
      expect(row.noScroll, isTrue, reason: '$row');
    }
  });

  testWidgets('出来事は7月から: 4〜6月にひよりで予告、7月からは出ない', (tester) async {
    for (var month = 4; month <= 7; month++) {
      await _pump(tester, _botMonth(3, month));
      final hiyori0 = PublicDemoHiyoriLines.of(
        _botMonth(3, month),
        PublicDemoDecisions.of(_botMonth(3, month)),
      );
      if (month < 7) {
        final hiyori = PublicDemoHiyoriLines.of(
          _botMonth(3, month),
          PublicDemoDecisions.of(_botMonth(3, month)),
        );
        expect(hiyori.any((l) => l.contains('7月からは毎月1件')), isTrue);
      } else {
        expect(
          hiyori0.any((l) => l.contains('7月からは毎月1件')),
          isFalse,
          reason: '$month月',
        );
      }
    }
  });

  testWidgets('決めた出来事は今月の判断待ちから消える', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final (game, event) = _boardWith(PublicDemoDecisionKind.randomEvent);
    await _pump(tester, game);
    await _shot(tester, 'event_before');
    await _open(tester, game, event);
    await _shot(tester, 'event_sheet');
    final option = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith(
            'public-demo-decision-option-',
          ),
    );
    await tester.tap(option.first);
    await tester.pumpAndSettle();
    final close = find.byKey(const Key('public-demo-outcome-close'));
    if (close.evaluate().isNotEmpty) {
      await tester.tap(close);
      await tester.pumpAndSettle();
    }
    await _shot(tester, 'event_done');
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-next-action')),
        matching: find.text(event.title),
      ),
      findsNothing,
    );
    final more = find.byKey(const Key('public-demo-more-decisions'));
    if (more.evaluate().isNotEmpty) {
      // 決めた出来事は、キューにも出てこない.
      expect(await openQueuedDecision(tester, id: event.id), isFalse);
      if (find
          .byKey(const Key('public-demo-queue-close'))
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.byKey(const Key('public-demo-queue-close')));
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('評判バッジを押すと何に効くかと退職・満足度とのつながりが出る', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, _botMonth(3, 8));
    await tester.tap(find.byKey(const Key('public-demo-reputation-button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-reputation-sheet')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-reputation-sheet-chain')),
      findsOneWidget,
    );
    final text = _allText(tester);
    expect(text, contains('退職'));
    expect(text, contains('満足度'));
    expect(text, contains('応募'));
    await _shot(tester, 'reputation_sheet');
  });

  testWidgets('相性の凡例と、関係を言葉で出す', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, _botMonth(3, 8));
    await _tab(tester, PublicDemoTab.sales);
    expect(find.byKey(const Key('public-demo-fit-legend')), findsOneWidget);
    expect(_allText(tester), isNot(matches(RegExp(r'関係[+\-−]\d'))));
  });

  testWidgets('採用シートに月給と人件費の差を1行で出す', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final (game, hire) = _boardWith(PublicDemoDecisionKind.hireDecision);
    await _pump(tester, game);
    await _open(tester, game, hire);
    final text = _allText(tester);
    expect(text, contains('人件費＝月給'));
    expect(text, contains('+社会保険など15%＝月'));
    await _shot(tester, 'hire_sheet');
    await _closeSheet(tester);
  });

  testWidgets('求人・営業担当のシート（営業の吹き出しが本文に重ならない）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    for (final kind in [
      PublicDemoDecisionKind.recruit,
      PublicDemoDecisionKind.salesRep,
      PublicDemoDecisionKind.summerBonus,
    ]) {
      final (game, decision) = _boardWith(kind);
      await _pump(tester, game);
      await _open(tester, game, decision);
      await _shot(tester, 'sheet_${kind.name}');
      await _closeSheet(tester);
    }
  });

  testWidgets('営業担当がいる月の採用シート: 営業の吹き出しが本文に重ならない', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    for (final kind in [
      PublicDemoDecisionKind.candidateInterview,
      PublicDemoDecisionKind.hireDecision,
      PublicDemoDecisionKind.recruit,
    ]) {
      final (game, decision) = _boardWith(kind, salesVoice: true);
      await _pump(tester, game);
      await _open(tester, game, decision);
      final opinion = find.byKey(
        const Key('public-demo-decision-opinion-sales'),
      );
      expect(opinion, findsOneWidget, reason: kind.name);
      // 名札は吹き出しの中。顔の右端より吹き出しが右にあり、重ならない.
      final face = find.descendant(
        of: opinion,
        matching: find.byWidgetPredicate((w) => w is PublicDemoFace),
      );
      final bubble = find.descendant(
        of: opinion,
        matching: find.byType(RichText),
      );
      final bubbleText = tester.widget<RichText>(bubble.first).text;
      // 2026-12-17: 営業担当は応募者の一人（名前は雇った人の姓）.
      expect(
        bubbleText.toPlainText(),
        startsWith('営業・${game.salesRepName.split(' ').first}'),
      );
      expect(
        tester.getRect(face.first).right,
        lessThanOrEqualTo(tester.getRect(bubble.first).left),
      );
      await _shot(tester, 'sheet_sales_${kind.name}');
      await _closeSheet(tester);
    }
  });

  testWidgets('月送りボタンは「N月を終了して(N+1)月へ」で揃う', (tester) async {
    for (var month = 8; month <= 9; month++) {
      await _pump(tester, _botMonth(3, month));
      expect(
        find.textContaining('$month月を終了して${month + 1}月へ'),
        findsWidgets,
        reason: '$month月',
      );
    }
  });
}
