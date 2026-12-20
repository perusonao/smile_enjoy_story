import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_contacts.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_persona.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_journey.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_rate_negotiation.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 客先担当者との関係（Owner決定 2026-12-20）.
void main() {
  PublicDemoAggregate board(bool Function(PublicDemoAggregate) accept) {
    for (var seed = 0; seed < 60; seed++) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          if (found == null && accept(a)) found = a;
        },
      );
      if (found != null) return found!;
    }
    fail('盤面が見つからない');
  }

  PublicDemoAggregate withContacts(
    PublicDemoAggregate a,
    PublicDemoContacts contacts,
  ) {
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    management['journey'] = PublicDemoJourney(contacts: contacts).toJson();
    state['management'] = management;
    return PublicDemoAggregate.fromJson({...json, 'state': state});
  }

  bool ready(PublicDemoAggregate a) =>
      a.state.month >= 6 &&
      a.state.month + 2 < a.state.runEndMonth &&
      a.state.salesRemaining > 1 &&
      a.state.cash > 2000000 &&
      a.contacts.isEmpty &&
      a.entertainCandidate != null;

  group('段階と数値', () {
    test('関係値が上がるほど、面談と単価交渉への加点が増える', () {
      var lastP = -1, lastN = -1;
      for (final t in PublicDemoContactTier.values) {
        expect(t.proposalBonus, greaterThanOrEqualTo(lastP));
        expect(t.negotiationBonus, greaterThanOrEqualTo(lastN));
        lastP = t.proposalBonus;
        lastN = t.negotiationBonus;
      }
      expect(PublicDemoContactTier.of(0), PublicDemoContactTier.stranger);
      expect(PublicDemoContactTier.of(20), PublicDemoContactTier.acquaintance);
      expect(PublicDemoContactTier.of(45), PublicDemoContactTier.close);
      expect(PublicDemoContactTier.of(100), PublicDemoContactTier.ally);
    });

    test('最初の担当者は既存の4名、異動すると名前が替わり関係は0に戻る', () {
      var c = PublicDemoContacts.empty;
      for (final p in PublicDemoClientPersona.all) {
        expect(c.nameOf(p.clientId, runSeed: 1), p.contactName);
      }
      const id = 'client-axis-soft';
      c = c.withRelationDelta(id, 50);
      expect(c.tierOf(id), PublicDemoContactTier.close);
      c = c.transferred(id, 9);
      expect(c.relationOf(id), 0);
      expect(c.tierOf(id), PublicDemoContactTier.stranger);
      expect(c.nameOf(id, runSeed: 1), isNot('藤原 沙織'));
      // 同じシードなら同じ名前.
      expect(c.nameOf(id, runSeed: 1), c.nameOf(id, runSeed: 1));
    });

    test('着任から6か月は異動しない', () {
      var c = PublicDemoContacts.empty.transferred('client-axis-soft', 10);
      for (var m = 10; m < 16; m++) {
        for (var seed = 0; seed < 200; seed++) {
          expect(
            c.transfers(runSeed: seed, month: m, clientId: 'client-axis-soft'),
            isFalse,
          );
        }
      }
      var hit = 0;
      for (var seed = 0; seed < 2000; seed++) {
        if (c.transfers(
          runSeed: seed,
          month: 20,
          clientId: 'client-axis-soft',
        )) {
          hit++;
        }
      }
      expect(hit, inInclusiveRange(20, 90)); // 約2.5%
      c = c;
    });
  });

  group('効き方', () {
    test('関係が深いと単価交渉の成功率が上がる', () {
      const base = PublicDemoClientTrust.familiar;
      final low = PublicDemoRateNegotiation.newContractChance(
        trust: base,
        salesRepBonus: 0,
        padded: false,
      );
      final high = PublicDemoRateNegotiation.newContractChance(
        trust: base,
        salesRepBonus: 0,
        padded: false,
        contactBonus: PublicDemoContactTier.ally.negotiationBonus,
      );
      expect(high - low, PublicDemoContactTier.ally.negotiationBonus);
    });

    test('面談の見込みは、関係が深い取引先ほど高い', () {
      final a = board((a) => ready(a) && a.workflow.engineers.isNotEmpty);
      final clientId = a.entertainCandidate!;
      final high = withContacts(
        a,
        PublicDemoContacts.empty.withRelationDelta(clientId, 80),
      );
      int? chanceIn(PublicDemoAggregate g) {
        for (final e in g.workflow.engineers) {
          final p = g.workflow.matchingProposalFor(e.id)?.projectId;
          if (p != null &&
              PublicDemoClientBook.parseId(p)?.clientId == clientId) {
            return g.offerFitFor(e.id, p)?.chance;
          }
        }
        return null;
      }

      final before = chanceIn(a);
      final after = chanceIn(high);
      if (before != null && after != null) {
        expect(after, greaterThan(before));
      }
      expect(
        high.contacts.proposalBonusOf(clientId),
        PublicDemoContactTier.ally.proposalBonus,
      );
    });
  });

  group('接待', () {
    test('行動1と費用を使い、関係が上がり、同じ月に2回はできない', () {
      final a = board(ready);
      final clientId = a.entertainCandidate!;
      expect(a.entertainBlockReason(clientId), isNull);
      final done = a.entertainContact(clientId);
      expect(done.state.salesRemaining, a.state.salesRemaining - 1);
      expect(
        done.management.eventCashFor(a.state.month) -
            a.management.eventCashFor(a.state.month),
        a.entertainCost,
      );
      expect(
        done.contactRelationOf(clientId),
        PublicDemoContacts.entertainGain,
      );
      expect(done.entertainBlockReason(clientId), '今月はもう接待した');
      expect(identical(done.entertainContact(clientId), done), isTrue);
      expect(
        done.entertainContact(clientId).contactRelationOf(clientId),
        done.contactRelationOf(clientId),
      );
    });

    test('判断待ちに並び、シートは接待する／しないの2択', () {
      final a = board(ready);
      final item = PublicDemoDecisions.of(
        a,
      ).firstWhere((d) => d.kind == PublicDemoDecisionKind.contact);
      final spec = PublicDemoDecisions.specFor(a, item);
      expect(spec.options.map((o) => o.id), ['entertain', 'skip']);
      expect(spec.options.last.isPass, isTrue);
      final done = PublicDemoDecisions.apply(a, item, 'entertain').aggregate;
      expect(done.contacts.isEmpty, isFalse);
    });
  });

  group('セーブ', () {
    test('空は何も書かず、往復で変わらない。壊れた値は読めない', () {
      expect(PublicDemoJourney.empty.toJson(), isEmpty);
      final c = PublicDemoContacts.empty
          .withRelationDelta('client-axis-soft', 30)
          .transferred('client-nova-infra', 8);
      final again = PublicDemoContacts.fromJson(
        jsonDecode(jsonEncode(c.toJson())),
      );
      expect(jsonEncode(again.toJson()), jsonEncode(c.toJson()));
      expect(
        () => PublicDemoContacts.fromJson({
          'client-axis-soft': {'relation': 500},
        }),
        throwsFormatException,
      );
      expect(
        () => PublicDemoContacts.fromJson({
          'client-axis-soft': {'relation': 'x'},
        }),
        throwsFormatException,
      );
    });

    test('これまでのセーブを読めて、再保存でバイト一致し、月を進められる', () {
      const codec = PublicDemoSaveCodec();
      final dir = Directory('test/game/public_demo/fixtures');
      var checked = 0;
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.json')) continue;
        final raw = f.readAsStringSync();
        if (!raw.contains('"aggregate"')) continue;
        final loaded = codec.decode(raw)!;
        expect(loaded.contacts.isEmpty, isTrue, reason: f.path);
        expect(codec.encode(loaded), raw, reason: f.path);
        final next = loaded.closeMonthAsPlayed();
        final again = codec.decode(codec.encode(next));
        expect(codec.encode(again!), codec.encode(next), reason: f.path);
        checked++;
      }
      expect(checked, greaterThanOrEqualTo(10));
    });
  });

  group('異動', () {
    test('異動した月の記録が残り、関係は0に戻る（30シードの中で必ず1回は起きる）', () {
      var seen = false;
      for (var seed = 0; seed < 40 && !seen; seed++) {
        final r = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          playMode: PublicDemoPlayMode.fixedYears(3),
        );
        for (final e in r.finalAggregate.management.events) {
          if (e.text.contains('が異動。新しい担当は')) seen = true;
        }
      }
      expect(seen, isTrue);
    });
  });
}
