// 夜テストプレイ 2026-12-31（1件目: 企業価値・増員まわり）:
// 1) 参画決定の人は待機に数えず、稼ぐ力に含める.
// 2) 増員の要請の単価は「入門単価」ではなく金額で出す.
// 3) 増員の人を、取引先枠の内訳と案件名に正しく出す.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_slots.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_dispatch_board.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_person_profile.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_value_breakdown.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _policies = [
  PublicDemoStrategyPolicy.standard,
  PublicDemoStrategyPolicy.growthWithLoan,
];

String _man(int yen) => '${(yen / 10000).round()}万円';

/// 増員の要請が開いていて、出すと通る最初の盤面（選ぶ前）.
PublicDemoAggregate _staffBoard() {
  for (final policy in _policies) {
    for (var seed = 0; seed < 400; seed++) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          final event = a.currentRandomEvent;
          // 締めを closeOrdinaryMonth で試せる月だけ（7月から）.
          if (found != null ||
              a.state.month < 7 ||
              event?.kind != PublicDemoRandomEventKind.staffRequest ||
              !a.randomEventIsOpen ||
              a.state.cash <= 0 ||
              a.state.isFinanciallyRestricted ||
              a.state.salesRemaining <= 0 ||
              a.staffRequestUnavailableReason(event!.targetId!) != null ||
              a.assignmentPlaceOf(event.clientEngineerId) == null) {
            return;
          }
          final sent = a.chooseRandomEventOption('send');
          if (sent.staffRequestCommittedId == event.targetId) found = a;
        },
      );
      if (found != null) return found!;
    }
  }
  throw StateError('no staffRequest board');
}

/// 通しプレイの途中で、参画決定の人がいる盤面.
List<PublicDemoAggregate> _pendingBoards() {
  final boards = <PublicDemoAggregate>[];
  for (final policy in _policies) {
    for (var seed = 1; seed <= 12; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          if (PublicDemoEnterpriseValue.pendingJoinIdsOf(
            state: a.state,
            workflow: a.workflow,
          ).isNotEmpty) {
            boards.add(a);
          }
        },
      );
    }
  }
  return boards;
}

void main() {
  group('1. 企業価値: 参画決定の人', () {
    test('増員で出すと決めた人は待機から外れ、稼ぐ力に含まれる', () {
      final before = _staffBoard();
      final event = before.currentRandomEvent!;
      final id = event.targetId!;
      final after = before.chooseRandomEventOption('send');
      final old = before.enterpriseValue;
      final v = after.enterpriseValue;

      final labor = PublicDemoEnterpriseValue.roundToMan(
        PublicDemoFrameDisplay.laborCostOf(after, id),
      );
      final rate = PublicDemoRandomEvent.staffRequestRate(
        runSeed: after.state.runSeed,
        startMonth: after.state.month + 1,
        engineerId: id,
      );
      final line = PublicDemoEnterpriseValue.pendingJoinLinesOf(
        state: after.state,
        workflow: after.workflow,
      ).singleWhere((l) => l.rate == rate);

      expect(v.monthlyWaitingCost, old.monthlyWaitingCost - labor);
      expect(v.monthlyPendingGross, old.monthlyPendingGross + line.gross);
      // 今月の稼ぐ力（上部の帯）は、今月請求する人だけのまま.
      expect(v.monthlyEarningPower, old.monthlyEarningPower);
      expect(
        v.earningPower,
        (v.monthlyEarningPower + v.monthlyPendingGross) * 6,
      );
      final text = PublicDemoValueBreakdownText.line(v, _man);
      expect(text, contains('参画決定${_man(v.monthlyPendingGross)}'));
      expect(text, contains('稼ぐ力 ${_man(v.earningPower)}'));
    });

    test('通しプレイ: 参画決定の人は待機に入らず、内訳の足し引きが合う', () {
      final boards = _pendingBoards();
      expect(boards, isNotEmpty);
      for (final a in boards) {
        final v = a.enterpriseValue;
        final ids = PublicDemoEnterpriseValue.pendingJoinIdsOf(
          state: a.state,
          workflow: a.workflow,
        );
        final lines = PublicDemoEnterpriseValue.pendingJoinLinesOf(
          state: a.state,
          workflow: a.workflow,
        );
        expect(lines.length, ids.length);
        expect(
          v.monthlyPendingGross,
          lines.fold<int>(0, (sum, l) => sum + l.gross),
        );
        expect(
          v.earningPower,
          (v.monthlyEarningPower + v.monthlyPendingGross) * 6,
        );
        expect(
          v.value,
          v.netCash +
              v.earningPower -
              v.unprovenDiscount -
              v.retentionDiscount -
              v.partnerShortfall +
              v.inHouseValue -
              v.waitingCost -
              v.fixedCost -
              v.bonusReserve -
              v.departureLoss -
              v.creditPenalty,
        );
      }
    });
  });

  group('2. 増員の要請: 単価は金額', () {
    test('選択肢に締めで付く単価が出る（「入門単価」と書かない）', () {
      final game = _staffBoard();
      final event = game.currentRandomEvent!;
      final rate = PublicDemoRandomEvent.staffRequestRate(
        runSeed: game.state.runSeed,
        startMonth: event.month + 1,
        engineerId: event.targetId!,
      );
      final send = PublicDemoRandomEvent.optionsFor(
        event: event,
        state: game.state,
        workflow: game.workflow,
      ).singleWhere((o) => o.id == 'send');
      for (final text in [send.outcome, send.merit!]) {
        expect(text, contains('単価${_man(rate)}/月で参画'));
        expect(text, isNot(contains('入門単価')));
      }
    });
  });

  group('3. 増員の人の取引先枠と案件名', () {
    test('決めた直後: 声をかけてきた取引先の枠に入り、空き待ちに出ない', () {
      final before = _staffBoard();
      final event = before.currentRandomEvent!;
      final id = event.targetId!;
      final name = before.workflow.engineers
          .firstWhere((e) => e.id == id)
          .name;
      final after = before.chooseRandomEventOption('send');
      final site = after.workflow.assignments.firstWhere(
        (a) => a.engineerId == event.clientEngineerId,
      );
      final clientName = after.assignmentPlaceOf(event.clientEngineerId)!.client;

      expect(after.hasSecuredPlacement(id), isTrue);
      final overview = after.slotOverview;
      expect(overview.waitingNames, isNot(contains(name)));
      final slot = overview.clients.singleWhere((c) => c.name == clientName);
      expect(
        slot.members.where((m) => m.name == name).single.use,
        PublicDemoSlotUse.staffRequest,
      );
      expect(site.projectId, isNotNull);
    });

    test('締めたあと: 案件名は現場の案件名、枠と取引先名も出る', () {
      final before = _staffBoard();
      final event = before.currentRandomEvent!;
      final id = event.targetId!;
      final name = before.workflow.engineers
          .firstWhere((e) => e.id == id)
          .name;
      final place = before.assignmentPlaceOf(event.clientEngineerId)!;
      final after = before
          .chooseRandomEventOption('send')
          .closeOrdinaryMonth(monthlyExpenses: 1000000);

      final row = after.workflow.assignments.singleWhere(
        (a) => a.engineerId == id,
      );
      expect(row.projectId, isNull);
      expect(row.projectName, place.title);
      expect(after.assignmentPlaceOf(id), (
        client: place.client,
        title: place.title,
      ));
      final slot = after.slotOverview.clients.singleWhere(
        (c) => c.name == place.client,
      );
      expect(
        slot.members.where((m) => m.name == name).single.use,
        PublicDemoSlotUse.working,
      );
      final entry = PublicDemoDispatchBoard.of(
        after,
      ).entries.singleWhere((e) => e.engineerId == id);
      expect(entry.clientName, place.client);
      final career = PublicDemoCareerRow.of(after, id).first;
      expect(career.clientName, place.client);
      expect(career.title, place.title);
    });
  });
}
