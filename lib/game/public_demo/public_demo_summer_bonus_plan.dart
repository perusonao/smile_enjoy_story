/// Bonus levels of Public Demo.
///
/// 賞与の査定（Owner決定 2026-12-21）: メンバーごとに4段階を付ける.
/// 名前は昔のセーブとの互換のため変えない（`none`/`half`/`one`）.
/// 画面では [oneAndHalf]＝増額1.5か月分、[one]＝標準1か月分、[half]＝減額
/// 0.5か月分、[none]＝なし（0円）と呼ぶ.
enum PublicDemoSummerBonusPlan {
  none,
  half,
  one,
  oneAndHalf;

  double get months => switch (this) {
    PublicDemoSummerBonusPlan.none => 0,
    PublicDemoSummerBonusPlan.half => 0.5,
    PublicDemoSummerBonusPlan.one => 1.0,
    PublicDemoSummerBonusPlan.oneAndHalf => 1.5,
  };

  /// 画面の呼び名.
  String get label => switch (this) {
    PublicDemoSummerBonusPlan.none => 'なし',
    PublicDemoSummerBonusPlan.half => '減額',
    PublicDemoSummerBonusPlan.one => '標準',
    PublicDemoSummerBonusPlan.oneAndHalf => '増額',
  };

  /// 月数つきの呼び名.
  String get monthsLabel => switch (this) {
    PublicDemoSummerBonusPlan.none => '出さない（0円）',
    PublicDemoSummerBonusPlan.half => '減額0.5か月分',
    PublicDemoSummerBonusPlan.one => '標準1か月分',
    PublicDemoSummerBonusPlan.oneAndHalf => '増額1.5か月分',
  };

  /// 約束の1か月分より少ない（減額・なし）.
  bool get isCut => months < 1;
}
