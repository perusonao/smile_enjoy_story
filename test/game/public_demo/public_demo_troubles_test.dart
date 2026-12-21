import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment_pricing.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_troubles.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// トラブルイベント（Owner決定 2026-12-18）.
void main() {
  PublicDemoAggregate board(
    bool Function(PublicDemoAggregate) accept, {
    PublicDemoStrategyPolicy policy = PublicDemoStrategyPolicy.standard,
    int seeds = 60,
  }) {
    for (var seed = 0; seed < seeds; seed++) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (aggregate) {
          if (found == null && accept(aggregate)) found = aggregate;
        },
      );
      if (found != null) return found!;
    }
    fail('盤面が見つからない');
  }

  /// 保存形式を通して経営の帳簿を書き換える（本物と同じ経路）.
  PublicDemoAggregate edit(
    PublicDemoAggregate a,
    void Function(Map<String, dynamic> management) change,
  ) {
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    change(management);
    state['management'] = management;
    return PublicDemoAggregate.fromJson({...json, 'state': state});
  }

  PublicDemoAggregate withTroubles(
    PublicDemoAggregate a,
    PublicDemoTroubles troubles,
  ) => edit(a, (m) => m['troubles'] = troubles.toJson());

  PublicDemoAggregate withTrust(
    PublicDemoAggregate a,
    String clientId,
    PublicDemoClientTrust trust,
  ) => edit(a, (m) {
    final book = Map<String, dynamic>.from(
      (m['clientBook'] as Map?) ?? a.management.clientBook.toJson(),
    );
    final map = Map<String, dynamic>.from(book['trust'] as Map);
    map[clientId] = trust.name;
    book['trust'] = map;
    m['clientBook'] = book;
  });

  String? bookClientOf(PublicDemoAggregate a, String id) {
    final c = a.workingContractOf(id);
    if (c == null) return null;
    final client = PublicDemoAssignmentPricing.clientIdFor(a.state, c);
    return client != null && a.management.clientBook.trustOf(client) != null
        ? client
        : null;
  }

  bool quiet(PublicDemoAggregate a) =>
      a.state.month + 2 < a.state.runEndMonth &&
      a.state.month % 12 != 3 &&
      a.state.salesRemaining > 1 &&
      a.state.cash > 2000000 &&
      a.troubles.isEmpty;

  /// 参画中で、期限がしばらく先の社員（帳簿の取引先）.
  String? workerOf(PublicDemoAggregate a) {
    for (final e in a.workflow.engineers) {
      final c = a.workingContractOf(e.id);
      if (c != null &&
          c.contractEndMonth! >= a.state.month + 2 &&
          bookClientOf(a, e.id) != null) {
        return e.id;
      }
    }
    return null;
  }

  PublicDemoTrouble trouble(
    PublicDemoAggregate a,
    String id,
    PublicDemoTroubleKind kind, {
    String? response,
  }) => PublicDemoTrouble(
    engineerId: id,
    kind: kind,
    month: a.state.month,
    responseId: response,
  );

  group('表と確率', () {
    test('11種・7系統で、対応は2〜3つ。行動を使うのはセキュリティだけ', () {
      expect(PublicDemoTroubleKind.values.length, 11);
      expect(
        {for (final k in PublicDemoTroubleKind.values) k.category}.length,
        7,
      );
      for (final kind in PublicDemoTroubleKind.values) {
        final responses = kind.responses;
        expect(responses.length, inInclusiveRange(2, 3), reason: kind.name);
        expect({for (final r in responses) r.id}.length, responses.length);
        expect(
          responses.first.quality,
          PublicDemoTroubleQuality.good,
          reason: kind.name,
        );
        expect(kind.unanswered.quality, PublicDemoTroubleQuality.poor);
        for (final r in responses) {
          expect(
            r.usesAction,
            kind.isSecurity && r.quality == PublicDemoTroubleQuality.good,
            reason: '${kind.name}/${r.id}',
          );
        }
      }
      // ユーザーの設計どおりの選択肢.
      expect(
        PublicDemoTroubleKind.alcoholSlip.responses.map((r) => r.label),
        containsAll(['注意する', '飲み会を控えさせる', '放置する']),
      );
      expect(
        PublicDemoTroubleKind.garnishment.responses.map((r) => r.label),
        containsAll(['債務を立て替える', '本人に任せる']),
      );
    });

    test('素行・勤怠が低い人ほど起きやすく、頻度は低い', () {
      const t = PublicDemoTroubles.empty;
      for (final kind in PublicDemoTroubleKind.values) {
        int bp(PublicDemoTraitBand b) =>
            t.chanceBp(kind: kind, band: b, engineerId: 'x', month: 8);
        expect(
          bp(PublicDemoTraitBand.low),
          greaterThan(bp(PublicDemoTraitBand.medium)),
          reason: kind.name,
        );
        expect(
          bp(PublicDemoTraitBand.medium),
          greaterThanOrEqualTo(bp(PublicDemoTraitBand.high)),
          reason: kind.name,
        );
        // 1種類あたり、最も起きやすい人でも月3％未満（2026-12-21 少し多めに）.
        expect(bp(PublicDemoTraitBand.low), lessThan(300), reason: kind.name);
      }
      // 素行の低い人が1か月に何か起こす確率は1割未満.
      final sum = PublicDemoTroubleKind.values
          .where((k) => k.trigger == PublicDemoTroubleTrigger.conduct)
          .fold<int>(
            0,
            (s, k) =>
                s +
                t.chanceBp(
                  kind: k,
                  band: PublicDemoTraitBand.low,
                  engineerId: 'x',
                  month: 8,
                ),
          );
      expect(sum, lessThan(1000));
    });

    test('抽選は同じ入力なら同じ結果で、確率どおりに当たる', () {
      bool hit(int seed, int bp) => PublicDemoTroubles.roll(
        runSeed: seed,
        month: 8,
        engineerId: 'eng-09',
        kind: PublicDemoTroubleKind.dataLeak,
        bp: bp,
      );
      expect(hit(1, 0), isFalse);
      expect(hit(7, 10000), isTrue);
      for (var seed = 0; seed < 20; seed++) {
        expect(hit(seed, 500), hit(seed, 500));
      }
      var hits = 0;
      for (var seed = 0; seed < 4000; seed++) {
        if (hit(seed, 500)) hits++;
      }
      expect(hits, inInclusiveRange(130, 270)); // 5%
    });

    test('印: 飲み会を控える・断った前借り・注意・副業の扱い・研修が確率を動かす', () {
      var t = PublicDemoTroubles.empty;
      int bp(PublicDemoTroubleKind k, PublicDemoTraitBand b) =>
          t.chanceBp(kind: k, band: b, engineerId: 'e1', month: 10);
      final slip = bp(
        PublicDemoTroubleKind.alcoholSlip,
        PublicDemoTraitBand.low,
      );
      final garnish = bp(
        PublicDemoTroubleKind.garnishment,
        PublicDemoTraitBand.medium,
      );
      final absent = bp(
        PublicDemoTroubleKind.absenteeism,
        PublicDemoTraitBand.low,
      );
      final leak = bp(PublicDemoTroubleKind.dataLeak, PublicDemoTraitBand.low);
      t = t
          .withMark(PublicDemoTroubles.markRestrain, 'e1', 8)
          .withMark(PublicDemoTroubles.markDebt, 'e1', 8)
          .withMark(PublicDemoTroubles.markWarned, 'e1', 8)
          .withMark(PublicDemoTroubles.markDeclared, 'e1', 8)
          .copyWith(trainedMonth: 8);
      expect(
        bp(PublicDemoTroubleKind.alcoholSlip, PublicDemoTraitBand.low),
        lessThan(slip),
      );
      expect(
        bp(PublicDemoTroubleKind.garnishment, PublicDemoTraitBand.medium),
        greaterThan(garnish),
      );
      expect(
        bp(PublicDemoTroubleKind.absenteeism, PublicDemoTraitBand.low),
        absent ~/ 2,
      );
      expect(
        bp(PublicDemoTroubleKind.sideJobExposed, PublicDemoTraitBand.low),
        0,
      );
      expect(
        bp(PublicDemoTroubleKind.dataLeak, PublicDemoTraitBand.low),
        leak * 30 ~/ 100,
      );
      // 印は6か月で切れる（副業の扱いだけはずっと）.
      expect(t.markedIn(PublicDemoTroubles.markRestrain, 'e1', 14), isTrue);
      expect(t.markedIn(PublicDemoTroubles.markRestrain, 'e1', 15), isFalse);
      expect(t.markedIn(PublicDemoTroubles.markDeclared, 'e1', 40), isTrue);
    });
  });

  group('対応の質と取引先の信頼', () {
    PublicDemoTroubleOutcome outcome(
      PublicDemoTroubleKind kind,
      String? response, {
      bool trained = false,
      bool onSite = true,
    }) => PublicDemoTroubles.outcomeOf(
      PublicDemoTrouble(
        engineerId: 'e1',
        kind: kind,
        month: 8,
        responseId: response,
      ),
      trained: trained,
      onSite: onSite,
    );

    test('重い出来事: きちんと対応0段・安く済ませると1段・放置2段', () {
      const kind = PublicDemoTroubleKind.dataLeak;
      expect(outcome(kind, 'apologize').trustDrop, 0);
      expect(outcome(kind, 'compensate').trustDrop, 1);
      expect(outcome(kind, null).trustDrop, 2);
      expect(outcome(kind, 'leave').trustDrop, 2);
    });

    test('軽い出来事: きちんと0段・安く済ませても0段・放置1段', () {
      const kind = PublicDemoTroubleKind.alcoholSlip;
      expect(outcome(kind, 'warn').trustDrop, 0);
      expect(outcome(kind, 'refrain').trustDrop, 0);
      expect(outcome(kind, null).trustDrop, 1);
    });

    test('現場に関わらない出来事・参画していない人は取引先に響かない', () {
      expect(outcome(PublicDemoTroubleKind.garnishment, null).trustDrop, 0);
      expect(
        outcome(PublicDemoTroubleKind.dataLeak, null, onSite: false).trustDrop,
        0,
      );
      expect(
        outcome(
          PublicDemoTroubleKind.alcoholSlip,
          'refrain',
          onSite: false,
        ).relation,
        0,
      );
    });

    test('セキュリティ研修: 信頼の下がりが1段小さく、評判の下がりと費用は半分', () {
      const kind = PublicDemoTroubleKind.dataLeak;
      expect(outcome(kind, null, trained: true).trustDrop, 1);
      expect(outcome(kind, 'compensate', trained: true).trustDrop, 0);
      expect(
        outcome(kind, null, trained: true).reputation,
        outcome(kind, null).reputation ~/ 2,
      );
      final compensate = kind.responseFor('compensate')!;
      expect(
        PublicDemoTroubles.costOf(kind, compensate, trained: true),
        compensate.cash ~/ 2,
      );
      // セキュリティ以外には効かない.
      expect(
        outcome(PublicDemoTroubleKind.snsFlame, null, trained: true).trustDrop,
        outcome(PublicDemoTroubleKind.snsFlame, null).trustDrop,
      );
    });
  });

  group('セーブ', () {
    test('帳簿は往復でき、空ならセーブに書かない', () {
      expect(PublicDemoTroubles.empty.toJson(), isEmpty);
      final t = PublicDemoTroubles(
        items: [
          const PublicDemoTrouble(
            engineerId: 'eng-03',
            kind: PublicDemoTroubleKind.lostDevice,
            month: 9,
            responseId: 'lock',
          ),
          const PublicDemoTrouble(
            engineerId: 'eng-04',
            kind: PublicDemoTroubleKind.snsFlame,
            month: 9,
          ),
        ],
        lastMonths: const {'eng-03': 9},
        marks: const {'restrain:eng-03': 9},
        trainedMonth: 7,
        lastSecurityMonth: 9,
      );
      final again = PublicDemoTroubles.fromJson(
        jsonDecode(jsonEncode(t.toJson())),
      );
      expect(jsonEncode(again.toJson()), jsonEncode(t.toJson()));
    });

    test('壊れた帳簿は読み込みで弾く', () {
      expect(
        () => PublicDemoTroubles.fromJson({'items': 'x'}),
        throwsFormatException,
      );
      expect(
        () => PublicDemoTroubles.fromJson({
          'items': [
            {'engineerId': 'a', 'kind': 'nope', 'month': 8},
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => PublicDemoTroubles.fromJson({
          'items': [
            {
              'engineerId': 'a',
              'kind': 'dataLeak',
              'month': 8,
              'response': 'warn',
            },
          ],
        }),
        throwsFormatException,
      );
    });

    test('main（9391649）などこれまでのセーブを読めて、月を進められ、勝手に書き足さない', () {
      const codec = PublicDemoSaveCodec();
      final dir = Directory('test/game/public_demo/fixtures');
      final names = [
        for (final f in dir.listSync())
          if (f is File && f.path.endsWith('.json')) f.path,
      ]..sort();
      expect(names.length, greaterThanOrEqualTo(10));
      for (final path in names) {
        final raw = File(path).readAsStringSync();
        if (!raw.contains('"aggregate"')) continue; // 公開デモのセーブだけ.
        final loaded = codec.decode(raw);
        expect(loaded, isNotNull, reason: path);
        expect(raw.contains('"troubles"'), isFalse, reason: path);
        expect(codec.encode(loaded!), raw, reason: path);
        expect(loaded.troubles.isEmpty, isTrue, reason: path);
        final next = loaded.closeMonthAsPlayed();
        expect(next.state.month, loaded.state.month + 1, reason: path);
        final again = codec.decode(codec.encode(next));
        expect(codec.encode(again!), codec.encode(next), reason: path);
      }
    });
  });

  PublicDemoAggregate editState(
    PublicDemoAggregate a,
    void Function(Map<String, dynamic> state) change,
  ) {
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    change(state);
    return PublicDemoAggregate.fromJson({...json, 'state': state});
  }

  group('判断待ちと対応', () {
    test('トラブルは判断待ちに並び、答えたら消える', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final game = withTroubles(
        a,
        PublicDemoTroubles(
          items: [trouble(a, id, PublicDemoTroubleKind.alcoholSlip)],
        ),
      );
      final item = PublicDemoDecisions.of(
        game,
      ).firstWhere((d) => d.kind == PublicDemoDecisionKind.trouble);
      expect(item.engineerId, id);
      expect(item.title, contains('酒席での失言'));
      final spec = PublicDemoDecisions.specFor(game, item);
      expect(spec.options.map((o) => o.id), ['warn', 'refrain', 'leave']);
      expect(spec.options.last.isPass, isTrue);
      final answered = game.respondToTrouble(id, 'warn');
      expect(answered.troubleOf(id)!.responseId, 'warn');
      expect(
        PublicDemoDecisions.of(
          answered,
        ).where((d) => d.kind == PublicDemoDecisionKind.trouble),
        isEmpty,
      );
    });

    test('セキュリティの対応は行動とお金を使い、答え直せない', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final game = withTroubles(
        a,
        PublicDemoTroubles(
          items: [trouble(a, id, PublicDemoTroubleKind.dataLeak)],
        ),
      );
      expect(game.troubleBlockReason(id, 'apologize'), isNull);
      final done = game.respondToTrouble(id, 'apologize');
      expect(done.state.salesRemaining, game.state.salesRemaining - 1);
      expect(
        done.management.eventCashFor(game.state.month) -
            game.management.eventCashFor(game.state.month),
        200000,
      );
      expect(
        done.management.events.last.kind,
        PublicDemoManagementEventKind.trouble,
      );
      expect(done.troubleBlockReason(id, 'compensate'), 'もう答えた');
      expect(identical(done.respondToTrouble(id, 'compensate'), done), isTrue);
    });

    test('行動が残っていなければ行動を使う対応は選べず、お金だけの対応は選べる', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final tired = editState(
        withTroubles(
          a,
          PublicDemoTroubles(
            items: [trouble(a, id, PublicDemoTroubleKind.dataLeak)],
          ),
        ),
        (s) => s['salesUsed'] = s['salesCapacity'],
      );
      expect(tired.troubleBlockReason(id, 'apologize'), '今月の行動は使い切り（来月回復）');
      expect(tired.troubleBlockReason(id, 'compensate'), isNull);
      final done = tired.respondToTrouble(id, 'compensate');
      expect(done.state.salesRemaining, 0);
      expect(done.troubleOf(id)!.responseId, 'compensate');
    });

    test('現金が足りない対応は選べない', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final broke = editState(
        withTroubles(
          a,
          PublicDemoTroubles(
            items: [trouble(a, id, PublicDemoTroubleKind.dataLeak)],
          ),
        ),
        (s) => s['cash'] = 100000,
      );
      expect(
        broke.troubleBlockReason(id, 'compensate'),
        startsWith('現金が足りません'),
      );
      expect(broke.troubleBlockReason(id, 'apologize'), startsWith('現金が足りません'));
      expect(broke.troubleBlockReason(id, 'leave'), isNull);
    });

    test('立て替えた前借りは、翌月の締めで戻る', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final game = withTroubles(
        a,
        PublicDemoTroubles(
          items: [trouble(a, id, PublicDemoTroubleKind.advanceRequest)],
        ),
      );
      final done = game.respondToTrouble(id, 'advance');
      final month = game.state.month;
      expect(
        done.management.eventCashFor(month) -
            game.management.eventCashFor(month),
        100000,
      );
      expect(
        done.management.eventCashFor(month + 1) -
            game.management.eventCashFor(month + 1),
        -100000,
      );
    });
  });

  group('締め', () {
    test('きちんと対応: 満足度だけが動き、取引先の信頼は変わらない', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final client = bookClientOf(a, id)!;
      final control = a.closeMonthAsPlayed();
      final game = withTroubles(
        a,
        PublicDemoTroubles(
          items: [trouble(a, id, PublicDemoTroubleKind.dataLeak)],
        ),
      ).respondToTrouble(id, 'apologize');
      final next = game.closeMonthAsPlayed();
      expect(
        next.management.satisfactionDeltaFor(id) -
            control.management.satisfactionDeltaFor(id),
        -5,
      );
      expect(
        next.management.clientBook.trustOf(client),
        control.management.clientBook.trustOf(client),
      );
      expect(next.management.reputation, control.management.reputation - 1);
      expect(next.workingContractOf(id), isNotNull);
      expect(
        next.management.events.any(
          (e) =>
              e.kind == PublicDemoManagementEventKind.trouble &&
              e.engineerId == id &&
              e.text.contains('調査して謝罪に出向く'),
        ),
        isTrue,
      );
      // 片付いたトラブルは次の月に持ち越さない.
      expect(
        next.troubles.items.where(
          (t) => t.engineerId == id && t.month == a.state.month,
        ),
        isEmpty,
      );
    });

    test('見舞金で安く済ませると、信頼の高い取引先は1段下がる', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final client = bookClientOf(a, id)!;
      final trusted = withTrust(a, client, PublicDemoClientTrust.trusted);
      final game = withTroubles(
        trusted,
        PublicDemoTroubles(
          items: [trouble(trusted, id, PublicDemoTroubleKind.dataLeak)],
        ),
      ).respondToTrouble(id, 'compensate');
      final next = game.closeMonthAsPlayed();
      final control = trusted.closeMonthAsPlayed();
      // 更新があれば信頼に戻るので、取引先に穴があった月は戻らない.
      expect(
        PublicDemoClientTrust.values.indexOf(
          next.management.clientBook.trustOf(client)!,
        ),
        lessThan(
          PublicDemoClientTrust.values.indexOf(
            control.management.clientBook.trustOf(client)!,
          ),
        ),
      );
      expect(next.workingContractOf(id), isNotNull);
    });

    test('放置して信頼が底を割ると、その取引先の契約が終わる', () {
      final a = board(
        (a) => quiet(a) && workerOf(a) != null,
        policy: PublicDemoStrategyPolicy.growthWithLoan,
      );
      final id = workerOf(a)!;
      final client = bookClientOf(a, id)!;
      final familiar = withTrust(a, client, PublicDemoClientTrust.familiar);
      final game = withTroubles(
        familiar,
        PublicDemoTroubles(
          items: [trouble(familiar, id, PublicDemoTroubleKind.dataLeak)],
        ),
      );
      final next = game.closeMonthAsPlayed();
      // 同じ取引先の人は全員終わる.
      for (final e in familiar.workflow.engineers) {
        if (bookClientOf(familiar, e.id) == client) {
          expect(next.workingContractOf(e.id), isNull, reason: e.id);
        }
      }
      expect(
        next.management.events.any(
          (e) =>
              e.kind == PublicDemoManagementEventKind.trouble &&
              e.text.contains('底を割った'),
        ),
        isTrue,
      );
      expect(
        next.management.clientBook.trustOf(client),
        PublicDemoClientTrust.firstDeal,
      );
      expect(
        next.management.reputation,
        lessThan(familiar.management.reputation),
      );
    });

    test('信頼の取引先なら、放置しても底は割らず、契約は続く', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final client = bookClientOf(a, id)!;
      final trusted = withTrust(a, client, PublicDemoClientTrust.trusted);
      final next = withTroubles(
        trusted,
        PublicDemoTroubles(
          items: [trouble(trusted, id, PublicDemoTroubleKind.dataLeak)],
        ),
      ).closeMonthAsPlayed();
      expect(next.workingContractOf(id), isNotNull);
      expect(
        next.management.clientBook.trustOf(client),
        PublicDemoClientTrust.firstDeal,
      );
    });

    test('セキュリティ研修を受けていれば、放置しても信頼の下がりは1段小さい', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final client = bookClientOf(a, id)!;
      final familiar = withTrust(a, client, PublicDemoClientTrust.familiar);
      final month = familiar.state.month;
      final game = withTroubles(
        familiar,
        PublicDemoTroubles(
          items: [trouble(familiar, id, PublicDemoTroubleKind.dataLeak)],
          trainedMonth: month - 2,
        ),
      );
      expect(game.securityTrained, isTrue);
      final next = game.closeMonthAsPlayed();
      // 底は割らず、契約は続く.
      expect(next.workingContractOf(id), isNotNull);
      expect(
        next.management.clientBook.trustOf(client),
        PublicDemoClientTrust.firstDeal,
      );
    });

    test('金銭トラブルを本人任せにすると、満足度が下がり面談に響く', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final control = a.closeMonthAsPlayed();
      final next = withTroubles(
        a,
        PublicDemoTroubles(
          items: [trouble(a, id, PublicDemoTroubleKind.garnishment)],
        ),
      ).respondToTrouble(id, 'selfPay').closeMonthAsPlayed();
      expect(
        next.management.satisfactionDeltaFor(id) -
            control.management.satisfactionDeltaFor(id),
        -10,
      );
      expect(next.management.attendanceIssueMonths[id], a.state.month);
    });

    test('酒の失言を放置すると評判が下がり、飲み会を控えさせれば印が残る', () {
      final a = board((a) => quiet(a) && workerOf(a) != null);
      final id = workerOf(a)!;
      final control = a.closeMonthAsPlayed();
      final left = withTroubles(
        a,
        PublicDemoTroubles(
          items: [trouble(a, id, PublicDemoTroubleKind.alcoholSlip)],
        ),
      ).closeMonthAsPlayed();
      expect(left.management.reputation, control.management.reputation - 2);
      final refrained = withTroubles(
        a,
        PublicDemoTroubles(
          items: [trouble(a, id, PublicDemoTroubleKind.alcoholSlip)],
        ),
      ).respondToTrouble(id, 'refrain').closeMonthAsPlayed();
      expect(
        refrained.troubles.markedIn(
          PublicDemoTroubles.markRestrain,
          id,
          a.state.month + 1,
        ),
        isTrue,
      );
      expect(refrained.management.reputation, control.management.reputation);
    });
  });

  group('セキュリティ研修', () {
    test('10月と、セキュリティのトラブルのあとに勧め、受ければ1年効く', () {
      final a = board(
        (a) =>
            quiet(a) &&
            PublicDemoCalendar.monthOfYear(a.state.month) == 10 &&
            a.state.cash > 3000000,
      );
      expect(a.canOfferSecurityTraining, isTrue);
      expect(
        PublicDemoDecisions.of(
          a,
        ).any((d) => d.kind == PublicDemoDecisionKind.securityTraining),
        isTrue,
      );
      final cost = a.securityTrainingCost;
      expect(cost, PublicDemoTroubles.trainingCost);
      final done = a.trainSecurity();
      expect(
        done.management.eventCashFor(a.state.month) -
            a.management.eventCashFor(a.state.month),
        cost,
      );
      expect(done.state.salesRemaining, a.state.salesRemaining);
      expect(done.canOfferSecurityTraining, isFalse);
      expect(identical(done.trainSecurity(), done), isTrue);
      final next = done.closeMonthAsPlayed();
      expect(next.securityTrained, isTrue);
      expect(next.troubles.trainedIn(next.state.month + 11), isTrue);
      expect(next.troubles.trainedIn(next.state.month + 12), isFalse);
    });

    test('ふだんは勧めず、セキュリティのトラブルのあとは勧める', () {
      final a = board(
        (a) =>
            quiet(a) &&
            PublicDemoCalendar.monthOfYear(a.state.month) != 10 &&
            PublicDemoCalendar.monthOfYear(a.state.month) != 4,
      );
      expect(a.canOfferSecurityTraining, isFalse);
      expect(a.securityTrainingBlockReason, '今は受けられない');
      final after = withTroubles(
        a,
        PublicDemoTroubles(lastSecurityMonth: a.state.month - 1),
      );
      expect(after.canOfferSecurityTraining, isTrue);
      final late = withTroubles(
        a,
        PublicDemoTroubles(lastSecurityMonth: a.state.month - 4),
      );
      expect(late.canOfferSecurityTraining, isFalse);
    });

    test('お金が足りなければ受けられない', () {
      final a = board(
        (a) =>
            quiet(a) &&
            PublicDemoCalendar.monthOfYear(a.state.month) == 10 &&
            a.state.cash > 3000000,
      );
      final broke = editState(a, (s) => s['cash'] = 100000);
      expect(broke.securityTrainingBlockReason, startsWith('現金が足りません'));
      expect(identical(broke.trainSecurity(), broke), isTrue);
    });
  });

  group('抽選の通し（ボットのプレイ）', () {
    test('月に1件まで・最後の月には出ない・同じ人は間をあける・現場の出来事は参画中の人だけ', () {
      var total = 0;
      for (var seed = 0; seed < 80; seed++) {
        final lastByPerson = <String, int>{};
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          onMonthStart: (a) {
            final now = a.troubles.items.where((t) => t.month == a.state.month);
            expect(
              now.length,
              lessThanOrEqualTo(
                PublicDemoTroubles.monthlyCap(a.workflow.engineers.length),
              ),
              reason: 'seed $seed',
            );
            for (final t in now) {
              total++;
              expect(a.state.month, lessThan(a.state.runEndMonth));
              final last = lastByPerson[t.engineerId];
              if (last != null) {
                expect(
                  t.month - last,
                  greaterThanOrEqualTo(PublicDemoTroubles.cooldownMonths),
                );
              }
              lastByPerson[t.engineerId] = t.month;
              if (t.kind.onSite) {
                expect(
                  a.workflow
                      .assignedEngineerIds(month: a.state.month)
                      .contains(t.engineerId),
                  isTrue,
                  reason: '${t.kind.name} seed $seed',
                );
              }
              // 素行・勤怠が「高」の人に、確率ゼロの種類は起きない.
              final traits = a.traitsOf(t.engineerId);
              final band = traits.bandOf(
                t.kind.trigger == PublicDemoTroubleTrigger.conduct
                    ? PublicDemoTrait.conduct
                    : PublicDemoTrait.attendance,
              );
              if (band == PublicDemoTraitBand.high) {
                expect(
                  t.kind.bp[2],
                  greaterThan(0),
                  reason: '${t.kind.name} は素行・勤怠の高い人には起きない',
                );
              }
              // 起きたら、その人の素行か勤怠が分かる.
              expect(
                a
                    .traitKnowledgeOf(t.engineerId)
                    .knowsClearly(
                      t.kind.trigger == PublicDemoTroubleTrigger.conduct
                          ? PublicDemoTrait.conduct
                          : PublicDemoTrait.attendance,
                    ),
                isTrue,
              );
            }
          },
        );
      }
      expect(total, greaterThan(0));
    });
  });
}
