// 夜テストプレイ中14件の1〜3件目:
// 1) 賞与不足の警告と「お金の道」が同じ賞与の見込みを使う.
// 2) 創業融資の助言が、実際の資金の見込みと逆にならない.
// 3) 募集: 今月見送ったあとも募集ボタンから出せる。案内は実際の届き方と同じ.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_month_label.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_cash_road.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_loan_advice.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_forced_decision_test_helpers.dart';
import 'queue_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;
  @override
  Future<PublicDemoAggregate?> load() async =>
      withReturnDayAnswered(_aggregate);
  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}
  @override
  Future<bool> clear() async => true;
}

/// 4月に何も決めずに締めた5月（参画ゼロ）.
PublicDemoAggregate _idleMay() =>
    PublicDemoAggregate.start(runSeed: 1).closeMonthAsPlayed();

List<PublicDemoAggregate> _botBoards(Set<int> months) {
  final boards = <PublicDemoAggregate>[];
  for (final policy in [
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
  ]) {
    for (var seed = 1; seed <= 12; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          if (months.contains(a.state.month)) boards.add(a);
        },
      );
    }
  }
  return boards;
}

void main() {
  group('1. 賞与不足の警告と「お金の道」', () {
    test('査定前の7月賞与を、お金の道の7月末にも入れる', () {
      final may = _idleMay();
      final reserve = may.moneyOutlook!.bonusReserve!;
      expect(reserve.payMonth, 7);
      expect(reserve.isShortfall, isTrue, reason: '警告が出る盤面');
      final july = PublicDemoCashRoadData.of(may)!.stations[2];
      expect(july.month, 7);
      expect(july.includesBonus, isTrue);
      expect(july.monthEndCash, reserve.cashAfterPayment);
      expect(july.monthEndCash, isNegative);
      final forecast = may.cashForecast();
      expect(forecast.months.last.assumedBonus, reserve.expected);
      expect(forecast.firstShortageMonth, 7);
    });

    test('通しプレイの5月・6月でも、警告の額と道の7月末が一致する', () {
      var checked = 0;
      for (final board in _botBoards({5, 6})) {
        final reserve = board.moneyOutlook?.bonusReserve;
        final road = PublicDemoCashRoadData.of(board);
        if (reserve == null || reserve.payMonth != 7 || road == null) continue;
        final july = road.stations.where((s) => s.month == 7).firstOrNull;
        if (july == null) continue;
        expect(july.monthEndCash, reserve.cashAfterPayment);
        checked++;
      }
      expect(checked, greaterThan(0));
    });
  });

  group('2. 創業融資の助言', () {
    test('このままだと足りなくなる盤面で「借りなくても回る」と言わない', () {
      final may = _idleMay();
      final short = may.cashForecast(monthsAhead: 11).firstShortageMonth!;
      final advice = PublicDemoLoanAdvice.founding(may);
      expect(advice.hiyori, isNot(contains('借りなくても')));
      expect(advice.hiyori, contains(publicDemoMonthLabel(short)));
      expect(advice.ifNotBorrowed, contains(publicDemoMonthLabel(short)));
    });

    test('「借りなくても回る」は、年度末まで足りる盤面だけ', () {
      for (final board in [
        _idleMay(),
        ..._botBoards({5}),
      ]) {
        final safe = board.cashForecast(monthsAhead: 11).isSafe;
        expect(
          PublicDemoLoanAdvice.founding(board).hiyori.contains('借りなくても'),
          safe,
        );
      }
    });
  });

  testWidgets('助言の長い文でも、360×800の判断シートがはみ出さない', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(
          saveService: _FixedSaveService(_idleMay()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-monthly-primary-cta')));
    await tester.pumpAndSettle();
    await confirmQueueCard(tester);
    expect(find.textContaining('現金が足り'), findsWidgets);
    expect(find.textContaining('借りなくても'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
