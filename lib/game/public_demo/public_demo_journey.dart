import 'public_demo_client_contacts.dart';
import 'public_demo_life_events.dart';
import 'public_demo_milestones.dart';
import 'public_demo_sales_team.dart';

/// 面白さのための「人・物語・節目」（Owner決定 2026-12-20）をまとめる帳簿.
///
/// 社員の私生活エピソード・客先担当者との関係・節目の記録を1か所に持つ。
/// 管理状態には [PublicDemoJourney] を1つだけ持たせ、空のときはセーブに
/// 書かない（以前のセーブは1バイトも変わらない）.
class PublicDemoJourney {
  const PublicDemoJourney({
    this.life = PublicDemoLife.empty,
    this.contacts = PublicDemoContacts.empty,
    this.milestones = PublicDemoMilestones.empty,
    this.salesTeam = PublicDemoSalesTeam.empty,
  });

  static const PublicDemoJourney empty = PublicDemoJourney();

  final PublicDemoLife life;

  /// 客先担当者との関係.
  final PublicDemoContacts contacts;

  /// 節目の演出.
  final PublicDemoMilestones milestones;

  /// 営業チーム（営業の複数採用・能力幅）.
  final PublicDemoSalesTeam salesTeam;

  bool get isEmpty =>
      life.isEmpty &&
      contacts.isEmpty &&
      milestones.isEmpty &&
      salesTeam.isEmpty;

  PublicDemoJourney copyWith({
    PublicDemoLife? life,
    PublicDemoContacts? contacts,
    PublicDemoMilestones? milestones,
    PublicDemoSalesTeam? salesTeam,
  }) => PublicDemoJourney(
    life: life ?? this.life,
    contacts: contacts ?? this.contacts,
    milestones: milestones ?? this.milestones,
    salesTeam: salesTeam ?? this.salesTeam,
  );

  Map<String, dynamic> toJson() => {
    if (!life.isEmpty) 'life': life.toJson(),
    if (!contacts.isEmpty) 'contacts': contacts.toJson(),
    if (!milestones.isEmpty) 'milestones': milestones.toJson(),
    if (!salesTeam.isEmpty) 'salesTeam': salesTeam.toJson(),
  };

  factory PublicDemoJourney.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid journey');
    final life = raw['life'];
    final contacts = raw['contacts'];
    final milestones = raw['milestones'];
    final salesTeam = raw['salesTeam'];
    return PublicDemoJourney(
      life: life == null ? PublicDemoLife.empty : PublicDemoLife.fromJson(life),
      contacts: contacts == null
          ? PublicDemoContacts.empty
          : PublicDemoContacts.fromJson(contacts),
      milestones: milestones == null
          ? PublicDemoMilestones.empty
          : PublicDemoMilestones.fromJson(milestones),
      salesTeam: salesTeam == null
          ? PublicDemoSalesTeam.empty
          : PublicDemoSalesTeam.fromJson(salesTeam),
    );
  }
}
