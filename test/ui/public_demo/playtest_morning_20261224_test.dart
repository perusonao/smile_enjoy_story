// 定期テストプレイ朝の回（2026-12-24）の高優先度3件の再現テスト.
// 1. 面談の判定・説明・回答・成功率の食い違い
// 2. 稼ぐ力の画面間の不一致（定着の割引・参画待ち・純資金の内訳）
// 3. ガイドバーで見送られた案件が再紹介される・タップで実行される
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/models/programming_language.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_judgement.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;
  final List<PublicDemoAggregate> saved = [];

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async => saved.add(aggregate);

  @override
  Future<bool> clear() async => true;
}

Future<_FixedSaveService> _pump(
  WidgetTester tester,
  PublicDemoAggregate game,
) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  final service = _FixedSaveService(game);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

/// 通しプレイの各月の盤面.
List<PublicDemoAggregate> _boards() {
  final boards = <PublicDemoAggregate>[];
  for (final policy in [
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
    PublicDemoStrategyPolicy.poorDecisions,
  ]) {
    for (var seed = 1; seed <= 12; seed++) {
      PublicDemoStrategyBot.run(seed, policy, onMonthStart: boards.add);
    }
  }
  return boards;
}

/// 取引先と種類に当たる帳簿の案件 id.
String _projectId(String clientId, PublicDemoOfferKind kind) {
  for (var slot = 11; slot <= 99; slot++) {
    final id = 'project-4-$slot';
    final parsed = PublicDemoClientBook.parseId(id);
    if (parsed?.clientId == clientId && parsed?.kind == kind) return id;
  }
  // 直契約など、帳簿にない組み合わせはふつうの案件にする.
  return _projectId(clientId, PublicDemoOfferKind.firstEasy);
}

PublicDemoInterviewPlan _plan({
  required String clientId,
  required PublicDemoOfferKind kind,
  required int seed,
  required bool attended,
  bool partner = true,
  PublicDemoInterviewFormat format = PublicDemoInterviewFormat.inPerson,
  int chance = 60,
  PublicDemoEmployeeTraits traits = const PublicDemoEmployeeTraits(bands: {}),
  PublicDemoInterviewExperience experience =
      const PublicDemoInterviewExperience(),
}) => PublicDemoInterviewPlan.build(
  runSeed: seed,
  month: 4,
  engineerId: 'eng-01',
  engineerName: '佐藤 健',
  projectId: _projectId(clientId, kind),
  fit: PublicDemoOfferFit(
    language: ProgrammingLanguage.php,
    relevantMonths: 36,
    holdsLanguage: true,
    requiredYears: 3,
    chance: chance,
  ),
  traits: traits,
  partner: partner,
  attended: attended,
  probed: false,
  format: format,
  experience: experience,
);

void main() {
  final boards = _boards();

  group('1. 面談', () {
    test('本人重視型は「同席向き」にならず、補足は必ず手応えが下がる', () {
      var checked = 0;
      for (final kind in PublicDemoOfferKind.values) {
        for (final format in PublicDemoInterviewFormat.values) {
          for (var seed = 0; seed < 40; seed++) {
            for (final chance in [20, 45, 70, 90]) {
              final plan = _plan(
                clientId: 'client-axis-soft',
                kind: kind,
                seed: seed,
                attended: true,
                format: format,
                chance: chance,
              );
              expect(plan.interviewerType.refusesSupport, isTrue);
              expect(plan.advice.fit, isNot(PublicDemoAttendFit.attend));
              expect(
                plan.bestMoves,
                isNot(contains(PublicDemoInterviewMove.support)),
              );
              final turn = plan.play([PublicDemoInterviewMove.support]).turns[0];
              expect(turn.mood, PublicDemoInterviewMood.doubtful);
              expect(turn.reaction, contains('ご本人に伺っています'));
              int rate(PublicDemoInterviewMove first) => plan.play([
                first,
                PublicDemoInterviewMove.leave,
                PublicDemoInterviewMove.leave,
              ]).effectiveRate;
              // 補足は、期待値の調整より必ず不利.
              expect(
                rate(PublicDemoInterviewMove.support),
                lessThanOrEqualTo(rate(PublicDemoInterviewMove.adjust)),
              );
              checked++;
            }
          }
        }
      }
      expect(checked, greaterThan(100));
    });

    test('案件の言語の経験がない人は「担当しました」と言わない', () {
      const cases = [
        PublicDemoInterviewExperience(),
        PublicDemoInterviewExperience(totalMonths: 40),
        PublicDemoInterviewExperience(otherLanguage: 'Java', totalMonths: 40),
      ];
      for (final experience in cases) {
        for (var seed = 0; seed < 60; seed++) {
          for (final attended in [true, false]) {
            final plan = _plan(
              clientId: 'client-bright-solutions',
              kind: PublicDemoOfferKind.firstEasy,
              seed: seed,
              attended: attended,
              experience: experience,
            );
            for (final move in PublicDemoInterviewMove.values) {
              for (final turn in plan.play([move, move, move]).turns) {
                expect(
                  turn.answer,
                  isNot(matches(RegExp(r'PHP(の業務システム|の開発で)'))),
                );
                if (!experience.any) {
                  expect(turn.presidentLine ?? '', isNot(contains('前の現場')));
                  expect(turn.answer, isNot(contains('担当しました')));
                }
              }
            }
          }
        }
      }
      // 経験がある人は、今までどおり案件の言語で答える.
      var seen = false;
      for (var seed = 0; seed < 60; seed++) {
        final plan = _plan(
          clientId: 'client-bright-solutions',
          kind: PublicDemoOfferKind.firstEasy,
          seed: seed,
          attended: false,
          traits: const PublicDemoEmployeeTraits(
            bands: {PublicDemoTrait.techDev: PublicDemoTraitBand.high},
          ),
          experience: const PublicDemoInterviewExperience(
            projectLanguageMonths: 48,
            totalMonths: 48,
          ),
        );
        for (final turn in plan.play(plan.autoMoves).turns) {
          if (turn.question.id == 'career' && turn.strong) {
            expect(turn.answer, contains('PHPの業務システム'));
            seen = true;
          }
        }
      }
      expect(seen, isTrue);
    });

    test('客先の理由に、同席の判定と逆向きの文言を出さない', () {
      for (final kind in PublicDemoOfferKind.values) {
        for (final chance in [20, 60, 95]) {
          final plan = _plan(
            clientId: 'client-axis-soft',
            kind: kind,
            seed: 1,
            attended: false,
            partner: false,
            chance: chance,
          );
          for (final f in plan.play(plan.autoMoves).reasonFactors) {
            expect(f.text, isNot(contains('本人だけ')));
            expect(f.text, isNot(contains('補足')));
            expect(f.text, isNot(contains('同席')));
          }
        }
      }
    });

    test('同席シートの成功率は、勧めと逆向きにならない', () {
      var checked = 0;
      for (var seed = 0; seed < 300; seed++) {
        final start = PublicDemoAggregate.initial(runSeed: seed);
        for (final project in start.projectCandidatesForMonth(4)) {
          if (start.proposalBlockReason('eng-01', project.id) != null) continue;
          final game = PublicDemoSalesDecisions.propose(
            start,
            engineerId: 'eng-01',
            projectId: project.id,
          ).aggregate;
          final decision = PublicDemoSalesDecisions.attendDecisionFor(
            game,
            'eng-01',
          );
          final plan = game.interviewPlanFor('eng-01', partner: true);
          if (decision == null || plan == null) continue;
          final options = PublicDemoSalesDecisions.specFor(
            game,
            decision,
          )!.options;
          final attend = options.firstWhere((o) => o.id == 'attend').chance!;
          final alone = options.firstWhere((o) => o.id == 'alone').chance!;
          // index は小さいほど高い見込み.
          switch (plan.advice.fit) {
            case PublicDemoAttendFit.attend:
              expect(attend.index, lessThanOrEqualTo(alone.index));
            case PublicDemoAttendFit.alone:
              expect(alone.index, lessThanOrEqualTo(attend.index));
            case PublicDemoAttendFit.either:
              expect(alone, attend);
          }
          checked++;
        }
      }
      expect(checked, greaterThan(100));
    });
  });

  group('2. 稼ぐ力', () {
    test('（上部の月額＋参画決定の人の粗利）×6 ＝ 企業価値の内訳の稼ぐ力', () {
      var discounted = 0;
      for (final a in boards) {
        final v = a.enterpriseValue;
        final header = PublicDemoFrameDisplay.of(a).earningPower;
        // 参画決定の人の分は、上部の帯（今月の稼ぐ力）に足して数える
        // （2026-12-31 夜テストプレイ）.
        expect(v.earningPower, (header + v.monthlyPendingGross) * 6);
        expect(
          v.value,
          v.netCash +
              v.earningPower -
              v.unprovenDiscount -
              v.retentionDiscount -
              v.partnerShortfall +
              v.inHouseValue -
              v.waitingCost -
              v.fixedCost -
              v.bonusReserve -
              v.departureLoss -
              v.creditPenalty,
        );
        if (v.retentionDiscount > 0) discounted++;
      }
      expect(discounted, greaterThan(0), reason: '定着の割引がある盤面も通る');
    });

    test('参画が決まって来月から稼働する人は、待機に数えない', () {
      var checked = 0;
      for (var seed = 0; seed < 80 && checked == 0; seed++) {
        var game = PublicDemoAggregate.initial(runSeed: seed);
        final project = game
            .projectCandidatesForMonth(4)
            .where((p) => game.proposalBlockReason('eng-01', p.id) == null)
            .first;
        game = PublicDemoSalesDecisions.propose(
          game,
          engineerId: 'eng-01',
          projectId: project.id,
        ).aggregate;
        final before = game.enterpriseValue.monthlyWaitingCost;
        for (final type in PublicDemoInterviewType.values) {
          game = game.recordEngineerInterviewResult(
            engineerId: 'eng-01',
            type: type,
          );
        }
        game = game.recordOrder('eng-01');
        final stage = game.workflow.engineers.first.stage;
        if (stage != PublicDemoSalesStage.ordered) continue;
        expect(
          game.enterpriseValue.monthlyWaitingCost,
          lessThan(before),
          reason: 'seed $seed',
        );
        checked++;
      }
      expect(checked, greaterThan(0));
    });

    testWidgets('会計タブに純資金の内訳が出る（360×800）', (tester) async {
      final board = boards.firstWhere(
        (a) => a.state.month == 9 && a.enterpriseValue.retentionDiscount > 0,
      );
      await _pump(tester, board);
      await tester.tap(find.byKey(PublicDemoTab.accounting.navKey));
      await tester.pumpAndSettle();
      await openPublicDemoValueDetail(tester);
      final text = tester.widget<Text>(
        find.byKey(const Key('public-demo-accounting-net-cash')),
      );
      expect(text.data, contains('現金'));
      expect(text.data, contains('+売掛金'));
      expect(text.data, contains('−借入残'));
      expect(tester.takeException(), isNull);
    });
  });

  group('3. 見送りのあと', () {
    PublicDemoAggregate rejected() {
      for (var seed = 0; seed < 200; seed++) {
        var game = PublicDemoAggregate.initial(runSeed: seed);
        final project = game
            .projectCandidatesForMonth(4)
            .where((p) => game.proposalBlockReason('eng-01', p.id) == null)
            .first;
        game = PublicDemoSalesDecisions.propose(
          game,
          engineerId: 'eng-01',
          projectId: project.id,
        ).aggregate;
        for (final type in PublicDemoInterviewType.values) {
          game = game.recordEngineerInterviewResult(
            engineerId: 'eng-01',
            type: type,
          );
        }
        if (game.workflow.engineers.first.stage ==
            PublicDemoSalesStage.clientInterviewFailed) {
          return game;
        }
      }
      throw StateError('客先で見送られる種が見つからない');
    }

    test('再営業の紹介で、客先で見送られた案件は出さない', () {
      final game = rejected();
      final failed = game.clientBook.failedProjects.keys.single;
      final next = game.beginSelling('eng-01');
      expect(next.matchingProposalFor('eng-01'), isNull);
      expect(next.introduceProject('eng-01').matchingProposalFor('eng-01'), isNull);
      expect(next.proposalBlockReason('eng-01', failed), isNotNull);
    });

    testWidgets('ガイドバーのタップは移動だけで、ゲームを進めない', (tester) async {
      var checked = 0;
      final failed = rejected();
      final candidates = [
        failed,
        failed.beginSelling('eng-01'),
        ...boards.where((a) => a.state.month == 8).take(3),
      ];
      for (final game in candidates) {
        final service = await _pump(tester, game);
        final go = find.byKey(const Key('public-demo-hiyori-go'));
        if (go.evaluate().isEmpty) continue;
        final saves = service.saved.length;
        await tester.tap(find.byKey(const Key('public-demo-hiyori-text')));
        await tester.pumpAndSettle();
        expect(service.saved.length, saves, reason: 'タップだけで保存されない');
        expect(tester.takeException(), isNull);
        checked++;
      }
      expect(checked, greaterThan(0));
    });
  });
}
