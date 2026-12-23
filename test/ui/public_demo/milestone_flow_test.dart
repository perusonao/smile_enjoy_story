// 節目演出（Owner決定 2026-12-20）: 忘年会ダイアログが 360×800 に収まり、
// スクロールもはみ出しもなく、閉じると見せ終えた演出が消える.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_milestones.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_milestone_dialog.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

PublicDemoAggregate _partyBoard() {
  PublicDemoAggregate? best;
  for (var seed = 0; seed < 12; seed++) {
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      playMode: PublicDemoPlayMode.fixedYears(3),
      onMonthStart: (a) {
        // 社員旅行（2026-12-20）の演出などが先に並んでいたら、見せ終えて
        // 忘年会の演出を先頭にする.
        var board = a;
        while (board.pendingScene != null &&
            board.pendingScene!.kind != PublicDemoMilestoneKind.yearEndParty) {
          board = board.acknowledgeScene();
        }
        final s = board.pendingScene;
        if (s != null &&
            (best == null ||
                s.lines.length > best!.pendingScene!.lines.length)) {
          best = board;
        }
      },
    );
  }
  return best!;
}

void main() {
  testWidgets('忘年会：1人1行の本音が 360×800 に収まる', (tester) async {
    final game = _partyBoard();
    final scene = game.pendingScene!;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: Scaffold(
          body: PublicDemoMilestoneDialog(aggregate: game, scene: scene),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('public-demo-milestone-figure')), findsOne);
    expect(find.byType(Scrollable), findsNothing);
    // 企業価値の内訳（純資金・稼ぐ力・待機…）が同じ画面で読める.
    expect(
      find.byKey(const Key('public-demo-milestone-value-breakdown')),
      findsOneWidget,
    );
    final rect = tester.getRect(find.byType(Dialog));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(800));
    expect(rect.width, lessThanOrEqualTo(360));
  });

  testWidgets('ほかの節目（社員10人など）も収まり、画面から閉じると演出が消える', (tester) async {
    final base = _partyBoard();
    PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting = true;
    addTearDown(
      () => PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting = false,
    );
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(
          key: UniqueKey(),
          saveService: _FixedSaveService(base),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final close = find.byKey(const Key('public-demo-milestone-close'));
    expect(close, findsOne);
    expect(tester.takeException(), isNull);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-milestone-close')), findsNothing);
  });
}
