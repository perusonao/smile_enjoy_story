// 開拓の進捗と開通条件（Owner決定 2026-12-21）: 開拓中と表示されたまま
// 開通しない状態をなくす.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';

PublicDemoAggregate _satoOrdered() {
  for (var seed = 1; seed < 60; seed++) {
    var a = PublicDemoAggregate.initial(runSeed: seed);
    a = a
        .startSkillSheetReview('eng-01')
        .beginSelling('eng-01')
        .proposeMatch(engineerId: 'eng-01', projectId: 'project-4-12')
        .introduceProject('eng-01')
        .recordEngineerInterviewResult(
          engineerId: 'eng-01',
          type: PublicDemoInterviewType.partner,
        )
        .recordEngineerInterviewResult(
          engineerId: 'eng-01',
          type: PublicDemoInterviewType.client,
        );
    final stage = a.workflow.engineers
        .firstWhere((e) => e.id == 'eng-01')
        .stage;
    if (stage == PublicDemoSalesStage.clientInterviewPassed) {
      return a.recordOrder('eng-01');
    }
  }
  throw StateError('佐藤が受注する種が見つからない');
}

/// 8月まで（7月の締め）進める.
PublicDemoAggregate _toAugust(PublicDemoAggregate a) => a
    .closeApril(monthlyExpenses: 10000)
    .closeMay(week: 9, monthlyExpenses: 10000)
    .closeJune(assignedInJuly: 0, monthlyExpenses: 10000)
    .closeJuly(monthlyExpenses: 10000);

void main() {
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  test('開通月の予告: 始めた月の月末から進み、4回目の月末で開通する', () {
    var a = _satoOrdered();
    expect(a.state.month, 4);
    expect(a.prospectPace, 1);
    expect(a.prospectClosesToOpen, PublicDemoClientBook.prospectGoal);
    expect(a.prospectOpenMonth, 7, reason: '4月に始めれば7月末に開通');
    final id = a.prospectCandidates.first.id;
    a = a.startProspectingCompany(id);
    expect(a.clientBook.prospect, isNotNull);
    expect(a.prospectOpenMonth, 7);
    final months = <int>[];
    while (!a.clientBook.trust.containsKey(id) && a.state.month < 12) {
      final month = a.state.month;
      a = switch (month) {
        4 => a.closeApril(monthlyExpenses: 10000),
        5 => a.closeMay(week: 9, monthlyExpenses: 10000),
        6 => a.closeJune(assignedInJuly: 0, monthlyExpenses: 10000),
        7 => a.closeJuly(monthlyExpenses: 10000),
        _ => a.closeOrdinaryMonth(monthlyExpenses: 10000),
      };
      months.add(month);
      if (a.clientBook.prospect != null) {
        // 開拓中の予告は、締めるたびに変わらない（開通月は動かない）.
        expect(a.prospectOpenMonth, 7);
      }
    }
    expect(months, [4, 5, 6, 7], reason: '予告どおり7月末の締めで開通');
    expect(a.clientBook.trust.containsKey(id), isTrue);
    expect(a.clientBook.prospect, isNull);
    expect(a.prospectStallNote, isNull);
  });

  test('開通の条件の1行に、進み・開通に要る回数・開通後にできることが入る', () {
    final a = _satoOrdered();
    final line = a.prospectConditionLine;
    expect(line, contains('月末ごとに進み1'));
    expect(line, contains('${PublicDemoClientBook.prospectGoal}たまると開通'));
    expect(line, contains('最短4か月'));
    expect(line, contains('案件に提案できる'));
  });

  test('年をまたげない遊び方では、終了までに開通しない開拓は始められない', () {
    PublicDemoPlayMode.trialUnlimitedYearsForTesting = false;
    var a = _toAugust(_satoOrdered());
    // 12月（月12）に始めれば3月末（月15）に開通するので始められる.
    while (a.state.month < 12) {
      a = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    }
    expect(a.state.playMode.canContinueAfterYearEnd, isFalse);
    expect(a.prospectOpenMonth, 15);
    expect(a.prospectOpensInTime, isTrue);
    expect(a.prospectBlockReason(), isNull);
    // 翌月（月13）は、3月末までに4回の締めがないので始められない.
    a = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    expect(a.state.month, 13);
    expect(a.prospectOpenMonth, 16);
    expect(a.prospectOpensInTime, isFalse);
    final reason = a.prospectBlockReason();
    expect(reason, isNotNull);
    expect(reason, contains('終了までに開通しない'));
    expect(reason, contains('開通に4か月'));
    expect(reason, contains('終了まであと3か月'));
    final started = a.startProspectingCompany(a.prospectCandidates.first.id);
    expect(started.clientBook.prospect, isNull, reason: '開通しない開拓は始まらない');
    expect(identical(started, a), isTrue);
  });

  test('年をまたげる遊び方は、間に合わない月でも始められ、年をまたいで開通する', () {
    PublicDemoPlayMode.trialUnlimitedYearsForTesting = true;
    var a = _toAugust(_satoOrdered());
    while (a.state.month < 13) {
      a = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    }
    expect(a.state.playMode.canContinueAfterYearEnd, isTrue);
    expect(a.prospectBlockReason(), isNull);
    expect(a.prospectStallNote, isNull);
  });
}
