// 応募者が他社に決まった通知（2026-12-22 Duet再テストプレイ指摘2）:
// 流れた月の月次レポートに「◯◯さんは他社に決まりました」を1行出し、ひよりが
// 求人の判断を促す. 360×800 でスクロールなし.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_forced_decision_test_helpers.dart';

class _Service extends PublicDemoSaveService {
  _Service(this._aggregate);
  final PublicDemoAggregate _aggregate;
  PublicDemoAggregate? lastSaved;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async =>
      lastSaved = aggregate;

  @override
  Future<bool> clear() async => true;
}

const _cta = Key('public-demo-monthly-primary-cta');

List<String> _lostIn(PublicDemoAggregate game, int month) => [
  for (final e in game.management.eventsFor(month))
    if (PublicDemoClientBook.isLostToOtherLine(e.text)) e.text,
];

/// その月を終えると応募者が他社に決まる、月初めの盤面.
PublicDemoAggregate _board() {
  for (var seed = 0; seed < 150; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found != null || a.state.month < 5 || a.state.month >= 15) return;
        final hasWaiting = a.workflow.applicants.any(
          (p) => !p.hasJoined && a.clientBook.appliedMonthOf(p.id) != null,
        );
        if (hasWaiting &&
            _lostIn(a.closeMonthAsPlayed(), a.state.month).isNotEmpty) {
          found = a;
        }
      },
    );
    if (found != null) return found!;
  }
  fail('応募者が他社に決まる月の盤面が見つからない');
}

void main() {
  test('流れた月の出来事に「◯◯さんは他社に決まりました」の1行が残る', () {
    final board = _board();
    final closed = board.closeMonthAsPlayed();
    final lines = _lostIn(closed, board.state.month);
    expect(lines, isNotEmpty);
    for (final line in lines) {
      expect(line, endsWith('さんは他社に決まりました'));
      expect(line, isNot(contains('決まった\n')));
    }
  });

  testWidgets('月末の結果に1行が出て、ひよりが求人を促す（360×800・スクロールなし）', (tester) async {
    final board = _board();
    final month = board.state.month;
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    final service = _Service(board);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(
          key: UniqueKey(),
          saveService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(_cta));
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    for (var i = 0; i < 6; i++) {
      if (!await answerForcedDecisionIfOpen(tester)) break;
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
    }
    final proceed = find.byKey(
      const Key('public-demo-decision-option-month-guard-proceed'),
    );
    if (proceed.evaluate().isNotEmpty) {
      await tester.tap(proceed);
    }
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(service.lastSaved!.state.month, greaterThan(month));
    final lost = find.byKey(
      const Key('public-demo-monthly-report-lost-applicants'),
    );
    expect(lost, findsOneWidget);
    expect(tester.widget<Text>(lost).data, contains('さんは他社に決まりました'));
    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('public-demo-monthly-report-hiyori-comment')),
          )
          .data,
      contains('求人'),
    );
    final scrollable = find.descendant(
      of: find.byKey(const Key('public-demo-monthly-report-dialog')),
      matching: find.byType(Scrollable),
    );
    expect(
      tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
      0,
      reason: '他社に決まった通知を足しても、月次レポートはスクロールしない',
    );
    expect(tester.takeException(), isNull);
  });
}
