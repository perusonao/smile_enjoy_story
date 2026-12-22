import 'public_demo_engineer_runtime.dart';
import 'public_demo_position.dart';
import 'public_demo_rng.dart';

// 単価帯は [PublicDemoPosition]（PG〜PM）に統合した（Owner決定 2026-12-20）.
// 以前の入門／標準／上位／リード／チーム／直契約は、PG／SE／SL／TL／PL／PM.
// このファイルは、ポジションに入る条件の判定と、帯の中の単価の抽選を持つ.
// 売上は案件ごとの単価（[PublicDemoAssignment.monthlyRate]）で、会社一律の
// 60万円×人数の旧ルールは廃止済み.

/// Engineer Lv (1〜4) derived from [PublicDemoEngineerRuntime.actualCapability].
///
/// Lv1 is "just field-ready or below" (< 70; the field-sales bar itself is
/// [PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement] = 60), then
/// one Lv per 10 capability points. Founding Sato (78) starts at Lv2 and
/// reaches Lv3 after about two assigned months; Suzuki (52) is Lv1.
class PublicDemoEngineerLevel {
  const PublicDemoEngineerLevel._();

  static const int maxLevel = 4;

  /// Capability at which each Lv starts (index = Lv - 1).
  static const List<int> thresholds = [0, 70, 80, 90];

  static int fromCapability(int capability) {
    var level = 1;
    for (var lv = 2; lv <= maxLevel; lv++) {
      if (capability >= thresholds[lv - 1]) level = lv;
    }
    return level;
  }
}

/// Everything the entry conditions of a tier look at, for one engineer (or
/// the leader of a multi-person contract).
class PublicDemoPriceTierContext {
  const PublicDemoPriceTierContext({
    required this.month,
    required this.engineerLevel,
    required this.companyEngineerCount,
    this.hasCoworkerAtSameClient = false,
    this.teamMemberLevels = const [],
  });

  /// Internal month the contract would start in.
  final int month;
  final int engineerLevel;

  /// Engineers on the company roster (founders + joined hires; general
  /// affairs excluded).
  final int companyEngineerCount;

  /// Another company engineer is currently assigned at the same client.
  final bool hasCoworkerAtSameClient;

  /// For lead/team only: Lv of every member proposed together, the leader
  /// included. Empty for a single-person judgement.
  final List<int> teamMemberLevels;
}

/// Why a tier is (not) open — one line each, for the player-facing
/// explanation and for tests.
enum PublicDemoPriceTierBlocker {
  notYetAvailable,
  levelTooLow,
  needsCoworkerOrHeadcount,
  needsMoreMembers,
  needsLeader,
}

class PublicDemoPriceTierJudgement {
  const PublicDemoPriceTierJudgement(this.tier, this.blockers);

  final PublicDemoPosition tier;
  final List<PublicDemoPriceTierBlocker> blockers;

  bool get isEligible => blockers.isEmpty;
}

/// Pure entry-condition judgement for every [PublicDemoPosition].
class PublicDemoPriceTierEligibility {
  const PublicDemoPriceTierEligibility._();

  static PublicDemoPriceTierJudgement judge(
    PublicDemoPosition tier,
    PublicDemoPriceTierContext context,
  ) {
    final blockers = <PublicDemoPriceTierBlocker>[];
    if (context.month < tier.availableFromMonth) {
      blockers.add(PublicDemoPriceTierBlocker.notYetAvailable);
    }
    if (tier.isMultiPerson) {
      final members = context.teamMemberLevels;
      if (members.length < tier.headcount) {
        blockers.add(PublicDemoPriceTierBlocker.needsMoreMembers);
      }
      if (!members.any((level) => level >= tier.requiredLevel)) {
        blockers.add(PublicDemoPriceTierBlocker.needsLeader);
      }
    } else {
      if (context.engineerLevel < tier.requiredLevel) {
        blockers.add(PublicDemoPriceTierBlocker.levelTooLow);
      }
      if (tier == PublicDemoPosition.pm &&
          context.companyEngineerCount <
              PublicDemoPosition.pmCompanyHeadcount) {
        blockers.add(PublicDemoPriceTierBlocker.needsCoworkerOrHeadcount);
      }
      if (tier == PublicDemoPosition.sl &&
          !context.hasCoworkerAtSameClient &&
          context.companyEngineerCount <
              PublicDemoPosition.slCompanyHeadcount) {
        blockers.add(PublicDemoPriceTierBlocker.needsCoworkerOrHeadcount);
      }
    }
    return PublicDemoPriceTierJudgement(tier, blockers);
  }

  /// The highest single-person tier [context] opens. Entry has no
  /// condition, so there is always an answer.
  static PublicDemoPosition bestSinglePersonTier(
    PublicDemoPriceTierContext context,
  ) {
    var best = PublicDemoPosition.pg;
    for (final tier in PublicDemoPosition.singlePersonPositions) {
      if (judge(tier, context).isEligible) best = tier;
    }
    return best;
  }
}

/// Deterministic unit price inside a band: a pure function of
/// `(runSeed, month, contract identity)`, so a reload never re-rolls it.
class PublicDemoPriceTierRate {
  const PublicDemoPriceTierRate._();

  static int draw({
    required PublicDemoPosition tier,
    required int runSeed,
    required int month,
    required String contractIdentity,
  }) {
    final steps = (tier.maxRate - tier.minRate) ~/ PublicDemoPosition.rateStep;
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.contractPricing,
      identifier: '${tier.saveName}:$contractIdentity',
    );
    return tier.minRate +
        random.nextInt(steps + 1) * PublicDemoPosition.rateStep;
  }

  /// Band midpoint, rounded down to [PublicDemoPosition.rateStep].
  static int midpoint(PublicDemoPosition tier) =>
      ((tier.minRate + tier.maxRate) ~/ 2) ~/
      PublicDemoPosition.rateStep *
      PublicDemoPosition.rateStep;
}
