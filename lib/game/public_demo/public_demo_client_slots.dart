/// 取引先枠の数え方（表示用. Owner決定 2026-12-29）.
///
/// 実際の提案可否（`proposalBlockReason`）と同じ数え方
/// （`clientHeadcount`・`clientCapacity`）を、画面に見せるためにまとめたもの.
/// 直契約の相手は帳簿の取引先ではないので数えない.
library;

/// 取引先の枠を使っている理由.
enum PublicDemoSlotUse {
  working('参画中'),
  inSelection('提案・面談中'),
  heldOffer('合格オファー保持'),
  preEntry('入社前に決定'),
  staffRequest('増員で参画決定'),
  partner('BP人材');

  const PublicDemoSlotUse(this.label);

  final String label;
}

class PublicDemoSlotMember {
  const PublicDemoSlotMember({required this.name, required this.use});

  final String name;
  final PublicDemoSlotUse use;
}

class PublicDemoClientSlot {
  const PublicDemoClientSlot({
    required this.clientId,
    required this.name,
    required this.trustLabel,
    required this.capacity,
    required this.members,
  });

  final String clientId;
  final String name;
  final String trustLabel;
  final int capacity;
  final List<PublicDemoSlotMember> members;

  int get used => members.length;
  int get free => used >= capacity ? 0 : capacity - used;

  /// 枠の中に入っている人数（[seated] + [free] は必ず [capacity]）.
  int get seated => used >= capacity ? capacity : used;

  /// 枠の数を超えて入っている人数（チームでの参画・入社前の決定などで起きる）.
  int get over => used - seated;

  /// 「2/2」。枠を超えた人がいれば「2/2・枠外1」.
  String get countLabel => '$seated/$capacity${over > 0 ? '・枠外$over' : ''}';

  /// 「2/2（佐藤 健・鈴木 葵）」. 使っている人がいなければ [countLabel] だけ.
  String get occupancyLabel => members.isEmpty
      ? countLabel
      : '$countLabel（${[for (final m in members) m.name].join('・')}）';
}

class PublicDemoSlotOverview {
  const PublicDemoSlotOverview({
    required this.clients,
    required this.waitingNames,
    required this.joiningNames,
    required this.outlookLine,
  });

  final List<PublicDemoClientSlot> clients;

  /// 参画先がなく、まだどの枠も使っていない社員.
  final List<String> waitingNames;

  /// 今月の締めで入社して、参画先がまだ決まっていない人.
  final List<String> joiningNames;

  /// 次に枠が増える見通し（新規開拓の条件と開通の月）.
  final String outlookLine;

  int get used => clients.fold(0, (a, c) => a + c.used);
  int get capacity => clients.fold(0, (a, c) => a + c.capacity);
  int get free => clients.fold(0, (a, c) => a + c.free);
  int get seated => clients.fold(0, (a, c) => a + c.seated);
  int get over => clients.fold(0, (a, c) => a + c.over);

  /// 空き枠を待っている人（待機中と、入社して待機になる人）.
  int get demand => waitingNames.length + joiningNames.length;

  /// もう1人採ったとき、その人の分の枠が残るか.
  bool get hasRoomForNewHire => free > demand;

  /// 「取引先の枠 3/3人（空き0）」。枠を超えた人は分けて数える（合計を
  /// まとめて「3/3（空き1）」と出すと、足し算が合わない）.
  String get countLine => '取引先の枠 $seated/$capacity人（空き$free）$overNote';

  /// 取引先ごとの内訳「Axis Soft 2/2（佐藤 健・鈴木 葵）／Bright Solutions 0/1」.
  /// 合計（[countLine]）と同じ画面に出す.
  String get breakdownLine =>
      [for (final c in clients) '${c.name} ${c.occupancyLabel}'].join('／');

  /// 「・枠外1人」。枠を超えた人がいなければ空.
  String get overNote => over > 0 ? '・枠外$over人' : '';
}
