import 'public_demo_life_events.dart';

/// 面白さのための「人・物語・節目」（Owner決定 2026-12-20）をまとめる帳簿.
///
/// 社員の私生活エピソード・客先担当者との関係・節目の記録を1か所に持つ。
/// 管理状態には [PublicDemoJourney] を1つだけ持たせ、空のときはセーブに
/// 書かない（以前のセーブは1バイトも変わらない）.
class PublicDemoJourney {
  const PublicDemoJourney({this.life = PublicDemoLife.empty});

  static const PublicDemoJourney empty = PublicDemoJourney();

  final PublicDemoLife life;

  bool get isEmpty => life.isEmpty;

  PublicDemoJourney copyWith({PublicDemoLife? life}) =>
      PublicDemoJourney(life: life ?? this.life);

  Map<String, dynamic> toJson() => {if (!life.isEmpty) 'life': life.toJson()};

  factory PublicDemoJourney.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid journey');
    final life = raw['life'];
    return PublicDemoJourney(
      life: life == null ? PublicDemoLife.empty : PublicDemoLife.fromJson(life),
    );
  }
}
