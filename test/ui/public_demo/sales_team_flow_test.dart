// 営業の複数採用（Owner決定 2026-12-20）: 営業職の求人と、能力のある応募者の
// 採否のシートが 360×800 に収まり、中でスクロールせず、選べる.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_applicant.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'queue_test_helpers.dart';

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

const _size = Size(360, 800);

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 募集が開いた後で、営業の求人を出せる月の盤面.
PublicDemoAggregate _recruitBoard() {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null &&
            a.salesRecruitBlockReason(paid: false) == null &&
            PublicDemoDecisions.of(a).any(
              (d) => d.id == PublicDemoSalesDecisions.salesRecruitDecisionId,
            )) {
          found = a;
        }
      },
    );
    if (found != null) return found!;
  }
  fail('営業の求人を出せる盤面が見つからない');
}

void _expectFits(WidgetTester tester, Finder sheet, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
  for (final element
      in find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis != Axis.vertical) continue;
    expect(position.maxScrollExtent, 0, reason: reason);
  }
}

Future<void> _open(WidgetTester tester, String title) async {
  final onMission = find.descendant(
    of: find.byKey(const Key('public-demo-next-action')),
    matching: find.text(title),
  );
  if (onMission.evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  } else {
    await openQueuedDecision(tester, title: title);
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('営業職の求人: 3つの対応が 360×800 に収まる', (tester) async {
    final game = _recruitBoard();
    await _pump(tester, game);
    await _open(tester, '営業職の求人を出すか');
    final sheet = find.byKey(
      const Key(
        'public-demo-decision-sheet-${PublicDemoSalesDecisions.salesRecruitDecisionId}',
      ),
    );
    expect(sheet, findsOneWidget);
    _expectFits(tester, sheet, 'sales recruit');
    for (final id in ['recruit:salesPaid', 'recruit:salesFree']) {
      final button = find.byKey(Key('public-demo-decision-option-$id'));
      expect(button, findsOneWidget, reason: id);
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(_size.height));
    }
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-recruit:salesFree')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(sheet, findsNothing);
  });

  testWidgets('営業の採否: 月給と能力が出て、360×800 に収まる', (tester) async {
    // 営業の求人を出して応募が来る盤面を探す.
    PublicDemoAggregate? board;
    for (var seed = 0; seed < 40 && board == null; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          if (board != null) return;
          if (a.salesRecruitBlockReason(paid: false) != null) return;
          final next = a.recruitSalesJob(paid: false);
          if (next.management.salesApplicant != null &&
              next.state.salesRemaining > 0) {
            board = next;
          }
        },
      );
    }
    var game = board!;
    final applicant = game.management.salesApplicant;
    expect(applicant, isNotNull);
    game = game.interviewSalesApplicant();
    expect(game.management.salesApplicant!.interviewed, isTrue);
    await _pump(tester, game);
    await _open(tester, '営業の${applicant!.name}を採用するか');
    final sheet = find.byKey(
      const Key('public-demo-decision-sheet-sales-hire'),
    );
    expect(sheet, findsOneWidget);
    _expectFits(tester, sheet, 'sales hire');
    // 履歴書の希望額と、面接でわかった能力が出る.
    expect(find.textContaining('希望年収'), findsWidgets);
    expect(find.textContaining('交渉力'), findsWidgets);
    expect(PublicDemoSalesApplicant.names, contains(applicant.name));
  });
}
