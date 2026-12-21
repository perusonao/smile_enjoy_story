import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_employee_traits.dart';
import 'public_demo_person_profile.dart';

/// 能力ランク表示（Owner決定 2026-12-18、パワプロ・ファイプロ風の第1弾）.
///
/// 社員のパラメータ11種と本音を、ランク（A・B・C）とバー、効果の色で
/// 一目で見せる。ランクと特徴名は「その人の売り」を一言にしたもの.
/// **表示専用**: 分かっていること（[PublicDemoTraitKnowledge]）だけを読み、
/// 分かっていない値・数字の「力」は出さない。ゲームの状態も、セーブも変えない.

/// 効果の色: 良い（緑）・ふつう（青）・悪い（赤）・まだ分からない（灰）.
enum PublicDemoEffectTone {
  good(Color(0xFF2E7D32), Color(0xFFE8F5E9), '良い'),
  neutral(Color(0xFF1E88E5), Color(0xFFE3F2FD), 'ふつう'),
  bad(Color(0xFFD32F2F), Color(0xFFFFEBEE), '悪い'),
  unknown(Color(0xFF9E9E9E), Color(0xFFF2F2F2), '不明');

  const PublicDemoEffectTone(this.color, this.background, this.label);

  final Color color;
  final Color background;
  final String label;

  IconData get icon => switch (this) {
    good => Icons.arrow_upward,
    neutral => Icons.remove,
    bad => Icons.arrow_downward,
    unknown => Icons.help_outline,
  };

  static PublicDemoEffectTone ofBand(PublicDemoTraitBand band) =>
      switch (band) {
        PublicDemoTraitBand.high => good,
        PublicDemoTraitBand.medium => neutral,
        PublicDemoTraitBand.low => bad,
      };
}

/// 帯 → ランク（高=A・中=B・低=C）と、バーの目盛り（3段）.
abstract final class PublicDemoRankScale {
  static String letter(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => 'A',
    PublicDemoTraitBand.medium => 'B',
    PublicDemoTraitBand.low => 'C',
  };

  static int bars(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => 3,
    PublicDemoTraitBand.medium => 2,
    PublicDemoTraitBand.low => 1,
  };

  static const int barCount = 3;
}

/// パラメータの帯が、ゲームの中で何に効くか（実際に効くものだけを書く）.
class PublicDemoTraitEffect {
  const PublicDemoTraitEffect(this.text, this.tone);

  final String text;
  final PublicDemoEffectTone tone;

  /// ヘッダーに出す短い言い方（1行に収まる）.
  static String shortOf(
    PublicDemoTrait trait,
    PublicDemoTraitBand band,
  ) => switch ((trait, band)) {
    (
      PublicDemoTrait.techDev ||
          PublicDemoTrait.techInfra ||
          PublicDemoTrait.techOps,
      PublicDemoTraitBand.high,
    ) =>
      '客先面談で経験を厚く見られる',
    (
      PublicDemoTrait.techDev ||
          PublicDemoTrait.techInfra ||
          PublicDemoTrait.techOps,
      PublicDemoTraitBand.medium,
    ) =>
      '経験年数どおりに見られる',
    (
      PublicDemoTrait.techDev ||
          PublicDemoTrait.techInfra ||
          PublicDemoTrait.techOps,
      PublicDemoTraitBand.low,
    ) =>
      '客先面談で経験が薄く見られる',
    (PublicDemoTrait.sociability, PublicDemoTraitBand.high) => '客先面談の印象がいい',
    (PublicDemoTrait.sociability, PublicDemoTraitBand.medium) => '面談はふつうの印象',
    (PublicDemoTrait.sociability, PublicDemoTraitBand.low) => '面談で硬くなる',
    (PublicDemoTrait.proposal, PublicDemoTraitBand.high) => 'チーム案件に強い',
    (PublicDemoTrait.proposal, PublicDemoTraitBand.medium) => 'チーム案件はふつう',
    (PublicDemoTrait.proposal, PublicDemoTraitBand.low) => 'チーム案件に弱い',
    (PublicDemoTrait.negotiation, PublicDemoTraitBand.high) => '営業で単価交渉が通る',
    (PublicDemoTrait.negotiation, PublicDemoTraitBand.medium) => '営業ではふつうの効き',
    (PublicDemoTrait.negotiation, PublicDemoTraitBand.low) => '営業でも交渉は通りにくい',
    (PublicDemoTrait.patience, PublicDemoTraitBand.low) => '強制の帰社日で不満が増す',
    (PublicDemoTrait.patience, _) => '強制の帰社日でも不満なし',
    (PublicDemoTrait.ambition, _) => '本人の意欲（数字には影響なし）',
    (PublicDemoTrait.health, PublicDemoTraitBand.high) => '体調不良の休みは出ない',
    (PublicDemoTrait.health, PublicDemoTraitBand.medium) => '休みの心配は小さい',
    (PublicDemoTrait.health, PublicDemoTraitBand.low) => '体調を崩しやすい',
    (PublicDemoTrait.attendance, PublicDemoTraitBand.high) => '遅刻・欠勤の心配なし',
    (PublicDemoTrait.attendance, PublicDemoTraitBand.medium) => 'たまに遅刻・欠勤が出る',
    (PublicDemoTrait.attendance, PublicDemoTraitBand.low) => '遅刻・欠勤が出やすい',
    (PublicDemoTrait.conduct, PublicDemoTraitBand.high) => 'トラブルは起きにくい',
    (PublicDemoTrait.conduct, PublicDemoTraitBand.medium) => '素行の心配は小さい',
    (PublicDemoTrait.conduct, PublicDemoTraitBand.low) => 'トラブルの火種になりやすい',
  };

  static PublicDemoTraitEffect of(
    PublicDemoTrait trait,
    PublicDemoTraitBand band,
  ) {
    final tone = PublicDemoEffectTone.ofBand(band);
    final text = switch ((trait, band)) {
      // 客先面談で見られる経験が ±3か月（[PublicDemoInterviewFactors.techShiftMonths]）.
      (
        PublicDemoTrait.techDev ||
            PublicDemoTrait.techInfra ||
            PublicDemoTrait.techOps,
        PublicDemoTraitBand.high,
      ) =>
        'その分野の客先面談で、経験が3か月長く見てもらえる',
      (
        PublicDemoTrait.techDev ||
            PublicDemoTrait.techInfra ||
            PublicDemoTrait.techOps,
        PublicDemoTraitBand.medium,
      ) =>
        '客先面談では、経験年数どおりに見られる',
      (
        PublicDemoTrait.techDev ||
            PublicDemoTrait.techInfra ||
            PublicDemoTrait.techOps,
        PublicDemoTraitBand.low,
      ) =>
        'その分野の客先面談で、経験が3か月短く見られる',
      (PublicDemoTrait.sociability, PublicDemoTraitBand.high) =>
        '客先面談の印象がよく、経験の不足を一部埋める',
      (PublicDemoTrait.sociability, PublicDemoTraitBand.medium) =>
        '客先面談では、ふつうの印象',
      (PublicDemoTrait.sociability, PublicDemoTraitBand.low) =>
        '客先面談で硬くなる（社長の同席で補える）',
      (PublicDemoTrait.proposal, PublicDemoTraitBand.high) =>
        'リード・チーム案件の受注見込みが上がる',
      (PublicDemoTrait.proposal, PublicDemoTraitBand.medium) =>
        'リード・チーム案件への影響はなし',
      (PublicDemoTrait.proposal, PublicDemoTraitBand.low) =>
        'リード・チーム案件の受注見込みが下がる',
      (PublicDemoTrait.negotiation, PublicDemoTraitBand.high) =>
        '営業に回すと、客先面談と単価交渉が通りやすい',
      (PublicDemoTrait.negotiation, PublicDemoTraitBand.medium) =>
        '営業に回すと、ふつうの効き',
      (PublicDemoTrait.negotiation, PublicDemoTraitBand.low) =>
        '営業に回しても、単価交渉は通りにくい',
      (PublicDemoTrait.patience, PublicDemoTraitBand.low) =>
        '強制の帰社日で、不満がさらに大きくなる',
      (PublicDemoTrait.patience, _) => '強制の帰社日でも、余分な不満は出ない',
      (PublicDemoTrait.ambition, _) => '本人の意欲。いまは数字への効果なし',
      (PublicDemoTrait.health, PublicDemoTraitBand.high) => '体調不良の休みはまず出ない',
      (PublicDemoTrait.health, PublicDemoTraitBand.medium) => '体調不良の休みの心配は小さい',
      (PublicDemoTrait.health, PublicDemoTraitBand.low) => '体調を崩して休むことがある',
      (PublicDemoTrait.attendance, PublicDemoTraitBand.high) => '遅刻・欠勤の心配はない',
      (PublicDemoTrait.attendance, PublicDemoTraitBand.medium) =>
        'たまに遅刻・欠勤が起きる',
      (PublicDemoTrait.attendance, PublicDemoTraitBand.low) =>
        '遅刻・欠勤が起きやすく、客先面談にも響く',
      (PublicDemoTrait.conduct, PublicDemoTraitBand.high) => '素行のトラブルは起きにくい',
      (PublicDemoTrait.conduct, PublicDemoTraitBand.medium) => '素行の心配は小さい',
      (PublicDemoTrait.conduct, PublicDemoTraitBand.low) => 'トラブルの火種になりやすい',
    };
    // 意欲は効果がまだ無いので、帯によらず「ふつう」の色にする.
    if (trait == PublicDemoTrait.ambition) {
      return PublicDemoTraitEffect(text, PublicDemoEffectTone.neutral);
    }
    // 忍耐力は低いときだけ効く（中と高は同じ効き）.
    if (trait == PublicDemoTrait.patience && band != PublicDemoTraitBand.low) {
      return PublicDemoTraitEffect(text, PublicDemoEffectTone.neutral);
    }
    return PublicDemoTraitEffect(text, tone);
  }
}

/// タイル1枚（パラメータ1つ、または本音）.
class PublicDemoAbilityTile {
  const PublicDemoAbilityTile({
    required this.key,
    required this.label,
    required this.mark,
    required this.tone,
    required this.bars,
    required this.phrase,
    required this.effect,
    required this.how,
    this.shortEffect = '',
    this.band,
    this.faint = false,
  });

  /// 画面のキーに使う名前（trait.name か 'feelings'）.
  final String key;
  final String label;

  /// 「A」「B」「C」「？」「○」「△」（うっすらは「A？」）.
  final String mark;
  final PublicDemoEffectTone tone;

  /// バーの目盛り（0〜3）.
  final int bars;

  /// 本人の一言（分かったときだけ。分からなければ空）.
  final String phrase;

  /// ゲームでの効き（分かったときだけ。分からなければ空）.
  final String effect;

  /// 分かる条件、またはうっすらがはっきりする条件.
  final String how;

  /// ヘッダー用の短い効き.
  final String shortEffect;
  final PublicDemoTraitBand? band;
  final bool faint;

  bool get known => band != null;

  /// はっきり分かった（うっすらでも、未判明でもない）.
  bool get clear => band != null && !faint;
}

/// 画面の上に常に出す、ランクと特徴名（その人の売りを一言で）.
class PublicDemoAbilitySummary {
  const PublicDemoAbilitySummary({
    required this.rank,
    required this.tone,
    required this.clearCount,
    required this.featureName,
    required this.selling,
    required this.sellingTone,
    this.weakness,
  });

  /// 総合ランク（S・A・B・C・D。判定に足りなければ「？」）.
  final String rank;
  final PublicDemoEffectTone tone;

  /// はっきり分かったパラメータの数（11種のうち）.
  final int clearCount;
  final String featureName;
  final String selling;
  final PublicDemoEffectTone sellingTone;

  /// 弱点のラベル（はっきり分かった低いパラメータがあれば「▼インフラ」）。
  /// 詳しい効きはタイルの詳細に出す.
  final String? weakness;

  bool get judged => rank != '？';

  static const int paramCount = 11;

  /// 総合ランクを出すのに最低限必要な、はっきり分かった数.
  static const int minimumClear = 4;
}

/// 能力ランクの表示データ.
class PublicDemoAbilityProfile {
  const PublicDemoAbilityProfile({required this.tiles, required this.summary});

  /// タイルの並び（技術力→人柄→問題が起きたときに分かるもの→本音）.
  final List<PublicDemoAbilityTile> tiles;
  final PublicDemoAbilitySummary summary;

  /// 特徴名の候補（強みになる順）.
  static const List<(PublicDemoTrait, String)> _features = [
    (PublicDemoTrait.techDev, '開発の即戦力'),
    (PublicDemoTrait.techInfra, 'インフラの職人'),
    (PublicDemoTrait.techOps, '保守運用の安定感'),
    (PublicDemoTrait.proposal, '提案の名手'),
    (PublicDemoTrait.negotiation, '値段交渉の達人'),
    (PublicDemoTrait.sociability, '人たらし'),
    (PublicDemoTrait.patience, '粘りの鉄人'),
    (PublicDemoTrait.ambition, '伸びしろの塊'),
    (PublicDemoTrait.attendance, '皆勤の優等生'),
    (PublicDemoTrait.health, '頑丈な体力派'),
    (PublicDemoTrait.conduct, '礼儀正しい模範社員'),
  ];

  static PublicDemoAbilityProfile ofEmployee(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final traits = aggregate.traitsOf(engineerId);
    final known = aggregate.traitKnowledgeOf(engineerId);
    final tiles = <PublicDemoAbilityTile>[
      for (final trait in PublicDemoTrait.displayOrder)
        _tileOf(trait, traits, known.clarityOf(trait)),
      _feelingsTile(traits, known.knowsFeelings),
    ];
    return PublicDemoAbilityProfile(tiles: tiles, summary: _summaryOf(tiles));
  }

  static PublicDemoAbilityTile _tileOf(
    PublicDemoTrait trait,
    PublicDemoEmployeeTraits traits,
    PublicDemoTraitClarity? clarity,
  ) {
    if (clarity == null) {
      return PublicDemoAbilityTile(
        key: trait.name,
        label: trait.label,
        mark: '？',
        tone: PublicDemoEffectTone.unknown,
        bars: 0,
        phrase: '',
        effect: '',
        how: PublicDemoParamConditions.of(trait),
      );
    }
    final band = traits.bandOf(trait);
    final faint = clarity == PublicDemoTraitClarity.faint;
    final effect = PublicDemoTraitEffect.of(trait, band);
    return PublicDemoAbilityTile(
      key: trait.name,
      label: trait.label,
      mark: '${PublicDemoRankScale.letter(band)}${faint ? '？' : ''}',
      tone: effect.tone,
      bars: PublicDemoRankScale.bars(band),
      phrase: PublicDemoTraitWords.phrase(trait, band),
      effect: effect.text,
      shortEffect: PublicDemoTraitEffect.shortOf(trait, band),
      how: faint ? PublicDemoParamConditions.sharpen(trait) : '分かった（確定）',
      band: band,
      faint: faint,
    );
  }

  static PublicDemoAbilityTile _feelingsTile(
    PublicDemoEmployeeTraits traits,
    bool knows,
  ) {
    if (!knows) {
      return const PublicDemoAbilityTile(
        key: 'feelings',
        label: '本音',
        mark: '？',
        tone: PublicDemoEffectTone.unknown,
        bars: 0,
        phrase: '',
        effect: '',
        how: PublicDemoParamConditions.oneOnOne,
      );
    }
    final dislikes = traits.dislikesEngineering;
    return PublicDemoAbilityTile(
      key: 'feelings',
      label: '本音',
      mark: dislikes ? '△' : '○',
      tone: dislikes ? PublicDemoEffectTone.bad : PublicDemoEffectTone.good,
      bars: dislikes ? 1 : 3,
      phrase: PublicDemoTraitWords.feelings(dislikes),
      effect: dislikes ? '営業への配置転換を望んでいる（転換すると満足度が上がる）' : 'エンジニアを続けたい',
      shortEffect: dislikes ? '営業への転換を望んでいる' : 'エンジニアを続けたい',
      how: '分かった（確定）',
      band: dislikes ? PublicDemoTraitBand.low : PublicDemoTraitBand.high,
    );
  }

  static PublicDemoAbilitySummary _summaryOf(
    List<PublicDemoAbilityTile> tiles,
  ) {
    final byTrait = {for (final tile in tiles) tile.key: tile};
    final clear = [
      for (final trait in PublicDemoTrait.displayOrder)
        if (byTrait[trait.name]!.clear) trait,
    ];
    // ランク: はっきり分かったものの平均（A=3・B=2・C=1）.
    var rank = '？';
    var tone = PublicDemoEffectTone.unknown;
    if (clear.length >= PublicDemoAbilitySummary.minimumClear) {
      final total = clear.fold<int>(
        0,
        (sum, trait) => sum + byTrait[trait.name]!.bars,
      );
      final average = total / clear.length;
      rank = average >= 2.75
          ? 'S'
          : average >= 2.35
          ? 'A'
          : average >= 1.9
          ? 'B'
          : average >= 1.5
          ? 'C'
          : 'D';
      tone = average >= 2.35
          ? PublicDemoEffectTone.good
          : average >= 1.5
          ? PublicDemoEffectTone.neutral
          : PublicDemoEffectTone.bad;
    }
    PublicDemoTrait? strongest;
    String featureName = '';
    for (final (trait, name) in _features) {
      final tile = byTrait[trait.name]!;
      if (tile.clear && tile.band == PublicDemoTraitBand.high) {
        strongest = trait;
        featureName = name;
        break;
      }
    }
    final lowest = clear
        .where((t) => byTrait[t.name]!.band == PublicDemoTraitBand.low)
        .firstOrNull;
    final weakness = lowest == null ? null : '▼${byTrait[lowest.name]!.label}';
    if (strongest != null) {
      return PublicDemoAbilitySummary(
        rank: rank,
        tone: tone,
        clearCount: clear.length,
        featureName: featureName,
        selling: byTrait[strongest.name]!.shortEffect,
        sellingTone: PublicDemoEffectTone.good,
        weakness: weakness,
      );
    }
    if (clear.isEmpty) {
      return PublicDemoAbilitySummary(
        rank: rank,
        tone: tone,
        clearCount: 0,
        featureName: 'まだ見えない人',
        selling: '面接・同席・1on1・参画で、少しずつ分かってくる',
        sellingTone: PublicDemoEffectTone.unknown,
      );
    }
    return PublicDemoAbilitySummary(
      rank: rank,
      tone: tone,
      clearCount: clear.length,
      featureName: lowest == null ? '堅実な安定株' : '磨けば光る原石',
      selling: lowest == null
          ? '見えている範囲では、強みも弱みも目立たない'
          : '見えている範囲では、突き抜けた強みはまだない',
      sellingTone: lowest == null
          ? PublicDemoEffectTone.neutral
          : PublicDemoEffectTone.unknown,
      weakness: weakness,
    );
  }
}
