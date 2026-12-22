// 公開版通し検証（2026-12-20）の追加確認: 今回追加・変更した画面が 360×800 で
// スクロールなし（シート内の縦スクロールが0・はみ出しなし）に収まる.
// 対象: 帰社日の強制イベント、帰社日のやること（退職者挨拶つきの最大7択を含む）、
// 営業の評価（2月）、営業担当の成績3軸の管理パネル.
// （取引先一覧・詳細と年度末結果のページ送りは audit_1220_fixes_test.dart）.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_return_day_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_recovery_test_helpers.dart';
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

void _size(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// [spec] を強制シートとして開き、中の縦スクロールが0であることを確かめる.
Future<void> _expectSheetFits(
  WidgetTester tester,
  PublicDemoDecisionSpec spec,
  String reason,
) async {
  _size(tester);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: SesTheme.build(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () =>
                  showPublicDemoDecisionSheet(context, spec, forced: true),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  final sheet = find.byKey(Key('public-demo-decision-sheet-${spec.id}'));
  expect(sheet, findsOneWidget, reason: reason);
  final state = tester.state<ScrollableState>(
    find.descendant(of: sheet, matching: find.byType(Scrollable)).first,
  );
  expect(
    state.position.maxScrollExtent,
    0,
    reason: '$reason（${spec.options.length}択）',
  );
  expect(tester.takeException(), isNull, reason: reason);
}

PublicDemoPendingDecision _pending(PublicDemoAggregate a, String id) =>
    PublicDemoDecisions.of(a).firstWhere((d) => d.id == id);

void main() {
  setUp(() => PublicDemoStage4Rules.randomEventsEnabled = false);
  tearDown(() => PublicDemoStage4Rules.randomEventsEnabled = true);

  testWidgets('帰社日の強制イベント（初回の4択）が収まる', (tester) async {
    final a = publicDemoAggregateAtMonth(8, runSeed: 1);
    await _expectSheetFits(
      tester,
      PublicDemoDecisions.specFor(a, _pending(a, 'return-day-monthly')),
      '帰社日 初回',
    );
  });

  testWidgets('帰社日の強制イベント（「前回と同じ」つき）が収まる', (tester) async {
    final first = publicDemoAggregateAtMonth(8, runSeed: 1);
    final decision = _pending(first, 'return-day-monthly');
    var a = first.chooseReturnDay(
      PublicDemoReturnDayPolicy.forced,
      markChosen: true,
    );
    a = a.closeOrdinaryMonth(monthlyExpenses: 10000);
    await _expectSheetFits(
      tester,
      PublicDemoDecisions.specFor(a, decision),
      '帰社日 前回あり',
    );
  });

  testWidgets('帰社日のやること（退職者挨拶つきの最大択）が収まる', (tester) async {
    final plain = publicDemoAggregateAtMonth(
      8,
      runSeed: 1,
    ).chooseReturnDay(PublicDemoReturnDayPolicy.voluntary, markChosen: true);
    // 今月退職する人（退職の相談を受け入れた）がいる月を、JSONで作る.
    final json = jsonDecode(jsonEncode(plain.toJson())) as Map<String, dynamic>;
    final state = json['state'] as Map<String, dynamic>;
    final management = <String, dynamic>{
      ...((state['management'] as Map?)?.cast<String, dynamic>() ?? {}),
    };
    final leaverId = plain.workflow.engineers.first.id;
    management['contractTalks'] = {
      'consultations': [
        {
          'engineerId': leaverId,
          'kind': 'quitCompany',
          'reason': 'lowPay',
          'month': plain.state.month,
          'heard': true,
          'response': 'acceptResignation',
        },
      ],
    };
    state['management'] = management;
    final withLeaver = PublicDemoAggregate.fromJson(json);
    expect(withLeaver.returnDayLeavers, [leaverId], reason: '退職者がいる月');
    final base = withLeaver;
    final spec = PublicDemoDecisions.specFor(
      base,
      _pending(base, 'return-day-activity-monthly'),
    );
    // 退職者がいる月は、挨拶が加わって択が最大になる.

    await _expectSheetFits(tester, spec, '帰社日のやること（退職者あり）');
    // 退職者なしの月も確かめる.
    {
      final p = plain;
      await _expectSheetFits(
        tester,
        // 退職者・新入社員のいない月は判断に出ない（前回が自動で続く）ので、
        // 帰社日の札から開くシート（2026-12-22）で確かめる.
        PublicDemoDecisions.specFor(
          p,
          PublicDemoReturnDayDecisions.activityChangeDecision(p)!,
        ),
        '帰社日のやること',
      );
    }
  });

  PublicDemoAggregate february(List<int> record) {
    final base = publicDemoAggregateAtMonth(14, runSeed: 1);
    final json = jsonDecode(jsonEncode(base.toJson())) as Map<String, dynamic>;
    final state = json['state'] as Map<String, dynamic>;
    state['management'] = <String, dynamic>{
      ...((state['management'] as Map?)?.cast<String, dynamic>() ?? {}),
      'salesRepHiredMonth': 5,
      'salesRecords': {'sales-rep': record},
    };
    return PublicDemoAggregate.fromJson(json);
  }

  testWidgets('2月の営業の評価（給与改定）が収まる', (tester) async {
    final a = february([3, 5, 2, 3]);
    final d = PublicDemoDecisions.of(
      a,
    ).firstWhere((x) => x.kind == PublicDemoDecisionKind.salesReview);
    await _expectSheetFits(tester, PublicDemoDecisions.specFor(a, d), '営業の評価');
  });

  testWidgets('営業担当の成績3軸の管理パネルが、横にはみ出さず中にスクロールがない', (tester) async {
    final a = february([3, 5, 2, 3]);
    _size(tester);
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
    await switchPublicDemoTab(tester, PublicDemoTab.sales);
    final record = find.byKey(const Key('public-demo-sales-record-sales-rep'));
    await tester.scrollUntilVisible(
      record,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(record, findsOneWidget);
    expect(find.textContaining('①新規開拓'), findsOneWidget);
    expect(find.textContaining('②信頼関係'), findsOneWidget);
    expect(find.textContaining('③案件に提案する'), findsOneWidget);
    final panel = find.byKey(const Key('public-demo-management-panel'));
    expect(
      find.descendant(of: panel, matching: find.byType(Scrollable)),
      findsNothing,
      reason: 'パネルの中に縦スクロールはない',
    );
    final box = tester.getRect(record);
    expect(box.left, greaterThanOrEqualTo(0));
    expect(box.right, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });
}
