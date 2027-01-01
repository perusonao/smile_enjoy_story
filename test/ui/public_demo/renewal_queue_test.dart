// 期限つきの契約更新（2026-12-20 テストプレイ）: 判断一覧に埋もれず、キューの
// 先頭に出る／決めずに月末を迎えると「同条件で更新を申し込みます」と先に示す／
// まとめて同条件で更新できる／月末結果に更新の成否が出る. すべて 360×800.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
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

const _size = Size(360, 800);
const _cta = Key('public-demo-monthly-primary-cta');

Future<_Service> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  final service = _Service(game);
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
  return service;
}

/// 期限の契約更新が [count] 件以上残る、8月以降の月初め.
PublicDemoAggregate _board({required int count, bool samePrice = false}) {
  for (var seed = 0; seed < 150; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null &&
            a.state.month >= 8 &&
            a.state.month < 15 &&
            PublicDemoDecisions.of(a)
                    .where((d) => d.kind == PublicDemoDecisionKind.renewal)
                    .length >=
                count &&
            // 「同条件で」の文面を確かめる盤面は、単価が変わらない更新だけ.
            (!samePrice ||
                PublicDemoDecisions.of(a).every(
                  (d) =>
                      // 賞与の査定がある月は、先に賞与の画面が出る.
                      d.kind != PublicDemoDecisionKind.summerBonus &&
                      (d.kind != PublicDemoDecisionKind.renewal ||
                          !d.ratePriceChanges),
                ))) {
          found = a;
        }
      },
    );
    if (found != null) return found!;
  }
  fail('契約更新が$count件以上残る盤面が見つからない');
}

int _renewals(PublicDemoAggregate a) => PublicDemoDecisions.of(
  a,
).where((d) => d.kind == PublicDemoDecisionKind.renewal).length;

void main() {
  testWidgets('契約更新はキューの先頭に出て、判断の一覧に埋もれない', (tester) async {
    final game = _board(count: 1);
    await _pump(tester, game);
    final more = find.byKey(const Key('public-demo-more-decisions'));
    final title = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.renewal).title;
    if (more.evaluate().isNotEmpty) {
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(find.byKey(const Key('public-demo-queue-title')))
            .data,
        contains('契約更新'),
      );
      expect(
        find.byKey(const Key('public-demo-queue-progress')),
        findsOneWidget,
      );
    } else {
      expect(find.text(title), findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('決めずに月末へ進むと、警告で「同条件で更新を申し込みます」と示し、'
      '月末結果に更新の成否が出る', (tester) async {
    final game = _board(count: 1, samePrice: true);
    final month = game.state.month;
    final service = await _pump(tester, game);
    await tester.ensureVisible(find.byKey(_cta));
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    // 必須の判断が残っていれば先に答える.
    for (var i = 0; i < 6; i++) {
      if (!await answerForcedDecisionIfOpen(tester)) break;
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('同条件で更新を申し込みます'), findsWidgets);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-month-guard-proceed')),
    );
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(service.lastSaved!.state.month, greaterThan(month));
    final renewals = find.byKey(
      const Key('public-demo-monthly-report-renewals'),
    );
    expect(renewals, findsOneWidget);
    expect(
      find.descendant(of: renewals, matching: find.textContaining('更新')),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('契約更新が2件以上なら、まとめて同条件で更新できる', (tester) async {
    final game = _board(count: 2);
    final before = _renewals(game);
    final service = await _pump(tester, game);
    await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
    await tester.pumpAndSettle();
    final batch = find.byKey(const Key('public-demo-queue-batch-renew'));
    expect(batch, findsOneWidget);
    expect(find.text('まとめて同条件で更新（$before件）'), findsOneWidget);
    await tester.tap(batch);
    await tester.pumpAndSettle();
    // 状態が変わる一括操作なので、確認を1回挟む（やめると何も変わらない）.
    await tester.tap(
      find.byKey(const Key('public-demo-queue-batch-renew-cancel')),
    );
    await tester.pumpAndSettle();
    expect(service.lastSaved, isNull);
    await tester.tap(batch);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-queue-batch-renew-ok')));
    await tester.pumpAndSettle();
    expect(_renewals(service.lastSaved!), 0);
    expect(tester.takeException(), isNull);
  });
}
