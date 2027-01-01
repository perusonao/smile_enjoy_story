import 'package:flutter/material.dart';

import '../theme.dart';

/// Centers [child] to a phone-ish column width on wide (desktop web)
/// viewports; fills the screen as-is on narrow (phone) viewports (§5).
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width <= phoneWidth) return child;
    return ColoredBox(
      color: SesTheme.primaryBlue.withValues(alpha: 0.04),
      child: Center(
        child: SizedBox(
          width: phoneWidth,
          child: Material(
            elevation: 4,
            color: Theme.of(context).scaffoldBackgroundColor,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// デスクトップ余白（2026-12-31 残りの低2件）: 広い画面（タブレット・PC）では、
/// 画面全体（Navigator ごと）を [PhoneFrame] と同じ列に収める。ホームだけを
/// [PhoneFrame] で包むと、あとから開く全画面の画面（面談・査定など）や下から
/// 出るシートが列の外まで広がるため、`MaterialApp.builder` で使う.
///
/// [minWidth] 未満（スマホ）は何も変えない。列の中では `MediaQuery` の幅も
/// 列の幅にするので、内側の [PhoneFrame] はそのまま通る.
class PhoneViewport extends StatelessWidget {
  const PhoneViewport({super.key, required this.child});

  static const double minWidth = 600;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final framed = media.size.width >= minWidth;
    final width = framed ? phoneWidth : media.size.width;
    final theme = Theme.of(context);
    // 画面幅が変わっても Navigator を作り直さないよう、木の形は常に同じ.
    return ColoredBox(
      color: Color.alphaBlend(
        SesTheme.primaryBlue.withValues(alpha: 0.04),
        theme.scaffoldBackgroundColor,
      ),
      child: Center(
        child: SizedBox(
          width: width,
          height: media.size.height,
          child: Material(
            elevation: framed ? 4 : 0,
            color: theme.scaffoldBackgroundColor,
            clipBehavior: framed ? Clip.hardEdge : Clip.none,
            child: MediaQuery(
              data: media.copyWith(size: Size(width, media.size.height)),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
