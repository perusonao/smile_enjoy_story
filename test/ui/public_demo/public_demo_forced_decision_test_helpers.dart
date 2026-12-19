// 強制判断（Owner決定 2026-12-19）のテスト補助。
//
// 5月の創業融資・追加融資・3月の来期の方針と、初回だけ強制の取引先拡大・採用活動は、答えるまで「月を進める」が
// 判断シートを開いて止まる。月末処理そのものを調べる通しのテストは、その
// シートで「見送る」側を選び、もう一度押して先へ進む.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// (判断シートの id, 見送る側の選択肢の id).
const _forcedSheets = <(String, String)>[
  ('story-foundingLoan', 'skip'),
  ('story-yearEnd', 'solidify'),
  ('event-extraLoan', 'skip'),
  // 初回だけ強制（Owner決定 2026-12-19）: 取引先拡大・採用活動は「しない」で答える.
  ('prospect', 'prospect:none'),
  ('recruit', 'recruit:later'),
];

/// 強制判断のシートが開いていれば、見送る側で答える。答えたら `true`.
///
/// 必須の判断が2件以上残っていると、1件ずつのカード（n/N件目）が先に出る
/// （Owner決定 2026-12-20）。カードが出ていれば「判断する」で判断シートへ進み、
/// 次のカードが続けば、出なくなるまで1件ずつ答える.
Future<bool> answerForcedDecisionIfOpen(WidgetTester tester) async {
  var answered = false;
  for (var n = 0; n < _forcedSheets.length + 3; n++) {
    final decide = find.byKey(const Key('public-demo-queue-decide'));
    if (decide.evaluate().isNotEmpty) {
      await tester.tap(decide);
      await tester.pumpAndSettle();
    }
    var hit = false;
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
      hit = true;
      answered = true;
      break;
    }
    if (!hit) break;
  }
  return answered;
}

/// 月末のボタンを押す。強制判断で止められたら答えて、もう一度押す（強制判断が
/// 複数あれば、1つずつ答えて押し直す）.
Future<void> tapMonthCloseCta(WidgetTester tester, Finder target) async {
  await tester.tap(target);
  await tester.pump();
  await tester.pumpAndSettle();
  for (var i = 0; i < _forcedSheets.length; i++) {
    if (!await answerForcedDecisionIfOpen(tester)) return;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pump();
    await tester.pumpAndSettle();
  }
}
