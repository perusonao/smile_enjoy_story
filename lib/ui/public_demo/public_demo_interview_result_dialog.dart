import 'package:flutter/material.dart';

import 'public_demo_event_dialog.dart';

/// FIRST-FUN-QUARTER-VISUAL-POLISH P1-A: [imageAsset]/[fallbackIcon] let each
/// caller show a scene that actually matches its own [interviewName] —
/// 上位会社面談 and 客先面談 used to hardcode the exact same handshake photo
/// here regardless of which one this dialog was reporting on, so the two
/// events were visually indistinguishable. Every call site now passes
/// `AssetPaths.locationMeetingRoom`/`AssetPaths.locationCafeMeeting` by
/// interview type — see `public_demo_01_placeholder_screen.dart`'s
/// `_interviewSceneAsset`/`_interviewSceneFallbackIcon`.
class PublicDemoInterviewResultDialog extends StatelessWidget {
  const PublicDemoInterviewResultDialog({
    super.key,
    required this.interviewName,
    required this.personName,
    this.score,
    required this.passed,
    required this.points,
    required this.nextAction,
    required this.imageAsset,
    this.fallbackIcon = Icons.groups_2_outlined,
  });

  final String interviewName;
  final String personName;
  // Issue #245 Finding #3/#9 (HIDDEN-PARAMS-1): `null` omits the raw score
  // row entirely — the caller-truthful, qualitative [points]/[nextAction]
  // text is what explains the outcome instead. Still accepted (non-null) for
  // callers (the pre-entry applicant pipeline) that have not yet been
  // migrated off showing it.
  final int? score;
  final bool passed;
  final List<String> points;
  final String nextAction;
  final String imageAsset;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = passed ? scheme.primary : scheme.error;
    // Owner実プレイ指摘: 大きな場面写真はやめ、小さな絵と結果を1画面の一部に.
    return PublicDemoCompactNotice(
      title: '$interviewName 結果',
      imageAsset: imageAsset,
      imageKey: const Key('public-demo-interview-event-image'),
      fallbackIcon: fallbackIcon,
      body: [
        Row(
          children: [
            Expanded(
              child: Text(
                personName,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Icon(passed ? Icons.check_circle : Icons.cancel, color: color),
            const SizedBox(width: 4),
            Text(
              passed ? '通過' : '不合格',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            if (score != null) ...[
              const SizedBox(width: 8),
              Text(
                '$score点',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        for (final point in points)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text('・$point', style: const TextStyle(fontSize: 13)),
          ),
      ],
      nextAction: nextAction,
    );
  }
}
