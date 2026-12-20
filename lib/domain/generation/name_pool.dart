/// Flavor-only name pools used to give generated applicants a plausible
/// name. Purely cosmetic — see the Phase 0 design doc, section 13: names and
/// nationality never feed into ability generation.
library;

const List<String> surnamePool = [
  '佐藤',
  '鈴木',
  '高橋',
  '田中',
  '伊藤',
  '渡辺',
  '山本',
  '中村',
  '小林',
  '加藤',
  '吉田',
  '山田',
  '佐々木',
  '山口',
  '松本',
  '井上',
  '木村',
  '林',
  '斎藤',
  '清水',
];

const List<String> givenNamePool = [
  '翔太',
  '大輝',
  '陽菜',
  '結衣',
  '蓮',
  '悠斗',
  '美咲',
  '大輔',
  '直樹',
  '健太',
  '花子',
  '拓也',
  '真由',
  '和也',
  '智子',
  '亮太',
  '沙織',
  '亮',
  '愛',
  '弘樹',
];

/// 外国籍の応募者の名前（外国籍の仕組み 2026-12-20）. 見た目だけで、
/// 能力には関わらない.
class ForeignNamePool {
  const ForeignNamePool(this.surnames, this.givenNames);
  final List<String> surnames;
  final List<String> givenNames;
}

const Map<String, ForeignNamePool> foreignNamePools = {
  'ベトナム': ForeignNamePool(
    ['グエン', 'チャン', 'レ', 'ファム', 'ホアン'],
    ['ヴァン・ミン', 'ティ・ラン', 'クアン・フン', 'ティ・ハイ', 'ドゥック・アン'],
  ),
  '中国': ForeignNamePool(['王', '李', '張', '劉', '陳'], ['偉', '芳', '磊', '静', '強']),
  'インド': ForeignNamePool(
    ['シャルマ', 'パテル', 'シン', 'グプタ', 'クマール'],
    ['ラジ', 'アニル', 'プリヤ', 'ロヒット', 'ディーパ'],
  ),
  'フィリピン': ForeignNamePool(
    ['サントス', 'レイエス', 'クルス', 'ガルシア', 'ラミレス'],
    ['ジョセフ', 'マリア', 'マーク', 'アンジェラ', 'ジェイ'],
  ),
  'ネパール': ForeignNamePool(
    ['シュレスタ', 'タマン', 'グルン', 'ライ', 'ポウデル'],
    ['スレシュ', 'サビタ', 'ビカス', 'ラメシュ', 'アニタ'],
  ),
  '韓国': ForeignNamePool(
    ['キム', 'イ', 'パク', 'チェ', 'チョン'],
    ['ミンジュン', 'ソヨン', 'ジフン', 'ハユン', 'ドヒョン'],
  ),
  'ミャンマー': ForeignNamePool(
    ['アウン', 'ミン', 'ゾー', 'テイン', 'ウー'],
    ['ミャッ', 'トゥン', 'ヌエ', 'ピョー', 'ココ'],
  ),
  'インドネシア': ForeignNamePool(
    ['ウィジャヤ', 'プトラ', 'サントソ', 'クスマ', 'ハルトノ'],
    ['アグス', 'デヴィ', 'リザル', 'シティ', 'ブディ'],
  ),
  'ブラジル': ForeignNamePool(
    ['シルバ', 'サントス', 'オリベイラ', 'ソウザ', 'ペレイラ'],
    ['ルーカス', 'ガブリエル', 'ジュリア', 'ペドロ', 'マリア'],
  ),
};
