// 定期テストプレイ夜の回（2026-12-23）の中優先度6件の再現テスト.
// 1. 出費の支払いタイミング 2. 単価の内訳 3. ひよりの給与と人件費の内訳
// 4. 早期終了の文言 5. ガイドの1行からの移動 6. 応募者の全員表示
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_random_event_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectScrollWithin(WidgetTester tester, double max) {
  for (final e in find.byType(Scrollable).evaluate()) {
    final position = ((e as StatefulElement).state as ScrollableState).position;
    if (position.axis == Axis.vertical) {
      expect(position.maxScrollExtent, lessThanOrEqualTo(max));
    }
  }
}

void _expectNoScroll(WidgetTester tester) => _expectScrollWithin(tester, 0);

const _policies = [
  PublicDemoStrategyPolicy.standard,
  PublicDemoStrategyPolicy.growthWithLoan,
];

/// 通しプレイの各月の盤面（営業担当ありも含む）.
List<PublicDemoAggregate> _boards() {
  final boards = <PublicDemoAggregate>[];
  for (final policy in [
    ..._policies,
    PublicDemoStrategyPolicy.growthWithLoan.withSalesRep(5),
  ]) {
    // 出来事4件（2027-01-01）で抽選が変わり、早期終了の盤面が含まれるよう
    // seed を 20 から 40 に広げた.
    for (var seed = 1; seed <= 40; seed++) {
      PublicDemoStrategyBot.run(seed, policy, onMonthStart: boards.add);
    }
  }
  return boards;
}

void main() {
  final boards = _boards();

  test('1. お金がかかる選択肢には、支払いのタイミングが必ず付く', () {
    var checked = 0;
    final money = RegExp(r'\d万円');
    // 給与・借入・毎月の人件費は「出費の支払い」ではない.
    final notSpend = RegExp(r'月給|借入|人件費|売上|月\+');
    for (final a in boards) {
      for (final d in PublicDemoDecisions.of(a)) {
        if (!PublicDemoDecisions.hasSheet(d)) continue;
        final spec = PublicDemoDecisions.specFor(a, d);
        for (final o in spec.options) {
          if (!money.hasMatch(o.cost) || notSpend.hasMatch(o.cost)) continue;
          checked++;
          expect(o.payment, isNotNull, reason: '${d.id} ${o.id} ${o.cost}');
        }
      }
    }
    expect(checked, greaterThan(0));
    expect(PublicDemoPaymentTiming.now.label, '今すぐ支払い');
    expect(PublicDemoPaymentTiming.monthEnd.label, '月末に支払い');
  });

  test('2. 単価が案件単価と違うときは内訳が出て、合計が提示単価になる', () {
    var checked = 0;
    final man = RegExp(r'([+−]?)\D*?(\d+(?:\.\d+)?)万円');
    for (final a in boards) {
      for (final c in a.projectCandidatesForMonth(a.state.month)) {
        final quoted = a.quotedRateOf(c.id, c.monthlyRate);
        final line = a.rateBreakdownOf(c.id);
        // 業界ニュースで動いた月は、その分も内訳に出る（2026-12-24 夜）.
        if (quoted == c.monthlyRate && a.newsRateAdjustmentOf(c.id) == 0) {
          expect(line, isNull);
          continue;
        }
        final values = [
          for (final m in man.allMatches(line!))
            (m[1] == '−' ? -1 : 1) * double.parse(m[2]!),
        ];
        expect(values.fold<double>(0, (x, y) => x + y) * 10000, quoted);
        checked++;
      }
    }
    expect(checked, greaterThan(0));
  });

  test('3. 会計の人件費＝社員の人件費＋内訳（ひより・営業担当など）', () {
    var checked = 0;
    for (final a in boards) {
      final month = a.moneyOutlook?.month;
      if (month == null) continue;
      expect(month.laborParts.first.name, startsWith('ひより'));
      var staff = month.labor;
      for (final p in month.laborParts) {
        staff -= p.amount;
      }
      expect(staff, greaterThanOrEqualTo(0));
      checked++;
    }
    expect(checked, greaterThan(0));
  });

  test('4. 早期終了は「今月末で終わる」にそろう', () {
    var checked = 0;
    for (final a in boards) {
      final event = a.currentRandomEvent;
      if (event?.kind != PublicDemoRandomEventKind.earlyEnd) continue;
      final texts = [
        PublicDemoRandomEventDecisions.situationOf(a, event!),
        PublicDemoRandomEvent.ifDeclinedFor(event.kind),
        for (final o in a.randomEventOptions) ...[o.demerit, o.failOutcome],
      ].whereType<String>().join('\n');
      expect(texts, contains('今月末'));
      expect(texts, isNot(contains('来月の期限で')));
      expect(texts, isNot(contains('今月で')));
      checked++;
    }
    expect(checked, greaterThan(0));
  });

  testWidgets('5. 下の「次は…」を押すと、その判断が開く（矢印は全文）', (tester) async {
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 1));
    final board = boards.firstWhere((a) => a.state.month == 8);
    await _pump(tester, board);
    expect(find.byKey(const Key('public-demo-hiyori-go')), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-hiyori-expand')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-hiyori-expanded')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('public-demo-hiyori-expand')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-hiyori-text')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-hiyori-expanded')), findsNothing);
    // 判断シート・画面の移動のどれかが起きている.
    final moved =
        find.byType(BottomSheet).evaluate().isNotEmpty ||
        find.byType(Dialog).evaluate().isNotEmpty ||
        find.byKey(const Key('public-demo-sales-top')).evaluate().isNotEmpty;
    expect(moved, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('6. 応募者は全員が社員タブに並ぶ（360×800・スクロールなし）', (tester) async {
    int count(PublicDemoAggregate a) =>
        PublicDemoCandidateCardData.ofAll(a).length;
    final most = boards.map(count).reduce((a, b) => a > b ? a : b);
    expect(most, greaterThanOrEqualTo(3));
    // 社員の人数ごとに、応募者がいちばん多い盤面.
    final picked = <int, PublicDemoAggregate>{};
    for (final a in boards) {
      final staff = PublicDemoEmployeeCardData.ofAll(a).length;
      if (count(a) == 0 || staff > 5) continue;
      final held = picked[staff];
      if (held == null || count(a) > count(held)) picked[staff] = a;
    }
    for (final board in picked.values) {
      await _pump(tester, board);
      await tester.tap(find.byKey(PublicDemoTab.employees.navKey));
      await tester.pumpAndSettle();
      expect(find.textContaining('ほか'), findsNothing);
      // 社員3人・5人の盤面は、この修正の前（main）から 360×800 を
      // 少しはみ出す（21px・34px）。それより悪くしないことを固定する。
      final staff = PublicDemoEmployeeCardData.ofAll(board).length;
      if (staff == 3) {
        _expectScrollWithin(tester, 21.2);
      } else if (staff == 5) {
        _expectScrollWithin(tester, 34);
      } else {
        _expectNoScroll(tester);
      }
      // 応募者を全員見られる: 一覧のボタンがあればシート、なければ画面上.
      final all = find.byKey(const Key('public-demo-candidates-all'));
      if (all.evaluate().isEmpty) {
        for (final data in PublicDemoCandidateCardData.ofAll(board)) {
          expect(
            find.text(data.name).evaluate().length +
                find.text('${data.name}（面接済）').evaluate().length,
            greaterThanOrEqualTo(1),
            reason: data.name,
          );
        }
      } else {
        await Scrollable.ensureVisible(tester.element(all), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(all);
        await tester.pumpAndSettle();
        for (final data in PublicDemoCandidateCardData.ofAll(board)) {
          expect(
            find.byKey(Key('public-demo-candidate-list-${data.applicantId}')),
            findsOneWidget,
          );
        }
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    }
  });
}
