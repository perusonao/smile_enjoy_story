// HOME-UI-1C: widget coverage for wiring HomeDashboardDisplayData into the
// existing HOME-UI-1A/1B presentation widgets.
//
// This does not change how HomeShellPage is mounted into the app (still
// unwired from lib/main.dart/navigation — see home_shell_page_test.dart's
// own header comment). It only proves that, when a caller supplies a real
// projection built from authoritative Public Demo state, the widgets render
// it — and that every widget still falls back to its original Phase 1A/1B
// placeholder behavior when no data is supplied (see the "no data" group
// below and the untouched assertions in home_shell_page_test.dart).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/presentation/home/home.dart';
import 'package:smile_enjoy_story/presentation/home/widgets/kpi_section.dart';
import 'package:smile_enjoy_story/presentation/home/widgets/month_header_bar.dart';

final _sampleData = HomeDashboardDisplayData.fromPublicDemoState(
  PublicDemoState.aprilStart()
      .advanceToMay(monthlyExpenses: 800000, orderedEngineers: 1)
      .copyWith(cash: 2500000, pendingRevenue: 500000),
  // Economy redesign stage 1: 売上 is the sum of the assigned engineers'
  // contract rates. One standard-band contract at 680,000.
  assignedRates: const [680000],
);

/// Isolates the 現金 tile's formatting from the other 万-formatted tiles
/// (売上/入金予定): [revenue]/[pendingRevenue] are pinned to a value whose
/// formatted text never collides with any of the small cash boundary
/// values this file tests, so `find.text(expected)` below can safely
/// assert `findsOneWidget` instead of a looser `findsWidgets`.
HomeDashboardDisplayData _dataWithCash(int cash) => HomeDashboardDisplayData(
  year: 1,
  monthLabel: '4月',
  cash: cash,
  revenue: 1230000000,
  pendingRevenue: 1230000000,
  employeeCount: 0,
  assignedEmployeeCount: 0,
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

/// For bare (non-Scaffold) section widgets like [KpiSection]: its real
/// host, HomeShellPage, always renders it inside a SingleChildScrollView
/// (see home_shell_page.dart) — mirrored here so an isolated widget test
/// sees the same unbounded-height context, rather than a bare Scaffold
/// body clipping/overflowing a now-7-tile grid.
Future<void> _pumpScrollable(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('MonthHeaderBar', () {
    testWidgets('renders the placeholder label when data is not supplied', (
      tester,
    ) async {
      await _pump(tester, const Scaffold(appBar: MonthHeaderBar()));

      expect(find.text('1年目 4月'), findsOneWidget);
    });

    testWidgets('renders the real year/month when data is supplied', (
      tester,
    ) async {
      await _pump(tester, Scaffold(appBar: MonthHeaderBar(data: _sampleData)));

      expect(find.text('1年目 5月'), findsOneWidget);
      expect(find.text('1年目 4月'), findsNothing);
    });
  });

  group('KpiSection', () {
    testWidgets('renders placeholder dashes for every tile without data', (
      tester,
    ) async {
      await _pumpScrollable(tester, const KpiSection());

      expect(find.text('現金'), findsOneWidget);
      expect(find.text('技術者数'), findsOneWidget);
      expect(find.text('参画中'), findsOneWidget);
      expect(find.text('売上'), findsOneWidget);
      expect(find.text('入金予定'), findsOneWidget);
      expect(find.text('稼働案件'), findsOneWidget);
      expect(find.text('信用'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(7));
    });

    testWidgets('renders real values for the connected tiles', (tester) async {
      await _pumpScrollable(tester, KpiSection(data: _sampleData));

      expect(find.text('¥250万'), findsOneWidget); // 現金
      expect(find.text('2名'), findsOneWidget); // 社員数
      expect(find.text('1名'), findsOneWidget); // 参画中
      // 売上: the 1 assigned engineer's contract rate (redesign stage 1).
      expect(find.text('¥68万'), findsOneWidget);
      // 入金予定: ¥50万, set directly on the fixture (independent of the
      // revenue rate).
      expect(find.text('¥50万'), findsOneWidget);
      // 稼働案件/信用 have no HOME-UI-1C authority yet and stay placeholders.
      expect(find.text('—'), findsNWidgets(2));
    });

    group('negative cash formatting (P2)', () {
      // `floor()`-based yen formatting rounded a small negative cash value
      // (e.g. -5,000) away from zero to -1万 instead of the correct 0万 —
      // reported as a P2 finding in HOME-UI-1C's independent review. This
      // matrix pins down the required boundary behavior on both sides of
      // zero, mirroring how the existing positive case already worked.
      const cases = <int, String>{
        0: '¥0万',
        5000: '¥0万',
        9999: '¥0万',
        10000: '¥1万',
        15000: '¥1万',
        -1: '¥0万',
        -5000: '¥0万',
        -9999: '¥0万',
        -10000: '¥-1万',
        -15000: '¥-1万',
      };

      for (final entry in cases.entries) {
        testWidgets('cash=${entry.key} renders ${entry.value}', (tester) async {
          await _pumpScrollable(
            tester,
            KpiSection(data: _dataWithCash(entry.key)),
          );

          expect(find.text(entry.value), findsOneWidget);
        });
      }
    });
  });

  group('HomeShellPage', () {
    testWidgets('threads dashboardData into the month header and KPI section', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(home: HomeShellPage(dashboardData: _sampleData)),
      );
      await tester.pumpAndSettle();

      expect(find.text('1年目 5月'), findsOneWidget);
      expect(find.text('2名'), findsOneWidget);
      expect(find.text('1名'), findsOneWidget);
    });

    testWidgets('does not overflow at 360x800 with real data', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: HomeShellPage(dashboardData: _sampleData)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('does not overflow at 390x844 with real data', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(home: HomeShellPage(dashboardData: _sampleData)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'the month-end CTA stays disabled even with real dashboard data',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(home: HomeShellPage(dashboardData: _sampleData)),
        );
        await tester.pumpAndSettle();

        final button = tester.widget<FilledButton>(find.byType(FilledButton));
        expect(button.onPressed, isNull);
      },
    );
  });
}
