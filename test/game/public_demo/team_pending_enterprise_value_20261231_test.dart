// Owner決定（2026-12-31）: 受注したチーム案件の開始待ちの人は、企業価値では
// 参画決定済みとして扱う（待機に数えず、稼ぐ力に含める）.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_team_project.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// チーム案件を受注した直後で、今月は請求のないメンバーがいる盤面と、その直前.
/// 締めを closeOrdinaryMonth で試せる月だけ.
(PublicDemoAggregate, PublicDemoAggregate) _teamBoard() {
  for (final policy in [
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
  ]) {
    for (var seed = 0; seed < 400; seed++) {
      (PublicDemoAggregate, PublicDemoAggregate)? found;
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          if (found != null ||
              a.state.month < 9 ||
              a.state.cash <= 0 ||
              a.state.isFinanciallyRestricted) {
            return;
          }
          final billing = a.workflow.assignedEngineerIds(month: a.state.month);
          for (final kind in PublicDemoTeamProjectKind.values) {
            final members = PublicDemoTeamProject.suggestedMembers(
              state: a.state,
              workflow: a.workflow,
              kind: kind,
            );
            if (members == null || members.every(billing.contains)) continue;
            final next = a.proposeTeamProject(kind, members);
            if (next.management.pendingTeamContract != null) {
              found = (a, next);
              return;
            }
          }
        },
      );
      if (found != null) return found!;
    }
  }
  throw StateError('no team board');
}

void main() {
  test('開始待ちの人は待機から外れ、締めで付く単価で稼ぐ力に入る', () {
    final (before, after) = _teamBoard();
    final pending = after.management.pendingTeamContract!;
    final billing = after.workflow.assignedEngineerIds(
      month: after.state.month,
    );
    final waiting = [
      for (final id in pending.memberIds)
        if (!billing.contains(id)) id,
    ];
    final ids = PublicDemoEnterpriseValue.pendingJoinIdsOf(
      state: after.state,
      workflow: after.workflow,
    );
    expect(ids, containsAll(waiting));
    // 今月請求している人は、今月の稼ぐ力の行だけに入る（二重に数えない）.
    expect(ids.intersection(billing), isEmpty);

    final lines = {
      for (final line in PublicDemoEnterpriseValue.pendingJoinLinesOf(
        state: after.state,
        workflow: after.workflow,
      ))
        line.name: line,
    };
    final closed = after.closeOrdinaryMonth(monthlyExpenses: 1000000);
    for (final id in waiting) {
      final name = after.workflow.engineers.firstWhere((e) => e.id == id).name;
      final row = closed.workflow.assignments.singleWhere(
        (a) => a.engineerId == id,
      );
      expect(lines[name]!.rate, row.monthlyRate);
    }

    final labor = waiting.fold<int>(
      0,
      (sum, id) =>
          sum +
          PublicDemoEnterpriseValue.roundToMan(
            PublicDemoFrameDisplay.laborCostOf(after, id),
          ),
    );
    final old = before.enterpriseValue;
    final v = after.enterpriseValue;
    expect(v.monthlyWaitingCost, old.monthlyWaitingCost - labor);
    expect(
      v.monthlyPendingGross,
      lines.values.fold<int>(0, (sum, l) => sum + l.gross),
    );
    expect(v.monthlyEarningPower, old.monthlyEarningPower);
    expect(v.earningPower, (v.monthlyEarningPower + v.monthlyPendingGross) * 6);
  });
}
