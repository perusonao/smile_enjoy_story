// 公開版通し検証（2026-12-20）の指摘への改修: 次期開始の導線・必須判断の
// 「あとで」・ガイド吹き出しとミッションの重なり・営業求人の常設入口・
// スキルシートの案件履歴（セーブ互換を含む）.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/domain/models/career_history_entry.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_first_ask.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_client_directory.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_groups.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_queue.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_person_profile.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_recovery_test_helpers.dart';
import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

class _Save extends PublicDemoSaveService {
  _Save(this.a);
  final PublicDemoAggregate a;
  @override
  Future<PublicDemoAggregate?> load() async => a;
  @override
  Future<void> save(PublicDemoAggregate x) async {}
  @override
  Future<bool> clear() async => true;
}

PublicDemoState _state(WidgetTester tester) =>
    (tester.state(find.byType(PublicDemo01PlaceholderScreen)) as dynamic).s
        as PublicDemoState;

Future<void> _pump(WidgetTester tester, PublicDemoAggregate a) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _Save(a),
        guideStore: PublicDemoGuideStore(enabledByDefault: true),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

PublicDemoAggregate _month(int month) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    1,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (a) {
      if (a.state.month == month) captured ??= a;
    },
  );
  return captured!;
}

void main() {
  // 体験版を年度末以降も続けるテストプレイ版（SES_TRIAL_UNLIMITED_YEARS=true）の
  // 動きを確かめる. 既定（リリース）は体験版1年.
  setUp(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = true);
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  setUp(() => PublicDemoStage4Rules.randomEventsEnabled = false);
  tearDown(() => PublicDemoStage4Rules.randomEventsEnabled = true);

  testWidgets('年度結果: 「2年目へ進む」で現金・社員を引き継いで5月でなく4月（2年目）が始まる', (tester) async {
    var a = publicDemoAggregateAtMonth(15);
    a = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    expect(a.state.fiscalYearCompleted, isTrue);
    await _pump(tester, a);
    await switchPublicDemoTab(tester, PublicDemoTab.accounting);
    final next = find.byKey(const Key('public-demo-year-end-continue-button'));
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    expect(find.text('2年目へ進む'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-year-end-replay-button')),
      findsOneWidget,
      reason: '4月からもう一度（従来の導線）も残る',
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    final s = _state(tester);
    expect(s.fiscalYearCompleted, isFalse);
    expect(s.month, 16);
    expect(s.year, 2);
    expect(s.cash, a.state.cash);
    expect(s.playMode.kind, PublicDemoPlayModeKind.fixedYears);
  });

  testWidgets('年度結果: これ以上続けられない遊び方では「新しい会社を最初から始める」が出る', (tester) async {
    addTearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);
    PublicDemoPlayMode.trialUnlimitedYearsForTesting = false;
    final done = PublicDemoStrategyBot.run(
      3,
      PublicDemoStrategyPolicy.standard,
      playMode: PublicDemoPlayMode.fixedYears(3),
      continueYears: 3,
    ).finalAggregate;
    if (!done.state.fiscalYearCompleted) return;
    expect(done.canContinueToNextYear, isFalse);
    await _pump(tester, done);
    await switchPublicDemoTab(tester, PublicDemoTab.accounting);
    final next = find.byKey(const Key('public-demo-year-end-next-term-button'));
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    expect(find.textContaining('新しい会社を最初から始める'), findsOneWidget);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-next-term-dialog')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('public-demo-next-term-confirm')));
    await tester.pumpAndSettle();
    final s = _state(tester);
    expect(s.fiscalYearCompleted, isFalse);
    expect(s.month, 4);
    expect(s.playMode.kind, PublicDemoPlayModeKind.fixedYears);
    expect(s.playMode.years, 3);
  });

  testWidgets('年度結果: ページ送り（4ページ・進捗ドット・万円表記・スクロールなし）', (tester) async {
    var a = publicDemoAggregateAtMonth(15);
    a = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    await _pump(tester, a);
    await switchPublicDemoTab(tester, PublicDemoTab.accounting);
    final open = find.byKey(const Key('public-demo-year-end-open-result'));
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    final sheet = find.byKey(const Key('public-demo-year-end-sheet'));
    expect(sheet, findsOneWidget);
    expect(find.byKey(const Key('public-demo-year-end-dots')), findsOneWidget);
    for (var page = 0; page < 4; page++) {
      final vertical = [
        for (final e
            in find
                .descendant(of: sheet, matching: find.byType(Scrollable))
                .evaluate())
          if ((e as StatefulElement).state is ScrollableState &&
              (e.state as ScrollableState).position.axis == Axis.vertical)
            (e.state as ScrollableState).position.maxScrollExtent,
      ];
      expect(vertical.every((x) => x == 0), isTrue, reason: 'page ${page + 1}');
      final texts = [
        for (final t in tester.widgetList<Text>(
          find.descendant(of: sheet, matching: find.byType(Text)),
        ))
          t.data ?? '',
      ];
      expect(
        texts.any((t) => t.contains('¥')),
        isFalse,
        reason: 'page ${page + 1}',
      );
      expect(tester.takeException(), isNull, reason: 'page ${page + 1}');
      if (page == 0) {
        expect(texts.any((t) => RegExp(r'^[−\d,]+万円$').hasMatch(t)), isTrue);
      }
      if (page < 3) {
        await tester.tap(
          find.byKey(const Key('public-demo-year-end-page-next')),
        );
        await tester.pumpAndSettle();
      }
    }
    expect(
      find.descendant(
        of: sheet,
        matching: find.byKey(const Key('public-demo-year-end-continue-button')),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-year-end-replay-button')),
      findsWidgets,
    );
    expect(
      find.byKey(const Key('public-demo-year-end-page-next')),
      findsNothing,
    );
  });

  testWidgets('取引先一覧: 上位会社とBPを分け、一覧から詳細へ（360×800・スクロールなし）', (tester) async {
    PublicDemoAggregate? game;
    PublicDemoStrategyBot.run(
      1,
      PublicDemoStrategyPolicy.growthWithLoan,
      continueYears: 2,
      onMonthStart: (a) {
        if (a.state.month <= 22) game = a;
      },
    );
    final g = game!;
    final entries = PublicDemoUpperClientEntry.of(g);
    expect(entries, isNotEmpty);
    // 新規開拓で増えた取引先も同じ一覧に入る.
    expect(
      entries.map((e) => e.clientId),
      containsAll(g.state.management.clientBook.trust.keys),
    );
    await _pump(tester, g);
    await tester.tap(find.byKey(const Key('public-demo-nav-sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-sales-clients-entry')));
    await tester.pumpAndSettle();
    final sheet = find.byKey(const Key('public-demo-client-directory-sheet'));
    expect(sheet, findsOneWidget);
    expect(find.textContaining('上位会社（'), findsOneWidget);
    expect(find.textContaining('協力会社のBP（'), findsOneWidget);
    void noScroll(String reason) {
      for (final e
          in find
              .descendant(of: sheet, matching: find.byType(Scrollable))
              .evaluate()) {
        final st = (e as StatefulElement).state as ScrollableState;
        if (st.position.axis == Axis.vertical) {
          expect(st.position.maxScrollExtent, 0, reason: reason);
        }
      }
      expect(tester.takeException(), isNull, reason: reason);
    }

    noScroll('list');
    final first = entries.first;
    await tester.tap(
      find.byKey(Key('public-demo-client-row-${first.clientId}')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(Key('public-demo-client-detail-${first.clientId}')),
      findsOneWidget,
    );
    // 信頼度は数値（0〜100）で出て、段階の名前も添える.
    expect(find.textContaining('/100'), findsWidgets);
    expect(find.textContaining(first.trust.label), findsWidgets);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(Key('public-demo-client-tab-$i')));
      await tester.pumpAndSettle();
      noScroll('upper tab $i');
    }
    await tester.tap(find.byKey(const Key('public-demo-client-back')));
    await tester.pumpAndSettle();
    final partners = PublicDemoPartnerCompanyEntry.of(g);
    if (partners.isNotEmpty) {
      await tester.tap(
        find.byKey(
          Key('public-demo-partner-row-${partners.first.companyName}'),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(Key('public-demo-client-tab-$i')));
        await tester.pumpAndSettle();
        noScroll('partner tab $i');
      }
    }
  });

  test('freshRun: 遊び方は同じまま、年ごとの記録と縮んだ最後の月を戻す', () {
    final goal = PublicDemoPlayMode.goal(
      PublicDemoGoalLevel.entry,
    ).endingAt(27).withYearValue(1, 123);
    final fresh = goal.freshRun;
    expect(fresh.kind, PublicDemoPlayModeKind.goal);
    expect(fresh.goal, PublicDemoGoalLevel.entry);
    expect(fresh.yearValues, isEmpty);
    expect(
      fresh.runEndMonth,
      PublicDemoPlayMode.goal(PublicDemoGoalLevel.entry).runEndMonth,
    );
    expect(
      PublicDemoPlayMode.fixedYears(2).freshRun,
      PublicDemoPlayMode.fixedYears(2),
    );
  });

  testWidgets('必須の判断は「あとで」と書かず、見送れない理由を書く', (tester) async {
    const must = PublicDemoPendingDecision(
      id: 'x',
      kind: PublicDemoDecisionKind.joinOffer,
      title: 'オファーを選ぶ',
      detail: 'd',
      costLabel: '',
      importance: 1,
      buttonLabel: '選ぶ',
    );
    const optional = PublicDemoPendingDecision(
      id: 'y',
      kind: PublicDemoDecisionKind.recruit,
      title: '求人を出すか',
      detail: 'd',
      costLabel: '',
      importance: 1,
      buttonLabel: '決める',
    );
    expect(must.mustDecide, isTrue);
    expect(optional.mustDecide, isFalse);
    Future<void> show(PublicDemoPendingDecision d) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PublicDemoDecisionEventCard(
            group: PublicDemoDecisionGroup.single(d),
            position: 1,
            total: 2,
          ),
        ),
      ),
    );
    await show(must);
    // 必須の判断に、見送れそうな「あとで」は出さない（順番を替えるだけと分かる文言）.
    expect(find.text('あとで'), findsNothing);
    expect(find.byKey(const Key('public-demo-queue-must')), findsOneWidget);
    expect(find.textContaining('月末まで'), findsOneWidget);
    await show(optional);
    expect(find.text('あとで'), findsOneWidget);
  });

  testWidgets('ガイドの吹き出しは今月のミッションと重ならない（360×800）', (tester) async {
    for (final month in [4, 5, 6, 9]) {
      await _pump(
        tester,
        month == 4 ? PublicDemoAggregate.initial(runSeed: 7) : _month(month),
      );
      final bubble = find.byKey(const Key('public-demo-guide-bubble'));
      final card = find.byKey(const Key('public-demo-next-action'));
      if (bubble.evaluate().isEmpty || card.evaluate().isEmpty) continue;
      final b = tester.getRect(bubble);
      final c = tester.getRect(card);
      expect(
        b.overlaps(c),
        isFalse,
        reason: '$month月: 吹き出し $b がミッションのカード $c を覆っている',
      );
      expect(c.bottom, lessThanOrEqualTo(800));
    }
  });

  testWidgets('営業タブに営業求人の常設の入口があり、見送ったあとも開ける', (tester) async {
    PublicDemoAggregate? scene;
    PublicDemoStrategyBot.run(
      // 2026-12-24: 面談の判定の修正で盤面が変わり、seed 7 にした.
      7,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (a) {
        if (scene == null && a.salesRecruitShown && a.state.month >= 8) {
          scene = a;
        }
      },
    );
    expect(scene, isNotNull, reason: '営業求人が開く盤面がある');
    await _pump(tester, scene!);
    await tester.tap(find.byKey(const Key('public-demo-nav-sales')));
    await tester.pumpAndSettle();
    final entry = find.byKey(const Key('public-demo-sales-recruit-entry'));
    expect(entry, findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.text('営業職の求人を出すか'), findsWidgets);
  });

  group('案件履歴（スキルシート）', () {
    test('古いセーブの案件経歴（新しい項目なし）はそのまま読める', () {
      final old = CareerHistoryEntry.fromJson(
        jsonDecode(
              jsonEncode({
                'id': 'c1',
                'projectName': 'P',
                'experienceMonths': 4,
              }),
            )
            as Map<String, dynamic>,
      );
      expect(old.monthlyRate, isNull);
      expect(old.padded, isFalse);
      expect(old.toJson().containsKey('monthlyRate'), isFalse);
    });

    test('新しい項目はセーブして読み戻せる', () {
      const e = CareerHistoryEntry(
        id: 'c',
        projectName: 'P',
        experienceMonths: 6,
        monthlyRate: 700000,
        endMonth: 11,
        workStyle: 'hybrid',
        endReason: '盛りがばれて終了',
        padded: true,
      );
      final back = CareerHistoryEntry.fromJson(
        jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>,
      );
      expect(back.monthlyRate, 700000);
      expect(back.endMonth, 11);
      expect(back.workStyle, 'hybrid');
      expect(back.endReason, '盛りがばれて終了');
      expect(back.padded, isTrue);
    });

    test('履歴のない社員は空、参画中の案件は先頭に出る', () {
      final fresh = PublicDemoAggregate.initial(runSeed: 5);
      expect(PublicDemoCareerRow.of(fresh, 'eng-01'), isEmpty);
      PublicDemoAggregate? working;
      PublicDemoStrategyBot.run(
        3,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: (a) {
          if (working == null && a.workflow.assignments.isNotEmpty) {
            working = a;
          }
        },
      );
      final id = working!.workflow.assignments.first.engineerId;
      final rows = PublicDemoCareerRow.of(working!, id);
      expect(rows, isNotEmpty);
      expect(rows.first.current, isTrue);
      expect(rows.first.rate, endsWith('万円/月'));
      expect(rows.first.clientName, isNotEmpty);
    });

    test('終わった案件は単価・終わり方つきで残り、1年の通しで壊れない', () {
      var withHistory = 0;
      // 単価交渉の失敗は同条件の更新にフォールバックする（2026-12-29）ので、
      // 契約が終わる回はシードによって違う. 終わる回が出るまで通しで遊ぶ.
      for (var seed = 7; seed < 27 && withHistory == 0; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
          onMonthStart: (a) {
            for (final r in a.state.engineerRuntimes) {
              for (final e in r.careerHistory) {
                expect(e.monthlyRate, isNotNull);
                expect(e.endReason, isNotNull);
                withHistory++;
              }
              for (final e in r.careerHistory) {
                final back = CareerHistoryEntry.fromJson(
                  jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>,
                );
                expect(back.monthlyRate, e.monthlyRate);
                expect(back.endReason, e.endReason);
              }
            }
          },
        );
      }
      expect(withHistory, greaterThan(0), reason: '1年のうちに契約が終わる案件がある');
    });
  });

  testWidgets('帰社日: 月を進める前に決めさせ、4択が360×800に収まる', (tester) async {
    final a = _month(8)
        .answerFirstAsk(PublicDemoFirstAsk.clients)
        .answerFirstAsk(PublicDemoFirstAsk.recruitment);
    await _pump(tester, a);
    await tester.tap(find.byKey(const Key('public-demo-monthly-primary-cta')));
    await tester.pumpAndSettle();
    final decide = find.byKey(const Key('public-demo-queue-decide'));
    if (decide.evaluate().isNotEmpty) {
      await tester.tap(decide);
      await tester.pumpAndSettle();
    }
    expect(
      find.byKey(const Key('public-demo-decision-sheet-return-day-monthly')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    expect(_state(tester).month, 8, reason: '選ぶまで月は進まない');
  });
}
