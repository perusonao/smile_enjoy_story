// 第3.5段階（UIモックv2の遷移・モックv3の見た目）: 通しの流れと 360×800 の実測.
//
// 1. 流れ: ホームの「次にやること」→ 営業タブの該当案件（橙の縁）→ 判断シート
//    （誰を出すか）→ 進行中の「提案中」→「次：上位会社面談に同席する」→ 判断
//    シート → 面談ミニゲーム → 客先面談（判断シート → ミニゲーム）→ 単価の
//    2択（提示単価のまま受ける）→ 受注！→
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

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart'
    show publicDemoInitialEngineers;
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_opening_context_screen.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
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
  // トーストが出ている間は中央の枠が縮むので、その間のわずかなスクロールは数えない.
  if ((_height(tester, 'public-demo-toast-slot') ?? 0) > 0) scroll.clear();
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

String _passedProjectId(WidgetTester tester) {
  final card = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(
          'public-demo-join-offer-card-',
        ),
  );
  return (tester.widget(card.first).key! as ValueKey<String>).value.substring(
    'public-demo-join-offer-card-'.length,
  );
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
    // 2026-12-17: 面談は一本道で自動に合否まで進む。4月の2件とも受注できる
    // seed 2 で、受注までの連動を確かめる.
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 2));

    // ホーム: 次にやること1件（待機中の佐藤 健を案件に提案する）.
    expect(find.byKey(const Key('public-demo-next-action')), findsOneWidget);
    expect(
      _textOf(tester, 'public-demo-next-action-title'),
      contains('佐藤 健を案件に提案する'),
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

    // 2026-12-17: 提案〜面談〜合否は一本道。まずスキルシートの出し方
    // （そのまま出す／少し盛る）を決める.
    expect(
      find.byKey(const Key('public-demo-decision-sheet-skill-sheet-eng-01')),
      findsOneWidget,
    );
    expect(find.text('そのまま出す'), findsOneWidget);
    expect(find.text('少し盛る（経験+1年）'), findsOneWidget);
    await _shot(tester, '04_sheet_skill_sheet');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-honest')),
    );
    await tester.pumpAndSettle();

    // 続けて、上位会社面談に同席するか（同席は行動1／本人だけ／取り下げ）.
    // 「今月は同席しない」で来月へ持ち越す選択はない.
    expect(
      find.byKey(const Key('public-demo-decision-sheet-attend-eng-01')),
      findsOneWidget,
    );
    expect(find.text('同席して面談に臨む'), findsOneWidget);
    expect(find.text('同席せず本人だけで受ける'), findsOneWidget);
    expect(find.text('提案を取り下げる'), findsOneWidget);
    expect(find.text('今月は同席しない'), findsNothing);
    await _shot(tester, '06_sheet_attend');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-attend')),
    );
    await tester.pumpAndSettle();

    // 2026-12-17: 同席すると面談ミニゲーム（3問）。上位会社面談で振る舞いを
    // 選び、客先面談は自動で進んで、合否まで出る.
    expect(find.byKey(const Key('public-demo-interview-game')), findsOneWidget);
    final passed = find.byKey(const Key('public-demo-partner-passed'));
    for (var step = 0; step < 40 && passed.evaluate().isEmpty; step++) {
      if (find
          .byKey(const Key('public-demo-interview-move-support'))
          .evaluate()
          .isNotEmpty) {
        final confident = find.byIcon(Icons.thumb_up).evaluate().isNotEmpty;
        await tester.tap(
          find.byKey(
            Key(
              confident
                  ? 'public-demo-interview-move-leave'
                  // 同席判断（2026-12-21）: 本人重視の担当には補足が減点になるので、
                  // 詰まる質問は期待値の調整で支える.
                  : 'public-demo-interview-move-adjust',
            ),
          ),
        );
      } else {
        await tester.tap(find.byKey(const Key('public-demo-interview-next')));
      }
      await tester.pumpAndSettle();
    }
    // Owner決定 2026-12-19: 上位面談に合格 → 合格の演出 →「客先面談の結果を
    // 受ける」を押すと、上位会社の担当からの連絡で客先の結果が分かる.
    expect(passed, findsOneWidget);
    expect(find.text('上位会社面談に合格'), findsOneWidget);
    await _shot(tester, '07a_partner_passed');
    await tester.tap(
      find.byKey(const Key('public-demo-receive-client-result')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-client-contact-verdict')),
      findsOneWidget,
    );
    await _shot(tester, '07b_client_contact');
    await tester.tap(find.byKey(const Key('public-demo-client-contact-close')));
    await tester.pumpAndSettle();
    // 客先も合格: 合格オファーを保持して、参画先を決める（比較画面）.
    expect(find.byKey(const Key('public-demo-join-offer')), findsOneWidget);
    await _shot(tester, '07c_join_offer');
    await tester.tap(
      find.byKey(
        Key(
          'public-demo-join-offer-pick-'
          '${_passedProjectId(tester)}',
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 単価交渉（2026-12-18）: 参画先を選んだら、提示単価のまま受けるか
    // 単価を交渉するかの2択が開く。ここでは提示単価のまま受けて受注する.
    expect(
      find.byKey(const Key('public-demo-decision-option-negotiate')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-accept')),
    );
    await tester.pumpAndSettle();
    // 2026-12-20: 受注の成功は、OKを押させずにトーストで伝える.
    expect(find.byKey(const Key('public-demo-outcome-title')), findsNothing);
    expect(find.textContaining('受注！'), findsWidgets);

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
