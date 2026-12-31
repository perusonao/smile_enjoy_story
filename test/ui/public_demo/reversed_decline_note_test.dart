// 「選ばないと：…」は、見送る・何もしない・そのまま受ける側の選択肢には出さない
// （「しない」を選ばないと「取引先を増やす」のように、逆に読めるため）.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

/// シートに「選ばないと：」の行が出るか（判断シートの表示条件と同じ）.
bool _showsNote(PublicDemoDecisionOption o) =>
    o.chance == null &&
    !o.isPass &&
    o.ifDeclined.isNotEmpty &&
    o.merit == null &&
    o.demerit == null;

void main() {
  // 「提示単価のまま受ける」は rate_negotiation_flow_test.dart で確かめる.
  test('「しない」「まだしない」「本人に任せる」「そのまま出す」の側に逆向きの説明を出さない', () {
    const targets = {'prospect:none', 'recruit:later', 'leave', 'honest'};
    final seen = <String>{};
    final shown = <String>{};
    void check(PublicDemoDecisionSpec spec) {
      for (final option in spec.options) {
        if (!targets.contains(option.id)) continue;
        seen.add(option.id);
        if (_showsNote(option)) {
          shown.add('${spec.title} / ${option.label}：${option.ifDeclined}');
        }
      }
    }

    void collect(PublicDemoAggregate a) {
      for (final decision in PublicDemoDecisions.of(a)) {
        // シートを持たない種類（別の画面を開くもの）は対象外.
        try {
          check(PublicDemoDecisions.specFor(a, decision));
        } on StateError {
          continue;
        }
      }
      for (final engineer in a.workflow.engineers) {
        check(
          PublicDemoSalesDecisions.paddingConfirmSpec(
            a,
            engineerId: engineer.id,
          ),
        );
      }
    }

    for (var seed = 0; seed < 10; seed++) {
      for (final policy in PublicDemoStrategyPolicy.redesign) {
        PublicDemoStrategyBot.run(seed, policy, onStep: collect);
      }
    }
    expect(seen, targets);
    expect(shown, isEmpty);
  });
}
