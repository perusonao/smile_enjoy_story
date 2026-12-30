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

  /// 空き枠を待っている人（待機中と、入社して待機になる人）.
  int get demand => waitingNames.length + joiningNames.length;

  /// もう1人採ったとき、その人の分の枠が残るか.
  bool get hasRoomForNewHire => free > demand;

  /// 「取引先の枠 3/3人（空き0）」.
  String get countLine => '取引先の枠 $used/$capacity人（空き$free）';
}
