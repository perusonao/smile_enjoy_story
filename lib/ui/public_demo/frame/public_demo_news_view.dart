import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_industry_news.dart';
import 'public_demo_face.dart';

/// 業界ニュース（Owner決定 2026-12-20）: ホームに常駐する1行.
///
/// 「今月のニュース＋影響＋あと何か月」を1行で出す。押すと詳細（続いている
/// ニュースの一覧と、悪いニュースへの対応）が開く。1行だけなので 360×800 の
/// ホームはスクロールしない（オフィスの絵が少し縮む）.
class PublicDemoNewsStrip extends StatelessWidget {
  const PublicDemoNewsStrip({
    super.key,
    required this.aggregate,
    required this.onOpen,
  });

  final PublicDemoAggregate aggregate;
  final VoidCallback onOpen;

  /// 出す場面か（年度が終わったあとは出さない）.
  static bool visible(PublicDemoAggregate aggregate) =>
      !aggregate.state.isCloseBlocked;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final item = aggregate.newsThisMonth;
    final month = aggregate.state.month;
    // 影響が続いているニュースの件数（押すと出る一覧の件数と同じ）.
    final count = aggregate.activeNews.length;
    final bad = item?.kind.isBad ?? false;
    final tone = item == null
        ? scheme.outline
        : bad
        ? PublicDemoFacePalette.danger
        : PublicDemoFacePalette.working;
    final eased = item != null && aggregate.newsResponded(item);
    final text = item == null
        ? PublicDemoIndustryNews.notYetLine
        : '${item.kind.short}：${item.kind.brief}${eased ? '（対応済み）' : ''}';
    return Semantics(
      container: true,
      label: item == null
          ? '業界ニュース。${PublicDemoIndustryNews.notYetLine}'
          : '業界ニュース。${item.kind.title}。${item.kind.effectLine}。'
                '${item.remainingLabel(month)}。ニュースは全$count件',
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: const Key('public-demo-news-strip'),
          borderRadius: BorderRadius.circular(10),
          onTap: item == null ? null : onOpen,
          child: Container(
            constraints: const BoxConstraints(minHeight: 34),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tone.withValues(alpha: 0.6)),
            ),
            child: Row(
              children: [
                Icon(Icons.newspaper, size: 16, color: tone),
                const SizedBox(width: 6),
                if (item != null) ...[
                  _Chip(label: bad ? '悪' : '良', color: tone),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    text,
                    key: const Key('public-demo-news-strip-text'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.15,
                      color: item == null ? scheme.outline : null,
                    ),
                  ),
                ),
                if (item != null) ...[
                  const SizedBox(width: 6),
                  // 期限と件数は縦に積み、ニュース本文の幅を広く取る.
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _leftLabel(item, month),
                        key: const Key('public-demo-news-strip-left'),
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '全$count件',
                        key: const Key('public-demo-news-strip-count'),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.15,
                          color: scheme.outline,
                        ),
                      ),
                    ],
                  ),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 「あと3か月」（今月までなら「今月まで」）.
  static String _leftLabel(PublicDemoNewsItem item, int month) {
    final left = item.monthsLeftIn(month);
    return left <= 1 ? '今月まで' : 'あと$leftか月';
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

/// 詳細: 効いているニュースの一覧（あと何か月）と、悪いニュースへの対応.
/// 対応を選んだら、そのニュースの出た月を返す（閉じただけなら null）.
Future<int?> showPublicDemoNewsSheet(
  BuildContext context,
  PublicDemoAggregate aggregate,
) => showDialog<int>(
  context: context,
  builder: (_) => PublicDemoNewsSheet(aggregate: aggregate),
);

class PublicDemoNewsSheet extends StatelessWidget {
  const PublicDemoNewsSheet({super.key, required this.aggregate});

  final PublicDemoAggregate aggregate;

  @override
  Widget build(BuildContext context) {
    final month = aggregate.state.month;
    final items = aggregate.activeNews;
    return Dialog(
      key: const Key('public-demo-news-sheet'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.newspaper, size: 20),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    '業界ニュース',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  key: const Key('public-demo-news-close'),
                  tooltip: '閉じる',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 4),
            for (final item in items) ...[
              _NewsRow(aggregate: aggregate, item: item, month: month),
              const SizedBox(height: 8),
            ],
            const Text(
              '悪いニュースは、対応すると案件の減りを防ぎ、面談の通りにくさと応募の落ち込みを半分にできます。'
              '単価の動きは市況なので防げません。',
              style: TextStyle(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _NewsRow extends StatelessWidget {
  const _NewsRow({
    required this.aggregate,
    required this.item,
    required this.month,
  });

  final PublicDemoAggregate aggregate;
  final PublicDemoNewsItem item;
  final int month;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bad = item.kind.isBad;
    final tone = bad
        ? PublicDemoFacePalette.danger
        : PublicDemoFacePalette.working;
    final eased = aggregate.newsResponded(item);
    final reason = aggregate.newsResponseBlockReason(item);
    return Container(
      key: Key('public-demo-news-row-${item.startMonth}'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: tone.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Chip(label: bad ? '悪' : '良', color: tone),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.kind.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(item.kind.effectLine, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 2),
          Text(
            item.remainingLabel(month),
            style: TextStyle(fontSize: 12, color: scheme.outline),
          ),
          if (bad && item.kind.canRespond) ...[
            const SizedBox(height: 6),
            if (eased)
              const Text(
                '対応済み：案件の減りを防ぎ、面談・応募への悪影響は半分です',
                style: TextStyle(fontSize: 12),
              )
            else
              SizedBox(
                height: 36,
                child: FilledButton.tonal(
                  key: Key('public-demo-news-respond-${item.startMonth}'),
                  onPressed: reason != null
                      ? null
                      : () => Navigator.of(context).pop(item.startMonth),
                  child: Text(
                    reason ??
                        '対応する（${aggregate.newsResponseCost ~/ 10000}万円・月末に支払い）',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
