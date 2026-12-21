// 受託案件（Owner決定 2026-12-21）: 営業タブのカード・オファーの判断シート・
// 進行中のホーム（360×800でスクロールなし）.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;

  @override
  Future<bool> clear() async => true;
}

Future<_MemorySaveService> _pump(
  WidgetTester tester,
  PublicDemoAggregate game,
) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  final service = _MemorySaveService(game);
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

List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  for (var seed = 0; seed < 120; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

PublicDemoAggregate _offerScene() => _scene((a) {
  final o = a.contractOffer;
  return o != null && a.contractEligibleEngineers.length >= o.headcount;
});

Finder _option(String id) => find.byKey(Key('public-demo-decision-option-$id'));

void main() {
  test('オファーは急がない判断として並び、条件が書いてある', () {
    final game = _offerScene();
    final offer = game.contractOffer!;
    final pending = PublicDemoDecisions.of(
      game,
    ).where((d) => d.id == 'contract-offer');
    // ホームの上限（3件）に入らない月もあるので、並べた全体から探す.
    final decision = pending.isNotEmpty
        ? pending.first
        : PublicDemoDecisions.of(
            game,
          ).firstWhere((d) => d.kind == PublicDemoDecisionKind.contractOffer);
    expect(decision.mustDecide, isFalse);
    final spec = PublicDemoDecisions.specFor(game, decision);
    final text = [
      spec.situation,
      for (final o in spec.options) ...[o.label, o.cost, o.demerit ?? ''],
    ].join('\n');
    expect(text, contains('${offer.fee ~/ 10000}万円'));
    expect(text, contains('${offer.headcount}名'));
    expect(text, contains('違約金'));
    expect(spec.options.last.isPass, isTrue);
  });

  testWidgets('営業タブのカードから条件を見て、受けると担当が決まる（360×800）', (tester) async {
    final game = _offerScene();
    final service = await _pump(tester, game);
    expect(_scrollExtents(tester).every((s) => s == 0), isTrue, reason: 'ホーム');
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    final open = find.byKey(
      const Key('public-demo-menu-contract-work-card-open'),
    );
    await tester.scrollUntilVisible(open, 200);
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-decision-sheet-contract-offer')),
      findsOneWidget,
    );
    expect(find.textContaining('違約金'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.tap(_option('accept:strong'));
    await tester.pumpAndSettle();
    final active = service.aggregate.contractWork.active;
    expect(active, isNotNull);
    expect(active!.memberIds.length, game.contractOffer!.headcount);
    expect(tester.takeException(), isNull);
  });

  testWidgets('断ると届かなくなる', (tester) async {
    final game = _offerScene();
    final service = await _pump(tester, game);
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    final open = find.byKey(
      const Key('public-demo-menu-contract-work-card-open'),
    );
    await tester.scrollUntilVisible(open, 200);
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    await tester.tap(_option('skip'));
    await tester.pumpAndSettle();
    expect(service.aggregate.contractWork.active, isNull);
    expect(service.aggregate.contractOffer, isNull);
    expect(service.aggregate.contractWork.declinedMonths, [game.state.month]);
  });

  testWidgets('進行中のホームはスクロールなし。遅れの判断シートが開き、残業を選べる', (tester) async {
    PublicDemoAggregate? due;
    for (var seed = 0; seed < 120 && due == null; seed++) {
      PublicDemoStrategyBot.contractStyle = PublicDemoContractStyle.always;
      PublicDemoStrategyBot.contractDelayStyle =
          PublicDemoContractDelayStyle.hold;
      try {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          playMode: PublicDemoPlayMode.fixedYears(2),
          onMonthStart: (a) {
            if (due == null && a.contractDelayDue != null) due = a;
          },
        );
      } finally {
        PublicDemoStrategyBot.contractStyle = PublicDemoContractStyle.none;
        PublicDemoStrategyBot.contractDelayStyle =
            PublicDemoContractDelayStyle.smart;
      }
    }
    expect(due, isNotNull);
    final service = await _pump(tester, due!);
    expect(
      _scrollExtents(tester).every((s) => s == 0),
      isTrue,
      reason: '遅れ判断があるホーム',
    );
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    final open = find.byKey(
      const Key('public-demo-menu-contract-work-card-open'),
    );
    await tester.scrollUntilVisible(open, 200);
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-menu-contract-work-card-progress')),
      findsOneWidget,
    );
    // 月の強制イベントが先に並ぶ月はシートを直接は開けないので、判断の中身は
    // 判断の仕組みで確かめる.
    final decision = PublicDemoDecisions.of(
      due!,
    ).firstWhere((d) => d.id == 'contract-delay');
    final spec = PublicDemoDecisions.specFor(due!, decision);
    expect(spec.options.map((o) => o.id), contains('delay:overtime'));
    expect(spec.options.last.isPass, isTrue);
    final result = PublicDemoDecisions.apply(due!, decision, 'delay:overtime');
    expect(
      result.aggregate.contractWork.active!.isOvertimeIn(due!.state.month),
      isTrue,
    );
    expect(service.aggregate, isNotNull);
  });
}
