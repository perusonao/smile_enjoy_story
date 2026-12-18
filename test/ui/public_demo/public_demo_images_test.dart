// 画像の描画を速く（Owner指摘 2026-12-19）: 顔とちびキャラを決まった少数の
// 大きさで読み込み、公開版の開始時に先読みする.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/ui/asset_paths.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_images.dart';

void main() {
  test('stepFor rounds up to the next step and gives null past the last', () {
    expect(PublicDemoImages.stepFor(44, const [96, 192]), 96);
    expect(PublicDemoImages.stepFor(96, const [96, 192]), 96);
    expect(PublicDemoImages.stepFor(96.5, const [96, 192]), 192);
    expect(PublicDemoImages.stepFor(193, const [96, 192]), isNull);
  });

  test('faces of different small sizes share one decode', () {
    final a = PublicDemoImages.face(
      AssetPaths.portraitSatoKen,
      size: 22,
      devicePixelRatio: 2,
    );
    final b = PublicDemoImages.face(
      AssetPaths.portraitSatoKen,
      size: 40,
      devicePixelRatio: 2,
    );
    expect(a, b);
    expect(a, isA<ResizeImage>());
    expect((a as ResizeImage).width, 96);
    // 元の絵より大きく描くときは元の大きさで読み込む.
    expect(
      PublicDemoImages.face(
        AssetPaths.portraitSatoKen,
        size: 120,
        devicePixelRatio: 3,
      ),
      const AssetImage(AssetPaths.portraitSatoKen),
    );
  });

  test('warm-up covers every decode a face or chibi can ask for', () {
    final providers = PublicDemoImages.warmUpProviders().toSet();
    const ratios = [1.0, 1.5, 2.0, 2.625, 3.0, 3.5];
    for (final ratio in ratios) {
      for (var size = 16.0; size <= 200; size += 2) {
        for (final asset in PublicDemoImages.warmUpFaces) {
          expect(
            providers,
            contains(
              PublicDemoImages.face(asset, size: size, devicePixelRatio: ratio),
            ),
            reason: '$asset at $size x $ratio',
          );
        }
        for (final asset in PublicDemoImages.warmUpChibis) {
          expect(
            providers,
            contains(
              PublicDemoImages.chibi(
                asset,
                height: size,
                devicePixelRatio: ratio,
              ),
            ),
            reason: '$asset at $size x $ratio',
          );
        }
      }
    }
  });

  test('warm-up lists every staff, candidate, hiyori face and every chibi', () {
    expect(
      PublicDemoImages.warmUpFaces.toSet(),
      containsAll([
        ...AssetPaths.candidatePortraits.values,
        AssetPaths.portraitSatoKen,
        AssetPaths.portraitSuzukiAoi,
        AssetPaths.portraitHayakawaMakoto,
        AssetPaths.navigatorNormal,
        AssetPaths.navigatorHomeCompact,
        AssetPaths.navigatorJoy,
        AssetPaths.navigatorCaution,
        AssetPaths.navigatorSerious,
      ]),
    );
    expect(
      PublicDemoImages.warmUpChibis.toSet(),
      AssetPaths.officeChibiByPortrait.values.toSet(),
    );
  });

  testWidgets('every registered image decodes (except the known broken one)', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final path in AssetPaths.all.toSet()) {
        // 壊れた JPEG（手を付けていない. asset_paths.dart の注記を参照）.
        if (path == AssetPaths.eventFirstAssignment) continue;
        final data = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThan(0), reason: path);
        frame.image.dispose();
        codec.dispose();
      }
    });
  });

  testWidgets('PublicDemoImageWarmUp fills the image cache after first frame', (
    tester,
  ) async {
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    cache.clearLiveImages();
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: PublicDemoImageWarmUp(child: SizedBox()),
      ),
    );
    final providers = PublicDemoImages.warmUpProviders();
    final last = providers.last;
    final key = await tester.runAsync(
      () => last.obtainKey(ImageConfiguration.empty),
    );
    for (var i = 0; i < 200 && !cache.containsKey(key!); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    for (final provider in providers) {
      final k = await tester.runAsync(
        () => provider.obtainKey(ImageConfiguration.empty),
      );
      expect(cache.containsKey(k!), isTrue, reason: '$provider');
    }
  });
}
