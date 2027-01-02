import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';

/// 入社前受注は入社月に稼働へ直結する（Owner決定 2026-12-21）.
///
/// 以前は、7月以降に入社前の営業で受注した人は、契約の行はあるのに「契約が
/// 続く（accepted）」「次の案件が決まった（ordered）」が立たず、入社した月
/// から待機の扱い（稼働に数えない・売上が立たない）になっていた.
void main() {
  // 入社前の営業の面談に通る種（先に探した固定値）.
  const seed = 1;
  ({PublicDemoAggregate aggregate, String id}) preEntryOrdered(int seed) {
    var a = PublicDemoAggregate.initial(runSeed: seed)
        .closeApril(monthlyExpenses: 10000)
        .closeMay(week: 9, monthlyExpenses: 10000)
        .closeJune(assignedInJuly: 0, monthlyExpenses: 10000)
        .closeJuly(monthlyExpenses: 10000);
    expect(a.state.month, 8);
    var next = a.recruit(PublicDemoRecruitmentMedium.engineer).aggregate!;
    final id = next.workflow.applicants
        .firstWhere((x) => x.canEnterPreJoinSales)
        .id;
    next = next.completeInterview(id).aggregate;
    final applicant = next.workflow.applicants.firstWhere((x) => x.id == id);
    next = next.acceptOffer(
      applicantId: id,
      offer: PublicDemoSalaryOffer(
        requestedMonthlySalary: applicant.requestedMonthlySalary,
        offeredMonthlySalary: applicant.requestedMonthlySalary,
        acceptanceScore: 100,
        motivationDelta: 0,
        trustDelta: 0,
      ),
      fiscalCloseId: PublicDemoFiscalCloseId.forMonth(next.state.month),
    );
    next = next
        .beginPreEntrySkillSheet(id)
        .beginPreEntrySelling(id)
        .introducePreEntryProject(id)
        .recordPreEntryPartnerInterviewResult(id)
        .recordPreEntryClientInterviewResult(id);
    return (aggregate: next, id: id);
  }

  test('a pre-entry order is working in the month the person joins', () {
    final setup = preEntryOrdered(seed);
    var a = setup.aggregate;
    expect(
      a.workflow.applicants.firstWhere((x) => x.id == setup.id).stage,
      PublicDemoApplicantStage.preEntryClientPassed,
    );
    a = a.recordJuneOrder(setup.id);
    final joined = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    expect(joined.state.month, 9);
    expect(
      joined.workflow.assignedEngineerIds(month: 9),
      contains(setup.id),
      reason: '入社月から稼働に数える',
    );
    expect(PublicDemoFrameDisplay.isWorking(joined, setup.id), isTrue);
    expect(PublicDemoFrameDisplay.isPending(joined, setup.id), isFalse);
  });

  test('the join month bills the pre-entry contract', () {
    final setup = preEntryOrdered(seed);
    var a = setup.aggregate;
    a = a.recordJuneOrder(setup.id);
    final joined = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    final rate = joined.workflow.assignments
        .firstWhere((x) => x.engineerId == setup.id)
        .monthlyRate!;
    // 入社前の月（8月の締め）には、まだ請求しない.
    expect(joined.state.pendingRevenue, setup.aggregate.state.pendingRevenue);
    final billedMonth = joined.closeOrdinaryMonth(monthlyExpenses: 10000);
    // 入社月（9月）の締めで売上になり、翌月の締めで現金に入る.
    expect(billedMonth.state.pendingRevenue, greaterThanOrEqualTo(rate));
    final paid = billedMonth.closeOrdinaryMonth(monthlyExpenses: 10000);
    expect(paid.state.cash - billedMonth.state.cash, greaterThan(rate ~/ 2));
  });
}
