// 参画した月数の数え方: 経歴の月数と今の契約の月数の合計は、請求した月だけ
// 1つ増え、減らない. チーム案件・増員・穴埋めで契約の行を置き換えると、
// それまでの月数が経歴に残らず消えていた.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';

import 'test_support/public_demo_strategy_bot.dart';

Map<String, int> _engagedMonths(PublicDemoAggregate a) => {
  for (final e in a.workflow.engineers)
    e.id:
        (a.state.runtimeForOrNull(e.id)?.careerHistory ?? const []).fold<int>(
          0,
          (sum, h) => sum + h.experienceMonths,
        ) +
        a.workflow.assignments
            .where((r) => r.engineerId == e.id)
            .fold<int>(0, (sum, r) => sum + r.monthsCredited),
};

void main() {
  test('経歴と今の契約を合わせた月数は、請求した月の分だけ増える', () {
    var replaced = 0;
    PublicDemoAggregate? replacedBoard;
    for (final policy in [
      ...PublicDemoStrategyPolicy.all,
      ...PublicDemoStrategyPolicy.redesign,
    ]) {
      for (var seed = 1; seed <= 30; seed++) {
        PublicDemoAggregate? previous;
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onStep: (a) {
            final before = previous;
            previous = a;
            if (before == null) return;
            // 締めは成長を適用した月で見分ける（3月の締めは月が進まない）.
            final closed =
                a.state.growthAppliedMonths.length >
                before.state.growthAppliedMonths.length;
            final billed = closed
                ? before.workflow.assignedEngineerIds(month: before.state.month)
                : const <String>{};
            final was = _engagedMonths(before);
            final now = _engagedMonths(a);
            for (final MapEntry(key: id, value: months) in now.entries) {
              final old = was[id];
              if (old == null) continue;
              expect(
                months,
                old + (billed.contains(id) ? 1 : 0),
                reason: 'seed $seed ${before.state.month}月→${a.state.month}月 $id',
              );
              final oldRow = before.workflow.assignments
                  .where((r) => r.engineerId == id)
                  .firstOrNull;
              final newRow = a.workflow.assignments
                  .where((r) => r.engineerId == id)
                  .firstOrNull;
              if (oldRow != null &&
                  newRow != null &&
                  newRow.monthsCredited < oldRow.monthsCredited) {
                replaced++;
                replacedBoard ??= a;
              }
            }
          },
        );
      }
    }
    expect(replaced, greaterThan(0), reason: '契約の行を置き換える盤面を通る');
    // 増えた経歴は、保存して読み直しても同じ.
    const codec = PublicDemoSaveCodec();
    final reloaded = codec.decode(codec.encode(replacedBoard!));
    expect(_engagedMonths(reloaded!), _engagedMonths(replacedBoard!));
  });
}
