/// 画面に出す数字の「単一の計算と定義」（2026-12-22 テストプレイ指摘3）.
///
/// 同じ数字が画面ごとに違う計算（切り捨て `~/ 10000`・四捨五入・1人ずつの
/// 合計）で出て食い違って見えたため、ここに1つずつ定義する。画面は必ず
/// ここを通す.
abstract final class PublicDemoNumbers {
  /// 円を万円に四捨五入（符号をそろえる）.
  static int man(int yen) {
    final value = (yen.abs() / 10000).round();
    return yen < 0 ? -value : value;
  }

  /// 1人ずつの金額（円）を万円で出し、足すとちょうど [targetMan] になるよう
  /// 丸める（最大剰余法）。丸めは合計側に合わせる（2026-12-25: 1人ずつ
  /// 四捨五入した合計と、合計から引いた内訳が1万円ずれた）。合計と1人ずつの
  /// 合計が離れすぎている（端数の丸めでは説明できない）ときは、ふつうの
  /// 四捨五入のまま返す.
  static List<int> apportionMan(List<int> yen, int targetMan) {
    final plain = [for (final v in yen) man(v)];
    if (yen.isEmpty || yen.any((v) => v < 0)) return plain;
    final plainSum = plain.fold<int>(0, (a, b) => a + b);
    if ((plainSum - targetMan).abs() > yen.length) return plain;
    final result = [for (final v in yen) v ~/ 10000];
    var rest = targetMan - result.fold<int>(0, (a, b) => a + b);
    if (rest < 0 || rest > yen.length) return plain;
    final order = List<int>.generate(yen.length, (i) => i)
      ..sort((a, b) {
        final byRemainder = (yen[b] % 10000).compareTo(yen[a] % 10000);
        return byRemainder != 0 ? byRemainder : a.compareTo(b);
      });
    for (final i in order) {
      if (rest == 0) break;
      result[i] += 1;
      rest -= 1;
    }
    return result;
  }

  /// 2つの金額の「画面に出る差」（円）. それぞれを万円に四捨五入してから引く
  /// ので、画面の2つの数字を引いた値と必ず一致する（差を円のまま丸めると
  /// 1万円ずれた）. 増減・見込みとの差はこれで出す.
  static int diffYen(int afterYen, int beforeYen) =>
      (man(afterYen) - man(beforeYen)) * 10000;

  /// 内訳を足した合計（円）. 1つずつ万円に四捨五入してから足すので、画面の
  /// 内訳を足した値と必ず一致する.
  static int sumYen(Iterable<int> parts) =>
      parts.fold<int>(0, (sum, v) => sum + man(v)) * 10000;

  /// 粗利（円）＝ 単価 − 人件費（または協力会社への支払い）. 画面に出る
  /// 「単価〇万円」「人件費〇万円」の差と必ず一致するよう、それぞれを万円に
  /// 四捨五入してから引く（43万円−37万円＝6万円。端数の引き算で7万円に
  /// ならない）. 1人ずつの値の合計が全体の粗利と一致する.
  static int grossYen(int rateYen, int costYen) =>
      (man(rateYen) - man(costYen)) * 10000;

  /// 粗利（万円）.
  static int grossMan(int rateYen, int costYen) => man(rateYen) - man(costYen);

  /// 現金などの増減の表示: 増えたら「＋12万円」、減ったら「−12万円」、
  /// 変わらなければ「±0万円」. 会計では「▲」はマイナスを表すので、増えた
  /// ときに「▲」は使わない（▲が増えた意味にも減った意味にも見えた）.
  static String deltaLabel(int yen) {
    final value = man(yen);
    if (value == 0) return '±0万円';
    return value > 0 ? '+$value万円' : '−${-value}万円';
  }
}

/// お金の言葉の定義と丸めの注記（Owner決定 2026-12-28: 1万円単位の食い違い）.
/// 内訳シートと月末の経営結果が同じ文を出す.
abstract final class PublicDemoMoneyDefinitions {
  static const String rounding = '各金額は万円に四捨五入。足し引きの1万円差は「端数」';
  static const String income = '入金＝先月の売上（単価の合計）が今月末に入るお金';
  static const String labor = '人件費＝給与+社会保険など15%、総務・営業などの分も含む';
  static const String paidOut = '出金＝人件費+家賃+その他（借入れは含まない）';
}

/// 判断の件数の定義（2026-12-22 テストプレイ指摘3）.
///
/// 「件」は束ねる前の判断1つずつの数に統一する（ホームの「判断N件」・
/// 束の題名「任意の判断（N件）」・判断キューが同じ数を指す）.
class PublicDemoDecisionCounts {
  const PublicDemoDecisionCounts({
    required this.total,
    required this.urgent,
    required this.optional,
  });

  /// 判断の合計（束ねる前の件数）.
  final int total;

  /// 必須・期限つきの判断.
  final int urgent;

  /// 今月見送っても進められる任意の判断.
  final int optional;

  /// ホームの1行: 必須・期限があれば「判断N件（必須・期限M件）」、全部が
  /// 任意なら「任意の判断N件（見送り可）」、混ざるなら「判断N件（うち任意K件・
  /// 見送り可）」.
  String get homeLabel {
    if (urgent > 0) return '判断$total件（必須・期限$urgent件）';
    if (optional == total) return '任意の判断$total件（見送り可）';
    if (optional == 0) return '判断$total件';
    return '判断$total件（うち任意$optional件・見送り可）';
  }
}
