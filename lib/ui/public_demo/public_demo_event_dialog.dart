import 'package:flutter/material.dart';

/// 出来事の案内（「入社・初参画！」など）.
///
/// Owner実プレイ指摘: 大きな装飾画像が画面の半分を占める案内はやめ、小さな
/// 絵・題名・1〜2行の説明・次にやること・確認ボタンだけにする（文字は省略
/// 記号で切らない）.
class PublicDemoEventDialog extends StatelessWidget {
  const PublicDemoEventDialog({
    super.key,
    required this.title,
    required this.imageAsset,
    required this.message,
    required this.nextAction,
    this.imageKey,
  });

  final String title;
  final String imageAsset;
  final String message;
  final String nextAction;
  final Key? imageKey;

  @override
  Widget build(BuildContext context) => PublicDemoCompactNotice(
    title: title,
    imageAsset: imageAsset,
    imageKey: imageKey,
    fallbackIcon: Icons.campaign_outlined,
    body: [Text(message, style: const TextStyle(fontSize: 14, height: 1.4))],
    nextAction: nextAction,
  );
}

/// 小さな絵と題名を1行に並べた、画面の一部だけを使う案内.
class PublicDemoCompactNotice extends StatelessWidget {
  const PublicDemoCompactNotice({
    super.key,
    required this.title,
    required this.imageAsset,
    required this.body,
    required this.nextAction,
    required this.fallbackIcon,
    this.imageKey,
  });

  final String title;
  final String imageAsset;
  final Key? imageKey;
  final IconData fallbackIcon;
  final List<Widget> body;
  final String nextAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: Image.asset(
                      imageAsset,
                      key: imageKey,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: scheme.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Icon(fallbackIcon, size: 28),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...body,
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: Color(0xFFEF6C00),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      nextAction,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('確認'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
