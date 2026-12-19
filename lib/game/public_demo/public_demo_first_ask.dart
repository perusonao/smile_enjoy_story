/// 初回だけ強制のイベント（Owner決定 2026-12-19）.
///
/// 取引先拡大と採用活動は、最初の1回だけ「やるか／やらないか」を必ず選ばせる
/// （強制なのは選ぶことだけ。「しない」も選べる）。2回目以降は任意で、判断待ちに
/// 残して見送れる。答えたかどうかは [PublicDemoManagementState.firstAsks] に
/// 残す（空ならセーブに書かない）.
enum PublicDemoFirstAsk {
  /// 最初の参画が決まったあとの「取引先を増やしますか？」（新規開拓）.
  clients,

  /// 創業メンバー2人が参画したあとの「募集を始めますか？」（求人）.
  recruitment;

  static PublicDemoFirstAsk? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}
