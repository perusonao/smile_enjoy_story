/// 月末の資金ショート（Owner決定 2026-12-20）: 緊急融資.
///
/// 月末の締めで現金がマイナスになったら、月を進める前に
///
/// * 緊急融資を受けて続ける、または
/// * 受けずにゲームオーバー
///
/// のどちらかを必ず選ぶ（強制イベント）. 緊急融資は **1プレイにつき1回だけ**.
/// 融資を受けても立て直せず、のちの月末でもう一度マイナスになったら、その
/// 時点でゲームオーバー（猶予は無い）.
///
/// 5月の創業融資（[PublicDemoFoundingLoan]、300万円・利息なし・11月から月10万円）
/// やランダムイベントの追加融資とは別枠で、残高も別に持つ.
///
/// 条件（金額・利息・返済・企業価値への効き方）は、融資が常にお得にならない
/// ように置いてある:
///
/// * **金額**: 不足額 ＋ 直近1か月の固定支出（給与・家賃）の
///   [coverMonths] か月分を、[roundTo] 円単位に切り上げ. 不足を埋めて当面
///   回せるが、先々の赤字までは面倒を見ない.
/// * **利息**: 月 [interestPermille]‰（2%）を、毎月末の残高にかける.
///   銀行の通常の融資ではなく、つなぎの高めの金利.
/// * **返済**: つなぎ資金なので短く、元本を [repaymentMonths] か月で均等に
///   返す. 8月の締め以降の通常の締めで、利息と一緒に引く（4〜7月に受けた
///   場合も、引き始めは8月の締めから）.
/// * **企業価値**: 借入残は純資金から引かれる（創業融資と同じ）. さらに
///   「資金ショートを起こした会社」として [creditPenalty] を企業価値から
///   差し引く（銀行の信用が落ち、次の取引条件に響く分の円換算）.
///
/// 利息と返済で毎月の資金繰りが重くなるので、構造的な赤字の会社は、融資で
/// 数か月延命しても返済が追いつかず、次のマイナスでゲームオーバーになる.
class PublicDemoEmergencyLoan {
  const PublicDemoEmergencyLoan._();

  /// 不足を埋めたうえで、回せるようにする月数（固定支出のこの月数分を上乗せ）.
  static const int coverMonths = 2;

  /// 金額の下限（円）. 小さな不足でも、これだけは借りる.
  static const int minPrincipal = 1500000;

  /// 金額の上限（円）.
  static const int maxPrincipal = 8000000;

  /// 金額を切り上げる単位（円）.
  static const int roundTo = 100000;

  /// 月利（‰）. 20 = 2%/月（年24%）.
  static const int interestPermille = 20;

  /// 元本を返す月数.
  static const int repaymentMonths = 4;

  /// 資金ショート歴として企業価値から引く額（円）.
  static const int creditPenalty = 1500000;

  /// 融資額. [shortfall] はマイナスの現金の絶対値、[monthlyFixedCost] は
  /// 直近1か月の固定支出（給与と家賃. 分からなければ 0）.
  static int principalFor({
    required int shortfall,
    required int monthlyFixedCost,
  }) {
    final need =
        (shortfall < 0 ? 0 : shortfall) +
        (monthlyFixedCost < 0 ? 0 : monthlyFixedCost) * coverMonths;
    final rounded = ((need + roundTo - 1) ~/ roundTo) * roundTo;
    if (rounded < minPrincipal) return minPrincipal;
    if (rounded > maxPrincipal) return maxPrincipal;
    return rounded;
  }

  /// この締めの利息（残高 [balance] に月利）.
  static int interestFor(int balance) =>
      balance <= 0 ? 0 : (balance * interestPermille + 999) ~/ 1000;

  /// 毎月の元本返済額（元本 [principal] ÷ [repaymentMonths]、切り上げ）.
  static int monthlyRepaymentFor(int principal) =>
      principal <= 0 ? 0 : (principal + repaymentMonths - 1) ~/ repaymentMonths;

  /// この締めの元本返済（残高を超えない）.
  static int repaymentFor({required int principal, required int balance}) {
    if (balance <= 0) return 0;
    final due = monthlyRepaymentFor(principal);
    return balance < due ? balance : due;
  }

  /// 総額で見たときの利息（返しきるまでの合計. 画面の説明用）.
  static int totalInterestFor(int principal) {
    var balance = principal;
    var total = 0;
    while (balance > 0) {
      total += interestFor(balance);
      balance -= repaymentFor(principal: principal, balance: balance);
    }
    return total;
  }
}
