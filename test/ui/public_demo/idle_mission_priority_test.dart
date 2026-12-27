// テストプレイ夜の回（2026-12-27）: 待機者がいる月に、古い応募者の面接が
// 先に出て、提案の案内がなかった。待機者がいる月は、提案（進行中の面談・
// 参画を含む）か、提案できない理由を、今月のミッションの最優先にする.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;
}

const _proposalKinds = {
  PublicDemoDecisionKind.startWork,
  PublicDemoDecisionKind.joinOffer,
  PublicDemoDecisionKind.rateOffer,
  PublicDemoDecisionKind.attendInterview,
  PublicDemoDecisionKind.placeIdle,
  PublicDemoDecisionKind.idleBlocked,
};

List<PublicDemoPendingDecision> _listed(PublicDemoAggregate a) => [
  for (final d in PublicDemoDecisions.of(a))
    if (d.listed) d,
];

/// 多数の局面（方針・シードごとの毎月はじめ）.
List<PublicDemoAggregate> _monthStarts() {
  final found = <PublicDemoAggregate>[];
  for (var seed = 1; seed <= 20; seed++) {
    for (final policy in [
      ...PublicDemoStrategyPolicy.redesign,
      PublicDemoStrategyPolicy.conservative,
      PublicDemoStrategyPolicy.growth,
    ]) {
      PublicDemoStrategyBot.run(seed, policy, onMonthStart: found.add);
    }
  }
  return found;
}

void main() {
  final states = _monthStarts();

  test('待機者がいる月は、提案か提案できない理由がミッション', () {
    var waitingMonths = 0;
    var blockedMonths = 0;
    for (final a in states) {
      if (a.state.isCloseBlocked) continue;
      final waiting = [
        ...PublicDemoSalesDecisions.idleEngineers(a),
        ...PublicDemoSalesDecisions.untrainedIdleEngineers(a),
      ];
      if (waiting.isEmpty) continue;
      waitingMonths++;
      final mission = PublicDemoMonthMission.of(a, _listed(a));
      expect(mission.waiting, isTrue, reason: '${a.state.month}月');
      expect(_proposalKinds, contains(mission.decision?.kind));
      if (mission.blocked) {
        blockedMonths++;
        expect(mission.decision!.detail, startsWith('理由：'));
        expect(mission.decision!.listed, isFalse);
      }
    }
    expect(waitingMonths, greaterThan(0));
    expect(blockedMonths, greaterThan(0));
  });

  // 応募者の面接が残っていて、待機者を提案できない局面.
  final blockedWithInterview = states.where((a) {
    if (a.state.isCloseBlocked) return false;
    final listed = _listed(a);
    return listed.any(
          (d) => d.kind == PublicDemoDecisionKind.candidateInterview,
        ) &&
        PublicDemoMonthMission.of(a, listed).blocked;
  }).firstOrNull;

  testWidgets('360×800: 面接より先に、提案できない理由が出る', (tester) async {
    expect(blockedWithInterview, isNotNull);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final a = blockedWithInterview!;
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(saveService: _MemorySaveService(a)),
      ),
    );
    await tester.pumpAndSettle();
    final mission = PublicDemoMonthMission.of(a, _listed(a));
    expect(find.text(mission.decision!.title), findsOneWidget);
    expect(find.text(mission.decision!.detail), findsOneWidget);
    // 面接などほかの判断は、下の行から開ける.
    expect(
      find.byKey(const Key('public-demo-more-decisions')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
