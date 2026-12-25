import 'dart:math';

import '../../domain/domain.dart';
import 'public_demo_client_book.dart';
import 'public_demo_rng.dart';

/// 社員パラメータと配置転換（Owner決定 2026-12-16）: 社員パラメータ11種.
///
/// 値はセーブに残さない。(runSeed, 社員id) から毎回同じ値が決まる
/// （創業メンバー2人と営業担当は固定）。セーブに残すのは「何が分かったか」
/// だけ（[PublicDemoTraitKnowledge]）なので、前のセーブもそのまま読める.
enum PublicDemoTrait {
  techDev('開発'),
  techInfra('インフラ'),
  techOps('運用・保守'),
  negotiation('交渉力'),
  sociability('社交性'),
  patience('忍耐力'),
  health('健康'),
  attendance('勤怠'),
  conduct('素行'),
  proposal('提案力'),
  ambition('向上心');

  const PublicDemoTrait(this.label);

  final String label;

  bool get isTech => switch (this) {
    techDev || techInfra || techOps => true,
    _ => false,
  };

  /// 画面に並べる順（技術力→人柄→問題が起きたときに分かるもの）.
  static const List<PublicDemoTrait> displayOrder = [
    techDev,
    techInfra,
    techOps,
    sociability,
    proposal,
    negotiation,
    patience,
    ambition,
    health,
    attendance,
    conduct,
  ];

  static PublicDemoTrait? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 判明した値の帯。数字は出さない.
enum PublicDemoTraitBand {
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoTraitBand(this.label);

  final String label;

  static PublicDemoTraitBand? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// どこまで分かったか（うっすら＝採用面接の印象）.
enum PublicDemoTraitClarity {
  faint,
  clear;

  static PublicDemoTraitClarity? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 案件の種類（技術力のどれが効くか）.
enum PublicDemoProjectCategory {
  development(PublicDemoTrait.techDev),
  infrastructure(PublicDemoTrait.techInfra),
  operations(PublicDemoTrait.techOps);

  const PublicDemoProjectCategory(this.trait);

  final PublicDemoTrait trait;

  /// 取引先の帳簿の案件の種類。インフラの会社（Nova Infra）の案件は
  /// インフラ、保守・運用の案件は運用・保守、それ以外は開発.
  static PublicDemoProjectCategory ofOffer(
    String clientId,
    PublicDemoOfferKind kind,
  ) {
    if (clientId == 'client-nova-infra') return infrastructure;
    return switch (kind) {
      PublicDemoOfferKind.firstEasy ||
      PublicDemoOfferKind.prospectEasy => operations,
      _ => development,
    };
  }

  /// 案件 id から（帳簿の案件でなければ開発）.
  static PublicDemoProjectCategory ofProjectId(String? projectId) {
    final parsed = projectId == null
        ? null
        : PublicDemoClientBook.parseId(projectId);
    if (parsed == null) return development;
    return ofOffer(parsed.clientId, parsed.kind);
  }

  /// 採用面接でうっすら分かる技術力（得意な言語の分野）.
  static PublicDemoProjectCategory ofLanguage(ProgrammingLanguage language) =>
      switch (language) {
        ProgrammingLanguage.python => infrastructure,
        ProgrammingLanguage.php => operations,
        _ => development,
      };
}

/// 一人分のパラメータ（真の値）.
class PublicDemoEmployeeTraits {
  const PublicDemoEmployeeTraits({
    required this.bands,
    this.dislikesEngineering = false,
  });

  final Map<PublicDemoTrait, PublicDemoTraitBand> bands;

  /// 本音: 本当はエンジニアを続けたくない（1on1で分かる）.
  final bool dislikesEngineering;

  PublicDemoTraitBand bandOf(PublicDemoTrait trait) =>
      bands[trait] ?? PublicDemoTraitBand.medium;

  /// 佐藤 健: 安定して通りやすい（人当たりがよく、我慢強い）.
  static const PublicDemoEmployeeTraits sato = PublicDemoEmployeeTraits(
    bands: {
      PublicDemoTrait.techDev: PublicDemoTraitBand.medium,
      PublicDemoTrait.techInfra: PublicDemoTraitBand.low,
      PublicDemoTrait.techOps: PublicDemoTraitBand.medium,
      PublicDemoTrait.negotiation: PublicDemoTraitBand.medium,
      PublicDemoTrait.sociability: PublicDemoTraitBand.high,
      PublicDemoTrait.patience: PublicDemoTraitBand.high,
      PublicDemoTrait.health: PublicDemoTraitBand.high,
      PublicDemoTrait.attendance: PublicDemoTraitBand.high,
      PublicDemoTrait.conduct: PublicDemoTraitBand.high,
      PublicDemoTrait.proposal: PublicDemoTraitBand.medium,
      PublicDemoTrait.ambition: PublicDemoTraitBand.medium,
    },
  );

  /// 鈴木 葵: 給与が安いぶん通りにくいが、伸びしろがある.
  static const PublicDemoEmployeeTraits suzuki = PublicDemoEmployeeTraits(
    bands: {
      PublicDemoTrait.techDev: PublicDemoTraitBand.medium,
      PublicDemoTrait.techInfra: PublicDemoTraitBand.medium,
      PublicDemoTrait.techOps: PublicDemoTraitBand.low,
      PublicDemoTrait.negotiation: PublicDemoTraitBand.low,
      PublicDemoTrait.sociability: PublicDemoTraitBand.medium,
      PublicDemoTrait.patience: PublicDemoTraitBand.medium,
      PublicDemoTrait.health: PublicDemoTraitBand.medium,
      PublicDemoTrait.attendance: PublicDemoTraitBand.high,
      PublicDemoTrait.conduct: PublicDemoTraitBand.high,
      PublicDemoTrait.proposal: PublicDemoTraitBand.high,
      PublicDemoTrait.ambition: PublicDemoTraitBand.high,
    },
  );

  /// 雇った営業担当（早川 誠）。交渉力は中（これまでの営業担当の効きと同じ）.
  static const PublicDemoEmployeeTraits hiredSalesRep =
      PublicDemoEmployeeTraits(
        bands: {
          PublicDemoTrait.negotiation: PublicDemoTraitBand.medium,
          PublicDemoTrait.sociability: PublicDemoTraitBand.high,
          PublicDemoTrait.proposal: PublicDemoTraitBand.medium,
        },
      );

  /// 創業メンバーは固定、それ以外は (runSeed, id) から決まる.
  /// [interviewScore] は採用面接の印象（応募者の点数）。分かれば社交性は
  /// 面接の印象（「受け答えが明るく…」）と揃える.
  static PublicDemoEmployeeTraits of({
    required int runSeed,
    required String engineerId,
    int? interviewScore,
  }) {
    if (engineerId == 'eng-01') return sato;
    if (engineerId == 'eng-02') return suzuki;
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: 0,
      namespace: PublicDemoRngNamespace.employeeTraits,
      identifier: engineerId,
    );
    PublicDemoTraitBand ordinary() {
      final roll = random.nextInt(100);
      return roll < 25
          ? PublicDemoTraitBand.high
          : roll < 75
          ? PublicDemoTraitBand.medium
          : PublicDemoTraitBand.low;
    }

    PublicDemoTraitBand dependable() {
      final roll = random.nextInt(100);
      return roll < 40
          ? PublicDemoTraitBand.high
          : roll < 85
          ? PublicDemoTraitBand.medium
          : PublicDemoTraitBand.low;
    }

    final bands = <PublicDemoTrait, PublicDemoTraitBand>{};
    for (final trait in PublicDemoTrait.values) {
      bands[trait] = switch (trait) {
        PublicDemoTrait.health ||
        PublicDemoTrait.attendance ||
        PublicDemoTrait.conduct => dependable(),
        _ => ordinary(),
      };
    }
    final dislikes = random.nextInt(100) < 15;
    if (interviewScore != null) {
      bands[PublicDemoTrait.sociability] = interviewScore >= 75
          ? PublicDemoTraitBand.high
          : interviewScore >= 60
          ? PublicDemoTraitBand.medium
          : PublicDemoTraitBand.low;
    }
    return PublicDemoEmployeeTraits(
      bands: Map.unmodifiable(bands),
      dislikesEngineering: dislikes,
    );
  }

  /// 技術力が伸び悩んでいる（得意分野の技術力が低い）.
  bool stagnatesIn(PublicDemoProjectCategory category) =>
      bandOf(category.trait) == PublicDemoTraitBand.low;
}

/// 帯ごとの一言（数字は出さない）.
class PublicDemoTraitWords {
  const PublicDemoTraitWords._();

  static String phrase(PublicDemoTrait trait, PublicDemoTraitBand band) {
    if (trait.isTech) {
      return switch (band) {
        PublicDemoTraitBand.high => '経験年数以上の腕',
        PublicDemoTraitBand.medium => '経験年数なりの腕',
        PublicDemoTraitBand.low => '経験年数ほど伸びていない',
      };
    }
    return switch ((trait, band)) {
      (PublicDemoTrait.negotiation, PublicDemoTraitBand.high) => '値段の話に強い',
      (PublicDemoTrait.negotiation, PublicDemoTraitBand.medium) => '無難にまとめる',
      (PublicDemoTrait.negotiation, PublicDemoTraitBand.low) => '押しに弱い',
      (PublicDemoTrait.sociability, PublicDemoTraitBand.high) => '誰とでも打ち解ける',
      (PublicDemoTrait.sociability, PublicDemoTraitBand.medium) => 'ふつうに話せる',
      (PublicDemoTrait.sociability, PublicDemoTraitBand.low) => '人見知りする',
      (PublicDemoTrait.patience, PublicDemoTraitBand.high) => 'きつい現場でも粘る',
      (PublicDemoTrait.patience, PublicDemoTraitBand.medium) => '人並みに我慢する',
      (PublicDemoTrait.patience, PublicDemoTraitBand.low) => '無理が続くと折れやすい',
      (PublicDemoTrait.health, PublicDemoTraitBand.high) => 'めったに休まない',
      (PublicDemoTrait.health, PublicDemoTraitBand.medium) => 'たまに体調を崩す',
      (PublicDemoTrait.health, PublicDemoTraitBand.low) => '体調を崩しやすい',
      (PublicDemoTrait.attendance, PublicDemoTraitBand.high) => '遅刻しない',
      (PublicDemoTrait.attendance, PublicDemoTraitBand.medium) => 'たまに遅れる',
      (PublicDemoTrait.attendance, PublicDemoTraitBand.low) => '遅刻・欠勤が多い',
      (PublicDemoTrait.conduct, PublicDemoTraitBand.high) => '礼儀正しい',
      (PublicDemoTrait.conduct, PublicDemoTraitBand.medium) => '目立った問題はない',
      (PublicDemoTrait.conduct, PublicDemoTraitBand.low) => '言葉づかいで注意される',
      (PublicDemoTrait.proposal, PublicDemoTraitBand.high) => '話をまとめて売り込める',
      (PublicDemoTrait.proposal, PublicDemoTraitBand.medium) => '聞かれれば答える',
      (PublicDemoTrait.proposal, PublicDemoTraitBand.low) => '提案は苦手',
      (PublicDemoTrait.ambition, PublicDemoTraitBand.high) => '自分から学ぶ',
      (PublicDemoTrait.ambition, PublicDemoTraitBand.medium) => '言われれば学ぶ',
      (PublicDemoTrait.ambition, PublicDemoTraitBand.low) => '今のままでいい',
      _ => '',
    };
  }

  static String feelings(bool dislikesEngineering) =>
      dislikesEngineering ? '本当はエンジニアを続けたくない' : 'エンジニアを続けたい';
}

/// 一人について分かったこと（セーブに残る）.
///
/// JSON: `{"<trait>": "faint"|"clear", "feelings": "clear"}`.
class PublicDemoTraitKnowledge {
  const PublicDemoTraitKnowledge({
    this.clarity = const {},
    this.knowsFeelings = false,
  });

  static const PublicDemoTraitKnowledge none = PublicDemoTraitKnowledge();

  static const String feelingsKey = 'feelings';

  final Map<PublicDemoTrait, PublicDemoTraitClarity> clarity;

  /// 1on1で本音（エンジニアが嫌かどうか）を聞けた.
  final bool knowsFeelings;

  bool get isEmpty => clarity.isEmpty && !knowsFeelings;

  PublicDemoTraitClarity? clarityOf(PublicDemoTrait trait) => clarity[trait];

  bool knowsClearly(PublicDemoTrait trait) =>
      clarity[trait] == PublicDemoTraitClarity.clear;

  /// [traits] を [level] で分かったことにする（はっきり分かったものは
  /// うっすらに戻らない）.
  PublicDemoTraitKnowledge reveal(
    Iterable<PublicDemoTrait> traits,
    PublicDemoTraitClarity level, {
    bool feelings = false,
  }) {
    final next = {...clarity};
    for (final trait in traits) {
      if (next[trait] == PublicDemoTraitClarity.clear) continue;
      next[trait] = level;
    }
    return PublicDemoTraitKnowledge(
      clarity: Map.unmodifiable(next),
      knowsFeelings: knowsFeelings || feelings,
    );
  }

  Map<String, String> toJson() => {
    for (final trait in PublicDemoTrait.values)
      if (clarity[trait] case final level?) trait.name: level.name,
    if (knowsFeelings) feelingsKey: PublicDemoTraitClarity.clear.name,
  };

  factory PublicDemoTraitKnowledge.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid trait knowledge');
    final clarity = <PublicDemoTrait, PublicDemoTraitClarity>{};
    var feelings = false;
    for (final entry in raw.entries) {
      if (entry.key == feelingsKey) {
        if (entry.value != PublicDemoTraitClarity.clear.name) {
          throw const FormatException('Invalid trait knowledge feelings');
        }
        feelings = true;
        continue;
      }
      final trait = PublicDemoTrait.fromName(entry.key);
      final level = PublicDemoTraitClarity.fromName(entry.value);
      if (trait == null || level == null) {
        throw const FormatException('Invalid trait knowledge entry');
      }
      clarity[trait] = level;
    }
    return PublicDemoTraitKnowledge(
      clarity: Map.unmodifiable(clarity),
      knowsFeelings: feelings,
    );
  }
}

/// 案件面談の見込みに人柄が足す分（画面には数字を出さない）.
///
/// - 社交性が高いと、経験の不足を一部埋める（不足がなくても少し上がる）.
/// - 社交性が低いと下がるが、社長が面談に同席すれば一部補える.
/// - 満足度30未満・最近の勤怠問題で下がる.
/// - 営業担当がいると、その交渉力の分だけ上がる.
class PublicDemoInterviewFactors {
  const PublicDemoInterviewFactors._();

  /// 技術力の帯で、見られる経験がどれだけ動くか（月）.
  static int techShiftMonths(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => 3,
    PublicDemoTraitBand.medium => 0,
    PublicDemoTraitBand.low => -3,
  };

  static double sociabilityBonus(
    PublicDemoTraitBand band, {
    required double gapYears,
    required bool attending,
  }) => switch (band) {
    PublicDemoTraitBand.high => gapYears > 0 ? min(4.0 * gapYears, 4.0) : 1.0,
    PublicDemoTraitBand.medium => 0.0,
    PublicDemoTraitBand.low => attending ? -1.0 : -3.0,
  };

  static const int lowSatisfactionPenalty = 8;
  static const int lowSatisfactionThreshold = 30;
  static const int attendancePenalty = 8;

  /// 勤怠問題が面談に響く月数（起きた月の翌月から）.
  static const int attendanceIssueMonths = 2;

  /// 営業担当の交渉力 → 案件面談に足す分（中＝これまでの営業担当と同じ）.
  static int salesRepProposalBonus(PublicDemoTraitBand negotiation) =>
      switch (negotiation) {
        PublicDemoTraitBand.high => 14,
        PublicDemoTraitBand.medium => 10,
        PublicDemoTraitBand.low => 5,
      };

  /// 営業担当の交渉力 → 単価交渉（+5万円）の成功率に足す分（中＝これまで）.
  static int salesRepNegotiationBonus(PublicDemoTraitBand negotiation) =>
      switch (negotiation) {
        PublicDemoTraitBand.high => 50,
        PublicDemoTraitBand.medium => 40,
        PublicDemoTraitBand.low => 25,
      };

  /// リード／チーム案件: メンバーの提案力（平均）→ 受注見込みに足す分.
  static int teamProposalBonus(Iterable<PublicDemoTraitBand> members) {
    final list = members.toList();
    if (list.isEmpty) return 0;
    final sum = list.fold<int>(
      0,
      (total, band) =>
          total +
          switch (band) {
            PublicDemoTraitBand.high => 6,
            PublicDemoTraitBand.medium => 0,
            PublicDemoTraitBand.low => -4,
          },
    );
    return (sum / list.length).round();
  }
}

/// 案件面談の見込みに渡す、その人のパラメータ（真の値）と今の状態.
class PublicDemoInterviewTraitInput {
  const PublicDemoInterviewTraitInput({
    required this.tech,
    required this.sociability,
    this.lowSatisfaction = false,
    this.attendanceIssue = false,
    this.orgBonus = 0,
  });

  /// 組織編成（リーダーのいるグループの状態）が案件面談に足す点.
  final int orgBonus;

  /// 案件の種類の技術力.
  final PublicDemoTraitBand tech;
  final PublicDemoTraitBand sociability;

  /// 満足度が30未満.
  final bool lowSatisfaction;

  /// 最近、勤怠の問題が起きた.
  final bool attendanceIssue;
}

/// 案件面談の結果で開示する「何が効いたか」.
enum PublicDemoInterviewKeyFactor {
  experienceEnough,
  experienceShort,
  noLanguage,

  /// その技術は未経験だが、IT全体の経験で見込みが立った（2026-12-25）.
  itExperienceCovered,
  passedDespiteGap,
  techCovered,
  techShort,
  otherCandidate,
  sociabilityGood,
  sociabilityCovered,
  sociabilityHurt,
  attendanceCovered,
  lowSatisfaction,
  attendanceIssue,
  salesRepNegotiation,
  declinedBefore,

  /// Pマーク／ISMS（2026-12-20）: 取得していて、先方の信頼が厚かった.
  certification,

  /// 分野（2026-12-20）: 同じ分野の経験が効いた／経験がない厳しい分野だった.
  fieldExperience,
  fieldStrict,

  /// 格（2026-12-20）: 格が募集ポジションに届いていなかった.
  positionShort,

  /// 外国籍の仕組み（2026-12-20）: 日本語が案件の求める水準に届かなかった／
  /// 英語がグローバル案件で効いた.
  japaneseShort,
  englishGlobal,

  /// 市場の常駐化（2026-12-24）: 勤務形態が本人の希望と合わなかった.
  workStyleMismatch;

  String line({
    required String languageLabel,
    required String repName,
    String fieldLabel = '',
    String positionLabel = '',
    String japaneseNote = '',
  }) => switch (this) {
        experienceEnough => 'プラスだった点：$languageLabelの経験が条件に届いていた',
        experienceShort => 'マイナスだった点：$languageLabelの経験が条件に届いていなかった',
        noLanguage => 'マイナスだった点：$languageLabelの経験がなかった',
        itExperienceCovered => 'プラスだった点：$languageLabelは未経験だが、IT全体の経験が評価された',
        techCovered => 'プラスだった点：経験年数以上の腕で、経験の不足を埋めた',
        techShort => 'マイナスだった点：経験年数ほど腕が伸びておらず、条件に届かなかった',
        passedDespiteGap => 'プラスだった点：経験は足りなかったが、客先の評価が上回った',
        otherCandidate => 'マイナスだった点：経験は届いていたが、他社の候補者に決まった',
        sociabilityGood => 'プラスだった点：人当たりのよさで印象がよかった',
        sociabilityCovered => 'プラスだった点：人当たりのよさで経験の不足を一部埋めた',
        sociabilityHurt => 'マイナスだった点：受け答えが硬く、印象が伸びなかった',
        attendanceCovered => 'プラスだった点：社長の同席で受け答えの硬さを補えた',
        lowSatisfaction => 'マイナスだった点：本人の気持ちが沈んでいて覇気がなかった',
        attendanceIssue => 'マイナスだった点：最近の遅刻・欠勤が客先に伝わっていた',
        salesRepNegotiation => 'プラスだった点：$repNameの交渉で客先が前向きになった',
        declinedBefore => 'マイナスだった点：前にオファーを断った件で、客先の心証が悪かった',
        certification => 'プラスだった点：Pマーク・ISMSの取得で、客先の信頼が厚かった',
        fieldExperience => 'プラスだった点：$fieldLabelの経験が効いた',
        fieldStrict => 'マイナスだった点：$fieldLabelは経験がないと見られ方が厳しい',
        positionShort => 'マイナスだった点：格が募集の$positionLabelに届いていなかった',
        japaneseShort => 'マイナスだった点：$japaneseNote',
        englishGlobal => 'プラスだった点：$japaneseNote',
        workStyleMismatch => 'マイナスだった点：勤務形態が本人の希望と合わなかった',
      };
}
