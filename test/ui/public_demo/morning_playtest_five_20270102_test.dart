// 朝テストプレイ（2027-01-02）の5件の回帰テスト.
//  高: 契約期間中の継続確認 / 中: ガイド重なり・赤字理由・人件費・月送り2回押し
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_talks.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_first_ask.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_agenda.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide_widgets.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_display_data.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_forced_decision_test_helpers.dart';

class _Service extends PublicDemoSaveService {
  _Service(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;

  @override
  Future<bool> clear() async => true;
}

const _cta = Key('public-demo-monthly-primary-cta');
final _expense = PublicDemoSalary.baselineMonthlyExpenses;

Future<_Service> _pump(
  WidgetTester tester,
  PublicDemoAggregate game, {
  Size size = const Size(360, 800),
  double textScale = 1.0,
  bool guide = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  final service = _Service(game);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: service,
        guideStore: PublicDemoGuideStore(enabledByDefault: guide),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

/// 4月に1人目を案件に決めて締めた盤面（5月）.
PublicDemoAggregate _orderedInApril() {
  var game = PublicDemoAggregate.initial();
  final id = game.workflow.engineers.first.id;
  game = game.startSkillSheetReview(id).beginSelling(id).introduceProject(id);
  for (final type in PublicDemoInterviewType.values) {
    game = game.recordEngineerInterviewResult(engineerId: id, type: type);
  }
  return game.recordOrder(id).closeApril(monthlyExpenses: _expense);
}

PublicDemoAggregate _atJune() =>
    _orderedInApril().closeMay(week: 9, monthlyExpenses: _expense);

PublicDemoAggregate _monthStart(int month, PublicDemoStrategyPolicy policy) {
  for (var seed = 0; seed < 30; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      policy,
      onMonthStart: (a) {
        if (found == null && a.state.month == month) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no board for month $month');
}

void main() {
  group('高: 契約期間中の継続確認', () {
    test('確認の前は試用期間を示し、決まった結果どおりの期間を出す', () {
      for (final game in [_orderedInApril(), _atJune()]) {
        final a = game.workflow.assignments.first;
        expect(game.contractPeriodRangeOf(a), contains('（試用6月末まで）'));
        expect(game.contractPeriodLabelOf(a), isNot(contains('あと')));

        PublicDemoAssignment after(PublicDemoNextOrderStatus status) => game
            .withAssignmentUpdate(a.engineerId, nextOrderStatus: status)
            .workflow
            .assignments
            .first;

        final accepted = after(PublicDemoNextOrderStatus.accepted);
        final continuing = game.withAssignmentUpdate(
          a.engineerId,
          nextOrderStatus: PublicDemoNextOrderStatus.accepted,
        );
        expect(
          continuing.contractPeriodRangeOf(accepted),
          isNot(contains('試用')),
        );

        final declined = game.withAssignmentUpdate(
          a.engineerId,
          nextOrderStatus: PublicDemoNextOrderStatus.notOffered,
        );
        expect(
          declined.contractPeriodRangeOf(declined.workflow.assignments.first),
          '5月〜6月末',
        );
      }
    });

    test('6月の継続の確認は、枠に関係なく必須に出る', () {
      final june = _atJune();
      final continuation = PublicDemoDecisions.of(
        june,
      ).firstWhere((d) => d.kind == PublicDemoDecisionKind.continuation);
      final plan = PublicDemoAgendaLedger().plan(
        runSeed: 1,
        month: 6,
        listed: [
          for (var i = 0; i < publicDemoRequiredSlots; i++)
            PublicDemoPendingDecision(
              id: 'other-$i',
              kind: PublicDemoDecisionKind.raise,
              title: '昇給',
              detail: '',
              costLabel: 'なし',
              importance: 1,
            ),
          continuation,
        ],
      );
      expect(plan.required, contains(continuation));
      expect(continuation.detail, contains('試用は6月末まで'));
    });

    testWidgets('確認を残して6月を締めようとすると、参画が終わると知らせる', (tester) async {
      var june = _atJune()
          .answerFirstAsk(PublicDemoFirstAsk.clients)
          .answerFirstAsk(PublicDemoFirstAsk.recruitment);
      june = withReturnDayAnswered(june)!;
      final service = await _pump(tester, june);
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      expect(find.textContaining('確かめないと、6月末で参画が終わります'), findsOneWidget);
      expect(service.aggregate.state.month, 6);
    });
  });

  group('中: ガイド重なり', () {
    testWidgets('光はボタンの外側3pxまでで、ぼかして文字に重ねない', (tester) async {
      await _pump(tester, PublicDemoAggregate.initial(), guide: true);
      final glow = find.byKey(const Key('public-demo-guide-glow'));
      expect(glow, findsWidgets);
      for (final element in glow.evaluate()) {
        final box = element.widget as Container;
        for (final shadow in (box.decoration! as BoxDecoration).boxShadow!) {
          expect(shadow.blurRadius, 0);
          expect(shadow.spreadRadius, lessThanOrEqualTo(3));
        }
        final own = find.descendant(
          of: find.byWidget(box),
          matching: find.byType(Text),
        );
        final ring = tester
            .getRect(find.byWidget(box))
            .inflate(PublicDemoGuideGlow.spread);
        final inside = {for (final e in own.evaluate()) e.widget};
        for (final text in find.byType(Text).evaluate()) {
          if (inside.contains(text.widget)) continue;
          final rect = tester.getRect(find.byWidget(text.widget));
          // 画面に置かれていない文字は座標を持たない.
          if (!rect.isFinite) continue;
          expect(
            ring.overlaps(rect.deflate(0.5)),
            isFalse,
            reason: (text.widget as Text).data,
          );
        }
      }
    });

    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 1.3),
      (Size(360, 800), 1.3),
    ]) {
      testWidgets('案内の文は切れない（$size 文字$scale倍）', (tester) async {
        for (final month in [5, 8, 9]) {
          await _pump(
            tester,
            _monthStart(month, PublicDemoStrategyPolicy.redesign.first),
            size: size,
            textScale: scale,
            guide: true,
          );
          final text = find.byKey(const Key('public-demo-guide-text'));
          tester.takeException();
          if (text.evaluate().isEmpty) continue;
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: text, matching: find.byType(RichText)),
          );
          expect(paragraph.didExceedMaxLines, isFalse, reason: '$month月');
        }
      });
    }
  });

  group('中: 赤字理由', () {
    test('毎月の収支が黒字の月は、待機の人件費を出費に並べない', () {
      const money = PublicDemoMoneyMonth(
        month: 8,
        openingCash: 5000000,
        received: 1500000,
        receivedShares: [],
        labor: 1000000,
        salesRepLabor: 0,
        departureLabor: 0,
        rent: 100000,
        otherItems: [
          PublicDemoMoneyItem(PublicDemoMoneyItemKind.office, 1200000),
        ],
        billed: 1500000,
        billedShares: [],
        closingCash: 4200000,
      );
      final line = publicDemoMonthlyReportHiyoriLine(
        const PublicDemoMonthlyReportDisplayData(
          closedMonth: 8,
          openingCash: 5000000,
          closingCash: 4200000,
          cashDelta: -800000,
          revenue: 1500000,
          cashReceived: 1500000,
          receivables: 1500000,
          totalExpenses: 2300000,
          salaryPaid: 1000000,
          fixedCostsPaid: 100000,
          bonusPaid: 0,
          trainingCost: 0,
          recruitmentCost: 0,
          netIncome: -800000,
          assignedCount: 2,
          waitingCount: 1,
          waitingLabor: 400000,
          nextMonthJoinNames: [],
          isFiscalYearCompleted: false,
          isFinanciallyTerminal: false,
          nextActionHeadline: null,
          money: PublicDemoMoneyResult(plan: null, actual: money),
        ),
      );
      expect(line, '赤字です。原因は大きい順に移転120万円の出費で、毎月の収支は黒字です。待機の1人を案件に入れましょう。');
    });
  });

  group('中: 人件費の食い違い', () {
    test('引き留めの昇給は、社員の人件費・稼ぐ力・会計で同じ値', () {
      final base = _monthStart(8, PublicDemoStrategyPolicy.standard);
      final id = base.workflow.engineers.first.id;
      final json = base.toJson();
      final state = Map<String, dynamic>.from(json['state'] as Map);
      final management = Map<String, dynamic>.from(
        (state['management'] as Map?) ?? const {},
      );
      management['contractTalks'] = PublicDemoContractTalks(
        raises: {id: base.state.month},
      ).toJson();
      state['management'] = management;
      final raised = PublicDemoAggregate.fromJson({...json, 'state': state});

      int laborOf(PublicDemoAggregate a) => PublicDemoEmployeeCardData.ofAll(
        a,
      ).firstWhere((e) => e.engineerId == id).laborCost;
      final step = PublicDemoSalary.laborCostFor(
        PublicDemoContractTalks.raiseAmount,
      );
      expect(laborOf(raised), laborOf(base) + step);

      // 会計の人件費 = 社員の合計 + 社員以外の内訳.
      final outlook = raised.moneyOutlook!;
      final others = outlook.month.laborParts.fold<int>(
        0,
        (sum, p) => sum + p.amount,
      );
      final staff = PublicDemoEmployeeCardData.ofAll(
        raised,
      ).fold<int>(0, (sum, e) => sum + e.laborCost);
      expect(outlook.labor - others, staff);
      expect(outlook.labor, base.moneyOutlook!.labor + step);
    });
  });

  group('中: 月送り2回押し', () {
    testWidgets('必須の判断に答え終えたら、同じ押下で月が進む', (tester) async {
      var may = _monthStart(5, PublicDemoStrategyPolicy.standard)
          .answerFirstAsk(PublicDemoFirstAsk.clients)
          .answerFirstAsk(PublicDemoFirstAsk.recruitment);
      may = withReturnDayAnswered(may)!;
      final service = await _pump(tester, may);
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-skip')),
      );
      await tester.pumpAndSettle();
      final proceed = find.byKey(
        const Key('public-demo-decision-option-month-guard-proceed'),
      );
      if (proceed.evaluate().isNotEmpty) {
        await tester.tap(proceed);
        await tester.pumpAndSettle();
      }
      expect(service.aggregate.state.month, 6);
    });
  });
}
