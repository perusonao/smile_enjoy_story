import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_year_end_display_data.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_year_end_result_card.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

PublicDemoEnterpriseValueBreakdown _value(int value, int year) =>
    PublicDemoEnterpriseValueBreakdown(
      cash: value,
      pendingRevenue: 0,
      loanBalance: 0,
      monthlyGrossProfit: 0,
      monthlyWaitingCost: 0,
      averageSatisfaction: 70,
      retentionCoefficient: 1,
      value: value,
      year: year,
    );

PublicDemoYearEndDisplayData _data({int? previous}) =>
    PublicDemoYearEndDisplayData(
      startingCash: 4000000,
      finalCash: 5000000,
      finalEmployeeCount: 3,
      annualHireCount: 1,
      finalParticipatingCount: 3,
      finalWaitingCount: 0,
      founderGrowth: const [],
      previousYearValue: previous,
    );

/// 年度結果にC・B・Aの線と前年比を出し、毎年「苦しい一年」にならない
/// （Owner決定 2026-12-21）.
void main() {
  group('称号の線', () {
    test('C・B・A・S は、その年の S の4割・6割・8割・10割', () {
      final one = PublicDemoCompanyTitle.linesForYear(1);
      expect(
        [for (final l in one) l.$2],
        [6000000, 9000000, 12000000, 15000000],
      );
      final five = PublicDemoCompanyTitle.linesForYear(5);
      expect(
        [for (final l in five) l.$2],
        [50000000, 75000000, 100000000, 125000000],
      );
      // 判定（forYearValue）と同じ線.
      for (final year in [1, 2, 5, 10]) {
        for (final (title, line) in PublicDemoCompanyTitle.linesForYear(year)) {
          expect(
            PublicDemoCompanyTitle.forYearValue(line, year: year),
            title,
            reason: '$year年目の${title.label}',
          );
          expect(
            PublicDemoCompanyTitle.forYearValue(line - 1, year: year).index,
            greaterThan(title.index),
            reason: '$year年目の${title.label}の1円下',
          );
        }
      }
    });

    test('次の線までの不足は、いまの称号の1つ上', () {
      final next = PublicDemoCompanyTitle.nextLine(7000000, year: 1)!;
      expect(next.$1, PublicDemoCompanyTitle.b);
      expect(next.$2, 2000000);
      expect(PublicDemoCompanyTitle.nextLine(20000000, year: 1), isNull);
    });
  });

  group('ひよりの一言', () {
    test('Dでも前年より伸びていれば「苦しい」とは言わない', () {
      final text = publicDemoYearEndHiyoriLine(
        title: PublicDemoCompanyTitle.d,
        value: 20000000,
        year: 3,
        previousYearValue: 15000000,
      );
      expect(text, isNot(contains('苦しい')));
      expect(text, contains('前年より500万円伸びました'));
      expect(text, contains('Cの線まであと'));
    });

    test('Dで前年より下がったときだけ「苦しい一年でしたね」', () {
      final text = publicDemoYearEndHiyoriLine(
        title: PublicDemoCompanyTitle.d,
        value: 10000000,
        year: 3,
        previousYearValue: 15000000,
      );
      expect(text, contains('苦しい一年でしたね'));
      expect(text, contains('前年より500万円下がりました'));
    });

    test('1年目のDは前年なし。苦しいと決めつけず、線までの距離を言う', () {
      final text = publicDemoYearEndHiyoriLine(
        title: PublicDemoCompanyTitle.d,
        value: 5000000,
        year: 1,
      );
      expect(text, isNot(contains('苦しい')));
      expect(text, contains('Cの線まであと100万円'));
    });
  });

  group('前年比', () {
    testWidgets('2年目以降は前年比（金額と%）と4つの線を出し、360×800でスクロールしない', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: Scaffold(
            body: PublicDemoYearEndPager(
              data: _data(previous: 30000000),
              enterpriseValue: _value(33000000, 2),
              onReplay: () {},
              onContinue: () {},
              termNumber: 2,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final yoy = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('public-demo-year-end-yoy')),
          matching: find.byType(Text),
        ),
      );
      expect(yoy.data, contains('前年比 +300万円（+10%）'));
      for (final label in ['C', 'B', 'A', 'S']) {
        expect(
          find.byKey(Key('public-demo-year-end-line-$label')),
          findsOneWidget,
        );
      }
      expect(find.textContaining('苦しい'), findsNothing);
      for (final element in find.byType(Scrollable).evaluate()) {
        final state = (element as StatefulElement).state as ScrollableState;
        final pos = state.position;
        if (pos.axis != Axis.vertical || !pos.hasContentDimensions) continue;
        expect(pos.maxScrollExtent, 0);
      }
    });

    testWidgets('1年目は前年比なし', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: Scaffold(
            body: PublicDemoYearEndPager(
              data: _data(),
              enterpriseValue: _value(5000000, 1),
              onReplay: () {},
              termNumber: 1,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('前年比：なし'), findsOneWidget);
    });
  });
}
