// 定期テストプレイ夜の回（2026-12-25）の高優先度の回帰テスト（盤面の計算）.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_monthly_report_snapshot.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_random_event_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_satisfaction_text.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 月初の盤面を、seed と方針を変えながら集める.
Iterable<PublicDemoAggregate> _monthStarts({int seeds = 40}) sync* {
  for (var seed = 0; seed < seeds; seed++) {
    final found = <PublicDemoAggregate>[];
    for (final policy in PublicDemoStrategyPolicy.redesign) {
      PublicDemoStrategyBot.run(seed, policy, onMonthStart: found.add);
    }
    yield* found;
  }
}

/// 残業の選択肢がある年度末駆け込みで、対象の満足度が [satisfaction] 点に
/// なるように寄せた盤面.
PublicDemoAggregate _rushWith(PublicDemoAggregate base, int satisfaction) {
  final id = base.currentRandomEvent!.clientEngineerId!;
  final now = base.satisfactionByEngineerId[id]!;
  final json = base.toJson();
  // 満足度の増減の台帳（セーブの中身）だけを書き換える.
  bool patch(Object? node) {
    if (node is! Map) return false;
    final deltas = node['satisfactionDeltas'];
    if (deltas is Map) {
      node['satisfactionDeltas'] = {
        ...deltas,
        id:
            base.management.satisfactionDeltaFor(id) + satisfaction - now,
      };
      return true;
    }
    return node.values.any(patch);
  }

  final copy = jsonDecode(jsonEncode(json)) as Map<String, dynamic>;
  if (!patch(copy)) throw StateError('satisfactionDeltas not found');
  return PublicDemoAggregate.fromJson(copy);
}

void main() {
  test('年度末の駆け込み（残業）: 予告・結果・決めたあとの満足度が、実際の増減と同じ', () {
    final base = _monthStarts().firstWhere(
      (a) =>
          a.currentRandomEvent?.kind == PublicDemoRandomEventKind.fiscalRush &&
          a.currentRandomEvent!.clientEngineerId != null &&
          a.randomEventIsOpen,
    );
    final id = base.currentRandomEvent!.clientEngineerId!;
    // 内部の値が上限100を超えている人（102）は、指定の−6でも画面では−4になる.
    for (final (satisfaction, expected) in [(60, -6), (102, -4)]) {
      final game = _rushWith(base, satisfaction);
      final decision = PublicDemoRandomEventDecisions.pending(game)!;
      final option = PublicDemoRandomEventDecisions.specFor(game, decision)
          .options
          .firstWhere((o) => o.id == 'overtime');
      final result = PublicDemoRandomEventDecisions.apply(game, 'overtime');
      final actual =
          result.aggregate.satisfactionByEngineerId[id]! -
          game.satisfactionByEngineerId[id]!;
      expect(actual, expected);
      final label = '満足度${publicDemoSignedPoints(actual)}';
      expect(option.demerit, contains(label));
      expect(result.outcome!.line, contains(label));
      expect(
        PublicDemoRandomEventDecisions.resolvedLineOf(result.aggregate),
        contains(label),
      );
    }
  });

  test('月次報告の「待機」に、参画が決まった人や受託の担当を数えない', () {
    var checked = 0;
    for (final game in _monthStarts(seeds: 15)) {
      final snapshot = PublicDemoMonthlyReportSnapshot.fromAggregate(
        game,
        closedMonth: game.state.month - 1,
      );
      if (!snapshot.isReady) continue;
      for (final engineer in snapshot.waitingEngineers) {
        checked++;
        expect(game.hasSecuredPlacement(engineer.id), isFalse);
        expect(
          game.management.contractWork.isStaffed(engineer.id, game.state.month),
          isFalse,
        );
      }
    }
    expect(checked, greaterThan(0));
  });
}
