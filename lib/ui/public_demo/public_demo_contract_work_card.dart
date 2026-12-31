import '../../game/public_demo/public_demo_contract_period.dart';
import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_client_catalog.dart';
import '../../game/public_demo/public_demo_contract_work.dart';
import 'frame/public_demo_frame_display.dart';

/// 受託案件の入口（Owner決定 2026-12-21）: 営業タブに置くカード。
/// 解放されているか、届いているオファー、進めている案件の進捗（予定との差）・
/// 担当・納期、これまでの納品・失敗を出し、判断シートを開く.
class PublicDemoContractWorkCard extends StatelessWidget {
  const PublicDemoContractWorkCard({
    super.key,
    required this.aggregate,
    required this.onOpen,
    this.cardKey = 'public-demo-contract-work-card',
  });

  final PublicDemoAggregate aggregate;

  /// 今ある判断（オファー・遅れ）のシートを開く.
  final VoidCallback onOpen;
  final String cardKey;

  static bool visible(PublicDemoAggregate aggregate) =>
      aggregate.contractWorkEntryVisible;

  String _nameOf(String id) =>
      aggregate.workflow.engineers
          .where((e) => e.id == id)
          .firstOrNull
          ?.name ??
      id;

  @override
  Widget build(BuildContext context) {
    final work = aggregate.contractWork;
    final active = work.active;
    final offer = aggregate.contractOffer;
    final due = aggregate.contractDelayDue;
    final scheme = Theme.of(context).colorScheme;
    final unlocked = aggregate.contractWorkUnlocked;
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
                Icons.assignment_turned_in_outlined,
                size: 20,
                color: active != null ? const Color(0xFF1565C0) : Colors.black54,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '受託案件',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (active != null) ..._activeLines(active, due != null, scheme)
          else if (offer != null)
            Text(
              '依頼が届いています：${offer.title}'
              '（${PublicDemoCompanyCatalog.nameOf(offer.clientId)}・'
              '${publicDemoManYen(offer.fee)}・${offer.headcount}名・'
              '${PublicDemoContractPeriod.range(offer.startMonth, offer.deadlineMonth)}）',
              key: Key('$cardKey-offer'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            )
          else
            Text(
              unlocked
                  ? '今月は依頼がありません（取引先から時々届きます）'
                  : '解放の条件：社員${PublicDemoContractRules.unlockEngineerCount}名以上、'
                        'または信頼度「信頼」の取引先ができると依頼が届きます'
                        '（今社員${aggregate.employeeCount}名）',
              key: Key('$cardKey-status'),
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          if (work.acceptedCount > 0 && active == null || work.history.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'これまで：納品${work.deliveredCount}件・失敗${work.failedCount}件',
                key: Key('$cardKey-record'),
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          if (offer != null || due != null) ...[
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                key: Key('$cardKey-open'),
                onPressed: onOpen,
                child: Text(due != null ? '遅れへの対応を決める' : '条件を見る'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _activeLines(
    PublicDemoContractWorkProject project,
    bool late,
    ColorScheme scheme,
  ) {
    final behind = project.progressPercent < project.scheduledPercent;
    return [
      Text(
        '${project.title}（${PublicDemoCompanyCatalog.nameOf(project.clientId)}）',
        key: Key('$cardKey-title'),
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: LinearProgressIndicator(
          key: Key('$cardKey-progress'),
          value: project.progressPercent / 100,
          minHeight: 8,
          color: late ? const Color(0xFFEF6C00) : const Color(0xFF2E7D32),
          backgroundColor: Colors.black12,
        ),
      ),
      const SizedBox(height: 4),
      Text(
        '進捗${project.progressPercent}％（予定${project.scheduledPercent}％）'
        '${behind ? '・遅れ気味' : ''}・期間${PublicDemoContractPeriod.range(project.startMonth, project.deadlineMonth)}',
        style: TextStyle(
          fontSize: 12,
          color: behind ? scheme.error : Colors.black87,
        ),
      ),
      Text(
        '担当：${project.memberIds.map(_nameOf).join('・')}'
        '／納品で${publicDemoManYen(project.fee)}・失敗で違約金'
        '${publicDemoManYen(project.penalty)}',
        style: const TextStyle(fontSize: 11, color: Colors.black54),
      ),
    ];
  }
}
