// テストプレイ朝の回（2026-12-27）高優先度2件の再現テスト.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_offer_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';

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
}
