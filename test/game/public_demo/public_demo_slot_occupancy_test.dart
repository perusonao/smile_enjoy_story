// 深夜テストプレイ 2027-01-02: 取引先の枠の数え方.
// 契約を終えて再営業に出た人の契約の行は、6月の売上のために残る
// （endAssignment）. 行があるだけで「参画中」と数えていたため、その会社の
// 枠が、来月以降もずっと埋まったままになっていた.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_slots.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';

/// eng-01 が4月に受注し、5月・6月に参画中の盤面（6月の開始時点）.
({PublicDemoAggregate june, String clientId}) _workingInJune() {
  // 面談の合否は乱数なので、受注できる種に固定する.
  var a = PublicDemoAggregate.initial(runSeed: 2)
      .startSkillSheetReview('eng-01')
      .beginSelling('eng-01')
      .introduceProject('eng-01')
      .recordEngineerInterviewResult(
        engineerId: 'eng-01',
        type: PublicDemoInterviewType.partner,
      );
  final project = a.projectCandidatesForMonth(a.state.month).first;
  a = a
      .proposeMatch(engineerId: 'eng-01', projectId: project.id)
      .recordEngineerInterviewResult(
        engineerId: 'eng-01',
        type: PublicDemoInterviewType.client,
      )
      .recordOrder('eng-01')
      .closeApril(monthlyExpenses: 0)
      .closeMay(week: 9, monthlyExpenses: 0);
  expect(a.state.month, 6);
  expect(a.workflow.assignments, hasLength(1), reason: '受注できる前提');
  return (
    june: a,
    clientId: PublicDemoClientBook.parseId(project.id)!.clientId,
  );
}

PublicDemoClientSlot _slot(PublicDemoAggregate a, String clientId) =>
    a.slotOverview.clients.firstWhere((c) => c.clientId == clientId);

void main() {
  test('参画中の人は、その会社の枠を1つ使い「参画中」と出る', () {
    final (:june, :clientId) = _workingInJune();
    expect(june.clientHeadcount(clientId), contains('eng-01'));
    final member = _slot(june, clientId).members.single;
    expect(member.use, PublicDemoSlotUse.working);
  });

  test('6月に契約を終えても、6月のうちは枠を使う（6月分は参画している）', () {
    final (:june, :clientId) = _workingInJune();
    final ended = june
        .withAssignmentUpdate(
          'eng-01',
          nextOrderStatus: PublicDemoNextOrderStatus.notOffered,
        )
        .endAssignment('eng-01');
    expect(ended.workflow.assignments, hasLength(1), reason: '6月は行が残る');
    expect(ended.clientHeadcount(clientId), contains('eng-01'));
  });

  test('7月からは、終わった契約の行が残っていても枠を使わない', () {
    final (:june, :clientId) = _workingInJune();
    final july = june
        .withAssignmentUpdate(
          'eng-01',
          nextOrderStatus: PublicDemoNextOrderStatus.notOffered,
        )
        .endAssignment('eng-01')
        .closeJune(assignedInJuly: 0, monthlyExpenses: 0);
    expect(july.state.month, 7);
    expect(july.workflow.assignments, hasLength(1), reason: '行は残ったまま');
    expect(july.clientHeadcount(clientId), isNot(contains('eng-01')));
    final slot = _slot(july, clientId);
    expect(slot.used, 0);
    expect(slot.free, slot.capacity);
    expect(slot.countLabel, '0/${slot.capacity}');
    expect(july.slotOverview.waitingNames, isNotEmpty);
  });

  test('枠の内訳の数は、0人・満員・枠外で食い違わない', () {
    PublicDemoClientSlot slot(int used, int capacity) => PublicDemoClientSlot(
      clientId: 'c',
      name: 'c',
      trustLabel: '',
      capacity: capacity,
      members: [
        for (var i = 0; i < used; i++)
          PublicDemoSlotMember(name: '$i', use: PublicDemoSlotUse.working),
      ],
    );
    for (final (used, capacity, label, free) in const [
      (0, 2, '0/2', 2),
      (1, 2, '1/2', 1),
      (2, 2, '2/2', 0),
      (3, 2, '2/2・枠外1', 0),
    ]) {
      final s = slot(used, capacity);
      expect(s.countLabel, label);
      expect(s.free, free);
      expect(s.seated + s.free, capacity);
      expect(s.seated + s.over, used);
    }
  });
}
