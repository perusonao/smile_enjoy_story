// 再設計 第3段階: 360×800 で4タブと判断シートを撮影する（モック比較用）。
//
// 通常のテスト実行では撮影しない（SES_STAGE3_SCREENSHOTS=1 のときだけ
// docs/reports/screenshots/stage3/ に PNG を書く）。日本語の字形が要るので、
// 端末の IPA ゴシックを読み込む（無ければ撮影を飛ばす）。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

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

bool get _enabled => Platform.environment['SES_STAGE3_SCREENSHOTS'] == '1';

Future<bool> _loadFont() async {
  final path = _fontPaths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return false;
  final bytes = File(path).readAsBytesSync();
  for (final family in [SesTheme.fontFamily, 'Roboto', 'MaterialIcons']) {
    if (family == 'MaterialIcons') continue;
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
  return true;
}

Future<void> _loadIcons() async {
  // Material Icons ship with the Flutter SDK cache.
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter';
  final file = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (!file.existsSync()) return;
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.view(file.readAsBytesSync().buffer)));
  await loader.load();
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      // builder wraps the Navigator, so sheets and dialogs are captured too.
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

/// 撮影ごとの実測値（合否表の元データ）. docs/reports/screenshots/stage3/metrics.txt.
final _metrics = StringBuffer();

double? _maxHeightOf(WidgetTester tester, bool Function(String key) match) {
  double? max;
  for (final element
      in find
          .byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                match((w.key! as ValueKey<String>).value),
          )
          .evaluate()) {
    final box = element.renderObject;
    if (box is! RenderBox || !box.hasSize) continue;
    final h = box.size.height;
    if (max == null || h > max) max = h;
  }
  return max;
}

int _countOf(WidgetTester tester, bool Function(String key) match) => find
    .byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          match((w.key! as ValueKey<String>).value),
    )
    .evaluate()
    .length;

void _measure(WidgetTester tester, String name) {
  String f(double? v) => v == null ? '-' : v.toStringAsFixed(0);
  final parts = <String>[
    'top=${f(_maxHeightOf(tester, (k) => k == 'public-demo-top-bar'))}',
    'band=${f(_maxHeightOf(tester, (k) => k == 'public-demo-earning-band'))}',
    'hiyori=${f(_maxHeightOf(tester, (k) => k == 'public-demo-hiyori-line'))}',
    'nav=${f(_maxHeightOf(tester, (k) => k == 'public-demo-bottom-nav'))}',
    'highlight=${f(_maxHeightOf(tester, (k) => k == 'public-demo-highlight-card'))}',
    'decisionRows=${_countOf(tester, (k) => k.startsWith('public-demo-decision-row-'))}/max${f(_maxHeightOf(tester, (k) => k.startsWith('public-demo-decision-row-')))}',
    'employee=${_countOf(tester, (k) => k.startsWith('public-demo-employee-card-'))}/max${f(_maxHeightOf(tester, (k) => k.startsWith('public-demo-employee-card-')))}',
    'candidate=${_countOf(tester, (k) => k.startsWith('public-demo-candidate-card-'))}/max${f(_maxHeightOf(tester, (k) => k.startsWith('public-demo-candidate-card-')))}',
    'project=${_countOf(tester, (k) => k.startsWith('public-demo-project-card-'))}/max${f(_maxHeightOf(tester, (k) => k.startsWith('public-demo-project-card-')))}',
    'chart=${f(_maxHeightOf(tester, (k) => k == 'public-demo-cash-chart'))}',
  ];
  final sheet = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(
          'public-demo-decision-sheet-',
        ),
  );
  if (sheet.evaluate().isNotEmpty) {
    final h = tester.getSize(sheet.first).height;
    final options = _countOf(
      tester,
      (k) =>
          k.startsWith('public-demo-decision-option-') && !k.contains('-cost'),
    );
    parts.add(
      'sheet=${h.toStringAsFixed(0)}(${(h / _size.height * 100).toStringAsFixed(0)}%) options=$options',
    );
  }
  // 上段（カード）の下端が中央領域に収まるか: タブ本文の一覧の最大スクロール量.
  final lists = find.byType(Scrollable).evaluate().toList();
  final scrollExtents = <String>[];
  for (final element in lists) {
    final state = (element as StatefulElement).state as ScrollableState;
    final pos = state.position;
    if (pos.axis != Axis.vertical || !pos.hasContentDimensions) continue;
    scrollExtents.add(pos.maxScrollExtent.toStringAsFixed(0));
  }
  parts.add('scroll=${scrollExtents.join(',')}');
  _metrics.writeln('$name: ${parts.join(' ')}');
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.pumpAndSettle();
  _measure(tester, name);
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundaryKey),
  );
  final bytes = await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  final dir = Directory('docs/reports/screenshots/stage3')
    ..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
}

int get _expense => PublicDemoSalary.baselineMonthlyExpenses;

PublicDemoAggregate _may() => PublicDemoAggregate.initial(
  runSeed: 7,
).closeApril(monthlyExpenses: _expense);

/// growthWithLoan のボットで進めた [month] の月初（判断の前）.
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

void main() {
  testWidgets('stage 3: 360x800 の4タブと判断シートを撮影', (tester) async {
    if (!_enabled) return;
    final hasFont = await tester.runAsync(_loadFont) ?? false;
    if (!hasFont) return;
    await tester.runAsync(_loadIcons);

    await _pump(tester, PublicDemoAggregate.initial(runSeed: 7));
    await _shot(tester, '01_home_april');

    await _pump(tester, _may());
    await _shot(tester, '02_home_may_peak');
    await tester.tap(find.byKey(const Key('public-demo-highlight-decide')));
    await tester.pumpAndSettle();
    await _shot(tester, '03_decision_sheet_loan');
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('public-demo-hiyori-line')));
    await tester.pumpAndSettle();
    await _shot(tester, '04_hiyori_expanded');
    await tester.tap(find.byKey(const Key('public-demo-hiyori-line')));
    await tester.pumpAndSettle();

    await _tab(tester, PublicDemoTab.employees);
    await _shot(tester, '05_people');
    await _tab(tester, PublicDemoTab.sales);
    await _shot(tester, '06_sales');
    await _tab(tester, PublicDemoTab.accounting);
    await _shot(tester, '07_accounting');
    await _tab(tester, PublicDemoTab.menu);
    await _shot(tester, '08_settings');

    // 稼働中の社員がいる月（ボットで10月・1月まで進めた状態）.
    for (final (month, tag) in const [(10, 'oct'), (13, 'jan')]) {
      await _pump(tester, _botMonth(3, month));
      await _shot(tester, '1${month == 10 ? 0 : 5}_home_$tag');
      final decide = find.byKey(const Key('public-demo-highlight-decide'));
      if (decide.evaluate().isNotEmpty) {
        await tester.tap(decide);
        await tester.pumpAndSettle();
        await _shot(tester, '1${month == 10 ? 1 : 6}_sheet_$tag');
        await tester.tapAt(const Offset(180, 40));
        await tester.pumpAndSettle();
      }
      await _tab(tester, PublicDemoTab.employees);
      await _shot(tester, '1${month == 10 ? 2 : 7}_people_$tag');
      await _tab(tester, PublicDemoTab.sales);
      await _shot(tester, '1${month == 10 ? 3 : 8}_sales_$tag');
      await _tab(tester, PublicDemoTab.accounting);
      await _shot(tester, '1${month == 10 ? 4 : 9}_accounting_$tag');
    }
    File(
      'docs/reports/screenshots/stage3/metrics.txt',
    ).writeAsStringSync(_metrics.toString());
  });
}

/// 下部タブ（または⚙）を押すだけ。詳しい操作には切り替えず、標準のカード表示を撮る。
Future<void> _tab(WidgetTester tester, PublicDemoTab tab) async {
  await tester.tap(find.byKey(tab.navKey));
  await tester.pumpAndSettle();
}
