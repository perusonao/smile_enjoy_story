// Owner指示 2027-01-01: 増員の候補から参画決定済みの人を除く.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// [ids] をチーム案件の開始待ちにした盤面（参画決定済み）.
PublicDemoAggregate _withPendingTeam(PublicDemoAggregate a, List<String> ids) {
  final json = a.toJson();
  final state = Map<String, dynamic>.from(json['state'] as Map);
  state['management'] = {
    ...Map<String, dynamic>.from((state['management'] as Map?) ?? const {}),
    'pendingTeamContract': {
      'kind': 'lead',
      'memberIds': ids,
      'wonMonth': a.state.month,
      'projectName': 'テスト案件',
    },
  };
  return PublicDemoAggregate.fromJson({...json, 'state': state});
}

/// 増員の要請が開いていて、出せる待機の人が2人以上いる盤面.
PublicDemoAggregate _board() {
  for (final policy in [
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
  ]) {
    for (var seed = 0; seed < 600; seed++) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          final event = a.currentRandomEvent;
          if (found != null ||
              event?.kind != PublicDemoRandomEventKind.staffRequest ||
              !a.randomEventIsOpen ||
              a.state.cash <= 0 ||
              a.state.isFinanciallyRestricted ||
              a.staffRequestUnavailableReason(event!.targetId!) != null) {
            return;
          }
          final others = a.workflow.engineers.where(
            (e) =>
                e.id != event.targetId &&
                a.staffRequestUnavailableReason(e.id) == null,
          );
          if (others.isNotEmpty) found = a;
        },
      );
      if (found != null) return found!;
    }
  }
  throw StateError('no staffRequest board with two candidates');
}

void main() {
  late PublicDemoAggregate board;
  setUpAll(() => board = _board());

  test('候補の参画が決まったら、別の待機の人に差し替える', () {
    final first = board.currentRandomEvent!.targetId!;
    final after = _withPendingTeam(board, [first]);
    final second = after.currentRandomEvent!.targetId!;
    expect(second, isNot(first));
    expect(after.staffRequestUnavailableReason(second), isNull);
    final send = after.randomEventOptions.singleWhere((o) => o.id == 'send');
    expect(send.disabledReason, isNull);

    final sent = after.chooseRandomEventOption('send');
    expect(sent.currentRandomEvent!.targetId, second);
    expect(sent.staffRequestCommittedId, second);
    // 保存して読み直しても、返事をした相手のまま.
    final restored = PublicDemoAggregate.fromJson(sent.toJson());
    expect(restored.staffRequestCommittedId, second);
  });

  test('参画決定していない候補は差し替えない', () {
    expect(
      PublicDemoAggregate.fromJson(board.toJson()).currentRandomEvent!.targetId,
      board.currentRandomEvent!.targetId,
    );
  });

  test('出せる人がいなければ、元の候補と選べない理由を出す', () {
    final first = board.currentRandomEvent!.targetId!;
    final all = [for (final e in board.workflow.engineers) e.id];
    final after = _withPendingTeam(board, all);
    expect(after.currentRandomEvent!.targetId, first);
    final send = after.randomEventOptions.singleWhere((o) => o.id == 'send');
    expect(send.disabledReason, isNotNull);
  });

  test('受託の増員の候補に、チーム案件の開始待ちの人を出さない', () {
    for (final policy in [
      PublicDemoStrategyPolicy.standard,
      PublicDemoStrategyPolicy.growthWithLoan,
    ]) {
      for (var seed = 0; seed < 200; seed++) {
        PublicDemoAggregate? found;
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (a) {
            if (found == null &&
                a.state.month >= 7 &&
                a.contractEligibleEngineers.isNotEmpty) {
              found = a;
            }
          },
        );
        if (found == null) continue;
        final id = found!.contractEligibleEngineers.first.id;
        final after = _withPendingTeam(found!, [id]);
        expect(
          after.contractEligibleEngineers.map((e) => e.id),
          isNot(contains(id)),
        );
        expect(
          after.contractEligibleByCapability.map((e) => e.id),
          isNot(contains(id)),
        );
        return;
      }
    }
    fail('no eligible board');
  });
}
