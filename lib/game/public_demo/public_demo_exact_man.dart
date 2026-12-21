/// 円を「万円」で、端数があれば小数で出す（1.5万円・20.5万円）.
///
/// 給与・昇給の金額表示用（Owner決定 2026-12-21: ひよりの評価で、切り捨て
/// （`~/ 10000`）と四捨五入が画面ごとに混ざり、昇給の額と月給が食い違って
/// 見えた）。画面は必ずこの関数で、実際に動く金額をそのまま出す.
String publicDemoExactManYen(int yen, {bool signed = false}) {
  final sign = yen < 0 ? '−' : (signed ? '+' : '');
  final abs = yen.abs();
  if (abs % 10000 == 0) return '$sign${abs ~/ 10000}万円';
  var text = (abs / 10000).toStringAsFixed(2);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  return '$sign$text万円';
}
