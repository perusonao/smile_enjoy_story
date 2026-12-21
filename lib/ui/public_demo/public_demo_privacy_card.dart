import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_month_label.dart';
import '../../game/public_demo/public_demo_privacy_cert.dart';
import 'frame/public_demo_frame_display.dart';
import 'frame/public_demo_privacy_decisions.dart';

/// Pマーク／ISMSの取得の入口（Owner決定 2026-12-20）: 営業タブとメニューに置く
/// 同じカード。今の取得状況と、次に申請できる認証の費用・期間・効果を出し、
/// 申請の判断シートを開く.
class PublicDemoPrivacyCard extends StatelessWidget {
  const PublicDemoPrivacyCard({
    super.key,
    required this.aggregate,
    required this.onOpen,
    this.cardKey = 'public-demo-privacy-card',
  });

  final PublicDemoAggregate aggregate;
  final VoidCallback onOpen;
  final String cardKey;

  /// 申請の入口を出せるか（4月と年度の終わりは出さない）.
  static bool visible(PublicDemoAggregate aggregate) =>
      aggregate.privacyEntryVisible;

  @override
  Widget build(BuildContext context) {
    final month = aggregate.state.month;
    final cert = aggregate.privacyCert;
    final status = PublicDemoPrivacy.statusLabelIn(aggregate.management, month);
    final held = aggregate.certHeld;
    final reviewing = aggregate.certReviewing;
    final next = PublicDemoPrivacyDecisions.nextKindOf(aggregate);
    // 次に申請できるもの（審査中・ISMS申請済みなら出さない）.
    final canApply = reviewing == null && cert.appliedMonthOf(next) == null;
    final blockers = canApply ? aggregate.certApplyBlockers(next) : <String>[];
    final next2 = PublicDemoPrivacy.nextMaintenanceMonthAfter(
      aggregate.management,
      month,
    );
    final scheme = Theme.of(context).colorScheme;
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
                Icons.verified_user,
                size: 20,
                color: held != null ? const Color(0xFF2E7D32) : Colors.black54,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'セキュリティ認証（Pマーク・ISMS）',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            status,
            key: Key('$cardKey-status'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          if (held != null && next2 != null)
            Text(
              '次の維持費：${publicDemoMonthLabel(next2)}に'
              '${publicDemoManYen(held.annualCost)}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          if (canApply) ...[
            const SizedBox(height: 4),
            Text(
              '${next.label}：${PublicDemoPrivacyDecisions.summaryOf(next)}',
              key: Key('$cardKey-summary'),
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              next.effectLabel,
              style: const TextStyle(fontSize: 11, color: Colors.black54),
            ),
            if (blockers.isNotEmpty)
              Text(
                blockers.first,
                key: Key('$cardKey-blocker'),
                style: TextStyle(fontSize: 11, color: scheme.error),
              ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                key: Key('$cardKey-open'),
                onPressed: onOpen,
                child: Text('${next.label}の費用と効果を見る'),
              ),
            ),
          ] else if (reviewing != null)
            const Text(
              '審査中は毎月、行動が1回減ります',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
        ],
      ),
    );
  }
}
