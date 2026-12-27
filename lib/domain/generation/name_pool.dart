/// Flavor-only name pools used to give generated applicants a plausible
/// name. Purely cosmetic — see the Phase 0 design doc, section 13: names,
/// gender and nationality never feed into ability generation.
library;

import '../models/gender.dart';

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

/// 下の名前ごとの性別. 名前の一覧（このファイル・名前つき候補者・営業の
/// 応募者・BP人材）に足した名前は、ここのどちらかにも足す（テストで確認）.
const Set<String> femaleGivenNamesAll = {
  // 日本の名前
  '陽菜', '結衣', '美咲', '花子', '真由', '智子', '沙織', '愛', '彩', '恵',
  '亜希', '千尋', '遥', '友香', '由香', '由紀', '茜', '里奈', '真琴', '陽向',
  'ひより', '葵',
  // 外国籍の名前
  'ティ・ラン', 'ティ・ハイ', '芳', '静', 'プリヤ', 'ディーパ', 'マリア',
  'アンジェラ', 'サビタ', 'アニタ', 'ソヨン', 'ハユン', 'ミャッ', 'ヌエ',
  'デヴィ', 'シティ', 'ジュリア',
};

const Set<String> maleGivenNamesAll = {
  // 日本の名前
  '翔太', '大輝', '蓮', '悠斗', '大輔', '直樹', '健太', '拓也', '和也', '亮太',
  '亮', '弘樹', '翼', '悠', '浩二', '修', '颯太', '健', '圭', '大樹', '翔',
  '誠', '隆之', '博', '拓海', '慎', '恒一',
  // 外国籍の名前
  'ヴァン・ミン', 'クアン・フン', 'ドゥック・アン', '偉', '磊', '強', 'ラジ',
  'アニル', 'ロヒット', 'ジョセフ', 'マーク', 'ジェイ', 'スレシュ', 'ビカス',
  'ラメシュ', 'ミンジュン', 'ジフン', 'ドヒョン', 'トゥン', 'ピョー', 'ココ',
  'アグス', 'リザル', 'ブディ', 'ルーカス', 'ガブリエル', 'ペドロ',
};

/// 「姓 名」の名前から性別を決める. 性別の記録がない人（前のセーブの人・
/// 固定の人物）に使う. 一覧にない名前は男性として扱う.
Gender genderOfPersonName(String fullName) {
  final given = fullName.trim().split(RegExp('[ \u3000]+')).last;
  return femaleGivenNamesAll.contains(given) ? Gender.female : Gender.male;
}
