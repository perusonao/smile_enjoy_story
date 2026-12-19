// 社員パラメータと配置転換（Owner決定 2026-12-16）: 社員カードは 360×800 で
// スクロールなしのまま。分かったパラメータはカードから開くシートに短い札で
// 出し、未判明は並べずに数だけ出す.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_person_profile.dart';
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

List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

PublicDemoAggregate _botMonth(int month) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    0,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) captured ??= aggregate;
    },
  );
  return captured!;
}

/// [game] で [id] についてたくさん分かったことにする（表示の確認用）.
PublicDemoAggregate _withKnowledge(PublicDemoAggregate game, String id) {
  const codec = PublicDemoSaveCodec();
  final json = (jsonDecode(codec.encode(game)) as Map).cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  final management = (state['management'] as Map? ?? {})
      .cast<String, dynamic>();
  management['traitKnowledge'] = {
    id: {
      'techDev': 'clear',
      'techOps': 'faint',
      'sociability': 'clear',
      'proposal': 'clear',
      'patience': 'clear',
      'ambition': 'clear',
      'health': 'clear',
      'feelings': 'clear',
    },
  };
  state['management'] = management;
  (json['aggregate'] as Map)['state'] = state;
  return codec.decode(jsonEncode(json))!;
}

void main() {
  testWidgets('社員タブは360×800でスクロールなし、カードから分かったことが見える', (tester) async {
    final base = _botMonth(9);
    final id = base.workflow.engineers
        .map((e) => e.id)
        .firstWhere((id) => !base.management.isWarned(id));
    final game = _withKnowledge(base, id);
    await _pump(tester, game);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    expect(_scrollExtents(tester).every((s) => s == 0), isTrue, reason: '社員タブ');
    // 履歴書・社員カードにパラメータ11種は出さない.
    expect(find.textContaining('社交性'), findsNothing);

    final card = find.byKey(Key('public-demo-employee-card-$id'));
    expect(card, findsOneWidget);
    await tester.tap(card);
    await tester.pumpAndSettle();
    // 社員詳細（Owner決定 2026-12-18）: 研修・1on1 の選択肢は残し、
    // 「パラメータ」「スキルシート」欄をタブで切り替える.
    expect(find.byKey(const Key('public-demo-profile-panel')), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-decision-option-talk')),
      findsOneWidget,
    );
    expect(_scrollExtents(tester).every((s) => s == 0), isTrue);
    // 能力ランク表示（2026-12-18）: ランクと特徴名は常に出し、パラメータは
    // タイル（ランク・バー・効果の色）. 一言と分かる条件はタイルの詳細に出す.
    expect(find.byKey(const Key('public-demo-ability-header')), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-profile-tab-params')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-profile-params')), findsOneWidget);
    expect(_scrollExtents(tester).every((s) => s == 0), isTrue, reason: '欄');
    final rows = PublicDemoPersonProfile.paramRows(game, id);
    final social = rows.firstWhere((r) => r.label == '社交性');
    expect(['高', '中', '低'], contains(social.mark));
    final ops = rows.firstWhere((r) => r.label == '運用・保守');
    expect(ops.mark, endsWith('？'), reason: 'うっすら分かったもの');
    expect(rows.any((r) => r.label == '本音' && r.known), isTrue);
    // タイル: 分かったものはランク（A/B/C）、うっすらは「？」付き、未判明は「？」.
    final tiles = {
      for (final tile in PublicDemoPersonProfile.ofEmployee(
        game,
        id,
      ).ability.tiles)
        tile.key: tile,
    };
    expect(tiles, hasLength(12));
    for (final tile in tiles.values) {
      expect(
        find.byKey(Key('public-demo-ability-tile-${tile.key}')),
        findsOneWidget,
        reason: tile.key,
      );
    }
    expect(['A', 'B', 'C'], contains(tiles['sociability']!.mark));
    expect(tiles['techOps']!.mark, endsWith('？'));
    expect(tiles['feelings']!.known, isTrue);
    // 未判明は「？」と分かる条件（詳細に出る）.
    final unknown = rows.where((r) => !r.known).toList();
    expect(unknown, isNotEmpty);
    for (final row in unknown) {
      expect(row.mark, '？');
      expect(row.line, endsWith('分かる'));
    }
    final attendance = tiles['attendance']!;
    expect(attendance.known, isFalse);
    expect(attendance.mark, '？');
    await tester.tap(
      find.byKey(const Key('public-demo-ability-tile-attendance')),
    );
    await tester.pumpAndSettle();
    expect(find.text(attendance.how), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-ability-detail-close')));
    await tester.pumpAndSettle();
    // 分かったものの一言に数字の「力」は出さない.
    for (final row in rows.where((r) => r.known && !r.faint)) {
      expect(RegExp(r'[0-9]').hasMatch(row.line), isFalse, reason: row.line);
    }
    await tester.tap(find.byKey(const Key('public-demo-profile-tab-sheet')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-sheet-career')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-sheet-skills')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-sheet-padding')), findsOneWidget);
    expect(_scrollExtents(tester).every((s) => s == 0), isTrue, reason: 'シート');
    // 数字の「力」は出さない.
    final facts = PublicDemoSalesDecisions.traitFacts(game, id);
    for (final fact in facts.facts) {
      expect(RegExp(r'[0-9]').hasMatch(fact), isFalse, reason: fact);
    }
    expect(facts.note, contains('あと'));
  });

  test('何も分からない人は、未判明を並べず一行だけ', () {
    final game = PublicDemoAggregate.initial();
    final facts = PublicDemoSalesDecisions.traitFacts(game, 'eng-01');
    expect(facts.facts, isEmpty);
    expect(facts.note, contains('まだ分からない'));
  });
}
