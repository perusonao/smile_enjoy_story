import 'package:flutter/material.dart';

import 'public_demo_frame_widgets.dart';
import 'public_demo_guide.dart';

/// 光っているボタン（ガイドの吹き出しが指す場所）を覚えておく.
///
/// [PublicDemoGuideGlow] が光っている間だけ自分を登録し、
/// [PublicDemoGuideCallout] がその位置を読んで、近くに吹き出しと矢印を出す.
class PublicDemoGuideAnchors {
  final List<BuildContext> _targets = [];

  void _add(BuildContext context) {
    if (!_targets.contains(context)) _targets.add(context);
  }

  void _remove(BuildContext context) => _targets.remove(context);

  /// 今光っているボタンの描画（なければ null）.
  RenderBox? get target {
    for (final context in _targets) {
      if (!context.mounted) continue;
      final box = context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) return box;
    }
    return null;
  }
}

/// [PublicDemoGuideAnchors] を下のウィジェットに渡す.
class PublicDemoGuideAnchorScope extends InheritedWidget {
  const PublicDemoGuideAnchorScope({
    super.key,
    required this.anchors,
    required super.child,
  });

  final PublicDemoGuideAnchors anchors;

  static PublicDemoGuideAnchors? maybeOf(BuildContext context) => context
      .getInheritedWidgetOfExactType<PublicDemoGuideAnchorScope>()
      ?.anchors;

  @override
  bool updateShouldNotify(PublicDemoGuideAnchorScope oldWidget) =>
      anchors != oldWidget.anchors;
}

/// ガイドが次に押すボタンを光らせる（ボタンの外側だけ。文字には重ねない）.
/// 動かない光にしてある（テストの pumpAndSettle が終わるように）.
/// 光っている間は、吹き出しの矢印がこのボタンを指す.
class PublicDemoGuideGlow extends StatefulWidget {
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
  State<PublicDemoGuideGlow> createState() => _PublicDemoGuideGlowState();
}

class _PublicDemoGuideGlowState extends State<PublicDemoGuideGlow> {
  PublicDemoGuideAnchors? _anchors;

  void _sync() {
    final anchors = PublicDemoGuideAnchorScope.maybeOf(context);
    if (anchors != _anchors) {
      _anchors?._remove(context);
      _anchors = anchors;
    }
    if (widget.active) {
      _anchors?._add(context);
    } else {
      _anchors?._remove(context);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PublicDemoGuideGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _anchors?._remove(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return Container(
      key: const Key('public-demo-guide-glow'),
      // 2026-12-17: 光は外側の1重だけ（縁の線を重ねると二重の縁に見えた）.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        boxShadow: const [
          BoxShadow(color: Color(0xF2FFB300), blurRadius: 10, spreadRadius: 3),
        ],
      ),
      child: widget.child,
    );
  }
}

/// 1年目のガイドの吹き出し（Owner決定 2026-12-18 で作り直し）.
///
/// ひよりの大きな吹き出しを、光っているボタンのすぐ上か下に出し、矢印で
/// そのボタンを指す。文は「斎藤さんの面接をするなら、このボタンを押して
/// ください」のように、今の画面で押すものを書く。吹き出しの外は押せる
/// （ほかのボタンも使える）。「案内を閉じる」でいつでも止められる.
///
/// 指すボタンがないとき（予告だけの案内）は、画面の下に矢印なしで出す.
/// 画面の中央の Stack に Positioned.fill で置く.
/// 判断シート・ダイアログなどのモーダルが上に開いている間は、案内の吹き出しを
/// 隠す（2026-12-20 テストプレイ: ボトムシートが吹き出しを覆い、案内文も指す
/// ボタンも見えなかった）。閉じれば同じ案内がまた出る。上のモーダルの出入りは
/// [ModalRoute] の isCurrent が変わるので、この Widget が自動で作り直される.
class PublicDemoGuideModalGate extends StatelessWidget {
  const PublicDemoGuideModalGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final covered = ModalRoute.of(context)?.isCurrent == false;
    return covered ? const SizedBox.shrink() : child;
  }
}

class PublicDemoGuideCallout extends StatefulWidget {
  const PublicDemoGuideCallout({
    super.key,
    required this.hint,
    required this.text,
    required this.anchors,
    required this.pointing,
    required this.onClose,
  });

  final PublicDemoGuideHint hint;
  final String text;
  final PublicDemoGuideAnchors anchors;

  /// 光っているボタンを矢印で指すか（false なら下に出すだけ）.
  final bool pointing;
  final VoidCallback onClose;

  static const Color accent = Color(0xFFEF6C00);
  static const double arrowHeight = 14;
  static const double arrowWidth = 26;
  static const double margin = 8;

  @override
  State<PublicDemoGuideCallout> createState() => _PublicDemoGuideCalloutState();
}

class _PublicDemoGuideCalloutState extends State<PublicDemoGuideCallout> {
  Rect? _target;

  void _measure() {
    if (!mounted) return;
    Rect? rect;
    final self = context.findRenderObject();
    final target = widget.pointing ? widget.anchors.target : null;
    if (self is RenderBox && self.hasSize && target != null) {
      final offset =
          target.localToGlobal(Offset.zero) - self.localToGlobal(Offset.zero);
      rect = offset & target.size;
      // 中央の枠の外（上の帯・下のナビ）なら指さない.
      if (!(Offset.zero & self.size).overlaps(rect)) rect = null;
    }
    if (rect != _target) setState(() => _target = rect);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = constraints.biggest;
        final target = widget.pointing ? _target : null;
        const m = PublicDemoGuideCallout.margin;
        const arrowH = PublicDemoGuideCallout.arrowHeight;
        const arrowW = PublicDemoGuideCallout.arrowWidth;
        final bubble = _Bubble(
          hint: widget.hint,
          text: widget.text,
          onClose: widget.onClose,
        );
        if (target == null) {
          return Stack(
            children: [Positioned(left: m, right: m, bottom: m, child: bubble)],
          );
        }
        // ボタンが画面の下半分なら上に、上半分なら下に出す.
        final above = target.center.dy > area.height / 2;
        final arrowLeft = (target.center.dx - arrowW / 2).clamp(
          m + 12,
          area.width - m - 12 - arrowW,
        );
        return Stack(
          children: [
            if (above) ...[
              Positioned(
                left: m,
                right: m,
                bottom: (area.height - target.top + arrowH + 2).clamp(
                  0,
                  area.height,
                ),
                child: bubble,
              ),
              Positioned(
                left: arrowLeft,
                top: target.top - arrowH - 3,
                child: const _Arrow(down: true),
              ),
            ] else ...[
              Positioned(
                left: m,
                right: m,
                top: target.bottom + arrowH + 2,
                child: bubble,
              ),
              Positioned(
                left: arrowLeft,
                top: target.bottom + 3,
                child: const _Arrow(down: false),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.down});

  final bool down;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      key: const Key('public-demo-guide-arrow'),
      size: const Size(
        PublicDemoGuideCallout.arrowWidth,
        PublicDemoGuideCallout.arrowHeight,
      ),
      painter: _ArrowPainter(down: down),
    ),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter({required this.down});

  final bool down;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (down) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close();
    } else {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width / 2, 0)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = PublicDemoGuideCallout.accent);
  }

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => oldDelegate.down != down;
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.hint,
    required this.text,
    required this.onClose,
  });

  final PublicDemoGuideHint hint;
  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
    key: const Key('public-demo-guide-bubble'),
    color: PublicDemoFrameColors.hiyori,
    elevation: 2,
    shadowColor: Colors.black26,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: PublicDemoGuideCallout.accent, width: 2.5),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 2, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: PublicDemoHiyoriFace(
              mood: PublicDemoHiyoriMood.normal,
              size: 44,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'ひより',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      key: const Key('public-demo-guide-progress'),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: PublicDemoGuideCallout.accent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        hint.progressLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      key: const Key('public-demo-guide-close'),
                      onPressed: onClose,
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        foregroundColor: Colors.black54,
                      ),
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text(
                        '案内を閉じる',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    text,
                    key: const Key('public-demo-guide-text'),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
