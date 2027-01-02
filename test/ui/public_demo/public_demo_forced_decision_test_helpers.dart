// 強制判断（Owner決定 2026-12-19）のテスト補助。
//
// 5月の創業融資・追加融資・3月の来期の方針と、初回だけ強制の取引先拡大・採用活動は、答えるまで「月を進める」が
// 判断シートを開いて止まる。月末処理そのものを調べる通しのテストは、その
// シートで「見送る」側を選ぶ（答え終えれば同じ押下で月末へ進む. 2027-01-02）.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

/// (判断シートの id, 見送る側の選択肢の id).
const _forcedSheets = <(String, String)>[
  ('story-foundingLoan', 'skip'),
  ('story-yearEnd', 'solidify'),
  ('event-extraLoan', 'skip'),
  // 初回だけ強制（Owner決定 2026-12-19）: 取引先拡大・採用活動は「しない」で答える.
  ('prospect', 'prospect:none'),
  ('recruit', 'recruit:later'),
  // 帰社日（Owner決定 2026-12-20）: 毎月の決め方。通しのテストは何も起きない「廃止」で答える.
  ('return-day-monthly', 'return:abolished'),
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
      var choice = find.byKey(Key('public-demo-decision-option-$option'));
      // 帰社日: 前回が「廃止」なら、廃止は「前回と同じ」として出る.
      if (choice.evaluate().isEmpty && option == 'return:abolished') {
        choice = find.byKey(
          const Key('public-demo-decision-option-return:same'),
        );
      }
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
      // 帰社日の廃止は、確認を1回挟む（2026-12-21）.
      final confirm = find.byKey(
        const Key('public-demo-decision-sheet-return-day-abolish-confirm'),
      );
      if (confirm.evaluate().isNotEmpty) {
        final ok = find.byKey(
          const Key('public-demo-decision-option-return:abolished'),
        );
        await tester.ensureVisible(ok);
        await tester.tap(ok);
        await tester.pumpAndSettle();
      }
      hit = true;
      answered = true;
      break;
    }
    if (!hit) break;
  }
  return answered;
}

/// 月末の資金ショートの判断シートへの答え方（テストごとに決める）.
enum RescueAnswer {
  /// 緊急融資を受けて、演出を閉じる（既定. 続きを調べるテスト用）.
  borrow,

  /// 受けずにゲームオーバー（ゲームオーバー画面は閉じてホームへ戻る）.
  gameOver,

  /// 答えずにシートを開いたまま残す（その判断そのものを調べるテスト用）.
  leaveOpen,
}

/// 月末の締めのあとに資金ショートの判断シートが出たときの、既定の答え方.
/// テストファイルごと（アイソレートごと）に、`main()` の先頭で決める.
RescueAnswer rescueAnswer = RescueAnswer.borrow;

/// 月末の資金ショート（Owner決定 2026-12-20）の判断シートが開いていれば答える.
/// [answer]（省略時は [rescueAnswer]）が borrow なら緊急融資を受けて演出を
/// 閉じ、gameOver なら受けずに終える. 答えたら `true`.
Future<bool> resolveRescueIfOpen(
  WidgetTester tester, {
  RescueAnswer? answer,
}) async {
  final how = answer ?? rescueAnswer;
  if (how == RescueAnswer.leaveOpen) return false;
  final borrow = how == RescueAnswer.borrow;
  // 月次レポートが先に開いていて、判断待ちなら、レポートを閉じて判断へ進む.
  final report = find.byKey(const Key('public-demo-monthly-report-dialog'));
  final screen = find.byType(
    PublicDemo01PlaceholderScreen,
    skipOffstage: false,
  );
  if (report.evaluate().isNotEmpty && screen.evaluate().isNotEmpty) {
    final pending = ((tester.state(screen) as dynamic).s as PublicDemoState)
        .isRescuePending;
    if (pending) {
      await tester.tap(
        find.byKey(const Key('public-demo-monthly-report-dismiss')),
      );
      await tester.pumpAndSettle();
    }
  }
  final sheet = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(
          'public-demo-decision-sheet-rescue-',
        ),
  );
  if (sheet.evaluate().isEmpty) return false;
  final id = borrow ? 'borrow' : 'gameover';
  final choice = find.byKey(Key('public-demo-decision-option-$id'));
  await tester.ensureVisible(choice);
  await tester.pumpAndSettle();
  await tester.tap(choice);
  await tester.pumpAndSettle();
  if (!borrow) {
    // ゲームオーバー画面が出たら「会社の様子を見る」でホームへ戻る
    // （続きのテストがホームの終了カードを調べられるように）.
    final review = find.byKey(const Key('public-demo-game-over-review'));
    if (review.evaluate().isNotEmpty) {
      await tester.tap(review);
      await tester.pumpAndSettle();
    }
    return true;
  }
  final close = find.byKey(const Key('public-demo-rescue-effect-close'));
  if (close.evaluate().isNotEmpty) {
    await tester.tap(close);
    await tester.pumpAndSettle();
  }
  return true;
}

/// 画面が今進めている月（締め終えたかの判定に使う）.
int? _monthOnScreen(WidgetTester tester) {
  final screen = find.byType(
    PublicDemo01PlaceholderScreen,
    skipOffstage: false,
  );
  if (screen.evaluate().isEmpty) return null;
  return ((tester.state(screen) as dynamic).s as PublicDemoState).month;
}

/// 月末のボタンを押す。強制判断で止められたら答える（答え終えれば同じ押下で
/// 月が進む。新しい対応が出て止まったら、もう一度押す）。資金ショートの判断が出たら、融資を
/// 受けて（演出を閉じて）終わる（そこから先の月へは進めない）.
/// 答え方は [rescueAnswer].
Future<void> tapMonthCloseCta(WidgetTester tester, Finder target) async {
  final month = _monthOnScreen(tester);
  await tester.tap(target);
  await tester.pump();
  await tester.pumpAndSettle();
  if (await resolveRescueIfOpen(tester)) return;
  for (var i = 0; i < _forcedSheets.length; i++) {
    if (!await answerForcedDecisionIfOpen(tester)) return;
    // 答え終えると、同じ押下で月が進む（2027-01-02）.
    if (_monthOnScreen(tester) != month) {
      await resolveRescueIfOpen(tester);
      return;
    }
    // 同じ押下で月末の確認まで進んだら、確認はテスト側で進める.
    if (find
        .byKey(const Key('public-demo-month-guard-warning-dialog'))
        .evaluate()
        .isNotEmpty) {
      return;
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pump();
    await tester.pumpAndSettle();
    if (await resolveRescueIfOpen(tester)) return;
  }
}

/// 帰社日（Owner決定 2026-12-20）の毎月の判断を、先に「廃止」で答え済みにする
/// （月末処理そのものを調べる画面テスト用）.
PublicDemoAggregate? withReturnDayAnswered(PublicDemoAggregate? aggregate) {
  if (aggregate == null) return null;
  if (aggregate.returnDayBlockReason != null) return aggregate;
  return aggregate.chooseReturnDay(
    PublicDemoReturnDayPolicy.abolished,
    markChosen: true,
  );
}

/// 必須の判断を、見送る側で答え済みにする（ガイドは必須の判断を最優先で案内
/// するので、その先の案内を調べる画面テスト用）.
PublicDemoAggregate withMandatoryAnswered(PublicDemoAggregate aggregate) {
  var game = aggregate;
  for (final (sheet, option) in _forcedSheets) {
    final decision = PublicDemoDecisions.forcedOf(game)
        .where((d) => d.id == sheet)
        .firstOrNull;
    if (decision == null) continue;
    game = PublicDemoDecisions.apply(game, decision, option).aggregate;
  }
  return game;
}
