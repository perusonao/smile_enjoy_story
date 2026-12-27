// 紹介手当（2026-12-27）: 社員タブの入口・シート・応募者カードが 360×800 に
// 収まる.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_referral.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_referral_scenario.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;
  PublicDemoAggregate? saved;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async => saved = aggregate;

  @override
  Future<bool> clear() async => true;
}

const _size = Size(360, 800);

Future<_FixedSaveService> _openEmployees(
  WidgetTester tester,
  PublicDemoAggregate game, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  final service = _FixedSaveService(game);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
  await tester.pumpAndSettle();
  return service;
}

void _expectInside(WidgetTester tester, Finder finder) {
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(_size.width));
  expect(rect.bottom, lessThanOrEqualTo(_size.height));
}

void main() {
  final scenario = PublicDemoReferralScenario.find();
  final chip = find.byKey(const Key('public-demo-referral-entry'));

  testWidgets('4月は入口を出さない', (tester) async {
    await _openEmployees(tester, PublicDemoAggregate.initial(runSeed: 7));
    expect(chip, findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final textScale in [1.0, 1.3, 2.0]) {
    testWidgets('入口からシートで額を選ぶ（文字 $textScale 倍）', (tester) async {
      final service = await _openEmployees(
        tester,
        scenario.introduced,
        textScale: textScale,
      );
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      _expectInside(tester, chip);
      expect(find.text('紹介 30万'), findsOneWidget);

      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-referral-sheet')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      for (final option in PublicDemoReferralAllowance.values) {
        final button = find.byKey(
          Key('public-demo-referral-option-${option.name}'),
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        _expectInside(tester, button);
      }
      // 2回払いの配分が各ランクに出る.
      for (final option in [
        PublicDemoReferralAllowance.standard,
        PublicDemoReferralAllowance.high,
      ]) {
        expect(find.textContaining(option.splitLabel), findsOneWidget);
      }
      final standard = find.byKey(
        const Key('public-demo-referral-option-standard'),
      );
      await tester.ensureVisible(standard);
      await tester.tap(standard);
      await tester.pumpAndSettle();
      expect(find.text('紹介 10万'), findsOneWidget);
      expect(
        service.saved?.referralAllowance,
        PublicDemoReferralAllowance.standard,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('応募者カードに紹介した社員が出る（文字 $textScale 倍）', (tester) async {
      final game = scenario.introduced;
      final referral = game.management.referrals.single;
      await _openEmployees(tester, game, textScale: textScale);
      final card = find.byKey(
        Key('public-demo-candidate-card-${referral.applicantId}'),
      );
      await tester.scrollUntilVisible(
        card,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: card,
          matching: find.textContaining(
            '${referral.referrerName}さんの紹介',
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
      _expectInside(tester, card);
      expect(tester.takeException(), isNull);
    });
  }
}
