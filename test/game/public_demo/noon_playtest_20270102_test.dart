// 昼テストプレイ 2027-01-02 の再発防止テスト:
// 退職予兆の条件・売上の差の理由・取引先枠の占有者.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_talks.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_welfare.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _codec = PublicDemoSaveCodec();

/// セーブの JSON の state を書き換えて読み直す.
PublicDemoAggregate _patchState(
  PublicDemoAggregate game,
  void Function(Map<String, dynamic> state) patch,
) {
  final json = (jsonDecode(_codec.encode(game)) as Map).cast<String, dynamic>();
  patch(((json['aggregate'] as Map)['state'] as Map).cast<String, dynamic>());
  return _codec.decode(jsonEncode(json))!;
}

Map<String, dynamic> _management(Map<String, dynamic> state) =>
    (state['management'] ??= <String, dynamic>{}) as Map<String, dynamic>;

PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  for (var seed = 0; seed < 200; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan.withForeign(
        PublicDemoForeignStyle.only,
      ),
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

String? _foreignId(PublicDemoAggregate a) => a.workflow.engineers
    .where((e) => a.isForeignEngineer(e.id))
    .map((e) => e.id)
    .firstOrNull;

/// [id] の満足度を [value] にする.
PublicDemoAggregate _withSatisfaction(
  PublicDemoAggregate a,
  String id,
  int value,
) => _patchState(a, (state) {
  final deltas = (_management(state)['satisfactionDeltas'] ??=
          <String, dynamic>{})
      as Map;
  deltas[id] = ((deltas[id] as int?) ?? 0) +
      value -
      a.satisfactionByEngineerId[id]!;
});

void main() {
  group('退職の予兆の条件', () {
    late PublicDemoAggregate scene;
    late String id;
    setUpAll(() {
      scene = _scene(
        (a) =>
            a.state.month >= 7 &&
            a.state.month <= 9 &&
            _foreignId(a) != null &&
            a.management.warningMonths.isEmpty,
      );
      id = _foreignId(scene)!;
    });

    PublicDemoAggregate warned({required bool homeReturn, required int sat}) {
      final month = scene.state.month;
      final patched = _patchState(scene, (state) {
        _management(state)['warningMonths'] = {id: month - 2};
        for (final r in (state['engineerRuntimes'] as List).cast<Map>()) {
          if (r['engineerId'] != id) continue;
          final language = r['language'] as Map;
          if (homeReturn) {
            language['homeReturnSignalMonth'] = month - 2;
          } else {
            language.remove('homeReturnSignalMonth');
          }
          language['visaExpiryMonth'] = month + 30;
        }
      });
      return _withSatisfaction(patched, id, sat);
    }

    test('帰国の予兆は55以上（1on1なら45以上）と案内し、判定もその条件', () {
      final game = warned(homeReturn: true, sat: 40);
      final terms = game.departureTermsOf(id)!;
      expect(terms.homeReturn, isTrue);
      expect(terms.sentence, contains('55以上'));
      expect(terms.sentence, contains('45以上'));
      expect(terms.sentence, contains('帰国'));
      expect(terms.sentence, isNot(contains('35')));
      // 40 は退職の線(35)より上でも、帰国は止まらない.
      expect(game.leavesAtThisClose(id), isTrue);
      expect(game.returnDayLeavers, contains(id));
    });

    test('それ以外の予兆は35以上', () {
      final game = warned(homeReturn: false, sat: 40);
      final terms = game.departureTermsOf(id)!;
      expect(terms.homeReturn, isFalse);
      expect(terms.sentence, contains('35以上'));
      expect(game.leavesAtThisClose(id), isFalse);
    });

    test('過ぎた月を期限に出さない', () {
      final month = scene.state.month;
      final game = _patchState(scene, (state) {
        _management(state)['warningMonths'] = {id: month - 5};
      });
      expect(game.departureTermsOf(id)!.deadlineMonth, month);
    });

    test('予兆を出すと伝えた放置は、手厚い福利厚生でも予兆が出る', () {
      final month = scene.state.month;
      // 手厚い福利厚生の抽選では予兆が出ない月を使う.
      final target = scene.workflow.engineers.firstWhere(
        (e) =>
            !PublicDemoSatisfaction.isFounder(e.id) &&
            !PublicDemoWelfare.warningRaisedUnderGenerous(
              runSeed: scene.state.runSeed,
              month: month,
              engineerId: e.id,
            ),
        orElse: () => scene.workflow.engineers.first,
      );
      final consulted = _withSatisfaction(
        _patchState(scene, (state) {
          final management = _management(state);
          management['welfareChanges'] = {'4': 3};
          management['contractTalks'] = PublicDemoContractTalks(
            consultations: [
              PublicDemoConsultation(
                engineerId: target.id,
                kind: PublicDemoConsultationKind.quitCompany,
                reason: PublicDemoConsultationReason.values.first,
                month: month,
                response: PublicDemoConsultationResponse.keepGoing,
              ),
            ],
          ).toJson();
        }),
        target.id,
        27,
      );
      final closed = consulted.closeMonthAsPlayed();
      expect(
        closed.management.warningMonths.containsKey(target.id) ||
            closed.management.departures.any((d) => d.engineerId == target.id),
        isTrue,
      );
    });
  });

  test('売上の差の内訳は、先月との請求の差に一致する', () {
    var checked = 0;
    var withSettlement = 0;
    for (var seed = 0; seed < 8; seed++) {
      for (final policy in PublicDemoStrategyPolicy.redesign) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (a) {
            final closed = a.closeMonthAsPlayed();
            if (identical(closed, a)) return;
            final lines = a.salesDifferenceAfter(closed);
            int sum(Map<String, int> m) => m.values.fold(0, (x, y) => x + y);
            expect(
              lines.fold<int>(0, (x, l) => x + l.amount),
              sum(closed.management.receivableShares) -
                  sum(a.management.receivableShares),
              reason: 'seed $seed month ${a.state.month}',
            );
            checked++;
            if (lines.any(
              (l) => l.reason == PublicDemoSalesDifferenceReason.settlement,
            )) {
              withSettlement++;
            }
          },
        );
      }
    }
    expect(checked, greaterThan(100));
    expect(withSettlement, greaterThan(0));
  });

  test('取引先枠は、人数と一緒に誰が使っているかを出す', () {
    var checked = 0;
    for (var seed = 0; seed < 4; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign.first,
        onMonthStart: (a) {
          final slots = a.slotOverview;
          for (final client in slots.clients) {
            final names = a.clientSeatNames(client.clientId);
            for (final member in client.members) {
              expect(slots.breakdownLine, contains(member.name));
              expect(names, contains(member.name));
              checked++;
            }
          }
        },
      );
    }
    expect(checked, greaterThan(0));
  });
}
