import '../../../game/public_demo/public_demo_exact_man.dart';
import '../../../game/public_demo/public_demo_founder_follow_up.dart';
import '../../../game/public_demo/public_demo_raise.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import 'public_demo_decision_sheet.dart';

String _signed(int delta) => delta >= 0 ? '+$delta' : '$delta';

/// プレイ検証の指摘5: 昇給相談を判断シートで出す（旧ダイアログから移行）.
class PublicDemoRaiseSheet {
  const PublicDemoRaiseSheet._();

  static String optionId(PublicDemoRaiseDecision decision) =>
      'raise-${decision.name}';

  static PublicDemoRaiseDecision? decisionFor(String? optionId) => [
    for (final decision in PublicDemoRaiseDecision.values)
      if (PublicDemoRaiseSheet.optionId(decision) == optionId) decision,
  ].firstOrNull;

  static PublicDemoDecisionSpec spec(
    PublicDemoApplicant applicant, {
    String? salesVoiceName,
  }) {
    final request = PublicDemoRaiseRequest.forApplicant(applicant);
    // 月給は千円単位がある。切り捨てず、実際の金額を出す（社員カードと同じ）.
    final current = publicDemoExactManYen(request.currentMonthlySalary);
    final requested = publicDemoExactManYen(request.requestedMonthlySalary);
    PublicDemoDecisionOption option(
      PublicDemoRaiseDecision decision,
      String label,
    ) {
      final salary = request.salaryFor(decision);
      final up = salary - request.currentMonthlySalary;
      return PublicDemoDecisionOption(
        id: optionId(decision),
        label: label,
        personId: applicant.id,
        cost: up == 0 ? '月給そのまま' : '月給${publicDemoExactManYen(up, signed: true)}',
        outcome:
            '満足度${_signed(request.moraleDeltaFor(decision))}・'
            '会社への信頼${_signed(request.trustDeltaFor(decision))}'
            '${up == 0 ? '' : '（翌月から月給${publicDemoExactManYen(salary)}）'}',
        ifDeclined: '',
        pass: decision == PublicDemoRaiseDecision.hold,
      );
    }

    return PublicDemoDecisionSpec(
      id: 'raise-${applicant.id}',
      title: '${applicant.name}の昇給相談',
      situation: '今の月給$current、希望の月給は$requested。決めた額は翌月から',
      hiyoriOpinion: '据え置くと信頼が下がります。小幅でも応えると安心です。',
      salesOpinion: '希望どおり上げれば、長く働いてくれます。',
      salesVoiceName: salesVoiceName,
      options: [
        option(PublicDemoRaiseDecision.smallRaise, '小幅昇給'),
        option(PublicDemoRaiseDecision.requestedRaise, '希望額で昇給'),
        option(PublicDemoRaiseDecision.hold, '昇給は据え置く'),
      ],
    );
  }
}

/// プレイ検証の指摘5: 創業メンバーのフォロー面談を判断シートで出す.
class PublicDemoFollowUpSheet {
  const PublicDemoFollowUpSheet._();

  static String optionId(PublicDemoFounderFollowUpDecision decision) =>
      'follow-${decision.name}';

  static PublicDemoFounderFollowUpDecision? decisionFor(String? optionId) => [
    for (final decision in PublicDemoFounderFollowUpDecision.values)
      if (PublicDemoFollowUpSheet.optionId(decision) == optionId) decision,
  ].firstOrNull;

  static String effectLine(PublicDemoFounderFollowUpDecision decision) {
    final cost = PublicDemoFounderFollowUp.costFor(decision);
    return 'メンタル${_signed(PublicDemoFounderFollowUp.mentalDeltaFor(decision))}・'
        '会社への信頼${_signed(PublicDemoFounderFollowUp.trustDeltaFor(decision))}'
        '${cost > 0 ? '（費用${cost ~/ 10000}万円）' : ''}';
  }

  static PublicDemoDecisionSpec spec(
    PublicDemoEngineerSales engineer, {
    required bool canAffordInvestSupport,
    String? salesVoiceName,
  }) {
    PublicDemoDecisionOption option(
      PublicDemoFounderFollowUpDecision decision,
      String label, {
      String? disabledReason,
    }) {
      final cost = PublicDemoFounderFollowUp.costFor(decision);
      return PublicDemoDecisionOption(
        id: optionId(decision),
        label: label,
        personId: engineer.id,
        cost: cost > 0 ? '${cost ~/ 10000}万円' : 'なし',
        payment: cost > 0 ? PublicDemoPaymentTiming.now : null,
        outcome:
            'メンタル${_signed(PublicDemoFounderFollowUp.mentalDeltaFor(decision))}・'
            '会社への信頼${_signed(PublicDemoFounderFollowUp.trustDeltaFor(decision))}',
        ifDeclined: '',
        disabledReason: disabledReason,
        pass: decision == PublicDemoFounderFollowUpDecision.holdBack,
      );
    }

    return PublicDemoDecisionSpec(
      id: 'follow-up-${engineer.id}',
      title: '${engineer.name}のフォロー面談',
      situation: '現場に出たまま、しばらく声をかけていません',
      hiyoriOpinion: '声をかけるだけでも、気持ちはだいぶ違います。',
      salesOpinion: '現場が長い人ほど、ねぎらいが効きます。',
      salesVoiceName: salesVoiceName,
      options: [
        option(PublicDemoFounderFollowUpDecision.checkIn, '声をかける'),
        option(
          PublicDemoFounderFollowUpDecision.investSupport,
          '支援に投資する',
          disabledReason: canAffordInvestSupport ? null : '現金が足りません（必要${(PublicDemoFounderFollowUp.investSupportCost / 10000).ceil()}万円）',
        ),
        option(PublicDemoFounderFollowUpDecision.holdBack, '面談はせずに任せる'),
      ],
    );
  }
}
