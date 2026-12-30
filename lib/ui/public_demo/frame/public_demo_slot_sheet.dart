import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_client_slots.dart';
import 'public_demo_face.dart';

/// 取引先枠の内訳（Owner決定 2026-12-29）: 何が枠を使い、今いくつ使っていて、
/// いくつ空いているか. 読み取りだけ.
Future<void> showPublicDemoSlotSheet(
  BuildContext context,
  PublicDemoSlotOverview overview,
) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(maxHeight: height * 0.9),
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          key: const Key('public-demo-slot-sheet'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PublicDemoSlotBreakdown(overview: overview),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('public-demo-slot-sheet-close'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('閉じる'),
            ),
          ],
        ),
      ),
    ),
  );
}

class PublicDemoSlotBreakdown extends StatelessWidget {
  const PublicDemoSlotBreakdown({super.key, required this.overview});

  final PublicDemoSlotOverview overview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          overview.countLine,
          key: const Key('public-demo-slot-count'),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: overview.free == 0 ? PublicDemoFacePalette.danger : null,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '枠を使うのは、${[for (final use in PublicDemoSlotUse.values) use.label].join('・')}の人。'
          '枠の数は取引先ごとで、初取引1人・顔なじみ2人・信頼3人'
          '（大きな案件の会社は+1）'
          '${overview.over > 0 ? '。枠外は、枠の数を超えて入っている人' : ''}',
          style: muted,
        ),
        const SizedBox(height: 8),
        for (final client in overview.clients)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              key: Key('public-demo-slot-client-${client.clientId}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${client.name}（${client.trustLabel}） '
                  '${client.seated}/${client.capacity}人・空き${client.free}'
                  '${client.over > 0 ? '・枠外${client.over}人' : ''}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  client.members.isEmpty
                      ? '使っている人はいない'
                      : client.members
                            .map((m) => '${m.name}（${m.use.label}）')
                            .join('・'),
                  style: muted,
                ),
              ],
            ),
          ),
        if (overview.demand > 0)
          Text(
            '空き枠を待っている人：'
            '${[...overview.waitingNames, for (final n in overview.joiningNames) '$n（入社予定）'].join('・')}',
            key: const Key('public-demo-slot-waiting'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        const SizedBox(height: 4),
        Text(
          overview.outlookLine,
          key: const Key('public-demo-slot-outlook'),
          style: muted,
        ),
      ],
    );
  }
}

/// 採用を決める画面の、枠の見込み. [warns] のときは赤で、待機になる見込みを
/// 出す.
class PublicDemoHireSlotNote extends StatelessWidget {
  const PublicDemoHireSlotNote({
    super.key,
    required this.warns,
    required this.lines,
  });

  final bool warns;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const Key('public-demo-hire-slot-note'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in lines.indexed)
          Text(
            line,
            key: Key('public-demo-hire-slot-line-$i'),
            style: TextStyle(
              fontSize: 12,
              height: 1.25,
              fontWeight: i == 0 && warns ? FontWeight.w800 : null,
              color: warns ? PublicDemoFacePalette.danger : Colors.black54,
            ),
          ),
      ],
    );
  }
}
