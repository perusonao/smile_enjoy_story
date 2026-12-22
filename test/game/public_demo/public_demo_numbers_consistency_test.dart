import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_exact_man.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/widgets/labels.dart';

void main() {
  test('経験年数は月まで正確に、どの画面でも同じ言い方', () {
    expect(PublicDemoClientBook.yearsLabel(115), '9年7か月');
    expect(PublicDemoClientBook.yearsLabel(108), '9年');
    expect(PublicDemoClientBook.yearsLabel(7), '7か月');
    expect(formatExperience(115), PublicDemoClientBook.yearsLabel(115));
  });

  test('金額は同じ数字なら同じ表示（1.5万円が1万円と2万円に割れない）', () {
    expect(publicDemoExactManYen(15000), '1.5万円');
    expect(publicDemoExactManYen(200000), '20万円');
    expect(publicDemoExactManYen(205000), '20.5万円');
  });

  test('年をまたぐモードでも期首の現金・採用数を年ごとに残せる', () {
    final mode = PublicDemoPlayMode.untilBankruptcy()
        .withYearValue(1, 1000)
        .withYearStart(year: 2, cash: 3000000, hires: 2)
        .withYearStart(year: 2, cash: 3100000, hires: 2);
    expect(mode.startCashOf(2), 3100000);
    expect(mode.startHiresOf(2), 2);
    expect(mode.startHiresOf(3), isNull);
  });
}
