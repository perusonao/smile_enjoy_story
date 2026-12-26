// 確認テストプレイ（2026-12-26）の高優先度2件.
// - ひよりの進路を決めた月は「来月から〇〇・月給〇万円」を社員カードに出し、
//   賞与の査定には対象外の理由を出す
// - ガイドは実態に合わせる（開拓を「しない」と決めた・必須の判断が残る・
//   出せる案件がない・参画が決まった）
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_first_ask.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiyori.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_bonus_assessment_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_display_data.dart';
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

PublicDemoAggregate _atMonthStart(int month) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    3,
    PublicDemoStrategyPolicy.standard,
    onMonthStart: (a) {
      if (a.state.month == month) found ??= a;
    },
  );
  return found!;
}

const _returnDay = PublicDemoPendingDecision(
  id: 'return-day-monthly',
  kind: PublicDemoDecisionKind.returnDay,
  title: '今月の帰社日を決める',
  detail: '',
  costLabel: 'なし',
  importance: 3,
);

void main() {
  test('進路を決めた月だけ、来月からの肩書きと月給を予告する', () {
    final august = _atMonthStart(8);
    expect(august.hiyoriNextMonthNotice, isNull);
    final chosen = august.chooseHiyoriPath(PublicDemoHiyoriPath.manager);
    expect(chosen.hiyoriNextMonthNotice, '来月からマネージャー補佐・月給23万円');
    expect(chosen.hiyoriTitle, '総務・案内役');
  });

  testWidgets('360×800: 社員タブのひよりの行に予告が出る', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final chosen = _atMonthStart(
      8,
    ).chooseHiyoriPath(PublicDemoHiyoriPath.manager);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(
          saveService: _MemorySaveService(chosen),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    expect(find.text('来月からマネージャー補佐・月給23万円'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('360×800: 賞与の査定に、ひよりが対象外の理由が出る', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final december = _atMonthStart(12);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: Scaffold(
          body: PublicDemoBonusAssessmentSheet(game: december),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-bonus-hiyori-excluded')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  test('開拓を「しない」と決めたあとは、開拓の案内は済みになる', () {
    final april = PublicDemoAggregate.initial(runSeed: 4);
    expect(PublicDemoGuideProgress.of(april).isDone(5), isFalse);
    final declined = april.answerFirstAsk(PublicDemoFirstAsk.clients);
    expect(PublicDemoGuideProgress.of(declined).isDone(5), isTrue);
  });

  test('帰社日が未決定の月は、月送りを案内しない', () {
    final aggregate = _atMonthStart(8);
    final free = PublicDemoMonthMission.of(aggregate, const []);
    expect(free.buttonReady, isTrue);
    final mission = PublicDemoMonthMission.of(aggregate, const [_returnDay]);
    expect(mission.buttonReady, isFalse);
    expect(mission.decision?.id, _returnDay.id);
    final hint = PublicDemoGuide.hintFor(
      aggregate,
      listed: const [_returnDay],
      mission: mission,
    );
    expect(hint, isNotNull);
    expect(hint!.target, isNot(PublicDemoGuideTarget.month));
    expect(hint.text, isNot(contains('今月の案内は済みました')));
  });

  test('待機の人に出せる案件がない月の報告は、案件参画を勧めない', () {
    PublicDemoMonthlyReportDisplayData data(int proposable) =>
        PublicDemoMonthlyReportDisplayData(
          closedMonth: 8,
          openingCash: 900000,
          closingCash: 1000000,
          cashDelta: 100000,
          revenue: 0,
          cashReceived: 0,
          receivables: 0,
          totalExpenses: 0,
          salaryPaid: 0,
          fixedCostsPaid: 0,
          bonusPaid: 0,
          trainingCost: 0,
          recruitmentCost: 0,
          netIncome: 0,
          assignedCount: 1,
          waitingCount: 1,
          proposableWaitingCount: proposable,
          nextMonthJoinNames: const [],
          isFiscalYearCompleted: false,
          isFinanciallyTerminal: false,
          nextActionHeadline: null,
        );
    expect(
      publicDemoMonthlyReportHiyoriComment(data(0)),
      isNot(contains('案件参画を進めましょう')),
    );
    expect(
      publicDemoMonthlyReportHiyoriComment(data(1)),
      contains('案件参画を進めましょう'),
    );
  });

  testWidgets('360×800: ガイドを出した8月のHOMEがはみ出さない', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(
          saveService: _MemorySaveService(_atMonthStart(8)),
          guideStore: PublicDemoGuideStore(enabledByDefault: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
