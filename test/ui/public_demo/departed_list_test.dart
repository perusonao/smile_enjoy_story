// 退職の記録（Owner決定 2026-12-21）: 社員タブの「退職した人」一覧と、
// 年度結果のその年の退職者. 360×800 でスクロールしない。退職の記録が無い
// 古いセーブでも壊れない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_departed.dart';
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

Future<void> _tab(WidgetTester tester, PublicDemoTab tab) async {
  await tester.tap(find.byKey(tab.navKey));
  await tester.pumpAndSettle();
}

double _maxScroll(WidgetTester tester, {Finder? within}) {
  var max = 0.0;
  final scrollables = within == null
      ? find.byType(Scrollable)
      : find.descendant(of: within, matching: find.byType(Scrollable));
  for (final element in scrollables.evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis == Axis.vertical && position.hasContentDimensions) {
      if (position.maxScrollExtent > max) max = position.maxScrollExtent;
    }
  }
  return max;
}

/// 盤面の退職の記録を [departures] に差し替える（保存形式を通すので本物と同じ）.
PublicDemoAggregate _withDepartures(
  PublicDemoAggregate a,
  List<Map<String, Object?>> departures, {
  bool dropEvents = false,
}) {
  final json = a.toJson();
  final state = Map<String, dynamic>.from(json['state'] as Map);
  final management = Map<String, dynamic>.from(
    (state['management'] as Map?) ?? const {},
  );
  management['departures'] = departures;
  if (dropEvents) management['events'] = <Object?>[];
  state['management'] = management;
  return PublicDemoAggregate.fromJson({...json, 'state': state});
}

Map<String, Object?> _departure(
  String id,
  String name,
  int month, {
  String? reason,
  int? joinedMonth,
}) => {
  'engineerId': id,
  'name': name,
  'month': month,
  'monthlySalary': 320000,
  'wasFounder': false,
  if (reason != null) 'reason': reason,
  if (joinedMonth != null) 'joinedMonth': joinedMonth,
};

/// 社員が [count] 人以上いる盤面（なければ、いちばん人数の多い盤面）.
PublicDemoAggregate _crowdedBoard(int count) {
  PublicDemoAggregate? best;
  for (final seed in [3, 5, 8, 11, 14, 17, 20, 23, 26]) {
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      continueYears: 3,
      onMonthStart: (a) {
        if (best == null ||
            a.workflow.engineers.length > best!.workflow.engineers.length) {
          best = a;
        }
      },
    );
    if (best!.workflow.engineers.length >= count) break;
  }
  return best!;
}

void main() {
  // 体験版を年度末以降も続けるテストプレイ版（SES_TRIAL_UNLIMITED_YEARS=true）の
  // 動きを確かめる. 既定（リリース）は体験版1年.
  setUp(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = true);
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  setUp(() => PublicDemoStage4Rules.randomEventsEnabled = false);
  tearDown(() => PublicDemoStage4Rules.randomEventsEnabled = true);

  group('表示データ', () {
    test('退職した年月・在籍期間・理由を1行ずつ読める', () {
      const m = PublicDemoManagementState(
        departures: [
          PublicDemoDeparture(
            engineerId: 'a',
            name: '田中 太郎',
            month: 16, // 2年目の4月
            monthlySalary: 300000,
            wasFounder: false,
            reason: PublicDemoDepartureReason.salary,
            joinedMonth: 6,
          ),
          PublicDemoDeparture(
            engineerId: 'eng-02',
            name: '鈴木 葵',
            month: 12,
            monthlySalary: 300000,
            wasFounder: true,
            reason: PublicDemoDepartureReason.waiting,
          ),
          PublicDemoDeparture(
            engineerId: 'old',
            name: '古い 記録',
            month: 9,
            monthlySalary: 300000,
            wasFounder: false,
          ),
        ],
      );
      final list = PublicDemoDepartedData.of(m);
      expect(list.map((d) => d.engineerId), ['a', 'eng-02', 'old']);
      expect(list[0].monthLabel, '2年目 4月');
      expect(list[0].tenureLabel, '在籍 11か月');
      expect(list[0].reasonLabel, PublicDemoDepartureReason.salary.label);
      expect(list[1].monthLabel, '1年目 12月');
      expect(list[1].tenureLabel, '在籍 9か月');
      // 古い記録: 入社月も理由も無い → 不明と書く（作り話をしない）.
      expect(list[2].tenureLabel, PublicDemoDepartedData.unknownTenure);
      expect(list[2].reasonLabel, PublicDemoDepartedData.unknownReason);
    });

    test('在籍期間は12か月から「年」で書く', () {
      expect(PublicDemoDepartedData.tenureLabelOf(1), '在籍 1か月');
      expect(PublicDemoDepartedData.tenureLabelOf(12), '在籍 1年');
      expect(PublicDemoDepartedData.tenureLabelOf(15), '在籍 1年3か月');
      expect(PublicDemoDepartedData.tenureLabelOf(null), '在籍期間は不明');
    });

    test('年度を指定すると、その年度の退職者だけ', () {
      const m = PublicDemoManagementState(
        departures: [
          PublicDemoDeparture(
            engineerId: 'y1',
            name: '一年目',
            month: 15,
            monthlySalary: 1,
            wasFounder: false,
          ),
          PublicDemoDeparture(
            engineerId: 'y2',
            name: '二年目',
            month: 16,
            monthlySalary: 1,
            wasFounder: false,
          ),
        ],
      );
      expect(PublicDemoDepartedData.of(m, year: 1).map((d) => d.name), ['一年目']);
      expect(PublicDemoDepartedData.of(m, year: 2).map((d) => d.name), ['二年目']);
      expect(PublicDemoDepartedData.of(m), hasLength(2));
    });

    test('理由の記録が無い古い記録は、その月の退職の出来事の文面から読む', () {
      const departure = PublicDemoDeparture(
        engineerId: 'a',
        name: '田中 太郎',
        month: 9,
        monthlySalary: 1,
        wasFounder: false,
      );
      PublicDemoManagementState with_(
        PublicDemoManagementEventKind kind,
        String text,
      ) => PublicDemoManagementState(
        departures: const [departure],
        events: [
          PublicDemoManagementEvent(
            month: 9,
            kind: kind,
            text: text,
            engineerId: 'a',
          ),
        ],
      );
      expect(
        with_(
          PublicDemoManagementEventKind.departure,
          '田中 太郎が母国へ帰国した（満足度20）',
        ).departureReasonOf(departure),
        PublicDemoDepartureReason.returnHome,
      );
      expect(
        with_(
          PublicDemoManagementEventKind.suddenQuit,
          '退職代行から連絡：田中 太郎は今日で退職（満足度10/100）',
        ).departureReasonOf(departure),
        PublicDemoDepartureReason.agency,
      );
      expect(
        with_(
          PublicDemoManagementEventKind.departure,
          '田中 太郎が退職した（満足度20/100）',
        ).departureReasonOf(departure),
        PublicDemoDepartureReason.lowSatisfaction,
      );
      expect(
        const PublicDemoManagementState(
          departures: [departure],
        ).departureReasonOf(departure),
        isNull,
      );
    });
  });

  group('社員タブ', () {
    testWidgets('退職した人がいなくても入口は常に出て、押すと空表示が開く（スクロールなし）', (tester) async {
      await _pump(tester, publicDemoAggregateAtMonth(8));
      await _tab(tester, PublicDemoTab.employees);
      final entry = find.byKey(const Key('public-demo-departed-entry'));
      expect(entry, findsOneWidget);
      expect(find.textContaining('退職した人 0名'), findsOneWidget);
      expect(_maxScroll(tester), 0);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-departed-empty')),
        findsOneWidget,
      );
      expect(find.textContaining('まだ退職した人はいません'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('人数が多くても、入口が出て360×800でスクロールしない。押すと一覧が開く', (tester) async {
      final board = _crowdedBoard(7);
      expect(board.workflow.engineers.length, greaterThanOrEqualTo(7));
      final game = _withDepartures(board, [
        _departure(
          'gone-1',
          '田中 太郎',
          board.state.month,
          reason: 'salary',
          joinedMonth: 6,
        ),
        _departure(
          'gone-2',
          '山田 花子',
          board.state.month - 1,
          reason: 'returnHome',
          joinedMonth: 7,
        ),
        _departure('gone-3', '佐々木 次郎', board.state.month - 2),
      ]);
      await _pump(tester, game);
      await _tab(tester, PublicDemoTab.employees);
      final entry = find.byKey(const Key('public-demo-departed-entry'));
      expect(entry, findsOneWidget);
      expect(find.textContaining('退職した人 3名'), findsOneWidget);
      expect(
        _maxScroll(tester),
        0,
        reason: '${board.workflow.engineers.length}人＋退職3名',
      );
      expect(tester.takeException(), isNull);

      await tester.tap(entry);
      await tester.pumpAndSettle();
      final sheet = find.byKey(const Key('public-demo-departed-sheet'));
      expect(sheet, findsOneWidget);
      expect(find.text('退職した人（3名）'), findsOneWidget);
      // 新しい順. 顔・名前・年月・在籍期間・理由が出る.
      final rows = find.byKey(const Key('public-demo-departed-row-gone-1'));
      expect(rows, findsOneWidget);
      expect(find.text('田中 太郎'), findsOneWidget);
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('public-demo-departed-when-gone-1')),
            )
            .data,
        contains('に退職・在籍'),
      );
      expect(find.text(PublicDemoDepartureReason.salary.label), findsOneWidget);
      expect(
        find.text(PublicDemoDepartureReason.returnHome.label),
        findsOneWidget,
      );
      // 古い記録（理由なし・入社月なし）も壊れずに出る.
      expect(find.text(PublicDemoDepartedData.unknownReason), findsOneWidget);
      expect(
        find.textContaining(PublicDemoDepartedData.unknownTenure),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('「詳しい操作」の画面にも、退職した人の入口が出る', (tester) async {
      final game = _withDepartures(publicDemoAggregateAtMonth(8), [
        _departure('gone-1', '田中 太郎', 8, reason: 'waiting', joinedMonth: 6),
      ]);
      await _pump(tester, game);
      await switchPublicDemoTab(tester, PublicDemoTab.employees);
      final entry = find.byKey(const Key('public-demo-departed-entry'));
      await tester.ensureVisible(entry);
      expect(entry, findsOneWidget);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text('退職した人（1名）'), findsOneWidget);
      expect(
        find.text(PublicDemoDepartureReason.waiting.label),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('退職者が多いときは、一覧のシートの中でスクロールして全員を見られる', (tester) async {
      final board = publicDemoAggregateAtMonth(8);
      final game = _withDepartures(board, [
        for (var i = 0; i < 12; i++)
          _departure('gone-$i', '退職者$i', 8, reason: 'lowSatisfaction'),
      ]);
      await _pump(tester, game);
      await _tab(tester, PublicDemoTab.employees);
      await tester.tap(find.byKey(const Key('public-demo-departed-entry')));
      await tester.pumpAndSettle();
      expect(find.text('退職した人（12名）'), findsOneWidget);
      // 最後の1人は、スクロールすると見える.
      final last = find.byKey(const Key('public-demo-departed-row-gone-0'));
      await tester.scrollUntilVisible(
        last,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('public-demo-departed-sheet')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(last, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('年度結果', () {
    Future<void> openYearEnd(WidgetTester tester, PublicDemoAggregate a) async {
      await _pump(tester, a);
      await switchPublicDemoTab(tester, PublicDemoTab.accounting);
      final open = find.byKey(const Key('public-demo-year-end-open-result'));
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      // 2ページ目「資金と人員」.
      await tester.tap(find.byKey(const Key('public-demo-year-end-page-next')));
      await tester.pumpAndSettle();
    }

    PublicDemoAggregate yearEnd(List<Map<String, Object?>> departures) {
      final a = _withDepartures(publicDemoAggregateAtMonth(15), departures);
      return a.closeOrdinaryMonth(monthlyExpenses: 10000);
    }

    testWidgets('退職がなければ、退職の欄を出さない', (tester) async {
      await openYearEnd(tester, yearEnd(const []));
      expect(
        find.byKey(const Key('public-demo-year-end-departed')),
        findsNothing,
      );
      expect(find.textContaining('この一年の退職'), findsNothing);
      final sheet = find.byKey(const Key('public-demo-year-end-sheet'));
      expect(_maxScroll(tester, within: sheet), 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('その年の退職者が、顔・名前・月・在籍期間・理由つきで出る', (tester) async {
      await openYearEnd(
        tester,
        yearEnd([
          _departure('gone-1', '田中 太郎', 12, reason: 'waiting', joinedMonth: 6),
          _departure('gone-2', '山田 花子', 10, reason: 'returnHome'),
        ]),
      );
      expect(
        find.byKey(const Key('public-demo-year-end-departed')),
        findsOneWidget,
      );

      expect(
        find.byKey(const Key('public-demo-departed-row-gone-1')),
        findsOneWidget,
      );
      expect(find.textContaining('1年目 12月・在籍 7か月'), findsOneWidget);
      expect(
        find.text(PublicDemoDepartureReason.waiting.label),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-year-end-departed-more')),
        findsNothing,
      );
      final sheet = find.byKey(const Key('public-demo-year-end-sheet'));
      expect(_maxScroll(tester, within: sheet), 0, reason: '2名');
      expect(tester.takeException(), isNull);
    });

    testWidgets('退職者が多いときは2名まで並べ、「ほか」から全員の一覧へ。スクロールなし', (tester) async {
      await openYearEnd(
        tester,
        yearEnd([
          _departure('g1', '一人目', 12, reason: 'waiting', joinedMonth: 6),
          _departure('g2', '二人目', 11, reason: 'salary', joinedMonth: 6),
          _departure('g3', '三人目', 10, reason: 'returnHome', joinedMonth: 6),
          _departure('g4', '四人目', 9),
        ]),
      );

      expect(
        find.byKey(const Key('public-demo-departed-row-g1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-departed-row-g3')),
        findsNothing,
      );
      final sheet = find.byKey(const Key('public-demo-year-end-sheet'));
      expect(_maxScroll(tester, within: sheet), 0, reason: '4名');
      expect(tester.takeException(), isNull);

      final more = find.byKey(const Key('public-demo-year-end-departed-more'));
      expect(find.text('ほか2名を見る'), findsOneWidget);
      await tester.tap(more);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-departed-sheet')),
        findsOneWidget,
      );
      expect(find.text('この一年の退職（4名）'), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-departed-row-g4')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
