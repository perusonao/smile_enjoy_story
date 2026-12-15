import 'package:flutter/material.dart';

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
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text('$interviewName 結果'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.asset(
                  imageAsset,
                  key: const Key('public-demo-interview-event-image'),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: scheme.surfaceContainerHighest,
                    alignment: Alignment.center,
                    child: Icon(fallbackIcon, size: 48),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(personName, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  passed ? Icons.check_circle : Icons.cancel,
                  color: passed ? scheme.primary : scheme.error,
                ),
                const SizedBox(width: 8),
                Text(
                  passed ? '通過' : '不合格',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: passed ? scheme.primary : scheme.error,
                  ),
                ),
                if (score != null) ...[
                  const Spacer(),
                  Text(
                    '$score点',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            const Text('評価ポイント', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            for (final point in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('・$point'),
              ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '次の行動',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(nextAction),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('確認'),
        ),
      ],
    );
  }
}
