// 2026-12-22 テストプレイ指摘3: 画面に出す数字を単一の計算と定義に統一する.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_numbers.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_office.dart';

void main() {
  test('粗利: 単価・原価をそれぞれ万円に丸めてから引く（表示の差と一致）', () {
    // 43.4万円−37.4万円: 端数の引き算なら6万円、丸めてから引いても6万円.
    expect(PublicDemoNumbers.grossMan(434000, 374000), 6);
    // 43.6万円−37.4万円: 画面は「44万円」「37万円」なので粗利は7万円
    // （端数の引き算の6万円ではない）.
    expect(PublicDemoNumbers.grossMan(436000, 374000), 7);
    expect(PublicDemoNumbers.grossYen(436000, 374000), 70000);
    // 1人ずつの粗利の合計が、合計の粗利と一致する.
    final rates = [436000, 512000, 478000];
    final costs = [374000, 405000, 366000];
    var sum = 0;
    for (var i = 0; i < rates.length; i++) {
      sum += PublicDemoNumbers.grossMan(rates[i], costs[i]);
    }
    expect(
      sum,
      PublicDemoNumbers.man(
            rates.fold(0, (a, b) => a + PublicDemoNumbers.man(b) * 10000),
          ) -
          PublicDemoNumbers.man(
            costs.fold(0, (a, b) => a + PublicDemoNumbers.man(b) * 10000),
          ),
    );
  });

  test('増減は +/−（▲▼は使わない）', () {
    expect(PublicDemoNumbers.deltaLabel(1230000), '+123万円');
    expect(PublicDemoNumbers.deltaLabel(-1230000), '−123万円');
    expect(PublicDemoNumbers.deltaLabel(4000), '±0万円');
    for (final yen in [-5000000, -10000, 0, 10000, 5000000]) {
      final label = PublicDemoNumbers.deltaLabel(yen);
      expect(label.contains('▲') || label.contains('▼'), isFalse);
    }
  });

  test('判断の件数ラベル: 必須あり／全部任意／混ざる', () {
    expect(
      const PublicDemoDecisionCounts(
        total: 5,
        urgent: 2,
        optional: 2,
      ).homeLabel,
      '判断5件（必須・期限2件）',
    );
    expect(
      const PublicDemoDecisionCounts(
        total: 3,
        urgent: 0,
        optional: 3,
      ).homeLabel,
      '任意の判断3件（見送り可）',
    );
    expect(
      const PublicDemoDecisionCounts(
        total: 4,
        urgent: 0,
        optional: 1,
      ).homeLabel,
      '判断4件（うち任意1件・見送り可）',
    );
    expect(
      const PublicDemoDecisionCounts(
        total: 2,
        urgent: 0,
        optional: 0,
      ).homeLabel,
      '判断2件',
    );
  });

  test('移転月の支払い＝新しい家賃＋移転するお金（判断シートの数字の元）', () {
    for (final from in PublicDemoOfficeStage.values) {
      for (final to in PublicDemoOfficeStage.values) {
        if (to.index <= from.index) continue;
        final pay = PublicDemoOffice.moveMonthPayment(from, to);
        expect(pay.rent, to.monthlyRent);
        expect(pay.move, PublicDemoOffice.netMoveCost(from, to));
        expect(pay.total, pay.rent + pay.move);
      }
    }
  });
}
