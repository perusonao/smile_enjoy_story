import 'public_demo_employee_traits.dart';

/// 社員エディット（Owner決定 2026-12-18、パワプロ・ファイプロ風の第3弾）.
///
/// 名前・顔・性格・能力を自分で決められる。名前は社員の名前そのものを書き換え
/// （[PublicDemoAggregate.renameEmployee]）、ここに残すのは顔・性格・能力だけ.
///
/// - 顔: 用意した絵（[PublicDemoFaceChoice]）から選ぶ。表示専用.
/// - 性格: 5種。能力の初期配分と、観戦の台詞・名札の一言に効く.
/// - 能力: 技術3・対人5の8つを [PublicDemoEditorBudget.total] 点で配る
///   （低0・中1・高2。平均的な社員と同じ合計）。1人1回だけ決められ、決めた
///   能力は本人が作ったものなので全部分かる扱いになる.
///
/// セーブは任意項目 `editor` だけ。何も決めていなければ書かない（前のセーブは
/// そのまま読める）.
enum PublicDemoPersonality {
  careful('慎重派', '石橋を叩いて渡る', 'ミスしないよう、もう一度確認します'),
  sociable('社交家', '誰とでも打ち解ける', 'みんなでやれば、きっとうまくいきます'),
  diligent('努力家', 'コツコツ学び続ける', '昨日より一歩、前に進みます'),
  steady('マイペース', '自分のペースを崩さない', 'ぼちぼちやっていきましょう'),
  bold('勝負師', '大きな案件ほど燃える', '大きい案件、任せてください');

  const PublicDemoPersonality(this.label, this.tagline, this.line);

  final String label;

  /// 名札の下に出す一言.
  final String tagline;

  /// 観戦で吹き出しに出す台詞.
  final String line;

  /// 性格を選んだときの能力の初期配分（合計は [PublicDemoEditorBudget.total]）.
  Map<PublicDemoTrait, int> get preset => switch (this) {
    careful => _vector(1, 1, 2, 0, 0, 1, 2, 1),
    sociable => _vector(1, 0, 0, 2, 2, 1, 1, 1),
    diligent => _vector(2, 1, 1, 0, 0, 1, 1, 2),
    steady => _vector(1, 1, 1, 1, 1, 1, 1, 1),
    bold => _vector(2, 0, 0, 1, 1, 2, 0, 2),
  };

  static Map<PublicDemoTrait, int> _vector(
    int dev,
    int infra,
    int ops,
    int soc,
    int prop,
    int neg,
    int pat,
    int amb,
  ) => {
    PublicDemoTrait.techDev: dev,
    PublicDemoTrait.techInfra: infra,
    PublicDemoTrait.techOps: ops,
    PublicDemoTrait.sociability: soc,
    PublicDemoTrait.proposal: prop,
    PublicDemoTrait.negotiation: neg,
    PublicDemoTrait.patience: pat,
    PublicDemoTrait.ambition: amb,
  };

  static PublicDemoPersonality? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 顔の選択肢（鍵だけをセーブに残す。絵は画面側が引く）.
abstract final class PublicDemoFaceChoice {
  /// 並べる順（名前付きの3人 → 候補者12型）.
  static const List<String> keys = [
    'satoKen',
    'suzukiAoi',
    'hayakawaMakoto',
    'boaster',
    'craftsman',
    'certHunter',
    'returner',
    'rateSeeker',
    'veteranLead',
    'jobHopper',
    'rookie',
    'fixedHours',
    'freelancer',
    'infraConvert',
    'mentor',
  ];

  static bool isValid(String key) => keys.contains(key);
}

/// 能力の配分（低0・中1・高2を8つの能力に配る）.
abstract final class PublicDemoEditorBudget {
  /// エディットで配る能力（育成できる8つ。健康・勤怠・素行は動かさない）.
  static const List<PublicDemoTrait> traits = [
    PublicDemoTrait.techDev,
    PublicDemoTrait.techInfra,
    PublicDemoTrait.techOps,
    PublicDemoTrait.sociability,
    PublicDemoTrait.proposal,
    PublicDemoTrait.negotiation,
    PublicDemoTrait.patience,
    PublicDemoTrait.ambition,
  ];

  /// 配る点の合計（平均的な社員: 高25%・中50%・低25% → 1人8つで平均8点）.
  static const int total = 8;

  static const int maxPerTrait = 2;

  static int sum(Map<PublicDemoTrait, int> points) =>
      traits.fold(0, (a, t) => a + (points[t] ?? 0));

  /// 配分として正しいか（8つ全部・各0〜2・合計がちょうど [total]）.
  static bool isValid(Map<PublicDemoTrait, int> points) =>
      traits.every((t) {
        final v = points[t];
        return v != null && v >= 0 && v <= maxPerTrait;
      }) &&
      sum(points) == total;

  static PublicDemoTraitBand bandOfPoints(int points) => switch (points) {
    2 => PublicDemoTraitBand.high,
    1 => PublicDemoTraitBand.medium,
    _ => PublicDemoTraitBand.low,
  };

  static int pointsOfBand(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => 2,
    PublicDemoTraitBand.medium => 1,
    PublicDemoTraitBand.low => 0,
  };
}

/// 1人分のエディット.
class PublicDemoPersonEdit {
  const PublicDemoPersonEdit({this.face, this.personality, this.abilities});

  /// 顔（[PublicDemoFaceChoice.keys] のどれか）. null は元の絵.
  final String? face;
  final PublicDemoPersonality? personality;

  /// 決めた能力（null は決めていない＝元の能力のまま）.
  final Map<PublicDemoTrait, PublicDemoTraitBand>? abilities;

  bool get hasAbilities => abilities != null;

  bool get isEmpty => face == null && personality == null && abilities == null;

  PublicDemoPersonEdit copyWith({
    String? face,
    PublicDemoPersonality? personality,
    Map<PublicDemoTrait, PublicDemoTraitBand>? abilities,
  }) => PublicDemoPersonEdit(
    face: face ?? this.face,
    personality: personality ?? this.personality,
    abilities: abilities ?? this.abilities,
  );

  Map<String, dynamic> toJson() => {
    if (face != null) 'face': face,
    if (personality != null) 'personality': personality!.name,
    if (abilities != null)
      'abilities': {
        for (final trait in PublicDemoEditorBudget.traits)
          trait.name: abilities![trait]!.name,
      },
  };

  factory PublicDemoPersonEdit.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid person edit');
    const known = {'face', 'personality', 'abilities'};
    if (raw.keys.any((k) => !known.contains(k))) {
      throw const FormatException('Invalid person edit key');
    }
    String? face;
    if (raw.containsKey('face')) {
      final value = raw['face'];
      if (value is! String || !PublicDemoFaceChoice.isValid(value)) {
        throw const FormatException('Invalid person edit face');
      }
      face = value;
    }
    PublicDemoPersonality? personality;
    if (raw.containsKey('personality')) {
      personality = PublicDemoPersonality.fromName(raw['personality']);
      if (personality == null) {
        throw const FormatException('Invalid person edit personality');
      }
    }
    Map<PublicDemoTrait, PublicDemoTraitBand>? abilities;
    if (raw.containsKey('abilities')) {
      final value = raw['abilities'];
      if (value is! Map) {
        throw const FormatException('Invalid person edit abilities');
      }
      final parsed = <PublicDemoTrait, PublicDemoTraitBand>{};
      for (final entry in value.entries) {
        final trait = PublicDemoTrait.fromName(entry.key);
        final band = PublicDemoTraitBand.fromName(entry.value);
        if (trait == null ||
            band == null ||
            !PublicDemoEditorBudget.traits.contains(trait)) {
          throw const FormatException('Invalid person edit ability');
        }
        parsed[trait] = band;
      }
      final points = {
        for (final e in parsed.entries)
          e.key: PublicDemoEditorBudget.pointsOfBand(e.value),
      };
      if (!PublicDemoEditorBudget.isValid(points)) {
        throw const FormatException('Invalid person edit budget');
      }
      abilities = Map.unmodifiable(parsed);
    }
    return PublicDemoPersonEdit(
      face: face,
      personality: personality,
      abilities: abilities,
    );
  }
}

/// 全員のエディット（社員id → エディット）.
class PublicDemoEditor {
  const PublicDemoEditor({this.people = const {}});

  static const PublicDemoEditor empty = PublicDemoEditor();

  final Map<String, PublicDemoPersonEdit> people;

  bool get isEmpty => people.values.every((p) => p.isEmpty);

  PublicDemoPersonEdit? of(String engineerId) => people[engineerId];

  /// 能力を決めた（1人1回）.
  bool hasAbilities(String engineerId) =>
      people[engineerId]?.hasAbilities ?? false;

  PublicDemoEditor withEdit(String engineerId, PublicDemoPersonEdit edit) =>
      PublicDemoEditor(people: Map.unmodifiable({...people, engineerId: edit}));

  Map<String, dynamic> toJson() => {
    for (final entry in people.entries)
      if (!entry.value.isEmpty) entry.key: entry.value.toJson(),
  };

  factory PublicDemoEditor.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid editor');
    final people = <String, PublicDemoPersonEdit>{};
    for (final entry in raw.entries) {
      final id = entry.key;
      if (id is! String || id.isEmpty) {
        throw const FormatException('Invalid editor id');
      }
      people[id] = PublicDemoPersonEdit.fromJson(entry.value);
    }
    return PublicDemoEditor(people: Map.unmodifiable(people));
  }
}

/// 決めた能力を元の能力に重ねる（健康・勤怠・素行・本音は元のまま）.
extension PublicDemoAuthoredTraits on PublicDemoEmployeeTraits {
  PublicDemoEmployeeTraits withAuthored(
    Map<PublicDemoTrait, PublicDemoTraitBand> abilities,
  ) => PublicDemoEmployeeTraits(
    bands: Map.unmodifiable({...bands, ...abilities}),
    dislikesEngineering: dislikesEngineering,
  );
}
