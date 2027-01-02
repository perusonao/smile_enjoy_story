// 入社前の提案で案件・単価を選ぶ／赤字の警告／未経験の見込み（2026-12-28）.
import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

/// 5月に内定承諾した人がいる盤面（その月に入社前の提案ができる）。[raise] は
/// 希望より高く提示する分（採用の給与スライダー）.
PublicDemoAggregate? _accepted(int seed, {int raise = 0}) {
  var game = PublicDemoAggregate.initial(
    runSeed: seed,
  ).closeApril(monthlyExpenses: 800000);
  for (final medium in PublicDemoRecruitmentMedium.values.reversed) {
    final recruited = game.recruit(medium).aggregate;
    if (recruited == null) continue;
    for (final candidate in recruited.workflow.applicants) {
      if (!candidate.canEnterPreJoinSales) continue;
      final interviewed = recruited.completeInterview(candidate.id).aggregate;
      final applicant = interviewed.workflow.applicants.firstWhere(
        (a) => a.id == candidate.id,
      );
      final offer = PublicDemoSalaryOfferEvaluator.evaluate(
        applicant: applicant,
        offeredMonthlySalary: applicant.requestedMonthlySalary + raise,
      );
      if (!offer.accepted) continue;
      final accepted = interviewed.acceptOffer(
        applicantId: applicant.id,
        offer: offer,
        fiscalCloseId: PublicDemoFiscalCloseId.forMonth(game.state.month),
      );
      if (accepted.workflow.applicants.any(
        (a) => a.stage == PublicDemoApplicantStage.offerAccepted,
      )) {
        return accepted;
      }
    }
  }
  return null;
}

String _hiredId(PublicDemoAggregate game) => game.workflow.applicants
    .firstWhere((a) => a.stage == PublicDemoApplicantStage.offerAccepted)
    .id;

PublicDemoApplicant _hired(PublicDemoAggregate game, String id) =>
    game.workflow.applicants.firstWhere((a) => a.id == id);

PublicDemoPendingDecision _decision(PublicDemoAggregate game) =>
    PublicDemoDecisions.of(game, dismissed: const {}).firstWhere(
      (d) => d.kind == PublicDemoDecisionKind.preEntrySales,
    );

/// 条件を満たす盤面と案件（なければ失敗）.
(PublicDemoAggregate, String applicantId, PublicDemoPreEntryOffer) _find(
  bool Function(PublicDemoPreEntryOffer) test, {
  int raise = 0,
}) {
  for (var seed = 0; seed < 400; seed++) {
    final game = _accepted(seed, raise: raise);
    if (game == null) continue;
    final id = _hiredId(game);
    for (final (_, offer) in PublicDemoSalesDecisions.preEntryCandidates(
      game,
      id,
    )) {
      if (test(offer)) return (game, id, offer);
    }
  }
  throw StateError('該当する盤面がない');
}

void main() {
  test('案件を選ばない限り進まない（自動で決めない）', () {
    final (game, id, _) = _find((o) => o.passes);
    final decision = _decision(game);
    final spec = PublicDemoDecisions.specFor(game, decision);
    expect(
      spec.options.where((o) => o.id.startsWith('project:')),
      isNotEmpty,
    );
    for (final option in ['attend', 'skip', 'project:unknown']) {
      final after = PublicDemoDecisions.apply(game, decision, option).aggregate;
      expect(_hired(after, id).stage, PublicDemoApplicantStage.offerAccepted);
      expect(after.state.salesRemaining, game.state.salesRemaining);
    }
  });

  test('選んだ案件の単価が、入社後の契約単価になる（セーブを通しても同じ）', () {
    final (game, id, offer) = _find((o) => o.passes);
    final applicant = _hired(game, id);
    expect(
      offer.laborCost,
      PublicDemoSalary.laborCostFor(applicant.acceptedMonthlySalary!),
    );
    final result = PublicDemoDecisions.apply(
      game,
      _decision(game),
      'project:${offer.projectId}',
    );
    var after = result.aggregate;
    expect(
      _hired(after, id).stage,
      PublicDemoApplicantStage.juneOrdered,
    );
    // 確定後も、案件と単価を確かめられる.
    expect(result.outcome!.detail, contains('粗利'));
    expect(after.preEntryOfferFor(id, offer.projectId)!.monthlyRate,
        offer.monthlyRate);
    const codec = PublicDemoSaveCodec();
    after = codec.decode(codec.encode(after))!;
    expect(_hired(after, id).preEntryProjectId, offer.projectId);
    final june = after.closeMay(
      week: 9,
      monthlyExpenses: after.monthEndExpenses,
    );
    final row = june.workflow.assignments.singleWhere(
      (a) => a.engineerId == id,
    );
    expect(row.projectId, offer.projectId);
    expect(row.monthlyRate, offer.monthlyRate);
    expect(codec.decode(codec.encode(june)), isNotNull);
  });

  test('赤字になる案件は、選ぶ前に赤字の警告と金額が出る。黒字には出ない', () {
    expect(
      publicDemoDeficitWarning(monthlyRate: 500000, laborCost: 500000),
      isNull,
    );
    expect(
      publicDemoDeficitWarning(monthlyRate: 450000, laborCost: 517500),
      '赤字：粗利−6.75万円/月（単価45万円＜人件費51.75万円）',
    );
    final (game, id, _) = _find((o) => o.margin < 0, raise: 150000);
    final spec = PublicDemoDecisions.specFor(game, _decision(game));
    for (final option in spec.options.where(
      (o) => o.id.startsWith('project:'),
    )) {
      final offer = game.preEntryOfferFor(id, option.id.substring(8))!;
      expect(option.warning != null, offer.margin < 0, reason: option.label);
    }
  });

  test('取引先の人数枠が埋まっていても、入社前は案件を選べる', () {
    var checked = 0;
    for (var seed = 0; seed < 10; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growth,
        onStep: (game) {
          final waiting = game.workflow.applicants
              .where((a) => a.stage == PublicDemoApplicantStage.offerAccepted)
              .firstOrNull;
          if (waiting == null) return;
          for (final project in game.projectCandidatesForMonth(
            game.state.month,
          )) {
            final parsed = PublicDemoClientBook.parseId(project.id);
            if (parsed == null ||
                parsed.kind == PublicDemoOfferKind.directPrime ||
                game.seatsLeft(project.id) <= 0 ||
                game
                        .clientHeadcount(parsed.clientId, excluding: waiting.id)
                        .length <
                    game.clientCapacity(parsed.clientId)) {
              continue;
            }
            checked++;
            expect(game.preEntryBlockReason(waiting.id, project.id), isNull);
          }
        },
      );
    }
    expect(checked, greaterThan(0));
  });

  test('案件の技術が未経験なら、見込みは「高」にならない', () {
    var checked = 0;
    for (var seed = 0; seed < 200; seed++) {
      final game = _accepted(seed);
      if (game == null) continue;
      final id = _hiredId(game);
      for (final (_, offer) in PublicDemoSalesDecisions.preEntryCandidates(
        game,
        id,
      )) {
        if (!offer.unexperienced) continue;
        checked++;
        expect(
          PublicDemoSalesDecisions.preEntryChance(offer),
          isNot(PublicDemoChance.high),
        );
        // 単価の高い案件は、未経験では合格点に届かない（2027-01-02）.
        expect(
          offer.score,
          offer.blockedByBand
              ? min(offer.rawScore - 10, 64)
              : offer.rawScore - 10,
        );
      }
      final engineers = game.workflow.engineers;
      for (var month = 5; month <= 5; month++) {
        for (final project in game.projectCandidatesForMonth(month)) {
          for (final engineer in engineers) {
            final fit = game.offerFitFor(engineer.id, project.id);
            if (fit == null || fit.hasLanguageExperience) continue;
            checked++;
            expect(fit.chance, lessThan(70));
            expect(fit.outlook, isNot(PublicDemoOfferOutlook.high));
          }
        }
      }
    }
    expect(checked, greaterThan(20));
  });

  testWidgets('赤字の警告つきの提案シートが 360×800 で崩れない', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final (game, _, _) = _find((o) => o.margin < 0, raise: 150000);
    final spec = PublicDemoDecisions.specFor(game, _decision(game));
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
    expect(find.textContaining('赤字：粗利−'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
