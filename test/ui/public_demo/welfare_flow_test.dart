// 福利厚生パッケージ3段階（Owner決定 2026-12-18）: 2年目の4月・10月に
// 「福利厚生を見直せる月」が判断待ちに出て、判断シートから段階を選べる。
// 社員タブに今の段階が出る。360×800 で、シートは中でスクロールせず、
// はみ出しもない.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_welfare.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_welfare_decisions.dart';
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

/// main（9a0c2c8）で作った2年プレイのセーブ（2年目の4月の始まり）.
PublicDemoAggregate _mainYear2April() => const PublicDemoSaveCodec().decode(
  File(
    'test/game/public_demo/fixtures/save_main_9a0c2c8_2y_month16.json',
  ).readAsStringSync(),
)!;

/// 2年プレイ（standard）の [seed] の [month] の月初め.
PublicDemoAggregate _year2(int seed, int month) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.standard,
    playMode: PublicDemoPlayMode.fixedYears(2),
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) found ??= aggregate;
    },
  );
  return found!;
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

final _sheet = find.byKey(
  const Key(
    'public-demo-decision-sheet-${PublicDemoWelfareDecisions.decisionId}',
  ),
);

/// 判断シートの中がスクロールしない（はみ出しもない）.
void _expectSheetFits(WidgetTester tester, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
  for (final element
      in find
          .descendant(of: _sheet, matching: find.byType(Scrollable))
          .evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis != Axis.vertical) continue;
    expect(position.maxScrollExtent, 0, reason: reason);
  }
}

void main() {
  testWidgets('1年目は見直しが出ず、社員タブにも出ない', (tester) async {
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 7));
    expect(find.textContaining('福利厚生を見直せる月'), findsNothing);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-welfare-row')), findsNothing);
  });

  testWidgets('2年目の4月: シートから手厚いを選ぶと社員タブに出る（360×800）', (tester) async {
    final game = _mainYear2April();
    expect(PublicDemoWelfareDecisions.pending(game), isNotNull);
    await _pump(tester, game);
    await _openTitled(tester, '福利厚生を見直せる月（今は基本）');
    expect(_sheet, findsOneWidget);
    _expectSheetFits(tester, '2年目4月');
    final spec = PublicDemoWelfareDecisions.specFor(
      game,
      PublicDemoWelfareDecisions.pending(game)!,
    );
    expect(spec.options.map((o) => o.id), ['welfare:2', 'welfare:3', 'skip']);
    for (final option in spec.options) {
      final button = find.byKey(
        Key('public-demo-decision-option-${option.id}'),
      );
      expect(button, findsOneWidget, reason: option.id);
      final rect = tester.getRect(button);
      expect(rect.bottom, lessThanOrEqualTo(_size.height), reason: option.id);
      expect(rect.right, lessThanOrEqualTo(_size.width), reason: option.id);
    }
    expect(find.text('今のまま'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-welfare:3')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-outcome-sheet')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-outcome-title')))
          .data,
      '福利厚生を手厚いにした',
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('public-demo-outcome-close')));
    await tester.pumpAndSettle();
    expect(find.textContaining('福利厚生を見直せる月'), findsNothing);

    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    final row = find.byKey(const Key('public-demo-welfare-row'));
    expect(row, findsOneWidget);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    expect(tester.getRect(row).right, lessThanOrEqualTo(_size.width));
    expect(find.textContaining('福利厚生：手厚い'), findsOneWidget);
    expect(find.text('今月見直せる'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('手厚いから下げるシートも 360×800 に収まり、5月は次の見直しが出る', (tester) async {
    for (final seed in [0, 1, 2, 4]) {
      final october = _year2(seed, 22);
      if (october.state.financialStatus.isTerminal) continue;
      final pending = PublicDemoWelfareDecisions.pending(october);
      expect(pending, isNotNull, reason: 'seed $seed');
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, october);
      await _openTitled(tester, pending!.title);
      expect(_sheet, findsOneWidget, reason: 'seed $seed');
      _expectSheetFits(tester, 'seed $seed');
    }
    final may = _year2(0, 17);
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, may);
    expect(find.textContaining('福利厚生を見直せる月'), findsNothing);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    expect(find.textContaining('福利厚生：基本'), findsOneWidget);
    expect(PublicDemoWelfare.nextChangeMonthFrom(may.state.month), 22);
    expect(find.textContaining('次の見直し'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
