// 長期テストプレイ指摘修正の回帰テスト（360×800 スクロールなしを含む）.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_office.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_queue.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_office_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_opening_context_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_year_end_display_data.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_year_end_result_card.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;

  @override
  Future<bool> clear() async => true;
}

const _size = Size(360, 800);

Future<void> _pump(
  WidgetTester tester,
  PublicDemoAggregate game, {
  _MemorySaveService? save,
}) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: save ?? _MemorySaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectNoVerticalScroll(WidgetTester tester, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
  for (final element in find.byType(Scrollable).evaluate()) {
    final state = (element as StatefulElement).state as ScrollableState;
    final pos = state.position;
    if (pos.axis != Axis.vertical || !pos.hasContentDimensions) continue;
    expect(pos.maxScrollExtent, 0, reason: reason);
  }
}

/// 採用予定者（入社前）を含めてワンルーム 5/5 満員かつ未面接応募者が1名いる盤面.
PublicDemoAggregate _fullOfficeWithApplicantBoard() {
  for (var seed = 0; seed < 80; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found != null ||
            !a.recruitmentUnlocked ||
            a.state.salesRemaining < 2 ||
            a.officeStage != PublicDemoOfficeStage.oneRoom) {
          return;
        }
        final recruited = a
            .recruit(PublicDemoRecruitmentMedium.engineer)
            .aggregate;
        if (recruited == null) return;
        final waiting = recruited.workflow.applicants
            .where(
              (x) =>
                  !x.hasBeenInterviewed &&
                  x.stage != PublicDemoApplicantStage.rejected &&
                  !x.hasJoined,
            )
            .toList();
        if (waiting.isEmpty) return;
        // 満員（5/5）を再現するため、不足分を「入社予定（offerAccepted）」で補う.
        final json =
            (jsonDecode(jsonEncode(recruited.toJson())) as Map)
                .cast<String, dynamic>();
        final wf = (json['workflow'] as Map).cast<String, dynamic>();
        final applicants = [
          for (final item in (wf['applicants'] as List))
            (item as Map).cast<String, dynamic>(),
        ];
        final missing = 5 - recruited.officeHeadcount;
        final template = applicants.firstWhere(
          (item) => item['id'] == waiting.first.id,
        );
        for (var i = 0; i < missing; i++) {
          applicants.add({
            ...template,
            'id': 'prejoin-$i',
            'name': '入社 予定$i',
            'stage': PublicDemoApplicantStage.offerAccepted.name,
            'hasJoined': false,
          });
        }
        wf['applicants'] = applicants;
        json['workflow'] = wf;
        final built = PublicDemoAggregate.fromJson(json);
        if (built.officeIsFull) {
          found = built;
        }
      },
    );
    if (found != null) return found!;
  }
  fail('満員かつ未面接応募者がいる盤面を作れない');
}

void main() {
  // 体験版を年度末以降も続けるテストプレイ版（SES_TRIAL_UNLIMITED_YEARS=true）の
  // 動きを確かめる. 既定（リリース）は体験版1年.
  setUp(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = true);
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  setUp(() => PublicDemoStage4Rules.randomEventsEnabled = false);
  tearDown(() => PublicDemoStage4Rules.randomEventsEnabled = true);

  group('項目1: 採用前のオフィス満員チェックと人数カウント統一', () {
    testWidgets('採用予定者込みで満員なら面接前に警告し、同じ画面に「移転先を選ぶ」導線を出す', (tester) async {
      final board = _fullOfficeWithApplicantBoard();
      expect(board.officeHeadcount, 5);
      expect(board.officeBreakdown.total, 5);
      expect(board.officeIsFull, isTrue);
      final applicant = board.workflow.applicants.firstWhere(
        (a) =>
            !a.hasBeenInterviewed &&
            !a.hasJoined &&
            !PublicDemoOffice.isCommitted(a) &&
            a.stage != PublicDemoApplicantStage.rejected,
      );

      await _pump(tester, board);
      // HOME のオフィス札と breakdown の人数が一致している.
      expect(board.officeBreakdown.joining, greaterThan(0));
      expect(
        find.text(
          'ワンルーム ${board.officeHeadcount}/5人'
          '（入社予定${board.officeBreakdown.joining}含む）',
        ),
        findsOneWidget,
      );
      // 入社予定の人は、絵の名札でも分かる.
      expect(find.text('入社予定'), findsNWidgets(board.officeBreakdown.joining));

      // 社員タブでも同じ人数表示＋応募者欄に「移転先を選ぶ」が出る（360×800 スクロールなし）.
      await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-people-move-office')),
        findsOneWidget,
      );
      _expectNoVerticalScroll(tester, '満員時の社員タブ');

      // 履歴書シートを開くと満員警告＋「移転先を選ぶ」が同じ画面に出て、面接ボタンは無効.
      await tester.tap(
        find.byKey(Key('public-demo-candidate-card-${applicant.id}')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-resume-office-full-warning')),
        findsOneWidget,
      );
      expect(
        find.textContaining(PublicDemoOfficeDecisions.breakdownLabel(board)),
        findsWidgets,
      );
      expect(
        find.byKey(const Key('public-demo-resume-move-office')),
        findsOneWidget,
      );
      final interviewBtn = tester.widget<FilledButton>(
        find.byKey(Key('public-demo-resume-interview-${applicant.id}')),
      );
      expect(interviewBtn.onPressed, isNull);

      // 同じ画面の「移転先を選ぶ」から移転シートへ進める.
      await tester.tap(find.byKey(const Key('public-demo-resume-move-office')));
      await tester.pumpAndSettle();
      expect(find.text('オフィスを移転するか'), findsOneWidget);
      await tester.tap(find.text('今は移転しない'));
      await tester.pumpAndSettle();

      // 面接ボタン（判断シート）でも満員警告＋「移転先を選ぶ」が同じ画面に出る.
      final pending = PublicDemoDecisions.of(board).firstWhere(
        (d) =>
            d.kind == PublicDemoDecisionKind.candidateInterview &&
            d.applicantId == applicant.id,
      );
      final spec = PublicDemoDecisions.specFor(board, pending);
      expect(spec.situation, contains('5/5人'));
      expect(spec.situation, contains(PublicDemoOfficeDecisions.breakdownLabel(board)));
      expect(
        spec.options.firstWhere((o) => o.id == 'interview').disabledReason,
        isNotNull,
      );
      expect(spec.options.any((o) => o.id == 'move-office'), isTrue);
    });
  });

  group('項目2: 倒産後の画面は倒産カードのみ残し他導線を消す', () {
    testWidgets('提案中の社員がいても倒産後はミッション・判断・月進め・オフィスを出さない（360×800）', (
      tester,
    ) async {
      // 提案中（上位会社面談待ち）の社員が残った状態で倒産したセーブを作る.
      final initial = PublicDemoAggregate.initial(runSeed: 9);
      final proposed = PublicDemoSalesDecisions.propose(
        initial,
        engineerId: 'eng-01',
        projectId: initial.projectCandidatesForMonth(4).first.id,
      ).aggregate;
      final json = (jsonDecode(jsonEncode(proposed.toJson())) as Map)
          .cast<String, dynamic>();
      final state = (json['state'] as Map).cast<String, dynamic>();
      state['month'] = 10;
      state['cash'] = -700000;
      state['financialStatus'] = 'bankruptcy';
      json['state'] = state;
      final bankrupt = PublicDemoAggregate.fromJson(json);
      expect(bankrupt.state.isFinanciallyTerminal, isTrue);

      await _pump(tester, bankrupt);
      expect(
        find.byKey(const Key('public-demo-bankruptcy-card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-restart-button')),
        findsOneWidget,
      );
      // 案件ミッション・判断・オフィス・ニュース・月進め・ひより行がすべて消えている.
      expect(find.byKey(const Key('public-demo-next-action')), findsNothing);
      expect(
        find.byKey(const Key('public-demo-next-action-none')),
        findsNothing,
      );
      expect(find.byKey(const Key('public-demo-more-decisions')), findsNothing);
      expect(find.byKey(const Key('public-demo-office-stage')), findsNothing);
      expect(
        find.byKey(const Key('public-demo-monthly-primary-cta')),
        findsNothing,
      );
      expect(find.byKey(const Key('public-demo-hiyori-line')), findsNothing);
      expect(find.textContaining('上位会社面談'), findsNothing);
      _expectNoVerticalScroll(tester, '倒産後のホーム画面');
    });
  });

  group('項目3: 判断キューの整理（重要度順・件数表示・一覧・任意まとめ見送り）', () {
    test('期限つき契約更新 → 必須 → 重要 → 任意の順に並び、強制・期限は任意見送り対象にならない', () {
      const renewal = PublicDemoPendingDecision(
        id: 'renewal-eng-01',
        kind: PublicDemoDecisionKind.renewal,
        title: '佐藤の契約更新',
        detail: '今月末で期限',
        costLabel: 'なし',
        importance: 30,
      );
      const forced = PublicDemoPendingDecision(
        id: 'return-day-monthly',
        kind: PublicDemoDecisionKind.returnDay,
        title: '今月の帰社日を決める',
        detail: '必須',
        costLabel: 'なし',
        importance: 25,
      );
      const important = PublicDemoPendingDecision(
        id: 'warning-eng-02',
        kind: PublicDemoDecisionKind.departureWarning,
        title: '鈴木の様子',
        detail: '退職予兆',
        costLabel: '行動1',
        importance: 20,
      );
      const optionalA = PublicDemoPendingDecision(
        id: 'recruit',
        kind: PublicDemoDecisionKind.recruit,
        title: '求人を出すか',
        detail: '任意',
        costLabel: '10万円',
        importance: 45,
      );
      const optionalB = PublicDemoPendingDecision(
        id: 'contact-c1',
        kind: PublicDemoDecisionKind.contact,
        title: '客先担当を接待する',
        detail: '任意',
        costLabel: '行動1',
        importance: 70,
      );

      final ordered = publicDemoDecisionQueue([
        optionalB,
        important,
        optionalA,
        forced,
        renewal,
      ]);
      expect(
        ordered.map((d) => d.id).toList(),
        ['renewal-eng-01', 'return-day-monthly', 'warning-eng-02', 'recruit', 'contact-c1'],
      );
      expect(publicDemoDecisionTierOf(renewal), PublicDemoDecisionTier.deadline);
      expect(publicDemoDecisionTierOf(forced), PublicDemoDecisionTier.required);
      expect(publicDemoDecisionTierOf(important), PublicDemoDecisionTier.important);
      expect(publicDemoDecisionTierOf(optionalA), PublicDemoDecisionTier.optional);
      expect(publicDemoIsUrgentDecision(renewal), isTrue);
      expect(publicDemoIsUrgentDecision(forced), isTrue);
      expect(publicDemoIsUrgentDecision(optionalA), isFalse);
    });

    testWidgets('判断が積み上がった月で区分バッジ・一覧・任意まとめ見送りが動作し360×800に収まる', (
      tester,
    ) async {
      PublicDemoAggregate? month11;
      PublicDemoStrategyBot.run(
        1,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: (a) {
          if (a.state.month == 11) month11 ??= a;
        },
      );
      final board = month11!;
      await _pump(tester, board);

      // ホームの件数表示が内訳つきで表示され、「決めるを決めて」の重複がない.
      final labelWidget = tester.widget<Text>(
        find.byKey(const Key('public-demo-decisions-label')),
      );
      expect(labelWidget.data, '今月の必須');
      final warningFinder = find.byKey(
        const Key('public-demo-undecided-warning'),
      );
      if (warningFinder.evaluate().isNotEmpty) {
        final warningText = tester.widget<Text>(warningFinder).data ?? '';
        expect(warningText, isNot(contains('決めるを決め')));
      }

      // キューを開くと区分バッジと「一覧」ボタンが出る.
      await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-queue-tier')), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-queue-open-list')),
        findsOneWidget,
      );
      // 「一覧」を押すと一覧シートが開く.
      await tester.tap(find.byKey(const Key('public-demo-queue-open-list')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-pending-sheet')), findsOneWidget);
    });
  });

  group('項目4: ガイドの提案前チェック（満員取引先・低成功率を促さない）', () {
    test('参画上限満員・低成功率（△）案件は推奨対象にならず、ガイドが提案を促し続けない', () {
      // 満員取引先や低成功率（outlook == low）の案件がある盤面を探索.
      PublicDemoAggregate? found;
      String? lowEngineerId;
      String? lowProjectId;
      for (var seed = 0; seed < 80 && found == null; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: (a) {
            if (found != null) return;
            for (final eng in PublicDemoSalesDecisions.idleEngineers(a)) {
              for (final c in a.projectCandidatesForMonth(a.state.month)) {
                final blocked = a.proposalBlockReason(eng.id, c.id) != null;
                final fit = a.offerFitFor(eng.id, c.id);
                if (!blocked &&
                    fit != null &&
                    fit.outlook == PublicDemoOfferOutlook.low) {
                  found = a;
                  lowEngineerId = eng.id;
                  lowProjectId = c.id;
                  return;
                }
              }
            }
          },
        );
      }
      expect(found, isNotNull);
      final board = found!;
      final engId = lowEngineerId!;
      final projId = lowProjectId!;

      // 低成功率案件は isProjectRecommendedFor が false.
      expect(
        PublicDemoSalesDecisions.isProjectRecommendedFor(board, engId, projId),
        isFalse,
      );
      // 仮に低成功率案件の placeIdle 判断が渡されても isActionable は false.
      final fakeLowPlace = PublicDemoPendingDecision(
        id: 'place-$engId',
        kind: PublicDemoDecisionKind.placeIdle,
        title: '待機中の社員を案件に提案する',
        detail: '低成功率',
        costLabel: '行動1',
        importance: 15,
        engineerId: engId,
        projectId: projId,
      );
      expect(PublicDemoGuide.isActionable(board, fakeLowPlace), isFalse);
      // ガイドのヒントがこの実行不可な提案を指さない.
      final hint = PublicDemoGuide.hintFor(
        board,
        listed: [fakeLowPlace],
        mission: PublicDemoMonthMission.of(board, [fakeLowPlace]),
      );
      expect(hint?.decisionId, isNot('place-$engId'));
    });

    test('オフィス満員のときはガイドが採用面接を促さない', () {
      final full = _fullOfficeWithApplicantBoard();
      final interview = PublicDemoDecisions.of(full).firstWhere(
        (d) => d.kind == PublicDemoDecisionKind.candidateInterview,
      );
      expect(PublicDemoGuide.isActionable(full, interview), isFalse);
      final listed = [
        for (final d in PublicDemoDecisions.of(full))
          if (d.listed) d,
      ];
      final hint = PublicDemoGuide.hintFor(
        full,
        listed: listed,
        mission: PublicDemoMonthMission.of(full, listed),
      );
      expect(hint?.decisionId, isNot(interview.id));
    });
  });

  group('項目5: 年度結果の表示修正（▼−二重表記・社員数統一・新規開始表現）', () {
    testWidgets('赤字でも「▼123万円」と二重表記にならず、社員数が社員タブと一致し、新規開始が明確（360×800）', (
      tester,
    ) async {
      tester.view.physicalSize = _size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const data = PublicDemoYearEndDisplayData(
        startingCash: 4000000,
        finalCash: 2770000, // delta = -1,230,000 (-123万円)
        finalEmployeeCount: 2,
        finalAdminCount: 1,
        annualHireCount: 0,
        finalParticipatingCount: 2,
        finalWaitingCount: 0,
        founderGrowth: [],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: Scaffold(
            body: PublicDemoYearEndPager(
              data: data,
              onReplay: () {},
              onNextTerm: () {},
              nextTermLabel: '3年プレイ',
              termNumber: 3,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 2ページ目（資金と人員）へ移動.
      await tester.tap(find.byKey(const Key('public-demo-year-end-page-next')));
      await tester.pumpAndSettle();
      final deltaText = tester
          .widget<Text>(find.byKey(const Key('public-demo-year-end-cash-delta')))
          .data!;
      expect(deltaText, contains('−123万円'));
      expect(deltaText, isNot(contains('▼−')));
      expect(deltaText, isNot(contains('▼-')));
      // 社員数はエンジニア2名（参画2＋待機0と一致）.
      expect(find.text('2名'), findsNWidgets(2)); // 社員2名・参画2名

      // 4ページ目（ボタン確認）へ移動.
      await tester.tap(find.byKey(const Key('public-demo-year-end-page-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('public-demo-year-end-page-next')));
      await tester.pumpAndSettle();
      expect(find.textContaining('新しい会社を最初から始める'), findsOneWidget);
      expect(find.textContaining('第4期'), findsNothing);
      expect(find.textContaining('引き継ぎなし'), findsOneWidget);
      _expectNoVerticalScroll(tester, '年度結果ページ送り');
    });
  });

  group('項目6: 開始画面の明示とテスト版の年数上限解除（5年・10年まで継続可）', () {
    testWidgets('開始画面で「テスト版のため年数制限なし」と終了条件が明示され360×800にスクロールなしで収まる', (
      tester,
    ) async {
      tester.view.physicalSize = _size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: PublicDemoOpeningContextScreen(
            startingCash: PublicDemoState.aprilStart().cash,
            monthlyFixedCost: PublicDemoSalary.baselineMonthlyExpenses,
            founders: [
              for (final e in publicDemoInitialEngineers)
                PublicDemoOpeningFounder(
                  id: e.id,
                  name: e.name,
                  summary: e.summary,
                ),
            ],
            onStart: () {},
            guideEnabled: true,
            onGuideChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('public-demo-opening-play-rules')),
        findsOneWidget,
      );
      expect(find.textContaining('テスト版のため年数制限なし'), findsOneWidget);
      expect(find.textContaining('倒産'), findsOneWidget);
      expect(find.byType(Scrollable), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('リリース切り替えフラグが false のとき開始画面も「体験版は1年経営」に切り替わる', (
      tester,
    ) async {
      addTearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);
      PublicDemoPlayMode.trialUnlimitedYearsForTesting = false;
      tester.view.physicalSize = _size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: PublicDemoOpeningContextScreen(
            startingCash: PublicDemoState.aprilStart().cash,
            monthlyFixedCost: PublicDemoSalary.baselineMonthlyExpenses,
            founders: [
              for (final e in publicDemoInitialEngineers)
                PublicDemoOpeningFounder(
                  id: e.id,
                  name: e.name,
                  summary: e.summary,
                ),
            ],
            onStart: () {},
            guideEnabled: true,
            onGuideChanged: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('体験版は1年経営'), findsOneWidget);
      expect(find.textContaining('倒産'), findsOneWidget);
      expect(find.byType(Scrollable), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
