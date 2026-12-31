/// 中優先度3件: 案件単価の月ごとの振れの説明・契約期間の表示・増員の要請の
/// 表示の矛盾.
///
/// 画像（360×800）は `SES_MEDIUM3_SCREENSHOTS=1` のときだけ書き出す.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_period.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_month_label.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_nurture.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_dispatch_board.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_glossary.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_person_profile.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_random_event_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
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

final _boundaryKey = GlobalKey();
const _outDir = 'docs/reports/screenshots';
bool get _shots => Platform.environment['SES_MEDIUM3_SCREENSHOTS'] == '1';

Future<void> _loadFont() async {
  final path = [
    '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
    '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
  ].where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return;
  final bytes = File(path).readAsBytesSync();
  for (final family in [SesTheme.fontFamily, 'Roboto']) {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
  final icons = File(
    '${Platform.environment['FLUTTER_ROOT']}'
    '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await loader.load();
  }
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  if (_shots) await tester.runAsync(_loadFont);
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  // 前の画面のシートやダイアログ（Navigator）を持ち越さない.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      builder: (context, child) =>
          RepaintBoundary(key: _boundaryKey, child: child),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: name);
  if (!_shots) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundaryKey),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  File(
    '$_outDir/2026-12-27_medium3_${name}_360x800.png',
  ).writeAsBytesSync(bytes!);
}

/// 増員の要請が開いていて、相手を出せて、出すと通る最初の盤面.
PublicDemoAggregate _staffBoard({
  bool Function(PublicDemoAggregate a)? where,
}) {
  for (final policy in [
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
  ]) {
    for (var seed = 0; seed < 400; seed++) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          final event = a.currentRandomEvent;
          if (found != null ||
              event?.kind != PublicDemoRandomEventKind.staffRequest ||
              !a.randomEventIsOpen ||
              a.state.cash <= 0 ||
              a.state.isFinanciallyRestricted ||
              a.state.salesRemaining <= 0 ||
              a.staffRequestUnavailableReason(event!.targetId!) != null) {
            return;
          }
          final sent = a.chooseRandomEventOption('send');
          if (sent.staffRequestCommittedId == event.targetId &&
              (where == null || where(a))) {
            found = a;
          }
        },
      );
      if (found != null) return found!;
    }
  }
  throw StateError('no staffRequest board');
}

/// 増員の相手を、今月のうちに別の案件へ提案した盤面（できなければ null）.
PublicDemoAggregate? _proposedElsewhere(PublicDemoAggregate a) {
  final id = a.currentRandomEvent!.targetId!;
  final ready = a.startSkillSheetReview(id).beginSelling(id);
  for (final project in ready.projectCandidatesForMonth(ready.state.month)) {
    if (ready.proposalBlockReason(id, project.id) != null) continue;
    final next = ready
        .proposeMatch(engineerId: id, projectId: project.id)
        .introduceProject(id);
    final stage = next.workflow.engineers.firstWhere((e) => e.id == id).stage;
    if (stage == PublicDemoSalesStage.introduced) return next;
  }
  return null;
}

void main() {
  group('契約期間の言い方', () {
    test('今月を含めて数え、今月で終わる契約は「今月末まで」', () {
      expect(PublicDemoContractPeriod.remainingMonths(4, 5), 2);
      expect(PublicDemoContractPeriod.label(4, 4, 5), '4月〜5月末（あと2か月）');
      expect(PublicDemoContractPeriod.label(5, 4, 5), '4月〜5月末（今月まで）');
      expect(PublicDemoContractPeriod.label(6, 7, 9), '7月〜9月末（来月から）');
      expect(PublicDemoContractPeriod.label(10, 7, 9), '7月〜9月末');
    });

    test('育成の「契約更新」は、参画中のボードと同じ月数を出す', () {
      for (var left = 1; left <= PublicDemoExtensionTiming.talkWindowMonths;
          left++) {
        final month = 4;
        final end = month + left;
        expect(
          PublicDemoExtensionTiming.label(
            PublicDemoExtensionTiming.monthsLeft(month, end),
          ),
          contains(
            'あと${PublicDemoContractPeriod.remainingMonths(month, end)}か月',
          ),
        );
      }
    });

    test('参画中のボードと社員シートは同じ契約期間の言い方を出す', () {
      final game = _staffBoard();
      final board = PublicDemoDispatchBoard.of(game);
      var checked = 0;
      for (final entry in board.entries.where((e) => !e.pending)) {
        final end = game.workingContractOf(entry.engineerId)?.contractEndMonth;
        if (end == null) continue;
        checked++;
        final worked = game.workingContractOf(entry.engineerId)!.monthsCredited;
        final start = game.state.month - worked;
        expect(
          entry.remainingLabel,
          PublicDemoContractPeriod.label(game.state.month, start, end),
        );
        final row = PublicDemoCareerRow.of(game, entry.engineerId).first;
        // 社員シートも同じ開始月・終了月.
        expect(row.period, PublicDemoContractPeriod.range(start, end));
        expect(entry.startLabel, '${publicDemoMonthLabel(start)}から');
      }
      expect(checked, greaterThan(0));
    });

    testWidgets('360×800: 出向先ボード・社員の育成とスキルシート・育成ボード', (tester) async {
      final game = _staffBoard();
      final id = PublicDemoDispatchBoard.of(
        game,
      ).entries.firstWhere((e) => !e.pending).engineerId;
      await _pump(tester, game);
      await tester.tap(find.byKey(const Key('public-demo-dispatch-board')));
      await _shot(tester, 'term_board');

      await _pump(tester, game);
      await tester.tap(find.byKey(PublicDemoTab.employees.navKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('public-demo-employee-card-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('public-demo-profile-tab-nurture')));
      await _shot(tester, 'term_nurture');
      await tester.tap(find.byKey(const Key('public-demo-profile-tab-sheet')));
      await _shot(tester, 'term_sheet');
      expect(find.textContaining('月末'), findsWidgets);

      await _pump(tester, game);
      await tester.tap(find.byKey(PublicDemoTab.employees.navKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('public-demo-nurture-row')));
      await tester.pumpAndSettle();
      final contracts = find.textContaining('契約と給与');
      if (contracts.evaluate().isNotEmpty) await tester.tap(contracts.first);
      await _shot(tester, 'term_nurture_board');
    });
  });

  group('増員の要請', () {
    test('受けると決めた人は、どの判定でも待機ではなく参画決定', () {
      final before = _staffBoard();
      final event = before.currentRandomEvent!;
      final id = event.targetId!;
      final after = before.chooseRandomEventOption('send');

      expect(PublicDemoFrameDisplay.isPending(after, id), isTrue);
      expect(
        PublicDemoSalesDecisions.idleEngineers(after).map((e) => e.id),
        isNot(contains(id)),
      );
      expect(
        after.availableEngineersForMatching.map((e) => e.id),
        isNot(contains(id)),
      );
      expect(
        after.contractEligibleEngineers.map((e) => e.id),
        isNot(contains(id)),
      );
      expect(after.inHouseCandidateBlocker(id), '増員で来月から参画が決まっている');
      final project = after.projectCandidatesForMonth(after.state.month).first;
      expect(after.proposalBlockReason(id, project.id), contains('増員'));
      expect(
        identical(
          after.proposeMatch(engineerId: id, projectId: project.id),
          after,
        ),
        isTrue,
      );
      final situation = PublicDemoRandomEventDecisions.situationOf(
        after,
        event,
      );
      expect(situation, contains('来月から参画'));
      expect(situation, isNot(contains('待機の')));

      final entry = PublicDemoDispatchBoard.of(
        after,
      ).entries.singleWhere((e) => e.engineerId == id);
      expect(entry.pending, isTrue);
      expect(entry.monthlyRate, isNotNull);
      expect(
        entry.remainingLabel,
        PublicDemoContractPeriod.label(
          after.state.month,
          after.state.month + 1,
          after.state.month + PublicDemoRandomEvent.staffRequestTermMonths,
        ),
      );
    });

    test('締めたあとは、決めたときに出した単価と期間で参画する', () {
      final before = _staffBoard(where: (a) => a.state.month != 7);
      final id = before.currentRandomEvent!.targetId!;
      final after = before.chooseRandomEventOption('send');
      final planned = PublicDemoDispatchBoard.of(
        after,
      ).entries.singleWhere((e) => e.engineerId == id);

      final next = after.closeOrdinaryMonth(monthlyExpenses: 1000000);
      expect(next.state.month, before.state.month + 1);
      final working = PublicDemoDispatchBoard.of(
        next,
      ).entries.singleWhere((e) => e.engineerId == id);
      expect(working.pending, isFalse);
      expect(working.monthlyRate, planned.monthlyRate);
      expect(
        working.startLabel,
        '${publicDemoMonthLabel(next.state.month)}から',
      );
      expect(
        working.remainingLabel,
        contains('あと${PublicDemoRandomEvent.staffRequestTermMonths}か月'),
      );
      expect(
        planned.remainingLabel,
        contains(
          '〜${publicDemoMonthLabel(next.workingContractOf(id)!.contractEndMonth!)}末',
        ),
      );
    });

    test('当月に別の案件を提案したあとは「出す」を押せず、待機とも言わない', () {
      final game = _proposedElsewhere(
        _staffBoard(where: (a) => _proposedElsewhere(a) != null),
      )!;
      final event = game.currentRandomEvent!;
      final id = event.targetId!;

      expect(game.staffRequestUnavailableReason(id), '別の案件を提案中');
      final send = game.randomEventOptions.firstWhere((o) => o.id == 'send');
      expect(send.disabledReason, contains('別の案件を提案中'));
      expect(
        identical(game.chooseRandomEventOption('send'), game),
        isTrue,
      );
      expect(
        PublicDemoRandomEventDecisions.situationOf(game, event),
        isNot(contains('待機の')),
      );
    });

    testWidgets('360×800: 受ける前と後のホーム・出向先ボード', (tester) async {
      final game = _staffBoard();
      final name = PublicDemoRandomEvent.nameOf(
        game.workflow,
        game.currentRandomEvent!.targetId,
      );
      await _pump(tester, game);
      await _shot(tester, 'staff_before');

      final after = game.chooseRandomEventOption('send');
      await _pump(tester, after);
      expect(find.textContaining('待機の$name'), findsNothing);
      await _shot(tester, 'staff_after');
      await tester.tap(find.byKey(PublicDemoTab.employees.navKey));
      await tester.pumpAndSettle();
      await _shot(tester, 'staff_after_people');
      // 提案・面談の判断は、決まった人には出ない.
      expect(
        PublicDemoDecisions.of(after).where(
          (d) =>
              d.engineerId == after.staffRequestCommittedId &&
              (d.title.contains('提案') || d.title.contains('面談')),
        ),
        isEmpty,
      );
    });
  });

  group('案件単価の月ごとの振れ', () {
    test('説明は、業界ニュース・営業の上乗せ・参画中は変わらないことを言う', () {
      final text = PublicDemoGlossary.of('単価の変動')!;
      for (final word in ['業界ニュース', '営業担当', '参画中']) {
        expect(text, contains(word));
      }
    });

    testWidgets('360×800: 営業タブから説明を開ける', (tester) async {
      await _pump(tester, _staffBoard());
      await tester.tap(find.byKey(PublicDemoTab.sales.navKey));
      await tester.pumpAndSettle();
      await _shot(tester, 'sales_tab');
      await tester.tap(find.byKey(const Key('public-demo-term-単価の変動')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-glossary-dialog')),
        findsOneWidget,
      );
      await _shot(tester, 'rate_help');
    });
  });
}
