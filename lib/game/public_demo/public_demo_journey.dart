import 'public_demo_client_contacts.dart';
import 'public_demo_hiyori.dart';
import 'public_demo_life_events.dart';
import 'public_demo_milestones.dart';
import 'public_demo_organization.dart';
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
    this.hiyori = PublicDemoHiyori.empty,
    this.organization = PublicDemoOrganization.empty,
  });

  static const PublicDemoJourney empty = PublicDemoJourney();

  final PublicDemoLife life;

  /// 客先担当者との関係.
  final PublicDemoContacts contacts;

  /// 節目の演出.
  final PublicDemoMilestones milestones;

  /// 営業チーム（営業の複数採用・能力幅）.
  final PublicDemoSalesTeam salesTeam;

  /// 佐倉ひよりの成長（進路・段階）.
  final PublicDemoHiyori hiyori;

  /// 組織編成（グループ・リーダー・手当）.
  final PublicDemoOrganization organization;

  bool get isEmpty =>
      life.isEmpty &&
      contacts.isEmpty &&
      milestones.isEmpty &&
      salesTeam.isEmpty &&
      hiyori.isEmpty &&
      organization.isEmpty;

  PublicDemoJourney copyWith({
    PublicDemoLife? life,
    PublicDemoContacts? contacts,
    PublicDemoMilestones? milestones,
    PublicDemoSalesTeam? salesTeam,
    PublicDemoHiyori? hiyori,
    PublicDemoOrganization? organization,
  }) => PublicDemoJourney(
    life: life ?? this.life,
    contacts: contacts ?? this.contacts,
    milestones: milestones ?? this.milestones,
    salesTeam: salesTeam ?? this.salesTeam,
    hiyori: hiyori ?? this.hiyori,
    organization: organization ?? this.organization,
  );

  Map<String, dynamic> toJson() => {
    if (!life.isEmpty) 'life': life.toJson(),
    if (!contacts.isEmpty) 'contacts': contacts.toJson(),
    if (!milestones.isEmpty) 'milestones': milestones.toJson(),
    if (!salesTeam.isEmpty) 'salesTeam': salesTeam.toJson(),
    if (!hiyori.isEmpty) 'hiyori': hiyori.toJson(),
    if (!organization.isEmpty) 'organization': organization.toJson(),
  };

  factory PublicDemoJourney.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid journey');
    final life = raw['life'];
    final contacts = raw['contacts'];
    final milestones = raw['milestones'];
    final salesTeam = raw['salesTeam'];
    final hiyori = raw['hiyori'];
    final organization = raw['organization'];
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
      hiyori: hiyori == null
          ? PublicDemoHiyori.empty
          : PublicDemoHiyori.fromJson(hiyori),
      organization: organization == null
          ? PublicDemoOrganization.empty
          : PublicDemoOrganization.fromJson(organization),
    );
  }
}
