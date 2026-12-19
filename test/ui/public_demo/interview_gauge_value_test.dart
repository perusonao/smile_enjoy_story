import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_interview_game_view.dart';

/// Owner実プレイ指摘 2026-12-19: 面談画面の手応えゲージ右端の「100」が
/// 「10」と「0」に折り返して見切れていた。360×800 でも、文字を大きくしても、
/// 数値は1行で収まる.
void main() {
  Future<void> pumpGauge(
    WidgetTester tester,
    int value, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 800),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: PublicDemoInterviewGauge(value: value),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final scale in [1.0, 1.3]) {
    for (final value in [0, 7, 69, 100]) {
      testWidgets('手応え $value は1行（文字倍率 $scale・360幅）', (tester) async {
        await pumpGauge(tester, value, textScale: scale);
        final finder = find.byKey(
          const Key('public-demo-interview-gauge-value'),
        );
        expect(finder, findsOneWidget);
        expect(tester.takeException(), isNull);
        final size = tester.getSize(finder);
        // 1行の高さ（26pt × 行間）を超えない＝折り返していない.
        expect(size.height, lessThan(26 * 1.5 * scale + 1));
        final render = tester.renderObject<RenderBox>(finder);
        expect(render.hasSize, isTrue);
        // 画面の右端（360）からはみ出さない.
        expect(tester.getTopRight(finder).dx, lessThanOrEqualTo(360));
        expect(find.text('$value'), findsOneWidget);
      });
    }
  }
}
