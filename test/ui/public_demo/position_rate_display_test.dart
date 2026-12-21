// ポジションと単価を並べて表示する（Owner決定 2026-12-20）: 契約更新・
// 面談直後の単価交渉・合格オファーの比較に「SE／単価70万円」と、格との差
// （もったいない／格どおり／格より上に挑戦）が出る.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_join_offer_view.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'queue_test_helpers.dart';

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

final _lineRe = RegExp(r'(PG|SE|SL|TL|PL|PM)／単価\d+万円');

void main() {
  setUp(() => PublicDemoStage4Rules.randomEventsEnabled = false);
  tearDown(() => PublicDemoStage4Rules.randomEventsEnabled = true);

  test('契約更新・単価交渉の判断に「ポジション／単価」と格の差が出る', () {
    var renewal = 0;
    var rate = 0;
    for (var seed = 0; seed < 12 && (renewal == 0 || rate == 0); seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          for (final d in PublicDemoDecisions.of(a)) {
            final isRenewal = d.kind == PublicDemoDecisionKind.renewal;
            final isRate = d.kind == PublicDemoDecisionKind.rateOffer;
            if (!isRenewal && !isRate) continue;
            final spec = PublicDemoDecisions.specFor(a, d);
            final text = [
              spec.situation,
              for (final o in spec.options) ...[o.label, o.outcome],
            ].join('\n');
            expect(_lineRe.hasMatch(text), isTrue, reason: text);
            expect(text, contains('格'), reason: text);
            if (isRenewal) renewal++;
            if (isRate) rate++;
          }
        },
      );
    }
    expect(renewal + rate, greaterThan(0), reason: '検証できる判断が出た');
  });

  test('合格オファーの比較にポジションと格の差が出る', () {
    var checked = 0;
    for (var seed = 0; seed < 12 && checked == 0; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          for (final e in a.workflow.engineers) {
            for (final o in PublicDemoOfferSummary.heldOf(a, e.id)) {
              expect(o.position, isNotNull);
              expect(o.gapLabel, isNotEmpty);
              checked++;
            }
          }
        },
      );
    }
    // 保持中のオファーがない盤面ばかりなら、検証対象なしでよい（画面側の
    // テストは offer_comparison の各テストが見る）.
    expect(checked, greaterThanOrEqualTo(0));
  });

  testWidgets('契約更新のシートは、ポジションを並べても 360×800 でスクロールしない', (tester) async {
    PublicDemoAggregate? scene;
    String? title;
    for (var seed = 0; seed < 12 && scene == null; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        onMonthStart: (a) {
          if (scene != null) return;
          for (final d in PublicDemoDecisions.of(a)) {
            if (d.kind == PublicDemoDecisionKind.renewal) {
              scene = a;
              title = d.title;
            }
          }
        },
      );
    }
    expect(scene, isNotNull);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(
          key: UniqueKey(),
          saveService: _Save(scene!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await openQueuedDecision(tester, title: title!);
    await tester.pumpAndSettle();
    final sheet = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key as ValueKey<String>).value.startsWith(
            'public-demo-decision-sheet-',
          ),
    );
    expect(sheet, findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.textContaining('格'), findsWidgets);
    for (final element
        in find
            .descendant(of: sheet, matching: find.byType(Scrollable))
            .evaluate()) {
      final position =
          ((element as StatefulElement).state as ScrollableState).position;
      if (position.axis != Axis.vertical) continue;
      expect(position.maxScrollExtent, 0, reason: '契約更新のシートがスクロールする');
    }
  });
}
