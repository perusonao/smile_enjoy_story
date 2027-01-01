import 'public_demo_assignment.dart';
import 'public_demo_rate_negotiation.dart';
import 'public_demo_rng.dart';

/// 再設計 第2段階「判断の密度」: what the player decides when a contract
/// reaches its last month.
enum PublicDemoRenewalChoice {
  /// 同条件で更新を打診する.
  renewSame('同条件で更新'),

  /// 単価+5万円で更新を交渉する（失敗すると同条件で更新を申し込み、客先
  /// 関係が下がる。契約が終わりやすくはならない）.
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

  /// [orderMonth] に決まった営業の案件が稼働（＝請求）し始める月。1年目の
  /// 4〜6月は翌月から、7月以降は決まった月から.
  static int workStartMonthFor(int orderMonth) =>
      orderMonth < firstTermMonth ? orderMonth + 1 : orderMonth;

  /// [workStartMonthFor] がその月になる理由（画面に出す一言）.
  static String workStartReason(int orderMonth) => orderMonth < firstTermMonth
      ? '1年目の4〜6月は、決まった翌月から稼働'
      : '7月以降は、決まった月から稼働';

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

  /// 同条件で更新を打診したときに、客先が更新する見込み（%）. 営業担当が
  /// いれば [salesRepRenewalBonus] を足す.
  static int sameTermsChance({
    required int clientRelation,
    required int satisfaction,
    required bool salesRepActive,
    int newsPoints = 0,
  }) =>
      (renewSameChance(
                clientRelation: clientRelation,
                satisfaction: satisfaction,
              ) +
              (salesRepActive ? salesRepRenewalBonus : 0) +
              newsPoints)
          .clamp(15, 97);

  /// 単価の表示（万円。端数があるときは小数1桁）.
  static String rateMan(int yen) => yen % 10000 == 0
      ? '${yen ~/ 10000}万円'
      : '${(yen / 10000).toStringAsFixed(1)}万円';

  /// 「単価74万円→74万円/月」. 更新の前後の単価はいつもこの形で出す.
  static String rateLine(int before, int after) =>
      '単価${rateMan(before)}→${rateMan(after)}/月';

  /// 単価が動いた通知. [causes] は理由と増減（円）で、金額は更新前後の差.
  static String rateChangeText({
    required String name,
    required int before,
    required int after,
    required List<(String, int)> causes,
  }) {
    final listed = [
      for (final (label, delta) in causes)
        causes.length == 1 ? label : '$label ${_signedMan(delta)}',
    ].join('・');
    return '$name：${rateLine(before, after)}（${_signedMan(after - before)}）。'
        '理由：$listed';
  }

  static String _signedMan(int yen) =>
      '${yen < 0 ? '−' : '+'}${rateMan(yen.abs())}';

  /// 月末の経営結果に出す更新の結果。単価が動いたときは「同条件」と呼ばず、
  /// 動いた内訳を添える（2026-12-31: 「同条件」と出て単価が上がる不一致の
  /// 修正）. [raise] は交渉の上げ幅、[eventDelta] は今月の出来事の増減.
  static String renewalResultText({
    required PublicDemoRenewalOutcome outcome,
    required int before,
    required int after,
    int raise = 0,
    int eventDelta = 0,
  }) {
    final line = rateLine(before, after);
    if (outcome == PublicDemoRenewalOutcome.raised) {
      final parts = eventDelta == 0
          ? ''
          : '。交渉${_signedMan(raise)}・出来事${_signedMan(eventDelta)}';
      return '単価交渉が通って更新（$line$parts）';
    }
    final failed =
        outcome == PublicDemoRenewalOutcome.negotiationFailedButRenewed
        ? '交渉は不成立、'
        : '';
    return before == after
        ? '$failed同条件で更新（$line）'
        : '$failed更新（$line。出来事で${_signedMan(after - before)}）';
  }

  /// Resolves [choice] for [assignment] at its last month's close.
  ///
  /// 終盤バランス（Owner承認 2026-12-29）: 単価交渉が通らなくても、同条件の
  /// 更新にフォールバックする。乱数は1回だけ引くので、同じ盤面で「同条件で
  /// 更新」なら続いた契約は、交渉しても必ず続く（交渉で契約終了が増えない）.
  /// 交渉の代償は行動1と客先との関係
  /// （[failedNegotiationRelationPenalty]）だけ.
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
    final same = sameTermsChance(
      clientRelation: relation,
      satisfaction: satisfaction,
      salesRepActive: salesRepBonus > 0,
      newsPoints: newsPoints,
    );
    final roll = rng.nextInt(100);
    if (choice == PublicDemoRenewalChoice.renewSame) {
      return roll < same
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
    if (roll < negotiate) return PublicDemoRenewalOutcome.raised;
    return roll < same
        ? PublicDemoRenewalOutcome.negotiationFailedButRenewed
        : PublicDemoRenewalOutcome.notRenewed;
  }
}
