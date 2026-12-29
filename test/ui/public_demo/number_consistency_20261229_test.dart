// 数字の食い違いの残り（Owner指示 2026-12-29）:
// 1. 企業価値の割引は、どの画面も同じ名前で、用語の説明がある。
// 2. 社員タブの「今月の人件費」の粗利は社員カードと一致し、入りきらない人の
//    棒は「ほかN人」にまとめて、合計が欠けない。
// 3. チーム案件の単価の下限は、ポジションの帯（PL）と同じ。
// 4. 希望額は「年収（月給）」でそろえる。
// 5. 判断の件数: 「件」は判断の数、カードは「枚」。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_annual_income.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_numbers.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_face.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_glossary.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';

PublicDemoEmployeeCardData _card(int i, {required int rate, required int cost}) =>
    PublicDemoEmployeeCardData(
      engineerId: 'eng-$i',
      name: '社員$i',
      working: true,
      rate: rate,
      laborCost: cost,
      satisfaction: 70,
      mood: PublicDemoMoodLevel.of(satisfaction: 70, warned: false),
      place: '案件',
      ring: PublicDemoFaceRing.working,
    );

void main() {
  test('1. 割引の名前には説明がある', () {
    expect(PublicDemoGlossary.of('定着の割引'), isNotNull);
    expect(PublicDemoGlossary.of('BP契約の残り分'), isNotNull);
    expect(PublicDemoGlossary.of('企業価値'), contains('定着の割引'));
    expect(PublicDemoGlossary.of('稼ぐ力'), contains('定着の割引'));
  });

  test('4. 希望額は年収と月給を同じ順で出す', () {
    expect(PublicDemoAnnualIncome.requestedLabel(300000), '希望年収420万円（月給30万円）');
    expect(
      PublicDemoAnnualIncome.requestedLabel(293000),
      '希望年収410.2万円（月給29.3万円）',
    );
  });

  testWidgets('2. 粗利は社員カードの合計で、見えない人の棒は「ほかN人」にまとまる', (tester) async {
    // 端数（x.5万）を含む人件費: 丸め合わせを粗利に使うと1万円ずれる.
    final employees = [
      for (var i = 0; i < 8; i++) _card(i, rate: 600000, cost: 345000 + i * 100),
    ];
    final labor = employees.fold<int>(0, (a, e) => a + e.laborCost);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 230,
            child: PublicDemoPeopleCostPanel(
              employees: employees,
              accountingLabor: labor,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final gross = employees.fold<int>(
      0,
      (a, e) => a + PublicDemoNumbers.man(e.grossProfit),
    );
    final shown = tester.widget<Text>(
      find.byKey(const Key('public-demo-people-cost-gross')),
    );
    expect(shown.data, '+$gross万円');

    // 見える棒の人件費＋「ほかN人」＝合計.
    final rest = find.byKey(const Key('public-demo-people-cost-rest'));
    expect(rest, findsOneWidget);
    final values = <int>[];
    for (final e in employees) {
      final row = find.byKey(Key('public-demo-people-cost-row-${e.engineerId}'));
      if (row.evaluate().isEmpty) continue;
      final text = tester
          .widgetList<Text>(
            find.descendant(of: row, matching: find.byType(Text)),
          )
          .last
          .data!;
      values.add(int.parse(text.replaceAll('万円', '')));
    }
    final restTexts = tester
        .widgetList<Text>(find.descendant(of: rest, matching: find.byType(Text)))
        .toList();
    expect(restTexts.first.data, 'ほか${employees.length - values.length}人');
    values.add(int.parse(restTexts.last.data!.replaceAll('万円', '')));
    final total = tester.widget<Text>(
      find.byKey(const Key('public-demo-people-cost-total')),
    );
    expect('${values.fold<int>(0, (a, b) => a + b)}万円', total.data);
  });
}
