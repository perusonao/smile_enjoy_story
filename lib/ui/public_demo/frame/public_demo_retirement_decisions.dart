import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 定年・再雇用: 60歳になった社員を、再雇用するか定年退職にするかの強制判断.
class PublicDemoRetirementDecisions {
  const PublicDemoRetirementDecisions._();

  static const int importance = 9;
  static const String idPrefix = 'retirement-';
  static const String reemployOption = 'reemploy';
  static const String retireOption = 'retire';

  static String _man(int yen) => publicDemoManYen(yen);

  static List<PublicDemoPendingDecision> pending(PublicDemoAggregate a) => [
    for (final id in a.retirementDueIds) decisionFor(a, id),
  ];

  static PublicDemoPendingDecision decisionFor(
    PublicDemoAggregate a,
    String engineerId,
  ) {
    final terms = a.retirementTermsOf(engineerId)!;
    return PublicDemoPendingDecision(
      id: '$idPrefix$engineerId',
      kind: PublicDemoDecisionKind.retirement,
      title: '${terms.name}の定年（${terms.age}歳）',
      detail: terms.canReemploy ? '再雇用するか、退職金を払って定年退職にする' : '定年退職の手続き',
      costLabel: '退職金${_man(terms.severance)}',
      importance: importance,
      engineerId: engineerId,
      buttonLabel: '定年を決める',
    );
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate a,
    PublicDemoPendingDecision decision,
  ) {
    final terms = a.retirementTermsOf(decision.engineerId!)!;
    final handover = terms.declineCostTotal - terms.severance;
    final endLabel = terms.endMonth == null
        ? null
        : publicDemoMonthLabel(terms.endMonth!);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${terms.name}を再雇用するか',
      tall: true,
      situation:
          '${terms.age}歳で定年。今の月給${_man(terms.salaryBefore)}・'
          '勤続${terms.tenureMonths ~/ 12}年${terms.tenureMonths % 12}か月',
      facts: [
        if (terms.canReemploy)
          '再雇用の支出${_man(terms.reemploymentCostTotal)}'
              '（${terms.reemploymentMonths}か月）',
        '退職の支出${_man(terms.declineCostTotal)}',
        if (terms.canReemploy)
          terms.monthlyRate == null
              ? '今は待機中（売上の見込みなし）'
              : '単価が続けば売上${_man(terms.reemploymentRevenueTotal)}',
      ],
      hiyoriOpinion: '長く働いてくれた方です。給与の下がり方と退職金を見比べて決めましょう。',
      salesOpinion: terms.monthlyRate == null
          ? '今は参画先がありません。雇い続けるなら提案先が要ります。'
          : '単価${_man(terms.monthlyRate!)}の現場があります。'
                '続けてもらえば売上は残ります。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(a),
      ifNothing: '選ぶまで月を進められない',
      ifNothingBad: false,
      options: [
        if (terms.canReemploy)
          PublicDemoDecisionOption(
            id: reemployOption,
            label: '再雇用する',
            cost:
                '月給${_man(terms.salaryBefore)}→'
                '${_man(terms.salaryAfter)}',
            outcome: '$endLabelまで雇う（65歳になる前の年度末）',
            merit:
                '給与総額${_man(terms.reemploymentSalaryTotal)}'
                '・会社負担${_man(terms.reemploymentLaborTotal)}',
            demerit: '65歳で退職金${_man(terms.severance)}を払う',
            ifDeclined: '',
          ),
        PublicDemoDecisionOption(
          id: retireOption,
          label: terms.canReemploy ? '再雇用せず定年退職' : '定年退職にする',
          cost: '退職金${_man(terms.severance)}',
          payment: PublicDemoPaymentTiming.monthEnd,
          outcome: '今月末で退職する',
          merit: '以後の給与がなくなる（引き継ぎ${_man(handover)}は翌月）',
          demerit: terms.monthlyRate == null
              ? '経験を手放す'
              : '単価${_man(terms.monthlyRate!)}の現場の売上がなくなる',
          ifDeclined: '',
          destructive: true,
          warning: terms.severance > a.state.cash ? '退職金が今の現金を超えます' : null,
        ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate a,
    PublicDemoPendingDecision decision,
    String optionId,
  ) {
    final id = decision.engineerId;
    final terms = id == null ? null : a.retirementTermsOf(id);
    if (terms == null ||
        (optionId != reemployOption && optionId != retireOption)) {
      return PublicDemoDecisionResult(a);
    }
    final reemploy = optionId == reemployOption;
    final next = a.decideRetirement(id!, reemploy: reemploy);
    if (identical(next, a)) return PublicDemoDecisionResult(a);
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: reemploy ? '再雇用した' : '定年退職を決めた',
        line: reemploy
            ? '${terms.name}の月給は今月から${_man(terms.salaryAfter)}'
            : '${terms.name}は今月末で退職。退職金${_man(terms.severance)}は今月の締めで払う',
        detail: reemploy
            ? '${publicDemoMonthLabel(terms.endMonth!)}まで働き、'
                  'そのとき退職金${_man(terms.severance)}を払う'
            : '',
      ),
    );
  }
}
