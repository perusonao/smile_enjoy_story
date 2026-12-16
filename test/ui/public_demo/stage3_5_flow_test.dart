// 第3.5段階（UIモックv2の遷移・モックv3の見た目）: 通しの流れと 360×800 の実測.
//
// 1. 流れ: ホームの「次にやること」→ 営業タブの該当案件（橙の縁）→ 判断シート
//    （誰を出すか）→ 進行中の「提案中」→「次：上位会社面談に同席する」→ 判断
//    シート → 面談ミニゲーム → 客先面談（判断シート → ミニゲーム）→ 受注！→
//    進行中は「参画決定」。稼ぐ力の帯・社員カード・ホーム・ひより1行が連動する。
// 2. 実測: 4タブ（ホーム・社員・営業・会計）が 360×800 でスクロールなし、
//    上部54/稼ぐ力56/中央580/ひより48/タブ62。
//
// 撮影は SES_STAGE3_5_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// stage3_5/ に PNG と metrics.txt を書く）。日本語の字形は端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/engine/client_interview_engine.dart';
import 'package:smile_enjoy_story/game/models/models.dart'
    show ClientInterviewFollowUp;
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart'
    show PublicDemoSalesStage, publicDemoInitialEngineers;
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_opening_context_screen.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

/// 画面が最後に保存した盤面（面談で合格する答え方を先に調べるのに使う）.
PublicDemoAggregate? _lastSaved;

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _lastSaved = _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async =>
      _lastSaved = aggregate;

  @override
  Future<bool> clear() async => true;
}

final _boundaryKey = GlobalKey();
const _size = Size(360, 800);
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];
const _outDir = 'docs/reports/screenshots/stage3_5';

bool get _shots => Platform.environment['SES_STAGE3_5_SCREENSHOTS'] == '1';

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
        (w.key! as ValueKey<String>).value.startsWith(
          'public-demo-decision-sheet-',
        ),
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
    'center': _height(tester, 'public-demo-frame-center'),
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

String? _textOf(WidgetTester tester, String key) =>
    (tester.widget(find.byKey(Key(key))) as Text).data;

String _hiyori(WidgetTester tester) {
  final texts = find.descendant(
    of: find.byKey(const Key('public-demo-hiyori-line')),
    matching: find.byType(Text),
  );
  return [
    for (final e in texts.evaluate()) (e.widget as Text).data ?? '',
  ].join();
}

/// 面談の場面の画像は実時間でしか読み込まれないので、その間を待つ.
Future<void> _settleAfterPossiblePrecache(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// [game] から面談を始めたとき、合格になる補足の選び方（質問ごと）.
/// 結果は盤面と選び方で決まる（乱数はシード固定）ので、先に純粋関数で探す.
List<ClientInterviewFollowUp> _passingFollowUps(
  PublicDemoAggregate game,
  String engineerId, {
  required bool partner,
}) {
  final started = partner
      ? game.startPartnerInterview(engineerId)
      : game.startProjectInterview(engineerId);
  final questions = started.projectInterviewSessionFor(engineerId)!.questions;
  final passStage = partner
      ? PublicDemoSalesStage.partnerInterviewPassed
      : PublicDemoSalesStage.clientInterviewPassed;
  List<ClientInterviewFollowUp>? search(
    PublicDemoAggregate current,
    List<ClientInterviewFollowUp> picks,
  ) {
    if (picks.length == questions.length) {
      final done = partner
          ? current.concludePartnerInterview(engineerId)
          : current.concludeProjectInterview(engineerId);
      final stage = done.workflow.engineers
          .firstWhere((e) => e.id == engineerId)
          .stage;
      return stage == passStage ? picks : null;
    }
    for (final choice in ClientInterviewEngine.choices(
      questions[picks.length],
    )) {
      final found = search(
        current.chooseProjectInterviewFollowUp(
          engineerId,
          picks.length,
          choice,
        ),
        [...picks, choice],
      );
      if (found != null) return found;
    }
    return null;
  }

  final picks = search(started, const []);
  expect(picks, isNotNull, reason: '合格できる答え方がない');
  return picks!;
}

/// 面談ミニゲームを [picks] の順に答えて閉じる（どちらの面談でも同じ）.
/// 結果（合格／不合格）を返す.
Future<String> _playInterview(
  WidgetTester tester,
  List<ClientInterviewFollowUp> picks,
) async {
  for (final pick in picks) {
    final choice = find.byWidgetPredicate(
      (widget) =>
          widget is OutlinedButton &&
          widget.key is ValueKey<String> &&
          RegExp(
            '^public-demo-(partner|project)-interview-follow-${pick.name}\$',
          ).hasMatch((widget.key! as ValueKey<String>).value),
    );
    await tester.ensureVisible(choice.first);
    await tester.pumpAndSettle();
    await tester.tap(choice.first);
    await tester.pumpAndSettle();
  }
  final result = find.text('合格').evaluate().isNotEmpty ? '合格' : '不合格';
  await tester.tap(find.text('続ける'));
  await tester.pumpAndSettle();
  return result;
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

void main() {
  testWidgets('第3.5段階: 1枚の開始画面（360×800、スクロールなし）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        builder: (context, child) =>
            RepaintBoundary(key: _boundaryKey, child: child),
        home: PublicDemoOpeningContextScreen(
          startingCash: PublicDemoState.aprilStart().cash,
          monthlyFixedCost: PublicDemoSalary.baselineMonthlyExpenses,
          founders: [
            for (final e in publicDemoInitialEngineers)
              PublicDemoOpeningFounder(
                id: e.id,
                name: e.name,
                summary: e.summary,
              ),
          ],
          onStart: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsNothing);
    if (_shots) {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(_boundaryKey),
      );
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2.0);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      final dir = Directory(_outDir)..createSync(recursive: true);
      File('${dir.path}/00_start.png').writeAsBytesSync(bytes!);
    }
  });

  testWidgets('第3.5段階: 次にやること → 案件 → 提案 → 面談同席 → 結果', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 7));

    // ホーム: 今月のミッション1件（佐藤 健を案件に入れる）.
    expect(find.byKey(const Key('public-demo-next-action')), findsOneWidget);
    expect(find.text('今月のミッション'), findsOneWidget);
    expect(find.text('次にやること'), findsNothing);
    expect(
      _textOf(tester, 'public-demo-next-action-title'),
      contains('佐藤 健を案件に入れる'),
    );
    expect(_hiyori(tester), contains('次は「'));
    expect(find.byKey(const Key('public-demo-nav-home-badge')), findsOneWidget);
    await _shot(tester, '01_home_next_action');

    // ボタン1つで営業タブの該当案件（橙の縁）へ.
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-sales-top')), findsOneWidget);
    final highlighted = tester
        .widgetList<PublicDemoProjectCard>(find.byType(PublicDemoProjectCard))
        .where((c) => c.highlighted)
        .toList();
    expect(highlighted, hasLength(1));
    final projectId = highlighted.single.data.projectId;
    await _shot(tester, '02_sales_highlight');

    // 案件カード → 判断シート（旧画面へは移らない）.
    await tester.tap(find.byKey(Key('public-demo-project-card-$projectId')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(Key('public-demo-decision-sheet-project-$projectId')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-decision-chance-propose:eng-01-high')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-decision-opinion-hiyori')),
      findsOneWidget,
    );
    // 営業担当がいない間は営業の見方を出さず、ひよりの意見だけ.
    expect(
      find.byKey(const Key('public-demo-decision-opinion-sales')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('public-demo-decision-chance-label-propose:eng-01')),
      findsOneWidget,
    );
    expect(find.text('この案件は今月見送る'), findsOneWidget);
    expect(find.textContaining('行動1'), findsWidgets);
    await _shot(tester, '03_sheet_propose');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-propose:eng-01')),
    );
    await tester.pumpAndSettle();

    // 進行中: 人ごとの行で「提案中」、一番上の次アクション「次：上位会社面談に同席する」.
    expect(
      find.byKey(const Key('public-demo-sales-phase-proposing-eng-01')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-sales-next-action')),
        matching: find.text('次：上位会社面談に同席する'),
      ),
      findsOneWidget,
    );
    await _shot(tester, '04_sales_proposing');

    // ホームの次にやることも連動する.
    await _tab(tester, PublicDemoTab.home);
    expect(_textOf(tester, 'public-demo-next-action-title'), '佐藤 健の上位会社面談を通す');
    await _shot(tester, '05_home_attend');

    // 上位会社面談の判断シート → 同席すると面談ミニゲームへ（シートだけで
    // 受注は決まらない）.
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-decision-sheet-attend-eng-01')),
      findsOneWidget,
    );
    expect(find.text('今月は同席しない'), findsOneWidget);
    await _shot(tester, '06_sheet_attend');
    final partnerPicks = _passingFollowUps(
      _lastSaved!,
      'eng-01',
      partner: true,
    );
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-attend')),
    );
    await _settleAfterPossiblePrecache(tester);
    expect(find.text('上位会社面談'), findsWidgets);
    expect(await _playInterview(tester, partnerPicks), '合格');
    expect(find.byKey(const Key('public-demo-outcome-sheet')), findsNothing);
    expect(
      find.byKey(const Key('public-demo-sales-phase-clientInterview-eng-01')),
      findsNothing, // ホームにいるので営業タブの行は出ていない.
    );

    // 客先面談（行動なし）→ ミニゲーム → 受注！.
    expect(_textOf(tester, 'public-demo-next-action-title'), '佐藤 健の客先面談を通す');
    final clientPicks = _passingFollowUps(
      _lastSaved!,
      'eng-01',
      partner: false,
    );
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-attend')),
    );
    await _settleAfterPossiblePrecache(tester);
    expect(await _playInterview(tester, clientPicks), '合格');
    expect(find.byKey(const Key('public-demo-outcome-sheet')), findsOneWidget);
    expect(_textOf(tester, 'public-demo-outcome-title'), '受注！');
    await _shot(tester, '07_outcome');
    await tester.tap(find.byKey(const Key('public-demo-outcome-close')));
    await tester.pumpAndSettle();

    // 連動: 行動が1減り、稼ぐ力の帯の顔が「受注・稼働待ち」、社員カードと
    // 進行中の「結果待ち」にも出る.
    expect(
      find.byKey(const Key('public-demo-face-eng-01-pending')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-top-bar-turns')),
        matching: find.textContaining('2'),
      ),
      findsWidgets,
    );
    await _shot(tester, '08_home_after');
    await _tab(tester, PublicDemoTab.sales);
    expect(
      find.byKey(const Key('public-demo-sales-phase-joined-eng-01')),
      findsOneWidget,
    );
    await _shot(tester, '09_sales_after');
    await _tab(tester, PublicDemoTab.employees);
    expect(find.text('参画決定・来月から稼働'), findsOneWidget);
    await _shot(tester, '10_people_after');
    await _tab(tester, PublicDemoTab.accounting);
    await _shot(tester, '11_accounting_after');

    for (final row in _rows) {
      expect(row.frameOk, isTrue, reason: '$row');
    }
    for (final row in _rows.where((r) => r.values['sheet'] == null)) {
      expect(row.noScroll, isTrue, reason: '$row');
    }
  });

  testWidgets('第3.5段階: 360×800 で4タブともスクロールなし（月の進んだ盤面）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final may = PublicDemoAggregate.initial(
      runSeed: 7,
    ).closeApril(monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses);
    final boards = <(String, PublicDemoAggregate)>[
      ('may', may),
      ('oct', _botMonth(3, 10)),
      ('jan', _botMonth(3, 13)),
    ];
    for (final (tag, game) in boards) {
      await _pump(tester, game);
      await _shot(tester, '2_${tag}_home');
      await _tab(tester, PublicDemoTab.employees);
      await _shot(tester, '2_${tag}_people');
      await _tab(tester, PublicDemoTab.sales);
      await _shot(tester, '2_${tag}_sales');
      await _tab(tester, PublicDemoTab.accounting);
      await _shot(tester, '2_${tag}_accounting');
    }
    if (_shots) {
      Directory(_outDir).createSync(recursive: true);
      File(
        '$_outDir/metrics.txt',
      ).writeAsStringSync('${_rows.map((r) => r.toString()).join('\n')}\n');
    }
    for (final row in _rows) {
      expect(row.frameOk, isTrue, reason: '$row');
      if (row.values['sheet'] == null) {
        expect(row.noScroll, isTrue, reason: '$row');
      }
    }
  });
}
