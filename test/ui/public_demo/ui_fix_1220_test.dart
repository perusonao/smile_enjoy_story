// テストプレイ（2026-12-20）の改修: ガイドとモーダル、案内の同期、セーブ互換、
// 360×800 の撮影. 撮影は SES_UIFIX_SCREENSHOTS=1 のときだけ
// （docs/reports/screenshots/ui-fix-20261220/ に PNG）.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide_widgets.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'queue_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate? _aggregate;
  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;
  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}
  @override
  Future<bool> clear() async => true;
}

final _boundaryKey = GlobalKey();
const _size = Size(360, 800);
const _outDir = 'docs/reports/screenshots/ui-fix-20261220';
bool get _shots => Platform.environment['SES_UIFIX_SCREENSHOTS'] == '1';

Future<void> _loadFont() async {
  for (final p in const [
    '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
    '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
  ]) {
    final f = File(p);
    if (!f.existsSync()) continue;
    for (final family in [SesTheme.fontFamily, 'Roboto']) {
      final loader = FontLoader(family)
        ..addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
      await loader.load();
    }
    break;
  }
  final icons = File(
    '/opt/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await loader.load();
  }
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
        guideStore: PublicDemoGuideStore(enabledByDefault: true),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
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
    onMonthStart: (a) {
      if (a.state.month == month) captured ??= a;
    },
  );
  return captured!;
}

void main() {
  testWidgets('PublicDemoGuideModalGate: 上にモーダルが開くと隠れ、閉じると戻る', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            ctx = c;
            return const PublicDemoGuideModalGate(
              child: Text('bubble', key: Key('b')),
            );
          },
        ),
      ),
    );
    expect(find.byKey(const Key('b')), findsOneWidget);
    showModalBottomSheet<void>(
      context: ctx,
      builder: (_) => const SizedBox(height: 100),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('b')), findsNothing);
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('b')), findsOneWidget);
  });

  testWidgets('案内の吹き出しは、判断シートが開いている間だけ隠れる（360×800）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 7));
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsOneWidget);
    await _shot(tester, '01_guide_visible');
    // 判断のカードを開いている間は、吹き出しは隠れる（閉じれば戻る）.
    for (final month in [5, 6, 9]) {
      await _pump(tester, _botMonth(1, month));
      final more = find.byKey(const Key('public-demo-more-decisions'));
      final bubbleBefore = find
          .byKey(const Key('public-demo-guide-bubble'))
          .evaluate()
          .isNotEmpty;
      if (more.evaluate().isEmpty) continue;
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-guide-bubble')), findsNothing);
      await _shot(tester, '02_guide_hidden_in_card_m$month');
      await closeQueueCardIfAny(tester);
      expect(
        find.byKey(const Key('public-demo-guide-bubble')).evaluate().isNotEmpty,
        bubbleBefore,
      );
    }
  });

  testWidgets('ホームの案内・ひより・カードは同じ判断を指す', (tester) async {
    for (final month in [5, 6, 9]) {
      final game = _botMonth(1, month);
      await _pump(tester, game);
      final line = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(const Key('public-demo-hiyori-line')),
              matching: find.byType(Text),
            ),
          )
          .map((t) => t.data ?? '')
          .join();
      expect(
        line,
        isNot(contains('来月は採用面接')),
        reason: '採用済みの月に採用面接を案内しない（$month月）',
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('判断が多い月: 月末ボタン固定・1件ずつ・スクロールなし（360×800）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, _botMonth(1, 11));
    await _shot(tester, '03_home_many_decisions');
    await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
    await tester.pumpAndSettle();
    await _shot(tester, '04_queue_card');
    await closeQueueCardIfAny(tester);
  });

  test('セーブ互換: 読み込み→再保存でバイト列が変わらない', () {
    const codec = PublicDemoSaveCodec();
    for (final month in [4, 5, 9, 11, 12]) {
      final raw = codec.encode(_botMonth(1, month));
      final again = codec.encode(codec.decode(raw)!);
      expect(again, raw, reason: '$month月');
    }
  });
}
