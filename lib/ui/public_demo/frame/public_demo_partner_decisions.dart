import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';
import '../../../game/public_demo/public_demo_numbers.dart';

/// BP人材（Owner決定 2026-12-18）: 協力会社から紹介された人材を、自社の
/// 取引先の案件へ提案するか（判断待ち＋判断シート）.
///
/// 開いていれば毎月、候補が2人紹介される。シートでは候補ごとに一番よい
/// 出し先（見込み×粗利）を出し、選ぶと行動1で面談までまとめて進む.
class PublicDemoPartnerDecisions {
  const PublicDemoPartnerDecisions._();

  /// チーム案件（40）の後、営業担当など（50〜）の前.
  static const int importance = 45;

  static const String decisionId = 'partner-staff';

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _man(int yen) => publicDemoManYen(yen);

  /// 今月まだ提案していない候補と、その出し先.
  static List<PublicDemoPartnerPlan> plans(PublicDemoAggregate aggregate) => [
    for (final candidate in aggregate.partnerCandidates)
      if (!aggregate.partnerTried(candidate.id))
        ?aggregate.bestPartnerPlanFor(candidate),
  ];

  /// 開いていて、出せる候補がいて、行動が残っていれば判断待ちに並べる.
  static PublicDemoPendingDecision? pending(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    if (!aggregate.partnerUnlocked ||
        state.isCloseBlocked ||
        state.fiscalYearCompleted ||
        state.month >= state.runEndMonth ||
        state.salesRemaining <= 0) {
      return null;
    }
    final available = plans(aggregate);
    if (available.isEmpty) return null;
    final best = available.first;
    return PublicDemoPendingDecision(
      id: decisionId,
      kind: PublicDemoDecisionKind.partnerStaff,
      title: '協力会社からBPの紹介（${available.length}人）',
      detail:
          '${best.candidate.name}（${best.candidate.experienceLabel}）なら'
          '粗利${_man(PublicDemoNumbers.grossYen(best.rate, best.payment))}/月。採用せずに人を増やせる',
      costLabel: '行動1',
      importance: importance,
      projectId: best.projectId,
      buttonLabel: '候補を見る',
    );
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final available = plans(
      aggregate,
    ).take(PublicDemoDecisionSpec.maxOptions - 1).toList();
    final working = aggregate.activePartnerContracts.length;
    return PublicDemoDecisionSpec(
      id: decision.id,
      tall: true,
      title: '協力会社のBPを提案するか',
      situation:
          '単価から支払いを引いた差額が粗利。契約は${publicDemoMonthLabel(aggregate.state.month + 1)}〜${publicDemoMonthLabel(aggregate.state.month + 3)}末か${publicDemoMonthLabel(aggregate.state.month + 6)}末まで${working > 0 ? '（今働いているBP $working人）' : ''}',
      hiyoriOpinion: '粗利は社員より薄いですが、採用も待機のお金もいりません。',
      // 360×800 に収めるため営業の一言は出さない（通りにくさは成功率の
      // 理由に書く）.
      salesOpinion: '',
      ifNothing: '今月の紹介は流れる',
      ifNothingBad: false,
      options: [
        for (final plan in available)
          PublicDemoDecisionOption(
            id: optionIdFor(plan),
            label:
                '${plan.candidate.name}（${plan.candidate.companyName}・'
                '${plan.candidate.experienceLabel}）を提案',
            cost: '行動1',
            outcome:
                '${_withoutLanguage(plan.projectName)}。粗利${_man(PublicDemoNumbers.grossYen(plan.rate, plan.payment))}/月'
                '（単価${_man(plan.rate)}−支払い${_man(plan.payment)}）',
            chance: PublicDemoChance.ofPercent(plan.chance),
            chanceReason: '求める経験${plan.requiredYears}年。同席できず社員より通りにくい',
            ifDeclined: '',
            disabledReason: aggregate.partnerBlockReason(plan.candidate.id),
          ),
        PublicDemoDecisionOption(
          id: _skip,
          label: '今月は出さない',
          cost: 'なし',
          outcome: '行動は自社の社員や採用に使う',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  /// 「会社・案件（Java）」から技術の括弧を外す（技術は人の側に出している）.
  static String _withoutLanguage(String projectName) =>
      projectName.replaceFirst(RegExp(r'（[^（）]*）$'), '');

  static String optionIdFor(PublicDemoPartnerPlan plan) =>
      'bp:${plan.candidate.id}|${plan.projectId}';

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    if (!optionId.startsWith('bp:')) return PublicDemoDecisionResult(aggregate);
    final parts = optionId.substring('bp:'.length).split('|');
    if (parts.length != 2) return PublicDemoDecisionResult(aggregate);
    final next = aggregate.proposePartner(parts[0], parts[1]);
    if (identical(next, aggregate)) return PublicDemoDecisionResult(aggregate);
    final contract = next.management.partnerContracts
        .where((c) => c.candidateId == parts[0] && c.projectId == parts[1])
        .firstOrNull;
    final line = next.management.events.lastOrNull?.text ?? '';
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: contract != null,
        title: contract != null ? 'BPの受注が決まった' : 'BPは見送られた',
        line: line.startsWith('BP：') ? line.substring(3) : line,
        detail: contract == null
            ? null
            : '${PublicDemoContractPeriod.range(contract.startMonth, contract.endMonth)}で働く',
      ),
    );
  }
}
