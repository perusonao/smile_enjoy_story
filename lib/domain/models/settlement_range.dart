/// SES 契約の精算幅（稼働時間の下限・上限）と超過・控除精算。
///
/// [settle] は一般的な「上下割」方式:
///
/// * 稼働時間 > 上限: 単価 + 単価 × (稼働時間 − 上限) ÷ 上限
/// * 稼働時間 < 下限: 単価 − 単価 × (下限 − 稼働時間) ÷ 下限
/// * 下限 ≦ 稼働時間 ≦ 上限: 単価どおり
///
/// 円未満は、超過額・控除額のそれぞれを切り捨てる（時間単価を先に丸めない）。
class SettlementRange {
  const SettlementRange(this.lowerHours, this.upperHours)
    : assert(lowerHours > 0),
      assert(upperHours >= lowerHours);

  /// 一番よくある精算幅（`docs/decisions/SES_SETTLEMENT-RANGE_2026-12-27.md`）.
  static const SettlementRange standard = SettlementRange(140, 180);

  final int lowerHours;
  final int upperHours;

  /// 超過分（円）。[hours] が上限以下なら 0.
  int excessPayFor(int price, int hours) =>
      hours > upperHours ? price * (hours - upperHours) ~/ upperHours : 0;

  /// 控除分（円、正の数）。[hours] が下限以上なら 0.
  int deductionFor(int price, int hours) =>
      hours < lowerHours ? price * (lowerHours - hours) ~/ lowerHours : 0;

  /// 単価 [price]（円/月）の契約で、[hours] 時間働いた月に請求する額（円）.
  int settle(int price, int hours) =>
      price + excessPayFor(price, hours) - deductionFor(price, hours);

  /// 「140-180h」.
  String get label => '$lowerHours-${upperHours}h';

  Map<String, dynamic> toJson() => {'lower': lowerHours, 'upper': upperHours};

  factory SettlementRange.fromJson(Map<String, dynamic> json) {
    final lower = json['lower'];
    final upper = json['upper'];
    if (lower is! int || upper is! int || lower <= 0 || upper < lower) {
      throw const FormatException('Invalid settlementRange');
    }
    return SettlementRange(lower, upper);
  }

  @override
  bool operator ==(Object other) =>
      other is SettlementRange &&
      other.lowerHours == lowerHours &&
      other.upperHours == upperHours;

  @override
  int get hashCode => Object.hash(lowerHours, upperHours);

  @override
  String toString() => label;
}
