import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_summer_bonus_plan.dart';

/// 賞与の査定画面（Owner決定 2026-12-21）が開いている状態から、全員を
/// [plan] にして決める（画面の「全員 出さない」「全員 標準」→「決める」）.
Future<void> decideBonusForAll(
  WidgetTester tester,
  PublicDemoSummerBonusPlan plan,
) async {
  final all = switch (plan) {
    PublicDemoSummerBonusPlan.none => 'public-demo-bonus-all-none',
    _ => 'public-demo-bonus-all-standard',
  };
  await tester.ensureVisible(find.byKey(Key(all)));
  await tester.tap(find.byKey(Key(all)));
  await tester.pump();
  final confirm = find.byKey(const Key('public-demo-bonus-confirm'));
  await tester.ensureVisible(confirm);
  await tester.tap(confirm);
  await tester.pumpAndSettle();
}

/// 全員なし（賞与を出さない）で決める.
Future<void> tapBonusNone(WidgetTester tester) =>
    decideBonusForAll(tester, PublicDemoSummerBonusPlan.none);

/// 賞与の査定画面が開いている.
Finder get bonusSheetFinder => find.byKey(const Key('public-demo-bonus-sheet'));
