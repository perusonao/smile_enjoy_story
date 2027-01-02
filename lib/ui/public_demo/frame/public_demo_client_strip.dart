import 'dart:async' show unawaited;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_client_catalog.dart';
import '../../../game/public_demo/public_demo_client_slots.dart';
import 'public_demo_client_directory.dart' show PublicDemoTrustBar;
import 'public_demo_face.dart';
import 'public_demo_frame_widgets.dart' show PublicDemoFrameColors;
import 'public_demo_home_view.dart' show PublicDemoClientColors;
import 'public_demo_slot_sheet.dart';

/// 営業タブの取引先（Owner決定 2026-12-20）: 会社ごとのカード（会社名・
/// 得意分野・信頼度バーと数値・紹介の一言）、開拓中の会社の進捗バー（月単位）、
/// 営業の成績は件数（開拓○社・信頼関係・参画○件）、下に大きな開拓ボタン.
class PublicDemoClientStrip extends StatelessWidget {
  const PublicDemoClientStrip({
    super.key,
    required this.aggregate,
    required this.onOpenDirectory,
    required this.onProspect,
  });

  final PublicDemoAggregate aggregate;
  final VoidCallback onOpenDirectory;
  final VoidCallback? onProspect;

  /// 並べる会社の上限（360幅で読める数）.
  static const int maxCompanies = 4;

  /// 開拓があと何か月で終わるか（月単位。営業の力で進みが変わる）.
  static int monthsLeft(PublicDemoAggregate aggregate) =>
      aggregate.clientBook.prospect == null
      ? 0
      : aggregate.prospectClosesToOpen;

  @override
  Widget build(BuildContext context) {
    final book = aggregate.clientBook;
    final scheme = Theme.of(context).colorScheme;
    final ids = book.clientIds;
    final shown = ids.take(maxCompanies).toList();
    final trustedCount = [
      for (final id in ids)
        if (book.pointsOf(id) >= 40) id,
    ].length;
    final orders = aggregate.seatedAssignments.length;
    final prospect = book.prospect;
    final block = aggregate.prospectBlockReason();
    final slots = aggregate.slotOverview;
    final slotById = {for (final c in slots.clients) c.clientId: c};
    // カードに並ばない会社の内訳（合計と足し算が合うように同じ画面に出す）.
    final otherSlots = [
      for (final c in slots.clients)
        if (!shown.contains(c.clientId)) '${c.name} ${c.occupancyLabel}',
    ];
    return Column(
      key: const Key('public-demo-client-strip'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: const Key('public-demo-client-strip-header'),
          onTap: onOpenDirectory,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                const Text(
                  '取引先',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '開拓${ids.length}社・信頼関係$trustedCount社・参画$orders件',
                    key: const Key('public-demo-client-strip-counts'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                InkWell(
                  key: const Key('public-demo-client-strip-slots'),
                  onTap: () => unawaited(
                    showPublicDemoSlotSheet(context, aggregate.slotOverview),
                  ),
                  child: Text(
                    '枠${slots.seated}/${slots.capacity}'
                    '（空き${slots.free}）${slots.overNote}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      decoration: TextDecoration.underline,
                      color: slots.free == 0
                          ? PublicDemoFrameColors.danger
                          : scheme.primary,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, size: 16, color: scheme.primary),
              ],
            ),
          ),
        ),
        Row(
          children: [
            for (final (i, id) in shown.indexed) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: _CompanyTile(
                  key: Key('public-demo-client-tile-$id'),
                  clientId: id,
                  points: book.pointsOf(id),
                  prospecting: prospect?.clientId == id,
                  slot: slotById[id],
                  onTap: onOpenDirectory,
                ),
              ),
            ],
          ],
        ),
        if (otherSlots.isNotEmpty)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'ほかの枠 ${otherSlots.join('／')}',
              key: const Key('public-demo-client-strip-other-slots'),
              maxLines: 1,
              style: const TextStyle(fontSize: 10.5),
            ),
          ),
        if (prospect != null) ...[
          const SizedBox(height: 4),
          Row(
            key: const Key('public-demo-prospect-progress'),
            children: [
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '開拓中 ${PublicDemoCompanyCatalog.nameOf(prospect.clientId)}',
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 6,
                    value:
                        (prospect.progress / PublicDemoClientBook.prospectGoal)
                            .clamp(0.0, 1.0),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              // 進み（n/4）と提案できる月. 営業担当がいると進みが増えて早く開通する.
              Text(
                '${prospect.progress}/${PublicDemoClientBook.prospectGoal}'
                '・${aggregate.prospectProposableLabel}',
                key: const Key('public-demo-prospect-months'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: aggregate.prospectStallNote == null
                      ? null
                      : PublicDemoFrameColors.danger,
                  fontWeight: aggregate.prospectStallNote == null
                      ? null
                      : FontWeight.w800,
                ),
              ),
            ],
          ),
          Text(
            aggregate.prospectStallNote ?? aggregate.prospectConditionLine,
            key: const Key('public-demo-prospect-condition'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: aggregate.prospectStallNote == null
                  ? scheme.onSurfaceVariant
                  : PublicDemoFrameColors.danger,
            ),
          ),
        ],
        const SizedBox(height: 3),
        FilledButton.icon(
          key: const Key('public-demo-prospect-button'),
          onPressed: onProspect,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(40)),
          icon: const Icon(Icons.add_business, size: 18),
          label: Text(
            block == null ? '新しい会社を開拓する' : '新しい会社を開拓する（$block）',
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _CompanyTile extends StatelessWidget {
  const _CompanyTile({
    super.key,
    required this.clientId,
    required this.points,
    required this.prospecting,
    required this.slot,
    required this.onTap,
  });

  final String clientId;
  final int points;
  final bool prospecting;

  /// この会社の枠（倒産で枠が出ない会社は null）.
  final PublicDemoClientSlot? slot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final company = PublicDemoCompanyCatalog.byId(clientId);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(5, 4, 5, 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: PublicDemoClientColors.of(clientId).withValues(alpha: 0.6),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // 社名と分野は切らさず、幅いっぱいを使って縮める（2026-12-29）.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                PublicDemoCompanyCatalog.nameOf(clientId),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      company == null
                          ? ''
                          : '${PublicDemoCompanyCatalog.fieldLabel(company.field)}'
                                '・${company.scale.label}',
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
                if (slot case final slot?)
                  Text(
                    // 満員は色だけでなく字でも分かるようにする.
                    '枠${slot.seated}/${slot.capacity}'
                    '${slot.over > 0 ? '+${slot.over}' : ''}'
                    '${slot.free == 0 ? '満' : ''}',
                    key: Key('public-demo-client-tile-slot-$clientId'),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: slot.free == 0
                          ? PublicDemoFrameColors.danger
                          : scheme.primary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                PublicDemoFace(
                  personId: clientId,
                  size: 18,
                  ringColor: PublicDemoClientColors.of(clientId),
                ),
                const SizedBox(width: 3),
                Expanded(child: PublicDemoTrustBar(points: points, height: 6)),
                const SizedBox(width: 3),
                Text(
                  '$points',
                  key: Key('public-demo-client-tile-points-$clientId'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
