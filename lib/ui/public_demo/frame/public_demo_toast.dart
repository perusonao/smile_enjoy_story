import 'package:flutter/material.dart';

import 'public_demo_frame_widgets.dart' show PublicDemoFrameMetrics;

/// トースト（SnackBar）の表示（2026-12-22 テストプレイ指摘4: トーストが
/// カードや現金の表示に重なった）.
///
/// 置き場所は、下のナビのすぐ上＝ひよりの一言の帯
/// （[PublicDemoFrameMetrics.hiyoriLineHeight]）と、その上の余白だけ（月末
/// ボタンの下端まで）. 上に出すと現金の帯や最初のカードに、高くなるとカードや
/// 月末ボタンに重なる。文字を小さく・2行までに縮めて高さを抑える（ひよりの
/// 一言は、トーストが出ているあいだだけ隠れる）.
abstract final class PublicDemoToast {
  /// トーストの高さの上限（ひよりの帯の高さに収める）.
  static double get maxHeight => PublicDemoFrameMetrics.hiyoriLineHeight - 4;

  /// 画面の左右・下の余白（下のナビの上端から [bottomGap] だけ浮かせる）.
  static const double sideMargin = 8;
  static const double bottomGap = 2;

  static const double _fontSize = 12;
  static const double _lineHeight = 1.2;
  static const double _verticalPadding = 5;

  static SnackBarThemeData get theme => const SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    insetPadding: EdgeInsets.fromLTRB(sideMargin, 0, sideMargin, bottomGap),
    contentTextStyle: TextStyle(
      fontSize: _fontSize,
      height: _lineHeight,
      color: Colors.white,
    ),
  );
}

/// 帯に収まるトースト（2行まで）.
SnackBar publicDemoSnackBar({
  Key? key,
  Duration duration = const Duration(seconds: 4),
  required Widget content,
}) => SnackBar(
  key: key,
  duration: duration,
  padding: const EdgeInsets.symmetric(
    horizontal: 12,
    vertical: PublicDemoToast._verticalPadding,
  ),
  content: ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight:
          PublicDemoToast.maxHeight - PublicDemoToast._verticalPadding * 2,
    ),
    child: DefaultTextStyle.merge(
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      child: content,
    ),
  ),
);
