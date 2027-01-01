// SES ISSUE-250: focused, deterministic rendering coverage for
// [PublicDemoMonthlyReportDialog] itself — pumping the widget directly with
// a hand-built [PublicDemoMonthlyReportDisplayData] fixture, rather than
// driving the full close pipeline (`public_demo_01_monthly_report_test.dart`
// already covers that end-to-end wiring). This lets every new ISSUE-250
// section (固定費 caption, ひより portrait, 次に考えること) be asserted
// against a known, controlled input instead of depending on which HOME
// recommended action happens to be eligible at a given point in a real
// playthrough.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_dialog.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_display_data.dart';

const _reportKey = Key('public-demo-monthly-report-dialog');
const _hiyoriPortraitKey = Key('public-demo-monthly-report-hiyori-portrait');
const _nextActionKey = Key('public-demo-monthly-report-next-action');

PublicDemoMonthlyReportDisplayData _fixture({
  int closedMonth = 8,
  int fixedCostsPaid = 50000,
  int revenue = 800000,
  int cashReceived = 800000,
  String? nextActionHeadline,
  bool isFinanciallyTerminal = false,
  bool isFiscalYearCompleted = false,
  List<String> lostApplicantLines = const [],
  List<String> clientAlertLines = const [],
  List<String> rateChangeLines = const [],
}) => PublicDemoMonthlyReportDisplayData(
  closedMonth: closedMonth,
  openingCash: 1000000,
  closingCash: 1100000,
  cashDelta: 100000,
  revenue: revenue,
  cashReceived: cashReceived,
  receivables: 800000,
  totalExpenses: 700000,
  salaryPaid: 600000,
  fixedCostsPaid: fixedCostsPaid,
  bonusPaid: 0,
  trainingCost: 0,
  recruitmentCost: 0,
  netIncome: 100000,
  assignedCount: 2,
  waitingCount: 1,
  nextMonthJoinNames: const [],
  isFiscalYearCompleted: isFiscalYearCompleted,
  isFinanciallyTerminal: isFinanciallyTerminal,
  nextActionHeadline: nextActionHeadline,
  lostApplicantLines: lostApplicantLines,
  clientAlertLines: clientAlertLines,
  rateChangeLines: rateChangeLines,
);

Future<void> _pump(
  WidgetTester tester,
  PublicDemoMonthlyReportDisplayData data, {
  Size? size,
  double textScale = 1.0,
}) async {
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (context) =>
                      PublicDemoMonthlyReportDialog(data: data),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('取引先の倒産: the warning is shown on a phone-width report without '
      'overflow, and Hiyori points to it', (tester) async {
    const notice =
        '取引先の倒産：アクシスソフト株式会社の破産手続きが始まりました。'
        '準委任契約は終了し、佐藤 健・鈴木 葵は来月から待機です';
    final data = _fixture(clientAlertLines: const [notice]);
    expect(publicDemoMonthlyReportHiyoriLine(data), contains('取引先の知らせ'));
    await _pump(tester, data, size: const Size(390, 844));

    expect(
      find.byKey(const Key('public-demo-monthly-report-client-alerts')),
      findsOneWidget,
    );
    expect(find.text(notice), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('1. 大きな数字3つと棒（第3.5段階プレイ検証の補足4）', () {
    testWidgets('売上・支出・月末の現金を万円で大きく出し、棒を2本添える', (tester) async {
      await _pump(tester, _fixture());
      expect(
        find.byKey(const Key('public-demo-monthly-report-cash')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-monthly-report-revenue-bar')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-monthly-report-expenses-bar')),
        findsOneWidget,
      );
      // 細かい金額（¥912,500等）と¥0の行の表は出さない.
      expect(find.textContaining('¥'), findsNothing);
      expect(find.textContaining('固定費（家賃・水道光熱費など）'), findsNothing);
      expect(find.textContaining('110万円'), findsWidgets);
    });
  });

  group('2. ひより portrait (SES ISSUE-250)', () {
    testWidgets('the report renders a ひより portrait beside her comment', (
      tester,
    ) async {
      await _pump(tester, _fixture());
      expect(find.byKey(_hiyoriPortraitKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('3. ひよりの一言は1行（第3.5段階プレイ検証の補足4）', () {
    testWidgets('次の行動の欄はやめ、ひよりの一言1行にまとめる', (tester) async {
      await _pump(tester, _fixture(nextActionHeadline: '佐藤 健のスキルシートを確認'));
      expect(find.byKey(_nextActionKey), findsNothing);
      expect(
        tester
            .widget<Text>(
              find.byKey(
                const Key('public-demo-monthly-report-hiyori-comment'),
              ),
            )
            .data,
        '黒字です。待機の1人も案件に入れましょう。',
      );
    });

    testWidgets('赤字・倒産・年度末の一言', (tester) async {
      expect(
        publicDemoMonthlyReportHiyoriLine(
          _fixture(isFinanciallyTerminal: true),
        ),
        '今月の結果を振り返りましょう。',
      );
      expect(
        publicDemoMonthlyReportHiyoriLine(
          _fixture(isFiscalYearCompleted: true),
        ),
        '1年間の経営結果を確認しましょう。',
      );
    });
  });

  group('4. One-Screen (SES ISSUE-250): 360x800 / 390x844, '
      'TextScaler 1.0 / 1.3', () {
    for (final size in [const Size(360, 800), const Size(390, 844)]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets(
          '${size.width.toInt()}x${size.height.toInt()} at ${scale}x text '
          'scale lays out without overflow',
          (tester) async {
            await _pump(
              tester,
              _fixture(nextActionHeadline: '佐藤 健のスキルシートを確認'),
              size: size,
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            expect(find.byKey(_reportKey), findsOneWidget);
          },
        );
      }
    }

    testWidgets('the normal case (360x800, TextScaler 1.0) fits without '
        'scrolling — the One-Screen no-scroll target', (tester) async {
      await _pump(
        tester,
        _fixture(nextActionHeadline: '佐藤 健のスキルシートを確認'),
        size: const Size(360, 800),
      );
      final scrollable = find.descendant(
        of: find.byKey(_reportKey),
        matching: find.byType(Scrollable),
      );
      expect(scrollable, findsOneWidget);
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(
        position.maxScrollExtent,
        0,
        reason:
            'the normal-case report content must fit the dialog without '
            'needing to scroll at the smallest supported viewport',
      );
    });

    // SES First Fun Quarter AI Replay Audit #2 P3, Codex Broad Review
    // (PR #269) P3: the Codex-repro fixture (360x800, TextScaler 1.0,
    // revenue=¥800,000, cashReceived=¥0, a next action present) — the exact
    // combination that previously overflowed by 4px once the divergence
    // caption was added. Covers every (size, scale) combination the rest
    // of this group already exercises, plus the tightest one (360x800,
    // 1.0x) held to the same maxScrollExtent==0 no-scroll bar as the
    // caption-free case above.
    for (final size in [const Size(360, 800), const Size(390, 844)]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('divergence caption shown, ${size.width.toInt()}x'
            '${size.height.toInt()} at ${scale}x text scale lays out without '
            'overflow', (tester) async {
          await _pump(
            tester,
            _fixture(
              revenue: 800000,
              cashReceived: 0,
              nextActionHeadline: '佐藤 健のスキルシートを確認',
            ),
            size: size,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          expect(find.byKey(_reportKey), findsOneWidget);
        });
      }
    }

    testWidgets(
      'divergence caption shown, 360x800 at TextScaler 1.0 still fits '
      'without scrolling',
      (tester) async {
        await _pump(
          tester,
          _fixture(
            revenue: 800000,
            cashReceived: 0,
            nextActionHeadline: '佐藤 健のスキルシートを確認',
          ),
          size: const Size(360, 800),
        );
        final scrollable = find.descendant(
          of: find.byKey(_reportKey),
          matching: find.byType(Scrollable),
        );
        expect(scrollable, findsOneWidget);
        final position = tester.state<ScrollableState>(scrollable).position;
        expect(
          position.maxScrollExtent,
          0,
          reason:
              'the divergence-caption case must also fit the dialog without '
              'needing to scroll at the smallest supported viewport',
        );
      },
    );
  });

  group('5. 応募者が他社に決まった月の通知（2026-12-22 再テストプレイ）', () {
    const lostKey = Key('public-demo-monthly-report-lost-applicants');

    testWidgets('流れた人がいなければ何も出さない', (tester) async {
      await _pump(tester, _fixture());
      expect(find.byKey(lostKey), findsNothing);
    });

    testWidgets('「◯◯さんは他社に決まりました」を1人1行で出し、ひよりが求人を促す', (tester) async {
      await _pump(
        tester,
        _fixture(lostApplicantLines: const ['山田 太郎さんは他社に決まりました']),
        size: const Size(360, 800),
      );
      expect(
        tester.widget<Text>(find.byKey(lostKey)).data,
        '山田 太郎さんは他社に決まりました',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(
                const Key('public-demo-monthly-report-hiyori-comment'),
              ),
            )
            .data,
        contains('求人を出して補充するか決めましょう'),
      );
    });

    testWidgets('3人でも1人1行で出し、360×800でスクロールしない', (tester) async {
      await _pump(
        tester,
        _fixture(
          nextActionHeadline: '佐藤 健のスキルシートを確認',
          lostApplicantLines: const [
            '山田 太郎さんは他社に決まりました',
            '鈴木 花子さんは他社に決まりました',
            '高橋 次郎さんは他社に決まりました',
          ],
        ),
        size: const Size(360, 800),
      );
      expect(
        tester.widget<Text>(find.byKey(lostKey)).data,
        '山田 太郎さんは他社に決まりました\n'
        '鈴木 花子さんは他社に決まりました\n'
        '高橋 次郎さんは他社に決まりました',
      );
      final scrollable = find.descendant(
        of: find.byKey(_reportKey),
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        0,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('4人も1人1行で出し、360×800でスクロールしない', (tester) async {
      await _pump(
        tester,
        _fixture(
          nextActionHeadline: '佐藤 健のスキルシートを確認',
          lostApplicantLines: const [
            '山田 太郎さんは他社に決まりました',
            '鈴木 花子さんは他社に決まりました',
            '高橋 次郎さんは他社に決まりました',
            '伊藤 三郎さんは他社に決まりました',
          ],
        ),
        size: const Size(360, 800),
      );
      expect(
        tester.widget<Text>(find.byKey(lostKey)).data!.split('\n'),
        hasLength(4),
      );
      final scrollable = find.descendant(
        of: find.byKey(_reportKey),
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        0,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('5人以上は4人目以降を「ほかN人」にまとめる', (tester) async {
      await _pump(
        tester,
        _fixture(
          nextActionHeadline: '佐藤 健のスキルシートを確認',
          lostApplicantLines: const [
            '山田 太郎さんは他社に決まりました',
            '鈴木 花子さんは他社に決まりました',
            '高橋 次郎さんは他社に決まりました',
            '伊藤 三郎さんは他社に決まりました',
            '渡辺 四郎さんは他社に決まりました',
          ],
        ),
        size: const Size(360, 800),
      );
      expect(
        tester.widget<Text>(find.byKey(lostKey)).data!.split('\n').last,
        'ほか2人も他社に決まりました',
      );
      final scrollable = find.descendant(
        of: find.byKey(_reportKey),
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        0,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('単価が動いた月は、金額と理由を出す（動かない月は出さない）', (tester) async {
    const key = Key('public-demo-monthly-report-rate-changes');
    await _pump(tester, _fixture());
    expect(find.byKey(key), findsNothing);
    await tester.pumpWidget(const SizedBox());

    const line = '佐藤 健：単価74万円→71万円/月（−3万円）。理由：客先の予算削減（交渉は不調）';
    await _pump(
      tester,
      _fixture(rateChangeLines: const [line]),
      size: const Size(360, 800),
    );
    expect(find.byKey(key), findsOneWidget);
    expect(find.text(line), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
