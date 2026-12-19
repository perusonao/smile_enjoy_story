// 「入社・初参画！」のお知らせに絵が出ること（Owner指示 2026-12-19）.
//
// 以前の `events/first_assignment.jpg` は途中で切れた壊れた JPEG で、
// お知らせには代わりのアイコン（Icons.campaign_outlined）が出ていた.
// ここでは月の流れ（public_demo_screen_month_flow.dart の may()）と同じ
// 引数でお知らせを開き、絵がデコードされて描かれ、代わりのアイコンが
// 出ていないことを 360×800 で確かめる.
//
// SES_FIRST_ASSIGNMENT_SCREENSHOTS=1 のときは画面を
// docs/reports/screenshots/first-assignment-image/ に保存する（確認用）.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/ui/asset_paths.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_event_dialog.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

const _imageKey = Key('public-demo-first-assignment-image');
final _boundaryKey = GlobalKey();
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];
const _outDir = 'docs/reports/screenshots/first-assignment-image';

bool get _shots =>
    Platform.environment['SES_FIRST_ASSIGNMENT_SCREENSHOTS'] == '1';

Future<void> _loadFont() async {
  final path = _fontPaths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return;
  final bytes = File(path).readAsBytesSync();
  for (final family in [SesTheme.fontFamily, 'Roboto']) {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await loader.load();
  }
}

Future<void> _openNotice(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      builder: (context, child) =>
          RepaintBoundary(key: _boundaryKey, child: child),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const PublicDemoEventDialog(
                  title: '入社・初参画！',
                  imageAsset: AssetPaths.eventFirstAssignment,
                  imageKey: _imageKey,
                  message: '斎藤拓也さんが入社し、案件への参画を開始しました。',
                  nextAction: '参画中メンバーの翌月発注を確認しましょう。',
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  // 画像のデコードは本物の非同期処理なので、テストの偽の時計の外で待つ.
  await tester.runAsync(() async {
    final element = tester.element(find.byKey(_imageKey));
    await precacheImage(
      const AssetImage(AssetPaths.eventFirstAssignment),
      element,
      onError: (error, stackTrace) {},
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (!_shots) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundaryKey),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  final dir = Directory(_outDir)..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
}

void main() {
  setUpAll(() async {
    if (_shots) await _loadFont();
  });

  testWidgets('the first assignment picture is the same size as the other '
      'event pictures and decodes', (tester) async {
    await tester.runAsync(() async {
      final data = await rootBundle.load(AssetPaths.eventFirstAssignment);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
      );
      final frame = await codec.getNextFrame();
      // ほかの出来事の絵はすべて高さ 177px（幅 164〜221px）.
      expect(frame.image.height, 177);
      expect(frame.image.width, inInclusiveRange(164, 221));
      frame.image.dispose();
      codec.dispose();
    });
  });

  testWidgets('the 入社・初参画！ notice draws its picture, not the fallback '
      'icon, at 360x800', (tester) async {
    await _openNotice(tester, const Size(360, 800));

    expect(find.text('入社・初参画！'), findsOneWidget);
    final raw = tester.widget<RawImage>(
      find.descendant(
        of: find.byKey(_imageKey),
        matching: find.byType(RawImage),
      ),
    );
    expect(raw.image, isNotNull, reason: 'the picture did not decode');
    expect(find.byIcon(Icons.campaign_outlined), findsNothing);
    // 小さな絵の枠（56×56）に収まっている.
    expect(tester.getSize(find.byKey(_imageKey)), const Size(56, 56));
    expect(tester.takeException(), isNull);
    await _shot(tester, 'notice-360x800');
  });
}
