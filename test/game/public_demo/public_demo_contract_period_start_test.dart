// 深夜テストプレイ 2027-01-02: 契約期間の表示が、受注する月で実際と食い違う.
// 提案・条件の画面は「請求が始まる月」（受注の翌月。7月からは当月）を出す.
// 参画したあとの画面は monthsCredited から開始月を出すので、請求していない
// 月を数えると、開始が1か月早くなっていた（5月に受注すると「5月〜」）.
// 過去の統一（2026-12-31・2027-01-01）は表示の式だけをそろえたので、
// 元になる月数の数え間違いは残っていた.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_period.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';

PublicDemoAggregate _order(PublicDemoAggregate a) {
  var next = a
      .startSkillSheetReview('eng-01')
      .beginSelling('eng-01')
      .introduceProject('eng-01')
      .recordEngineerInterviewResult(
        engineerId: 'eng-01',
        type: PublicDemoInterviewType.partner,
      );
  final project = next.projectCandidatesForMonth(next.state.month).first;
  return next
      .proposeMatch(engineerId: 'eng-01', projectId: project.id)
      .recordEngineerInterviewResult(
        engineerId: 'eng-01',
        type: PublicDemoInterviewType.client,
      )
      .recordOrder('eng-01');
}

void main() {
  int startAfterClose(PublicDemoAggregate a) {
    final row = a.workflow.assignments.singleWhere(
      (r) => r.engineerId == 'eng-01',
    );
    return a.contractStartMonthOf(row);
  }

  test('4月に受注すると、参画開始は5月（請求の始まる月）', () {
    var a = _order(PublicDemoAggregate.initial(runSeed: 2));
    a = a.closeApril(monthlyExpenses: 0);
    expect(startAfterClose(a), 5);
    a = a.closeMay(week: 9, monthlyExpenses: 0);
    expect(startAfterClose(a), 5);
  });

  test('5月に受注すると、参画開始は6月。請求していない5月は数えない', () {
    var a = _order(
      PublicDemoAggregate.initial(runSeed: 2).closeApril(monthlyExpenses: 0),
    );
    expect(a.state.month, 5);
    a = a.closeMay(week: 9, monthlyExpenses: 0);
    expect(a.state.month, 6);
    expect(a.state.pendingRevenue, 0, reason: '5月分の請求はない');
    final row = a.workflow.assignments.singleWhere(
      (r) => r.engineerId == 'eng-01',
    );
    expect(row.monthsCredited, 0);
    expect(startAfterClose(a), 6);
    expect(a.contractPeriodRangeOf(row), startsWith('6月〜'));
    a = a.closeJune(assignedInJuly: 0, monthlyExpenses: 0);
    expect(startAfterClose(a), 6, reason: '月が進んでも開始月は動かない');
  });

  test('開始月・今月で終わる・終わったあとの言い方', () {
    expect(PublicDemoContractPeriod.label(5, 6, 8), '6月〜8月末（来月から）');
    expect(PublicDemoContractPeriod.label(6, 6, 8), '6月〜8月末（あと3か月）');
    expect(PublicDemoContractPeriod.label(8, 6, 8), '6月〜8月末（今月まで）');
    expect(PublicDemoContractPeriod.label(9, 6, 8), '6月〜8月末');
  });
}
