import '../../../game/public_demo/public_demo_aggregate.dart';

/// 文の中の「満足度±N」を、実際に画面の満足度が動く値に置き換える
/// （2026-12-25 テストプレイ: 判断シートの予告と実行後の表示が食い違った）.
///
/// [nominal] はその選択肢が指定している増減。N がその値と同じ所だけを、
/// [aggregate] で計算した実際の増減にする（複数人で違うときは「+3〜+5」）.
String publicDemoActualSatisfactionText(
  PublicDemoAggregate aggregate,
  String text,
  Map<String, int> nominal, {
  bool alreadyApplied = false,
}) {
  if (nominal.isEmpty) return text;
  final actual = aggregate.satisfactionChangeOf(
    nominal,
    alreadyApplied: alreadyApplied,
  );
  return text.replaceAllMapped(RegExp('満足度([+\uFF0B−-])([0-9]+)'), (match) {
    final sign = match[1] == '+' || match[1] == '\uFF0B' ? 1 : -1;
    final value = sign * int.parse(match[2]!);
    final values = [
      for (final entry in nominal.entries)
        if (entry.value == value && actual[entry.key] != null)
          actual[entry.key]!,
    ]..sort();
    if (values.isEmpty) return match[0]!;
    return values.first == values.last
        ? '満足度${publicDemoSignedPoints(values.first)}'
        : '満足度${publicDemoSignedPoints(values.first)}〜'
              '${publicDemoSignedPoints(values.last)}';
  });
}

/// 「+5」「−4」「±0」.
String publicDemoSignedPoints(int value) => value > 0
    ? '+$value'
    : value < 0
    ? '−${-value}'
    : '±0';
