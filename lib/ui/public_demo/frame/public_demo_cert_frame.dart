import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_privacy_cert.dart';

/// ホームのオフィスの壁に飾る、Pマーク／ISMSの額縁の中身（Owner決定
/// 2026-12-20）. 取得済みなら額縁、審査中なら「審査中」の札を出す.
class PublicDemoCertWall {
  const PublicDemoCertWall({this.held, this.reviewing});

  static const PublicDemoCertWall none = PublicDemoCertWall();

  /// 今月、効いている認証（ISMSを取っていればISMS）.
  final PublicDemoCertKind? held;

  /// 今月、審査中の認証.
  final PublicDemoCertKind? reviewing;

  bool get isEmpty => held == null && reviewing == null;

  static PublicDemoCertWall of(PublicDemoAggregate aggregate) =>
      PublicDemoCertWall(
        held: aggregate.certHeld,
        reviewing: aggregate.certReviewing,
      );

  @override
  bool operator ==(Object other) =>
      other is PublicDemoCertWall &&
      other.held == held &&
      other.reviewing == reviewing;

  @override
  int get hashCode => Object.hash(held, reviewing);
}

/// 壁の額縁（正方形）. 取得済みは金の額縁に「P」「ISMS」、審査中は灰色の額縁.
class PublicDemoCertFrame extends StatelessWidget {
  const PublicDemoCertFrame({
    super.key,
    required this.wall,
    required this.side,
    this.onTap,
  });

  final PublicDemoCertWall wall;
  final double side;
  final VoidCallback? onTap;

  static const Color _gold = Color(0xFFC9A227);
  static const Color _wood = Color(0xFF7A5230);

  @override
  Widget build(BuildContext context) {
    final held = wall.held;
    final kind = held ?? wall.reviewing;
    if (kind == null) return const SizedBox.shrink();
    final reviewing = held == null;
    final compact = side < 40;
    final isIsms = kind == PublicDemoCertKind.isms;
    final mark = isIsms ? 'ISMS' : 'P';
    final caption = reviewing ? '審査中' : (isIsms ? 'ISO27001' : 'マーク');
    // 絵の中の固定サイズ部品なので、文字拡大では大きくしない.
    return MediaQuery.withNoTextScaling(
      child: Semantics(
        button: onTap != null,
        label: reviewing ? '${kind.label}の審査中' : '${kind.label}取得済み',
        child: GestureDetector(
          key: Key(
            reviewing
                ? 'public-demo-cert-frame-reviewing'
                : 'public-demo-cert-frame-${kind.name}',
          ),
          onTap: onTap,
          child: Container(
            width: side,
            height: side,
            padding: EdgeInsets.all(compact ? 2 : 3),
            decoration: BoxDecoration(
              color: reviewing ? const Color(0xFF9E9E9E) : _wood,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(
                color: reviewing ? const Color(0xFFBDBDBD) : _gold,
                width: 1.5,
              ),
            ),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: reviewing
                    ? const Color(0xFFEEEEEE)
                    : const Color(0xFFFFFDF2),
                border: Border.all(color: Colors.black26, width: 0.5),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      mark,
                      style: TextStyle(
                        fontSize: compact ? 12 : (isIsms ? 13 : 18),
                        height: 1.0,
                        fontWeight: FontWeight.w900,
                        color: reviewing
                            ? Colors.black45
                            : (isIsms
                                  ? const Color(0xFF1B5E20)
                                  : const Color(0xFF0D47A1)),
                      ),
                    ),
                    if (!compact)
                      Text(
                        caption,
                        style: const TextStyle(
                          fontSize: 8,
                          height: 1.1,
                          color: Colors.black54,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
