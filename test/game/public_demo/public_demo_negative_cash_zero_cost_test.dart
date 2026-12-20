import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_journey.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_life_events.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_troubles.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 現金がマイナスのとき、費用0円の選択肢（「何もしない」など）まで
/// 「現金が足りません」で押せず、画面から出られなくなる詰みの再現テスト.
/// 費用0円は現金マイナスでも選べ、費用がかかる選択肢だけ現金不足で止まる.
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

  PublicDemoAggregate editManagement(
    PublicDemoAggregate a,
    void Function(Map<String, dynamic> management) change, {
    int? cash,
  }) {
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    change(management);
    state['management'] = management;
    if (cash != null) state['cash'] = cash;
    return PublicDemoAggregate.fromJson({...json, 'state': state});
  }

  bool quiet(PublicDemoAggregate a) =>
      a.state.month + 2 < a.state.runEndMonth &&
      a.state.month % 12 != 3 &&
      a.state.salesRemaining > 1 &&
      a.state.cash > 2000000 &&
      a.workflow.engineers.any((e) => !PublicDemoSatisfaction.isFounder(e.id));

  test('共通判定: 0円は現金マイナスでも払え、費用ありは現金不足で止まる', () {
    expect(publicDemoCanAfford(-500000, 0), isTrue);
    expect(publicDemoCanAfford(0, 0), isTrue);
    expect(publicDemoCanAfford(-1, 1), isFalse);
    expect(publicDemoCanAfford(-500000, 30000), isFalse);
    expect(publicDemoCanAfford(30000, 30000), isTrue);
  });

  test('無料求人は現金マイナスでも出せるが、有料求人は止まる', () {
    final negative = PublicDemoState.aprilStart().copyWith(cash: -500000);
    const calc = PublicDemoRecruitmentCalculation();
    final free = calc.execute(
      state: negative,
      medium: PublicDemoRecruitmentMedium.free,
    );
    expect(
      free.status,
      isNot(PublicDemoRecruitmentTransactionStatus.insufficientCash),
    );
    final paid = calc.execute(
      state: negative,
      medium: PublicDemoRecruitmentMedium.engineer,
    );
    expect(
      paid.status,
      PublicDemoRecruitmentTransactionStatus.insufficientCash,
    );
  });

  test('トラブル: 現金マイナスでも費用0円の「何もしない」は選べ、費用のある対応だけ止まる', () {
    final a = board((a) => quiet(a) && a.troubles.isEmpty);
    final id = a.workflow.engineers
        .firstWhere((e) => !PublicDemoSatisfaction.isFounder(e.id))
        .id;
    final t = PublicDemoTrouble(
      engineerId: id,
      kind: PublicDemoTroubleKind.dataLeak,
      month: a.state.month,
    );
    final broke = editManagement(
      a,
      (m) => m['troubles'] = PublicDemoTroubles(items: [t]).toJson(),
      cash: -300000,
    );
    expect(broke.state.cash, lessThan(0));
    expect(broke.troubleBlockReason(id, 'leave'), isNull);
    expect(broke.troubleBlockReason(id, 'compensate'), startsWith('現金が足りません'));
    expect(broke.troubleBlockReason(id, 'apologize'), startsWith('現金が足りません'));
    final done = broke.respondToTrouble(id, 'leave');
    expect(done.troubleOf(id)!.responseId, 'leave');
  });

  test('私生活エピソード: 現金マイナスでも「何もしない」は選べ、お金がかかる対応は止まる', () {
    final a = board((a) => quiet(a) && a.life.isEmpty);
    final id = a.workflow.engineers
        .firstWhere((e) => !PublicDemoSatisfaction.isFounder(e.id))
        .id;
    final kind = PublicDemoLifeKind.values.firstWhere((k) => !k.good);
    final life = PublicDemoLife(
      items: [
        PublicDemoLifeEpisode(engineerId: id, kind: kind, month: a.state.month),
      ],
    );
    final broke = editManagement(
      a,
      (m) => m['journey'] = PublicDemoJourney(life: life).toJson(),
      cash: -300000,
    );
    expect(broke.lifeBlockReason(id, PublicDemoLifeKind.noneId), isNull);
    expect(
      broke.lifeBlockReason(id, PublicDemoLifeKind.giftId),
      startsWith('現金が足りません'),
    );
    final done = broke.respondToLife(id, PublicDemoLifeKind.noneId);
    expect(identical(done, broke), isFalse);
  });
}
