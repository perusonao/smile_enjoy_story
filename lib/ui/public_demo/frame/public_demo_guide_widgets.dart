import 'package:flutter/foundation.dart';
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

  // 吹き出しで隠してはいけない場所（今月のミッションのカードなど）.
  final List<BuildContext> _keepClear = [];

  /// 吹き出しが覆ってはいけない場所の描画（いま画面にあるものだけ）.
  List<RenderBox> get keepClear => _boxesOf(_keepClear);

  // 吹き出しが上にかぶせてはいけない小さな札（オフィスの段階・帰社日の札、
  // 業界ニュース）. [_keepClear] と違い、指す場所とまとめて避けるのではなく、
  // 吹き出しを低い形にしてその下に収める.
  final List<BuildContext> _avoid = [];

  /// 吹き出しが上にかぶせてはいけない札の描画（いま画面にあるものだけ）.
  List<RenderBox> get avoid => _boxesOf(_avoid);

  static List<RenderBox> _boxesOf(List<BuildContext> contexts) => [
    for (final context in contexts)
      if (context.mounted)
        if (context.findRenderObject() case final RenderBox box
            when box.attached && box.hasSize)
          box,
  ];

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

/// ガイドの吹き出しが覆ってはいけない場所（今月のミッションのカード）.
/// 2026-12-20 公開版通し検証: 吹き出しがミッションの題名と進み具合を覆い、
/// 案内の対象とミッションが同時に見えなかった。吹き出しはここを避けて出る.
class PublicDemoGuideKeepClear extends StatefulWidget {
  const PublicDemoGuideKeepClear({super.key, required this.child})
    : avoidOnly = false;

  /// 小さな札用（[PublicDemoGuideAnchors.avoid]）. 吹き出しは低い形になって
  /// 札の下に収まる.
  const PublicDemoGuideKeepClear.chip({super.key, required this.child})
    : avoidOnly = true;

  final Widget child;
  final bool avoidOnly;

  @override
  State<PublicDemoGuideKeepClear> createState() =>
      _PublicDemoGuideKeepClearState();
}

class _PublicDemoGuideKeepClearState extends State<PublicDemoGuideKeepClear> {
  PublicDemoGuideAnchors? _anchors;

  List<BuildContext>? _listOf(PublicDemoGuideAnchors? anchors) =>
      widget.avoidOnly ? anchors?._avoid : anchors?._keepClear;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final anchors = PublicDemoGuideAnchorScope.maybeOf(context);
    if (anchors != _anchors) {
      _listOf(_anchors)?.remove(context);
      _anchors = anchors;
      final list = _listOf(anchors);
      if (list != null && !list.contains(context)) list.add(context);
    }
  }

  @override
  void dispose() {
    _listOf(_anchors)?.remove(context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
    this.standalone = false,
  });

  final PublicDemoGuideHint hint;
  final String text;
  final PublicDemoGuideAnchors anchors;

  /// ガイドがオフのまま出す告知（解放の告知）か. 案内の番号は出さず、
  /// 閉じるとその告知だけを閉じる（ガイドの設定は変えない）.
  final bool standalone;

  /// 光っているボタンを矢印で指すか（false なら下に出すだけ）.
  final bool pointing;
  final VoidCallback onClose;

  static const Color accent = Color(0xFFEF6C00);
  static const double arrowHeight = 14;
  static const double arrowWidth = 26;
  static const double margin = 8;

  /// 吹き出しの高さの見積もり（上下どちらに出すかの判断用）.
  static const double bubbleHeight = 104;

  /// 低い形の吹き出しと、指す場所のあいだ（矢印は指す場所の縁に少し重なる）.
  static const double compactGap = 8;

  @override
  State<PublicDemoGuideCallout> createState() => _PublicDemoGuideCalloutState();
}

class _PublicDemoGuideCalloutState extends State<PublicDemoGuideCallout> {
  Rect? _target;

  /// 覆ってはいけない場所（ミッションのカード）. 指す場所を含むなら、それごと
  /// 避ける（吹き出しはカードの外に出す）.
  Rect? _clear;

  /// 指す場所を含む「覆ってはいけない場所」（ミッションのカードなど）.
  Rect? _holder;

  /// 上にかぶせてはいけない札（[PublicDemoGuideAnchors.avoid]）の位置.
  List<Rect> _chips = const [];

  void _measure() {
    if (!mounted) return;
    Rect? rect;
    Rect? clear;
    Rect? holder;
    final chips = <Rect>[];
    final self = context.findRenderObject();
    final target = widget.pointing ? widget.anchors.target : null;
    if (self is RenderBox && self.hasSize) {
      final origin = self.localToGlobal(Offset.zero);
      if (target != null) {
        rect = (target.localToGlobal(Offset.zero) - origin) & target.size;
        // 中央の枠の外（上の帯・下のナビ）なら指さない.
        if (!(Offset.zero & self.size).overlaps(rect)) rect = null;
      }
      for (final box in widget.anchors.keepClear) {
        final r = (box.localToGlobal(Offset.zero) - origin) & box.size;
        if (!(Offset.zero & self.size).overlaps(r)) continue;
        clear = clear == null ? r : clear.expandToInclude(r);
        if (rect != null && r.contains(rect.center)) holder = r;
      }
      for (final box in widget.anchors.avoid) {
        final r = (box.localToGlobal(Offset.zero) - origin) & box.size;
        if ((Offset.zero & self.size).overlaps(r)) chips.add(r);
      }
    }
    if (rect != _target ||
        clear != _clear ||
        holder != _holder ||
        !listEquals(chips, _chips)) {
      setState(() {
        _target = rect;
        _clear = clear;
        _holder = holder;
        _chips = chips;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 置ける広さが変わったとき（トーストの場所が空いたときなど）も測り直す.
        WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
        final area = constraints.biggest;
        final target = widget.pointing ? _target : null;
        const m = PublicDemoGuideCallout.margin;
        const arrowH = PublicDemoGuideCallout.arrowHeight;
        const arrowW = PublicDemoGuideCallout.arrowWidth;
        Widget bubbleOf({required bool compact}) => _Bubble(
          hint: widget.hint,
          text: widget.text,
          onClose: widget.onClose,
          standalone: widget.standalone,
          compact: compact,
        );
        // 吹き出しの下端が [bottomEdge] のとき、ふつうの高さだと札（オフィスの
        // 段階・帰社日・ニュース）にかかるか. かかるなら低い形にする.
        bool coversChip(double bottomEdge) => _chips.any(
          (chip) =>
              chip.top < bottomEdge &&
              chip.bottom > bottomEdge - PublicDemoGuideCallout.bubbleHeight,
        );
        if (target == null) {
          // 指す場所がないときは画面の下に出すが、覆ってはいけない場所
          // （ミッション・現金の見込みのカード）にかかるなら、その上に出す
          // （2026-12-22 テストプレイ指摘4）. 上にも収まらなければ下.
          final clear = _clear;
          const need = PublicDemoGuideCallout.bubbleHeight + 4;
          var bottom = m;
          if (clear != null &&
              clear.top < area.height - m &&
              clear.top >= need &&
              area.height - m - PublicDemoGuideCallout.bubbleHeight <
                  clear.bottom) {
            bottom = area.height - clear.top + 4;
          }
          return Stack(
            children: [
              Positioned(
                left: m,
                right: m,
                bottom: bottom,
                child: bubbleOf(compact: coversChip(area.height - bottom)),
              ),
            ],
          );
        }
        // 吹き出しは「指す場所」と「覆ってはいけない場所（ミッション）」の
        // かたまりの外に出す. 上に収まれば上、収まらなければ下.
        // （かたまりが画面の下半分なら上を先に、上半分なら下を先に試す）
        final clear = _clear;
        final block = clear == null ? target : target.expandToInclude(clear);
        const need = PublicDemoGuideCallout.bubbleHeight + arrowH + 4;
        final roomAbove = block.top;
        final roomBelow = area.height - block.bottom;
        final preferAbove = block.center.dy > area.height / 2;
        final above = preferAbove
            ? (roomAbove >= need || roomBelow < need)
            : (roomBelow < need && roomAbove >= need);
        final edge = above ? block.top : block.bottom;
        // 指す場所までが遠いとき（月を進めるボタンなど）は矢印を出さない
        // （光っているので分かる）.
        // （指す場所がミッションのカードの中なら、カードを指す）.
        final inClear = clear != null && clear.contains(target.center);
        // 矢印が指す場所（ミッションのカードの中なら、カード）に接しないとき
        // （間に現金の見込みなど覆えないカードがあるとき）も、矢印は出さない.
        final pointed = _holder ?? target;
        final far =
            (!inClear &&
                (above
                    ? target.top - block.top > 60
                    : block.bottom - target.bottom > 60)) ||
            (edge - (above ? pointed.top : pointed.bottom)).abs() > 6;
        final arrowLeft = (target.center.dx - arrowW / 2).clamp(
          m + 12,
          area.width - m - 12 - arrowW,
        );
        final compact = above && coversChip(edge - arrowH - 2);
        final gap = compact ? PublicDemoGuideCallout.compactGap : arrowH + 2;
        return Stack(
          children: [
            if (above) ...[
              Positioned(
                left: m,
                right: m,
                bottom: (area.height - edge + gap).clamp(0, area.height),
                child: bubbleOf(compact: compact),
              ),
              if (!far)
                Positioned(
                  left: arrowLeft,
                  top: edge - gap - 1,
                  child: const _Arrow(down: true),
                ),
            ] else ...[
              Positioned(
                left: m,
                right: m,
                top: edge + arrowH + 2,
                child: bubbleOf(compact: false),
              ),
              if (!far)
                Positioned(
                  left: arrowLeft,
                  top: edge + 3,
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
    this.standalone = false,
    this.compact = false,
  });

  final PublicDemoGuideHint hint;
  final String text;
  final VoidCallback onClose;
  final bool standalone;

  /// 低い形（顔の下に進み具合、文の右に×）. 場所が狭いときに使う.
  final bool compact;

  Widget _progress() => Container(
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
  );

  Widget _message() => Text(
    text,
    key: const Key('public-demo-guide-text'),
    maxLines: 3,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: compact ? 12.5 : 14,
      height: compact ? 1.25 : 1.35,
      fontWeight: FontWeight.w700,
      color: Colors.black87,
    ),
  );

  Widget _compactBody() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 2, 2, 2),
    child: Row(
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const PublicDemoHiyoriFace(
              mood: PublicDemoHiyoriMood.normal,
              size: 26,
            ),
            if (!standalone) _progress(),
          ],
        ),
        const SizedBox(width: 6),
        Expanded(child: _message()),
        IconButton(
          key: const Key('public-demo-guide-close'),
          onPressed: onClose,
          tooltip: standalone ? '閉じる' : '案内を閉じる',
          icon: const Icon(Icons.close, size: 18),
          color: Colors.black54,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 32, height: 32),
          style: IconButton.styleFrom(
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ],
    ),
  );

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
    child: compact
        ? _compactBody()
        : Padding(
            padding: const EdgeInsets.fromLTRB(10, 2, 2, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: PublicDemoHiyoriFace(
                    mood: PublicDemoHiyoriMood.normal,
                    size: 38,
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
                          if (!standalone) _progress(),
                          const Spacer(),
                          TextButton.icon(
                            key: const Key('public-demo-guide-close'),
                            onPressed: onClose,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              foregroundColor: Colors.black54,
                            ),
                            icon: const Icon(Icons.close, size: 16),
                            label: Text(
                              standalone ? '閉じる' : '案内を閉じる',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _message(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
  );
}
