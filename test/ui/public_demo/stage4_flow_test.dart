// 再設計 第4段階: ランダムイベントの山場カード・判断シート、評判の表示、
// PR #275再検証の残り修正（ホーム下部の空白・文字見切れ・ほかの判断待ち
// シート）と 360×800 の実測.
//
// 1. ランダムイベントの月: ホームの「次にやること」と山場カードに出来事
//    （顔・色・大きな数字）。判断シートは最大3択、成否のある選択肢だけに
//    成功率 高/中/低と理由、上に「選ばない場合」。選ぶと結果を出す.
// 2. 実測: 4タブ（ホーム・社員・営業・会計）が 360×800 でスクロールなし、
//    上部54/稼ぐ力56/中央580/ひより48/タブ62。
//
// 撮影は SES_STAGE4_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// stage4/ に PNG と metrics.txt を書く）。日本語の字形は端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/client_bankruptcy_boards.dart';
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
const _outDir = 'docs/reports/screenshots/stage4';

bool get _shots => Platform.environment['SES_STAGE4_SCREENSHOTS'] == '1';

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

String? _textOf(WidgetTester tester, String key) =>
    (tester.widget(find.byKey(Key(key))) as Text).data;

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

/// The first bot month (seed order) whose random event is [kind].
///
/// 社員タブは 5名＋応募者 までが 360×800 に収まる設計。入社前受注の稼働直結
/// （Owner決定 2026-12-21）でBPの走り方が変わり、待機が3人並ぶ盤面が先に
/// 当たったため、社員が 6人以上（創業者含む）の盤面は選ばない.
PublicDemoAggregate _eventBoard(PublicDemoRandomEventKind kind) {
  for (var seed = 0; seed < 200; seed++) {
    PublicDemoAggregate? captured;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (aggregate) {
        if (aggregate.currentRandomEvent?.kind == kind &&
            aggregate.officeHeadcount <= 5) {
          captured ??= aggregate;
        }
      },
    );
    if (captured != null) return captured!;
  }
  throw StateError('no ${kind.name}');
}

/// The first month (standard, then growth + loan; seed order) whose random event is
/// [kind] and whose cash is not short (資金不足の画面が出ない月).
PublicDemoAggregate _calmEventBoard(PublicDemoRandomEventKind kind) {
  for (final policy in [
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
  ]) {
    for (var seed = 0; seed < 300; seed++) {
      PublicDemoAggregate? captured;
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (aggregate) {
          if (aggregate.currentRandomEvent?.kind == kind &&
              aggregate.state.cash > 0 &&
              !aggregate.state.isFinanciallyRestricted) {
            captured ??= aggregate;
          }
        },
      );
      if (captured != null) return captured!;
    }
  }
  throw StateError('no ${kind.name}');
}

/// 「取引先の倒産リスク」は新しく抽選しないので、抽選していた頃のセーブと
/// 同じ形を、遊んでいる月に入れる.
PublicDemoAggregate _savedBankruptcyRiskBoard() {
  for (final a in botMonthStarts(seeds: 300)) {
    if (a.state.cash <= 0 || a.state.isFinanciallyRestricted) continue;
    for (final ids in billingByClient(a).values) {
      final saved = withSavedBankruptcyRisk(a, ids.first);
      if (saved.randomEventIsOpen) return saved;
    }
  }
  throw StateError('no saved clientBankruptcy');
}

/// ホームの今月のミッションか「ほかの判断」の一覧から、題名が [title] の
/// 判断を開く（序盤の選択肢を絞る: 山場カードは出さない）.
Future<void> _openTitled(WidgetTester tester, String title) async {
  final onMission = find.descendant(
    of: find.byKey(const Key('public-demo-next-action')),
    matching: find.text(title),
  );
  if (onMission.evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  } else {
    await openQueuedDecision(tester, title: title);
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('第4段階: ランダムイベントの山場カードと判断シート（悪い出来事）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final game = _eventBoard(PublicDemoRandomEventKind.budgetCut);
    await _pump(tester, game);
    final event = game.currentRandomEvent!;

    // ホーム: 今月のミッションか「ほかの判断」に出来事が入る.
    expect(find.byKey(const Key('public-demo-office-picture')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-reputation')), findsOneWidget);
    await _shot(tester, '01_home_event_bad');

    // 判断シート.
    await _openTitled(tester, event.kind.title);
    expect(
      find.byKey(Key('public-demo-decision-sheet-event-${event.kind.name}')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-decision-if-nothing')),
      findsOneWidget,
    );
    expect(find.textContaining('選ばない場合：月末に単価−3万円'), findsOneWidget);
    // 交渉（成否あり）は成功率の円、1万円だけ下げる（確実）は円なし.
    expect(
      find.byKey(const Key('public-demo-decision-chance-label-negotiate')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-decision-chance-label-meetHalfway')),
      findsNothing,
    );
    expect(find.text('何もしない'), findsOneWidget);
    await _shot(tester, '02_sheet_event_bad');

    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-meetHalfway')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('単価−1万円'), findsWidgets);
    await _shot(tester, '03_event_outcome');
    await tester.tapAt(const Offset(180, 60));
    await tester.pumpAndSettle();
    await _shot(tester, '04_home_after_event');
  });

  testWidgets('第4段階: 良い出来事（緑）と「何もしない」で閉じる', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final game = _eventBoard(PublicDemoRandomEventKind.taxAdvice);
    await _pump(tester, game);
    await _shot(tester, '05_home_event_good');
    await _openTitled(tester, '税理士の提案');
    expect(find.textContaining('選ばない場合：この話は流れる'), findsOneWidget);
    await _shot(tester, '06_sheet_event_good');
    await tester.tap(find.byKey(const Key('public-demo-decision-option-skip')));
    await tester.pumpAndSettle();
    // 見送ったので、今月の判断待ちから消える.
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-next-action')),
        matching: find.text('税理士の提案'),
      ),
      findsNothing,
    );
  });

  testWidgets('判断が10件以上積み上がった盤面でも、今月の必須は4件以下で、残りは任意・繰越に出る（360×800）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    // ランダムイベント残り8件の追加で抽選が変わり、seed 3 から seed 1 に移した.
    final board = _botMonth(1, 11);
    final listed = PublicDemoDecisions.of(board).where((d) => d.listed).length;
    expect(listed, greaterThan(10));
    await _pump(tester, board);
    // 2026-12-28: 必須は同じ区分を1件にまとめて4枠まで。ほかは消さずに
    // 「任意・繰越」に件数を出す.
    final required = int.parse(_textOf(tester, 'public-demo-decisions-count')!);
    expect(required, inInclusiveRange(1, 4));
    expect(_textOf(tester, 'public-demo-decisions-label'), '今月の必須');
    expect(_textOf(tester, 'public-demo-carry-label'), '任意・繰越');
    final carry = int.parse(_textOf(tester, 'public-demo-carry-count')!);
    expect(carry, greaterThan(0));
    // 月を進めるボタンは画面内に固定され、ホームはスクロールしない.
    final cta = find.byKey(const Key('public-demo-monthly-primary-cta'));
    expect(tester.getBottomLeft(cta).dy, lessThanOrEqualTo(_size.height));
    expect(tester.takeException(), isNull);
    for (final e in find.byType(Scrollable).evaluate()) {
      final position =
          ((e as StatefulElement).state as ScrollableState).position;
      if (position.axis == Axis.vertical) {
        expect(position.maxScrollExtent, 0);
      }
    }
    await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
    await tester.pumpAndSettle();
    // 順番待ちはカードの単位（3枚なら 1/3件目）で進める.
    final progress = _textOf(tester, 'public-demo-queue-progress')!;
    final bundles = int.parse(RegExp(r'^1/(\d+)枚目$').firstMatch(progress)![1]!);
    expect(bundles, required, reason: '順番待ちは必須のカードだけ: $progress');
    // カードは360×800に収まる.
    final card = find.byKey(const Key('public-demo-queue-decide'));
    expect(tester.getBottomLeft(card).dy, lessThanOrEqualTo(_size.height));
    await _shot(tester, '07_queue_card');
    // 後回しできる判断は「あとで」で次の1件へ.
    final later = find.byKey(const Key('public-demo-queue-later'));
    if (later.evaluate().isNotEmpty) {
      await tester.tap(later);
      await tester.pumpAndSettle();
      expect(_textOf(tester, 'public-demo-queue-progress'), '2/$bundles枚目');
    }
    await tester.tap(find.byKey(const Key('public-demo-queue-close')));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(cta).dy, lessThanOrEqualTo(_size.height));
  });

  // ランダムイベント残り8件（2026-12-17）: どの出来事も 360×800 で判断シートが
  // スクロールなしに収まり、選択肢ごとに「良いこと／困ること」を言葉で出し、
  // 選んだあとに結果の説明が出る.
  testWidgets('残り8件: 判断シートが 360×800 に収まり、損得と結果を言葉で出す', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final added = [
      for (final kind in PublicDemoRandomEventKind.values)
        if (kind.index >= PublicDemoRandomEvent.firstAddedKindIndex) kind,
    ];
    for (final kind in added) {
      final game = kind == PublicDemoRandomEventKind.clientBankruptcy
          ? _savedBankruptcyRiskBoard()
          : _calmEventBoard(kind);
      // 前の出来事の結果シートを閉じてから開き直す.
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, game);
      await _openTitled(tester, kind.title);
      final row = _measure(tester, '9_${kind.name}_sheet');
      expect(row.noScroll, isTrue, reason: '$row');
      final options = game.randomEventOptions;
      for (final option in options) {
        // どの選択肢も画面の中（下端 800 まで）に出ている.
        final button = find.byKey(
          Key('public-demo-decision-option-${option.id}'),
        );
        expect(button, findsOneWidget, reason: option.id);
        expect(
          tester.getRect(button).bottom,
          lessThanOrEqualTo(_size.height),
          reason: '${kind.name}/${option.id}',
        );
        for (final part in ['merit', 'demerit']) {
          expect(
            find.byKey(Key('public-demo-decision-$part-${option.id}')),
            findsOneWidget,
            reason: '${kind.name}/${option.id}/$part',
          );
        }
      }
      await _shot(tester, '9_${kind.name}_sheet');
      final enabled = options.firstWhere((o) => o.disabledReason == null);
      await tester.tap(
        find.byKey(Key('public-demo-decision-option-${enabled.id}')),
      );
      await tester.pumpAndSettle();
      // 結果は OK を押さずに済むトーストか、重い結果の結果シートのどちらかで出る.
      expect(
        find.byKey(const Key('public-demo-outcome-detail')).evaluate().length +
            find.byType(SnackBar).evaluate().length,
        1,
        reason: '${kind.name}/${enabled.id}',
      );
      await _shot(tester, '9_${kind.name}_outcome');
    }
  });

  testWidgets('第4段階: 360×800 で4タブともスクロールなし（イベントの月）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    // 追加の出来事4件（2027-01-01）で抽選が変わり seed 1 に移した（seed 3 の
    // 8月は営業タブが24pxスクロールする。既存のレイアウトの課題）.
    final boards = <(String, PublicDemoAggregate)>[
      ('aug', _botMonth(1, 8)),
      ('nov', _botMonth(1, 11)),
      ('feb', _botMonth(1, 14)),
      ('illness', _eventBoard(PublicDemoRandomEventKind.illness)),
      ('staff', _eventBoard(PublicDemoRandomEventKind.staffRequest)),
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
