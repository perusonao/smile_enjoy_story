/// How much remote work a [Project] allows.
///
/// 市場の常駐化（2026-12-24）: 4段階。onsite=完全常駐、weeklyThree=週3出社、
/// hybrid=ハイブリッド、remote=フルリモート.
enum RemotePolicy {
  onsite,
  weeklyThree,
  hybrid,
  remote;

  String get jsonValue => name;

  static RemotePolicy fromJson(String value) => RemotePolicy.values.firstWhere(
    (e) => e.name == value,
    orElse: () => throw ArgumentError('Unknown RemotePolicy: $value'),
  );
}
