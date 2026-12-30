import 'public_demo_client_book.dart';
import 'public_demo_position.dart';
import 'public_demo_rng.dart';

/// 単価交渉（Owner決定 2026-12-18）.
///
/// 交渉できるのは2か所:
///
/// - 面談合格の直後: 「提示単価のまま受ける／単価を交渉する」。交渉は行動1.
///   通れば単価+5万円、だめなら単価はそのままで、その契約の客先との関係が
///   少し下がる（[newContractFailRelationPenalty]）.
/// - 契約更新: 「同条件で更新／単価交渉して更新／終了」
///   （[PublicDemoContract.resolve]）。通れば+5万円、だめでも同条件の更新に
///   フォールバックする（同条件より終了しやすくならない）.
///
/// どちらも、営業担当がいると通りやすく、取引先との関係（初取引→顔なじみ→
/// 信頼）が深いほど通りやすく、経歴を盛って出した人は通りにくい. 交渉で
/// 上げられるのは、単価帯の上限+5万円まで（[ceilingFor]）.
class PublicDemoRateNegotiation {
  const PublicDemoRateNegotiation._();

  /// 交渉が通ったときに上がる単価.
  static const int raise = 50000;

  /// 交渉で上げられる上限: 単価帯の上限からこの分まで.
  static const int ceilingOverBand = 50000;

  /// 面談合格直後の交渉が通らなかったとき、その契約の客先との関係が
  /// 下がる分（契約更新の交渉の失敗 −8 より小さい「少し」）.
  static const int newContractFailRelationPenalty = 5;

  /// 面談合格直後の交渉: 取引先との関係ごとの基本の成功率.
  static int newContractBaseFor(PublicDemoClientTrust trust) => switch (trust) {
    PublicDemoClientTrust.firstDeal => 15,
    PublicDemoClientTrust.familiar => 30,
    PublicDemoClientTrust.trusted => 50,
  };

  /// 面談合格直後の交渉: 営業担当の交渉の効きのうち、使う割合（%）.
  /// 新しい契約は営業担当がもともと単価を上乗せしている
  /// （[PublicDemoSalesRep.newContractPremium]）ので、更新の半分.
  static const int newContractSalesRepShare = 50;

  /// 盛って出した人の交渉が通りにくくなる分（面談直後）.
  static const int newContractPaddedPenalty = 25;

  /// 契約更新の交渉: 取引先との関係で足し引きする分.
  static int renewalTrustBonusFor(PublicDemoClientTrust? trust) =>
      switch (trust) {
        PublicDemoClientTrust.firstDeal => -5,
        PublicDemoClientTrust.familiar || null => 0,
        PublicDemoClientTrust.trusted => 5,
      };

  /// 盛って出した人の更新の交渉が通りにくくなる分.
  static const int renewalPaddedPenalty = 15;

  /// 交渉で上げられる単価の上限.
  static int ceilingFor(PublicDemoPosition tier) =>
      tier.maxRate + ceilingOverBand;

  /// [rate] を交渉で上げた後の単価（上限で止まる）.
  static int raisedRate({
    required int rate,
    required PublicDemoPosition tier,
  }) {
    final ceiling = ceilingFor(tier);
    if (rate >= ceiling) return rate;
    final raised = rate + raise;
    return raised > ceiling ? ceiling : raised;
  }

  /// [rate] から交渉で上がる分（上限なら0）.
  static int raiseFor({required int rate, required PublicDemoPosition tier}) =>
      raisedRate(rate: rate, tier: tier) - rate;

  /// まだ上げる余地があるか.
  static bool hasRoom({required int rate, required PublicDemoPosition tier}) =>
      rate < ceilingFor(tier);

  /// 面談合格直後の交渉の成功率（%）.
  static int newContractChance({
    required PublicDemoClientTrust trust,
    required int salesRepBonus,
    required bool padded,
    int contactBonus = 0,
  }) =>
      (newContractBaseFor(trust) +
              contactBonus +
              salesRepBonus * newContractSalesRepShare ~/ 100 -
              (padded ? newContractPaddedPenalty : 0))
          .clamp(5, 90);

  /// 成功率の理由（短い言葉を「・」でつなぐ）.
  static String reasonLine({
    required PublicDemoClientTrust? trust,
    required bool salesRep,
    required bool padded,
    String? relationLabel,
    int? satisfaction,
  }) => [
    switch (trust) {
      PublicDemoClientTrust.firstDeal => '初取引の相手',
      PublicDemoClientTrust.familiar => '顔なじみの取引先',
      PublicDemoClientTrust.trusted => '信頼のある取引先',
      null => '直契約の相手',
    },
    if (relationLabel != null) '客先との関係$relationLabel',
    if (satisfaction != null) '満足度$satisfaction/100',
    salesRep ? '営業担当あり' : '営業担当なし',
    if (padded) '経歴を盛って出している',
  ].join('・');

  /// 面談合格直後の交渉の結果（[runSeed]・月・人・案件で決まる。読み直しても
  /// 変わらない）.
  static bool rollNewContract({
    required int runSeed,
    required int month,
    required String engineerId,
    required String projectId,
    required int chance,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.rateNegotiation,
        identifier: 'new-contract:$engineerId:$projectId',
      ).nextInt(100) <
      chance;
}

/// 面談合格直後の交渉の見込み（判断シートに出す）.
class PublicDemoNewContractOffer {
  const PublicDemoNewContractOffer({
    required this.engineerId,
    required this.projectId,
    required this.tier,
    required this.offeredRate,
    required this.raisedRate,
    required this.chance,
    required this.reason,
    this.blockReason,
  });

  final String engineerId;
  final String projectId;
  final PublicDemoPosition tier;

  /// 提示単価（このまま受けたときの単価）.
  final int offeredRate;

  /// 交渉が通ったときの単価（上限で止まる）.
  final int raisedRate;

  /// 交渉の成功率（%）.
  final int chance;
  final String reason;

  /// 交渉できない理由（できるなら null）.
  final String? blockReason;

  bool get canNegotiate => blockReason == null;
}
