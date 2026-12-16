import '../engine/selection_engine.dart';
import '../models/client_interview.dart';
import '../../domain/domain.dart';
import 'public_demo_assignment_pricing.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_matching_fit.dart';
import 'public_demo_price_tier.dart';
import 'public_demo_project_generator.dart';
import 'public_demo_state.dart';
import 'public_demo_workflow_state.dart';

/// 提案条件の再設計（Owner決定 2026-12-16、案B）.
///
/// Every project of the month belongs to one single-person price band
/// ([PublicDemoPriceTier.entry]/[standard]/[upper]). A band's entry
/// conditions (技術力・人数) are shown to the player in words, never as a
/// hard gate: an engineer who does not meet them can still be proposed, but
/// both interviews (上位会社面談・客先面談) become much harder
/// ([penaltyFor]). A contract won through a project is billed inside that
/// project's band ([PublicDemoAssignmentPricing]).
///
/// The one hard gate stays the field-ready bar
/// ([PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement] = 技術力60):
/// below it no project can be proposed at all ("今の経験・技術力では、提案
/// できる案件がありません").
///
/// The economy bot never proposes through a project (it uses the generic,
/// project-agnostic sales path), so nothing here changes the 1000-seed
/// verification.
class PublicDemoProjectTier {
  const PublicDemoProjectTier._();

  /// Band of a project minted by [PublicDemoSeededProjectGenerator], read
  /// from its id alone (`project-<month>-<slot>`), so a reload, the pricing
  /// step and the UI always agree. Slot 1 (the guaranteed-eligible project)
  /// is the entry band; slots 2–3 the standard band; slot 4 the upper band.
  /// `null` for an id the generator did not mint.
  static PublicDemoPriceTier? forProjectId(String? projectId) {
    if (projectId == null) return null;
    final parts = projectId.split('-');
    if (parts.length != 3 || parts[0] != 'project') return null;
    final slot = int.tryParse(parts[2]);
    if (slot == null || slot < 1) return null;
    return switch (slot) {
      1 => PublicDemoPriceTier.entry,
      2 || 3 => PublicDemoPriceTier.standard,
      _ => PublicDemoPriceTier.upper,
    };
  }

  /// 「標準 60〜75万円」.
  static String bandLabel(PublicDemoPriceTier tier) =>
      '${tier.label} ${tier.minRate ~/ 10000}〜${tier.maxRate ~/ 10000}万円';

  /// The band's entry conditions in words (案B: 言葉で示す).
  static String conditionWords(PublicDemoPriceTier tier) => switch (tier) {
    PublicDemoPriceTier.entry =>
      '技術力${PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement}あれば提案できる',
    PublicDemoPriceTier.standard =>
      '技術力${requiredCapability(tier)}以上が条件',
    PublicDemoPriceTier.upper =>
      '技術力${requiredCapability(tier)}以上、同じ客先に仲間がいるか社員'
          '${PublicDemoPriceTier.upperTierCompanyHeadcount}名以上が条件',
    PublicDemoPriceTier.lead || PublicDemoPriceTier.team =>
      'Lv${tier.requiredLevel}のリーダーを含む${tier.headcount}名が条件',
  };

  /// 技術力 the band asks of the engineer (its Lv threshold; the entry band
  /// asks only the field-ready bar).
  static int requiredCapability(PublicDemoPriceTier tier) {
    final level = tier.requiredLevel;
    final byLevel = PublicDemoEngineerLevel.thresholds[level - 1];
    const floor = PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement;
    return byLevel < floor ? floor : byLevel;
  }
}

/// What one engineer lacks for one project's band.
class PublicDemoProposalGap {
  const PublicDemoProposalGap({
    required this.tier,
    required this.capability,
    required this.levelShort,
    required this.needsCoworkerOrHeadcount,
    required this.companyEngineerCount,
  });

  final PublicDemoPriceTier tier;
  final int capability;

  /// Lv the engineer is short of the band (0 = 技術力は足りている).
  final int levelShort;

  /// Upper band only: no co-worker at the same client and fewer than
  /// [PublicDemoPriceTier.upperTierCompanyHeadcount] engineers.
  final bool needsCoworkerOrHeadcount;
  final int companyEngineerCount;

  bool get meetsConditions => levelShort == 0 && !needsCoworkerOrHeadcount;

  int get requiredCapability => PublicDemoProjectTier.requiredCapability(tier);

  /// 「求める技術力70・今62」（案件側の条件と分かる形）.
  String get capabilityLine => '求める技術力$requiredCapability・今$capability';

  /// 「社員5名以上か同じ客先の仲間（今3名）」.
  String get headcountLine =>
      '社員${PublicDemoPriceTier.upperTierCompanyHeadcount}名以上か同じ客先の仲間'
      '（今$companyEngineerCount名）';

  /// One line on what is missing, or null when nothing is.
  String? get shortLine {
    if (meetsConditions) return null;
    return [
      if (levelShort > 0) capabilityLine,
      if (needsCoworkerOrHeadcount) headcountLine,
    ].join('・');
  }
}

/// Pure judgement and interview penalty for 案B.
class PublicDemoProposalCondition {
  const PublicDemoProposalCondition._();

  /// Interview rate points lost per Lv the engineer is short of the band.
  static const int penaltyPerLevelShort = 30;

  /// Interview rate points lost when the upper band's co-worker/headcount
  /// condition is not met.
  static const int headcountPenalty = 20;

  static PublicDemoProposalGap? gapFor({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required String engineerId,
    required String projectId,
  }) {
    final tier = PublicDemoProjectTier.forProjectId(projectId);
    final runtime = state.runtimeForOrNull(engineerId);
    if (tier == null || runtime == null) return null;
    final capability = runtime.actualCapability;
    final level = PublicDemoEngineerLevel.fromCapability(capability);
    final clientId = PublicDemoSeededProjectGenerator.regenerate(
      runSeed: state.runSeed,
      projectId: projectId,
    )?.client.id;
    final hasCoworker =
        clientId != null &&
        workflow.assignments.any(
          (other) =>
              other.engineerId != engineerId &&
              PublicDemoAssignmentPricing.clientIdFor(state, other) == clientId,
        );
    final judgement = PublicDemoPriceTierEligibility.judge(
      tier,
      PublicDemoPriceTierContext(
        month: state.month,
        engineerLevel: level,
        companyEngineerCount: state.engineerCount,
        hasCoworkerAtSameClient: hasCoworker,
      ),
    );
    final short = tier.requiredLevel - level;
    return PublicDemoProposalGap(
      tier: tier,
      capability: capability,
      levelShort: short > 0 ? short : 0,
      needsCoworkerOrHeadcount: judgement.blockers.contains(
        PublicDemoPriceTierBlocker.needsCoworkerOrHeadcount,
      ),
      companyEngineerCount: state.engineerCount,
    );
  }

  /// Rate points both interviews lose for [gap] (0 when the conditions are
  /// met).
  static int penaltyFor(PublicDemoProposalGap? gap) {
    if (gap == null) return 0;
    return gap.levelShort * penaltyPerLevelShort +
        (gap.needsCoworkerOrHeadcount ? headcountPenalty : 0);
  }

  /// The interview rate before any 同席 follow-up (fit and personality,
  /// minus [penaltyFor]) — what the 高／中／低 shown before a proposal is
  /// read from. Never shown as a number (HIDDEN-PARAMS-1).
  static int estimatedRate({
    required PublicDemoEngineerRuntime runtime,
    required Project project,
    required int penalty,
  }) {
    final base = SelectionEngine.successRate(
      PublicDemoEngineerProjectFit.engineerFor(runtime),
      project,
      SelectionStep.clientInterview,
    );
    return (base - penalty).clamp(5, 95).toInt();
  }

  /// 高 70以上 / 中 45以上 / 低.
  static PublicDemoInterviewChance chanceOf(int rate) => rate >= 70
      ? PublicDemoInterviewChance.high
      : rate >= 45
      ? PublicDemoInterviewChance.medium
      : PublicDemoInterviewChance.low;

  /// The reason line shown under the 高／中／低 circle.
  static String reasonFor({
    required PublicDemoProposalGap? gap,
    required PublicDemoMatchingProspect prospect,
  }) {
    final fit = '相性${prospect.label}';
    if (gap == null) return fit;
    if (!gap.meetsConditions) {
      return '${gap.shortLine}で条件に届かず、面談はかなり厳しい';
    }
    return '$fit・${gap.tier.label}の条件を満たす（${gap.capabilityLine}）';
  }
}

enum PublicDemoInterviewChance {
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoInterviewChance(this.label);
  final String label;
}

/// 面談結果の「何が効いたか」1行（Owner決定 2026-12-16）.
///
/// Only factors that actually move the interview rate are named: the band's
/// conditions (技術力の差・人数), the fit and personality the base rate is
/// built from (相性), and the follow-up choices made while sitting in
/// (同席). The largest one in the direction of the result is shown.
class PublicDemoInterviewFactor {
  const PublicDemoInterviewFactor._();

  static String lineFor({
    required bool passed,
    required PublicDemoProposalGap? gap,
    required int baseRate,
    required ClientInterviewSession? session,
  }) {
    final penalty = PublicDemoProposalCondition.penaltyFor(gap);
    final followUp = session == null
        ? 0
        : session.accumulatedEvaluation.total.clamp(-15, 15).toInt();
    // Each factor's signed effect on the rate, relative to an even 50.
    final factors = <(String, int)>[
      if (gap != null && gap.levelShort > 0)
        ('技術力の差（${gap.capabilityLine}）', -gap.levelShort *
            PublicDemoProposalCondition.penaltyPerLevelShort),
      if (gap != null && gap.needsCoworkerOrHeadcount)
        ('人数の条件（${gap.headcountLine}）',
            -PublicDemoProposalCondition.headcountPenalty),
      if (gap != null && gap.meetsConditions && gap.tier !=
          PublicDemoPriceTier.entry)
        ('技術力が条件を満たしていたこと（${gap.capabilityLine}）', 1),
      ('相性と人柄', baseRate - 50),
      if (followUp != 0) ('同席での補足', followUp),
    ];
    // Pick the strongest factor that pushed toward the actual result.
    final toward = [
      for (final f in factors)
        if (passed ? f.$2 > 0 : f.$2 < 0) f,
    ]..sort((a, b) => b.$2.abs().compareTo(a.$2.abs()));
    if (penalty > 0 && !passed) {
      final condition = toward.where((f) => f.$2 <= -20).firstOrNull;
      if (condition != null) return '効いたこと：${condition.$1}が大きく響いた';
    }
    final top = toward.firstOrNull;
    if (top == null) {
      return passed ? '効いたこと：大きな不足がなかった' : '効いたこと：あと一歩、運が足りなかった';
    }
    return passed ? '効いたこと：${top.$1}が効いた' : '効いたこと：${top.$1}が響いた';
  }
}
