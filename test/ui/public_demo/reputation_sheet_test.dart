// 評判の回復手段（2026-12-21）: 評判のシートに、下がる理由（最近の動き）と
// 回復する方法、下限の説明を出す。360×800 でスクロールなしに収まる。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_widgets.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_reputation_sheet.dart';

Future<void> _open(
  WidgetTester tester,
  PublicDemoReputationBadgeData data,
) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const Key('open'),
            onPressed: () => showPublicDemoReputationSheet(context, data),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('下がった理由と回復する方法が読め、下限の説明もある（360×800・スクロールなし）', (tester) async {
    await _open(
      tester,
      const PublicDemoReputationBadgeData(
        value: 0,
        label: '悪い',
        recentLines: [
          '9月 会社の評判 8→0（退職1人 −10／満足度の低い社員3人 −6／契約更新 +1）',
          '8月 会社の評判 18→8（退職1人 −10）',
          '7月 会社の評判 20→18（満足度の低い社員1人 −2）',
        ],
      ),
    );
    expect(
      find.byKey(const Key('public-demo-reputation-sheet-recent')),
      findsOneWidget,
    );
    expect(find.textContaining('退職1人 −10'), findsWidgets);
    // 直近の月は、何が何点動いたかを1行ずつ読める（2026-12-22）.
    expect(
      find.byKey(const Key('public-demo-reputation-sheet-latest')),
      findsOneWidget,
    );
    expect(find.text('・満足度の低い社員3人 −6'), findsOneWidget);
    expect(find.text('・契約更新 +1'), findsOneWidget);
    expect(find.textContaining('7月 会社の評判'), findsNothing);
    expect(
      find.byKey(const Key('public-demo-reputation-sheet-recoveries')),
      findsOneWidget,
    );
    expect(find.textContaining('契約更新が通った月 +1'), findsOneWidget);
    expect(find.textContaining('Pマーク取得で +5'), findsOneWidget);
    expect(find.textContaining('評判が0でも有料求人の応募は1人は来ます'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const Key('public-demo-reputation-sheet')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      scrollable.position.maxScrollExtent,
      0,
      reason: '評判のシートは、スクロールなしに全部読める',
    );
  });

  testWidgets('最近の動きがなければ、その欄は出さない', (tester) async {
    await _open(
      tester,
      const PublicDemoReputationBadgeData(value: 50, label: 'ふつう'),
    );
    expect(
      find.byKey(const Key('public-demo-reputation-sheet-recent')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('public-demo-reputation-sheet-recoveries')),
      findsOneWidget,
    );
  });
}
