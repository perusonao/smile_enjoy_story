import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/ui/theme.dart';
import 'package:smile_enjoy_story/ui/widgets/phone_frame.dart';

/// デスクトップ余白: 広い画面では、あとから開く画面やシートも中央の列に収まり、
/// スマホ幅では今までどおり画面いっぱい.
Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      builder: (context, child) => PhoneViewport(child: child!),
      home: PhoneFrame(
        child: Builder(
          builder: (context) => Scaffold(
            key: const Key('home'),
            body: Column(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      fullscreenDialog: true,
                      builder: (_) => const Scaffold(key: Key('route')),
                    ),
                  ),
                  child: const Text('route'),
                ),
                TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const Dialog.fullscreen(
                      child: SizedBox.expand(key: Key('dialog')),
                    ),
                  ),
                  child: const Text('dialog'),
                ),
                TextButton(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (_) => const SizedBox(
                      key: Key('sheet'),
                      height: 100,
                      width: double.infinity,
                    ),
                  ),
                  child: const Text('sheet'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  for (final (size, left, width) in [
    (const Size(360, 800), 0.0, 360.0),
    (const Size(430, 932), 0.0, 430.0),
    (const Size(1440, 900), 505.0, 430.0),
  ]) {
    for (final target in ['route', 'dialog', 'sheet']) {
      testWidgets('${size.width.toInt()}px: $target の幅は${width.toInt()}', (
        tester,
      ) async {
        await _pump(tester, size);
        expect(tester.getRect(find.byKey(const Key('home'))).width, width);
        await tester.tap(find.text(target));
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byKey(Key(target)));
        expect(rect.left, left);
        expect(rect.width, width);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('画面幅を変えても、開いている画面はそのまま', (tester) async {
    await _pump(tester, const Size(1440, 900));
    await tester.tap(find.text('route'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const Key('route'))).width, 390);
  });
}
