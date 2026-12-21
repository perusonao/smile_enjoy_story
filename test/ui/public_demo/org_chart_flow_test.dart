// 組織図（Owner決定 2026-12-20）: 360×800 でスクロールなしに、顔・役職・
// グループの状態（好調／普通／不調）を見せ、グループの編成を操作できる.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_organization.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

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

/// グループが [groups] 以上できた月初の盤面（慎重編成のボットが作る）.
PublicDemoAggregate _board({
  int groups = 2,
  PublicDemoOrgStyle style = PublicDemoOrgStyle.careful,
}) {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan.withOrg(style),
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (found == null &&
            a.orgBlockReason == null &&
            a.organization.groups.length >= groups &&
            a.organization.groups.any((g) => g.hasLeader)) {
          found = a;
        }
      },
    );
    if (found != null) return found!;
  }
  fail('グループが$groups以上できた盤面が見つからない');
}

/// 4グループ（上限）にした盤面.
PublicDemoAggregate _fullBoard() {
  var a = _board();
  // 開発の人を分けて、上限の4グループまで増やす.
  while (a.organization.groups.length < PublicDemoOrgRules.maxGroups) {
    final g = a.organization.groups.firstWhere(
      (g) => g.memberIds.length >= 2,
      orElse: () => a.organization.groups.first,
    );
    if (g.memberIds.length < 2) break;
    final mover = g.memberIds.lastWhere((id) => id != g.leaderId);
    final next = a
        .removeFromOrgGroup(mover)
        .createOrgGroup(g.field, memberIds: [mover]);
    if (identical(next, a)) break;
    a = next;
  }
  return a;
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = const Size(360, 800);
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
  await tester.tap(find.byKey(PublicDemoTab.employees.navKey));
  await tester.pumpAndSettle();
}

Future<void> _openChart(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('public-demo-org-entry')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('社員が6人未満なら、組織図の入口は出ない', (tester) async {
    await _pump(tester, PublicDemoAggregate.start(runSeed: 1));
    expect(find.byKey(const Key('public-demo-org-entry')), findsNothing);
  });

  testWidgets('組織図は360×800でスクロールなしに、状態・役職・顔を見せる', (tester) async {
    final game = _board(groups: 2);
    await _pump(tester, game);
    await _openChart(tester);
    final sheet = find.byKey(const Key('public-demo-org-chart-sheet'));
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: find.byType(Scrollable)),
      findsNothing,
      reason: '組織図は1画面',
    );
    for (final g in game.organization.groups) {
      expect(find.byKey(Key('org-group-${g.id}')), findsOneWidget);
      final label = tester.widget<Text>(find.byKey(Key('org-state-${g.id}')));
      expect(['好調', '普通', '不調', '休職中'], contains(label.data));
    }
    expect(tester.takeException(), isNull);
    final box = tester.getRect(sheet);
    expect(box.bottom, lessThanOrEqualTo(800));
    expect(box.width, lessThanOrEqualTo(360));
  });

  testWidgets('上限の4グループでも、組織図は360×800にはみ出さない', (tester) async {
    final game = _fullBoard();
    expect(game.organization.groups.length, greaterThanOrEqualTo(3));
    await _pump(tester, game);
    await _openChart(tester);
    final sheet = find.byKey(const Key('public-demo-org-chart-sheet'));
    expect(
      find.descendant(of: sheet, matching: find.byType(Scrollable)),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
    expect(tester.getRect(sheet).bottom, lessThanOrEqualTo(800));
  });

  testWidgets('グループを開いて、手当を変え、リーダーを決められる', (tester) async {
    final game = _board(groups: 1);
    await _pump(tester, game);
    await _openChart(tester);
    final g = game.organization.groups.first;
    await tester.tap(find.byKey(Key('org-group-${g.id}')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(Key('public-demo-org-group-sheet-${g.id}')),
      findsOneWidget,
    );
    // 手当を5万円にすると、人件費の増加が書かれる.
    await tester.tap(find.byKey(const Key('org-allowance-50000')));
    await tester.pumpAndSettle();
    expect(find.textContaining('人件費が月'), findsOneWidget);
    // なしに戻すと、払わない不満の注意が出る.
    await tester.tap(find.byKey(const Key('org-allowance-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('払わないとリーダーの不満がたまります'), findsOneWidget);
    // 適性は分かった分だけ（分かった n/3）で出る.
    final fit = find.byKey(Key('org-fit-${g.memberIds.first}'));
    expect(fit, findsOneWidget);
    expect(tester.widget<Text>(fit).data, contains('リーダー適性'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('降格は確認が出て、理由を1on1で伝えるかを選べる', (tester) async {
    final game = _board(groups: 1);
    await _pump(tester, game);
    await _openChart(tester);
    final g = game.organization.groups.firstWhere((g) => g.hasLeader);
    await tester.tap(find.byKey(Key('org-group-${g.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('org-demote')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('org-demote-explain')), findsOneWidget);
    expect(find.byKey(const Key('org-demote-plain')), findsOneWidget);
    await tester.tap(find.byKey(const Key('org-demote-plain')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
