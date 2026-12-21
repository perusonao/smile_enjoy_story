import '../../../game/public_demo/public_demo_exact_man.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_hiyori.dart';
import '../../../game/public_demo/public_demo_sales_review.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';

/// 営業の評価と給与改定の判断（Owner決定 2026-12-20）: 年度末（2月）.
class PublicDemoSalesReviewDecisions {
  const PublicDemoSalesReviewDecisions._();

  static const int importance = 34;
  static const String idPrefix = 'sales-review:';

  /// 成績の内訳の1行（「新規開拓2・通過5・交渉1・関係3」）.
  static String recordLine(List<int> record) =>
      '新規開拓${record[0]}・信頼関係${record[1]}・'
      '面談の通過${record[2]}・参画決定${record[3]}';

  static List<PublicDemoPendingDecision> pending(PublicDemoAggregate a) => [
    for (final person in a.salesReviewPending)
      PublicDemoPendingDecision(
        id: '$idPrefix${person.id}',
        kind: PublicDemoDecisionKind.salesReview,
        title: '${person.name}の評価と給与（${a.salesGradeOf(person.id).label}）',
        detail: a.salesRecordLineOf(person.id, recordLine),
        costLabel: 'なし',
        importance: importance,
        personId: person.id,
        buttonLabel: '評価を決める',
      ),
  ];

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate a,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.id.substring(idPrefix.length);
    final person = a.salesPersonById(id);
    final grade = a.salesGradeOf(id);
    final amount = PublicDemoSalesReview.raiseAmountFor(grade);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${person?.name ?? '営業'}の評価：${grade.label}',
      situation:
          '今年の成績：${a.salesRecordLineOf(id, (r) => '${recordLine(r)}（${PublicDemoSalesReview.pointsOf(r)}点）')}。'
          '月給は${publicDemoExactManYen(person?.salary ?? 0)}',
      hiyoriOpinion: grade.isGood
          ? '成績がいいので、据え置くと本人はがっかりします。'
          : grade.isPoor
          ? '成績が振るわないので、上げるとほかの社員が不公平に感じます。'
          : 'ほどほどの成績です。',
      salesOpinion: 'エンジニアの昇給と同じ基準で見てください。',
      options: [
        PublicDemoDecisionOption(
          id: 'review:raise',
          label: '月給を${publicDemoExactManYen(amount)}上げる',
          cost: '月+${publicDemoExactManYen(amount)}',
          outcome: grade.isPoor
              ? '月給が上がるが、成績が悪いのでほかの社員の満足度が下がる'
              : '本人が報われる。人件費が毎月増える',
          ifDeclined: '',
        ),
        PublicDemoDecisionOption(
          id: 'review:hold',
          label: '据え置く',
          cost: 'なし',
          outcome: grade.isGood && id == PublicDemoHiyori.personId
              ? '成績がよいのに据え置くと、ひよりがむくれて半年は効きがひと段階弱まる'
              : grade.isGood
              ? '成績がよいのに据え置くと、本人の満足度が下がり退職の予兆が出る'
              : '月給はそのまま。波風は立たない',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate a,
    PublicDemoPendingDecision decision,
    String optionId,
  ) {
    if (!optionId.startsWith('review:')) return PublicDemoDecisionResult(a);
    final id = decision.id.substring(idPrefix.length);
    final raise = optionId == 'review:raise';
    final next = a.answerSalesReview(id, raise: raise);
    if (identical(next, a)) return PublicDemoDecisionResult(a);
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: raise ? '月給を上げた' : '据え置いた',
        line: raise ? '評価に合わせて月給を見直した' : '月給はそのまま',
      ),
    );
  }
}
