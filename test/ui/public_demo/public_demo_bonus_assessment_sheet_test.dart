import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_bonus.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_summer_bonus_plan.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_bonus_assessment_sheet.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

/// 賞与の査定画面（Owner決定 2026-12-21）: 360×800で、業績・総額の目安・
/// メンバーごとの活躍1行と4択・総額と現金見込みの更新を確認する.
PublicDemoAggregate _toJuly() {
  var a = PublicDemoAggregate.initial(
    runSeed: 11,
  ).closeApril(monthlyExpenses: 0).closeMay(week: 9, monthlyExpenses: 0);
  a = a.closeJune(assignedInJuly: 0, monthlyExpenses: a.monthEndExpenses);
  return a;
}

/// 人数が多い12月（2年目まで続けるbotで、メンバーが多い年）.
PublicDemoAggregate? _crowdedDecember() {
  PublicDemoAggregate? best;
  for (var seed = 0; seed < 30; seed++) {
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.redesign[1],
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (PublicDemoBonus.isBonusMonth(a.state.month) &&
            !PublicDemoBonus.isSummer(a.state.month) &&
            (best == null ||
                a.bonusMembers.length > best!.bonusMembers.length)) {
          best = a;
        }
      },
    );
  }
  return best;
}

Future<void> _pump(
  WidgetTester tester,
  PublicDemoAggregate game, {
  void Function(Map<String, PublicDemoSummerBonusPlan>?)? onResult,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              key: const Key('open'),
              onPressed: () async {
                final plans = await Navigator.of(context)
                    .push<Map<String, PublicDemoSummerBonusPlan>>(
                      MaterialPageRoute(
                        fullscreenDialog: true,
                        builder: (_) =>
                            PublicDemoBonusAssessmentSheet(game: game),
                      ),
                    );
                onResult?.call(plans);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
}

String _yen(int v) =>
    '¥${v.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',')}';

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets('7月: 業績・総額の目安・メンバーごとの活躍と4択が見え、初期値は全員標準（360×800・スクロールなし）', (
    tester,
  ) async {
    final game = _toJuly();
    await _pump(tester, game);
    expect(find.text('夏の賞与（査定）'), findsOneWidget);
    expect(find.byKey(const Key('public-demo-bonus-fortune')), findsOneWidget);
    expect(find.textContaining('期内の業績'), findsOneWidget);
    expect(find.byKey(const Key('public-demo-bonus-guide')), findsOneWidget);
    expect(find.textContaining('全員標準なら総額'), findsOneWidget);
    final members = game.bonusMembers;
    expect(members.length, greaterThanOrEqualTo(2));
    for (final m in members) {
      expect(find.byKey(Key('public-demo-bonus-row-${m.id}')), findsOneWidget);
      expect(find.text(m.name), findsOneWidget);
      expect(find.text(m.line), findsWidgets);
      for (final plan in PublicDemoBonus.choices) {
        expect(
          find.byKey(Key('public-demo-bonus-${m.id}-${plan.name}')),
          findsOneWidget,
        );
      }
    }
    // 初期値: 全員標準（業績が悪く活躍の薄い人だけ減額の提案）.
    expect(
      _text(tester, 'public-demo-bonus-total'),
      contains('対象 ${members.length}人'),
    );
    expect(
      _text(tester, 'public-demo-bonus-total'),
      contains(_yen(game.bonusTotalOf(game.suggestedBonusPlans))),
    );
    // 360×800の全体: 横にはみ出さず、人数が少ないときは行リストもスクロールしない.
    expect(tester.takeException(), isNull);
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const Key('public-demo-bonus-list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scrollable.position.maxScrollExtent, 0);
    expect(find.byKey(const Key('public-demo-bonus-confirm')), findsOneWidget);
    final confirm = tester.getRect(
      find.byKey(const Key('public-demo-bonus-confirm')),
    );
    expect(confirm.bottom, lessThanOrEqualTo(800));
    expect(confirm.left, greaterThanOrEqualTo(0));
    expect(confirm.right, lessThanOrEqualTo(360));
  });

  testWidgets('現金見込みの下に、何を足し引きしたかを出す（借入の返済は、ある月だけ）', (tester) async {
    final july = _toJuly();
    await _pump(tester, july);
    expect(
      _text(tester, 'public-demo-bonus-projected-cash'),
      contains('月末の支払い後の現金見込み'),
    );
    final note = _text(tester, 'public-demo-bonus-projected-cash-note');
    expect(note, '今の現金+今月の入金（前月の売上）−今月の支出（給与・固定費など）−この賞与');
    expect(tester.takeException(), isNull);
  });

  testWidgets('借入の返済がある12月は、返済・利息も引くと書く', (tester) async {
    final december = _crowdedDecember()!;
    expect(december.state.month, greaterThanOrEqualTo(11));
    await _pump(tester, december);
    final loanDue =
        december.state.foundingLoanRepaymentDue +
        december.state.emergencyLoanInterestDue +
        december.state.emergencyLoanRepaymentDue;
    expect(
      _text(tester, 'public-demo-bonus-projected-cash-note').contains(
        '−借入の返済・利息',
      ),
      loanDue > 0,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('増額を付けると、その人の額・総額・支払い後の現金見込みがその場で変わる', (tester) async {
    final game = _toJuly();
    await _pump(tester, game);
    final first = game.bonusMembers.first;
    final before = _text(tester, 'public-demo-bonus-projected-cash');
    final totalBefore = _text(tester, 'public-demo-bonus-total');
    await tester.tap(
      find.byKey(Key('public-demo-bonus-${first.id}-oneAndHalf')),
    );
    await tester.pump();
    expect(_text(tester, 'public-demo-bonus-total'), isNot(totalBefore));
    expect(_text(tester, 'public-demo-bonus-projected-cash'), isNot(before));
    final raised = {
      for (final m in game.bonusMembers)
        m.id: m.id == first.id
            ? PublicDemoSummerBonusPlan.oneAndHalf
            : game.suggestedBonusPlans[m.id]!,
    };
    expect(
      _text(tester, 'public-demo-bonus-projected-cash'),
      contains(_yen(game.previewBonus(raised).projectedCash)),
    );
    // 全員なしにすると総額0円.
    await tester.tap(find.byKey(const Key('public-demo-bonus-all-none')));
    await tester.pump();
    expect(_text(tester, 'public-demo-bonus-total'), contains('総額 ¥0'));
  });

  testWidgets('決めると査定（メンバーごとの段階）が返る', (tester) async {
    final game = _toJuly();
    Map<String, PublicDemoSummerBonusPlan>? result;
    await _pump(tester, game, onResult: (r) => result = r);
    final first = game.bonusMembers.first;
    await tester.tap(find.byKey(Key('public-demo-bonus-${first.id}-half')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('public-demo-bonus-confirm')));
    await tester.pumpAndSettle();
    expect(result, isNotNull);
    expect(result![first.id], PublicDemoSummerBonusPlan.half);
    for (final m in game.bonusMembers.skip(1)) {
      expect(result![m.id], game.suggestedBonusPlans[m.id]);
    }
    final decided = game.confirmBonusAssessment(result!);
    expect(decided.bonusDecisionPending, isFalse);
  });

  testWidgets('現金が足りない査定は選べず、全員なしなら現金マイナスでも決められる', (tester) async {
    final base = _toJuly();
    final json = base.toJson();
    final poor = PublicDemoAggregate.fromJson({
      ...json,
      'state': {...(json['state'] as Map<String, dynamic>), 'cash': 100000},
    });
    Map<String, PublicDemoSummerBonusPlan>? result;
    await _pump(tester, poor, onResult: (r) => result = r);
    expect(find.byKey(const Key('public-demo-bonus-short')), findsOneWidget);
    final confirm = tester.widget<FilledButton>(
      find.byKey(const Key('public-demo-bonus-confirm')),
    );
    expect(confirm.onPressed, isNull);
    final first = poor.bonusMembers.first;
    // 増額は今より出費が増えるので選べない（押しても変わらない）.
    final totalBefore = _text(tester, 'public-demo-bonus-total');
    await tester.tap(
      find.byKey(Key('public-demo-bonus-${first.id}-oneAndHalf')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(_text(tester, 'public-demo-bonus-total'), totalBefore);
    await tester.tap(find.byKey(const Key('public-demo-bonus-all-none')));
    await tester.pump();
    expect(find.byKey(const Key('public-demo-bonus-short')), findsNothing);
    await tester.tap(find.byKey(const Key('public-demo-bonus-confirm')));
    await tester.pumpAndSettle();
    expect(
      result!.values.every((p) => p == PublicDemoSummerBonusPlan.none),
      isTrue,
    );
  });

  testWidgets('12月: 冬の賞与。人数が多くても360×800で、決定ボタンが見え最後の人まで操作できる', (tester) async {
    final game = _crowdedDecember();
    expect(game, isNotNull);
    expect(game!.bonusMembers.length, greaterThanOrEqualTo(4));
    await _pump(tester, game);
    expect(find.text('冬の賞与（査定）'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final confirm = find.byKey(const Key('public-demo-bonus-confirm'));
    expect(tester.getRect(confirm).bottom, lessThanOrEqualTo(800));
    final list = find.byKey(const Key('public-demo-bonus-list'));
    expect(tester.getRect(list).height, greaterThan(150));
    // 最後のメンバーまでスクロールして、4択を押せる.
    final last = game.bonusMembers.last;
    await tester.scrollUntilVisible(
      find.byKey(Key('public-demo-bonus-row-${last.id}')),
      80,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    await tester.tap(find.byKey(Key('public-demo-bonus-${last.id}-none')));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
