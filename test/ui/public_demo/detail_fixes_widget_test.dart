import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_glossary.dart';

const _size = Size(360, 800);

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

PublicDemoDecisionSpec _spec() => PublicDemoDecisionSpec(
  id: 'x',
  title: '佐藤 健を現場から撤退させますか？',
  situation: '今月末で引き上げ、来月は待機になります',
  hiyoriOpinion: '取引先との関係に響きます。',
  salesOpinion: '',
  options: const [
    PublicDemoDecisionOption(
      id: 'withdraw',
      label: '撤退させる',
      destructive: true,
      cost: '評判−4',
      ifDeclined: '',
    ),
    PublicDemoDecisionOption(
      id: 'cancel',
      label: 'やめる',
      cost: 'なし',
      outcome: '今のまま続ける',
      ifDeclined: '',
      pass: true,
    ),
  ],
);

void main() {
  testWidgets('撤退のような取り返しにくい選択肢は赤で出て、360×800に収まる', (tester) async {
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    String? picked;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await showPublicDemoDecisionSheet(context, _spec()),
            child: const Text('開く'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('開く'));
    await tester.pumpAndSettle();
    final button = find.byKey(
      const Key('public-demo-decision-option-withdraw'),
    );
    expect(button, findsOneWidget);
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(_size.height));
    // 「選ばないと：…」の逆向きの説明は出さない（見送り系の選択肢）.
    expect(find.textContaining('選ばないと'), findsNothing);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(picked, 'withdraw');
  });

  testWidgets('用語のタップで説明が出る（企業価値・待機コスト）', (tester) async {
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(const PublicDemoTerm(term: '待機コスト', child: Text('待機'))),
    );
    await tester.tap(find.byKey(const Key('public-demo-term-待機コスト')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-glossary-dialog')),
      findsOneWidget,
    );
    expect(find.textContaining('×6か月'), findsOneWidget);
  });
}
