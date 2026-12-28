// テストプレイ朝の回（2026-12-25）高優先度3: 入社前提案の連続ボタン.
// - ミッションの入口は1つ（段階ごとにラベルだけ変わる連続ボタンにしない）
// - 判断シートに「行動を1回使います」と合格点が出る
// - 「見送る」を選んだ月はミッションに出さない
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_hiyori_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import 'queue_test_helpers.dart';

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

/// 5月に、内定承諾済みで入社前の営業に進める人が1人いる盤面.
PublicDemoAggregate _mayWithAcceptedApplicant({int runSeed = 4}) {
  var aggregate = PublicDemoAggregate.initial(
    runSeed: runSeed,
  ).closeApril(monthlyExpenses: 800000);
  aggregate = aggregate.recruit(PublicDemoRecruitmentMedium.free).aggregate!;
  final id = aggregate.workflow.applicants.first.id;
  aggregate = aggregate.completeInterview(id).aggregate;
  final interviewed = aggregate.workflow.applicants.firstWhere(
    (a) => a.id == id,
  );
  final offer = PublicDemoSalaryOfferEvaluator.evaluate(
    applicant: interviewed,
    offeredMonthlySalary: interviewed.requestedMonthlySalary,
  );
  return aggregate.acceptOffer(
    applicantId: id,
    offer: offer,
    fiscalCloseId: PublicDemoFiscalCloseId.forMonth(aggregate.state.month),
  );
}

void main() {
  test('入社前営業の合格点は上位会社面談・客先面談で1つの値', () {
    var aggregate = _mayWithAcceptedApplicant();
    final id = aggregate.workflow.applicants.first.id;
    final fit = aggregate.workflow.applicants.first.salesSkillFit;
    aggregate = aggregate
        .beginPreEntrySkillSheet(id)
        .beginPreEntrySelling(id)
        .introducePreEntryProject(id)
        .recordPreEntryPartnerInterviewResult(id);
    final stage = aggregate.workflow.applicants
        .firstWhere((a) => a.id == id)
        .stage;
    expect(
      stage == PublicDemoApplicantStage.preEntryPartnerPassed,
      fit >= PublicDemoWorkflowState.preEntryPassScore,
    );
    if (stage == PublicDemoApplicantStage.preEntryPartnerPassed) {
      aggregate = aggregate.recordPreEntryClientInterviewResult(id);
      expect(
        aggregate.workflow.applicants.firstWhere((a) => a.id == id).stage,
        PublicDemoApplicantStage.preEntryClientPassed,
      );
    }
  });

  PublicDemoPendingDecision? preEntryDecision(
    PublicDemoAggregate aggregate, {
    Set<String> dismissed = const {},
  }) => PublicDemoDecisions.of(
    aggregate,
    dismissed: dismissed,
  ).where((d) => d.kind == PublicDemoDecisionKind.preEntrySales).firstOrNull;

  test('入社前提案は判断シート1つ。行動を1回使う確認と合格点が出て、見送った月は出ない', () {
    final aggregate = _mayWithAcceptedApplicant();
    final decision = preEntryDecision(aggregate);
    expect(decision, isNotNull);
    expect(decision!.costLabel, '行動1');
    final spec = PublicDemoDecisions.specFor(aggregate, decision);
    final projects = spec.options
        .where((o) => o.id.startsWith('project:'))
        .toList();
    expect(projects, isNotEmpty);
    for (final option in projects) {
      expect(option.cost, '行動を1回使います');
      expect(
        option.chanceReason,
        contains('合格${PublicDemoWorkflowState.preEntryPassScore}点'),
      );
    }
    // 見送った月は、判断待ち（ミッションの元）に出ない.
    expect(preEntryDecision(aggregate, dismissed: {decision.id}), isNull);
    // 見送っても行動は使わない.
    final result = PublicDemoDecisions.apply(aggregate, decision, 'skip');
    expect(
      result.aggregate.state.salesRemaining,
      aggregate.state.salesRemaining,
    );
  });

  testWidgets('入社前の提案シートは 360×800 に収まる', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final aggregate = _mayWithAcceptedApplicant();
    final spec = PublicDemoDecisions.specFor(
      aggregate,
      preEntryDecision(aggregate)!,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPublicDemoDecisionSheet(context, spec),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('行動を1回使います'), findsWidgets);
    expect(find.textContaining('合格65点'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('入社前提案の受注は、取引先・案件・単価を省略せず通知に出す', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    // 入社前の面談に通る応募者の盤面を使う.
    final board = [for (var seed = 0; seed < 100; seed++) seed]
        .map((seed) => _mayWithAcceptedApplicant(runSeed: seed))
        .firstWhere((a) {
          final first = a.workflow.applicants.first;
          return first.stage == PublicDemoApplicantStage.offerAccepted &&
              first.canEnterPreJoinSales &&
              first.salesSkillFit >= PublicDemoWorkflowState.preEntryPassScore;
        });
    final save = _MemorySaveService(board);
    final applicant = save.aggregate.workflow.applicants.first;
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(saveService: save),
      ),
    );
    await tester.pumpAndSettle();
    await openQueuedDecision(
      tester,
      title: preEntryDecision(save.aggregate)!.title,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .byWidgetPredicate(
            (w) => '${w.key}'.contains('public-demo-decision-option-project:'),
          )
          .first,
    );
    await tester.pumpAndSettle();

    // 取引先・案件・単価（2026-12-27）に、粗利（2026-12-28）が続く.
    final line = save.aggregate.preEntryOrderLine(applicant.id);
    expect(line, isNotNull);
    final detail = find.byKey(const Key('public-demo-outcome-detail'));
    expect(tester.widget<Text>(detail).data, startsWith('$line\n'));
    expect(tester.widget<Text>(detail).data, contains('粗利'));
    expect(tester.takeException(), isNull);
  });

  test('ひよりの進路シートの月給は、会計・社員タブと同じ正確な額（20.5万円）', () {
    final aggregate = _mayWithAcceptedApplicant();
    final decision = PublicDemoPendingDecision(
      id: PublicDemoHiyoriDecisions.decisionId,
      kind: PublicDemoDecisionKind.hiyoriPath,
      title: 'ひよりの進路',
      detail: '',
      costLabel: 'なし',
      importance: 11,
      personId: 'hiyori',
      buttonLabel: '進路を決める',
      forced: true,
    );
    final spec = PublicDemoHiyoriDecisions.specFor(aggregate, decision);
    final general = spec.options.firstWhere(
      (o) => o.id == '${PublicDemoHiyoriDecisions.optionPrefix}general',
    );
    expect(general.cost, contains('月給20.5万円'));
    expect(general.cost, isNot(contains('21万円')));
  });
}
