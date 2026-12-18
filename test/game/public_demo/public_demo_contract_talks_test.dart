import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment_pricing.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_talks.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 撤退・契約終了・相談イベント（Owner決定 2026-12-18）.
void main() {
  /// 標準の方針で進めた盤面のうち、[accept] を満たす最初のもの.
  PublicDemoAggregate board(
    bool Function(PublicDemoAggregate) accept, {
    PublicDemoStrategyPolicy policy = PublicDemoStrategyPolicy.standard,
    int seeds = 40,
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

  /// 期限のある契約で参画中の社員（今月より先まで続く契約）.
  List<String> workingIds(PublicDemoAggregate a, {int minEnd = 0}) => [
    for (final e in a.workflow.engineers)
      if (a.workingContractOf(e.id) case final c?
          when c.contractEndMonth! >= a.state.month + minEnd &&
              c.contractEndMonth! < a.state.runEndMonth)
        e.id,
  ];

  bool quiet(PublicDemoAggregate a) =>
      a.state.month + 2 < a.state.runEndMonth &&
      a.state.month % 12 != 3 &&
      a.state.salesRemaining > 0 &&
      a.contractTalks.isEmpty;

  /// 相談・空いた現場を差し込んだ盤面（保存形式を通すので本物と同じ）.
  PublicDemoAggregate withTalks(
    PublicDemoAggregate a,
    PublicDemoContractTalks talks,
  ) {
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    management['contractTalks'] = talks.toJson();
    state['management'] = management;
    return PublicDemoAggregate.fromJson({...json, 'state': state});
  }

  String? clientOf(PublicDemoAggregate a, String id) =>
      PublicDemoAssignmentPricing.clientIdFor(
        a.state,
        a.workingContractOf(id)!,
      );

  group('契約を延長しない', () {
    test('期限の月に「延長しない」を選ぶと、更新の判断が消え、締めで待機に戻る', () {
      final a = board(
        (a) =>
            quiet(a) &&
            a.contractsEndingThisMonth.any(
              (x) => a.nonRenewalBlockReason(x.engineerId) == null,
            ),
      );
      final id = a.contractsEndingThisMonth
          .firstWhere((x) => a.nonRenewalBlockReason(x.engineerId) == null)
          .engineerId;
      expect(
        PublicDemoDecisions.of(a).any((d) => d.id == 'renewal-$id'),
        isTrue,
      );
      final flagged = a.setNonRenewal(id, on: true);
      expect(flagged.isNonRenewal(id), isTrue);
      expect(flagged.renewalChoiceFor(id), PublicDemoRenewalChoice.end);
      expect(
        PublicDemoDecisions.of(flagged).any((d) => d.id == 'renewal-$id'),
        isFalse,
      );
      expect(flagged.state.salesRemaining, a.state.salesRemaining);
      final next = flagged.closeMonthAsPlayed();
      expect(next.workingContractOf(id), isNull);
      expect(next.isNonRenewal(id), isFalse);
      expect(next.workflow.engineers.any((e) => e.id == id), isTrue);
    });

    test('期限より前に選べば、期限までは参画を続けて満了で終わる', () {
      final a = board((a) => quiet(a) && workingIds(a, minEnd: 2).isNotEmpty);
      final id = workingIds(a, minEnd: 2).first;
      final end = a.workingContractOf(id)!.contractEndMonth!;
      var game = a.setNonRenewal(id, on: true);
      final reputation = game.management.reputation;
      game = game.closeMonthAsPlayed();
      expect(game.workingContractOf(id), isNotNull);
      expect(game.isNonRenewal(id), isTrue);
      while (game.state.month <= end && !game.state.isCloseBlocked) {
        game = game.closeMonthAsPlayed();
      }
      expect(game.workingContractOf(id), isNull);
      // 満了で終わるだけなので、途中撤退のような評判の罰はない.
      expect(
        game.management.events.where(
          (e) =>
              e.kind == PublicDemoManagementEventKind.withdrawal &&
              e.month >= a.state.month,
        ),
        isEmpty,
      );
      expect(reputation, a.management.reputation);
    });

    test('ほかの更新の答えを選ぶと「延長しない」は取り消される', () {
      final a = board(
        (a) =>
            quiet(a) &&
            a.contractsEndingThisMonth.any(
              (x) => a.nonRenewalBlockReason(x.engineerId) == null,
            ),
      );
      final id = a.contractsEndingThisMonth
          .firstWhere((x) => a.nonRenewalBlockReason(x.engineerId) == null)
          .engineerId;
      final back = a
          .setNonRenewal(id, on: true)
          .setRenewalChoice(id, PublicDemoRenewalChoice.renewSame);
      expect(back.isNonRenewal(id), isFalse);
      expect(back.renewalChoiceFor(id), PublicDemoRenewalChoice.renewSame);
    });

    test('参画していない人には選べない（理由が出る）', () {
      final a = PublicDemoAggregate.initial(runSeed: 3);
      expect(a.nonRenewalBlockReason('eng-01'), isNotNull);
      expect(identical(a.setNonRenewal('eng-01', on: true), a), isTrue);
    });
  });

  group('途中撤退', () {
    test('締めで契約が終わり、評判と同じ取引先の仲間の関係が下がる', () {
      final a = board((a) {
        if (!quiet(a)) return false;
        final ids = workingIds(a, minEnd: 1);
        return ids.any(
          (id) =>
              clientOf(a, id) != null &&
              ids.any((o) => o != id && clientOf(a, o) == clientOf(a, id)),
        );
      }, seeds: 80);
      final ids = workingIds(a, minEnd: 1);
      final id = ids.firstWhere(
        (id) =>
            clientOf(a, id) != null &&
            ids.any((o) => o != id && clientOf(a, o) == clientOf(a, id)),
      );
      final mate = ids.firstWhere(
        (o) => o != id && clientOf(a, o) == clientOf(a, id),
      );
      expect(a.withdrawalBlockReason(id), isNull);
      final base = a.closeMonthAsPlayed();
      final out = a.setWithdrawal(id, on: true).closeMonthAsPlayed();
      expect(out.workingContractOf(id), isNull);
      expect(base.workingContractOf(id), isNotNull);
      expect(
        out.management.events.any(
          (e) =>
              e.kind == PublicDemoManagementEventKind.withdrawal &&
              e.month == a.state.month,
        ),
        isTrue,
      );
      // 評判: 撤退しなかった締めより低い.
      expect(out.management.reputation, lessThan(base.management.reputation));
      final mateRelation = out.workingContractOf(mate)?.clientRelation;
      final baseRelation = base.workingContractOf(mate)?.clientRelation;
      if (mateRelation != null && baseRelation != null) {
        expect(
          mateRelation,
          baseRelation - PublicDemoContractTalks.withdrawalColleagueRelation,
        );
      }
    });

    test('撤退の取り消しは何も残さない', () {
      final a = board((a) => quiet(a) && workingIds(a, minEnd: 1).isNotEmpty);
      final id = workingIds(a, minEnd: 1).first;
      final back = a.setWithdrawal(id, on: true).setWithdrawal(id, on: false);
      expect(back.contractTalks.isEmpty, isTrue);
    });
  });

  group('相談', () {
    ({PublicDemoAggregate game, String id}) consulted({
      PublicDemoConsultationKind kind = PublicDemoConsultationKind.quitCompany,
      PublicDemoConsultationReason reason = PublicDemoConsultationReason.lowPay,
    }) {
      final a = board((a) => quiet(a) && workingIds(a, minEnd: 2).isNotEmpty);
      final id = workingIds(a, minEnd: 2).first;
      return (
        game: withTalks(
          a,
          PublicDemoContractTalks(
            consultations: [
              PublicDemoConsultation(
                engineerId: id,
                kind: kind,
                reason: reason,
                month: a.state.month,
              ),
            ],
          ),
        ),
        id: id,
      );
    }

    int deltaOf(PublicDemoAggregate a, String id) =>
        a.management.satisfactionDeltas[id] ?? 0;

    test('相談は判断待ちに出て、退職予兆の1on1とは重ならない', () {
      final (:game, :id) = consulted();
      final items = PublicDemoDecisions.of(game);
      expect(
        items.where((d) => d.kind == PublicDemoDecisionKind.consultation),
        hasLength(1),
      );
      expect(items.any((d) => d.id == 'warning-$id'), isFalse);
      final spec = PublicDemoDecisions.specFor(
        game,
        items.firstWhere((d) => d.kind == PublicDemoDecisionKind.consultation),
      );
      expect(spec.options.map((o) => o.id), [
        'listen',
        'keepGoing',
        'acceptResignation',
      ]);
    });

    test('話を聞くと行動を1使い、理由が分かり、理由に合う手で大きく持ち直す', () {
      final (:game, :id) = consulted();
      final heard = game.listenToConsultation(id);
      expect(heard.state.salesRemaining, game.state.salesRemaining - 1);
      expect(heard.consultationOf(id)!.heard, isTrue);
      final item = PublicDemoDecisions.of(
        heard,
      ).firstWhere((d) => d.kind == PublicDemoDecisionKind.consultation);
      final spec = PublicDemoDecisions.specFor(heard, item);
      expect(spec.options.map((o) => o.id), [
        'remedy:reassign',
        'remedy:training',
        'remedy:raise',
      ]);
      expect(spec.options.last.label, contains('おすすめ'));

      final ignored = game.closeMonthAsPlayed();
      final matched = heard
          .retainWith(id, PublicDemoRetentionRemedy.raise)
          .closeMonthAsPlayed();
      final other = heard
          .retainWith(id, PublicDemoRetentionRemedy.training)
          .closeMonthAsPlayed();
      final heardOnly = heard.closeMonthAsPlayed();
      final base = deltaOf(ignored, id) - PublicDemoContractTalks.pressedDelta;
      expect(
        deltaOf(matched, id) - base,
        PublicDemoContractTalks.matchedRemedyDelta,
      );
      expect(
        deltaOf(other, id) - base,
        PublicDemoContractTalks.otherRemedyDelta,
      );
      expect(
        deltaOf(heardOnly, id) - base,
        PublicDemoContractTalks.heardOnlyDelta,
      );
      // 放置すると退職の予兆.
      expect(ignored.management.isWarned(id), isTrue);
      expect(
        matched.contractTalks.consultationIn(id, game.state.month),
        isNull,
      );
    });

    test('研修は5万円、昇給は翌月から月2万円ずっと上がる', () {
      final (:game, :id) = consulted();
      final heard = game.listenToConsultation(id);
      final trained = heard.retainWith(id, PublicDemoRetentionRemedy.training);
      expect(
        trained.state.cash,
        heard.state.cash - PublicDemoContractTalks.trainingCost,
      );
      final raised = heard.retainWith(id, PublicDemoRetentionRemedy.raise);
      expect(raised.contractTalks.raises[id], game.state.month + 1);
      final a = heard.closeMonthAsPlayed().closeMonthAsPlayed();
      final b = raised.closeMonthAsPlayed().closeMonthAsPlayed();
      expect(
        a.state.cash - b.state.cash,
        greaterThanOrEqualTo(PublicDemoContractTalks.raiseAmount),
      );
    });

    test('「そのまま続けるよう伝える」は満足度が下がり、退職の予兆と無理が残る', () {
      final (:game, :id) = consulted();
      final pressed = game
          .respondToConsultation(id, PublicDemoConsultationResponse.keepGoing)
          .closeMonthAsPlayed();
      expect(pressed.management.isWarned(id), isTrue);
      expect(pressed.contractTalks.strainedIn(id, pressed.state.month), isTrue);
    });

    test('「退職を受け入れる」は締めで退職する', () {
      final (:game, :id) = consulted();
      final out = game
          .respondToConsultation(
            id,
            PublicDemoConsultationResponse.acceptResignation,
          )
          .closeMonthAsPlayed();
      expect(out.workflow.engineers.any((e) => e.id == id), isFalse);
      expect(out.management.departures.any((d) => d.engineerId == id), isTrue);
    });

    test('「現場を抜けたい」は引き上げられる（撤退と同じ罰）', () {
      final (:game, :id) = consulted(
        kind: PublicDemoConsultationKind.leaveSite,
        reason: PublicDemoConsultationReason.underused,
      );
      final out = game
          .respondToConsultation(id, PublicDemoConsultationResponse.pullOut)
          .closeMonthAsPlayed();
      expect(out.workingContractOf(id), isNull);
      expect(out.workflow.engineers.any((e) => e.id == id), isTrue);
    });
  });

  group('即日退職と代わりの人', () {
    test('相談の段階で答えていれば即日退職は起きない（無理も残らない）', () {
      // 無理（相談を放置・続けさせた）がなく、満足度が極端に低くもない人は、
      // 抽選の対象にならない.
      expect(const PublicDemoContractTalks().strainedIn('eng-01', 10), isFalse);
      expect(
        PublicDemoContractTalks(
          strainMonths: const {'eng-01': 9},
        ).strainedIn('eng-01', 10),
        isTrue,
      );
      expect(
        PublicDemoContractTalks(
          strainMonths: const {'eng-01': 6},
        ).strainedIn('eng-01', 10),
        isFalse,
      );
    });

    test('抽選は seed で決まり、40%前後', () {
      var hits = 0;
      for (var seed = 0; seed < 2000; seed++) {
        if (PublicDemoContractTalks.rollSuddenQuit(
          runSeed: seed,
          month: 10,
          engineerId: 'eng-01',
        )) {
          hits++;
        }
      }
      expect(hits, inInclusiveRange(700, 900));
      expect(
        PublicDemoContractTalks.rollSuddenQuit(
          runSeed: 7,
          month: 10,
          engineerId: 'eng-01',
        ),
        PublicDemoContractTalks.rollSuddenQuit(
          runSeed: 7,
          month: 10,
          engineerId: 'eng-01',
        ),
      );
    });

    PublicDemoAggregate? injectVacancy(PublicDemoAggregate a) {
      final ids = workingIds(
        a,
        minEnd: 2,
      ).where((id) => clientOf(a, id) != null);
      if (ids.isEmpty) return null;
      final site = a.workingContractOf(ids.first)!;
      return withTalks(
        a,
        PublicDemoContractTalks(
          vacancies: [
            PublicDemoVacancy(
              key: 'gone-1',
              month: a.state.month,
              quitterName: '退職した人',
              projectName: site.projectName,
              rate: site.monthlyRate ?? 600000,
              endMonth: site.contractEndMonth!,
              termMonths: site.contractTermMonths ?? 3,
              clientRelation: site.clientRelation ?? 50,
              clientId: clientOf(a, ids.first),
              projectId: site.projectId,
              tier: site.priceTier,
            ),
          ],
        ),
      );
    }

    /// 空いた現場を差し込んだ盤面. [withStaff] なら当てられる待機社員がいる.
    ({PublicDemoAggregate game, String key, String clientId}) vacancyBoard({
      bool withStaff = false,
    }) {
      final a = board((a) {
        if (!quiet(a)) return false;
        final game = injectVacancy(a);
        if (game == null) return false;
        return !withStaff ||
            game.replacementStaffFor(game.vacancyOf('gone-1')!) != null;
      }, seeds: 120);
      final game = injectVacancy(a)!;
      return (
        game: game,
        key: 'gone-1',
        clientId: game.vacancyOf('gone-1')!.clientId!,
      );
    }

    test('空いた現場は判断待ちに出て、待機社員を当てると来月から参画し、信頼は1段だけ下がる', () {
      final (:game, :key, :clientId) = vacancyBoard(withStaff: true);
      final item = PublicDemoDecisions.of(
        game,
      ).firstWhere((d) => d.kind == PublicDemoDecisionKind.vacancy);
      final spec = PublicDemoDecisions.specFor(game, item);
      expect(spec.options.map((o) => o.id), ['staff', 'partner', 'skip']);
      expect(spec.options.first.disabledReason, isNull);
      final staff = game.replacementStaffFor(game.vacancyOf(key)!)!;
      final trust = game.management.clientBook.trustOf(clientId)!;
      final filled = game.fillVacancyWithStaff(key);
      expect(filled.state.salesRemaining, game.state.salesRemaining - 1);
      final next = filled.closeMonthAsPlayed();
      expect(next.workingContractOf(staff), isNotNull);
      expect(
        next.management.clientBook.trustOf(clientId)!.index,
        (trust.index - 1).clamp(0, 2),
      );
    });

    test('当てなければ契約は終わり、信頼は2段下がる（底なら全員の契約が終わる）', () {
      final (:game, key: _, :clientId) = vacancyBoard();
      final trust = game.management.clientBook.trustOf(clientId)!;
      final next = game.closeMonthAsPlayed();
      final working = [
        for (final e in next.workflow.engineers)
          if (next.workingContractOf(e.id) case final c?
              when PublicDemoAssignmentPricing.clientIdFor(next.state, c) ==
                  clientId)
            e.id,
      ];
      if (trust.index < 2) {
        expect(working, isEmpty);
        expect(
          next.management.events.any((e) => e.text.contains('底を割った')),
          isTrue,
        );
      } else {
        expect(
          next.management.clientBook.trustOf(clientId),
          PublicDemoClientTrust.firstDeal,
        );
      }
      expect(next.contractTalks.vacancies, isEmpty);
    });
  });

  group('セーブ', () {
    test('撤退・相談・空いた現場はセーブを往復しても残り、何もなければ鍵を書かない', () {
      final a = board((a) => quiet(a) && workingIds(a, minEnd: 2).isNotEmpty);
      expect(a.toJson().toString().contains('contractTalks'), isFalse);
      final id = workingIds(a, minEnd: 2).first;
      final talks = PublicDemoContractTalks(
        nonRenewals: {id},
        consultations: [
          PublicDemoConsultation(
            engineerId: id,
            kind: PublicDemoConsultationKind.leaveSite,
            reason: PublicDemoConsultationReason.padded,
            month: a.state.month,
            heard: true,
            remedy: PublicDemoRetentionRemedy.training,
          ),
        ],
        lastConsultMonths: {id: a.state.month},
        strainMonths: {id: a.state.month - 1},
        raises: {id: a.state.month + 1},
      );
      final game = withTalks(a, talks);
      final json = game.toJson();
      final restored = PublicDemoAggregate.fromJson(json);
      expect(restored.toJson().toString(), json.toString());
      expect(restored.contractTalks.toJson(), talks.toJson());
    });

    test('main（4a6c259）のセーブをそのまま読めて、延長しないを選び、月を進められる', () {
      const codec = PublicDemoSaveCodec();
      for (final name in [
        'save_main_4a6c259_2y_month10.json',
        'save_main_4a6c259_2y_month18.json',
      ]) {
        final raw = File(
          'test/game/public_demo/fixtures/$name',
        ).readAsStringSync();
        expect(raw.contains('contractTalks'), isFalse, reason: name);
        final loaded = codec.decode(raw);
        expect(loaded, isNotNull, reason: name);
        expect(codec.encode(loaded!), raw, reason: name);
        expect(loaded.contractTalks.isEmpty, isTrue, reason: name);
        var game = loaded;
        for (final a in loaded.contractsEndingThisMonth) {
          if (game.nonRenewalBlockReason(a.engineerId) == null) {
            game = game.setNonRenewal(a.engineerId, on: true);
            expect(game.isNonRenewal(a.engineerId), isTrue, reason: name);
          }
        }
        final next = game.closeMonthAsPlayed();
        expect(next.state.month, loaded.state.month + 1, reason: name);
        for (final a in loaded.contractsEndingThisMonth) {
          expect(next.workingContractOf(a.engineerId), isNull, reason: name);
        }
        final again = codec.decode(codec.encode(next));
        expect(codec.encode(again!), codec.encode(next), reason: name);
      }
    });

    test('壊れた相談の帳簿は読み込みで弾く', () {
      expect(
        () => PublicDemoContractTalks.fromJson({'consultations': 'x'}),
        throwsFormatException,
      );
    });
  });
}
