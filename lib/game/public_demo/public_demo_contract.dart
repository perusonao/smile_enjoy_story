import 'public_demo_assignment.dart';
import 'public_demo_rate_negotiation.dart';
import 'public_demo_rng.dart';

/// 再設計 第2段階「判断の密度」: what the player decides when a contract
/// reaches its last month.
enum PublicDemoRenewalChoice {
  /// 同条件で更新を打診する.
  renewSame('同条件で更新'),

  /// 単価+5万円で更新を交渉する（失敗すると客先関係が下がり、同条件更新も
  /// 通りにくくなる）.
  negotiateRaise('単価+5万円/月で交渉'),

  /// 契約を終える（参画者は待機に戻る）.
  end('終了');

  const PublicDemoRenewalChoice(this.label);

  final String label;

  static PublicDemoRenewalChoice? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// How a contract's renewal turned out at its last month's close.
enum PublicDemoRenewalOutcome {
  renewed('同条件で更新'),
  raised('単価+5万円/月で更新'),
  negotiationFailedButRenewed('交渉は不成立、同条件で更新'),
  notRenewed('客先が更新を見送り'),
  ended('契約終了');

  const PublicDemoRenewalOutcome(this.label);

  final String label;

  bool get continues =>
      this == renewed || this == raised || this == negotiationFailedButRenewed;
}

/// 再設計 第2段階: contract terms (3か月標準、6か月の安定案件を混ぜる) and
/// renewal odds. 「年度末まで固定」 is gone: every contract runs to its own
/// end month, and the player decides there (同条件／+5万円交渉／終了).
///
/// Whether the client renews is decided by the client relation
/// ([PublicDemoAssignment.clientRelation]) and the engineer's satisfaction
/// ([PublicDemoSatisfaction]), so both stop being decoration.
class PublicDemoContract {
  const PublicDemoContract._();

  static const int standardTermMonths = 3;
  static const int stableTermMonths = 6;

  /// Share of single-person contracts that are 6-month stable cases.
  static const int stableSharePercent = 30;

  /// The +5万円 a successful renewal negotiation adds to the monthly rate
  /// (単価交渉 2026-12-18: 単価帯の上限+5万円まで、
  /// [PublicDemoRateNegotiation.raisedRate]).
  static const int negotiatedRaise = PublicDemoRateNegotiation.raise;

  /// Contracts that start before July (April–June orders) start their
  /// first term in July: the June continuation check is their trial
  /// period, exactly as in stage 1.
  static const int firstTermMonth = 7;

  /// Last month of the fiscal year: a contract ending here is not
  /// renewed in this demo (the year is over).
  static const int fiscalYearLastMonth = 15;

  static int termStartFor(int month) =>
      month < firstTermMonth ? firstTermMonth : month;

  /// 3 or 6 months, drawn once per contract from `(runSeed, start month,
  /// contract identity)`.
  static int termFor({
    required int runSeed,
    required int startMonth,
    required String contractIdentity,
  }) {
    final roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: startMonth,
      namespace: PublicDemoRngNamespace.contract,
      identifier: 'term:$contractIdentity',
    ).nextInt(100);
    return roll < stableSharePercent ? stableTermMonths : standardTermMonths;
  }

  /// Starting client relation: the project's own people and budget, plus
  /// a stable case's head start.
  static int initialRelationFor(PublicDemoAssignment assignment, int term) =>
      ((assignment.humanity + assignment.budgetHealth) ~/ 2 +
              (term == stableTermMonths ? 8 : 0))
          .clamp(30, 85);

  /// Monthly relation change while the engineer works there: a satisfied
  /// engineer does good work, an unhappy one shows it.
  static int monthlyRelationDeltaFor(int satisfaction) {
    if (satisfaction >= 70) return 2;
    if (satisfaction >= 55) return 1;
    if (satisfaction >= 40) return -1;
    return -4;
  }

  /// Relation lost when a +5万円 negotiation fails.
  static const int failedNegotiationRelationPenalty = 8;

  /// Chance (0–100) the client renews on the same terms.
  static int renewSameChance({
    required int clientRelation,
    required int satisfaction,
  }) => (60 + (clientRelation - 50) * 1.0 + (satisfaction - 50) * 0.5)
      .round()
      .clamp(15, 95);

  /// Chance (0–100) a +5万円 negotiation succeeds. A sales rep
  /// ([PublicDemoSalesRep.negotiationBonus]) raises it.
  ///
  /// 単価交渉（2026-12-18）: 取引先との関係（初取引−5／顔なじみ±0／信頼+5、
  /// [PublicDemoRateNegotiation.renewalTrustBonusFor]）で変わり、経歴を盛って
  /// 出した人は通りにくい（[PublicDemoRateNegotiation.renewalPaddedPenalty]）.
  static int negotiateChance({
    required int clientRelation,
    required int satisfaction,
    required int salesRepBonus,
    int trustBonus = 0,
    bool padded = false,
    int newsPoints = 0,
  }) =>
      (15 +
              (clientRelation - 55) * 1.0 +
              (satisfaction - 55) * 0.5 +
              salesRepBonus +
              trustBonus +
              // 業界ニュース（2026-12-20）: 分野の需要で、客先の更新・交渉の通りやすさが動く.
              newsPoints -
              (padded ? PublicDemoRateNegotiation.renewalPaddedPenalty : 0))
          .round()
          .clamp(5, 80);

  /// Percentage points a sales rep adds to a same-terms renewal.
  static const int salesRepRenewalBonus = 10;

  /// After a failed negotiation the client may still keep the engineer on
  /// the old terms, but less readily.
  static const int afterFailedNegotiationPenalty = 15;

  /// Resolves [choice] for [assignment] at its last month's close.
  static PublicDemoRenewalOutcome resolve({
    required int runSeed,
    required int month,
    required PublicDemoAssignment assignment,
    required PublicDemoRenewalChoice choice,
    required int satisfaction,
    required int salesRepBonus,
    int trustBonus = 0,
    bool padded = false,
    int newsPoints = 0,
  }) {
    if (choice == PublicDemoRenewalChoice.end) {
      return PublicDemoRenewalOutcome.ended;
    }
    final relation = assignment.clientRelation ?? 50;
    final rng = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.contract,
      identifier:
          'renewal:${assignment.engineerId}:'
          '${assignment.projectId ?? assignment.projectName}:'
          '${assignment.renewalCount}',
    );
    // A sales rep keeps the client relationship warm: same-terms renewals
    // and the fallback after a failed negotiation both get easier.
    final repActive = salesRepBonus > 0;
    final same =
        (renewSameChance(clientRelation: relation, satisfaction: satisfaction) +
                (repActive ? salesRepRenewalBonus : 0) +
                newsPoints)
            .clamp(15, 97);
    if (choice == PublicDemoRenewalChoice.renewSame) {
      return rng.nextInt(100) < same
          ? PublicDemoRenewalOutcome.renewed
          : PublicDemoRenewalOutcome.notRenewed;
    }
    final negotiate = negotiateChance(
      clientRelation: relation,
      satisfaction: satisfaction,
      salesRepBonus: salesRepBonus,
      trustBonus: trustBonus,
      padded: padded,
      newsPoints: newsPoints,
    );
    if (rng.nextInt(100) < negotiate) return PublicDemoRenewalOutcome.raised;
    final fallback = repActive
        ? same
        : (renewSameChance(
                    clientRelation: relation - failedNegotiationRelationPenalty,
                    satisfaction: satisfaction,
                  ) -
                  afterFailedNegotiationPenalty +
                  newsPoints)
              .clamp(5, 95);
    return rng.nextInt(100) < fallback
        ? PublicDemoRenewalOutcome.negotiationFailedButRenewed
        : PublicDemoRenewalOutcome.notRenewed;
  }
}
