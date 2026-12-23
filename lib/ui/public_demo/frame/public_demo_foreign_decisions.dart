import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 外国籍エンジニアの在留資格の更新（2026-12-20）: 数年おきの強制イベント.
///
/// 期限の2か月前から判断待ちに出る（任意）。期限の月になっても更新して
/// いなければ強制（月を進める前に選ぶ）。更新しないと、期限の月の締めで参画が
/// 止まり、再申請するまで案件に提案できない。更新は手続き費用＋行動1.
class PublicDemoForeignDecisions {
  const PublicDemoForeignDecisions._();

  static const int importance = 8;
  static const String idPrefix = 'visa-';
  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _man(int yen) => publicDemoManYen(yen);

  static List<PublicDemoPendingDecision> pending(PublicDemoAggregate a) => [
    for (final e in a.workflow.engineers)
      if (a.visaRenewalDue(e.id)) decisionFor(a, e.id),
  ];

  static PublicDemoPendingDecision decisionFor(
    PublicDemoAggregate a,
    String engineerId,
  ) {
    final name = a.workflow.engineers
        .firstWhere((e) => e.id == engineerId)
        .name;
    final lapsed = a.visaLapsedOf(engineerId);
    final left = a.visaMonthsLeft(engineerId) ?? 0;
    return PublicDemoPendingDecision(
      id: '$idPrefix$engineerId',
      kind: PublicDemoDecisionKind.visaRenewal,
      title: lapsed ? '$nameの在留資格を再申請' : '$nameの在留資格の更新',
      detail: lapsed
          ? '期限が切れて参画が止まっている'
          : left <= 0
          ? '今月が期限。更新しないと参画が止まる'
          : 'あと$leftか月で期限',
      costLabel: '${_man(a.visaRenewalCostOf(engineerId))}+行動1',
      importance: importance,
      engineerId: engineerId,
      forced: a.visaRenewalForced(engineerId),
      buttonLabel: '手続きを決める',
    );
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate a,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = a.workflow.engineers.firstWhere((e) => e.id == id).name;
    final profile = a.languageProfileOf(id)!;
    final lapsed = profile.visaLapsed;
    final cost = a.visaRenewalCostOf(id);
    final expiry = profile.visaExpiryMonth!;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: lapsed ? '$nameの在留資格を再申請するか' : '$nameの在留資格を更新するか',
      situation: lapsed
          ? '在留期限（${publicDemoMonthLabel(expiry)}）が切れたため、参画が止まっている。'
                '再申請すれば、また提案できる'
          : '$nameの在留期限は${publicDemoMonthLabel(expiry)}。更新の手続きは'
                '費用${_man(cost)}と行動1。期限までに更新しないと、その月の締めで'
                '参画が止まる',
      hiyoriOpinion: '在留資格が切れると働けません。早めに手続きしておくと安心です。',
      salesOpinion: '切れたあとの再申請は費用が重く、そのあいだ案件も提案できません。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(a),
      ifNothing: lapsed ? '待機のまま。再申請するまで案件に提案できない' : '期限の月の締めで参画が止まり、待機になる',
      ifNothingBad: true,
      options: [
        PublicDemoDecisionOption(
          id: 'renew',
          label: lapsed ? '再申請する' : '更新する',
          cost: '${_man(cost)}+行動1',
          payment: PublicDemoPaymentTiming.monthEnd,
          outcome: '在留が延びて、安心して働ける',
          merit: '参画が止まらない',
          demerit: '手続き費用と行動を使う',
          ifDeclined: '',
          disabledReason: a.visaRenewalBlockReason(id),
        ),
        PublicDemoDecisionOption(
          id: _skip,
          label: lapsed ? 'まだ再申請しない' : '今は更新しない',
          cost: 'なし',
          outcome: lapsed ? '待機のまま' : '期限で参画が止まる',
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
    final id = decision.engineerId;
    if (id == null || optionId != 'renew') {
      return PublicDemoDecisionResult(a);
    }
    final lapsed = a.visaLapsedOf(id);
    final cost = a.visaRenewalCostOf(id);
    final next = a.renewVisa(id);
    if (identical(next, a)) return PublicDemoDecisionResult(a);
    final name = a.workflow.engineers.firstWhere((e) => e.id == id).name;
    final until = next.languageProfileOf(id)?.visaExpiryMonth;
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: lapsed ? '在留資格を再申請した' : '在留資格を更新した',
        line: '$nameの手続き費用${_man(cost)}は今月の締めで払う',
        detail: until == null
            ? ''
            : '在留は${publicDemoMonthLabel(until)}まで。'
                  '${lapsed ? 'また提案できる' : '参画は止まらない'}',
      ),
    );
  }
}
