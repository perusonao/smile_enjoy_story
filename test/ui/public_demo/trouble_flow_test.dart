// トラブルイベント（Owner決定 2026-12-18）: 社員のトラブルの対応と、
// セキュリティ研修の判断シートが 360×800 に収まり、中でスクロールせず、
// はみ出しもない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment_pricing.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_troubles.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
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

/// 参画中で、期限まで2か月以上ある社員がいる盤面（standard の月初め）.
({PublicDemoAggregate game, String id}) _workingBoard() {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    String? foundId;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found != null ||
            a.state.month + 2 >= a.state.runEndMonth ||
            a.state.month % 12 == 3 ||
            a.state.salesRemaining == 0 ||
            !a.troubles.isEmpty) {
          return;
        }
        for (final e in a.workflow.engineers) {
          final c = a.workingContractOf(e.id);
          if (c != null &&
              c.contractEndMonth! >= a.state.month + 2 &&
              PublicDemoAssignmentPricing.clientIdFor(a.state, c) != null &&
              !a.management.isWarned(e.id)) {
            found = a;
            foundId = e.id;
            return;
          }
        }
      },
    );
    if (found != null) return (game: found!, id: foundId!);
  }
  fail('参画中の盤面が見つからない');
}

PublicDemoAggregate _withTroubles(
  PublicDemoAggregate a,
  PublicDemoTroubles troubles,
) {
  final json = a.toJson();
  final state = Map<String, dynamic>.from(json['state'] as Map);
  final management = Map<String, dynamic>.from(
    (state['management'] as Map?) ?? const {},
  );
  management['troubles'] = troubles.toJson();
  state['management'] = management;
  return PublicDemoAggregate.fromJson({...json, 'state': state});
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

/// 10月の月初め（セキュリティ研修を勧める月）.
PublicDemoAggregate _octoberBoard() {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null &&
            a.state.month == 10 &&
            a.canOfferSecurityTraining &&
            a.securityTrainingBlockReason == null) {
          found = a;
        }
      },
    );
    if (found != null) return found!;
  }
  fail('10月の盤面が見つからない');
}

void main() {
  testWidgets('セキュリティインシデント: 3つの対応が 360×800 に収まる', (tester) async {
    final (game: base, :id) = _workingBoard();
    final game = _withTroubles(
      base,
      PublicDemoTroubles(
        items: [
          PublicDemoTrouble(
            engineerId: id,
            kind: PublicDemoTroubleKind.dataLeak,
            month: base.state.month,
          ),
        ],
      ),
    );
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.trouble);
    await _pump(tester, game);
    await _openTitled(tester, decision.title);
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'data leak');
    _expectOptionsOnScreen(tester, ['apologize', 'compensate', 'leave']);
    expect(find.text('調査して謝罪に出向く'), findsOneWidget);
    expect(find.text('見舞金で収める'), findsOneWidget);
    expect(find.text('様子を見る'), findsOneWidget);
  });

  testWidgets('酒のトラブル: 注意する／飲み会を控えさせる／放置するが収まり、選べる', (tester) async {
    final (game: base, :id) = _workingBoard();
    final game = _withTroubles(
      base,
      PublicDemoTroubles(
        items: [
          PublicDemoTrouble(
            engineerId: id,
            kind: PublicDemoTroubleKind.alcoholSlip,
            month: base.state.month,
          ),
        ],
      ),
    );
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.trouble);
    await _pump(tester, game);
    await _openTitled(tester, decision.title);
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    _expectSheetFits(tester, sheet, 'alcohol');
    _expectOptionsOnScreen(tester, ['warn', 'refrain', 'leave']);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-refrain')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(sheet, findsNothing);
  });

  testWidgets('金銭トラブル: 立て替えか本人任せかの2択が収まる', (tester) async {
    final (game: base, :id) = _workingBoard();
    final game = _withTroubles(
      base,
      PublicDemoTroubles(
        items: [
          PublicDemoTrouble(
            engineerId: id,
            kind: PublicDemoTroubleKind.garnishment,
            month: base.state.month,
          ),
        ],
      ),
    );
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.trouble);
    await _pump(tester, game);
    await _openTitled(tester, decision.title);
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    _expectSheetFits(tester, sheet, 'money');
    _expectOptionsOnScreen(tester, ['cover', 'selfPay']);
  });

  testWidgets('トラブルのある人は、社員カードからも対応を開ける（360×800）', (tester) async {
    final (game: base, :id) = _workingBoard();
    final game = _withTroubles(
      base,
      PublicDemoTroubles(
        items: [
          PublicDemoTrouble(
            engineerId: id,
            kind: PublicDemoTroubleKind.clientDispute,
            month: base.state.month,
          ),
        ],
      ),
    );
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.trouble);
    await _pump(tester, game);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('public-demo-employee-card-$id')));
    await tester.pumpAndSettle();
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'client dispute');
    _expectOptionsOnScreen(tester, ['apologize', 'selfPay', 'leave']);
  });

  testWidgets('セキュリティ研修: 判断シートの2択が 360×800 に収まる', (tester) async {
    final game = _octoberBoard();
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.securityTraining);
    await _pump(tester, game);
    await _openTitled(tester, decision.title);
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'security training');
    _expectOptionsOnScreen(tester, ['train', 'skip']);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-train')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(sheet, findsNothing);
  });
}
