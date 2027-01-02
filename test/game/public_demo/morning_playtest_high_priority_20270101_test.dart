// 朝テストプレイの優先度「高」（2027-01-01）: 契約期間は今の契約と更新後を
// 分け、開始月は参画を始めた月と一致する. 取引先枠は内訳を出す.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_period.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  test('1000シードで、参画開始・今の契約・更新後の期間が合っている', () {
    var checked = 0;
    var renewed = 0;
    for (var seed = 0; seed < 1000; seed++) {
      // 参画中の行ごと: 直前の請求月数と、最初に請求した月.
      final credited = <String, int>{};
      final joined = <String, int>{};
      final ends = <String, int>{};
      final renewals = <String, int>{};
      var previousMonth = 0;
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign[seed %
            PublicDemoStrategyPolicy.redesign.length],
        // 月の途中に受注し直すと、経験月数は0からの新しい契約になる.
        onStep: (a) {
          for (final x in a.workflow.assignments) {
            final key = '${x.engineerId}/${x.projectId}/${x.projectName}';
            if (x.monthsCredited == 0 && (credited[key] ?? 0) > 0) {
              joined.remove(key);
              credited[key] = 0;
              renewals.remove(key);
            }
          }
        },
        onMonthStart: (a) {
          final month = a.state.month;
          final live = <String>{};
          for (final x in a.workflow.assignments) {
            final key = '${x.engineerId}/${x.projectId}/${x.projectName}';
            live.add(key);
            if (x.monthsCredited == 1 && (credited[key] ?? 0) == 0) {
              joined[key] = previousMonth;
            }
            credited[key] = x.monthsCredited;
            final end = x.contractEndMonth;
            if (end == null) continue;
            final reason = 'seed $seed $month月 $key';
            final start = joined[key];
            if (start != null) {
              expect(a.contractStartMonthOf(x), start, reason: reason);
              checked++;
            }
            final termStart = a.contractTermStartMonthOf(x);
            if (x.renewalCount == 0) {
              expect(termStart, a.contractStartMonthOf(x), reason: reason);
              expect(a.joinedNoteOf(x), isEmpty, reason: reason);
            } else if (x.renewalCount > (renewals[key] ?? x.renewalCount)) {
              // 更新した直後の期間は、前の契約の翌月から.
              expect(termStart, ends[key]! + 1, reason: reason);
              renewed++;
            }
            expect(
              a.contractPeriodRangeOf(x),
              PublicDemoContractPeriod.range(
                    termStart,
                    a.contractShownEndMonthOf(x)!,
                  ) +
                  (a.awaitingContinuationOf(x)
                      ? PublicDemoContractPeriod.trialNote
                      : ''),
              reason: reason,
            );
            expect(
              a.renewalPeriodRangeOf(x),
              PublicDemoContractPeriod.range(
                end + 1,
                end + x.contractTermMonths!,
              ),
              reason: reason,
            );
            ends[key] = end;
            renewals[key] = x.renewalCount;
          }
          credited.removeWhere((k, _) => !live.contains(k));
          joined.removeWhere((k, _) => !live.contains(k));
          renewals.removeWhere((k, _) => !live.contains(k));
          previousMonth = month;
        },
      );
    }
    expect(checked, greaterThan(1000));
    expect(renewed, greaterThan(100));
  });

  test('取引先の内訳は、合計の人数と足し算が合う', () {
    var checked = 0;
    for (var seed = 0; seed < 100; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign[seed %
            PublicDemoStrategyPolicy.redesign.length],
        onMonthStart: (a) {
          final slots = a.slotOverview;
          if (slots.clients.isEmpty) return;
          var seated = 0;
          var capacity = 0;
          var over = 0;
          for (final c in slots.clients) {
            expect(slots.breakdownLine, contains('${c.name} ${c.countLabel}'));
            seated += c.seated;
            capacity += c.capacity;
            over += c.over;
          }
          expect(seated, slots.seated);
          expect(capacity, slots.capacity);
          expect(over, slots.over);
          checked++;
        },
      );
    }
    expect(checked, greaterThan(0));
  });
}
