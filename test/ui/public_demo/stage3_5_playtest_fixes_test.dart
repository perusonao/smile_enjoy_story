// 第3.5段階プレイ検証の指摘（小さい修正の束）の表示側テスト.
//
// - 指摘4: 「次にやること」カードは本体のタップでも動く／ホーム中央に
//   「みんなの様子」.
// - 指摘5: 昇給相談・フォロー面談は判断シートの選択肢で出す.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_founder_follow_up.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_month_guard.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_decision_specs.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_month_guard_warning_dialog.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_sales_rep_test_helpers.dart';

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

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(PublicDemoAggregate.initial(runSeed: 7)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('指摘4: ホーム', () {
    testWidgets('「次にやること」はカード本体のタップでも営業タブへ移る', (tester) async {
      await _pump(tester);
      final body = find.byKey(const Key('public-demo-next-action-card-tap'));
      expect(body, findsOneWidget);
      // ボタンではなく、カードの左上（顔と見出しの辺り）を押す.
      await tester.tapAt(tester.getTopLeft(body) + const Offset(80, 12));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-sales-top')), findsOneWidget);
    });

    testWidgets('カード本体のタップを足しても、見出しとボタンは別々に読み上げられる', (tester) async {
      // ブラウザのE2E（smoke-e2e）は見出しの文字とボタン名で探す。カード全体が
      // 1つのボタンにまとまると、どちらも見つからなくなる.
      final handle = tester.ensureSemantics();
      await _pump(tester);
      final title = find.text('待機中の佐藤 健を案件に提案する');
      expect(title, findsOneWidget);
      expect(tester.getSemantics(title).label, '待機中の佐藤 健を案件に提案する');
      expect(
        find.bySemanticsLabel(RegExp(r'^案件に提案する$')),
        findsOneWidget,
      );
      handle.dispose();
    });

    testWidgets('中央はオフィスの絵で、机に社員の顔（状態は顔の縁の色）を並べる', (tester) async {
      // 序盤の選択肢を絞る（Owner決定 2026-12-16）: ホームはオフィスの絵が主役.
      await _pump(tester);
      expect(
        find.byKey(const Key('public-demo-office-picture')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-office-face-eng-01')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-office-face-eng-02')),
        findsOneWidget,
      );
      // オフィス4段階（Owner決定 2026-12-16）: 名札は姓だけ、状態は顔の縁の色.
      expect(find.text('佐藤'), findsWidgets);
      expect(find.text('待機'), findsNothing);
      expect(
        find.byKey(const Key('public-demo-office-stage')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('指摘5: 判断シートへの統一', () {
    const applicant = PublicDemoApplicant(
      id: 'hire-01',
      name: '田中 翔',
      resumeSummary: 'Java 3年',
      interviewScore: 70,
      acceptanceScore: 70,
      salesSkillFit: 70,
      requestedMonthlySalary: 320000,
      acceptedMonthlySalary: 300000,
    );

    test('昇給相談: 3つの選択肢が元の決定に戻り、据え置きは「見送り」扱い', () {
      final spec = PublicDemoRaiseSheet.spec(applicant);
      expect(spec.options, hasLength(3));
      for (final decision in PublicDemoRaiseDecision.values) {
        expect(
          PublicDemoRaiseSheet.decisionFor(
            PublicDemoRaiseSheet.optionId(decision),
          ),
          decision,
        );
      }
      final hold = spec.options.singleWhere(
        (o) =>
            o.id == PublicDemoRaiseSheet.optionId(PublicDemoRaiseDecision.hold),
      );
      expect(hold.pass, isTrue);
      expect(hold.cost, '月給そのまま');
      // 成功率の運はないので丸は出さない.
      expect(spec.options.every((o) => o.chance == null), isTrue);
      expect(PublicDemoRaiseSheet.decisionFor(null), isNull);
    });

    test('フォロー面談: 現金が足りないと「支援に投資する」は理由付きで選べない', () {
      final engineer = PublicDemoAggregate.initial(
        runSeed: 7,
      ).availableEngineersForMatching.first;
      final poor = PublicDemoFollowUpSheet.spec(
        engineer,
        canAffordInvestSupport: false,
      );
      final invest = poor.options.singleWhere(
        (o) =>
            o.id ==
            PublicDemoFollowUpSheet.optionId(
              PublicDemoFounderFollowUpDecision.investSupport,
            ),
      );
      expect(invest.disabledReason, startsWith('現金が足りません'));
      final rich = PublicDemoFollowUpSheet.spec(
        engineer,
        canAffordInvestSupport: true,
      );
      expect(rich.options.every((o) => o.disabledReason == null), isTrue);
      for (final decision in PublicDemoFounderFollowUpDecision.values) {
        expect(
          PublicDemoFollowUpSheet.decisionFor(
            PublicDemoFollowUpSheet.optionId(decision),
          ),
          decision,
        );
      }
    });
  });

  group('Owner指摘: 判断シートの文言とラベル', () {
    final game = PublicDemoAggregate.initial(runSeed: 7);

    test('営業担当がいない間は「営業の見方」を出さない', () {
      expect(PublicDemoDecisions.salesVoiceNameFor(game), isNull);
      final project = PublicDemoProjectCardData.ofMonth(game).first;
      final spec = PublicDemoSalesDecisions.specFor(
        game,
        PublicDemoSalesDecisions.projectDecision(game, project.projectId),
      )!;
      expect(spec.salesVoiceName, isNull);
      // 見送りは対象を明記する.
      expect(spec.options.map((o) => o.label), contains('この案件は今月見送る'));
    });

    test('待機の人ごとに、出せるか・出せない理由を返す', () {
      final sato = PublicDemoSalesDecisions.waitingNote(game, 'eng-01')!;
      final suzuki = PublicDemoSalesDecisions.waitingNote(game, 'eng-02')!;
      expect(sato.ok, isTrue);
      expect(sato.text, startsWith('提案できる案件'));
      // 序盤の選択肢を絞る（Owner決定 2026-12-16）: 4月は佐藤だけが提案できる.
      expect(suzuki.ok, isFalse);
      expect(suzuki.text, '佐藤健が参画すると提案できる');
    });

    test('案件カードは客先名を持ち、同名案件を見分けられる', () {
      final cards = PublicDemoProjectCardData.ofMonth(game);
      expect(cards.every((c) => c.clientName.isNotEmpty), isTrue);
    });
  });

  group('Owner指摘（まとめて）', () {
    final game = PublicDemoAggregate.initial(runSeed: 7);

    // 2026-12-17: 営業担当は初月から雇えない。募集が開いた後の求人で来た
    // 営業の応募者を、面接 → 採用の提示（成功率つき）で雇う.
    final may = game.closeApril(
      monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
    );

    test('営業担当の採用: 4月は出ない。応募者の顔と名前、面接は行動1', () {
      expect(
        PublicDemoDecisions.of(
          game,
        ).where((d) => d.kind == PublicDemoDecisionKind.salesRep),
        isEmpty,
      );
      final applied = withSalesApplicant(may);
      final decision = PublicDemoDecisions.of(
        applied,
      ).singleWhere((d) => d.kind == PublicDemoDecisionKind.salesRep);
      expect(decision.personId, PublicDemoSalesRep.personId);
      expect(decision.title, contains('早川 誠'));
      final spec = PublicDemoDecisions.specFor(applied, decision);
      expect(spec.situation, contains('履歴書'));
      final interview = spec.options.singleWhere((o) => o.id == 'interview');
      expect(interview.cost, '行動1');
    });

    test('営業担当の採用: 面接の後、月給22万円固定（歩合なし）で成功率つきの提示', () {
      final interviewed = withSalesApplicant(may, interviewed: true);
      final decision = PublicDemoDecisions.of(
        interviewed,
      ).singleWhere((d) => d.kind == PublicDemoDecisionKind.salesRep);
      final spec = PublicDemoDecisions.specFor(interviewed, decision);
      expect(spec.hiyoriOpinion, contains('月給22万円固定（歩合なし）'));
      final hire = spec.options.singleWhere((o) => o.id == 'hire-rep');
      expect(hire.personId, PublicDemoSalesRep.personId);
      expect(hire.label, contains('早川 誠'));
      expect(hire.chance, isNotNull);
      expect(hire.chanceNote, '${interviewed.salesOfferChance}%');
    });

    test('未決定は何が残っているかを短い名前で言える', () {
      final labels = {
        for (final d in PublicDemoDecisions.of(withSalesApplicant(may)))
          if (d.listed) d.kind.shortLabel,
      };
      expect(labels, contains('営業担当の採用'));
      expect(labels.every((l) => l.isNotEmpty), isTrue);
    });

    test('未対応タスクの確認は判断シート（成功率の円なし）', () {
      final spec = PublicDemoMonthGuardWarningDialog.specFor(const [
        PublicDemoMonthGuardItem(
          id: 'x',
          level: PublicDemoMonthGuardLevel.recommended,
          message: '佐藤 健のスキルシートを確認 が未対応です。',
        ),
      ]);
      expect(spec.situation, contains('が未対応です'));
      expect(spec.options.map((o) => o.id), [
        PublicDemoMonthGuardWarningDialog.reviewId,
        PublicDemoMonthGuardWarningDialog.proceedId,
      ]);
      expect(spec.options.every((o) => o.chance == null), isTrue);
    });

    testWidgets('ホームは何が未決定かを書き、未決定の確認は判断シートで出す', (tester) async {
      await _pump(tester);
      final warning = tester.widget<Text>(
        find.byKey(const Key('public-demo-undecided-warning')),
      );
      expect(warning.data, startsWith('未決定（'));
      expect(warning.data, contains('案件への提案'));
      await tester.tap(
        find.byKey(const Key('public-demo-monthly-primary-cta')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-month-guard-warning-dialog')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-decision-sheet-month-guard')),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);
      await tester.tap(
        find.byKey(const Key('public-demo-decision-option-month-guard-review')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-month-guard-warning-dialog')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('営業タブの進行中: 参画中の人は1行にまとめ、営業中の行を押し出さない', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      const rows = [
        PublicDemoSalesRow(
          personId: 'eng-03',
          name: '黒田 翔',
          phase: PublicDemoSalesPhase.proposing,
        ),
        PublicDemoSalesRow(
          personId: 'eng-04',
          name: '山田 花',
          phase: PublicDemoSalesPhase.clientInterview,
        ),
        PublicDemoSalesRow(
          personId: 'eng-01',
          name: '佐藤 健',
          phase: PublicDemoSalesPhase.working,
        ),
        PublicDemoSalesRow(
          personId: 'eng-02',
          name: '鈴木 葵',
          phase: PublicDemoSalesPhase.working,
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: const Scaffold(body: PublicDemoSalesPipeline(rows: rows)),
        ),
      );
      expect(
        find.byKey(const Key('public-demo-sales-phase-working')),
        findsOneWidget,
      );
      expect(find.text('参画中'), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-sales-phase-proposing-eng-03')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
