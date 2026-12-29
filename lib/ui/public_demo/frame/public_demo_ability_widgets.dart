import 'package:flutter/material.dart';

import 'public_demo_ability_rank.dart';

/// 能力ランク表示の部品（Owner決定 2026-12-18）: 常時表示のランクと特徴名、
/// タイルの一覧、タイルを押したときの詳細シート. 表示専用.

/// ランクと特徴名の帯（社員詳細シートの一番上に常に出す）.
///
/// 2行だけ: 1行目は特徴名（と弱点のラベル）、2行目は売りの一言. 詳しい効きは
/// タイルの詳細に出す（360×800 でシートがスクロールしないため、高さは固定）.
class PublicDemoAbilityHeader extends StatelessWidget {
  const PublicDemoAbilityHeader({super.key, required this.summary});

  final PublicDemoAbilitySummary summary;

  /// 帯の高さ.
  static const double height = 56;

  @override
  Widget build(BuildContext context) {
    final tone = summary.tone;
    final weakness = summary.weakness;
    return Container(
      key: const Key('public-demo-ability-header'),
      height: height,
      padding: const EdgeInsets.fromLTRB(5, 2, 8, 2),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tone.color, width: 2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _RankBadge(
            key: const Key('public-demo-ability-rank'),
            mark: summary.rank,
            tone: tone,
            size: 44,
            caption: summary.judged
                ? '${summary.clearCount}/${PublicDemoAbilitySummary.paramCount}'
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        summary.featureName,
                        key: const Key('public-demo-ability-feature'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (weakness != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        weakness,
                        key: const Key('public-demo-ability-weakness'),
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFD32F2F),
                        ),
                      ),
                    ],
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    summary.selling,
                    key: const Key('public-demo-ability-selling'),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: summary.sellingTone.color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// ランクの角丸の札（色は効果の色。[caption] は札の中の下に小さく出す）.
class _RankBadge extends StatelessWidget {
  const _RankBadge({
    super.key,
    required this.mark,
    required this.tone,
    required this.size,
    this.caption,
  });

  final String mark;
  final PublicDemoEffectTone tone;
  final double size;
  final String? caption;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: tone.color,
      borderRadius: BorderRadius.circular(10),
    ),
    // 字の高さが端末の字体で変わっても札からはみ出さないよう、縮めて収める.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            mark,
            style: TextStyle(
              fontSize: caption == null ? size * 0.6 : size * 0.5,
              height: 1,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          if (caption != null)
            Text(
              caption!,
              style: const TextStyle(
                fontSize: 10,
                height: 1.1,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
        ],
      ),
    ),
  );
}

/// 3段のバー（[filled] 目盛りを [color] で塗る）.
class PublicDemoRankBar extends StatelessWidget {
  const PublicDemoRankBar({
    super.key,
    required this.filled,
    required this.color,
    this.height = 6,
    this.faint = false,
  });

  final int filled;
  final Color color;
  final double height;
  final bool faint;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < PublicDemoRankScale.barCount; i++) ...[
        if (i > 0) const SizedBox(width: 2),
        Expanded(
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: i < filled
                  ? color.withValues(alpha: faint ? 0.45 : 1)
                  : Colors.black12,
              borderRadius: BorderRadius.circular(height / 2),
            ),
          ),
        ),
      ],
    ],
  );
}

/// タイルの一覧（4列×3行。押すと詳細）.
class PublicDemoAbilityGrid extends StatelessWidget {
  const PublicDemoAbilityGrid({super.key, required this.tiles});

  final List<PublicDemoAbilityTile> tiles;

  static const int columns = 4;
  static const double tileHeight = 62;
  static const double gap = 6;

  @override
  Widget build(BuildContext context) {
    final rows = (tiles.length / columns).ceil();
    return Column(
      key: const Key('public-demo-profile-params'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < rows; row++) ...[
          if (row > 0) const SizedBox(height: gap),
          Row(
            children: [
              for (var column = 0; column < columns; column++) ...[
                if (column > 0) const SizedBox(width: gap),
                Expanded(
                  child: row * columns + column < tiles.length
                      ? _Tile(tile: tiles[row * columns + column])
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.tile});

  final PublicDemoAbilityTile tile;

  @override
  Widget build(BuildContext context) {
    final tone = tile.tone;
    return Semantics(
      button: true,
      label: '${tile.label} ${tile.mark} ${tile.known ? tile.effect : '未判明'}',
      excludeSemantics: true,
      child: Material(
        color: tone.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: tone.color.withValues(alpha: tile.faint ? 0.5 : 1),
            width: 2,
          ),
        ),
        child: InkWell(
          key: Key('public-demo-ability-tile-${tile.key}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => showPublicDemoAbilityDetail(context, tile),
          child: SizedBox(
            height: PublicDemoAbilityGrid.tileHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(5, 4, 5, 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tile.label,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tile.mark,
                      key: Key('public-demo-ability-mark-${tile.key}'),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 24,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                        color: tile.known
                            ? tone.color.withValues(alpha: tile.faint ? 0.6 : 1)
                            : Colors.black38,
                      ),
                    ),
                  ),
                  PublicDemoRankBar(
                    filled: tile.bars,
                    color: tone.color,
                    faint: tile.faint,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// タイルの詳細シートを開く（大きな「閉じる」ボタン付き）.
Future<void> showPublicDemoAbilityDetail(
  BuildContext context,
  PublicDemoAbilityTile tile,
) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  showDragHandle: false,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
  ),
  builder: (_) => PublicDemoAbilityDetailSheet(tile: tile),
);

/// タイルの詳細: ランク・バー・本人の一言・ゲームでの効き（色分け）・
/// 分かる条件.
class PublicDemoAbilityDetailSheet extends StatelessWidget {
  const PublicDemoAbilityDetailSheet({super.key, required this.tile});

  final PublicDemoAbilityTile tile;

  @override
  Widget build(BuildContext context) {
    final tone = tile.tone;
    return Padding(
      key: Key('public-demo-ability-detail-${tile.key}'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _RankBadge(mark: tile.mark, tone: tone, size: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tile.label,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    PublicDemoRankBar(
                      filled: tile.bars,
                      color: tone.color,
                      height: 10,
                      faint: tile.faint,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!tile.known)
            _Message(
              key: const Key('public-demo-ability-detail-how'),
              tone: PublicDemoEffectTone.unknown,
              title: 'まだ分からない',
              text: tile.how,
            )
          else ...[
            if (tile.phrase.isNotEmpty)
              _Message(
                key: const Key('public-demo-ability-detail-phrase'),
                tone: PublicDemoEffectTone.neutral,
                title: '本人のようす',
                text: tile.phrase,
              ),
            const SizedBox(height: 8),
            _Message(
              key: const Key('public-demo-ability-detail-effect'),
              tone: tone,
              title: '効果（${tone.label}）',
              text: tile.effect,
            ),
            const SizedBox(height: 8),
            _Message(
              key: const Key('public-demo-ability-detail-how'),
              tone: tile.faint
                  ? PublicDemoEffectTone.unknown
                  : PublicDemoEffectTone.neutral,
              title: tile.faint ? 'まだうっすら' : '確かさ',
              text: tile.faint ? 'いまは見立て。${tile.how}' : 'はっきり分かっている',
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('public-demo-ability-detail-close'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                '閉じる',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 色分けしたメッセージ（左に効果の色の帯・アイコン）.
class _Message extends StatelessWidget {
  const _Message({
    super.key,
    required this.tone,
    required this.title,
    required this.text,
  });

  final PublicDemoEffectTone tone;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(10),
      border: Border(left: BorderSide(color: tone.color, width: 6)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(tone.icon, size: 22, color: tone.color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: tone.color,
                ),
              ),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
