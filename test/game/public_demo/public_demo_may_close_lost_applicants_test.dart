// 5月の締めで名簿から外れる応募者の通知（2026-12-22 確認テストプレイ）:
// 面接しなかった応募者が6月に黙って消えていた. 他社に決まった通知を1人1行で出す.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';

const _expense = 1000000;

List<String> _lostIn(PublicDemoAggregate game, int month) => [
  for (final e in game.management.eventsFor(month))
    if (PublicDemoClientBook.isLostToOtherLine(e.text)) e.text,
];

PublicDemoAggregate _may() {
  final started = PublicDemoAggregate.initial(
    runSeed: 1,
  ).closeApril(monthlyExpenses: _expense);
  final recruited = started.recruit(PublicDemoRecruitmentMedium.free);
  expect(recruited.isSuccess, isTrue, reason: 'fixture sanity');
  return recruited.aggregate!;
}

void main() {
  test('5月に面接しなかった応募者は、6月に名簿から外れる月に1人1行で通知が出る', () {
    final may = _may();
    final waiting = [
      for (final a in may.workflow.applicants)
        if (a.stage == PublicDemoApplicantStage.applied) a,
    ];
    expect(waiting, isNotEmpty, reason: 'fixture sanity');
    final june = may.closeMay(week: 9, monthlyExpenses: _expense);
    expect(june.workflow.applicants, isEmpty);
    final lines = _lostIn(june, 5);
    expect(lines, hasLength(waiting.length));
    for (final a in waiting) {
      expect(lines, contains(PublicDemoClientBook.lostToOtherLine(a.name)));
    }
  });

  test('自分で見送った人・辞退された人・入社した人には通知を出さない', () {
    var may = _may();
    final rejectedId = may.workflow.applicants.first.id;
    may = may.reviewResume(rejectedId).rejectApplicant(rejectedId);
    final waiting = [
      for (final a in may.workflow.applicants)
        if (a.stage == PublicDemoApplicantStage.applied) a,
    ];
    final june = may.closeMay(week: 9, monthlyExpenses: _expense);
    final lines = _lostIn(june, 5);
    expect(lines, hasLength(waiting.length));
    final rejectedName = may.workflow.applicants
        .firstWhere((a) => a.id == rejectedId)
        .name;
    expect(
      lines,
      isNot(contains(PublicDemoClientBook.lostToOtherLine(rejectedName))),
    );
  });
}
