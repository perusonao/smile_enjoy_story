import 'dart:async';

import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_hiyori_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';

/// 序盤の強制イベント（Owner決定 2026-12-19）は、4月開始直後に判断シートを
/// 開く。強制より後の任意の提案・面談や、各タブの表示を確かめる既存テストは
/// 強制のない盤面を前提にしているので、テストでは既定でオフにする。強制の
/// 流れそのものは forced_sales_flow_test.dart がオンにして確かめる.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting = false;
  // ひよりの進路（2026-12-20）も、月を進める既存テストでは出さない.
  // 流れそのものは hiyori_growth_flow_test.dart がオンにして確かめる.
  PublicDemoHiyoriDecisions.enabledForTesting = false;
  await testMain();
}
