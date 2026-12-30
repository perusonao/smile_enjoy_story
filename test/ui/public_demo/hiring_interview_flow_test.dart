// 採用面談ミニゲーム（Owner決定 2026-12-18）: 履歴書 → 面接（行動1）→ 3問
// （聞き方を選ぶたびに手応えゲージと応募者の表情・一言が変わる）→ 採用の提示
// （提示額ごとの成功率と理由）が、360×800 でスクロールなしに収まる.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_annual_income.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_offer_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_sales_rep_test_helpers.dart';
import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

import 'queue_test_helpers.dart';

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

/// [withRate] なら、入社前提案で狙える単価が出る応募者が先頭の盤面.
PublicDemoAggregate _applicantBoard({bool withRate = false}) {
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
        final subject = next?.workflow.applicants
            .where(
              (x) =>
                  !x.hasBeenInterviewed &&
                  x.stage != PublicDemoApplicantStage.rejected &&
                  !x.hasJoined,
            )
            .firstOrNull;
        if (subject != null &&
            (!withRate || next!.preEntryRateRangeFor(subject.id) != null)) {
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
    await openQueuedDecision(tester, title: title);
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

/// スライダーを [index] 番目の提示年収へ動かす.
Future<void> _setSlider(WidgetTester tester, int index) async {
  final slider = tester.widget<Slider>(
    find.byKey(const Key('public-demo-hiring-offer-slider')),
  );
  slider.onChanged!(index.toDouble());
  await tester.pumpAndSettle();
  _expectFits(tester, 'スライダー $index');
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

    await _openTitled(tester, '${applicant.name}と面接するか');
    expect(find.text('面接する'), findsWidgets);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();

    // 履歴書が見え、顔と質問が出る. まだ行動は使っていない.
    expect(find.byKey(const Key('public-demo-hiring-resume')), findsOneWidget);
    expect(save.aggregate.state.salesRemaining, actionsBefore);
    // 指摘6: 各聞き方に性格のヒントが付き、応募者の第一印象と見比べられる.
    expect(
      find.byKey(const Key('public-demo-hiring-approach-hint')),
      findsNWidgets(3),
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-hiring-reply')))
          .data,
      contains('第一印象：${subject.firstImpression}'),
    );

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
    // 前職年収と希望年収、スライダー、成功率・粗利・満足度が出る.
    expect(
      find.byKey(const Key('public-demo-hiring-offer-previous')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-hiring-offer-slider')),
      findsOneWidget,
    );
    // 左右のボタンでも1段ずつ動かせる（2026-12-29）.
    double sliderValue() => tester
        .widget<Slider>(
          find.byKey(const Key('public-demo-hiring-offer-slider')),
        )
        .value;
    final start = sliderValue();
    await _setSlider(tester, 1);
    await tester.tap(
      find.byKey(const Key('public-demo-hiring-offer-step-up')),
    );
    await tester.pumpAndSettle();
    expect(sliderValue(), 2);
    await tester.tap(
      find.byKey(const Key('public-demo-hiring-offer-step-down')),
    );
    await tester.pumpAndSettle();
    expect(sliderValue(), 1);
    await _setSlider(tester, start.round());
    expect(
      find.byWidgetPredicate(
        (w) =>
            w.key is Key &&
            w.key.toString().contains('public-demo-hiring-chance-'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('public-demo-hiring-offer-gross')), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-hiring-offer-satisfaction')),
      findsOneWidget,
    );
    // 初めは希望年収どおり. 動かすと年収・月給・賞与の内訳が変わる.
    final views = save.aggregate.hiringOfferViews(applicant.id);
    final requestedAt = views.indexWhere(
      (v) => v.annualIncome == v.requestedAnnual,
    );
    String annualText() => tester
        .widget<Text>(find.byKey(const Key('public-demo-hiring-offer-annual')))
        .data!;
    expect(annualText(), contains('希望どおり'));
    // 受けてくれる額まで下げる（成功率が「低」でない提示）.
    final index = views.indexWhere((v) => v.accepts);
    expect(index, greaterThanOrEqualTo(0));
    await _setSlider(tester, index);
    if (index != requestedAt) {
      expect(annualText(), isNot(contains('希望どおり')));
    }
    expect(
      find.text(
        '＝月給${PublicDemoAnnualIncome.monthlyMan(views[index].monthlySalary)}'
        '+賞与年2回・各${PublicDemoAnnualIncome.monthlyMan(views[index].bonusEach)}',
      ),
      findsOneWidget,
    );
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

  // 2026-12-23 定期テストプレイ: 採用の提示ボタンがキーボードでしか押せない.
  // 提示画面は「スクロールしない Column ＋ Spacer」で、内容（ひよりの止める
  // 一言・成功率の理由・移転の案内）が高さを超えると、下の「提示する」ボタンが
  // 画面の外へ押し出され、ポインタ（タップ・クリック）が届かなかった
  // （Tab キーのフォーカスだけが届く）。短い画面でも、提示ボタンは必ず画面内に
  // あり、タップで押せる.
  testWidgets('採用の提示: 短い画面でも「提示する」「見送る」「戻る」をタップで押せる', (tester) async {
    final board = _applicantBoard();
    final applicant = board.workflow.applicants.firstWhere(
      (a) => !a.hasBeenInterviewed && !a.hasJoined,
    );
    final subject = board.hiringSubjectFor(applicant.id)!;
    final save = _MemorySaveService(board);
    await _pump(tester, save);

    await _openTitled(tester, '${applicant.name}と面接するか');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    await _playQuestions(
      tester,
      _picks(subject, best: true),
      onReaction: (_) {},
    );
    await tester.tap(find.byKey(const Key('public-demo-hiring-to-offer')));
    await tester.pumpAndSettle();
    // 画面の高さが足りない端末（小さい画面・アドレスバーが出たブラウザ）.
    const viewport = Size(360, 520);
    tester.view.physicalSize = viewport;
    await tester.pumpAndSettle();
    // 希望の8割未満（ひよりが止める一言が出て、内容が一番高くなる提示）.
    tester
        .widget<Slider>(find.byKey(const Key('public-demo-hiring-offer-slider')))
        .onChanged!(0);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-hiring-hiyori-stop')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull, reason: '描画のはみ出しがない');

    for (final key in const [
      'public-demo-hiring-offer-submit',
      'public-demo-hiring-offer-decline',
      'public-demo-hiring-offer-back',
    ]) {
      final finder = find.byKey(Key(key));
      expect(finder, findsOneWidget, reason: key);
      final rect = tester.getRect(finder);
      expect(rect.bottom, lessThanOrEqualTo(viewport.height), reason: key);
      expect(rect.top, greaterThanOrEqualTo(0), reason: key);
      // ポインタが実際にそのボタンに届く（キーボードのフォーカスではなく）.
      final target = finder.evaluate().first.renderObject;
      final hits = tester.hitTestOnBinding(tester.getCenter(finder)).path;
      expect(
        hits.any((h) => h.target == target) ||
            hits.any(
              (h) =>
                  h.target is RenderBox &&
                  tester
                      .getRect(find.byKey(Key(key)))
                      .contains(tester.getCenter(finder)),
            ),
        isTrue,
        reason: '$key にタップが届く',
      );
    }
    // 「提示する」を実際にタップで押すと、結果へ進む.
    await tester.tap(find.byKey(const Key('public-demo-hiring-offer-submit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-hiring-result')), findsOneWidget);
  });

  testWidgets('入社を断られた画面に理由が出て、360×800 に収まる', (tester) async {
    final board = _applicantBoard();
    final applicant = board.workflow.applicants.firstWhere(
      (a) => !a.hasBeenInterviewed && !a.hasJoined,
    );
    final subject = board.hiringSubjectFor(applicant.id)!;
    final save = _MemorySaveService(board);
    await _pump(tester, save);
    await _openTitled(tester, '${applicant.name}と面接するか');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    await _playQuestions(
      tester,
      _picks(subject, best: false),
      onReaction: (_) {},
    );
    // 押す前から、見送ると面接が終わることが分かる.
    expect(find.text('見送る（面接終了）'), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-hiring-to-offer')));
    await tester.pumpAndSettle();
    expect(find.text('見送る（面接終了）'), findsOneWidget);
    await _setSlider(tester, 0);
    final view = save.aggregate.hiringOfferViews(applicant.id).first;
    expect(view.accepts, isFalse, reason: 'この盤面の最安の提示は断られる');
    await tester.tap(find.byKey(const Key('public-demo-hiring-offer-submit')));
    await tester.pumpAndSettle();

    expect(find.text('入社を断られた'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-hiring-decline-reasons')),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        '希望の年収${PublicDemoAnnualIncome.man(view.requestedAnnual)}より',
      ),
      findsOneWidget,
    );
    _expectFits(tester, '断られた結果');
  });

  testWidgets('見送ると面接が終わったことが結果に出る', (tester) async {
    final board = _applicantBoard();
    final applicant = board.workflow.applicants.firstWhere(
      (a) => !a.hasBeenInterviewed && !a.hasJoined,
    );
    final subject = board.hiringSubjectFor(applicant.id)!;
    final save = _MemorySaveService(board);
    await _pump(tester, save);
    await _openTitled(tester, '${applicant.name}と面接するか');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    await _playQuestions(
      tester,
      _picks(subject, best: true),
      onReaction: (_) {},
    );
    await tester.tap(
      find.byKey(const Key('public-demo-hiring-summary-decline')),
    );
    await tester.pumpAndSettle();
    expect(find.text('見送って面接終了'), findsOneWidget);
    expect(find.textContaining('面接はこれで終了です'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-hiring-decline-reasons')),
      findsNothing,
    );
    expect(
      save.aggregate.workflow.applicants
          .firstWhere((a) => a.id == applicant.id)
          .stage,
      PublicDemoApplicantStage.rejected,
    );
    _expectFits(tester, '見送りの結果');
  });

  testWidgets('スライダーを動かすと成功率・粗利・満足度が変わり、希望の8割未満はひよりが止める', (tester) async {
    final board = _applicantBoard(withRate: true);
    final applicant = board.workflow.applicants.firstWhere(
      (a) => !a.hasBeenInterviewed && !a.hasJoined,
    );
    final subject = board.hiringSubjectFor(applicant.id)!;
    final save = _MemorySaveService(board);
    await _pump(tester, save);
    await _openTitled(tester, '${applicant.name}と面接するか');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-interview')),
    );
    await tester.pumpAndSettle();
    await _playQuestions(
      tester,
      _picks(subject, best: true),
      onReaction: (_) {},
    );
    await tester.tap(find.byKey(const Key('public-demo-hiring-to-offer')));
    await tester.pumpAndSettle();

    final views = save.aggregate.hiringOfferViews(applicant.id);
    String textOf(String key) =>
        tester.widget<Text>(find.byKey(Key(key))).data!;
    final stop = find.byKey(const Key('public-demo-hiring-hiyori-stop'));

    // 単価の目安・粗利の行が、360×800 で切れずに出る.
    expect(
      tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.byKey(const Key('public-demo-hiring-offer-gross')),
              matching: find.byType(RichText),
            ),
          )
          .didExceedMaxLines,
      isFalse,
    );

    // 希望どおり: ひよりは止めない.
    expect(stop, findsNothing);
    final requestedGross = textOf('public-demo-hiring-offer-gross');
    final requestedSat = textOf('public-demo-hiring-offer-satisfaction');

    // 一番安い（希望の7割）: ひよりが「さすがに失礼です」. 見込みも変わる.
    await _setSlider(tester, 0);
    expect(stop, findsOneWidget);
    expect(find.textContaining('さすがに失礼です'), findsOneWidget);
    expect(textOf('public-demo-hiring-offer-gross'), isNot(requestedGross));
    expect(textOf('public-demo-hiring-offer-satisfaction'), isNot(requestedSat));
    expect(textOf('public-demo-hiring-offer-satisfaction'), contains('低め'));
    // 止めはしない: 提示ボタンは押せる.
    expect(
      tester
          .widget<FilledButton>(
            find.descendant(
              of: find.byKey(const Key('public-demo-hiring-offer-submit')),
              matching: find.byType(FilledButton),
            ),
          )
          .onPressed,
      isNotNull,
    );

    // 一番高い（希望の13割）: 満足度は高め、粗利は薄くなる.
    await _setSlider(tester, views.length - 1);
    expect(stop, findsNothing);
    expect(textOf('public-demo-hiring-offer-satisfaction'), contains('高め'));
    final lowGross = PublicDemoHiringOfferOutlook.of(
      annual: views.first.annualIncome,
      requestedAnnual: views.first.requestedAnnual,
      requestedMonthlySalary: applicant.requestedMonthlySalary,
      rateRange: board.preEntryRateRangeFor(applicant.id),
    ).grossLow!;
    final highGross = PublicDemoHiringOfferOutlook.of(
      annual: views.last.annualIncome,
      requestedAnnual: views.last.requestedAnnual,
      requestedMonthlySalary: applicant.requestedMonthlySalary,
      rateRange: board.preEntryRateRangeFor(applicant.id),
    ).grossLow!;
    expect(highGross, lessThan(lowGross));
  });

  testWidgets('聞き方を間違えると本音を聞けず、情報が少ないまま提示になる', (tester) async {
    final board = _applicantBoard();
    final applicant = board.workflow.applicants.firstWhere(
      (a) => !a.hasBeenInterviewed && !a.hasJoined,
    );
    final subject = board.hiringSubjectFor(applicant.id)!;
    final save = _MemorySaveService(board);
    await _pump(tester, save);
    await _openTitled(tester, '${applicant.name}と面接するか');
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
    await _openTitled(tester, '${applicant.name}と面接するか');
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
    await _openTitled(tester, '${applicant.name}との面接の続き');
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

  testWidgets('営業の応募者も同じ形: 面談 → 3問 → 提示（年収スライダー）', (tester) async {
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
    await _openTitled(tester, '営業の${sales.name}と面接するか');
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
    expect(
      find.byKey(const Key('public-demo-hiring-offer-slider')),
      findsOneWidget,
    );
    expect(find.textContaining('固定'), findsNothing);
    expect(find.textContaining('前職の年収'), findsOneWidget);
  });
}
