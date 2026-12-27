// テストプレイ朝の回（2026-12-27）高優先度2件の再現テスト.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_offer_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_workflow_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_person_profile.dart';

/// 5月の頭に、内定を承諾して入社前提案に進める応募者がいる盤面. [seed] は
/// 応募者の経験を選ぶ.
({PublicDemoAggregate aggregate, String applicantId})? _may(int seed) {
  var aggregate = PublicDemoAggregate.initial(
    runSeed: seed,
  ).closeApril(monthlyExpenses: 800000);
  aggregate = aggregate.recruit(PublicDemoRecruitmentMedium.free).aggregate!;
  final id = aggregate.workflow.applicants.first.id;
  aggregate = aggregate.completeInterview(id).aggregate;
  final interviewed = aggregate.workflow.applicants.firstWhere(
    (a) => a.id == id,
  );
  aggregate = aggregate.acceptOffer(
    applicantId: id,
    offer: PublicDemoSalaryOfferEvaluator.evaluate(
      applicant: interviewed,
      offeredMonthlySalary: interviewed.requestedMonthlySalary,
    ),
    fiscalCloseId: PublicDemoFiscalCloseId.forMonth(aggregate.state.month),
  );
  final accepted = aggregate.workflow.applicants.firstWhere((a) => a.id == id);
  if (accepted.stage != PublicDemoApplicantStage.offerAccepted ||
      !accepted.canEnterPreJoinSales) {
    return null;
  }
  return (aggregate: aggregate, applicantId: id);
}

/// 条件に合う最初の5月の盤面.
({PublicDemoAggregate aggregate, String applicantId}) _mayWhere(
  bool Function(PublicDemoAggregate, String) test,
) {
  for (var seed = 0; seed < 400; seed++) {
    final board = _may(seed);
    if (board != null && test(board.aggregate, board.applicantId)) return board;
  }
  fail('条件に合う盤面がない');
}

/// 最初の取引先（初取引・枠1人）を佐藤の提案で埋める.
PublicDemoAggregate _satoTakesTheSeat(PublicDemoAggregate aggregate) {
  const sato = PublicDemoClientBook.firstEngineerId;
  final project = aggregate
      .projectCandidatesForMonth(aggregate.state.month)
      .first;
  final next = aggregate
      .startSkillSheetReview(sato)
      .beginSelling(sato)
      .introduceProject(sato)
      .proposeMatch(engineerId: sato, projectId: project.id);
  expect(next.clientHeadcount(PublicDemoClientBook.firstClientId), {sato});
  return next;
}

void main() {
  group('1. 採用画面の単価の目安は、実際に提案できる案件から出す', () {
    test('幅は、枠が空いていて経験が届く案件の単価（案件一覧と同じ値）', () {
      final board = _mayWhere((a, id) => a.preEntryRateRangeFor(id) != null);
      final a = board.aggregate;
      final months = a.preEntryExperienceMonthsOf(
        a.workflow.applicants.firstWhere((x) => x.id == board.applicantId),
      );
      final listed = [
        for (final c in a.projectCandidatesForMonth(a.state.month))
          if (a.seatsLeft(c.id) > 0 &&
              PublicDemoClientBook.parseId(c.id)!.kind.requiredYears * 12 <=
                  months)
            a.quotedRateOf(c.id, c.monthlyRate),
      ]..sort();
      expect(a.preEntryRateRangeFor(board.applicantId), (
        listed.first,
        listed.last,
      ));
    });

    test('案件がすべて提案不可の月は、幅を出さず理由を返す', () {
      final board = _mayWhere((a, id) => a.preEntryRateRangeFor(id) != null);
      final full = _satoTakesTheSeat(board.aggregate);
      expect(full.preEntryProjectsFor(board.applicantId), isEmpty);
      expect(full.preEntryRateRangeFor(board.applicantId), isNull);
      expect(
        full.preEntryUnavailableReason(board.applicantId),
        '今月の案件は受け入れ枠が埋まっている',
      );
    });

    test('枠はあるが経験が届かないときも、幅を出さない', () {
      final board = _mayWhere((a, id) => a.preEntryRateRangeFor(id) == null);
      expect(
        board.aggregate.preEntryUnavailableReason(board.applicantId),
        '枠のある案件は、本人の経験が足りない',
      );
    });

    test('粗利の目安は幅の両端から人件費を引く。幅がなければ出さない', () {
      PublicDemoHiringOfferOutlook of((int, int)? range) =>
          PublicDemoHiringOfferOutlook.of(
            annual: 4200000,
            requestedAnnual: 4200000,
            requestedMonthlySalary: 300000,
            rateRange: range,
          );
      final outlook = of((450000, 510000));
      expect(outlook.grossLow, 450000 - outlook.monthlyLaborCost);
      expect(outlook.grossHigh, 510000 - outlook.monthlyLaborCost);
      expect(of(null).grossLow, isNull);
      expect(of(null).grossHigh, isNull);
    });
  });

  group('2. 入社前提案で決まった取引先・案件・単価が分かる', () {
    PublicDemoAggregate order(PublicDemoAggregate a, String id) => a
        .beginPreEntrySkillSheet(id)
        .beginPreEntrySelling(id)
        .introducePreEntryProject(id)
        .recordPreEntryPartnerInterviewResult(id)
        .recordPreEntryClientInterviewResult(id)
        .recordJuneOrder(id);

    bool passes(PublicDemoAggregate a, String id) =>
        a.workflow.applicants.firstWhere((x) => x.id == id).salesSkillFit >=
        PublicDemoWorkflowState.preEntryPassScore;

    ({PublicDemoAggregate aggregate, String applicantId}) withProject() =>
        _mayWhere(
          (a, id) => passes(a, id) && a.preEntryRateRangeFor(id) != null,
        );

    PublicDemoAggregate join(PublicDemoAggregate a) =>
        a.closeMay(week: 9, monthlyExpenses: a.monthEndExpenses);

    test('受注で出せる案件の1件に決まり、入社後もその案件・同じ単価で参画する', () {
      final board = withProject();
      final id = board.applicantId;
      final candidates = [
        for (final c in board.aggregate.preEntryProjectsFor(id)) c.id,
      ];
      final ordered = order(board.aggregate, id);
      final applicant = ordered.workflow.applicants.firstWhere(
        (x) => x.id == id,
      );
      expect(candidates, contains(applicant.preEntryProjectId));
      final project = ordered
          .projectCandidatesForMonth(ordered.state.month)
          .firstWhere((c) => c.id == applicant.preEntryProjectId);
      final rate = ordered.quotedRateOf(project.id, project.monthlyRate);
      final line =
          '取引先：${project.clientName}\n案件：${project.title}\n'
          '単価：${rate ~/ 10000}万円/月';
      expect(ordered.preEntryOrderLine(id), line);

      final joined = join(ordered);
      final assignment = joined.workflow.assignments.firstWhere(
        (a) => a.engineerId == id,
      );
      expect(assignment.projectId, project.id);
      expect(assignment.monthlyRate, rate);
      expect(joined.preEntryOrderLine(id), line);
      // 入社後の盤面も読み込めて、同じ契約のまま次の月も締められる.
      const codec = PublicDemoSaveCodec();
      final reloaded = codec.decode(codec.encode(joined))!;
      expect(reloaded.preEntryOrderLine(id), line);
      final nextMonth = reloaded.closeJune(
        assignedInJuly: reloaded.juneAssignedInJuly,
        monthlyExpenses: reloaded.monthEndExpenses,
      );
      expect(codec.decode(codec.encode(nextMonth))?.state.month, 7);
      final row = PublicDemoCareerRow.of(joined, id).single;
      expect(row.clientName, project.clientName);
      expect(row.title, project.title);
      expect(row.rate, '${rate ~/ 10000}万円/月');
    });

    test('入社を待つあいだ、その案件の受け入れ枠を押さえる（セーブ後も同じ）', () {
      final board = withProject();
      final ordered = order(board.aggregate, board.applicantId);
      const codec = PublicDemoSaveCodec();
      final restored = codec.decode(codec.encode(ordered))!;
      final projectId = restored.workflow.applicants
          .firstWhere((x) => x.id == board.applicantId)
          .preEntryProjectId!;
      final clientId = PublicDemoClientBook.parseId(projectId)!.clientId;
      expect(restored.clientHeadcount(clientId), contains(board.applicantId));
      expect(restored.seatsLeft(projectId), 0);
      expect(
        restored.proposalBlockReason(
          PublicDemoClientBook.firstEngineerId,
          projectId,
        ),
        isNotNull,
      );
    });

    test('提案できる案件がないときの受注は、取引先の記録なしとして欠かさず表示する', () {
      final board = withProject();
      final id = board.applicantId;
      final ordered = order(_satoTakesTheSeat(board.aggregate), id);
      final applicant = ordered.workflow.applicants.firstWhere(
        (x) => x.id == id,
      );
      expect(applicant.stage, PublicDemoApplicantStage.juneOrdered);
      expect(applicant.preEntryProjectId, isNull);
      expect(
        ordered.preEntryOrderLine(id),
        '取引先：取引先の記録なし\n案件：新規開発支援\n単価：入社月の契約で決まる',
      );
      final joined = join(ordered);
      final rate = joined.workflow.assignments
          .firstWhere((a) => a.engineerId == id)
          .monthlyRate!;
      final row = PublicDemoCareerRow.of(joined, id).single;
      expect(row.clientName, '取引先の記録なし');
      expect(row.title, '新規開発支援');
      expect(row.rate, '${(rate / 10000).round()}万円/月');
    });

    test('受注していない応募者の表示はない', () {
      final board = withProject();
      expect(board.aggregate.preEntryOrderLine(board.applicantId), isNull);
    });
  });
}
