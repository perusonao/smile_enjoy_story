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

  /// 粗利（円）＝ 単価 − 人件費（または協力会社への支払い）. 画面に出る
  /// 「単価〇万円」「人件費〇万円」の差と必ず一致するよう、それぞれを万円に
  /// 四捨五入してから引く（43万円−37万円＝6万円。端数の引き算で7万円に
  /// ならない）. 1人ずつの値の合計が全体の粗利と一致する.
  static int grossYen(int rateYen, int costYen) =>
      (man(rateYen) - man(costYen)) * 10000;

  /// 粗利（万円）.
  static int grossMan(int rateYen, int costYen) =>
      man(rateYen) - man(costYen);

  /// 現金などの増減の表示: 増えたら「＋12万円」、減ったら「−12万円」、
  /// 変わらなければ「±0万円」. 会計では「▲」はマイナスを表すので、増えた
  /// ときに「▲」は使わない（▲が増えた意味にも減った意味にも見えた）.
  static String deltaLabel(int yen) {
    final value = man(yen);
    if (value == 0) return '±0万円';
    return value > 0 ? '+$value万円' : '−${-value}万円';
  }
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
