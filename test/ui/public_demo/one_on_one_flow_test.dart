// 1on1ミニゲーム（Owner決定 2026-12-19）: 社員カードから「1on1で話す」を選ぶと、
// 社員の顔と様子（表情・一言）が出て、聞き方を3択で選ぶ3問。選ぶたびに本音
// ゲージと表情・一言が変わり、最後に分かったことと月末の満足度の増減が出る。
// 行動1は最初の質問に答えたとき1回だけ。途中で閉じても今月中は続きから。
// 360×800 でスクロールなしに収まる.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_one_on_one_game.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_one_on_one_test_helpers.dart';
import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;
  int saves = 0;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async {
    aggregate = next;
    saves++;
  }

  @override
  Future<bool> clear() async => true;
}

const _size = Size(360, 800);

Future<void> _pump(WidgetTester tester, _MemorySaveService save) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(key: UniqueKey(), saveService: save),
    ),
  );
  await tester.pumpAndSettle();
}

/// 5月以降で、1on1ができる社員のいる盤面.
({PublicDemoAggregate game, String id}) _board() {
  PublicDemoAggregate? found;
  String? foundId;
  for (var seed = 0; seed < 30 && found == null; seed++) {
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (a) {
        if (found != null || a.state.month < 7 || a.state.salesRemaining < 2) {
          return;
        }
        for (final e in a.workflow.engineers) {
          if (a.canPlayOneOnOne(e.id) &&
              !a.management.isWarned(e.id) &&
              (a.satisfactionByEngineerId[e.id] ?? 50) >= 30) {
            found = a;
            foundId = e.id;
            return;
          }
        }
      },
    );
  }
  if (found == null) fail('1on1ができる盤面が見つからない');
  return (game: found!, id: foundId!);
}

Future<void> _openTalk(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
  await tester.pumpAndSettle();
  final card = find.byKey(Key('public-demo-employee-card-$id'));
  expect(card, findsOneWidget);
  await tester.tap(card);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('public-demo-decision-option-talk')));
  await tester.pumpAndSettle();
}

void _expectFits(WidgetTester tester, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
  for (final element in find.byType(Scrollable).evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis != Axis.vertical || !position.hasContentDimensions) {
      continue;
    }
    expect(position.maxScrollExtent, 0, reason: reason);
  }
}

Future<void> _answer(WidgetTester tester, int choice) async {
  await tester.tap(find.byKey(Key('public-demo-oneonone-approach-$choice')));
  await tester.pumpAndSettle();
}

Future<void> _next(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('public-demo-oneonone-next')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('顔と一言を見て3問、聞き方を3択で選ぶ。本音ゲージと分かったこと・満足度が出る', (tester) async {
    final board = _board();
    final save = _MemorySaveService(board.game);
    await _pump(tester, save);
    final actionsBefore = board.game.state.salesRemaining;
    final subject = board.game.oneOnOneSubjectFor(board.id)!;
    final picks = bestOneOnOneChoices(subject);

    await _openTalk(tester, board.id);
    expect(find.byKey(const Key('public-demo-oneonone-view')), findsOneWidget);
    // 画面を開いただけでは行動を使わない.
    expect(save.aggregate.state.salesRemaining, actionsBefore);
    // 顔・表情・一言・状況・ゲージ・3択.
    expect(find.byKey(const Key('public-demo-oneonone-face')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-oneonone-mood')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-oneonone-reply')))
          .data,
      subject.openingLine,
    );
    expect(
      find.byKey(const Key('public-demo-oneonone-situation')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('public-demo-oneonone-gauge')), findsOneWidget);
    expect(find.text('1/3問目'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      expect(
        find.byKey(Key('public-demo-oneonone-approach-$i')),
        findsOneWidget,
      );
    }
    // 3択は 仕事の様子／困りごと／将来の希望.
    for (final topic in PublicDemoOneOnOneTopic.values) {
      expect(find.textContaining('【${topic.label}】'), findsOneWidget);
    }
    _expectFits(tester, '1問目');

    var game = board.game;
    for (var turn = 0; turn < 3; turn++) {
      await _answer(tester, picks[turn]);
      // 答えた時点で記録され（行動は最初の1問だけ）、反応が出る.
      expect(save.aggregate.state.salesRemaining, actionsBefore - 1);
      game = save.aggregate;
      expect(
        find.byKey(const Key('public-demo-oneonone-reaction')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-oneonone-asked')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-oneonone-learned')),
        findsOneWidget,
      );
      final turnResult = game.oneOnOneRunFor(board.id)!.turns.last;
      expect(
        tester
            .widget<Text>(find.byKey(const Key('public-demo-oneonone-reply')))
            .data,
        turnResult.reply,
      );
      _expectFits(tester, '${turn + 1}問目の反応');
      await _next(tester);
    }
    expect(save.saves, greaterThanOrEqualTo(3));

    // まとめ: 分かったことと、月末の満足度の増減.
    expect(
      find.byKey(const Key('public-demo-oneonone-summary')),
      findsOneWidget,
    );
    final run = game.oneOnOneRunFor(board.id)!;
    expect(run.complete, isTrue);
    expect(run.satisfactionDelta, greaterThan(0));
    expect(find.byKey(const Key('public-demo-oneonone-facts')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-oneonone-delta')),
        matching: find.textContaining('+${run.satisfactionDelta}'),
      ),
      findsOneWidget,
    );
    _expectFits(tester, 'まとめ');
    await tester.tap(find.byKey(const Key('public-demo-oneonone-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-oneonone-view')), findsNothing);

    // 同じ月の2回目は選べない（行動は1つしか使っていない）.
    expect(save.aggregate.state.salesRemaining, actionsBefore - 1);
    expect(save.aggregate.oneOnOneComplete(board.id), isTrue);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('public-demo-employee-card-${board.id}')));
    await tester.pumpAndSettle();
    expect(find.text('今月はもう話した'), findsOneWidget);
  });

  testWidgets('途中で閉じても、続きから再開できる（行動は使用済み・もう使わない）', (tester) async {
    final board = _board();
    final save = _MemorySaveService(board.game);
    await _pump(tester, save);
    final actionsBefore = board.game.state.salesRemaining;

    await _openTalk(tester, board.id);
    await _answer(tester, 0);
    expect(save.aggregate.oneOnOnePending(board.id), isTrue);
    await tester.tap(find.byKey(const Key('public-demo-oneonone-close-top')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-oneonone-view')), findsNothing);
    expect(save.aggregate.state.salesRemaining, actionsBefore - 1);

    // 社員カードの選択肢は「1on1の続き」になる.
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('public-demo-employee-card-${board.id}')));
    await tester.pumpAndSettle();
    expect(find.text('1on1の続き'), findsOneWidget);
    expect(find.text('行動は使用済み'), findsWidgets);
    await tester.tap(find.byKey(const Key('public-demo-decision-option-talk')));
    await tester.pumpAndSettle();
    expect(find.text('2/3問目'), findsOneWidget);
    await _answer(tester, 1);
    await _next(tester);
    await _answer(tester, 2);
    await _next(tester);
    expect(
      find.byKey(const Key('public-demo-oneonone-summary')),
      findsOneWidget,
    );
    expect(save.aggregate.state.salesRemaining, actionsBefore - 1);
    expect(save.aggregate.oneOnOneComplete(board.id), isTrue);
  });

  testWidgets('外すと本音は聞き出せず、何も分からないまま', (tester) async {
    final board = _board();
    final save = _MemorySaveService(board.game);
    await _pump(tester, save);
    final subject = board.game.oneOnOneSubjectFor(board.id)!;
    final picks = leastRevealedOneOnOneChoices(subject);
    await _openTalk(tester, board.id);
    var sawMiss = false;
    for (final pick in picks) {
      await _answer(tester, pick);
      if (find.text('本音は聞き出せなかった').evaluate().isNotEmpty) sawMiss = true;
      await _next(tester);
    }
    final run = save.aggregate.oneOnOneRunFor(board.id)!;
    expect(run.satisfactionDelta, lessThanOrEqualTo(0));
    if (run.revealedFacts().isEmpty) {
      expect(sawMiss, isTrue);
      expect(
        find.byKey(const Key('public-demo-oneonone-no-facts')),
        findsOneWidget,
      );
    }
    expect(find.byKey(const Key('public-demo-oneonone-delta')), findsOneWidget);
  });

  test('退職予兆の1on1は、途中の1on1が残っている間は判断待ちに残り、終わると消える', () {
    final board = _board();
    final id = board.id;
    // 退職予兆の判断待ち（満足度の低い人）にする.
    final json = board.game.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    management['warningMonths'] = {id: board.game.state.month - 1};
    state['management'] = management;
    var game = PublicDemoAggregate.fromJson({...json, 'state': state});
    bool hasWarning() =>
        PublicDemoDecisions.of(game).any((d) => d.id == 'warning-$id');
    expect(hasWarning(), isTrue);
    game = game.answerOneOnOneQuestion(id, 0);
    expect(game.oneOnOnePending(id), isTrue);
    expect(hasWarning(), isTrue, reason: '続きがあるので残る');
    game = game.answerOneOnOneQuestion(id, 1).answerOneOnOneQuestion(id, 2);
    expect(game.oneOnOneComplete(id), isTrue);
    expect(hasWarning(), isFalse);
  });
}
