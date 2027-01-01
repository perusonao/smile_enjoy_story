import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_slots.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_random_event_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_display_data.dart';

import '../../game/public_demo/test_support/client_bankruptcy_boards.dart';
import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

/// 夜テストプレイ指摘（2026-12-30、2バッチ目）の3件.
void main() {
  group('赤字の月のひよりの一言は、理由で分かれる', () {
    String line({
      required int received,
      required int labor,
      int billed = 0,
      int waiting = 0,
      int? proposable,
      int waitingLabor = 0,
      List<PublicDemoMoneyItem> items = const [],
    }) {
      const rent = 100000;
      final other = items.fold<int>(0, (sum, i) => sum + i.amount);
      final change = received - labor - rent - other;
      final money = PublicDemoMoneyMonth(
        month: 8,
        openingCash: 5000000,
        received: received,
        receivedShares: const [],
        labor: labor,
        salesRepLabor: 0,
        departureLabor: 0,
        rent: rent,
        otherItems: items,
        billed: billed,
        billedShares: const [],
        closingCash: 5000000 + change,
      );
      return publicDemoMonthlyReportHiyoriLine(
        PublicDemoMonthlyReportDisplayData(
          closedMonth: 8,
          openingCash: 5000000,
          closingCash: money.closingCash,
          cashDelta: change,
          revenue: billed,
          cashReceived: received,
          receivables: billed,
          totalExpenses: labor + rent + other,
          salaryPaid: labor,
          fixedCostsPaid: rent,
          bonusPaid: 0,
          trainingCost: 0,
          recruitmentCost: 0,
          netIncome: billed - labor - rent - other,
          assignedCount: 2,
          waitingCount: waiting,
          proposableWaitingCount: proposable,
          waitingLabor: waitingLabor,
          nextMonthJoinNames: const [],
          isFiscalYearCompleted: false,
          isFinanciallyTerminal: false,
          nextActionHeadline: null,
          money: PublicDemoMoneyResult(plan: null, actual: money),
        ),
      );
    }

    test('毎月の収支は黒字で、一時的な出費が原因。金額の大きい順に挙げる', () {
      final text = line(
        received: 1500000,
        labor: 1000000,
        items: const [
          PublicDemoMoneyItem(PublicDemoMoneyItemKind.recruitment, 100000),
          PublicDemoMoneyItem(PublicDemoMoneyItemKind.office, 1200000),
          PublicDemoMoneyItem(PublicDemoMoneyItemKind.bonus, 900000),
        ],
      );
      expect(text, contains('大きい順に移転120万円・賞与90万円の出費'));
      expect(text, contains('毎月の収支は黒字'));
    });

    test('待機は、その月に費用が出たときだけ理由にする', () {
      expect(
        line(
          received: 500000,
          labor: 1000000,
          waiting: 1,
          waitingLabor: 400000,
        ),
        '赤字です。大きい原因は順に待機の人件費40万円・毎月の支出超過20万円。'
        '待機の1人を案件に入れましょう。',
      );
      // 費用が出ていない待機（締めのあとに入社した人など）は理由にしない.
      expect(
        line(received: 500000, labor: 1000000, waiting: 1),
        '赤字です。人件費など毎月の支出が売上を上回っています。',
      );
    });

    test('今月の請求が毎月の支出に届いていれば、入金の時間差', () {
      expect(
        line(received: 500000, labor: 1000000, billed: 1500000),
        '赤字です。今月の売上が入るのは来月です。入金を待ちましょう。',
      );
    });

    test('主因は金額の順。小さい出費より大きい支出超過が先', () {
      expect(
        line(
          received: 500000,
          labor: 2400000,
          billed: 600000,
          items: const [
            PublicDemoMoneyItem(PublicDemoMoneyItemKind.recruitment, 100000),
          ],
        ),
        '赤字です。大きい原因は順に毎月の支出超過200万円・求人10万円。',
      );
      expect(
        line(
          received: 500000,
          labor: 1000000,
          billed: 1500000,
          items: const [
            PublicDemoMoneyItem(PublicDemoMoneyItemKind.office, 1200000),
          ],
        ),
        '赤字です。大きい原因は順に移転120万円・入金の時間差60万円。',
      );
    });

    test('毎月の支出が売上を超えている', () {
      expect(
        line(received: 500000, labor: 1000000, billed: 600000),
        '赤字です。人件費など毎月の支出が売上を上回っています。',
      );
    });
  });

  group('取引先の枠の表示', () {
    PublicDemoClientSlot slot(String id, int capacity, int members) =>
        PublicDemoClientSlot(
          clientId: id,
          name: id,
          trustLabel: '初取引',
          capacity: capacity,
          members: [
            for (var i = 0; i < members; i++)
              PublicDemoSlotMember(
                name: '$id$i',
                use: PublicDemoSlotUse.working,
              ),
          ],
        );

    PublicDemoSlotOverview overview(List<PublicDemoClientSlot> clients) =>
        PublicDemoSlotOverview(
          clients: clients,
          waitingNames: const [],
          joiningNames: const [],
          outlookLine: '',
        );

    test('枠を超えた人は分けて数え、使用と空きの合計が枠の数になる', () {
      final o = overview([slot('a', 1, 2), slot('b', 2, 1)]);
      expect(o.seated + o.free, o.capacity);
      expect(o.countLine, '取引先の枠 2/3人（空き1）・枠外1人');
    });

    test('超えた人がいなければ、今までどおり', () {
      final o = overview([slot('a', 2, 2), slot('b', 1, 0)]);
      expect(o.countLine, '取引先の枠 2/3人（空き1）');
    });
  });

  group('取引先の倒産リスクは、同じ会社の全員の影響を出す', () {
    // この出来事は新しく抽選しない（予兆つきの倒産に置き換えた）ので、
    // 抽選していた頃のセーブと同じ形を、遊んでいる月に入れて確かめる.
    PublicDemoAggregate find({required bool coworker}) {
      for (final a in botMonthStarts(
        seeds: 600,
        policies: const [PublicDemoStrategyPolicy.standard],
      )) {
        if (a.state.month == 7) continue;
        for (final ids in billingByClient(a).values) {
          for (final id in ids) {
            final saved = withSavedBankruptcyRisk(a, id);
            final event = saved.currentRandomEvent!;
            if (saved.randomEventIsOpen &&
                PublicDemoRandomEvent.misfortuneOf(
                  runSeed: saved.state.runSeed,
                  event: event,
                ) &&
                saved.clientBankruptcyPeople(event).others.isNotEmpty ==
                    coworker) {
              return saved;
            }
          }
        }
      }
      throw StateError('not found (coworker: $coworker)');
    }

    for (final coworker in [true, false]) {
      test(coworker ? '同じ会社に別の人がいる' : '対象の人だけ', () {
        final a = find(coworker: coworker);
        final event = a.currentRandomEvent!;
        final people = a.clientBankruptcyPeople(event);
        final spec = PublicDemoRandomEventDecisions.specFor(
          a,
          PublicDemoRandomEventDecisions.pending(a)!,
        );
        expect(spec.ifNothing, contains('${people.target}は待機に'));
        expect(spec.ifNothing, isNot(contains('担当の人')));
        for (final other in people.others) {
          expect(spec.ifNothing, contains(other));
          expect(spec.ifNothing, contains('の契約は続く'));
        }

        final closed = a.closeMonthAsPlayed();
        final news = closed.management.events
            .where((e) => e.text.contains('取引先が倒産した'))
            .single;
        expect(news.text, contains('${people.target}は来月から待機'));
        for (final other in people.others) {
          expect(news.text, contains(other));
        }
      });
    }
  });
}
