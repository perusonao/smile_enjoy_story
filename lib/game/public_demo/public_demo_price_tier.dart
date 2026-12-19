import 'public_demo_engineer_runtime.dart';
import 'public_demo_rng.dart';

/// 再設計 第1段階「経済構造の判定」(Owner決定 2026-12-15): the price bands an
/// assignment can be billed in. Revenue is the assignment's own unit price
/// (see [PublicDemoAssignment.monthlyRate]); the former company-wide flat
/// ¥600,000/assigned engineer rule is abolished.
///
/// Bands (¥/person/month) and entry conditions, exactly as decided:
///
/// | tier     | rate          | condition                                        |
/// |----------|---------------|--------------------------------------------------|
/// | entry    | 45〜55万      | none                                             |
/// | standard | 60〜75万      | Lv2以上                                          |
/// | upper    | 75〜90万      | Lv3以上 かつ（同客先稼働者あり or エンジニア5名以上）|
/// | lead     | 80〜90万 ×2名 | Lv4を含む2名、9月〜                              |
/// | team     | 85〜95万 ×3名 | Lv4を含む3名、10月公募                           |
///
/// Stage 1 defines and judges every tier ([PublicDemoPriceTierEligibility]),
/// but only the single-person tiers (entry/standard/upper) are reachable by
/// an ordinary order. Lead/team acquisition is an event (team proposal,
/// recruitment of a leader) that belongs to stage 2, so no order path
/// produces them yet.
enum PublicDemoPriceTier {
  entry(
    label: '入門',
    minRate: 450000,
    maxRate: 550000,
    requiredLevel: 1,
    headcount: 1,
    availableFromMonth: 4,
  ),
  standard(
    label: '標準',
    minRate: 600000,
    maxRate: 750000,
    requiredLevel: 2,
    headcount: 1,
    availableFromMonth: 4,
  ),
  upper(
    label: '上位',
    minRate: 750000,
    maxRate: 900000,
    requiredLevel: 3,
    headcount: 1,
    availableFromMonth: 4,
  ),
  lead(
    label: 'リード',
    minRate: 800000,
    maxRate: 900000,
    requiredLevel: 4,
    headcount: 2,
    availableFromMonth: 9,
  ),
  team(
    label: 'チーム',
    minRate: 850000,
    maxRate: 950000,
    requiredLevel: 4,
    headcount: 3,
    availableFromMonth: 10,
  ),

  /// 製品版 調整1: 直契約のプライム帯（2年目から。エンジニア8名以上かつ
  /// Lv4が2名いると直契約の案件が出る。出せるのはLv4の人だけ）.
  prime(
    label: 'プライム',
    minRate: 950000,
    maxRate: 1100000,
    requiredLevel: 4,
    headcount: 1,
    availableFromMonth: 16,
  );

  const PublicDemoPriceTier({
    required this.label,
    required this.minRate,
    required this.maxRate,
    required this.requiredLevel,
    required this.headcount,
    required this.availableFromMonth,
  });

  final String label;
  final int minRate;
  final int maxRate;

  /// Lv the tier requires — for lead/team, of the one leader (the rest of
  /// the team only has to be field-ready).
  final int requiredLevel;

  /// People one contract of this tier staffs at once (lead 2, team 3).
  final int headcount;

  /// Internal month (4 = April … 15 = March) the tier first appears.
  final int availableFromMonth;

  bool get isMultiPerson => headcount > 1;

  /// Tiers an ordinary single-engineer order can land in (stage 1).
  static const singlePersonTiers = [entry, standard, upper];

  /// Company engineer headcount that opens the upper tier without a
  /// co-worker already at the same client.
  static const int upperTierCompanyHeadcount = 5;

  /// 製品版 調整1: 直契約（プライム帯）が開くエンジニアの人数と、Lv4の人数.
  static const int primeTierCompanyHeadcount = 8;
  static const int primeTierLevel4Count = 2;

  /// Rate step inside a band (¥10,000): prices read as "68万", never "68.3万".
  static const int rateStep = 10000;

  static PublicDemoPriceTier? fromName(Object? raw) => raw is String
      ? values.where((tier) => tier.name == raw).firstOrNull
      : null;
}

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

  final PublicDemoPriceTier tier;
  final List<PublicDemoPriceTierBlocker> blockers;

  bool get isEligible => blockers.isEmpty;
}

/// Pure entry-condition judgement for every [PublicDemoPriceTier].
class PublicDemoPriceTierEligibility {
  const PublicDemoPriceTierEligibility._();

  static PublicDemoPriceTierJudgement judge(
    PublicDemoPriceTier tier,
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
      if (tier == PublicDemoPriceTier.prime &&
          context.companyEngineerCount <
              PublicDemoPriceTier.primeTierCompanyHeadcount) {
        blockers.add(PublicDemoPriceTierBlocker.needsCoworkerOrHeadcount);
      }
      if (tier == PublicDemoPriceTier.upper &&
          !context.hasCoworkerAtSameClient &&
          context.companyEngineerCount <
              PublicDemoPriceTier.upperTierCompanyHeadcount) {
        blockers.add(PublicDemoPriceTierBlocker.needsCoworkerOrHeadcount);
      }
    }
    return PublicDemoPriceTierJudgement(tier, blockers);
  }

  /// The highest single-person tier [context] opens. Entry has no
  /// condition, so there is always an answer.
  static PublicDemoPriceTier bestSinglePersonTier(
    PublicDemoPriceTierContext context,
  ) {
    var best = PublicDemoPriceTier.entry;
    for (final tier in PublicDemoPriceTier.singlePersonTiers) {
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
    required PublicDemoPriceTier tier,
    required int runSeed,
    required int month,
    required String contractIdentity,
  }) {
    final steps = (tier.maxRate - tier.minRate) ~/ PublicDemoPriceTier.rateStep;
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.contractPricing,
      identifier: '${tier.name}:$contractIdentity',
    );
    return tier.minRate +
        random.nextInt(steps + 1) * PublicDemoPriceTier.rateStep;
  }

  /// Band midpoint, rounded down to [PublicDemoPriceTier.rateStep].
  static int midpoint(PublicDemoPriceTier tier) =>
      ((tier.minRate + tier.maxRate) ~/ 2) ~/
      PublicDemoPriceTier.rateStep *
      PublicDemoPriceTier.rateStep;
}
