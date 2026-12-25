import 'package:flutter/material.dart';

import '../../theme.dart' show SesTheme;
import 'public_demo_frame_widgets.dart' show PublicDemoFrameMetrics;

/// トースト（SnackBar）の表示（2026-12-22 テストプレイ指摘4、2026-12-25
/// テストプレイ夜の回: トーストがガイドバー・ニュースに重なった）.
///
/// 置き場所は下のナビのすぐ上。出ている間は [PublicDemoToastSlot] がひよりの
/// ガイドバーの下に同じ高さの場所を空けるので、ガイドバーもカードも隠れない
/// （2つ目以降は ScaffoldMessenger が順番に出す）.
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
      // 指定しないと同梱の日本語フォントが使われず、漢字が □ になる
      // （SnackBar は contentTextStyle で文字の設定を置き換える）.
      fontFamily: SesTheme.fontFamily,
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
  content: _ToastPresence(
    child: ConstrainedBox(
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
  ),
);

/// いま画面にあるトーストの数を配る.
class PublicDemoToastScope extends InheritedWidget {
  const PublicDemoToastScope({
    super.key,
    required this.visible,
    required super.child,
  });

  final ValueNotifier<int> visible;

  @override
  bool updateShouldNotify(PublicDemoToastScope oldWidget) =>
      visible != oldWidget.visible;
}

/// トーストが出ている間だけ、その分の場所を空ける.
class PublicDemoToastSlot extends StatelessWidget {
  const PublicDemoToastSlot({super.key, required this.visible});

  final ValueNotifier<int> visible;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: visible,
    builder: (context, count, _) => SizedBox(
      key: const Key('public-demo-toast-slot'),
      height: count > 0 ? PublicDemoFrameMetrics.hiyoriLineHeight : 0,
    ),
  );
}

/// トーストの中身が画面にある間を数える.
class _ToastPresence extends StatefulWidget {
  const _ToastPresence({required this.child});

  final Widget child;

  @override
  State<_ToastPresence> createState() => _ToastPresenceState();
}

class _ToastPresenceState extends State<_ToastPresence> {
  ValueNotifier<int>? _visible;

  /// 組み立て中は数を変えられないので、フレームの後で足し引きする.
  static void _later(VoidCallback change) {
    WidgetsBinding.instance.addPostFrameCallback((_) => change());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = context
        .dependOnInheritedWidgetOfExactType<PublicDemoToastScope>()
        ?.visible;
    if (visible == _visible) return;
    final old = _visible;
    _visible = visible;
    _later(() {
      old?.value--;
      visible?.value++;
    });
  }

  @override
  void dispose() {
    final visible = _visible;
    if (visible != null) _later(() => visible.value--);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
