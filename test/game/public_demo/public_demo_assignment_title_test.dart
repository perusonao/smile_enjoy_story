// 案件名の取り違え（Duet 定期テストプレイ 2026-12-23）: 契約更新の結果で全員の
// 案件名が仮名「新規開発支援」になる／黒田・鈴木のトラブルで現場が仮名になる.
// 保存された `projectName` は仮名のことがあるので、画面・出来事には
// `assignmentTitleOf`（提案のときと同じ案件名）を出す.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_troubles.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _placeholder = '新規開発支援';

void main() {
  test('取引先の案件に就いた人は、仮名ではなく本当の案件名で出る', () {
    var checked = 0;
    var placeholdersResolved = 0;
    for (var seed = 0; seed < 12; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growth,
        onMonthStart: (a) {
          for (final assignment in a.workflow.assignments) {
            if (assignment.projectId == null) continue;
            final title = a.assignmentTitleOf(assignment);
            if (assignment.projectName == _placeholder) {
              placeholdersResolved++;
              expect(title, isNot(_placeholder), reason: 'seed $seed');
            }
            checked++;
          }
        },
      );
    }
    expect(checked, greaterThan(50));
    // 仮名の保存が実際にあり、解決されている（このテストが効いている）.
    expect(placeholdersResolved, greaterThan(0));
  });

  test('契約更新・撤退・穴の出来事は、その人の案件名を出す（全員が仮名にならない）', () {
    final kinds = {
      PublicDemoManagementEventKind.renewal,
      PublicDemoManagementEventKind.withdrawal,
      PublicDemoManagementEventKind.vacancy,
    };
    var checked = 0;
    var distinctTitles = <String>{};
    for (var seed = 0; seed < 16; seed++) {
      // 人ごとの、これまでに就いた案件名（締める前の盤面から集める）.
      final titles = <String, Set<String>>{};
      var seen = <PublicDemoManagementEvent>[];
      void collect(PublicDemoAggregate a) {
        for (final asg in a.workflow.assignments) {
          (titles[asg.engineerId] ??= {}).add(a.assignmentTitleOf(asg));
        }
        seen = [
          for (final e in a.management.events)
            if (kinds.contains(e.kind)) e,
        ];
      }

      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growth,
        onMonthStart: collect,
        onStep: collect,
      );
      for (final event in seen) {
        final id = event.engineerId;
        final own = id == null ? null : titles[id];
        if (own == null || own.isEmpty) continue;
        expect(
          own.any((t) => event.text.contains(t)),
          isTrue,
          reason: 'seed $seed ${event.kind}: ${event.text} / $own',
        );
        distinctTitles.addAll(own);
        checked++;
      }
    }
    expect(checked, greaterThan(5));
    // 全員が同じ案件名になっていない.
    expect(distinctTitles.length, greaterThan(3));
  });

  test('トラブルの判断カードは、その人の現場の本当の案件名を出す', () {
    PublicDemoAggregate? found;
    String? engineerId;
    for (var seed = 0; seed < 40 && found == null; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growth,
        onMonthStart: (a) {
          if (found != null) return;
          for (final asg in a.workflow.assignments) {
            final site = a.troubleSiteOf(asg.engineerId);
            if (site != null &&
                site.projectId != null &&
                site.projectName == _placeholder) {
              found = a;
              engineerId = asg.engineerId;
              return;
            }
          }
        },
      );
    }
    expect(found, isNotNull, reason: '仮名の現場に就いた人がいる盤面');
    final a = found!;
    final id = engineerId!;
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    management['troubles'] = PublicDemoTroubles(
      items: [
        PublicDemoTrouble(
          engineerId: id,
          kind: PublicDemoTroubleKind.alcoholSlip,
          month: a.state.month,
        ),
      ],
    ).toJson();
    state['management'] = management;
    final game = PublicDemoAggregate.fromJson({...json, 'state': state});
    final item = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.trouble);
    final spec = PublicDemoDecisions.specFor(game, item);
    final title = game.assignmentTitleOf(game.troubleSiteOf(id)!);
    expect(title, isNot(_placeholder));
    expect(spec.situation, contains('現場は$title'));
    expect(spec.situation, isNot(contains('現場は$_placeholder')));
  });
}
