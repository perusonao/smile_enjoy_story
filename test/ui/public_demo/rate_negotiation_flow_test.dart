// 単価交渉（Owner決定 2026-12-18）: 客先面談の合格直後に「提示単価のまま
// 受ける／単価を交渉する」の2択、契約更新は「同条件で更新／単価交渉して
// 更新／契約を終える」の3択. 360×800 で、シートは中でスクロールせず、
// はみ出しもない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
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

/// 4月に佐藤（eng-01）が客先面談まで合格し、単価をまだ決めていない盤面.
PublicDemoAggregate _passed({int from = 0}) {
  for (var seed = from; seed < from + 200; seed++) {
    final game = PublicDemoAggregate.initial(runSeed: seed);
    final project = game
        .projectCandidatesForMonth(4)
        .firstWhere((p) => game.proposalBlockReason('eng-01', p.id) == null);
    final proposed = PublicDemoSalesDecisions.propose(
      game,
      engineerId: 'eng-01',
      projectId: project.id,
    ).aggregate;
    final result = PublicDemoSalesDecisions.attend(proposed, 'eng-01');
    if (result.aggregate.workflow.engineers
            .firstWhere((e) => e.id == 'eng-01')
            .stage ==
        PublicDemoSalesStage.clientInterviewPassed) {
      return result.aggregate;
    }
  }
  fail('客先面談に合格する盤面が見つからない');
}

/// 契約更新の判断がある盤面（standard の月初めを探す）.
PublicDemoAggregate _renewalBoard() {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (aggregate) {
        if (found == null &&
            aggregate.contractsEndingThisMonth.isNotEmpty &&
            aggregate.state.salesRemaining > 0) {
          found = aggregate;
        }
      },
    );
    if (found != null) return found!;
  }
  fail('契約更新の盤面が見つからない');
}

Future<void> _openTitled(WidgetTester tester, String title) async {
  final onMission = find.descendant(
    of: find.byKey(const Key('public-demo-next-action')),
    matching: find.text(title),
  );
  if (onMission.evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  } else {
    await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
    await tester.pumpAndSettle();
    final row = find.ancestor(
      of: find.text(title),
      matching: find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'public-demo-decision-row-',
            ),
      ),
    );
    await tester.tap(row.first);
  }
  await tester.pumpAndSettle();
}

/// 参画先の決定（合格オファーの比較）を開き、その案件に参画する →
/// 単価の判断シートが開く（Owner決定 2026-12-19）.
Future<void> _joinThenRate(
  WidgetTester tester,
  PublicDemoAggregate game,
  String engineerId,
) async {
  final join = PublicDemoSalesDecisions.joinOfferDecisionFor(game, engineerId)!;
  await _openTitled(tester, join.title);
  expect(find.byKey(const Key('public-demo-join-offer')), findsOneWidget);
  expect(tester.takeException(), isNull);
  await tester.tap(
    find.byKey(Key('public-demo-join-offer-pick-${join.projectId}')),
  );
  await tester.pumpAndSettle();
}

/// 判断シートの中がスクロールしない（はみ出しもない）.
void _expectSheetFits(WidgetTester tester, Finder sheet, String reason) {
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

void _expectOptionsOnScreen(WidgetTester tester, List<String> ids) {
  for (final id in ids) {
    final button = find.byKey(Key('public-demo-decision-option-$id'));
    expect(button, findsOneWidget, reason: id);
    expect(
      tester.getRect(button).bottom,
      lessThanOrEqualTo(_size.height),
      reason: id,
    );
  }
}

void main() {
  testWidgets('面談合格直後: 2択が 360×800 に収まり、受けると受注する', (tester) async {
    final game = _passed();
    final decision = PublicDemoSalesDecisions.rateOfferDecisionFor(
      game,
      'eng-01',
    )!;
    final offer = game.newContractOfferFor('eng-01')!;
    await _pump(tester, game);
    await _joinThenRate(tester, game, 'eng-01');
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'rate offer');
    _expectOptionsOnScreen(tester, ['accept', 'negotiate']);
    expect(find.textContaining('提示単価のまま受ける'), findsOneWidget);
    expect(find.text('単価を交渉する'), findsOneWidget);
    expect(find.textContaining('${offer.chance}%'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-accept')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-outcome-sheet')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-outcome-title')))
          .data,
      '受注！',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('面談合格直後: 交渉すると結果が出る（360×800）', (tester) async {
    final game = _passed(from: 3);
    await _pump(tester, game);
    await _joinThenRate(tester, game, 'eng-01');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-negotiate')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-outcome-sheet')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-outcome-title')))
          .data,
      startsWith('交渉'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('契約更新: 3択が 360×800 に収まる', (tester) async {
    final game = _renewalBoard();
    final assignment = game.contractsEndingThisMonth.first;
    await _pump(tester, game);
    await _openTitled(tester, '${assignment.engineerName}の契約更新');
    final sheet = find.byKey(
      Key('public-demo-decision-sheet-renewal-${assignment.engineerId}'),
    );
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'renewal');
    _expectOptionsOnScreen(tester, ['renewSame', 'negotiateRaise', 'end']);
    expect(find.text('単価交渉して更新'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
