/// 再設計 第4段階「ランダムイベント＋評判」の有効・無効.
///
/// ゲーム本体は常に両方とも有効。比較シミュレーション
/// (`tool/simulate_public_demo_economy_redesign.dart`) だけが、イベントと
/// 評判を外した経済を同じシードで並べるために切り替える。保存データには
/// 書かない。
class PublicDemoStage4Rules {
  const PublicDemoStage4Rules._();

  /// 月1件のランダムイベント ([PublicDemoRandomEvent]).
  static bool randomEventsEnabled = true;

  /// 会社の評判 ([PublicDemoReputation]).
  static bool reputationEnabled = true;

  /// Runs [body] with the given switches and restores them afterwards.
  static T withRules<T>({
    required bool events,
    required bool reputation,
    required T Function() body,
  }) {
    final previousEvents = randomEventsEnabled;
    final previousReputation = reputationEnabled;
    randomEventsEnabled = events;
    reputationEnabled = reputation;
    try {
      return body();
    } finally {
      randomEventsEnabled = previousEvents;
      reputationEnabled = previousReputation;
    }
  }
}
