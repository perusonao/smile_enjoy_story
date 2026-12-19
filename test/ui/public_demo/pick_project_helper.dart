import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// 「案件紹介」を押すと出る案件の一覧（判断シート）から、先頭の案件を選ぶ.
/// （2026-12-20: 見込み最大を黙って選ぶのをやめ、一覧から選ぶ形にした）
Future<void> pickFirstProject(WidgetTester tester, {bool settle = true}) async {
  await tester.pumpAndSettle(); // シートが開き切るまで待つ.
  final options = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(
          'public-demo-decision-option-propose:',
        ),
  );
  expect(options, findsWidgets, reason: '案件の一覧が出ていない');
  await tester.tap(options.first);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // トーストが消えるまで待たない.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }
}

/// 「上位会社面談」ボタンを押したあとの一本道（2026-12-20: 全入口が判断シート→
/// 面談シーン→客先面談の結果連絡に統一された）を、本人だけで受ける形で最後まで
/// 進める. 参画先を選び、単価はそのまま受けて、受注まで終える.
/// [join] が false のときは、参画先の選択シートを閉じて止める（客先は合格のまま）.
Future<void> playLedgerInterviews(
  WidgetTester tester, {
  bool join = true,
}) async {
  Future<void> settle() async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  final alone = find.byKey(const Key('public-demo-decision-option-alone'));
  if (alone.evaluate().isNotEmpty) {
    await tester.tap(alone);
    await settle();
  }
  final close = find.byKey(const Key('public-demo-client-contact-close'));
  for (var step = 0; step < 40 && close.evaluate().isEmpty; step++) {
    final receive = find.byKey(const Key('public-demo-receive-client-result'));
    final next = find.byKey(const Key('public-demo-interview-next'));
    final support = find.byKey(const Key('public-demo-interview-move-support'));
    if (receive.evaluate().isNotEmpty) {
      await tester.tap(receive);
    } else if (support.evaluate().isNotEmpty) {
      await tester.tap(support);
    } else if (next.evaluate().isNotEmpty) {
      await tester.tap(next);
    } else {
      break;
    }
    await settle();
  }
  expect(close, findsOneWidget, reason: '客先の結果連絡まで進めなかった');
  await tester.tap(close);
  await settle();
  if (!join) {
    final later = find.byKey(const Key('public-demo-join-offer-close'));
    if (later.evaluate().isNotEmpty) {
      await tester.tap(later);
      await settle();
    }
    return;
  }
  final pick = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(
          'public-demo-join-offer-pick-',
        ),
  );
  if (pick.evaluate().isNotEmpty) {
    await tester.tap(pick.first);
    await settle();
  }
  // 単価の交渉の前の「そのまま受ける」で、受注まで終える.
  final accept = find.byKey(const Key('public-demo-decision-option-accept'));
  if (accept.evaluate().isNotEmpty) {
    await tester.tap(accept);
    await settle();
  }
}
