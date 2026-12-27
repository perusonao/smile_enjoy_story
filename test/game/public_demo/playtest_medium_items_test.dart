// テストプレイ中優先度3件: 粗利目安と実際の乖離 / 稼ぐ力の内訳 / 見込み「高」の
// 並びに差が見えること.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_offer_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_numbers.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// ボットで進めた盤面の月初をすべて見る.
void _eachMonth(void Function(PublicDemoAggregate) check) {
  for (var seed = 0; seed < 5; seed++) {
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: check,
    );
  }
}

void main() {
  test('稼ぐ力の内訳の合計 ＝ 上部の今月の稼ぐ力（全部の月）', () {
    var checked = 0;
    _eachMonth((a) {
      final lines = PublicDemoEnterpriseValue.earningLinesOf(
        state: a.state,
        workflow: a.workflow,
      );
      expect(
        lines.fold<int>(0, (sum, l) => sum + l.gross),
        a.enterpriseValue.monthlyEarningPower,
      );
      // 自社社員の行は社員カードの粗利と同じ.
      final cards = {
        for (final c in PublicDemoEmployeeCardData.ofAll(a))
          if (c.rate != null) c.name: c.grossProfit,
      };
      for (final line in lines.where((l) => !l.partner)) {
        if (cards[line.name] case final gross?) expect(line.gross, gross);
      }
      checked += lines.length;
    });
    expect(checked, greaterThan(0));
  });

  test('参画中の画面の粗利は、単価 − 月給×1.15（目安より賞与ぶんだけ大きい）', () {
    final outlook = PublicDemoHiringOfferOutlook.of(
      annual: 4200000,
      requestedAnnual: 4200000,
      requestedMonthlySalary: 300000,
      rateRange: (450000, 550000),
    );
    expect(
      outlook.billedGrossLow,
      PublicDemoNumbers.grossYen(
        outlook.rateLow!,
        PublicDemoSalary.laborCostFor(300000),
      ),
    );
    expect(outlook.billedGrossLow, greaterThan(outlook.grossLow!));
    expect(outlook.billedGrossHigh, greaterThan(outlook.grossHigh!));
    // 単価を持たない営業は出さない.
    final sales = PublicDemoHiringOfferOutlook.of(
      annual: 4200000,
      requestedAnnual: 4200000,
      requestedMonthlySalary: 300000,
    );
    expect(sales.billedGrossLow, isNull);
  });

  test('同じ「高」が並ぶ候補でも、条件との差で違いが見える', () {
    var differingHighSets = 0;
    _eachMonth((a) {
      for (final engineer in a.workflow.engineers) {
        final high = <String>{
          for (final c in a.projectCandidatesForMonth(a.state.month))
            if (a.offerFitFor(engineer.id, c.id) case final fit?
                when fit.outlook == PublicDemoOfferOutlook.high)
              PublicDemoSalesDecisions.matchMargin(fit),
        };
        if (high.length > 1) differingHighSets++;
      }
    });
    expect(differingHighSets, greaterThan(0));
  });

  test('条件との差は経験と求める経験から出し、点数は出さない', () {
    final a = PublicDemoAggregate.initial(runSeed: 1);
    final cards = PublicDemoProjectCardData.ofMonth(a);
    expect(cards.where((c) => c.fitMargin != null), isNotEmpty);
    for (final card in cards) {
      expect(card.fitMargin == null, card.fitSymbol == '－');
      if (card.fitMargin case final margin?) {
        expect(margin, matches(RegExp(r'^(未経験|条件ちょうど|(余裕|不足).+)$')));
        expect(margin, isNot(contains('点')));
      }
    }
  });
}
