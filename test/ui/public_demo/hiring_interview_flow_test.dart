// 採用面談ミニゲーム（Owner決定 2026-12-18）: 履歴書 → 面接（行動1）→ 3問
// （聞き方を選ぶたびに手応えゲージと応募者の表情・一言が変わる）→ 採用の提示
// （提示額ごとの成功率と理由）が、360×800 でスクロールなしに収まる.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_sales_rep_test_helpers.dart';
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

const _size = Size(360, 800);

Future<void> _pump(WidgetTester tester, _MemorySaveService save) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(key: UniqueKey(), saveService: save),
    ),
  );
  await tester.pumpAndSettle();
}

PublicDemoAggregate _applicantBoard() {
  for (var seed = 0; seed < 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found != null ||
            !a.recruitmentUnlocked ||
            a.state.salesRemaining < 2 ||
            a.officeIsFull) {
          return;
        }
        final next = a.recruit(PublicDemoRecruitmentMedium.engineer).aggregate;
        if (next != null &&
            next.workflow.applicants.any(
              (x) =>
                  !x.hasBeenInterviewed &&
                  x.stage != PublicDemoApplicantStage.rejected &&
                  !x.hasJoined,
            )) {
          found = next;
        }
      },
    );
    if (found != null) return found!;
  }
  fail('応募者のいる盤面が見つからない');
}

Future<void> _openTitled(WidgetTester tester, String title) async {
  final onMission = find.descendant(
    of: find.byKey(const Key('public-demo-next-action')),
    matching: find.text(title),
  );
  if (onMission.evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  } else {
    await tester.tap(find.byKey(const Key('public-demo-more-decisions')));
    await tester.pumpAndSettle();
    final row = find.ancestor(
      of: find.text(title),
      matching: find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith(
              'public-demo-decision-row-',
            ),
      ),
    );
    await tester.tap(row.first);
  }
  await tester.pumpAndSettle();
}

/// 画面が 360×800 に収まり、中でスクロールせず、はみ出しもない.
void _expectFits(WidgetTester tester, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
  final view = find.byKey(const Key('public-demo-hiring-view'));
  expect(view, findsOneWidget, reason: reason);
  for (final element
      in find
          .descendant(of: view, matching: find.byType(Scrollable))
          .evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis != Axis.vertical) continue;
    expect(position.maxScrollExtent, 0, reason: reason);
  }
  for (final element
      in find
          .descendant(of: view, matching: find.byType(FilledButton))
          .evaluate()) {
    final rect = tester.getRect(find.byWidget(element.widget));
    expect(rect.bottom, lessThanOrEqualTo(_size.height), reason: reason);
    expect(rect.top, greaterThanOrEqualTo(0), reason: reason);
  }
}

List<int> _picks(PublicDemoHiringSubject subject, {required bool best}) => [
  for (final q in PublicDemoHiringInterview.questions(subject.kind))
    () {
      var pick = 0;
      for (var i = 1; i < q.approaches.length; i++) {
        final a = PublicDemoHiringInterview.fitOf(
          subject,
          q.topic,
          q.approaches[i].tone,
        );
        final b = PublicDemoHiringInterview.fitOf(
          subject,
          q.topic,
          q.approaches[pick].tone,
        );
        if (best ? a > b : a < b) pick = i;
      }
      return pick;
    }(),
];

Future<void> _playQuestions(
  WidgetTester tester,
  List<int> picks, {
  required void Function(int turn) onReaction,
}) async {
  for (var turn = 0; turn < picks.length; turn++) {
    _expectFits(tester, '第${turn + 1}問');
    expect(find.byKey(const Key('public-demo-hiring-face')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-hiring-gauge')), findsOneWidget);
    await tester.tap(
      find.byKey(Key('public-demo-hiring-approach-${picks[turn]}')),
    );
    await tester.pumpAndSettle();
    _expectFits(tester, '第${turn + 1}問の反応');
    expect(find.byKey(const Key('public-demo-hiring-reply')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-hiring-mood')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-hiring-learned')), findsOneWidget);
    onReaction(turn);
    await tester.tap(find.byKey(const Key('public-demo-hiring-next')));
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('技術者の応募者: 面談 → 3問 → 提示 → 採用が 360×800 に収まる', (tester) async {
    final board = _applicantBoard();
    final applicant = board.workflow.applicants.firstWhere(
      (a) => !a.hasBeenInterviewed && !a.hasJoined,
    );
    final subject = board.hiringSubjectFor(applicant.id)!;
    final save = _MemorySaveService(board);
    await _pump(tester, save);
    final actionsBefore = board.state.salesRemaining;

    await _openTitled(tester, '${applicant.name}と面談するか');
    expect(find.text('面談する'), findsWidgets);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();

    // 履歴書が見え、顔と質問が出る. まだ行動は使っていない.
    expect(find.byKey(const Key('public-demo-hiring-resume')), findsOneWidget);
    expect(save.aggregate.state.salesRemaining, actionsBefore);

    final gauges = <String>[];
    final replies = <String>[];
    await _playQuestions(
      tester,
      _picks(subject, best: true),
      onReaction: (turn) {
        gauges.add(
          (tester.widget<Text>(
            find.byKey(const Key('public-demo-hiring-gauge-value')),
          )).data!,
        );
        replies.add(
          (tester.widget<Text>(
            find.byKey(const Key('public-demo-hiring-reply')),
          )).data!,
        );
      },
    );
    // 行動は最初の1問で1つだけ使う.
    expect(save.aggregate.state.salesRemaining, actionsBefore - 1);
    expect(gauges.toSet().length, greaterThan(1), reason: '手応えが動く');
    expect(replies.toSet().length, replies.length, reason: '一言が毎回変わる');

    // まとめ → 提示.
    _expectFits(tester, 'まとめ');
    expect(find.byKey(const Key('public-demo-hiring-facts')), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-hiring-to-offer')));
    await tester.pumpAndSettle();
    _expectFits(tester, '採用の提示');
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(Key('public-demo-hiring-offer-$i')), findsOneWidget);
    }
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is Key &&
            w.key.toString().contains('public-demo-hiring-chance-'),
      ),
      findsNWidgets(3),
    );
    // 受けてくれる額を選ぶ（成功率が「低」でない提示）.
    final views = save.aggregate.hiringOfferViews(applicant.id);
    final index = views.indexWhere((v) => v.accepts);
    expect(index, greaterThanOrEqualTo(0));
    await tester.tap(find.byKey(Key('public-demo-hiring-offer-$index')));
    await tester.pumpAndSettle();
    _expectFits(tester, '採用の提示（選択後）');
    await tester.tap(find.byKey(const Key('public-demo-hiring-offer-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-hiring-result')), findsOneWidget);
    expect(find.text('採用決定'), findsOneWidget);
    expect(
      save.aggregate.workflow.applicants
          .firstWhere((a) => a.id == applicant.id)
          .stage,
      PublicDemoApplicantStage.offerAccepted,
    );
    _expectFits(tester, '結果');
  });

  testWidgets('聞き方を間違えると本音を聞けず、情報が少ないまま提示になる', (tester) async {
    final board = _applicantBoard();
    final applicant = board.workflow.applicants.firstWhere(
      (a) => !a.hasBeenInterviewed && !a.hasJoined,
    );
    final subject = board.hiringSubjectFor(applicant.id)!;
    final save = _MemorySaveService(board);
    await _pump(tester, save);
    await _openTitled(tester, '${applicant.name}と面談するか');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    await _playQuestions(
      tester,
      _picks(subject, best: false),
      onReaction: (_) {},
    );
    // 一番合わない聞き方を続けると、聞けた本音は聞き方が合ったときより少ない.
    final bestFacts = PublicDemoHiringInterview.play(
      subject,
      _picks(subject, best: true),
    ).revealedFacts();
    final worstFacts = PublicDemoHiringInterview.play(
      subject,
      _picks(subject, best: false),
    ).revealedFacts();
    expect(worstFacts.length, lessThan(bestFacts.length));
    expect(
      find.byKey(
        Key(
          worstFacts.isEmpty
              ? 'public-demo-hiring-no-facts'
              : 'public-demo-hiring-facts',
        ),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('public-demo-hiring-unknown')), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-hiring-to-offer')));
    await tester.pumpAndSettle();
    _expectFits(tester, '情報が少ない提示');
    expect(find.textContaining('見立て'), findsWidgets);
  });

  testWidgets('途中で閉じても、続きから再開できる（行動を二重に使わない）', (tester) async {
    final board = _applicantBoard();
    final applicant = board.workflow.applicants.firstWhere(
      (a) => !a.hasBeenInterviewed && !a.hasJoined,
    );
    final save = _MemorySaveService(board);
    await _pump(tester, save);
    final before = board.state.salesRemaining;
    await _openTitled(tester, '${applicant.name}と面談するか');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-hiring-approach-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-hiring-close-top')));
    await tester.pumpAndSettle();
    expect(save.aggregate.hiringInterviewPending(applicant.id), isTrue);
    expect(save.aggregate.state.salesRemaining, before - 1);

    // 面談の続きが判断待ちに出る（採否ではない）.
    await _openTitled(tester, '${applicant.name}との面談の続き');
    expect(find.text('行動は使用済み'), findsWidgets);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-hiring-question-1')),
      findsOneWidget,
    );
    expect(save.aggregate.state.salesRemaining, before - 1);
  });

  testWidgets('営業の応募者も同じ形: 面談 → 3問 → 提示（月給固定）', (tester) async {
    PublicDemoAggregate? board;
    for (var seed = 0; seed < 30 && board == null; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          if (board == null &&
              a.recruitmentUnlocked &&
              a.state.month <= PublicDemoSalesRep.lastHireMonth &&
              !a.management.hasSalesStaff &&
              a.management.salesApplicant == null &&
              a.state.salesRemaining > 1 &&
              !a.officeIsFull) {
            board = withSalesApplicant(a);
          }
        },
      );
    }
    final game = board!;
    final sales = game.management.salesApplicant!;
    final subject = game.hiringSubjectFor(sales.id)!;
    final save = _MemorySaveService(game);
    await _pump(tester, save);
    await _openTitled(tester, '営業の${sales.name}と面談するか');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('営業'), findsWidgets);
    await _playQuestions(
      tester,
      _picks(subject, best: true),
      onReaction: (_) {},
    );
    await tester.tap(find.byKey(const Key('public-demo-hiring-to-offer')));
    await tester.pumpAndSettle();
    _expectFits(tester, '営業の提示');
    expect(find.byKey(const Key('public-demo-hiring-offer-0')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-hiring-offer-1')), findsNothing);
    expect(find.textContaining('固定'), findsWidgets);
  });
}
