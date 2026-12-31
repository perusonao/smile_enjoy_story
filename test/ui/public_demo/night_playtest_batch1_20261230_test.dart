// 夜テストプレイ指摘 1バッチ目（2026-12-30）:
// 1. 企業価値の棒を、足す分と引く分に分けて描く.
// 2. カードが多い月にホームのオフィスの絵が潰れない（360×800）.
// 3. 契約の終わりは、どの画面も「あと○か月（○月末まで）」の形.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_period.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_partner_staff.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

class _Save extends PublicDemoSaveService {
  _Save(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

/// 1年目の各月初の盤面（倒産した月は除く）.
List<PublicDemoAggregate> _boards(int seeds) {
  final boards = <PublicDemoAggregate>[];
  for (var seed = 0; seed < seeds; seed++) {
    for (final policy in [
      PublicDemoStrategyPolicy.balanced,
      PublicDemoStrategyPolicy.growthWithLoan,
    ]) {
      final months = <int>{};
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          if (!a.state.isFinanciallyTerminal && months.add(a.state.month)) {
            boards.add(a);
          }
        },
      );
    }
  }
  return boards;
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _Save(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 2年目にBPを決めて、働き始めた月まで締めた盤面.
(PublicDemoAggregate, PublicDemoPartnerContract) _boardWithWorkingBp() {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? start;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (a.state.month == 17) start ??= a.declinePrivacyOffer();
      },
    );
    final aggregate = start;
    if (aggregate == null) continue;
    for (final candidate in aggregate.partnerCandidates) {
      for (final projectId in aggregate.partnerProjectIds) {
        if (aggregate.partnerProjectBlockReason(projectId) != null) continue;
        final after = aggregate.proposePartner(candidate.id, projectId);
        if (after.management.partnerContracts.isEmpty) continue;
        final next = after.closeMonthAsPlayed();
        return (next, next.management.partnerContracts.single);
      }
    }
  }
  fail('BPが決まる盤面が見つからない');
}

int _man(int yen) => (yen / 10000).round();

void main() {
  setUp(() {
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  });

  testWidgets('企業価値: 足す棒と引く棒は別で、合計の差が企業価値', (tester) async {
    var negativeNetCash = 0;
    for (final game in _boards(3)) {
      await _pump(tester, game);
      await tester.tap(find.byKey(PublicDemoTab.accounting.navKey));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final element in find.byType(Scrollable).evaluate()) {
        final state = (element as StatefulElement).state as ScrollableState;
        if (state.position.axis != Axis.vertical) continue;
        expect(
          state.position.maxScrollExtent,
          0,
          reason: '会計タブ seed ${game.state.runSeed} month ${game.state.month}',
        );
      }
      final v = game.enterpriseValue;
      final plus = v.earningPower + v.inHouseValue +
          (v.netCash > 0 ? v.netCash : 0);
      final minus = plus - v.value;
      final reason = 'seed ${game.state.runSeed} month ${game.state.month}';
      // カードは式の1行だけ. 内訳は押して開く詳細に出る.
      final card = find.byKey(
        const Key('public-demo-accounting-value-breakdown'),
      );
      expect(
        find.descendant(of: card, matching: find.byType(Text)),
        findsOneWidget,
        reason: reason,
      );
      final formula = tester.widget<Text>(
        find.byKey(const Key('public-demo-accounting-value-formula')),
      );
      expect(formula.style!.fontSize, greaterThanOrEqualTo(16));
      final sign = _man(plus) - _man(minus) == _man(v.value) ? '＝' : '≒';
      expect(
        formula.data,
        '足す${publicDemoManYen(plus)}−引く${publicDemoManYen(minus)}'
        '$sign企業価値${publicDemoManYen(v.value)}',
        reason: reason,
      );
      expect(
        find.byKey(const Key('public-demo-accounting-net-cash')),
        findsNothing,
      );
      await openPublicDemoValueDetail(tester);
      expect(tester.takeException(), isNull, reason: reason);
      String textOf(String side) => tester
          .widget<Text>(
            find.byKey(Key('public-demo-accounting-value-$side-total')),
          )
          .data!;
      expect(
        textOf('plus'),
        '足す ${publicDemoManYen(plus, signed: true)}',
        reason: reason,
      );
      expect(textOf('minus'), '引く ${publicDemoManYen(-minus)}', reason: reason);
      expect(_man(plus) - _man(minus), closeTo(_man(v.value), 1));
      // 固定費と賞与の積立は別々に出す.
      if (v.fixedCost > 0) {
        expect(find.textContaining('固定費 −'), findsOneWidget);
      }
      if (v.bonusReserve > 0) {
        expect(find.textContaining('賞与の積立 −'), findsOneWidget);
      }
      if (plus > 0) {
        expect(
          find.byKey(const Key('public-demo-accounting-value-bar-plus')),
          findsOneWidget,
        );
      }
      if (minus > 0) {
        expect(
          find.byKey(const Key('public-demo-accounting-value-bar-minus')),
          findsOneWidget,
        );
      }
      // 借入超過の純資金は、引く側の凡例に出る（足す側の青い丸にしない）.
      if (v.netCash < 0) {
        negativeNetCash++;
        final total = tester.getTopLeft(
          find.byKey(const Key('public-demo-accounting-value-minus-total')),
        );
        final legend = tester.getTopLeft(find.textContaining(
          RegExp('^純資金.*${publicDemoManYen(v.netCash)}\$'),
        ));
        // 凡例が少ない月は、引く側の合計と同じ行に並ぶ（Wrap）.
        expect(legend.dy, greaterThanOrEqualTo(total.dy), reason: reason);
      }
      await closePublicDemoValueDetail(tester);
    }
    expect(negativeNetCash, greaterThan(0));
  });

  testWidgets('ホーム: どの月もオフィスの絵が潰れず、スクロールしない', (tester) async {
    var roadMonths = 0;
    for (final game in _boards(8)) {
      await _pump(tester, game);
      expect(tester.takeException(), isNull);
      final picture = find.byKey(const Key('public-demo-office-picture'));
      expect(picture, findsOneWidget);
      final reason = 'seed ${game.state.runSeed} month ${game.state.month}';
      expect(
        tester.getSize(picture).height,
        greaterThanOrEqualTo(PublicDemoHomeMetrics.officeMinHeight),
        reason: reason,
      );
      for (final element in find.byType(Scrollable).evaluate()) {
        final state = (element as StatefulElement).state as ScrollableState;
        if (state.position.axis != Axis.vertical) continue;
        expect(state.position.maxScrollExtent, 0, reason: reason);
      }
      if (find.byKey(const Key('public-demo-cash-road')).evaluate().isNotEmpty) {
        roadMonths++;
      }
    }
    // 潰れていたのは「お金の道」の出る4〜6月.
    expect(roadMonths, greaterThan(0));
  });

  testWidgets('協力会社（BP）: 働き始めた契約は残りの月数と月末を出す', (tester) async {
    final (game, contract) = _boardWithWorkingBp();
    await _pump(tester, game);
    await tester.tap(find.byKey(PublicDemoTab.employees.navKey));
    await tester.pumpAndSettle();
    final row = find.byKey(
      Key('public-demo-partner-row-${contract.candidateId}'),
    );
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: row,
        matching: find.textContaining(
          PublicDemoContractPeriod.label(
            game.state.month,
            contract.startMonth,
            contract.endMonth,
          ),
        ),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
