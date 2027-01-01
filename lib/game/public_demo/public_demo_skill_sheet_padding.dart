import 'public_demo_rng.dart';

/// スキルシートの「盛り」（Owner決定 2026-12-17）.
///
/// 提案のときに「そのまま出す／少し盛る（経験+1年）」を選べる。盛ると:
///
/// - 面談の見込みが上がる（見られる経験が1年長くなる）.
/// - 参画したときの単価帯が1段（5万円）上がる.
/// - 上位会社面談で経歴を突っ込まれることがある（[probeChance]）.
///   突っ込まれたら、その面談は見送り.
/// - 参画してからは、本人の満足度が毎月下がる（[monthlySatisfactionPenalty]）.
/// - 毎月の締めで盛ったことがばれることがある（[exposureChance]）。ばれると
///   契約はその月で終わり、会社の評判が下がり（[exposureReputation]）、
///   その取引先との関係は「初取引」に戻る.
///
/// 「盛りっぱなし」が得にならないよう、リスクは単価の上振れより重くしてある
/// （1000シードの検証: `dart run tool/simulate_public_demo_economy_redesign.dart
/// 1000 0 pad`）.
class PublicDemoSkillSheetPadding {
  const PublicDemoSkillSheetPadding._();

  /// 盛る経験（月）.
  static const int paddedMonths = 12;

  /// 単価帯1段ぶん（円）.
  static const int rateBump = 50000;

  /// 面談で期待値を下げすぎたときの通知（理由と金額。2027-01-01）.
  static const String loweredRateNotice =
      '期待値を下げすぎたので、単価が1段下がった（−${rateBump ~/ 10000}万円/月）';

  /// 上位会社面談で経歴を突っ込まれる確率（%）.
  static const int probeChance = 20;

  /// 参画中、毎月の満足度の下がり.
  static const int monthlySatisfactionPenalty = 2;

  /// 参画中、毎月の締めでばれる確率（%）.
  static const int exposureChance = 10;

  /// ばれたときの会社の評判の下がり.
  static const int exposureReputation = 4;

  /// 上位会社面談で突っ込まれるか（同じ面談なら何度やり直しても同じ）.
  static bool rollProbe({
    required int runSeed,
    required int month,
    required String engineerId,
    required String projectId,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.clientBook,
        identifier: 'padding-probe:$engineerId:$projectId',
      ).nextInt(100) <
      probeChance;

  /// [month] の締めで、参画中の [engineerId] の盛りがばれるか.
  static bool rollExposure({
    required int runSeed,
    required int month,
    required String engineerId,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.clientBook,
        identifier: 'padding-exposure:$engineerId',
      ).nextInt(100) <
      exposureChance;
}
