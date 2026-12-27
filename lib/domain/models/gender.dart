/// 性別（Owner決定 2026-12-26「性別や国籍もあった方がいい」）.
///
/// 名前・顔の絵をそろえるための属性で、能力・給与・合否には使わない.
enum Gender {
  male('male', '男性'),
  female('female', '女性');

  const Gender(this.jsonValue, this.label);

  final String jsonValue;
  final String label;

  /// 保存の値から読む. 値がない（前のセーブ）なら null. 知らない値は例外.
  static Gender? tryParse(Object? raw) {
    if (raw == null) return null;
    for (final gender in values) {
      if (gender.jsonValue == raw) return gender;
    }
    throw FormatException('Invalid gender: $raw');
  }
}
