import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_talks.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 退職の記録（Owner決定 2026-12-21）: 退職した人の理由・在籍期間を残し、
/// 古いセーブ（理由も入社月も無い記録）も壊さず読める.
void main() {
  const codec = PublicDemoSaveCodec();

  group('記録の保存形式（古いセーブとの互換）', () {
    test('理由も入社月も無い古い記録は、そのまま読めて、同じ形で書き戻す', () {
      final legacy = {
        'engineerId': 'eng-02',
        'name': '鈴木 葵',
        'month': 12,
        'monthlySalary': 300000,
        'wasFounder': true,
      };
      final d = PublicDemoDeparture.fromJson(legacy);
      expect(d.reason, isNull);
      expect(d.joinedMonth, isNull);
      expect(d.toJson(), legacy, reason: '書き戻しても新しい項目を足さない');
    });

    test('創業メンバーの在籍期間は4月から数える。入社した人は入社月が無ければ不明', () {
      final founder = PublicDemoDeparture.fromJson({
        'engineerId': 'eng-02',
        'name': '鈴木 葵',
        'month': 12,
        'monthlySalary': 300000,
        'wasFounder': true,
      });
      // 4月〜12月 = 9か月（入社した月と辞めた月を含む）.
      expect(founder.tenureMonths, 9);
      final hire = PublicDemoDeparture.fromJson({
        'engineerId': 'app-9',
        'name': '田中 太郎',
        'month': 12,
        'monthlySalary': 320000,
        'wasFounder': false,
      });
      expect(hire.tenureMonths, isNull);
    });

    test('理由と入社月は書いて読める。知らない理由は「理由なし」として読む', () {
      const d = PublicDemoDeparture(
        engineerId: 'app-9',
        name: '田中 太郎',
        month: 18,
        monthlySalary: 320000,
        wasFounder: false,
        reason: PublicDemoDepartureReason.returnHome,
        joinedMonth: 7,
      );
      final back = PublicDemoDeparture.fromJson(d.toJson());
      expect(back.reason, PublicDemoDepartureReason.returnHome);
      expect(back.joinedMonth, 7);
      expect(back.tenureMonths, 12);
      final future = PublicDemoDeparture.fromJson({
        ...d.toJson(),
        'reason': 'somethingNewer',
      });
      expect(future.reason, isNull);
      expect(future.tenureMonths, 12);
    });

    test('壊れた入社月は読み込みを拒否する', () {
      expect(
        () => PublicDemoDeparture.fromJson({
          'engineerId': 'a',
          'name': 'b',
          'month': 5,
          'monthlySalary': 1,
          'wasFounder': false,
          'joinedMonth': 'x',
        }),
        throwsFormatException,
      );
    });

    test('退職の記録が無い（入社月も無い）管理の状態は、これまでと同じ形で書く', () {
      final json = PublicDemoAggregate.initial().toJson();
      expect(
        (json['state'] as Map).containsKey('management'),
        isFalse,
        reason: '初期状態は何も書かない',
      );
      final legacyManagement = const PublicDemoManagementState().toJson();
      expect(legacyManagement.containsKey('joinMonths'), isFalse);
      final back = PublicDemoManagementState.fromJson(legacyManagement);
      expect(back.joinMonths, isEmpty);
      expect(back.departures, isEmpty);
    });
  });

  group('退職理由の選び方', () {
    test('満足度を下げる力の大きいものを先に選ぶ', () {
      PublicDemoDepartureReason of(List<String> reasons) =>
          PublicDemoSatisfaction.departureReasonFrom(reasons);
      expect(
        of([
          PublicDemoSatisfaction.reasonWaiting,
          PublicDemoSatisfaction.reasonBelowMarket,
        ]),
        PublicDemoDepartureReason.waiting,
      );
      expect(
        of(['案件で力を発揮', PublicDemoSatisfaction.reasonBelowMarket]),
        PublicDemoDepartureReason.salary,
      );
      expect(
        of([PublicDemoSatisfaction.reasonRateUnderpaid]),
        PublicDemoDepartureReason.rate,
      );
      expect(
        of([PublicDemoSatisfaction.reasonUnderused]),
        PublicDemoDepartureReason.underused,
      );
      expect(of(['研修中']), PublicDemoDepartureReason.lowSatisfaction);
    });

    test('どの理由にも、1行で読める文がある', () {
      for (final reason in PublicDemoDepartureReason.values) {
        expect(reason.label, isNotEmpty);
        expect(reason.label.contains('\n'), isFalse);
      }
    });
  });

  group('実際の遊びの中で記録される', () {
    test('戦略ボットの退職は、すべて理由があり、在籍期間が正しく数えられる', () {
      var departures = 0;
      var hires = 0;
      final reasons = <PublicDemoDepartureReason>{};
      for (var seed = 0; seed < 40; seed++) {
        final result = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.poorDecisions,
          continueYears: 3,
        );
        for (final d in result.finalAggregate.management.departures) {
          departures++;
          expect(d.reason, isNotNull, reason: 'seed $seed ${d.name}');
          reasons.add(d.reason!);
          final months = d.tenureMonths;
          expect(months, isNotNull, reason: 'seed $seed ${d.name}');
          expect(months, greaterThanOrEqualTo(1));
          if (d.wasFounder) {
            expect(d.joinedMonth, isNull);
            expect(months, d.month - 4 + 1);
          } else {
            hires++;
            expect(d.joinedMonth, isNotNull, reason: 'seed $seed ${d.name}');
            expect(d.joinedMonth, lessThanOrEqualTo(d.month));
            expect(d.joinedMonth, greaterThanOrEqualTo(6));
          }
        }
      }
      expect(departures, greaterThan(0), reason: '40シードで1人も辞めない');
      expect(hires, greaterThan(0), reason: '入社した人の退職を確かめられない');
      // 退職の理由が1種類に固定されていない.
      expect(reasons.length, greaterThan(1));
    });

    test('記録つきの盤面はセーブして読み戻しても同じ（退職した人の一覧が残る）', () {
      PublicDemoAggregate? withDeparture;
      for (var seed = 0; seed < 40 && withDeparture == null; seed++) {
        final result = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.poorDecisions,
          continueYears: 2,
          onMonthStart: (a) {
            if (a.management.departures.any((d) => !d.wasFounder)) {
              withDeparture = a;
            }
          },
        );
        expect(result, isNotNull);
      }
      expect(withDeparture, isNotNull);
      final original = withDeparture!;
      final restored = codec.decode(codec.encode(original))!;
      expect(codec.toJson(restored), codec.toJson(original));
      final before = original.management.departures.last;
      final after = restored.management.departures.last;
      expect(after.reason, before.reason);
      expect(after.joinedMonth, before.joinedMonth);
      expect(restored.management.joinMonths, original.management.joinMonths);
    });

    test('古いセーブ（記録の項目が無い）に書き換えても、読めて退職の一覧に出る', () {
      PublicDemoAggregate? board;
      for (var seed = 0; seed < 40 && board == null; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.poorDecisions,
          continueYears: 2,
          onMonthStart: (a) {
            if (a.management.departures.isNotEmpty) board = a;
          },
        );
      }
      expect(board, isNotNull);
      final json = board!.toJson();
      final state = Map<String, dynamic>.from(json['state'] as Map);
      final management = Map<String, dynamic>.from(state['management'] as Map);
      management.remove('joinMonths');
      management['departures'] = [
        for (final d in management['departures'] as List)
          {
            for (final e in (d as Map).entries)
              if (e.key != 'reason' && e.key != 'joinedMonth') e.key: e.value,
          },
      ];
      state['management'] = management;
      final restored = PublicDemoAggregate.fromJson({...json, 'state': state});
      final departures = restored.management.departures;
      expect(departures, hasLength(board!.management.departures.length));
      expect(departures.every((d) => d.reason == null), isTrue);
      // 続きを遊べる（1か月進めても壊れない）.
      expect(() => restored.closeMonthAsPlayed(), returnsNormally);
    });

    test('相談で「退職を受け入れる」と、理由は本人の希望として残る', () {
      PublicDemoAggregate? found;
      String? id;
      for (var seed = 0; seed < 40 && found == null; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: (a) {
            if (found != null ||
                a.state.month + 2 >= a.state.runEndMonth ||
                a.state.month % 12 == 3 ||
                !a.contractTalks.isEmpty) {
              return;
            }
            for (final e in a.workflow.engineers) {
              final c = a.workingContractOf(e.id);
              if (c != null &&
                  c.contractEndMonth! >= a.state.month + 2 &&
                  c.contractEndMonth! < a.state.runEndMonth) {
                found = a;
                id = e.id;
                return;
              }
            }
          },
        );
      }
      expect(found, isNotNull);
      final json = found!.toJson();
      final state = Map<String, dynamic>.from(json['state'] as Map);
      final management = Map<String, dynamic>.from(
        (state['management'] as Map?) ?? const {},
      );
      management['contractTalks'] = PublicDemoContractTalks(
        consultations: [
          PublicDemoConsultation(
            engineerId: id!,
            kind: PublicDemoConsultationKind.quitCompany,
            reason: PublicDemoConsultationReason.lowPay,
            month: found!.state.month,
          ),
        ],
      ).toJson();
      state['management'] = management;
      final game = PublicDemoAggregate.fromJson({...json, 'state': state});
      final out = game
          .respondToConsultation(
            id!,
            PublicDemoConsultationResponse.acceptResignation,
          )
          .closeMonthAsPlayed();
      final d = out.management.departures.singleWhere(
        (d) => d.engineerId == id,
      );
      expect(d.reason, PublicDemoDepartureReason.consultation);
      expect(d.month, found!.state.month);
    });
  });
}
