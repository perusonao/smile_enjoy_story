import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_office.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_images.dart';

/// ホームのオフィスにいる人の種類（社員以外は総務・営業担当・入社前）.
enum PublicDemoOfficeMemberKind { engineer, generalAffairs, salesRep, newcomer, joining }

/// ホームのオフィスの机に座る1人（Owner決定 2026-12-17: ちびキャラ）.
///
/// 社員は [face]（状態と気分）を持つ. 総務（ひより）・営業担当・入社前の
/// 人は状態を持たないので、縁取りは白にする.
class PublicDemoOfficeMember {
  const PublicDemoOfficeMember({
    required this.id,
    required this.name,
    required this.kind,
    this.plate,
    this.face,
  });

  PublicDemoOfficeMember.engineer(PublicDemoFaceDisplay this.face)
    : id = face.engineerId,
      name = face.name,
      kind = PublicDemoOfficeMemberKind.engineer,
      plate = null;

  final String id;
  final String name;
  final PublicDemoOfficeMemberKind kind;

  /// 名札の文字（null なら姓）.
  final String? plate;
  final PublicDemoFaceDisplay? face;
}

/// ちびキャラの絵の中の位置（絵の幅・高さに対する割合）. 素材15枚と営業担当の
/// 絵は、どれも左に椅子と人、右に机とモニター、机の前の縁が高さの7割前後.
abstract final class PublicDemoChibiLayout {
  /// 絵の幅÷高さ（素材の平均. 0.82〜1.0）.
  static const double aspect = 0.93;

  /// 名札の中心（机の前の縁）.
  static const double plateX = 0.64;
  static const double plateY = 0.71;

  /// 吹き出しの中心（頭の左上. 奥の人の名札と重ならない）.
  static const double bubbleX = 0.12;
  static const double bubbleY = 0.06;
}

/// 透過の絵を、形に沿って [color] で縁取って描く（状態は縁取りの色）.
class PublicDemoOutlinedChibi extends StatelessWidget {
  const PublicDemoOutlinedChibi({
    super.key,
    required this.asset,
    required this.height,
    required this.color,
    this.errorBuilder,
  });

  final String asset;
  final double height;
  final Color color;
  final ImageErrorWidgetBuilder? errorBuilder;

  /// 縁の太さ（絵の高さに合わせて 1.2〜2.4px）.
  static double strokeFor(double height) =>
      (height / 48).clamp(1.2, 2.4).toDouble();

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2.0;
    final provider = PublicDemoImages.chibi(
      asset,
      height: height,
      devicePixelRatio: ratio,
    );
    Image image({Color? tint}) => Image(
      image: provider,
      height: height,
      fit: BoxFit.contain,
      color: tint,
      colorBlendMode: tint == null ? null : BlendMode.srcIn,
      filterQuality: FilterQuality.medium,
      errorBuilder: errorBuilder,
      excludeFromSemantics: true,
    );
    final d = strokeFor(height);
    const directions = [
      Offset(1, 0),
      Offset(-1, 0),
      Offset(0, 1),
      Offset(0, -1),
      Offset(0.71, 0.71),
      Offset(-0.71, 0.71),
      Offset(0.71, -0.71),
      Offset(-0.71, -0.71),
    ];
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final direction in directions)
          Transform.translate(
            offset: direction * d,
            child: image(tint: color),
          ),
        image(),
      ],
    );
  }
}

/// 空いている机（人のいない机・椅子・消えたモニター）. ちびキャラの机と
/// 同じ向き・同じ色で描く.
class PublicDemoEmptyDeskPainter extends CustomPainter {
  const PublicDemoEmptyDeskPainter();

  static const Color top = Color(0xFFE2B47A);
  static const Color edge = Color(0xFFC48A4E);
  static const Color leg = Color(0xFFF1EEEA);
  static const Color line = Color(0xFF8D7B6A);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = line.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, h / 90);
    // 床の影.
    canvas.drawOval(
      Rect.fromLTWH(w * 0.08, h * 0.86, w * 0.86, h * 0.12),
      Paint()..color = const Color(0x22000000),
    );
    // 椅子（左）.
    final chair = Paint()..color = const Color(0xFF9EA7AD);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.12, h * 0.40, w * 0.10, h * 0.30),
        Radius.circular(w * 0.03),
      ),
      chair,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.62, w * 0.26, h * 0.07),
        Radius.circular(w * 0.03),
      ),
      chair,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.25, h * 0.69, w * 0.03, h * 0.14),
      chair,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.15, h * 0.83, w * 0.24, h * 0.025),
      chair,
    );
    // 机の脚と引き出し.
    final legs = Paint()..color = leg;
    final legLeft = Rect.fromLTWH(w * 0.30, h * 0.66, w * 0.05, h * 0.27);
    final cabinet = Rect.fromLTWH(w * 0.70, h * 0.66, w * 0.24, h * 0.29);
    canvas
      ..drawRect(legLeft, legs)
      ..drawRect(legLeft, stroke)
      ..drawRect(cabinet, legs)
      ..drawRect(cabinet, stroke)
      ..drawLine(
        Offset(w * 0.74, h * 0.73),
        Offset(w * 0.90, h * 0.73),
        stroke,
      );
    // 天板（奥がせまい台形）.
    final board = Path()
      ..moveTo(w * 0.34, h * 0.50)
      ..lineTo(w * 0.94, h * 0.50)
      ..lineTo(w * 0.98, h * 0.62)
      ..lineTo(w * 0.27, h * 0.62)
      ..close();
    canvas
      ..drawPath(board, Paint()..color = top)
      ..drawRect(
        Rect.fromLTWH(w * 0.27, h * 0.62, w * 0.71, h * 0.045),
        Paint()..color = edge,
      )
      ..drawPath(board, stroke);
    // 消えたモニター.
    final monitor = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.52, h * 0.20, w * 0.36, h * 0.25),
      Radius.circular(w * 0.015),
    );
    canvas
      ..drawRRect(monitor, Paint()..color = const Color(0xFF3A4048))
      ..drawRRect(
        monitor.deflate(w * 0.015),
        Paint()..color = const Color(0xFF59636E),
      )
      ..drawRect(
        Rect.fromLTWH(w * 0.685, h * 0.45, w * 0.05, h * 0.05),
        Paint()..color = const Color(0xFF3A4048),
      )
      ..drawRect(
        Rect.fromLTWH(w * 0.63, h * 0.495, w * 0.16, h * 0.018),
        Paint()..color = const Color(0xFF3A4048),
      );
  }

  @override
  bool shouldRepaint(PublicDemoEmptyDeskPainter oldDelegate) => false;
}

/// オフィスの部屋（壁・窓・床）. 段階が上がるほど窓が増える.
class PublicDemoOfficeRoomPainter extends CustomPainter {
  const PublicDemoOfficeRoomPainter({
    required this.stage,
    required this.wallHeight,
    this.windows = true,
  });

  final PublicDemoOfficeStage stage;
  final double wallHeight;

  /// 窓を描くか. 部屋の外側（左右）は壁と床だけを描き、部屋とつなげる.
  final bool windows;

  static const Color wall = Color(0xFFF7EFE2);
  static const Color floor = Color(0xFFEBD3AC);
  static const Color plank = Color(0xFFDDBF92);
  static const Color baseboard = Color(0xFFC9A57A);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, wallHeight), Paint()..color = wall);
    // 窓（段階の数だけ）.
    final windows = this.windows ? stage.level : 0;
    final gap = w * 0.05;
    final windowWidth = math.min(w * 0.34, (w - gap * (windows + 1)) / windows);
    final totalWidth = windowWidth * windows + gap * (windows - 1);
    final windowTop = wallHeight * 0.16;
    final windowHeight = wallHeight * 0.62;
    for (var i = 0; i < windows; i++) {
      final left = (w - totalWidth) / 2 + i * (windowWidth + gap);
      final rect = Rect.fromLTWH(left, windowTop, windowWidth, windowHeight);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFBFE1F6), Color(0xFFEAF6FD)],
          ).createShader(rect),
      );
      // 遠くのビル.
      final building = Paint()..color = const Color(0xFFD3DEE6);
      for (var b = 0; b < 4; b++) {
        final bw = rect.width * 0.16;
        final bh = rect.height * (0.25 + 0.12 * ((b * 7 + i * 3) % 4));
        canvas.drawRect(
          Rect.fromLTWH(
            rect.left + rect.width * (0.06 + b * 0.24),
            rect.bottom - bh,
            bw,
            bh,
          ),
          building,
        );
      }
      final frame = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2, wallHeight / 28);
      canvas
        ..drawRect(rect, frame)
        ..drawLine(
          Offset(rect.center.dx, rect.top),
          Offset(rect.center.dx, rect.bottom),
          frame,
        );
    }
    // 床と幅木.
    final floorRect = Rect.fromLTWH(0, wallHeight, w, h - wallHeight);
    canvas.drawRect(floorRect, Paint()..color = floor);
    final plankPaint = Paint()
      ..color = plank
      ..strokeWidth = 1;
    for (var y = wallHeight + 14.0; y < h; y += 14) {
      canvas.drawLine(Offset(0, y), Offset(w, y), plankPaint);
    }
    canvas.drawRect(
      Rect.fromLTWH(0, wallHeight - 3, w, 4),
      Paint()..color = baseboard,
    );
  }

  @override
  bool shouldRepaint(PublicDemoOfficeRoomPainter oldDelegate) =>
      oldDelegate.stage != stage ||
      oldDelegate.wallHeight != wallHeight ||
      oldDelegate.windows != windows;
}
