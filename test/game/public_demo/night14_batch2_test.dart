import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_join_offer_view.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 夜テストプレイ 14件中の4件目（契約期間の開始月ずれ）と5件目（稼働開始月の
/// 理由表示）.
void main() {
  test('画面の契約開始月は、実際に請求した最初の月と同じ（通しプレイ）', () {
    var compared = 0;
    for (final policy in [
      PublicDemoStrategyPolicy.standard,
      PublicDemoStrategyPolicy.growthWithLoan,
    ]) {
      for (var seed = 0; seed < 12; seed++) {
        final billed = <String, int>{};
        final shown = <String, Set<int>>{};
        final lastKey = <String, String>{};
        var month = 0;
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onStep: (a) {
            final m = a.state.month;
            if (m != month) {
              if (month != 0 && m == month + 1) {
                for (final id in a.management.receivableShares.keys) {
                  var key = lastKey[id];
                  for (final x in a.workflow.assignments) {
                    if (key == null && x.engineerId == id) {
                      key = '$id|${x.projectName}|${x.projectId}';
                    }
                  }
                  if (key != null) billed.putIfAbsent(key, () => month);
                }
              }
              month = m;
            }
            final working = a.workflow.assignedEngineerIds(month: m);
            for (final x in a.workflow.assignments) {
              final key = '${x.engineerId}|${x.projectName}|${x.projectId}';
              lastKey[x.engineerId] = key;
              if (!working.contains(x.engineerId)) continue;
              (shown[key] ??= {}).add(a.contractStartMonthOf(x));
            }
          },
        );
        for (final entry in billed.entries) {
          for (final start in shown[entry.key] ?? <int>{}) {
            compared++;
            expect(
              start,
              entry.value,
              reason: 'seed $seed ${policy.toString()} ${entry.key}',
            );
          }
        }
      }
    }
    expect(compared, greaterThan(20));
  });

  test('5月の締めの経験月数は、5月に請求した人にだけ付く（6月からの人は0）', () {
    var checked = 0;
    for (var seed = 0; seed < 20; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          if (a.state.month != 6) return;
          for (final x in a.workflow.assignments) {
            checked++;
            // 6月の始まりの receivableShares は、5月の締めで請求した人.
            final billedInMay = a.management.receivableShares.containsKey(
              x.engineerId,
            );
            expect(
              x.monthsCredited,
              billedInMay ? 1 : 0,
              reason: 'seed $seed ${x.engineerId}',
            );
          }
        },
      );
    }
    expect(checked, greaterThan(0));
  });

  test('稼働開始月と理由: 4〜6月は翌月、7月以降は決まった月', () {
    expect(PublicDemoContract.workStartMonthFor(5), 6);
    expect(PublicDemoContract.workStartMonthFor(6), 7);
    expect(PublicDemoContract.workStartMonthFor(7), 7);
    expect(PublicDemoContract.workStartMonthFor(10), 10);
    expect(
      PublicDemoJoinOfferView.startNoteFor(5),
      '稼働は6月から（1年目の4〜6月は、決まった翌月から稼働）',
    );
    expect(
      PublicDemoJoinOfferView.startNoteFor(9),
      '稼働は9月から（7月以降は、決まった月から稼働）',
    );
  });
}
