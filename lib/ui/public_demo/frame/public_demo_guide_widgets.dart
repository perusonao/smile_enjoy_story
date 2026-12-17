import 'package:flutter/material.dart';

import 'public_demo_frame_widgets.dart';
import 'public_demo_guide.dart';

/// 1年目のガイドの吹き出し（ひより1行の場所に、同じ高さで出す）.
///
/// 文字やボタンに重ならないよう、画面の下のひより1行と入れ替える。
/// 「案内 3/8」の小さな表示と、いつでも通常プレイに戻れる「案内を閉じる」.
class PublicDemoGuideBubble extends StatelessWidget {
  const PublicDemoGuideBubble({
    super.key,
    required this.hint,
    required this.onClose,
    String? text,
  }) : text = text ?? '';

  final PublicDemoGuideHint hint;

  /// 出す文（空ならヒントの文）.
  final String text;
  final VoidCallback onClose;

  static const Color accent = Color(0xFFEF6C00);

  @override
  Widget build(BuildContext context) => Material(
    key: const Key('public-demo-guide-bubble'),
    color: PublicDemoFrameColors.hiyori,
    child: Container(
      height: PublicDemoFrameMetrics.hiyoriLineHeight,
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: accent, width: 2)),
      ),
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        children: [
          const PublicDemoHiyoriFace(mood: PublicDemoHiyoriMood.normal),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  key: const Key('public-demo-guide-progress'),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    hint.progressLabel,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(
                        text.isEmpty ? hint.text : text,
                        key: const Key('public-demo-guide-text'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, height: 1.15),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: '案内を閉じる',
            excludeSemantics: true,
            child: InkWell(
              key: const Key('public-demo-guide-close'),
              onTap: onClose,
              child: const SizedBox(
                width: 64,
                height: PublicDemoFrameMetrics.hiyoriLineHeight,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.close, size: 18),
                    Text(
                      '案内を閉じる',
                      maxLines: 1,
                      style: TextStyle(fontSize: 10, height: 1.2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// ガイドが次に押すボタンを光らせる（ボタンの外側だけ。文字には重ねない）.
/// 動かない光にしてある（テストの pumpAndSettle が終わるように）.
class PublicDemoGuideGlow extends StatelessWidget {
  const PublicDemoGuideGlow({
    super.key,
    required this.active,
    required this.child,
    this.radius = 14,
  });

  final bool active;
  final Widget child;
  final double radius;

  static const Color glow = Color(0xFFFFB300);

  @override
  Widget build(BuildContext context) {
    if (!active) return child;
    return Container(
      key: const Key('public-demo-guide-glow'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(color: Color(0xE6FFB300), blurRadius: 12, spreadRadius: 3),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: const Color(0xFFFFD54F), width: 2.5),
      ),
      child: child,
    );
  }
}
