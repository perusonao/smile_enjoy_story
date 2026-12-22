import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_in_house.dart';
import '../../game/public_demo/public_demo_month_label.dart';
import 'frame/public_demo_frame_display.dart';

/// 自社開発の入口（Owner決定 2026-12-21）: 営業タブとメニューに置く同じカード。
/// 開く条件・開発中の進み具合・前回の結果を出し、自社開発の画面を開く.
class PublicDemoInHouseCard extends StatelessWidget {
  const PublicDemoInHouseCard({
    super.key,
    required this.aggregate,
    required this.onOpen,
    this.cardKey = 'public-demo-in-house-card',
  });

  final PublicDemoAggregate aggregate;
  final VoidCallback onOpen;
  final String cardKey;

  static bool visible(PublicDemoAggregate aggregate) =>
      aggregate.inHouseEntryVisible;

  @override
  Widget build(BuildContext context) {
    final lock = aggregate.inHouseLockReason;
    final current = aggregate.inHouseCurrent;
    final latest = aggregate.inHouseLatest;
    final scheme = Theme.of(context).colorScheme;
    String status;
    if (lock != null) {
      // 開く前から条件と今の到達度を見せる（2026-12-22）.
      status =
          '$lock（今${aggregate.state.year}年目・${aggregate.state.engineerCount}名）';
    } else if (current != null) {
      final done = aggregate.state.month - current.startMonth;
      final feels = current
          .feelsThrough(aggregate.state.month - 1)
          .map((f) => f.mark)
          .join(' ');
      status =
          '『${current.theme.label}』開発中 $done/${PublicDemoInHouse.devMonths}か月'
          '（${publicDemoMonthLabel(current.lastDevMonth)}の締めでリリース）'
          '${feels.isEmpty ? '' : '　手応え $feels'}';
    } else if (latest != null) {
      final outcome = latest.outcome;
      status = latest.isWithdrawn
          ? '前回: 『${latest.theme.label}』は撤退'
          : '前回: 『${latest.theme.label}』${outcome!.label}'
                '${latest.monthlyRevenue > 0 ? '（毎月${publicDemoManYen(latest.monthlyRevenue)}）' : ''}';
    } else {
      status = '待機の人を開発に回して、一発当てる。当たれば毎月の収益と企業価値、外れれば開発費と稼ぎが消える';
    }
    return Container(
      key: Key(cardKey),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.rocket_launch_outlined,
                size: 20,
                color: current != null
                    ? const Color(0xFF1565C0)
                    : Colors.black54,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '自社開発（ハイリスク・ハイリターン）',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            status,
            key: Key('$cardKey-status'),
            style: TextStyle(
              fontSize: 12,
              color: lock != null ? Colors.black54 : null,
            ),
          ),
          if (lock == null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                key: Key('$cardKey-open'),
                onPressed: onOpen,
                child: Text(current != null ? '進み具合を見る' : '自社開発を始める'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
