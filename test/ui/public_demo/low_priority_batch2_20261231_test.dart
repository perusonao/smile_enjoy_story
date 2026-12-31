// 低優先度バッチ2（2026-12-31）: 名前欠け・ポップアップ文面重複・ダイアログ幅.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_person_name.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_event_dialog.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

void _size(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<double> _dialogWidth(WidgetTester tester, Widget dialog) async {
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: SesTheme.build(),
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () =>
              showDialog<void>(context: context, builder: (_) => dialog),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return tester
      .getSize(
        find
            .descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            )
            .first,
      )
      .width;
}

void main() {
  for (final width in [360.0, 390.0]) {
    testWidgets('ダイアログの幅がそろう（画面幅$width）', (tester) async {
      _size(tester, width);
      final widths = [
        await _dialogWidth(
          tester,
          const AlertDialog(title: Text('短い'), content: Text('a')),
        ),
        await _dialogWidth(tester, AlertDialog(content: Text('長い文' * 40))),
        await _dialogWidth(
          tester,
          const PublicDemoEventDialog(
            title: '案件を受注しました',
            imageAsset: 'none.png',
            message: 'm',
            nextAction: 'n',
          ),
        ),
      ];
      expect(widths, everyElement(width - SesTheme.dialogSideInset * 2));
    });
  }

  testWidgets('長い人名は「…」で欠けない', (tester) async {
    const name = 'オリベイラ ガブリエル';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 100,
            child: PublicDemoPersonName(name, style: TextStyle(fontSize: 16)),
          ),
        ),
      ),
    );
    final paragraph = tester.renderObject<RenderParagraph>(find.text(name));
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(tester.getSize(find.byType(PublicDemoPersonName)).width, 100);
  });

  testWidgets('選択肢の2行目と同じ文は、もう一度出さない', (tester) async {
    _size(tester, 360);
    const line = '満足度+5・評判+2';
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPublicDemoDecisionSheet(
                context,
                PublicDemoDecisionSpec(
                  id: 'x',
                  title: 't',
                  situation: 's',
                  hiyoriOpinion: 'h',
                  salesOpinion: 'o',
                  options: const [
                    PublicDemoDecisionOption(
                      id: 'a',
                      label: 'l',
                      cost: '行動1',
                      outcome: line,
                      merit: line,
                      demerit: '行動1回使う',
                      ifDeclined: '',
                    ),
                  ],
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining(line), findsOneWidget);
    expect(find.textContaining('行動1回使う'), findsOneWidget);
  });
}
