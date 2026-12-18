import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'public_demo_images.dart';
import 'public_demo_portraits.dart';

/// 第3.5段階（モックv3）: 顔が主役。
///
/// 髪の色で人物を区別し、満足度は口の形（笑顔／真一文字／への字）、状態は
/// 縁取りの色（参画＝緑、待機＝灰、危険＝赤、総務＝紫、受注済み＝薄緑）で
/// 描く。文字の「安定／様子見／危険」は補助表示に下げる。
enum PublicDemoMouth { smile, flat, frown }

enum PublicDemoFaceRing { working, waiting, danger, staff, pending }

class PublicDemoFacePalette {
  const PublicDemoFacePalette._();

  static const Color working = Color(0xFF2E7D32);
  static const Color waiting = Color(0xFF9E9E9E);
  static const Color danger = Color(0xFFD32F2F);
  static const Color staff = Color(0xFF7B1FA2);
  static const Color pending = Color(0xFF81C784);

  static const Color smileBand = Color(0xFF43A047);
  static const Color flatBand = Color(0xFFF9A825);
  static const Color frownBand = Color(0xFFE53935);

  static Color ring(PublicDemoFaceRing ring) => switch (ring) {
    PublicDemoFaceRing.working => working,
    PublicDemoFaceRing.waiting => waiting,
    PublicDemoFaceRing.danger => danger,
    PublicDemoFaceRing.staff => staff,
    PublicDemoFaceRing.pending => pending,
  };

  static Color mouthBand(PublicDemoMouth mouth) => switch (mouth) {
    PublicDemoMouth.smile => smileBand,
    PublicDemoMouth.flat => flatBand,
    PublicDemoMouth.frown => frownBand,
  };

  /// 髪の色（人物ごとに固定）.
  static const List<Color> hair = [
    Color(0xFF3E2723), // 黒茶
    Color(0xFFC62828), // 赤
    Color(0xFFF9A825), // 金
    Color(0xFF1565C0), // 青
    Color(0xFF6A1B9A), // 紫
    Color(0xFF2E7D32), // 緑
    Color(0xFFEF6C00), // 橙
    Color(0xFF00838F), // 青緑
    Color(0xFF8D6E63), // 栗
    Color(0xFF455A64), // 灰青
    Color(0xFFAD1457), // 桃
    Color(0xFF212121), // 黒
  ];

  /// モックv3の創業メンバーと営業担当の髪の色（佐藤＝紺、鈴木＝茶）.
  static const Map<String, Color> fixedHair = {
    'eng-01': Color(0xFF1A237E), // 佐藤 健: 紺
    'eng-02': Color(0xFF795548), // 鈴木 葵: 茶
    'sales-rep': Color(0xFFE65100), // 営業担当: 橙（営業の吹き出しと同じ）
    'hiyori': Color(0xFFEC407A), // 佐倉ひより: ピンク（モックv3）
  };

  /// A stable hair colour for [personId] (same person, same colour).
  static Color hairFor(String personId) {
    if (fixedHair[personId] case final color?) return color;
    var hash = 0;
    for (final unit in personId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return hair[hash % hair.length];
  }
}

/// 顔（絵）. [ring] is the state border, [mouth] the mood.
class PublicDemoFace extends StatelessWidget {
  const PublicDemoFace({
    super.key,
    required this.personId,
    this.mouth = PublicDemoMouth.smile,
    this.ring = PublicDemoFaceRing.working,
    this.size = 32,
    this.hairColor,
    this.semanticLabel,
    this.showMoodBand = false,
    this.ringColor,
  });

  final String personId;

  /// ART-25: 縁取りの色を直接指定する（客先の顔は客先の色で縁取る）.
  final Color? ringColor;
  final PublicDemoMouth mouth;
  final PublicDemoFaceRing ring;
  final double size;
  final Color? hairColor;
  final String? semanticLabel;

  /// 顔の下に満足度の色帯を描く（大きい顔だけ）.
  final bool showMoodBand;

  @override
  Widget build(BuildContext context) {
    final ringPaint = ringColor ?? PublicDemoFacePalette.ring(ring);
    final drawn = CustomPaint(
      size: Size.square(size),
      painter: _FacePainter(
        hair: hairColor ?? PublicDemoFacePalette.hairFor(personId),
        mouth: mouth,
        ring: ringPaint,
      ),
    );
    // ART-25: 絵がある人は絵を丸く切り抜き、同じ縁取りを重ねる。絵では口の形
    // （満足度）が読めないので、満足度の帯を出さない小さい顔では、真一文字
    // ／への字のときだけ右下に色の点を付ける.
    final portrait = PublicDemoPortraits.forPersonId(personId);
    final face = portrait == null
        ? drawn
        : _PortraitFace(
            asset: portrait,
            size: size,
            ring: ringPaint,
            moodDot: showMoodBand || mouth == PublicDemoMouth.smile
                ? null
                : PublicDemoFacePalette.mouthBand(mouth),
            fallback: drawn,
          );
    // 狭い枠（文字を大きくする設定のカードなど）では顔ごと縮める。
    // プレイ検証の指摘6: 満足度の色帯は顔に合わせて太く（細すぎて読めない）.
    final band = math.max(5.0, size * 0.13);
    final body = showMoodBand
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: size,
              height: size + 2 + band,
              child: Column(
                children: [
                  face,
                  const SizedBox(height: 2),
                  Container(
                    width: size * 0.8,
                    height: band,
                    decoration: BoxDecoration(
                      color: PublicDemoFacePalette.mouthBand(mouth),
                      borderRadius: BorderRadius.circular(band / 2),
                    ),
                  ),
                ],
              ),
            ),
          )
        : SizedBox.square(dimension: size, child: face);
    if (semanticLabel == null) return body;
    return Semantics(label: semanticLabel, child: body);
  }
}

class _PortraitFace extends StatelessWidget {
  const _PortraitFace({
    required this.asset,
    required this.size,
    required this.ring,
    required this.moodDot,
    required this.fallback,
  });

  final String asset;
  final double size;
  final Color ring;
  final Color? moodDot;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final ringWidth = math.max(2.0, size * 0.08);
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    final dot = math.max(8.0, size * 0.3);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.all(ringWidth / 2),
              child: ClipOval(
                child: Image(
                  image: PublicDemoImages.face(
                    asset,
                    size: size,
                    devicePixelRatio: dpr,
                  ),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => fallback,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _RingPainter(ring, ringWidth)),
            ),
          ),
          if (moodDot case final color?)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: dot,
                height: dot,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.color, this.width);

  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawCircle(
      Offset(s / 2, s / 2),
      s / 2 - width / 2,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.color != color || old.width != width;
}

class _FacePainter extends CustomPainter {
  _FacePainter({required this.hair, required this.mouth, required this.ring});

  final Color hair;
  final PublicDemoMouth mouth;
  final Color ring;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = Offset(s / 2, s / 2);
    final ringWidth = math.max(2.0, s * 0.08);
    final radius = s / 2 - ringWidth / 2;
    // Background (inside the ring).
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFFFFFFFF));
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
    );
    // Skin.
    final skin = Paint()..color = const Color(0xFFFFDDBF);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(s / 2, s * 0.56),
        width: s * 0.62,
        height: s * 0.66,
      ),
      skin,
    );
    // Hair (a cap over the top of the head).
    final hairPaint = Paint()..color = hair;
    final hairPath = Path()
      ..moveTo(s * 0.16, s * 0.52)
      ..quadraticBezierTo(s * 0.14, s * 0.12, s * 0.5, s * 0.12)
      ..quadraticBezierTo(s * 0.86, s * 0.12, s * 0.84, s * 0.52)
      ..quadraticBezierTo(s * 0.78, s * 0.34, s * 0.6, s * 0.32)
      ..quadraticBezierTo(s * 0.4, s * 0.38, s * 0.24, s * 0.36)
      ..quadraticBezierTo(s * 0.18, s * 0.42, s * 0.16, s * 0.52)
      ..close();
    canvas.drawPath(hairPath, hairPaint);
    // Eyes.
    final eye = Paint()..color = const Color(0xFF263238);
    final eyeR = math.max(1.0, s * 0.045);
    canvas.drawCircle(Offset(s * 0.39, s * 0.53), eyeR, eye);
    canvas.drawCircle(Offset(s * 0.61, s * 0.53), eyeR, eye);
    // Mouth.
    final mouthPaint = Paint()
      ..color = const Color(0xFF6D4C41)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.2, s * 0.05);
    final left = Offset(s * 0.4, s * 0.7);
    final right = Offset(s * 0.6, s * 0.7);
    final path = Path()..moveTo(left.dx, left.dy);
    switch (mouth) {
      case PublicDemoMouth.smile:
        path.quadraticBezierTo(s * 0.5, s * 0.79, right.dx, right.dy);
      case PublicDemoMouth.flat:
        path.lineTo(right.dx, right.dy);
      case PublicDemoMouth.frown:
        path
          ..moveTo(left.dx, s * 0.74)
          ..quadraticBezierTo(s * 0.5, s * 0.65, right.dx, s * 0.74);
    }
    canvas.drawPath(path, mouthPaint);
    canvas.restore();
    // State ring.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth,
    );
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.hair != hair || old.mouth != mouth || old.ring != ring;
}
