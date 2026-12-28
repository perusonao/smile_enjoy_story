// 2026-12-28 夜テストプレイ: 「今月の必須」は月3〜4件、同種は一括、任意は
// 繰越表示（消えない・埋もれない）.
//
// 件数の計測は `SES_AGENDA_SEEDS=1000 flutter test <このファイル>` で
// シード数を増やせる（既定は12）.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_agenda.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_groups.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

PublicDemoPendingDecision _d(
  String id,
  PublicDemoDecisionKind kind, {
  int importance = 50,
  bool forced = false,
}) => PublicDemoPendingDecision(
  id: id,
  kind: kind,
  title: '$idの判断',
  detail: '詳細',
  costLabel: 'なし',
  importance: importance,
  forced: forced,
);

/// 重要な区分が5つ（営業・採用・社員・出来事・継続）と任意が2件.
final _busy = [
  _d('place-a', PublicDemoDecisionKind.placeIdle, importance: 6),
  _d('start-b', PublicDemoDecisionKind.startWork, importance: 6),
  _d('event-x', PublicDemoDecisionKind.randomEvent, importance: 15),
  _d('hire-a', PublicDemoDecisionKind.hireDecision, importance: 22),
  _d('hire-b', PublicDemoDecisionKind.hireDecision, importance: 22),
  _d('replace-a', PublicDemoDecisionKind.replacement, importance: 14),
  _d('raise-a', PublicDemoDecisionKind.raise, importance: 55),
  _d('privacy', PublicDemoDecisionKind.privacyCert, importance: 60),
  _d('recruit', PublicDemoDecisionKind.recruit, importance: 45),
];

List<String> _ids(Iterable<PublicDemoPendingDecision> l) =>
    l.map((d) => d.id).toList()..sort();

void main() {
  group('今月の必須と任意・繰越', () {
    test('必須は同じ区分を1件にして4件まで. 入りきらない重要と任意は繰越側に全部出る', () {
      final plan = PublicDemoAgendaLedger().plan(
        runSeed: 1,
        month: 8,
        listed: _busy,
      );
      final cards = publicDemoRequiredGroups(plan.required);
      expect(cards.length, 4);
      expect(
        _ids(plan.carry),
        containsAll(['raise-a', 'privacy', 'recruit']),
      );
      // どの判断も消えない.
      expect(_ids([...plan.required, ...plan.carry]), _ids(_busy));
      final hiring = cards.firstWhere((g) => g.count == 2 && g.title == '採用（2件）');
      expect(hiring.buttonLabel, '1件ずつ決める');
    });

    test('月を止める判断と期限の契約更新は、枠を超えても必ず必須に出る', () {
      final plan = PublicDemoAgendaLedger().plan(
        runSeed: 1,
        month: 7,
        listed: [
          ..._busy,
          _d('renewal-a', PublicDemoDecisionKind.renewal),
          _d('renewal-b', PublicDemoDecisionKind.renewal),
          _d('summer-bonus', PublicDemoDecisionKind.summerBonus),
          _d('return-day', PublicDemoDecisionKind.returnDay),
          _d('join-a', PublicDemoDecisionKind.joinOffer),
          _d('first', PublicDemoDecisionKind.recruit, forced: true),
        ],
      );
      expect(
        _ids(plan.required),
        containsAll([
          'renewal-a',
          'renewal-b',
          'summer-bonus',
          'return-day',
          'join-a',
          'first',
        ]),
      );
      final cards = publicDemoRequiredGroups(plan.required);
      expect(cards.first.isRenewalBundle, isTrue);
      // 月を止める判断を含むカードは、まとめて見送れず、先頭がその判断.
      for (final g in cards.where((g) => g.hasMust)) {
        expect(g.focus.mustDecide, isTrue);
        expect(g.canDismissAll, isFalse);
      }
    });

    test('枠はその月のあいだ固定. 片づけても次の区分は繰り上がらない', () {
      final ledger = PublicDemoAgendaLedger();
      final first = ledger.plan(runSeed: 1, month: 8, listed: _busy);
      final done = first.required.first.id;
      final after = ledger.plan(
        runSeed: 1,
        month: 8,
        listed: [
          for (final d in _busy)
            if (!first.required.any((r) => r.id == d.id) || d.id != done) d,
        ],
      );
      expect(
        _ids(after.required),
        _ids(first.required.where((d) => d.id != done)),
      );
    });

    test('ホームのミッションの判断と今月限りの判断が、先に枠を取る', () {
      final head = _d('raise-a', PublicDemoDecisionKind.raise, importance: 55);
      final plan = PublicDemoAgendaLedger().plan(
        runSeed: 1,
        month: 8,
        listed: _busy,
        head: head,
      );
      expect(_ids(plan.required), containsAll(['raise-a', 'event-x']));
    });

    test('前の月から残る判断は「繰越」. 片づいた判断の記録は翌月に持ち越さない', () {
      final ledger = PublicDemoAgendaLedger();
      ledger.plan(runSeed: 1, month: 8, listed: _busy);
      expect(ledger.carriedSince('privacy'), isNull);
      ledger.plan(
        runSeed: 1,
        month: 9,
        listed: [_busy.firstWhere((d) => d.id == 'privacy')],
      );
      expect(ledger.carriedSince('privacy'), 8);
      ledger.plan(runSeed: 1, month: 10, listed: _busy);
      expect(ledger.carriedSince('privacy'), 8);
      expect(ledger.carriedSince('recruit'), isNull);
    });

    test('見送りにした判断も一覧に残り、月を止める判断は見送りにできない', () {
      final plan = PublicDemoAgendaLedger().plan(
        runSeed: 1,
        month: 8,
        listed: [..._busy, _d('return-day', PublicDemoDecisionKind.returnDay)],
        dismissed: {'privacy', 'return-day'},
      );
      expect(_ids(plan.dismissed), ['privacy']);
      expect(_ids(plan.required), contains('return-day'));
      expect(_ids(plan.carry), isNot(contains('privacy')));
    });

    test('記録は保存して読み戻せる. 壊れた内容と別の周回は空から', () {
      final ledger = PublicDemoAgendaLedger();
      ledger.plan(runSeed: 1, month: 8, listed: _busy);
      final restored = PublicDemoAgendaLedger()..decode(ledger.encode());
      restored.plan(runSeed: 1, month: 9, listed: _busy);
      expect(restored.carriedSince('privacy'), 8);
      final other = PublicDemoAgendaLedger()..decode(ledger.encode());
      other.plan(runSeed: 2, month: 9, listed: _busy);
      expect(other.carriedSince('privacy'), isNull);
      final broken = PublicDemoAgendaLedger()..decode('{"seed":');
      broken.plan(runSeed: 1, month: 9, listed: _busy);
      expect(broken.carriedSince('privacy'), isNull);
    });

    test('参画の開始が2件なら、まとめて実行できる', () {
      final card = publicDemoRequiredGroups([
        _d('start-a', PublicDemoDecisionKind.startWork),
        _d('start-b', PublicDemoDecisionKind.startWork),
      ]).single;
      expect(card.canConfirmAll, isTrue);
      expect(card.canDismissAll, isFalse);
    });
  });

  group('件数の計測（1年・3方針）', () {
    test(
      '1か月に「今月の必須」へ出るカードは、中央値4件以下で、超えるのは月を止める判断だけ',
      () {
        final seeds =
            int.tryParse(Platform.environment['SES_AGENDA_SEEDS'] ?? '') ?? 12;
        final cards = <int>[];
        final raw = <int>[];
        final startCards = <int>[];
        final carried = <int>[];
        var overflow = 0;
        for (final policy in [
          PublicDemoStrategyPolicy.standard,
          PublicDemoStrategyPolicy.growthWithLoan,
          PublicDemoStrategyPolicy.conservative,
        ]) {
          for (var seed = 0; seed < seeds; seed++) {
            final ledger = PublicDemoAgendaLedger();
            Set<String>? keys;
            Set<String>? all;
            var fixedKeys = <String>{};
            var month = 0;
            void flush() {
              if (keys == null) return;
              cards.add(keys!.length);
              raw.add(all!.length);
              if (keys!.length > publicDemoRequiredSlots) {
                overflow++;
                // 枠を超えるのは、月を止める判断と期限の更新があるときだけ.
                expect(fixedKeys, isNotEmpty, reason: '$policy $seed $keys');
              }
            }

            PublicDemoAgendaPlan see(PublicDemoAggregate a) {
              // 月締め直後の状態（翌月分）は、翌月の頭で数える.
              if (a.state.month != month) {
                return const PublicDemoAgendaPlan(
                  required: [],
                  carry: [],
                  dismissed: [],
                );
              }
              final listed = PublicDemoDecisions.of(
                a,
              ).where((d) => d.listed).toList();
              final plan = ledger.plan(
                runSeed: a.state.runSeed,
                month: a.state.month,
                listed: listed,
              );
              for (final g in publicDemoRequiredGroups(plan.required)) {
                // 同じ区分のカードは、中身が減っても同じ1枚と数える.
                keys!.add(publicDemoDecisionTopicOf(g.focus.kind).name);
                if (g.hasMust || g.isRenewalBundle) fixedKeys.add(g.id);
                all!.addAll(g.members.map((d) => d.id));
              }
              // 消える判断はない.
              expect(plan.required.length + plan.carry.length, listed.length);
              return plan;
            }

            PublicDemoStrategyBot.run(
              seed,
              policy,
              onMonthStart: (a) {
                flush();
                keys = {};
                all = {};
                fixedKeys = {};
                month = a.state.month;
                final plan = see(a);
                startCards.add(
                  publicDemoRequiredGroups(plan.required).length,
                );
                carried.add(plan.carry.length);
              },
              onStep: see,
            );
            flush();
          }
        }
        String dist(List<int> l) {
          final s = [...l]..sort();
          return '平均${(s.fold(0, (a, b) => a + b) / s.length).toStringAsFixed(2)} '
              '中央値${s[s.length ~/ 2]} p90 ${s[s.length * 9 ~/ 10]} 最大${s.last}';
        }

        // ignore: avoid_print
        print(
          'seeds=$seeds months=${cards.length}\n'
          '月初の必須カード: ${dist(startCards)}\n'
          '1か月の必須カード: ${dist(cards)}（4件超 ${(overflow * 100 / cards.length).toStringAsFixed(2)}%）\n'
          '1か月の必須の判断（束ねる前）: ${dist(raw)}\n'
          '月初の任意・繰越: ${dist(carried)}',
        );
        cards.sort();
        expect(cards[cards.length ~/ 2], lessThanOrEqualTo(4));
        expect(overflow / cards.length, lessThan(0.05));
      },
      timeout: const Timeout(Duration(minutes: 30)),
    );
  });
}
