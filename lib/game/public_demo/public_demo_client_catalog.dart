import '../../domain/domain.dart';
import 'public_demo_position.dart';

/// 取引先カタログ（Owner決定 2026-12-20）: 開拓できる具体的な会社（架空）.
///
/// 上位会社（案件を出す）とBP協力会社（人材を出す）を、会社ごとに得意分野・
/// 規模・単価傾向・厳しさ・紹介の傾向で持つ。開拓する会社はプレイヤーが
/// 指定し、信頼度（0〜100の数値）が上がるほど、紹介される案件・人材が
/// よくなる。会社の特徴は固定で、セーブには持たない（信頼度だけが帳簿に残る）.
enum PublicDemoCompanyKind { upper, partner }

/// 会社の規模.
enum PublicDemoCompanyScale {
  small('小規模'),
  medium('中規模'),
  large('大規模');

  const PublicDemoCompanyScale(this.label);
  final String label;
}

class PublicDemoCompanyProfile {
  const PublicDemoCompanyProfile({
    required this.id,
    required this.name,
    required this.kind,
    required this.field,
    required this.scale,
    required this.ratePercent,
    required this.strictness,
    required this.referral,
    this.upperType,
    this.languages,
    this.contactName = '担当者',
    this.role = '',
    this.memo = '',
    this.rateNote,
    this.strictNote,
  });

  /// 上位会社は `client-…`、BP協力会社は [partnerIdPrefix] + 会社名.
  final String id;
  final String name;
  final PublicDemoCompanyKind kind;

  /// 得意分野（その会社が出す案件・人材の分野）.
  final Industry field;
  final PublicDemoCompanyScale scale;

  /// 単価傾向（%）: 出す案件の単価（上位会社）・人材の取り分（BP）にかかる補正.
  final int ratePercent;

  /// 厳しさ: 面談の合格見込み（上位会社）に足す点。マイナスほど厳しい会社.
  final int strictness;

  /// 紹介の傾向（1行）.
  final String referral;

  /// 上位会社の開拓タイプ（既存の3タイプ）.
  final PublicDemoCompanyUpperType? upperType;
  final (ProgrammingLanguage, ProgrammingLanguage)? languages;

  final String contactName;
  final String role;
  final String memo;

  /// 特徴の欄の単価・面談の言葉. 最初の4社は会社の補正（[ratePercent]・
  /// [strictness]）が0でも、開拓タイプの案件そのものが高単価・厳しい
  /// （または低単価・通りやすい）ので、紹介の傾向と同じ言葉を出す.
  final String? rateNote;
  final String? strictNote;

  bool get isPartner => kind == PublicDemoCompanyKind.partner;

  /// 「単価やや高め」「単価やや低め」「標準的な単価」.
  String get rateLabel => ratePercent >= 5
      ? '単価高め'
      : ratePercent > 0
      ? '単価やや高め'
      : ratePercent <= -5
      ? '単価低め'
      : ratePercent < 0
      ? '単価やや低め'
      : '標準的な単価';

  /// 「面談は厳しい」「面談は通りやすい」「面談は標準」.
  String get strictLabel => strictness <= -4
      ? '面談は厳しい'
      : strictness < 0
      ? '面談はやや厳しい'
      : strictness >= 4
      ? '面談は通りやすい'
      : strictness > 0
      ? '面談はやや通りやすい'
      : '面談は標準';

  /// BP協力会社の取り分（単価のうち協力会社へ払う割合）の言葉.
  String get shareLabel => ratePercent > 0
      ? 'BPの取り分は高め'
      : ratePercent < 0
      ? 'BPの取り分は低め'
      : 'BPの取り分は標準';

  /// 開拓候補の1行（得意分野・規模・単価・厳しさ。BPは取り分で、面談の
  /// 厳しさはない）.
  String get traitLine => [
    PublicDemoCompanyCatalog.fieldLabel(field),
    scale.label,
    if (isPartner)
      shareLabel
    else ...[
      rateNote ?? rateLabel,
      strictNote ?? strictLabel,
    ],
  ].join('・');
}

/// 上位会社の開拓タイプ（既存の「通りやすいが低単価／高単価だが厳しい／人数で
/// 大きな案件」）。帳簿のタイプ（[PublicDemoProspectType]）と同じ並び.
enum PublicDemoCompanyUpperType { easy, premium, team }

class PublicDemoCompanyCatalog {
  const PublicDemoCompanyCatalog._();

  static const String partnerIdPrefix = 'partner:';

  static String partnerIdFor(String companyName) =>
      '$partnerIdPrefix$companyName';

  static bool isPartnerId(String id) => id.startsWith(partnerIdPrefix);

  /// 分野の呼び方は、取引先の「得意分野」・案件と同じ（[PublicDemoField]）.
  static String fieldLabel(Industry field) => PublicDemoField.label(field);

  /// 上位会社: 最初の4社（既存。単価・厳しさの補正は0で、従来の経済のまま）と、
  /// 新しく開拓できる4社.
  static const List<PublicDemoCompanyProfile> upper = [
    PublicDemoCompanyProfile(
      id: 'client-axis-soft',
      name: 'Axis Soft',
      kind: PublicDemoCompanyKind.upper,
      field: Industry.manufacturing,
      scale: PublicDemoCompanyScale.medium,
      ratePercent: 0,
      strictness: 0,
      referral: '標準的な案件を安定して出す。信頼が深まると中核メンバーの案件が開く',
      upperType: PublicDemoCompanyUpperType.easy,
    ),
    PublicDemoCompanyProfile(
      id: 'client-future-web',
      name: 'Future Web',
      kind: PublicDemoCompanyKind.upper,
      field: Industry.finance,
      scale: PublicDemoCompanyScale.small,
      ratePercent: 0,
      strictness: 0,
      referral: '高単価の立ち上げ案件が中心。面談は厳しいが、通れば大きい',
      rateNote: '単価高め',
      strictNote: '面談は厳しい',
      upperType: PublicDemoCompanyUpperType.premium,
    ),
    PublicDemoCompanyProfile(
      id: 'client-nova-infra',
      name: 'Nova Infra',
      kind: PublicDemoCompanyKind.upper,
      field: Industry.telecom,
      scale: PublicDemoCompanyScale.large,
      ratePercent: 0,
      strictness: 0,
      referral: '人数をそろえた大きな案件を好む。同時に複数人を出せる',
      upperType: PublicDemoCompanyUpperType.team,
    ),
    PublicDemoCompanyProfile(
      id: 'client-bright-solutions',
      name: 'Bright Solutions',
      kind: PublicDemoCompanyKind.upper,
      field: Industry.ecommerce,
      scale: PublicDemoCompanyScale.small,
      ratePercent: 0,
      strictness: 0,
      referral: '経験が浅くても通りやすい入口の会社。単価は低め',
      rateNote: '単価低め',
      strictNote: '面談は通りやすい',
      upperType: PublicDemoCompanyUpperType.easy,
    ),
    PublicDemoCompanyProfile(
      id: 'client-orbit-retail',
      name: 'Orbit Retail',
      kind: PublicDemoCompanyKind.upper,
      field: Industry.ecommerce,
      scale: PublicDemoCompanyScale.medium,
      ratePercent: -4,
      strictness: 4,
      referral: 'テスト・運用の案件が多く通りやすい。単価は控えめで、新人の実績づくりに向く',
      upperType: PublicDemoCompanyUpperType.easy,
      languages: (ProgrammingLanguage.php, ProgrammingLanguage.javascript),
      contactName: '相馬 美月',
      role: '小売系ECの情シス課長',
      memo: '人手不足で、経験の浅い人でも受け入れてくれる',
    ),
    PublicDemoCompanyProfile(
      id: 'client-crest-bank',
      name: 'Crest Bank Systems',
      kind: PublicDemoCompanyKind.upper,
      field: Industry.finance,
      scale: PublicDemoCompanyScale.large,
      ratePercent: 6,
      strictness: -5,
      referral: '金融の基幹案件。単価は高いが面談は厳しく、経験の長い人でないと通らない',
      upperType: PublicDemoCompanyUpperType.premium,
      languages: (ProgrammingLanguage.java, ProgrammingLanguage.typescript),
      contactName: '三枝 隆之',
      role: '金融系SIerの開発部長',
      memo: '品質と実績を重んじる。信頼を積めばリード案件も任される',
    ),
    PublicDemoCompanyProfile(
      id: 'client-delta-logistics',
      name: 'Delta Logistics',
      kind: PublicDemoCompanyKind.upper,
      field: Industry.logistics,
      scale: PublicDemoCompanyScale.large,
      ratePercent: 2,
      strictness: 1,
      referral: '物流基盤の更改で、人数の大きな案件を出す。まとめて複数人を入れやすい',
      upperType: PublicDemoCompanyUpperType.team,
      languages: (ProgrammingLanguage.java, ProgrammingLanguage.python),
      contactName: '田島 剛',
      role: '物流系SIerのプロジェクト部長',
      memo: '体制図で会社を見る。人数がそろっていれば話が早い',
    ),
    PublicDemoCompanyProfile(
      id: 'client-maple-health',
      name: 'Maple Health',
      kind: PublicDemoCompanyKind.upper,
      field: Industry.healthcare,
      scale: PublicDemoCompanyScale.medium,
      ratePercent: 4,
      strictness: -2,
      referral: '医療系の立ち上げ案件。単価はやや高く、分野の経験があると通りやすい',
      upperType: PublicDemoCompanyUpperType.premium,
      languages: (ProgrammingLanguage.typescript, ProgrammingLanguage.python),
      contactName: '堀内 千春',
      role: '医療系ベンチャーの開発責任者',
      memo: '新サービスを急いでいる。分野の経験がある人を求めている',
    ),
  ];

  /// BP協力会社: 人材の質（経験年数）と取り分（単価のうち協力会社へ払う割合）が
  /// 会社ごとに違い、信頼度が上がるほどよい人材を紹介してくれる.
  static const List<PublicDemoCompanyProfile> partners = [
    PublicDemoCompanyProfile(
      id: 'partner:ネクストリンク',
      name: 'ネクストリンク',
      kind: PublicDemoCompanyKind.partner,
      field: Industry.telecom,
      scale: PublicDemoCompanyScale.large,
      ratePercent: 1,
      strictness: 0,
      referral: '人数が多く、経験3〜5年の中堅を安定して紹介する',
    ),
    PublicDemoCompanyProfile(
      id: 'partner:青葉システム',
      name: '青葉システム',
      kind: PublicDemoCompanyKind.partner,
      field: Industry.manufacturing,
      scale: PublicDemoCompanyScale.medium,
      ratePercent: 0,
      strictness: 0,
      referral: '堅実な業務系エンジニアが中心。BPの取り分は標準（自社の粗利も標準）',
    ),
    PublicDemoCompanyProfile(
      id: 'partner:ミライテック',
      name: 'ミライテック',
      kind: PublicDemoCompanyKind.partner,
      field: Industry.finance,
      scale: PublicDemoCompanyScale.small,
      ratePercent: 4,
      strictness: 0,
      referral: '腕のいい少数精鋭。BPの取り分は高め（自社の粗利は少なめ）だが、信頼が深まると経験の長い人を出してくれる',
    ),
    PublicDemoCompanyProfile(
      id: 'partner:北斗ソリューションズ',
      name: '北斗ソリューションズ',
      kind: PublicDemoCompanyKind.partner,
      field: Industry.logistics,
      scale: PublicDemoCompanyScale.large,
      ratePercent: -3,
      strictness: 0,
      referral: '数をそろえるのが得意でBPの取り分は低め（自社の粗利は多め）。人材の質はばらつく',
    ),
    PublicDemoCompanyProfile(
      id: 'partner:さくらソフト',
      name: 'さくらソフト',
      kind: PublicDemoCompanyKind.partner,
      field: Industry.ecommerce,
      scale: PublicDemoCompanyScale.small,
      ratePercent: -2,
      strictness: 0,
      referral: 'Web・EC系の若手が多い。経験は浅めでBPの取り分は低め（自社の粗利は多め）',
    ),
    PublicDemoCompanyProfile(
      id: 'partner:みなと開発',
      name: 'みなと開発',
      kind: PublicDemoCompanyKind.partner,
      field: Industry.publicSector,
      scale: PublicDemoCompanyScale.medium,
      ratePercent: 2,
      strictness: 0,
      referral: '官公庁・公共系のベテランが多い。経験は長いがBPの取り分はやや高め（自社の粗利はやや少なめ）',
    ),
  ];

  static List<PublicDemoCompanyProfile> get all => [...upper, ...partners];

  static PublicDemoCompanyProfile? byId(String id) =>
      all.where((c) => c.id == id).firstOrNull;

  /// 画面に出す会社名（カタログにない id は、旧プロトタイプの取引先名）.
  static String nameOf(String id) =>
      byId(id)?.name ??
      sampleClients.where((c) => c.id == id).firstOrNull?.name ??
      id;

  static PublicDemoCompanyProfile? partnerByName(String name) =>
      partners.where((c) => c.name == name).firstOrNull;

  /// 上位会社の id の並び（案件 id の十の位）. 追加分は末尾に足し、古いセーブの
  /// 案件 id を変えない.
  static List<String> get upperIds => [for (final c in upper) c.id];
}
