// 精算幅（2026-12-27）: 案件を比べる画面で、単価のすぐ横に精算幅が出て、
// 360×800 ではみ出さないことを確かめる.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_settlement.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_join_offer_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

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

PublicDemoAggregate _twoHeldOffers(int seed) {
  var a = PublicDemoAggregate.initial(runSeed: seed);
  for (final project in a.projectCandidatesForMonth(4, count: 2)) {
    a = a
        .proposeOfferCandidate(engineerId: 'eng-01', projectId: project.id)
        .evaluatePartnerInterviewForCandidate(
          engineerId: 'eng-01',
          projectId: project.id,
        )
        .evaluateClientInterviewForCandidate(
          engineerId: 'eng-01',
          projectId: project.id,
        );
  }
  return a;
}

void main() {
  testWidgets('営業タブの案件カード: 単価の横に精算幅', (tester) async {
    _size(tester);
    final a = PublicDemoAggregate.initial(runSeed: 1);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(saveService: _Save(a)),
      ),
    );
    await tester.pumpAndSettle();
    // 共通ヘルパーは「詳しく見る」まで開くので、標準のカードはタブを直接押す.
    await tester.tap(find.byKey(PublicDemoTab.sales.navKey));
    await tester.pumpAndSettle();

    var checked = 0;
    for (final candidate in a.projectCandidatesForMonth(4)) {
      final price = find.byKey(
        Key('public-demo-project-rate-${candidate.id}'),
      );
      if (price.evaluate().isEmpty) continue;
      final text = tester.widget<Text>(price).textSpan!.toPlainText();
      expect(text, contains('単価'));
      expect(
        text,
        contains('精算${candidate.project.settlementRange.label}'),
      );
      final rect = tester.getRect(price);
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(360));
      checked++;
    }
    expect(checked, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('参画先の比較: 単価の下に精算幅', (tester) async {
    _size(tester);
    final a = _twoHeldOffers(1);
    final offers = PublicDemoOfferSummary.heldOf(a, 'eng-01');
    expect(offers, hasLength(2));
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPublicDemoJoinOffer(
                context,
                aggregate: a,
                engineerId: 'eng-01',
                canProposeMore: true,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    for (final offer in offers) {
      final range = find.byKey(
        Key('public-demo-join-offer-settlement-${offer.projectId}'),
      );
      expect(range, findsOneWidget);
      expect(tester.widget<Text>(range).data, '精算${offer.settlement.label}');
      expect(tester.getRect(range).right, lessThanOrEqualTo(360));
      expect(
        tester
            .widget<Text>(
              find.byKey(
                Key('public-demo-join-offer-scenario-${offer.projectId}'),
              ),
            )
            .data,
        PublicDemoSettlement.scenarioLine(offer.rate, offer.settlement),
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('候補案件の比較画面: 単価の横に精算幅と繁忙・閑散の受取', (tester) async {
    _size(tester);
    final a = _twoHeldOffers(1);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: PublicDemo01PlaceholderScreen(saveService: _Save(a)),
      ),
    );
    await tester.pumpAndSettle();
    await switchPublicDemoTab(tester, PublicDemoTab.employees);
    final open = find.byKey(
      const Key('public-demo-offer-comparison-open-eng-01'),
    );
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    for (final candidate in a.offerCandidatesForEngineer('eng-01')) {
      final line = find.byKey(
        Key('public-demo-offer-comparison-settlement-${candidate.projectId}'),
      );
      await tester.ensureVisible(line);
      expect(
        tester.widget<Text>(line).data,
        contains('繁忙${PublicDemoSettlement.busyHours}h'),
      );
    }
    expect(find.textContaining('精算'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
