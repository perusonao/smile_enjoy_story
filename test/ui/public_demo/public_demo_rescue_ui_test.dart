import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_emergency_loan.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_rescue.dart';

/// 月末の資金ショート（Owner決定 2026-12-20）の画面部品: 強制イベントの
/// 判断シート・融資の演出・ゲームオーバー画面. 360×800・文字1.3倍で
/// はみ出さず、選べること。画面全体を通した流れは
/// public_demo_01_bankruptcy_ux_test.dart.
PublicDemoAggregate _pending() {
  var game = PublicDemoAggregate.initial(runSeed: 1)
      .closeApril(monthlyExpenses: 800000)
      .closeMay(week: 9, monthlyExpenses: 800000)
      .closeJune(assignedInJuly: 0, monthlyExpenses: 800000)
      .closeJuly(monthlyExpenses: 800000)
      .closeOrdinaryMonth(monthlyExpenses: 800000);
  game = game
      .recruit(PublicDemoRecruitmentMedium.free)
      .aggregate!
      .closeOrdinaryMonth(monthlyExpenses: 800000);
  assert(game.state.isRescuePending);
  return game;
}

Future<void> _pumpHost(
  WidgetTester tester,
  Widget Function(BuildContext) opener, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Builder(builder: opener),
    ),
  );
}

void main() {
  for (final scale in [1.0, 1.3]) {
    testWidgets('判断シート: 360x800・文字$scale倍で、2つの選択肢が並び、閉じられない', (tester) async {
      final game = _pending();
      String? chosen;
      await _pumpHost(
        tester,
        (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('open'),
              onPressed: () async {
                chosen = await showPublicDemoDecisionSheet(
                  context,
                  PublicDemoRescueSheet.spec(game),
                  forced: true,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
        textScale: scale,
      );
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(
        find.byKey(
          Key('public-demo-decision-sheet-rescue-${game.state.month}'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-decision-option-borrow')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-decision-option-gameover')),
        findsOneWidget,
      );
      // 融資の条件が見える（金額・利息・返済・次にマイナスで終了）.
      final offer = game.state.emergencyLoanOffer;
      expect(
        find.textContaining(
          '${PublicDemoEmergencyLoan.interestPermille ~/ 10}',
          findRichText: true,
        ),
        findsWidgets,
      );
      expect(offer, greaterThan(0));
      expect(find.textContaining('次にマイナスになったら終了'), findsWidgets);

      // 外側をタップしても閉じない（強制）.
      await tester.tapAt(const Offset(180, 4));
      await tester.pumpAndSettle();
      expect(chosen, isNull);
      expect(
        find.byKey(const Key('public-demo-decision-option-borrow')),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const Key('public-demo-decision-option-borrow')),
      );
      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-borrow')),
      );
      await tester.pumpAndSettle();
      expect(chosen, PublicDemoRescueSheet.borrowId);
    });
  }

  testWidgets('融資後（もう使えない）の判断シートは、受ける選択肢を出さない', (tester) async {
    final used = _pending().takeEmergencyLoan();
    final spec = PublicDemoRescueSheet.spec(used);
    expect(spec.options.map((o) => o.id), [PublicDemoRescueSheet.gameOverId]);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('融資の演出: 現金がマイナスから数え上がり、条件と警告を伝える（文字$scale倍）', (tester) async {
      await _pumpHost(
        tester,
        (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('open'),
              onPressed: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => const PublicDemoRescueEffectDialog(
                  cashBefore: -247500,
                  principal: 2200000,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
        textScale: scale,
      );
      await tester.tap(find.byKey(const Key('open')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const Key('public-demo-rescue-effect')),
        findsOneWidget,
      );
      // 数え始め: まだ最終の現金ではない.
      final cash = find.byKey(const Key('public-demo-rescue-effect-cash'));
      final early = (tester.widget<Text>(cash)).data;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final late = (tester.widget<Text>(cash)).data;
      expect(late, isNot(early), reason: '数え上げの演出');
      expect(late, contains('195万円'));
      expect(
        find.byKey(const Key('public-demo-rescue-effect-terms')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-rescue-effect-warning')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('public-demo-rescue-effect-close')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-rescue-effect')), findsNothing);
    });
  }

  for (final scale in [1.0, 1.3]) {
    testWidgets('ゲームオーバー画面: 理由と選択肢が見え、押すと結果を返す（文字$scale倍）', (tester) async {
      final over = _pending().declineEmergencyLoan();
      PublicDemoGameOverChoice? choice;
      await _pumpHost(
        tester,
        (context) => Scaffold(
          body: Center(
            child: TextButton(
              key: const Key('open'),
              onPressed: () async {
                choice = await Navigator.of(context)
                    .push<PublicDemoGameOverChoice>(
                      MaterialPageRoute(
                        fullscreenDialog: true,
                        builder: (_) =>
                            PublicDemoGameOverScreen(aggregate: over),
                      ),
                    );
              },
              child: const Text('open'),
            ),
          ),
        ),
        textScale: scale,
      );
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byKey(const Key('public-demo-game-over-screen')),
        findsOneWidget,
      );
      expect(
        find.textContaining(PublicDemoGameOverScreen.causeOf(over.state)),
        findsOneWidget,
      );
      // 企業価値の内訳（純資金＝現金＋売掛金−借入残＋敷金…）が読める.
      expect(
        find.byKey(const Key('public-demo-game-over-value-breakdown')),
        findsOneWidget,
      );
      await tester.ensureVisible(
        find.byKey(const Key('public-demo-game-over-restart')),
      );
      await tester.tap(find.byKey(const Key('public-demo-game-over-restart')));
      await tester.pumpAndSettle();
      expect(choice, PublicDemoGameOverChoice.restart);
    });
  }

  test('ゲームオーバーの理由: 受けなかった／融資後の再びのマイナス／3月で違う文', () {
    final pending = _pending();
    final declined = pending.declineEmergencyLoan().state;
    final secondTime = PublicDemoGameOverScreen.causeOf(
      pending.takeEmergencyLoan().state.copyWith(
        financialStatus: declined.financialStatus,
      ),
    );
    final first = PublicDemoGameOverScreen.causeOf(declined);
    expect(first, contains('受けずに'));
    expect(secondTime, isNot(first));
    expect(secondTime, contains('2回目'));
  });
}
