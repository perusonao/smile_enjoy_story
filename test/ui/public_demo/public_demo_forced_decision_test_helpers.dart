// 強制判断（Owner決定 2026-12-19）のテスト補助。
//
// 5月の創業融資・追加融資・3月の来期の方針は、答えるまで「月を進める」が
// 判断シートを開いて止まる。月末処理そのものを調べる通しのテストは、その
// シートで「見送る」側を選び、もう一度押して先へ進む.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// (判断シートの id, 見送る側の選択肢の id).
const _forcedSheets = <(String, String)>[
  ('story-foundingLoan', 'skip'),
  ('story-yearEnd', 'solidify'),
  ('event-extraLoan', 'skip'),
];

/// 強制判断のシートが開いていれば、見送る側で答える。答えたら `true`.
Future<bool> answerForcedDecisionIfOpen(WidgetTester tester) async {
  for (final (sheet, option) in _forcedSheets) {
    if (find
        .byKey(Key('public-demo-decision-sheet-$sheet'))
        .evaluate()
        .isEmpty) {
      continue;
    }
    final choice = find.byKey(Key('public-demo-decision-option-$option'));
    await tester.ensureVisible(choice);
    await tester.pumpAndSettle();
    await tester.tap(choice);
    await tester.pumpAndSettle();
    return true;
  }
  return false;
}

/// 月末のボタンを押す。強制判断で止められたら答えて、もう一度押す.
Future<void> tapMonthCloseCta(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pump();
  await tester.pumpAndSettle();
  if (await answerForcedDecisionIfOpen(tester)) {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
  }
}
