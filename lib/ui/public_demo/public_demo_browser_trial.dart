import 'package:flutter/material.dart';

import '../../app/browser_trial.dart';
import '../../app/external_link.dart';

/// 「ブラウザ体験版」のバッジ（白地の小さな札. 青い上部バーと開始画面用）.
class PublicDemoBrowserTrialBadge extends StatelessWidget {
  const PublicDemoBrowserTrialBadge({super.key, this.fontSize = 9});

  static const String label = 'ブラウザ体験版';

  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: fontSize * 0.5, vertical: 1),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      maxLines: 1,
      style: TextStyle(
        fontSize: fontSize,
        height: 1.2,
        fontWeight: FontWeight.w800,
        color: const Color(0xFF3F5A8C),
      ),
    ),
  );
}

/// アプリ版への導線の本体（案内の1行とボタン）. 配信ページが未設定の間は、
/// ボタンを押せない「準備中」にする.
class PublicDemoAppVersionLink extends StatelessWidget {
  const PublicDemoAppVersionLink({super.key});

  @override
  Widget build(BuildContext context) {
    final uri = BrowserTrial.appStoreUri;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          uri == null ? 'アプリ版の配信ページは準備中です。' : 'アプリ版は配信ページから入手できます。',
          key: const Key('public-demo-app-version-message'),
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('public-demo-app-version-button'),
          onPressed: uri == null ? null : () => openExternalLink(uri),
          icon: const Icon(Icons.phone_iphone),
          label: Text(uri == null ? 'アプリ版（準備中）' : 'アプリ版を入手'),
        ),
      ],
    );
  }
}

Future<void> showPublicDemoAppVersionDialog(BuildContext context) =>
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('public-demo-app-version-dialog'),
        title: const Text('アプリ版'),
        content: const PublicDemoAppVersionLink(),
        actions: [
          TextButton(
            key: const Key('public-demo-app-version-close'),
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
