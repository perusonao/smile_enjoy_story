// 定期テストプレイ（2026-12-23）の中優先度の修正（画面側）:
// 3. 賞与の査定が残る月は、「決めてから月を進めます」と出し、「今月見送り」と
//    矛盾させない
// 4. ミッションが勧める案件は、営業タブの先頭の案件カードに出す（「ほかの案件」に
//    隠さない）
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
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

PublicDemoAggregate? _find(
  bool Function(PublicDemoAggregate a) test, {
  int seeds = 80,
}) {
  for (var seed = 0; seed < seeds; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found;
  }
  return null;
}

/// 営業タブのカードの並び（画面と同じ: 出せる案件が先）.
List<PublicDemoProjectCardData> _cardsInOrder(PublicDemoAggregate a) {
  final month = PublicDemoProjectCardData.ofMonth(a);
  return [
    ...month.where((p) => p.staffable),
    ...month.where((p) => !p.staffable),
  ];
}

/// 先頭の判断が「待機の人を案件に提案する」で、その勧めの案件が、並び順のままだと
/// 「ほかの案件」に入ってしまう盤面（カードは3枚まで、5件以上なら2枚＋ほかの案件）.
bool _recommendedWouldBeHidden(PublicDemoAggregate a) {
  final first = PublicDemoDecisions.of(a).where((d) => d.listed).firstOrNull;
  if (first == null ||
      first.kind != PublicDemoDecisionKind.placeIdle ||
      first.engineerId == null) {
    return false;
  }
  final recommended = PublicDemoSalesDecisions.recommendedProjectFor(
    a,
    first.engineerId!,
  );
  if (recommended == null) return false;
  final cards = _cardsInOrder(a);
  if (cards.length <= 3) return false;
  final shown = cards.take(2).map((c) => c.projectId).toSet();
  return cards.any((c) => c.projectId == recommended.id) &&
      !shown.contains(recommended.id);
}

void main() {
  testWidgets('3. 賞与の査定が残る月: 警告は「決めてから月を進めます」で、「今月見送り」と出さない', (tester) async {
    final game = _find((a) => a.state.bonusDecisionPending);
    expect(game, isNotNull);
    await _pump(tester, game!);
    final warning = find.byKey(const Key('public-demo-undecided-warning'));
    expect(warning, findsOneWidget);
    final text = tester.widget<Text>(warning).data!;
    // 修正前: 「未決定（…賞与の査定…）は今月見送り」と出て、賞与の査定を決めないと
    // 月を締められない案内と食い違っていた.
    expect(text, contains('賞与'));
    expect(text, endsWith('を決めてから月を進めます'));
    expect(text, isNot(contains('今月見送り')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('4. ミッションが勧める案件は、営業タブの先頭のカードに出る（ほかの案件に隠れない）', (tester) async {
    final game = _find(_recommendedWouldBeHidden, seeds: 200);
    expect(game, isNotNull, reason: '勧めの案件が隠れる盤面が見つかる');
    final first = PublicDemoDecisions.of(game!).where((d) => d.listed).first;
    final recommendedId = PublicDemoSalesDecisions.recommendedProjectFor(
      game,
      first.engineerId!,
    )!.id;
    await _pump(tester, game);
    // 製品の画面のまま営業タブへ（詳しい操作ではなく、新しいカードの画面）.
    await tester.tap(find.byKey(PublicDemoTab.sales.navKey));
    await tester.pumpAndSettle();
    final card = find.byKey(Key('public-demo-project-card-$recommendedId'));
    expect(card, findsOneWidget, reason: '勧めの案件が最初から見える');
    // 案件カードの先頭（一番上）にある.
    final cards = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith(
            'public-demo-project-card-',
          ),
    );
    final tops = [
      for (final e in cards.evaluate())
        tester.getTopLeft(find.byWidget(e.widget)).dy,
    ];
    expect(tester.getTopLeft(card).dy, tops.reduce((a, b) => a < b ? a : b));
    expect(tester.takeException(), isNull);
  });
}
