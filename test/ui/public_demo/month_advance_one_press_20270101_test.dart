// Owner指示 2027-01-01: 任意の判断しか残っていなければ、月送りは1回の押下で
// 進む。「今月の必須」があるときは、今までどおり確かめる。
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_first_ask.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_summer_bonus_plan.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_agenda.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

import 'public_demo_forced_decision_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  /// 読み込みの完了（画面の記録を置いてから返す）.
  final Completer<void> ready = Completer<void>();

  @override
  Future<PublicDemoAggregate?> load() async {
    await ready.future;
    return withReturnDayAnswered(_aggregate);
  }

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

final _expense = PublicDemoSalary.baselineMonthlyExpenses;

/// Sells the first founding engineer through April's real sales pipeline —
/// the same chain `public_demo_01_home_recommended_action_test.dart`'s own
/// `playApril` drives via the UI, reproduced here at the domain level so
/// this suite can reach August directly.
PublicDemoAggregate _sellFirstEngineerAndCloseApril(PublicDemoAggregate game) =>
    _sellEngineer(game, 0).closeApril(monthlyExpenses: _expense);

PublicDemoAggregate _sellEngineer(
  PublicDemoAggregate game,
  int index, {
  String? projectId,
}) {
  final engineerId = game.workflow.engineers[index].id;
  game = game.startSkillSheetReview(engineerId);
  game = game.beginSelling(engineerId);
  if (projectId != null) {
    game = game.proposeMatch(engineerId: engineerId, projectId: projectId);
  }
  game = game.introduceProject(engineerId);
  game = game.recordEngineerInterviewResult(
    engineerId: engineerId,
    type: PublicDemoInterviewType.partner,
  );
  game = game.recordEngineerInterviewResult(
    engineerId: engineerId,
    type: PublicDemoInterviewType.client,
  );
  return game.recordOrder(engineerId);
}

/// Reaches August with the first engineer genuinely Recovery-eligible: sold
/// in April, but June's "次月発注" step is never decided, so no assignment
/// entry is ever marked `accepted`/`ordered`.
PublicDemoAggregate _reachAugustWithOutstandingRecovery() {
  var game = PublicDemoAggregate.initial();
  game = _sellFirstEngineerAndCloseApril(game);
  game = game.closeMay(week: 9, monthlyExpenses: _expense);
  game = game.closeJune(assignedInJuly: 0, monthlyExpenses: _expense);
  game = game.confirmSummerBonusDecision(PublicDemoSummerBonusPlan.none);
  return game.closeJuly(monthlyExpenses: _expense);
}

const _closeCtaKey = Key('public-demo-monthly-primary-cta');
const _dialogKey = Key('public-demo-month-guard-warning-dialog');

Future<void> _pump(
  WidgetTester tester, {
  required bool requiredSlotsAlreadyUsed,
}) async {
  final aggregate = _reachAugustWithOutstandingRecovery()
      .answerFirstAsk(PublicDemoFirstAsk.clients)
      .answerFirstAsk(PublicDemoFirstAsk.recruitment);
  SharedPreferences.setMockInitialValues({});
  final saves = _FixedSaveService(aggregate);
  await tester.pumpWidget(
    MaterialApp(
      home: PublicDemo01PlaceholderScreen(
        saveService: saves,
        guideStore: PublicDemoGuideStore.persistent(),
      ),
    ),
  );
  // 今月の必須の枠を、ほかの区分で使い切った月（残りは任意・繰越になる）。
  // 読み込み中の最初の描画が記録を上書きするので、そのあとで置く.
  if (requiredSlotsAlreadyUsed) {
    SharedPreferences.setMockInitialValues({
      PublicDemoAgendaStore.key: jsonEncode({
        'seed': aggregate.state.runSeed,
        'month': aggregate.state.month,
        'slots': [
          'topic:contract',
          'topic:hiring',
          'topic:staff',
          'topic:company',
        ],
        'seen': <String, int>{},
      }),
    });
  }
  saves.ready.complete();
  await tester.pumpAndSettle();
}

int _month(WidgetTester tester) =>
    ((tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
            as PublicDemoState)
        .month;

void main() {
  testWidgets('残りが任意・繰越だけなら、1回の押下で月が進む', (tester) async {
    await _pump(tester, requiredSlotsAlreadyUsed: true);
    expect(_month(tester), 8);
    await tester.tap(find.byKey(_closeCtaKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_dialogKey), findsNothing);
    expect(_month(tester), 9);
  });

  testWidgets('今月の必須が残っていれば、今までどおり確かめる', (tester) async {
    await _pump(tester, requiredSlotsAlreadyUsed: false);
    await tester.tap(find.byKey(_closeCtaKey));
    await tester.pumpAndSettle();
    expect(find.byKey(_dialogKey), findsOneWidget);
    expect(_month(tester), 8);
  });
}
