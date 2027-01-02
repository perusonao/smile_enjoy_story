import 'package:flutter/material.dart';

import 'public_demo_frame_widgets.dart';
import 'public_demo_guide.dart';

/// ガイドが次に押すボタンを光らせる（ボタンの外側だけ。文字には重ねない）.
/// 動かない光にしてある（テストの pumpAndSettle が終わるように）.
///
/// 光はぼかさず [spread] 幅の縁だけにする（2027-01-02 朝テストプレイ: ぼかしが
/// 13px ほど広がり、すぐ上の文字に重なった。部品の間は4px以上ある）.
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

  /// ボタンの外側に出る光の幅.
  static const double spread = 3;

  @override
  Widget build(BuildContext context) {
    if (!active) return child;
    return Container(
      key: const Key('public-demo-guide-glow'),
      // 2026-12-17: 光は外側の1重だけ（縁の線を重ねると二重の縁に見えた）.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(color: Color(0xF2FFB300), spreadRadius: spread),
        ],
      ),
      child: child,
    );
  }
}

/// ガイドの案内（Owner決定 2026-12-28: 吹き出しを操作対象に重ねない）.
///
/// 画面の上に浮かせず、下の「ひより1行」の場所に同じ高さで置く。何にも
/// 重ならないので、押すボタンは光（[PublicDemoGuideGlow]）で指す。案内が
/// なくなった瞬間に、ひより1行に戻る。「案内を閉じる」でいつでも止められる.
///
/// 判断シート・ダイアログなどのモーダルが上に開いている間は [fallback] を出す
/// （2026-12-20 テストプレイ: 案内と指すボタンがシートに隠れて見えなかった）。
/// 上のモーダルの出入りは [ModalRoute] の isCurrent が変わるので、この Widget が
/// 自動で作り直される.
class PublicDemoGuideModalGate extends StatelessWidget {
  const PublicDemoGuideModalGate({
    super.key,
    required this.child,
    this.fallback = const SizedBox.shrink(),
  });

  final Widget child;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final covered = ModalRoute.of(context)?.isCurrent == false;
    return covered ? fallback : child;
  }
}

/// ガイドの案内の1本（ひよりの顔・進み具合・文・×）.
class PublicDemoGuideBar extends StatelessWidget {
  const PublicDemoGuideBar({
    super.key,
    required this.hint,
    required this.text,
    required this.onClose,
    this.onTap,
    this.standalone = false,
  });

  final PublicDemoGuideHint hint;
  final String text;
  final VoidCallback onClose;
  final VoidCallback? onTap;

  /// ガイドがオフのまま出す告知（解放の告知）か. 案内の番号は出さず、
  /// 閉じるとその告知だけを閉じる（ガイドの設定は変えない）.
  final bool standalone;

  static const Color accent = Color(0xFFEF6C00);

  Widget _progress() => Container(
    key: const Key('public-demo-guide-progress'),
    padding: const EdgeInsets.symmetric(horizontal: 4),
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
  );

  @override
  Widget build(BuildContext context) => Material(
    key: const Key('public-demo-guide-bubble'),
    color: PublicDemoFrameColors.hiyori,
    shape: const RoundedRectangleBorder(
      side: BorderSide(color: accent, width: 2),
    ),
    child: InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        // ひより1行と同じ高さ（画面の割り付けは変えない）.
        constraints: const BoxConstraints(
          minHeight: PublicDemoFrameMetrics.hiyoriLineHeight,
        ),
        child: Padding(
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
              Expanded(
                child: Text(
                  text,
                  key: const Key('public-demo-guide-text'),
                  // 小さい画面や大きい文字では行が増える。切らずに全部出す
                  // （バーが上に伸びるだけで、何にも重ならない）.
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
              ),
              IconButton(
                key: const Key('public-demo-guide-close'),
                onPressed: onClose,
                tooltip: standalone ? '閉じる' : '案内を閉じる',
                icon: const Icon(Icons.close, size: 18),
                color: Colors.black54,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
