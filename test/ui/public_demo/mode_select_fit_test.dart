// 遊び方の選択（新規開始）: どの画面・文字の大きさでも、下の「始める」が
// はみ出さず押せる.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_mode_select_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

void main() {
  for (final size in const [Size(360, 800), Size(360, 640), Size(320, 568)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('${size.width.toInt()}×${size.height.toInt()} 文字$scale倍', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        PublicDemoPlayMode? picked;
        await tester.pumpWidget(
          MaterialApp(
            theme: SesTheme.build(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: PublicDemoModeSelectScreen(onSelect: (mode) => picked = mode),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (size == const Size(360, 800) && scale == 1.0) {
          final position = tester
              .state<ScrollableState>(find.byType(Scrollable))
              .position;
          expect(position.maxScrollExtent, 0);
        }
        final start = find.byKey(
          const Key('public-demo-mode-bankruptcy-start'),
        );
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        expect(tester.getRect(start).bottom, lessThanOrEqualTo(size.height));
        await tester.tap(start);
        expect(picked?.kind, PublicDemoPlayModeKind.untilBankruptcy);
      });
    }
  }
}
