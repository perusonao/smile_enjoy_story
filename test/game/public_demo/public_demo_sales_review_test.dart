// Owner決定（2026-12-20）: 営業の成績を記録し、年度末（2月）に評価して
// 給与改定（上げる／据え置き）を判断する.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_review.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_recovery_test_helpers.dart';

/// 2月（14月）に、営業担当を採用済みで、成績が [record] の集約.
PublicDemoAggregate _february(List<int> record) {
  final base = publicDemoAggregateAtMonth(14, runSeed: 1);
  final json = jsonDecode(jsonEncode(base.toJson())) as Map<String, dynamic>;
  final state = json['state'] as Map<String, dynamic>;
  final management = <String, dynamic>{
    ...((state['management'] as Map?)?.cast<String, dynamic>() ?? {}),
    'salesRepHiredMonth': 5,
    'salesRecords': {'sales-rep': record},
    // 何も決めずに月を閉じ続けた盤面では、全員の満足度が底（0）に張りついて
    // 下がりようがない（社員旅行をやらない年の不満も重なる）。下がる余地を足す.
    'satisfactionDeltas': {
      for (final engineer in base.workflow.engineers) engineer.id: 12,
    },
  };
  state['management'] = management;
  return PublicDemoAggregate.fromJson(json);
}

void main() {
  test('成績の点数と評価', () {
    expect(PublicDemoSalesReview.gradeOf([3, 5, 2, 3]), PublicDemoSalesGrade.s);
    expect(PublicDemoSalesReview.gradeOf([1, 3, 1, 1]), PublicDemoSalesGrade.a);
    expect(PublicDemoSalesReview.gradeOf([0, 3, 0, 0]), PublicDemoSalesGrade.b);
    expect(PublicDemoSalesReview.gradeOf([0, 1, 0, 0]), PublicDemoSalesGrade.c);
  });

  test('2月に営業の評価が判断待ちに並び、上げると月給が増えて成績が0に戻る', () {
    final a = _february([3, 5, 2, 3]);
    final d = PublicDemoDecisions.of(
      a,
    ).where((x) => x.kind == PublicDemoDecisionKind.salesReview).firstOrNull;
    expect(d, isNotNull);
    expect(PublicDemoDecisions.specFor(a, d!).options.length, 2);
    final before = PublicDemoSalesReview.peopleIn(a.management, 14).first;
    final r = PublicDemoDecisions.apply(a, d, 'review:raise').aggregate;
    final after = PublicDemoSalesReview.peopleIn(r.management, 14).first;
    expect(after.salary, before.salary + 20000);
    expect(r.salesRecordOf('sales-rep'), [0, 0, 0, 0]);
    expect(r.salesReviewPending, isEmpty);
    expect(r.salesIsUnhappy('sales-rep'), isFalse);
  });

  test('成績がよいのに据え置くと、本人の不満（退職予兆）になる', () {
    final a = _february([3, 5, 2, 3]);
    final r = a.answerSalesReview('sales-rep', raise: false);
    expect(r.salesIsUnhappy('sales-rep'), isTrue);
    expect(
      PublicDemoSalesReview.peopleIn(r.management, 14).first.salary,
      PublicDemoSalesReview.peopleIn(a.management, 14).first.salary,
    );
  });

  test('成績が悪いのに上げると、ほかの社員の満足度が下がる', () {
    final a = _february([0, 0, 0, 0]);
    final before = a.satisfactionByEngineerId;
    final r = a.answerSalesReview('sales-rep', raise: true);
    final after = r.satisfactionByEngineerId;
    for (final entry in before.entries) {
      expect(
        after[entry.key],
        lessThan(entry.value),
        reason: '${entry.key}の満足度が下がる',
      );
    }
    expect(r.salesIsUnhappy('sales-rep'), isFalse);
  });

  test('2月以外は評価が並ばず、古いセーブ（成績のキーなし）は読める', () {
    final a = publicDemoAggregateAtMonth(10, runSeed: 1);
    expect(a.salesReviewPending, isEmpty);
    final json = jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>;
    expect(PublicDemoAggregate.fromJson(json).salesReviewPending, isEmpty);
  });

  test('成績は保存して読み戻せる', () {
    final a = _february([1, 2, 3, 4]);
    expect(a.salesRecordOf('sales-rep'), [1, 2, 3, 4]);
    final back = PublicDemoAggregate.fromJson(
      jsonDecode(jsonEncode(a.toJson())) as Map<String, dynamic>,
    );
    expect(back.salesRecordOf('sales-rep'), [1, 2, 3, 4]);
  });

  test('3つの軸の成績が、実際の営業の動きでつく（通過・参画決定・信頼度の上昇）', () {
    var verified = false;
    for (var seed = 1; seed <= 40 && !verified; seed++) {
      final base = PublicDemoAggregate.initial(runSeed: seed);
      final json =
          jsonDecode(jsonEncode(base.toJson())) as Map<String, dynamic>;
      (json['state'] as Map<String, dynamic>)['management'] = {
        'salesRepHiredMonth': 3,
      };
      var a = PublicDemoAggregate.fromJson(json);
      const sato = 'eng-01';
      a = a.startSkillSheetReview(sato).beginSelling(sato);
      final project = a.projectCandidatesForMonth(4).first;
      a = a.proposeMatch(engineerId: sato, projectId: project.id);
      a = a.introduceProject(sato);
      a = a.recordEngineerInterviewResult(
        engineerId: sato,
        type: PublicDemoInterviewType.partner,
      );
      a = a.recordEngineerInterviewResult(
        engineerId: sato,
        type: PublicDemoInterviewType.client,
      );
      final stage = a.workflow.engineers.firstWhere((e) => e.id == sato).stage;
      if (stage != PublicDemoSalesStage.clientInterviewPassed) continue;
      expect(a.salesRecordOf('sales-rep')[2], greaterThanOrEqualTo(1));
      a = a.recordOrder(sato);
      final record = a.salesRecordOf('sales-rep');
      expect(record[3], 1, reason: '参画決定');
      expect(record[1], greaterThanOrEqualTo(1), reason: '初取引→顔なじみ');
      verified = true;
    }
    expect(verified, isTrue, reason: '面談に通るシードが1つはある');
  });
}
