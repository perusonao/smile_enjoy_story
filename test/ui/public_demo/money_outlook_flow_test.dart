// お金の見込み統一（2026-12-17）: ホーム上部の現金・内訳シート・会計タブ・
// 月末の経営結果が同じ見込みを出す。360×800 でスクロールなし.
//
// 撮影は SES_MONEY_OUTLOOK_SCREENSHOTS=1 のときだけ（docs/reports/
// screenshots/money_outlook/ に PNG と metrics.txt を書く）。日本語の字形は
// 端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'public_demo_forced_decision_test_helpers.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_month_label.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_monthly_report_snapshot.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_dialog.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_display_data.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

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

final _boundaryKey = GlobalKey();
const _size = Size(360, 800);
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];
const _outDir = 'docs/reports/screenshots/money_outlook';

bool get _shots => Platform.environment['SES_MONEY_OUTLOOK_SCREENSHOTS'] == '1';

final _metrics = <String>[];

Future<void> _loadFont() async {
  final path = _fontPaths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return;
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
}

void _setSize(WidgetTester tester) {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  _setSize(tester);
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

/// Every vertical scroll extent on screen (all 0 = no scroll).
List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

Future<void> _shot(WidgetTester tester, String name, {Finder? measure}) async {
  await tester.pumpAndSettle();
  final scroll = _scrollExtents(tester);
  final height = measure == null || measure.evaluate().isEmpty
      ? null
      : tester.getSize(measure.first).height;
  _metrics.add(
    '$name: scroll=${scroll.map((s) => s.toStringAsFixed(0)).join(',')}'
    '${height == null ? '' : ' height=${height.toStringAsFixed(0)}'}',
  );
  expect(scroll.every((s) => s == 0), isTrue, reason: name);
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

/// The month just closed and the bot aggregate right after that close.
PublicDemoAggregate _botAfterClose(int seed, int closedMonth) =>
    _botMonth(seed, closedMonth + 1);

String _text(WidgetTester tester, String key) {
  final widget = tester.widget<Text>(find.byKey(Key(key)));
  return widget.data ?? widget.textSpan!.toPlainText();
}

void main() {
  tearDownAll(() {
    if (!_shots) return;
    Directory(_outDir).createSync(recursive: true);
    File('$_outDir/metrics.txt').writeAsStringSync('${_metrics.join('\n')}\n');
  });

  testWidgets('ホーム・内訳シート・会計タブが同じ月末の見込みを出す（4〜9月）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    for (var month = 4; month <= 9; month++) {
      final game = _botMonth(3, month);
      final outlook = game.moneyOutlook!;
      final closing = publicDemoManYen(outlook.closingCash);
      final label = '${publicDemoMonthLabel(month)}末';
      await _pump(tester, game);

      // ホーム上部: 「9月末 339万円（▼12万円）」. 来月末とは書かない.
      final top = _text(tester, 'public-demo-top-bar-forecast');
      expect(top, startsWith('$label $closing'), reason: '$month月');
      expect(top, isNot(contains('来月末')));
      await _shot(tester, 'm${month}_home');

      // 現金ピルを押すと内訳シート.
      await tester.tap(find.byKey(const Key('public-demo-top-bar-money')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-money-sheet')), findsOneWidget);
      expect(_text(tester, 'public-demo-money-closing'), closing);
      expect(
        _text(tester, 'public-demo-money-income'),
        publicDemoManYen(outlook.incomeThisMonth),
      );
      expect(
        find.byKey(const Key('public-demo-money-income-next-month')),
        findsOneWidget,
      );
      await _shot(
        tester,
        'm${month}_sheet',
        measure: find.byKey(const Key('public-demo-money-sheet')),
      );
      await tester.tap(find.byKey(const Key('public-demo-money-sheet-close')));
      await tester.pumpAndSettle();

      // 会計タブ: 同じ数字と内訳.
      await tester.tap(find.byKey(PublicDemoTab.accounting.navKey));
      await tester.pumpAndSettle();
      expect(_text(tester, 'public-demo-money-closing'), closing);
      expect(
        _text(tester, 'public-demo-money-labor'),
        publicDemoManYen(outlook.labor),
      );
      await _shot(tester, 'm${month}_accounting');
    }
  });

  testWidgets('人数が多い月でも内訳シートはスクロールなし', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    // The bot month with the most people billing next month.
    PublicDemoAggregate? busiest;
    var most = -1;
    for (var seed = 1; seed <= 8; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: (aggregate) {
          final shares =
              aggregate.moneyOutlook?.incomeNextMonthShares.length ?? -1;
          if (shares > most) {
            most = shares;
            busiest = aggregate;
          }
        },
      );
    }
    await _pump(tester, busiest!);
    await tester.tap(find.byKey(const Key('public-demo-top-bar-money')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await _shot(
      tester,
      'busiest_sheet_${most}people',
      measure: find.byKey(const Key('public-demo-money-sheet')),
    );
  });

  testWidgets('月末の経営結果: 見込み／実績／差と、ずれた理由1行', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    for (final closedMonth in [5, 7, 9]) {
      final closed = _botAfterClose(3, closedMonth);
      final money = closed.latestMoneyResult!;
      expect(money.plan, isNotNull);
      final snapshot = PublicDemoMonthlyReportSnapshot.fromAggregate(
        closed,
        closedMonth: closedMonth,
      );
      final data = PublicDemoMonthlyReportDisplayData.fromSnapshot(
        snapshot,
        applicants: closed.workflow.applicants,
        isFiscalYearCompleted: false,
        isFinanciallyTerminal: false,
        nextActionHeadline: null,
        money: money,
      );
      _setSize(tester);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: SesTheme.build(),
          builder: (context, child) =>
              RepaintBoundary(key: _boundaryKey, child: child),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () =>
                      showPublicDemoMonthlyReportSheet(context, data),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-monthly-report-plan-table')),
        findsOneWidget,
      );
      expect(
        _text(tester, 'public-demo-monthly-report-reason'),
        money.reasonLine,
      );
      // 2026-12-20: 「その他」は名前で分け、決めたお金（求人費・賞与・研修費・
      // 返済）の差は赤にしない.
      expect(find.text('その他'), findsNothing);
      for (final (kind, label) in [
        (PublicDemoMoneyItemKind.recruitment, '求人費'),
        (PublicDemoMoneyItemKind.bonus, '賞与'),
        (PublicDemoMoneyItemKind.training, '研修費'),
        (PublicDemoMoneyItemKind.loanRepaid, '返済'),
      ]) {
        final shown =
            money.actual.amountOf(kind) != 0 ||
            (money.expected?.itemOf(kind) ?? 0) != 0;
        expect(
          find.descendant(
            of: find.byKey(const Key('public-demo-monthly-report-plan-table')),
            matching: find.text(label),
          ),
          shown ? findsOneWidget : findsNothing,
          reason: '$label month $closedMonth',
        );
      }
      // 黒字／赤字は現金の増減どおり（借入れは別の行）.
      final label = find.descendant(
        of: find.byKey(const Key('public-demo-monthly-report-result-label')),
        matching: find.byType(Text),
      );
      expect(
        tester.widget<Text>(label).data,
        money.actual.operatingChange >= 0 ? '黒字' : '赤字',
      );
      await _shot(
        tester,
        'report_m$closedMonth',
        measure: find.byKey(const Key('public-demo-monthly-report-dialog')),
      );
    }
  });

  testWidgets('月末ボタンの結果は上部の見込みと同じ（9月）', (tester) async {
    // 出来事4件の兆候つきの作り直しで抽選が変わり、seed 3 から 1 に移した.
    final game = _botMonth(1, 9);
    final outlook = game.moneyOutlook!;
    await _pump(tester, game);
    await tester.ensureVisible(
      find.byKey(const Key('public-demo-monthly-primary-cta')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-monthly-primary-cta')));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    final guard = find.byKey(
      const Key('public-demo-decision-option-month-guard-proceed'),
    );
    if (guard.evaluate().isNotEmpty) {
      await tester.ensureVisible(guard);
      await tester.pumpAndSettle();
      await tester.tap(guard);
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }
    expect(find.text('9月の経営結果'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-monthly-report-plan-table')),
      findsOneWidget,
    );
    expect(
      _text(tester, 'public-demo-monthly-report-cash'),
      publicDemoManYen(outlook.closingCash),
    );
    expect(_text(tester, 'public-demo-monthly-report-reason'), '見込みどおりでした');
  });
}
