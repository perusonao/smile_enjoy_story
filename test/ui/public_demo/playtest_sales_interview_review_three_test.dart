// 夜テストプレイ6件の2バッチ目（2026-12-31）:
// 1. 参画決定済みの人に、スキルシート確認・営業開始を出さない.
// 2. 実務未経験の応募者は、面接で「前の現場」と答えない.
// 3. 条件に届かない経験を、面談の振り返りの決め手にしない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_bonus.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_decisive_work.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_team_project.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_employee_status_resolver.dart';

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

/// bot を回して、[find] が最初に返す盤面.
PublicDemoAggregate _board(
  PublicDemoAggregate? Function(PublicDemoAggregate a) find,
) {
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
          if (found != null ||
              a.state.cash <= 0 ||
              a.state.isFinanciallyRestricted) {
            return;
          }
          found = find(a);
        },
      );
      if (found != null) return found!;
    }
  }
  throw StateError('no board');
}

PublicDemoSalesStage _stageOf(PublicDemoAggregate a, String id) =>
    a.workflow.engineers.firstWhere((e) => e.id == id).stage;

bool _salesStart(PublicDemoSalesStage stage) =>
    stage == PublicDemoSalesStage.waiting ||
    stage == PublicDemoSalesStage.skillSheet;

/// 増員の要請に出すと決まった、まだ営業前の段階の人がいる盤面.
PublicDemoAggregate _staffBoard() => _board((a) {
  final event = a.currentRandomEvent;
  if (event?.kind != PublicDemoRandomEventKind.staffRequest ||
      !a.randomEventIsOpen ||
      a.staffRequestUnavailableReason(event!.targetId!) != null) {
    return null;
  }
  final sent = a.chooseRandomEventOption('send');
  final id = sent.staffRequestCommittedId;
  return id != null && _salesStart(_stageOf(sent, id)) ? sent : null;
});

/// チーム案件を受注して開始待ちの、営業前の段階のメンバーがいる盤面.
PublicDemoAggregate _teamBoard() => _board((a) {
  for (final kind in PublicDemoTeamProjectKind.values) {
    final members = PublicDemoTeamProject.suggestedMembers(
      state: a.state,
      workflow: a.workflow,
      kind: kind,
    );
    if (members == null) continue;
    final next = a.proposeTeamProject(kind, members);
    final pending = next.management.pendingTeamContract;
    if (pending != null &&
        pending.memberIds.any((id) => _salesStart(_stageOf(next, id)))) {
      return next;
    }
  }
  return null;
});

/// 月末の締めの確認に出る、[name] への営業の勧め.
Future<List<String>> _closeWarningsFor(
  WidgetTester tester,
  PublicDemoAggregate game,
  String name,
) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('public-demo-monthly-primary-cta')));
  await tester.pumpAndSettle();
  return [
    for (final text in ['$nameのスキルシートを確認', '$nameの営業を開始'])
      if (find.textContaining(text).evaluate().isNotEmpty) text,
  ];
}

Future<void> _openEmployeeDetails(
  WidgetTester tester,
  PublicDemoAggregate game,
) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  addTearDown(
    () => PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false,
  );
  await tester.pumpWidget(
    MaterialApp(
      home: PublicDemo01PlaceholderScreen(
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await switchPublicDemoTab(tester, PublicDemoTab.employees);
}

void main() {
  group('参画決定済みの人には営業を勧めない', () {
    void expectNoSalesAdvice(PublicDemoAggregate game, String id) {
      expect(game.isNextPlacementCommitted(id), isTrue);
      expect(
        [
          for (final e in PublicDemoSalesDecisions.idleEngineers(game)) e.id,
          for (final e in PublicDemoSalesDecisions.untrainedIdleEngineers(game))
            e.id,
        ],
        isNot(contains(id)),
      );
      expect(PublicDemoSalesDecisions.waitingNote(game, id), isNull);
    }

    test('増員の要請に出すと決まった人', () {
      final game = _staffBoard();
      expectNoSalesAdvice(game, game.staffRequestCommittedId!);
    });

    test('受注したチーム案件の開始待ちの人', () {
      final game = _teamBoard();
      for (final id in game.management.pendingTeamContract!.memberIds) {
        expectNoSalesAdvice(game, id);
      }
    });

    for (final (name, board) in [
      ('増員', _staffBoard),
      ('チーム案件', _teamBoard),
    ]) {
      testWidgets('社員の操作カードに、スキルシート確認・営業開始を出さない（$name）', (
        tester,
      ) async {
        final game = board();
        final id =
            game.staffRequestCommittedId ??
            game.management.pendingTeamContract!.memberIds.firstWhere(
              (id) => _salesStart(_stageOf(game, id)),
            );
        await _openEmployeeDetails(tester, game);
        final card = find.byKey(Key('public-demo-employee-action-card-$id'));
        expect(card, findsOneWidget);
        Finder inCard(String text) =>
            find.descendant(of: card, matching: find.text(text));
        expect(inCard('スキルシート確認'), findsNothing);
        expect(inCard('営業開始'), findsNothing);
        expect(inCard('参画決定・来月から稼働'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('月末の締めの確認に、営業を勧めない（増員に出すと決めた後）', (tester) async {
      // 出すと決める前は勧められ、決めた後は勧められない.
      String? name;
      PublicDemoAggregate? before;
      final after = _board((a) {
        final event = a.currentRandomEvent;
        if (event?.kind != PublicDemoRandomEventKind.staffRequest ||
            !a.randomEventIsOpen ||
            a.staffRequestUnavailableReason(event!.targetId!) != null) {
          return null;
        }
        // 帰社日は答えておく（締めの前の必須の判断にしない）.
        final answered = a.chooseReturnDay(
          PublicDemoReturnDayPolicy.voluntary,
          markChosen: true,
        );
        final sent = answered.chooseRandomEventOption('send');
        final id = sent.staffRequestCommittedId;
        if (id == null ||
            // 賞与の査定がある月は、締める前に査定の画面が先に出る.
            PublicDemoBonus.isBonusMonth(a.state.month) ||
            PublicDemoDecisions.forcedOf(sent).isNotEmpty ||
            !_salesStart(_stageOf(sent, id)) ||
            !PublicDemoSalesDecisions.idleEngineers(answered).any((e) => e.id == id)) {
          return null;
        }
        before = answered;
        name = sent.workflow.engineers.firstWhere((e) => e.id == id).name;
        return sent;
      });
      expect(await _closeWarningsFor(tester, before!, name!), isNotEmpty);
      expect(await _closeWarningsFor(tester, after, name!), isEmpty);
      expect(tester.takeException(), isNull);
    });

    test('社員一覧の状態は「参画予定」（営業可能にしない）', () {
      final status = PublicDemoEmployeeStatusResolver.resolve(
        stage: PublicDemoSalesStage.waiting,
        isCurrentlyAssigned: false,
        isReadyForFieldSales: true,
        fieldSalesActionReachableThisMonth: true,
        isNextPlacementCommitted: true,
      );
      expect(status.label, '参画予定');
    });
  });

  group('面接の答え', () {
    PublicDemoHiringSubject subject({required bool inexperienced}) =>
        PublicDemoHiringSubject(
          kind: PublicDemoHiringKind.engineer,
          personId: 'p',
          name: '応募者',
          sociability: PublicDemoTraitBand.high,
          patience: PublicDemoTraitBand.medium,
          ambition: PublicDemoTraitBand.medium,
          negotiation: PublicDemoTraitBand.medium,
          skillTrait: PublicDemoTrait.techDev,
          skillBand: PublicDemoTraitBand.medium,
          requestedMonthlySalary: 220000,
          inexperienced: inexperienced,
        );
    Iterable<String> replies(PublicDemoHiringSubject s) => [
      for (var a = 0; a < 3; a++)
        for (var b = 0; b < 3; b++)
          for (var c = 0; c < 3; c++)
            for (final turn in PublicDemoHiringInterview.play(s, [
              a,
              b,
              c,
            ]).turns)
              turn.reply,
    ];

    test('実務未経験の人は、前の現場があるようには答えない', () {
      for (final reply in replies(subject(inexperienced: true))) {
        expect(reply, isNot(contains('前の現場')));
        expect(reply, isNot(contains('慣れた分野')));
        expect(reply, isNot(contains('一通りは、やってきました')));
      }
    });

    test('経験者の答えは変えない', () {
      expect(
        replies(subject(inexperienced: false)),
        contains('「前の現場では設計から手を動かしていました。細かいところまで説明できます」'),
      );
    });
  });

  group('決め手の仕事', () {
    test('条件の年数に届かない経験は決め手にしない', () {
      var short = 0;
      var enough = 0;
      for (var seed = 0; seed < 40; seed++) {
        final game = PublicDemoAggregate.initial(runSeed: seed);
        for (final project in game.projectCandidatesForMonth(4, count: 8)) {
          for (final engineer in game.workflow.engineers) {
            final fit = game.offerFitFor(engineer.id, project.id);
            if (fit == null) continue;
            final line = PublicDemoDecisiveWork.lineFor(
              game,
              engineer.id,
              project.id,
            );
            if (PublicDemoDecisiveWork.isShort(fit)) {
              short++;
              expect(line, PublicDemoDecisiveWork.shortExperienceLine);
            } else {
              enough++;
              expect(line, startsWith('決め手はこの仕事でした：'));
            }
          }
        }
      }
      expect(short, greaterThan(0));
      expect(enough, greaterThan(0));
    });
  });
}
