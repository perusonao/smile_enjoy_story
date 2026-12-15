/// 再設計 第3段階「見た目と物語」: 客先担当4名（文面のみ）.
///
/// 見直し案 §4 の4社の担当者を、公開デモの4客先（`sample_clients.dart`）に
/// 1人ずつ割り当てる。顔は顔枠（頭文字）だけで、名前・経歴・メモ・口調を
/// 文章で持つ。数値（通過率・単価）は変えない。年齢・性別・学歴で何かを
/// 補正することはない。
class PublicDemoClientPersona {
  const PublicDemoClientPersona({
    required this.clientId,
    required this.contactName,
    required this.role,
    required this.tierLabel,
    required this.background,
    required this.memo,
    required this.voice,
  });

  /// `sample_clients.dart` の客先 id.
  final String clientId;

  /// 担当者の名前（顔枠には頭文字を出す）.
  final String contactName;

  /// 「中堅SIer のPM」など.
  final String role;

  /// 商流バッジ（3次 / 2次 / 1次 / 直・1次）.
  final String tierLabel;

  /// 経歴1行.
  final String background;

  /// ゲームでの意味（営業メモ）1行.
  final String memo;

  /// 口調の見本（案件カードや面談の一言に使う）.
  final String voice;

  String get initial => contactName.isEmpty ? '?' : contactName.substring(0, 1);

  static const window = PublicDemoClientPersona(
    clientId: 'client-bright-solutions',
    contactName: '杉浦 大地',
    role: '多重下請けの窓口会社 営業部長',
    tierLabel: '3次',
    background: '20年近く人を集めて現場に送ってきた。電話は早いが話は大きい',
    memo: '通りやすいが単価は安い。最初の受け皿で、無茶ぶりも多い',
    voice: '「いやぁ助かります！ 明日から入れます？ 細かい話はあとで詰めましょう」',
  );

  static const sierPm = PublicDemoClientPersona(
    clientId: 'client-axis-soft',
    contactName: '藤原 沙織',
    role: '中堅SIer のPM',
    tierLabel: '2次',
    background: '金融の業務システムを10年。面談では手を動かした話しか聞かない',
    memo: '標準の稼ぎ頭。スキルシートの盛りが一番ばれやすい',
    voice: '「経歴は分かりました。で、ご自身で書いたところはどこですか」',
  );

  static const majorSierManager = PublicDemoClientPersona(
    clientId: 'client-nova-infra',
    contactName: '大槻 正人',
    role: '大手SIer のインフラ部長',
    tierLabel: '1次',
    background: '数十人規模の基盤更改を率いてきた。人数と体制図で会社を見る',
    memo: '実績重視で、人数をそろえた会社を好む。10月のチーム案件の発注者',
    voice: '「御社、何名ご用意できますか。リーダーはどなたが」',
  );

  static const startupCto = PublicDemoClientPersona(
    clientId: 'client-future-web',
    contactName: '新井 遼',
    role: 'Web系スタートアップのCTO',
    tierLabel: '直・1次',
    background: '自分でもコードを書くCTO。技術面談は2回、ホワイトボードで設計を聞く',
    memo: '高単価だが面談は厳しい。伸びる若手を好み、鈴木 葵の出世先になりうる',
    voice: '「肩書きより、最近いちばん面白かったバグの話を聞かせてください」',
  );

  static const all = [window, sierPm, majorSierManager, startupCto];

  static PublicDemoClientPersona? forClientId(String clientId) =>
      all.where((persona) => persona.clientId == clientId).firstOrNull;
}
