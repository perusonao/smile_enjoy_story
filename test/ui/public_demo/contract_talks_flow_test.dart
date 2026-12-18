// 撤退・契約終了・相談（Owner決定 2026-12-18）: 参画中の社員カードの
// 「契約を延長しない／途中で撤退する」、社員からの相談、即日退職で空いた
// 現場の判断シートが 360×800 に収まり、中でスクロールせず、はみ出しもない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment_pricing.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_talks.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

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

/// 参画中で、期限まで2か月以上ある社員がいる盤面（standard の月初め）.
({PublicDemoAggregate game, String id}) _workingBoard() {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    String? foundId;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found != null ||
            a.state.month + 2 >= a.state.runEndMonth ||
            a.state.month % 12 == 3 ||
            a.state.salesRemaining == 0 ||
            !a.contractTalks.isEmpty) {
          return;
        }
        for (final e in a.workflow.engineers) {
          final c = a.workingContractOf(e.id);
          if (c != null &&
              c.contractEndMonth! >= a.state.month + 2 &&
              PublicDemoAssignmentPricing.clientIdFor(a.state, c) != null &&
              a.withdrawalBlockReason(e.id) == null &&
              !a.management.isWarned(e.id)) {
            found = a;
            foundId = e.id;
            return;
          }
        }
      },
    );
    if (found != null) return (game: found!, id: foundId!);
  }
  fail('参画中の盤面が見つからない');
}

PublicDemoAggregate _withTalks(
  PublicDemoAggregate a,
  PublicDemoContractTalks talks,
) {
  final json = a.toJson();
  final state = Map<String, dynamic>.from(json['state'] as Map);
  final management = Map<String, dynamic>.from(
    (state['management'] as Map?) ?? const {},
  );
  management['contractTalks'] = talks.toJson();
  state['management'] = management;
  return PublicDemoAggregate.fromJson({...json, 'state': state});
}

Future<void> _openTitled(WidgetTester tester, String title) async {
  final onMission = find.descendant(
    of: find.byKey(const Key('public-demo-next-action')),
    matching: find.text(title),
  );
  if (onMission.evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  } else {
    await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
    await tester.pumpAndSettle();
    final row = find.ancestor(
      of: find.text(title),
      matching: find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'public-demo-decision-row-',
            ),
      ),
    );
    await tester.tap(row.first);
  }
  await tester.pumpAndSettle();
}

void _expectSheetFits(WidgetTester tester, Finder sheet, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
  for (final element
      in find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis != Axis.vertical) continue;
    expect(position.maxScrollExtent, 0, reason: reason);
  }
}

void _expectOptionsOnScreen(WidgetTester tester, List<String> ids) {
  for (final id in ids) {
    final button = find.byKey(Key('public-demo-decision-option-$id'));
    expect(button, findsOneWidget, reason: id);
    expect(
      tester.getRect(button).bottom,
      lessThanOrEqualTo(_size.height),
      reason: id,
    );
  }
}

void main() {
  testWidgets('参画中の社員カード: 1on1・延長しない・撤退が 360×800 に収まる', (tester) async {
    final (:game, :id) = _workingBoard();
    await _pump(tester, game);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    final card = find.byKey(Key('public-demo-employee-card-$id'));
    expect(card, findsOneWidget);
    await tester.tap(card);
    await tester.pumpAndSettle();
    final sheet = find.byKey(Key('public-demo-decision-sheet-employee-$id'));
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'employee');
    _expectOptionsOnScreen(tester, ['talk', 'nonRenewal', 'withdraw']);
    expect(find.text('契約を延長しない'), findsOneWidget);
    expect(find.text('途中で撤退する'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-nonRenewal')),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('相談: 話を聞く前の3択が 360×800 に収まる', (tester) async {
    final (game: base, :id) = _workingBoard();
    final game = _withTalks(
      base,
      PublicDemoContractTalks(
        consultations: [
          PublicDemoConsultation(
            engineerId: id,
            kind: PublicDemoConsultationKind.quitCompany,
            reason: PublicDemoConsultationReason.lowPay,
            month: base.state.month,
          ),
        ],
      ),
    );
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.consultation);
    await _pump(tester, game);
    await _openTitled(tester, decision.title);
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'consultation');
    _expectOptionsOnScreen(tester, [
      'listen',
      'keepGoing',
      'acceptResignation',
    ]);
    expect(find.text('話を聞く'), findsOneWidget);
    expect(find.text('そのまま続けるよう伝える'), findsOneWidget);
    expect(find.text('退職を受け入れる'), findsOneWidget);
  });

  testWidgets('相談: 話を聞いた後は、社員カードから引き留めの3択を開ける（360×800）', (tester) async {
    final (game: base, :id) = _workingBoard();
    final game = _withTalks(
      base,
      PublicDemoContractTalks(
        consultations: [
          PublicDemoConsultation(
            engineerId: id,
            kind: PublicDemoConsultationKind.quitCompany,
            reason: PublicDemoConsultationReason.lowPay,
            month: base.state.month,
          ),
        ],
      ),
    );
    final heard = game.listenToConsultation(id);
    final next = PublicDemoDecisions.of(
      heard,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.consultation);
    await _pump(tester, heard);
    // 相談がある人は、社員カードからも相談を開ける.
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('public-demo-employee-card-$id')));
    await tester.pumpAndSettle();
    final sheet = find.byKey(Key('public-demo-decision-sheet-${next.id}'));
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'consultation heard');
    _expectOptionsOnScreen(tester, [
      'remedy:reassign',
      'remedy:training',
      'remedy:raise',
    ]);
    expect(find.text('給料を上げる（おすすめ）'), findsOneWidget);
  });

  testWidgets('空いた現場: 社員・BP・当てないの3択が 360×800 に収まる', (tester) async {
    final (game: base, :id) = _workingBoard();
    final site = base.workingContractOf(id)!;
    final game = _withTalks(
      base,
      PublicDemoContractTalks(
        vacancies: [
          PublicDemoVacancy(
            key: 'gone-1',
            month: base.state.month,
            quitterName: '退職した人',
            projectName: site.projectName,
            rate: site.monthlyRate ?? 600000,
            endMonth: site.contractEndMonth!,
            termMonths: site.contractTermMonths ?? 3,
            clientRelation: site.clientRelation ?? 50,
            clientId: PublicDemoAssignmentPricing.clientIdFor(base.state, site),
            projectId: site.projectId,
            tier: site.priceTier,
          ),
        ],
      ),
    );
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.vacancy);
    await _pump(tester, game);
    await _openTitled(tester, decision.title);
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    expect(sheet, findsOneWidget);
    _expectSheetFits(tester, sheet, 'vacancy');
    _expectOptionsOnScreen(tester, ['staff', 'partner', 'skip']);
  });
}
