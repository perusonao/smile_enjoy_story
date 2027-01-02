// 経営判断の損得表示（Owner指示 2026-12-29）:
// 「現場を変える」の売上喪失、まとめて見送りで面接を閉じる、取引先枠の
// 「今○人／上限」、お金の道の決定済み売上、ひよりの理由ごとの一言.
//
// シード数は SES_SEEDS で増やせる（1000シードの検証:
// SES_SEEDS=1000 flutter test このファイル）.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_cash_forecast.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_talks.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_talk_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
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

/// 通しプレイの盤面を順に見て、[test] を満たす最初のもの.
T _search<T extends Object>(T? Function(PublicDemoAggregate) test) {
  for (var seed = 0; seed < 100; seed++) {
    T? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) => found ??= test(a),
    );
    if (found case final result?) return result;
  }
  fail('該当する盤面がない');
}

/// 面接を終えて採否を待つ応募者が2人以上いる盤面.
PublicDemoAggregate _twoWaitingForDecision() => _search((a) {
  if (!a.recruitmentUnlocked || a.officeIsFull) return null;
  final recruited = a.recruit(PublicDemoRecruitmentMedium.engineer).aggregate;
  if (recruited == null) return null;
  var next = recruited;
  for (final applicant in recruited.workflow.applicants) {
    final result = next.completeInterview(applicant.id);
    if (result.isCompleted) next = result.aggregate;
  }
  final waiting = PublicDemoDecisions.of(
    next,
  ).where((d) => d.kind == PublicDemoDecisionKind.hireDecision);
  return waiting.length >= 2 ? next : null;
});

/// 入社前の受注がある5月の盤面.
PublicDemoAggregate _preOrderedMay() {
  for (var seed = 0; seed < 400; seed++) {
    var game = PublicDemoAggregate.initial(runSeed: seed);
    final recruited = game.recruit(PublicDemoRecruitmentMedium.engineer);
    if (recruited.aggregate == null) continue;
    game = recruited.aggregate!;
    for (final applicant in game.workflow.applicants) {
      final result = game.completeInterview(applicant.id);
      if (!result.isCompleted) continue;
      final offer = PublicDemoSalaryOfferEvaluator.evaluate(
        applicant: applicant,
        offeredMonthlySalary: applicant.requestedMonthlySalary,
      );
      final accepted = result.aggregate.acceptOffer(
        applicantId: applicant.id,
        offer: offer,
        fiscalCloseId: PublicDemoFiscalCloseId.forMonth(game.state.month),
      );
      for (final (_, preEntry)
          in PublicDemoSalesDecisions.preEntryCandidates(
            accepted,
            applicant.id,
          )) {
        if (!preEntry.passes) continue;
        final decision = PublicDemoDecisions.of(accepted)
            .where((d) => d.kind == PublicDemoDecisionKind.preEntrySales)
            .firstOrNull;
        if (decision == null) continue;
        final ordered = PublicDemoDecisions.apply(
          accepted,
          decision,
          'project:${preEntry.projectId}',
        ).aggregate;
        final may = ordered.closeMonthAsPlayed();
        if (may.state.month == 5 &&
            may.workflow.applicants.any(
              (a) => a.stage == PublicDemoApplicantStage.juneOrdered,
            )) {
          return may;
        }
      }
    }
  }
  fail('入社前の受注がある盤面がない');
}

void main() {
  group('相談', () {
    _SpecAndRate specFor(PublicDemoConsultationReason reason) {
      final base = _search(
        (a) => a.workflow.engineers.any(
          (e) => a.workingContractOf(e.id)?.monthlyRate != null,
        ) && a.state.salesRemaining > 0
            ? a
            : null,
      );
      final id = base.workflow.engineers
          .firstWhere(
            (e) => base.workingContractOf(e.id)?.monthlyRate != null,
          )
          .id;
      final json = base.toJson();
      final state = Map<String, dynamic>.from(json['state'] as Map);
      final management = Map<String, dynamic>.from(
        (state['management'] as Map?) ?? const {},
      );
      management['contractTalks'] = PublicDemoContractTalks(
        consultations: [
          PublicDemoConsultation(
            engineerId: id,
            kind: PublicDemoConsultationKind.leaveSite,
            reason: reason,
            month: base.state.month,
            heard: true,
          ),
        ],
      ).toJson();
      state['management'] = management;
      final game = PublicDemoAggregate.fromJson({...json, 'state': state});
      final decision = PublicDemoDecisions.of(
        game,
      ).firstWhere((d) => d.kind == PublicDemoDecisionKind.consultation);
      return (
        spec: PublicDemoDecisions.specFor(game, decision),
        rate: game.workingContractOf(id)!.monthlyRate!,
      );
    }

    test('「現場を変える」に失う売上を出す', () {
      final (:spec, :rate) = specFor(PublicDemoConsultationReason.burnout);
      final reassign = spec.options.firstWhere(
        (o) => o.id == 'remedy:reassign',
      );
      expect(reassign.cost, contains('売上−${publicDemoManYen(rate)}/月'));
    });

    test('ひよりの一言は理由ごとに違う', () {
      final lines = {
        for (final reason in PublicDemoConsultationReason.values)
          PublicDemoTalkDecisions.hiyoriLineFor(reason),
      };
      expect(lines.length, PublicDemoConsultationReason.values.length);
      expect(
        specFor(PublicDemoConsultationReason.lowPay).spec.hiyoriOpinion,
        PublicDemoTalkDecisions.hiyoriLineFor(
          PublicDemoConsultationReason.lowPay,
        ),
      );
    });
  });

  test('取引先枠は「今○人／上限○人」で言う', () {
    final game = PublicDemoAggregate.initial(runSeed: 1);
    for (final clientId in game.clientBook.clientIds) {
      final taken = game.clientHeadcount(clientId).length;
      final capacity = game.clientCapacity(clientId);
      expect(
        game.clientSeatLine(clientId),
        contains('今$taken人／上限$capacity人'),
      );
      final full = game.clientFullReason(clientId);
      if (full != null) {
        expect(full, contains('取引先枠は満員：今$taken人／上限$capacity人'));
      }
    }
  });

  test('お金の道の見込みに、決定済みの参画の売上が入る', () {
    final game = _preOrderedMay();
    final plain = PublicDemoCashForecast.forecast(
      state: game.state,
      workflow: game.workflow,
    );
    final shown = game.cashForecast();
    // 6月の請求と、その入金（7月の締め）.
    expect(
      shown.months[1].revenueRecognized,
      greaterThan(plain.months[1].revenueRecognized),
    );
    expect(
      shown.months[2].cashReceived,
      greaterThan(plain.months[2].cashReceived),
    );
  });

  test('通しプレイの全部の月: 見込みの今月は変わらず、来月の売上は締めた後の名簿と同じ', () {
    final seeds = int.tryParse(Platform.environment['SES_SEEDS'] ?? '') ?? 3;
    var months = 0, reflected = 0;
    for (var seed = 0; seed < seeds; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          final plain = PublicDemoCashForecast.forecast(
            state: a.state,
            workflow: a.workflow,
          ).months;
          final shown = a.cashForecast().months;
          expect(shown.length, plain.length, reason: 'seed $seed');
          if (shown.isEmpty) return;
          months++;
          // 今月の締めは、決定済みの反映で変わらない.
          // 査定前の賞与の月（7月）は、警告と同じ見込み額を引いて見せるので、
          // その分は戻して比べる.
          expect(
            shown.first.closingCash + shown.first.assumedBonus,
            plain.first.closingCash,
            reason: 'seed $seed ${a.state.month}',
          );
          if (shown.length < 2) return;
          if (shown[1].revenueRecognized != plain[1].revenueRecognized) {
            reflected++;
          }
        },
      );
    }
    expect(months, greaterThan(0));
    expect(reflected, greaterThan(0));
    // ignore: avoid_print
    print('seeds $seeds: 月 $months、来月の売上が変わった月 $reflected');
  });

  testWidgets('まとめて見送ると、面接の終わっていない応募者も見送って閉じる', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    final save = _MemorySaveService(_twoWaitingForDecision());
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(key: UniqueKey(), saveService: save),
      ),
    );
    await tester.pumpAndSettle();

    final waiting = [
      for (final d in PublicDemoDecisions.of(save.aggregate))
        if (d.kind == PublicDemoDecisionKind.hireDecision) d.applicantId!,
    ];
    await _tapBatchDismiss(tester);
    // やめると、誰も見送らない.
    await tester.tap(
      find.byKey(const Key('public-demo-dismiss-interviews-cancel')),
    );
    await tester.pumpAndSettle();
    bool rejected(String id) =>
        save.aggregate.workflow.applicants
            .firstWhere((a) => a.id == id)
            .stage ==
        PublicDemoApplicantStage.rejected;
    expect(waiting.where(rejected), isEmpty);

    final closeQueue = find.byKey(const Key('public-demo-queue-close'));
    if (closeQueue.evaluate().isNotEmpty) {
      await tester.tap(closeQueue);
      await tester.pumpAndSettle();
    }
    await _tapBatchDismiss(tester);
    await tester.tap(
      find.byKey(const Key('public-demo-dismiss-interviews-ok')),
    );
    await tester.pumpAndSettle();
    expect(waiting.where(rejected).length, greaterThanOrEqualTo(2));
    expect(tester.takeException(), isNull);
  });
}

typedef _SpecAndRate = ({PublicDemoDecisionSpec spec, int rate});

/// 採否の判断を含む「まとめて今月は見送る」を押す（任意・繰越の一覧か、束の
/// カード）.
Future<void> _tapBatchDismiss(WidgetTester tester) async {
  final carry = find.byKey(const Key('public-demo-carry-decisions'));
  if (carry.evaluate().isNotEmpty) {
    await tester.tap(carry);
    await tester.pumpAndSettle();
    final button = find.byKey(
      const Key('public-demo-carry-dismiss-hireDecision'),
    );
    if (button.evaluate().isNotEmpty) {
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      return;
    }
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
  await tester.pumpAndSettle();
  final batch = find.byKey(const Key('public-demo-queue-batch-dismiss'));
  for (var i = 0; i < 20 && batch.evaluate().isEmpty; i++) {
    await tester.tap(find.byKey(const Key('public-demo-queue-later')));
    await tester.pumpAndSettle();
  }
  await tester.tap(batch);
  await tester.pumpAndSettle();
}
