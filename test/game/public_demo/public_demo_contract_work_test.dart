// 受託案件（Owner決定 2026-12-21）: 解放・オファー・担当・遅れの判断・納品／失敗・セーブ.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_work.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _codec = PublicDemoSaveCodec();

/// ボットが遊んだ盤面のうち、[test] を満たす最初の月のはじめ.
PublicDemoAggregate _scene(
  bool Function(PublicDemoAggregate a) test, {
  PublicDemoPlayMode? playMode,
}) {
  final mode = playMode ?? PublicDemoPlayMode.fixedYears(2);
  for (var seed = 0; seed < 120; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      playMode: mode,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

PublicDemoAggregate _withOffer() => _scene((a) {
  final offer = a.contractOffer;
  if (offer == null || a.contractEligibleEngineers.length < offer.headcount) {
    return false;
  }
  // 納期と入金の月まで、締めの見通しが出せる盤面（判断待ちで締められない
  // 月に当たらないもの）.
  var game = a.acceptContractWork([
    for (final e in a.contractEligibleByCapability.take(offer.headcount)) e.id,
  ]);
  while (game.contractWork.active != null && game.moneyOutlook != null) {
    game = game.closeMonthAsPlayed();
  }
  return game.contractWork.active == null && game.moneyOutlook != null;
});

PublicDemoAggregate _accepted() {
  final game = _withOffer();
  final offer = game.contractOffer!;
  return game.acceptContractWork([
    for (final e in game.contractEligibleByCapability.take(offer.headcount))
      e.id,
  ]);
}

/// 進行中の受託案件だけを外した同じ盤面.
PublicDemoAggregate _withoutContractWork(PublicDemoAggregate game) {
  final json = jsonDecode(_codec.encode(game)) as Map<String, dynamic>;
  var removed = 0;
  void strip(Object? node) {
    if (node is Map<String, dynamic>) {
      final work = node['contractWork'];
      if (work is Map && work.remove('active') != null) removed++;
      node.values.forEach(strip);
    } else if (node is List) {
      node.forEach(strip);
    }
  }

  strip(json);
  expect(removed, 1);
  // 受託の記録だけが欠けた盤面はセーブの整合性検査に通らないので、本体の
  // 読み込みを直接使う.
  return PublicDemoAggregate.fromJson(
    (json['aggregate'] as Map).cast<String, dynamic>(),
  );
}

PublicDemoAggregate _reload(PublicDemoAggregate game) =>
    _codec.decode(_codec.encode(game))!;

void main() {
  group('ルール', () {
    test('解放: エンジニア5名以上、または信頼の取引先', () {
      const book = PublicDemoClientBook();
      expect(
        PublicDemoContractRules.unlocked(engineerCount: 4, book: book),
        isFalse,
      );
      expect(
        PublicDemoContractRules.unlocked(engineerCount: 5, book: book),
        isTrue,
      );
      final trusted = book.withRenewal(PublicDemoClientBook.firstClientId);
      expect(
        PublicDemoContractRules.unlocked(engineerCount: 2, book: trusted),
        isTrue,
      );
    });

    test('オファーは種・月・関係だけで決まり、納期の翌月の入金がプレイの中に収まる', () {
      final trusted = const PublicDemoClientBook().withRenewal(
        PublicDemoClientBook.firstClientId,
      );
      var found = 0;
      for (var seed = 0; seed < 200; seed++) {
        for (var month = 4; month <= 15; month++) {
          PublicDemoContractOffer? offer() => PublicDemoContractRules.offerFor(
            runSeed: seed,
            month: month,
            runEndMonth: 15,
            engineerCount: 5,
            book: trusted,
            work: PublicDemoContractWork.empty,
          );
          expect(offer()?.id, offer()?.id);
          final o = offer();
          if (o == null) continue;
          found++;
          expect(month, greaterThanOrEqualTo(6));
          expect(o.payoutMonth, lessThanOrEqualTo(15));
          expect(o.fee % 100000, 0);
          expect(o.headcount, inInclusiveRange(1, 4));
          expect(o.penalty, greaterThan(0));
        }
      }
      expect(found, greaterThan(100));
    });

    test('解放されていなければ届かない・進行中は届かない・答えた月は届かない', () {
      const book = PublicDemoClientBook();
      for (var seed = 0; seed < 50; seed++) {
        for (var month = 6; month <= 12; month++) {
          expect(
            PublicDemoContractRules.offerFor(
              runSeed: seed,
              month: month,
              runEndMonth: 15,
              engineerCount: 3,
              book: book,
              work: PublicDemoContractWork.empty,
            ),
            isNull,
          );
          expect(
            PublicDemoContractRules.offerFor(
              runSeed: seed,
              month: month,
              runEndMonth: 15,
              engineerCount: 6,
              book: book,
              work: PublicDemoContractWork(declinedMonths: [month]),
            ),
            isNull,
          );
        }
      }
    });

    test('納期交渉の通りやすさは信頼度が高いほど高い', () {
      expect(
        PublicDemoContractRules.extensionChancePercent(70),
        greaterThan(PublicDemoContractRules.extensionChancePercent(20)),
      );
    });
  });

  group('受ける・断る', () {
    test('断ると、その月は届かず、お金も人も動かない', () {
      final game = _withOffer();
      final declined = game.declineContractWork();
      expect(declined.contractOffer, isNull);
      expect(declined.contractWork.active, isNull);
      expect(declined.state.cash, game.state.cash);
    });

    test('受けると担当はSESに出せなくなり、人数が違うと受けられない', () {
      final game = _withOffer();
      final offer = game.contractOffer!;
      expect(
        identical(game.acceptContractWork(const ['nobody']), game),
        isTrue,
      );
      final accepted = _accepted();
      final project = accepted.contractWork.active!;
      expect(project.memberIds.length, offer.headcount);
      for (final id in project.memberIds) {
        expect(
          accepted.availableEngineersForMatching.any((e) => e.id == id),
          isFalse,
        );
        expect(
          accepted.contractEligibleEngineers.any((e) => e.id == id),
          isFalse,
        );
      }
      // 続けては受けられない.
      expect(accepted.contractOffer, isNull);
    });
  });

  group('進み・納品・失敗', () {
    test('月末ごとに進み、納期の月に納品か失敗になり、翌月の締めで精算される', () {
      var game = _accepted();
      final project = game.contractWork.active!;
      var beforeResolve = game;
      while (game.contractWork.active != null) {
        expect(game.state.financialStatus.isTerminal, isFalse);
        beforeResolve = game;
        game = game.closeMonthAsPlayed();
      }
      // 同じ月には通常の参画の更新でも同じ取引先の信頼が動く。受託だけの差は、
      // 受託をなくした同じ盤面の締めと比べて確かめる.
      final trustWithout = _withoutContractWork(
        beforeResolve,
      ).closeMonthAsPlayed().clientBook.pointsOf(project.clientId);
      final done = game.contractWork.history.single;
      expect(done.isResolved, isTrue);
      expect(done.resolvedMonth, project.deadlineMonth);
      final settle = game.contractWork.cashIn(done.payoutMonth);
      if (done.outcome == PublicDemoContractOutcome.delivered) {
        expect(settle, -done.fee);
        expect(
          game.clientBook.pointsOf(done.clientId),
          greaterThanOrEqualTo(trustWithout),
        );
      } else {
        expect(settle, done.penalty);
        expect(
          game.clientBook.pointsOf(done.clientId),
          lessThanOrEqualTo(trustWithout),
        );
      }
      // 入金の月の締めで、現金が台帳どおりに動く.
      final before = game.state.cash;
      final money = game.moneyOutlook!.month.otherItems
          .where((i) => i.kind == PublicDemoMoneyItemKind.contractWork)
          .toList();
      if (game.state.month == done.payoutMonth) {
        expect(money.single.amount, settle);
        final closed = game.closeMonthAsPlayed();
        expect(
          closed.latestMoneyResult!.actual.otherItems
              .where((i) => i.kind == PublicDemoMoneyItemKind.contractWork)
              .single
              .amount,
          settle,
        );
        expect(closed.state.cash, isNot(before));
      }
    });

    test('同じ担当・同じ種なら結果は毎回同じ（決定論）', () {
      PublicDemoContractWorkProject run() {
        var game = _accepted();
        while (game.contractWork.active != null) {
          game = game.closeMonthAsPlayed();
        }
        return game.contractWork.history.single;
      }

      expect(run().toJson(), run().toJson());
    });
  });

  group('遅れの判断', () {
    PublicDemoAggregate dueScene() {
      var game = _accepted();
      while (game.contractWork.active != null) {
        if (game.contractDelayDue != null) return game;
        game = game.closeMonthAsPlayed();
      }
      throw StateError('never late');
    }

    PublicDemoAggregate? tryDue() {
      for (var seed = 0; seed < 120; seed++) {
        PublicDemoAggregate? found;
        PublicDemoStrategyBot.contractStyle = PublicDemoContractStyle.always;
        PublicDemoStrategyBot.contractDelayStyle =
            PublicDemoContractDelayStyle.hold;
        try {
          PublicDemoStrategyBot.run(
            seed,
            PublicDemoStrategyPolicy.growthWithLoan,
            playMode: PublicDemoPlayMode.fixedYears(2),
            onMonthStart: (a) {
              if (found == null && a.contractDelayDue != null) found = a;
            },
          );
        } finally {
          PublicDemoStrategyBot.contractStyle = PublicDemoContractStyle.none;
          PublicDemoStrategyBot.contractDelayStyle =
              PublicDemoContractDelayStyle.smart;
        }
        if (found != null) return found;
      }
      return null;
    }

    test('間に合わない見込みのときだけ出て、月に1回しか答えられない', () {
      final game = tryDue() ?? dueScene();
      final project = game.contractDelayDue!;
      expect(game.contractProjectedPercent(project), lessThan(100));
      final held = game.answerContractDelay(PublicDemoContractDelayAction.hold);
      expect(held.contractDelayDue, isNull);
      expect(
        identical(
          held.answerContractDelay(PublicDemoContractDelayAction.overtime),
          held,
        ),
        isTrue,
      );
    });

    test('残業は残業代と満足度の低下、進みの増加。増員は担当が増え、交渉は1回だけ', () {
      final game = tryDue() ?? dueScene();
      final project = game.contractDelayDue!;
      // 残業.
      final overtime = game.answerContractDelay(
        PublicDemoContractDelayAction.overtime,
      );
      expect(
        overtime.contractWork.cashIn(game.state.month),
        game.contractOvertimePay(project),
      );
      expect(
        overtime.contractWork.active!.isOvertimeIn(game.state.month),
        isTrue,
      );
      final id = project.memberIds.first;
      expect(
        overtime.management.satisfactionDeltas[id],
        lessThan(game.management.satisfactionDeltas[id] ?? 0),
      );
      // 増員.
      if (game.contractDelayBlocker(PublicDemoContractDelayAction.addMember) ==
          null) {
        final added = game.answerContractDelay(
          PublicDemoContractDelayAction.addMember,
        );
        expect(
          added.contractWork.active!.memberIds.length,
          project.memberIds.length + 1,
        );
      }
      // 交渉.
      if (game.contractDelayBlocker(PublicDemoContractDelayAction.negotiate) ==
          null) {
        final negotiated = game.answerContractDelay(
          PublicDemoContractDelayAction.negotiate,
        );
        final after = negotiated.contractWork.active!;
        expect(after.extensionUsed, isTrue);
        if (after.extended) {
          expect(after.deadlineMonth, project.deadlineMonth + 1);
          expect(after.fee, lessThan(project.fee));
        } else {
          expect(after.deadlineMonth, project.deadlineMonth);
        }
      }
    });
  });

  group('セーブ', () {
    test('受託がない盤面は contractWork を書かず、再保存でバイト一致する', () {
      final game = PublicDemoAggregate.initial(runSeed: 5);
      final encoded = _codec.encode(game);
      expect(encoded.contains('contractWork'), isFalse);
      expect(_codec.encode(_reload(game)), encoded);
    });

    test('進行中・終了後の受託がセーブ往復で変わらない', () {
      var game = _accepted();
      expect(_codec.encode(_reload(game)), _codec.encode(game));
      expect(
        _reload(game).contractWork.active!.toJson(),
        game.contractWork.active!.toJson(),
      );
      while (game.contractWork.active != null) {
        game = game.closeMonthAsPlayed();
      }
      final reloaded = _reload(game);
      expect(_codec.encode(reloaded), _codec.encode(game));
      expect(reloaded.contractWork.history.length, 1);
    });

    test('壊れた受託のセーブは読み込みで弾かれる', () {
      final game = _accepted();
      final json = (jsonDecode(_codec.encode(game)) as Map)
          .cast<String, dynamic>();
      final state = ((json['aggregate'] as Map)['state'] as Map)
          .cast<String, dynamic>();
      final management = (state['management'] as Map).cast<String, dynamic>();
      final bad = {...(management['contractWork'] as Map)};
      bad['active'] = {...(bad['active'] as Map), 'headcount': -1};
      management['contractWork'] = bad;
      state['management'] = management;
      (json['aggregate'] as Map)['state'] = state;
      expect(_codec.decode(jsonEncode(json)), isNull);
    });
  });

  test('入口は解放の条件に届く前から出る（2026-12-22）', () {
    final a = PublicDemoAggregate.initial();
    expect(a.contractWorkUnlocked, isFalse);
    expect(a.contractWorkEntryVisible, isTrue);
  });
}
