// 育成とエピソード（Owner決定 2026-12-18 第2弾）: 社員詳細の「育成」欄・特訓メニュー・
// 社員の物語の判断シート・育成ボードが 360×800 に収まり、中でスクロールせず、
// はみ出しもない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_nurture.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_nurture_card.dart';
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

PublicDemoAggregate _board() {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    9,
    PublicDemoStrategyPolicy.standard,
    onMonthStart: (a) {
      if (found == null &&
          a.state.month == 9 &&
          a.workflow.engineers.any((e) => !a.management.isWarned(e.id))) {
        found = a;
      }
    },
  );
  return found!;
}

PublicDemoAggregate _withEpisode(PublicDemoAggregate a, String id) {
  final json = a.toJson();
  final state = Map<String, dynamic>.from(json['state'] as Map);
  final management = Map<String, dynamic>.from(
    (state['management'] as Map?) ?? const {},
  );
  final nurture = Map<String, dynamic>.from(
    (management['nurture'] as Map?) ?? const {},
  );
  nurture['episodes'] = [
    PublicDemoEpisode(
      engineerId: id,
      kind: PublicDemoEpisodeKind.certification,
      month: a.state.month,
    ).toJson(),
  ];
  management['nurture'] = nurture;
  state['management'] = management;
  return PublicDemoAggregate.fromJson({...json, 'state': state});
}

void _expectNoVerticalScroll(WidgetTester tester, Finder within, String why) {
  expect(tester.takeException(), isNull, reason: why);
  for (final element
      in find
          .descendant(of: within, matching: find.byType(Scrollable))
          .evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis != Axis.vertical) continue;
    expect(position.maxScrollExtent, 0, reason: why);
  }
}

void main() {
  testWidgets('社員詳細の「育成」欄と特訓メニューが 360×800 に収まる', (tester) async {
    final base = _board();
    final id = base.workflow.engineers
        .map((e) => e.id)
        .firstWhere((id) => !base.management.isWarned(id));
    await _pump(tester, base);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('public-demo-employee-card-$id')));
    await tester.pumpAndSettle();
    final sheet = find.byKey(Key('public-demo-decision-sheet-employee-$id'));
    expect(sheet, findsOneWidget);
    _expectNoVerticalScroll(tester, sheet, '詳細');

    await tester.tap(find.byKey(const Key('public-demo-profile-tab-nurture')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-nurture-panel')), findsOneWidget);
    _expectNoVerticalScroll(tester, sheet, '育成欄（成長）');
    await tester.tap(find.byKey(const Key('public-demo-nurture-face-profile')));
    await tester.pumpAndSettle();
    _expectNoVerticalScroll(tester, sheet, '育成欄（プロフィール）');
    await tester.tap(find.byKey(const Key('public-demo-nurture-face-growth')));
    await tester.pumpAndSettle();

    final card = PublicDemoNurtureCard.of(base, id);
    final target = card.rows.firstWhere((r) => r.known && r.trainable);
    final row = find.byKey(Key('public-demo-nurture-row-${target.trait.name}'));
    expect(row, findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    final menu = find.byKey(const Key('public-demo-nurture-menu'));
    expect(menu, findsOneWidget);
    _expectNoVerticalScroll(tester, menu, '特訓メニュー');
    expect(
      find.byKey(const Key('public-demo-nurture-mode-intensive')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-nurture-mode-study')),
      findsOneWidget,
    );
  });

  testWidgets('社員の物語の判断シートは選択肢が画面内に収まる', (tester) async {
    final base = _board();
    final id = base.workflow.engineers
        .map((e) => e.id)
        .firstWhere((id) => !base.management.isWarned(id));
    final game = _withEpisode(base, id);
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.episode);
    await _pump(tester, game);
    await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(decision.title).first);
    await tester.pumpAndSettle();
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    expect(sheet, findsOneWidget);
    _expectNoVerticalScroll(tester, sheet, '物語');
    final buttons = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith(
            'public-demo-decision-option-',
          ),
    );
    expect(buttons, findsAtLeastNWidgets(2));
    for (final e in buttons.evaluate()) {
      expect(
        tester.getRect(find.byWidget(e.widget)).bottom,
        lessThanOrEqualTo(_size.height),
      );
    }
  });

  testWidgets('育成ボードの4つの欄が 360×800 に収まる', (tester) async {
    await _pump(tester, _board());
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key('public-demo-nurture-row'));
    await tester.ensureVisible(entry);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    final board = find.byKey(const Key('public-demo-nurture-board'));
    expect(board, findsOneWidget);
    for (final tab in ['education', 'scout', 'bp', 'contract']) {
      await tester.tap(find.byKey(Key('public-demo-board-tab-$tab')));
      await tester.pumpAndSettle();
      _expectNoVerticalScroll(tester, board, tab);
      expect(
        tester
            .getRect(find.byKey(const Key('public-demo-nurture-board-close')))
            .bottom,
        lessThanOrEqualTo(_size.height),
        reason: tab,
      );
    }
  });
}
