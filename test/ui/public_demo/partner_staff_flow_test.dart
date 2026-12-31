// BP人材（Owner決定 2026-12-18）: 2年目に「協力会社からBPの紹介」が判断待ちに
// 出て、判断シートから案件へ出せる。決まった人は社員タブの「協力会社（BP）」に
// 並ぶ。360×800 で、シートは中でスクロールせず、はみ出しもない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_period.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_partner_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

import 'queue_test_helpers.dart';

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

const _size = Size(360, 800);

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = _size;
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

/// 2年プレイ（standard）の [seed] の [month] の月初め.
PublicDemoAggregate _year2(int seed, {int month = 17}) =>
    _year2OrNull(seed, month: month)!;

/// その月まで続かなかった（途中で終わった）シードは null.
PublicDemoAggregate? _year2OrNull(int seed, {int month = 17}) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.standard,
    playMode: PublicDemoPlayMode.fixedYears(2),
    onMonthStart: (aggregate) {
      // Pマークの判断は別のテストで見る（一覧の行を押し出さないよう断っておく）.
      if (aggregate.state.month == month) {
        found ??= aggregate.declinePrivacyOffer();
      }
    },
  );
  return found;
}

/// 判断シートの先頭のBPが見送られる盤面のシード. 通ったときは上のトースト
/// （2026-12-20）で伝えるため、結果シートを確かめるこのテストは見送りの盤面で行う.
int _seedWherePartnerIsDeclined() {
  for (var seed = 0; seed < 40; seed++) {
    final game = _year2OrNull(seed);
    if (game == null) continue;
    final pending = PublicDemoPartnerDecisions.pending(game);
    if (pending == null) continue;
    final spec = PublicDemoPartnerDecisions.specFor(game, pending);
    final first = spec.options
        .where((o) => o.disabledReason == null && o.id.startsWith('bp:'))
        .firstOrNull;
    if (first == null) continue;
    final ids = first.id.substring(3).split('|');
    final after = game.proposePartner(ids[0], ids[1]);
    if (!identical(after, game) && after.management.partnerContracts.isEmpty) {
      return seed;
    }
  }
  fail('BPが見送られる盤面が見つからない');
}

/// BPが決まったあとの盤面（シードを変えて探す）.
PublicDemoAggregate _boardWithBp() {
  for (var seed = 0; seed < 40; seed++) {
    final aggregate = _year2(seed);
    for (final candidate in aggregate.partnerCandidates) {
      for (final projectId in aggregate.partnerProjectIds) {
        if (aggregate.partnerProjectBlockReason(projectId) != null) continue;
        final after = aggregate.proposePartner(candidate.id, projectId);
        if (after.management.partnerContracts.isNotEmpty) return after;
      }
    }
  }
  fail('BPが決まる盤面が見つからない');
}

Future<void> _openTitled(WidgetTester tester, String title) async {
  final onMission = find.descendant(
    of: find.byKey(const Key('public-demo-next-action')),
    matching: find.text(title),
  );
  if (onMission.evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  } else {
    await openQueuedDecision(tester, title: title);
  }
  await tester.pumpAndSettle();
}

final _sheet = find.byKey(
  const Key(
    'public-demo-decision-sheet-${PublicDemoPartnerDecisions.decisionId}',
  ),
);

/// 判断シートの中がスクロールしない（はみ出しもない）.
void _expectSheetFits(WidgetTester tester, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
  for (final element
      in find
          .descendant(of: _sheet, matching: find.byType(Scrollable))
          .evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis != Axis.vertical) continue;
    expect(position.maxScrollExtent, 0, reason: reason);
  }
}

void main() {
  testWidgets('1年目の初めは紹介が出ない', (tester) async {
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 7));
    expect(find.textContaining('協力会社からBPの紹介'), findsNothing);
  });

  testWidgets('2年目: 判断シートから出し、結果が出る（360×800）', (tester) async {
    final game = _year2(_seedWherePartnerIsDeclined());
    final plans = PublicDemoPartnerDecisions.plans(game);
    expect(plans, isNotEmpty);
    await _pump(tester, game);
    await _openTitled(tester, '協力会社からBPの紹介（${plans.length}人）');
    expect(_sheet, findsOneWidget);
    expect(tester.takeException(), isNull);
    _expectSheetFits(tester, 'seed 0');
    final spec = PublicDemoPartnerDecisions.specFor(
      game,
      PublicDemoPartnerDecisions.pending(game)!,
    );
    for (final option in spec.options) {
      final button = find.byKey(
        Key('public-demo-decision-option-${option.id}'),
      );
      expect(button, findsOneWidget, reason: option.id);
      expect(
        tester.getRect(button).bottom,
        lessThanOrEqualTo(_size.height),
        reason: option.id,
      );
    }
    expect(find.text('今月は出さない'), findsOneWidget);
    expect(find.textContaining('同席できず社員より通りにくい'), findsWidgets);

    final first = spec.options.firstWhere(
      (o) => o.disabledReason == null && o.id.startsWith('bp:'),
    );
    await tester.tap(
      find.byKey(Key('public-demo-decision-option-${first.id}')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-outcome-sheet')), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-outcome-title')))
          .data,
      contains('BP'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('ほかの盤面でも判断シートが 360×800 に収まる', (tester) async {
    var checked = 0;
    for (var seed = 1; seed <= 15; seed++) {
      final game = _year2OrNull(seed);
      if (game == null) continue;
      final plans = PublicDemoPartnerDecisions.plans(game);
      if (PublicDemoPartnerDecisions.pending(game) == null || plans.isEmpty) {
        continue;
      }
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, game);
      await _openTitled(tester, '協力会社からBPの紹介（${plans.length}人）');
      expect(_sheet, findsOneWidget, reason: 'seed $seed');
      _expectSheetFits(tester, 'seed $seed');
      checked++;
    }
    expect(checked, greaterThan(0));
  });

  testWidgets('決まったBPは社員タブの「協力会社（BP）」に並ぶ（360×800）', (tester) async {
    final game = _boardWithBp();
    final contract = game.management.partnerContracts.single;
    await _pump(tester, game);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('協力会社（BP）'), findsOneWidget);
    final row = find.byKey(
      Key('public-demo-partner-row-${contract.candidateId}'),
    );
    expect(row, findsOneWidget);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    final rect = tester.getRect(row);
    expect(rect.right, lessThanOrEqualTo(_size.width));
    expect(find.textContaining(contract.name), findsWidgets);
    expect(
      find.textContaining(
        PublicDemoContractPeriod.range(contract.startMonth, contract.endMonth),
      ),
      findsWidgets,
    );
  });
}
