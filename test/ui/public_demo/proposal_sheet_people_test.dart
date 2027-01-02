// 2027-01-02: 提案シートで、誰の提案かが顔アイコンだけでは分からず、取引先の
// 枠「2/3人」を誰が使っているかも一部の画面でしか分からなかった。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_forced_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

/// 自動プレイの各月の始まり（複数の方針）.
List<PublicDemoAggregate> _boards() {
  final out = <PublicDemoAggregate>[];
  for (var seed = 0; seed < 4; seed++) {
    for (final policy in PublicDemoStrategyPolicy.redesign) {
      PublicDemoStrategyBot.run(seed, policy, onMonthStart: out.add);
    }
  }
  return out;
}

/// 提案の選択肢（取引先の枠を出すもの）.
Iterable<(PublicDemoAggregate, PublicDemoDecisionSpec)> _specs() sync* {
  for (final game in _boards()) {
    for (final engineer in PublicDemoSalesDecisions.idleEngineers(game)) {
      yield (
        game,
        PublicDemoSalesDecisions.employeeProposeSpec(game, engineer.id),
      );
    }
    for (final d in PublicDemoDecisions.of(game)) {
      if (d.kind != PublicDemoDecisionKind.preEntrySales) continue;
      yield (game, PublicDemoDecisions.specFor(game, d));
    }
    final forced = PublicDemoForcedSales.nextProposal(game);
    if (forced != null) {
      yield (
        game,
        PublicDemoForcedSales.proposalSpec(
          game,
          engineerId: forced.engineerId,
          projects: forced.projects,
        ),
      );
    }
  }
}

void main() {
  test('枠を出す提案の選択肢は、対象の人と枠を使う人の名前を出す', () {
    var checked = 0;
    var withUsers = 0;
    for (final (_, spec) in _specs()) {
      for (final option in spec.options) {
        if (option.slotNote == null) continue;
        checked++;
        final people = option.peopleLine;
        expect(people, isNotNull, reason: '${spec.id} ${option.id}');
        expect(people, startsWith('対象：'));
        final projectId = option.id.split(':').last;
        final clientId = PublicDemoClientBook.parseId(projectId)!.clientId;
        // 枠の数（本人を除く）と同じ人数の名前が並ぶ.
        final used = RegExp(r'枠(\d+)/').firstMatch(option.slotNote!)!.group(1)!;
        final names = people!.split('利用中：');
        final shown = names.length < 2 ? 0 : names[1].split('、').length;
        expect(shown, int.parse(used), reason: '$clientId $people');
        if (shown > 0) withUsers++;
      }
    }
    expect(checked, greaterThan(20));
    expect(withUsers, greaterThan(0));
  });

  testWidgets('名前の行を足しても、提案シートは 360×800 で崩れない', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var shown = 0;
    for (final (_, spec) in _specs().take(60)) {
      if (!spec.options.any((o) => o.peopleLine != null)) continue;
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: SesTheme.build(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showPublicDemoDecisionSheet(context, spec),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: spec.id);
      shown++;
    }
    expect(shown, greaterThan(5));
  });
}
