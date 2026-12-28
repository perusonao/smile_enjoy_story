import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_month_label.dart';
import 'public_demo_decision_agenda.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_widgets.dart';

/// 「任意・繰越」の一覧で選んだもの.
sealed class PublicDemoCarryAnswer {
  const PublicDemoCarryAnswer();
}

/// 1件を開いて決める.
class PublicDemoCarryOpen extends PublicDemoCarryAnswer {
  const PublicDemoCarryOpen(this.decision);
  final PublicDemoPendingDecision decision;
}

/// 同じ種類をまとめて今月見送る（来月また表示する）.
class PublicDemoCarryDismiss extends PublicDemoCarryAnswer {
  const PublicDemoCarryDismiss(this.decisions);
  final List<PublicDemoPendingDecision> decisions;
}

/// 「任意・繰越」の一覧. 種類ごとに並べ、前の月から残っているものを先に出す.
/// 見送りにしたものも消さずに残し、ここから決め直せる.
Future<PublicDemoCarryAnswer?> showPublicDemoCarryListSheet(
  BuildContext context, {
  required List<PublicDemoPendingDecision> carry,
  required List<PublicDemoPendingDecision> dismissed,
  required int? Function(String id) carriedSince,
}) {
  final byKind = <PublicDemoDecisionKind, List<PublicDemoPendingDecision>>{};
  for (final d in [...carry, ...dismissed]) {
    byKind.putIfAbsent(d.kind, () => []).add(d);
  }
  final dismissedIds = {for (final d in dismissed) d.id};
  // 繰越が古い種類から.
  int oldest(List<PublicDemoPendingDecision> l) => l
      .map((d) => carriedSince(d.id) ?? 1 << 30)
      .reduce((a, b) => a < b ? a : b);
  final groups = byKind.entries.toList()
    ..sort((a, b) => oldest(a.value).compareTo(oldest(b.value)));

  String note(PublicDemoPendingDecision d) => [
    if (carriedSince(d.id) case final since?)
      '${publicDemoMonthLabel(since)}から繰越',
    if (publicDemoExpiresThisMonth(d)) '今月限り',
    if (dismissedIds.contains(d.id)) '今月は見送り中',
  ].join('・');

  return showModalBottomSheet<PublicDemoCarryAnswer>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(
      maxWidth: PublicDemoSheetMetrics.maxWidth,
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: ListView(
          key: const Key('public-demo-carry-list'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          children: [
            Text(
              '任意・繰越 ${carry.length + dismissed.length}件',
              key: const Key('public-demo-carry-title'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 2, bottom: 8),
              child: Text(
                '決めなくても月は進みます。「今月限り」のほかは、来月もここに残ります。',
                style: TextStyle(fontSize: 11.5, color: Colors.black54),
              ),
            ),
            for (final group in groups) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${group.key.shortLabel}（${group.value.length}件）',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (group.value
                          .where((d) => !dismissedIds.contains(d.id))
                          .length >=
                      2)
                    TextButton(
                      key: Key('public-demo-carry-dismiss-${group.key.name}'),
                      onPressed: () => Navigator.of(sheetContext).pop(
                        PublicDemoCarryDismiss([
                          for (final d in group.value)
                            if (!dismissedIds.contains(d.id)) d,
                        ]),
                      ),
                      child: const Text(
                        'まとめて今月は見送る',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
              for (final d in group.value)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: Theme.of(
                      sheetContext,
                    ).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      key: Key('public-demo-decision-row-${d.id}'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(
                        sheetContext,
                      ).pop(PublicDemoCarryOpen(d)),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    d.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (note(d).isNotEmpty)
                                    Text(
                                      note(d),
                                      key: Key(
                                        'public-demo-carry-note-${d.id}',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              publicDemoCostChipText(d.costLabel),
                              style: const TextStyle(fontSize: 12),
                            ),
                            const Icon(Icons.chevron_right, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}
