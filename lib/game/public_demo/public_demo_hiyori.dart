import 'public_demo_employee_traits.dart';
import 'public_demo_sales_team.dart';

/// 佐倉ひよりの成長（Owner決定 2026-12-20）.
///
/// ひよりは総務・案内役として始まり、1年目の途中で「進路」を選ぶ強制イベントが
/// 出る。進路は3つで、どれも一長一短（常に同じ選択が最適にならない）:
///
/// - 総務のまま: 制度・福利厚生・帰社日の効果が上がり、満足度の下支えになる.
///   営業の行動は増えず、給与の伸びは一番ゆるやか.
/// - 営業へ: 営業の能力を持つ人になり、月の行動と取引先の開拓・関係構築に効く.
///   営業成績3軸の評価の対象で、総務としての下支えはなくなる.
///   給与の伸びは一番大きい.
/// - マネージャーへ: 社員の満足度の低下と退職予兆を早く察知し、1on1と相談への
///   対応が楽になる. 給与の伸びは総務より大きく、営業より小さい.
///
/// 成長段階（1〜4）は節目で進む（選んでからの月数と会社の人数が条件）。
/// ひよりは退職しない。給与は進路と段階で上がり、毎年2月の評価の対象になる.
///
/// 状態は [PublicDemoJourney] の1項目で、選ぶまでは空（以前のセーブは
/// 1バイトも変わらない）.
enum PublicDemoHiyoriPath {
  general('general', '総務のまま', '総務'),
  sales('sales', '営業へ', '営業'),
  manager('manager', 'マネージャーへ', 'マネージャー');

  const PublicDemoHiyoriPath(this.key, this.label, this.shortLabel);

  final String key;

  /// 選択肢の名前（「総務のまま」）.
  final String label;

  /// 肩書きの語幹（「総務」「営業」「マネージャー」）.
  final String shortLabel;

  static PublicDemoHiyoriPath? fromKey(Object? key) =>
      values.where((v) => v.key == key).firstOrNull;
}

/// ひよりの帳簿.
class PublicDemoHiyori {
  const PublicDemoHiyori({
    this.path,
    this.chosenMonth,
    this.stageMonths = const [],
    this.reviewRaise = 0,
    this.sulkUntil,
  });

  static const PublicDemoHiyori empty = PublicDemoHiyori();

  /// 営業の評価・成績の記録で使う、ひよりの人のID.
  static const String personId = 'hiyori';

  /// 選んだ進路（まだ選んでいなければ null）.
  final PublicDemoHiyoriPath? path;

  /// 進路を選んだ月.
  final int? chosenMonth;

  /// 段階が2・3・4へ進んだ月（締めた月）.
  final List<int> stageMonths;

  /// 年度末の評価で上げた月給の合計（円）.
  final int reviewRaise;

  /// 評価でよい成績なのに据え置かれて、効きがひと段階弱まっている月まで.
  final int? sulkUntil;

  bool get isEmpty =>
      path == null &&
      chosenMonth == null &&
      stageMonths.isEmpty &&
      reviewRaise == 0 &&
      sulkUntil == null;

  bool get hasChosen => path != null && chosenMonth != null;

  /// [month] の成長段階（0＝進路を選ぶ前、または選んだ月. 1〜4）.
  /// 進路も段階の上がりも、決めた月の次の月から効く.
  int stageIn(int month) {
    if (!hasChosen || chosenMonth! >= month) return 0;
    return 1 + stageMonths.where((m) => m < month).length;
  }

  /// 効きに使う段階. 評価で据え置かれて拗ねている間はひと段階弱い（1未満にはならない）.
  int effectiveStageIn(int month) {
    final stage = stageIn(month);
    if (stage <= 1) return stage;
    return sulkUntil != null && month < sulkUntil! ? stage - 1 : stage;
  }

  PublicDemoHiyori copyWith({
    PublicDemoHiyoriPath? path,
    int? chosenMonth,
    List<int>? stageMonths,
    int? reviewRaise,
    int? sulkUntil,
    bool clearSulk = false,
  }) => PublicDemoHiyori(
    path: path ?? this.path,
    chosenMonth: chosenMonth ?? this.chosenMonth,
    stageMonths: List.unmodifiable(stageMonths ?? this.stageMonths),
    reviewRaise: reviewRaise ?? this.reviewRaise,
    sulkUntil: clearSulk ? null : (sulkUntil ?? this.sulkUntil),
  );

  Map<String, dynamic> toJson() => {
    if (path != null) 'path': path!.key,
    if (chosenMonth != null) 'chosen': chosenMonth,
    if (stageMonths.isNotEmpty) 'stages': stageMonths,
    if (reviewRaise != 0) 'raise': reviewRaise,
    if (sulkUntil != null) 'sulk': sulkUntil,
  };

  factory PublicDemoHiyori.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid hiyori');
    final path = raw['path'];
    final chosen = raw['chosen'];
    final stages = raw['stages'];
    final raise = raw['raise'] ?? 0;
    final sulk = raw['sulk'];
    if ((path != null && PublicDemoHiyoriPath.fromKey(path) == null) ||
        (chosen != null && chosen is! int) ||
        (stages != null && stages is! List) ||
        raise is! int ||
        raise < 0 ||
        (sulk != null && sulk is! int) ||
        (path == null) != (chosen == null)) {
      throw const FormatException('Invalid hiyori');
    }
    return PublicDemoHiyori(
      path: PublicDemoHiyoriPath.fromKey(path),
      chosenMonth: chosen as int?,
      stageMonths: List.unmodifiable([
        for (final s in (stages as List?) ?? const [])
          if (s is int) s else throw const FormatException('Invalid stage'),
      ]),
      reviewRaise: raise,
      sulkUntil: sulk as int?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PublicDemoHiyori &&
      other.path == path &&
      other.chosenMonth == chosenMonth &&
      other.reviewRaise == reviewRaise &&
      other.sulkUntil == sulkUntil &&
      other.stageMonths.length == stageMonths.length &&
      [
        for (var i = 0; i < stageMonths.length; i++) i,
      ].every((i) => other.stageMonths[i] == stageMonths[i]);

  @override
  int get hashCode => Object.hash(
    path,
    chosenMonth,
    reviewRaise,
    sulkUntil,
    stageMonths.length,
  );
}

/// ひよりの成長の決まり（数字はここだけに置く）.
class PublicDemoHiyoriRules {
  const PublicDemoHiyoriRules._();

  /// 進路を選ぶイベントが出る最初の月（6月）。会社が4人以上なら6月から、
  /// そうでなくても8月には必ず出る.
  static const int offerFirstMonth = 6;
  static const int offerLatestMonth = 8;
  static const int offerEngineerCount = 4;

  /// 年度の終わりに近すぎる月は出さない（効く前に年度が終わるため）.
  static const int offerLastMonth = 13;

  /// 最後の成長段階.
  static const int maxStage = 4;

  /// 段階が上がる条件: 進路を選んでからの月数と、会社のエンジニア人数.
  /// 添字0が段階2への条件.
  static const List<int> monthsToStage = [4, 10, 18];
  static const List<int> headcountToStage = [5, 8, 11];

  /// 評価（2月）で上げる月給（円）.
  static const List<int> reviewRaiseByGrade = [20000, 15000, 10000, 10000];

  /// ひよりの月給の元（総務のまま・段階0）.
  static const int baseSalary = 200000;

  /// 進路ごとの月給（段階1〜4）。総務はゆるやか、営業が一番大きく伸びる.
  static const Map<PublicDemoHiyoriPath, List<int>> salaryByStage = {
    PublicDemoHiyoriPath.general: [205000, 212000, 225000, 240000],
    PublicDemoHiyoriPath.sales: [270000, 300000, 345000, 395000],
    PublicDemoHiyoriPath.manager: [230000, 250000, 280000, 310000],
  };

  /// [month] の月給（評価で上げた分を含む）.
  static int salaryIn(PublicDemoHiyori h, int month) {
    final stage = h.stageIn(month);
    if (stage == 0 || h.path == null) return baseSalary;
    return salaryByStage[h.path]![stage - 1] + h.reviewRaise;
  }

  /// [month] に会社が余分に払う月給（総務の元の給与との差）.
  static int extraSalaryIn(PublicDemoHiyori h, int month) =>
      salaryIn(h, month) - baseSalary;

  /// 次の段階へ進める条件を満たしているか（[stage] は今の段階）.
  static bool readyForNext({
    required PublicDemoHiyori h,
    required int month,
    required int headcount,
  }) {
    final stage = h.stageIn(month);
    if (stage < 1 || stage >= maxStage || !h.hasChosen) return false;
    final i = stage - 1;
    return month - h.chosenMonth! >= monthsToStage[i] &&
        headcount >= headcountToStage[i];
  }

  /// 次の段階の条件の文（「選んでから4か月・エンジニア5人」）.
  static String? nextConditionLabel(PublicDemoHiyori h, int month) {
    final stage = h.stageIn(month);
    if (stage < 1 || stage >= maxStage) return null;
    return '選んでから${monthsToStage[stage - 1]}か月・'
        'エンジニア${headcountToStage[stage - 1]}人';
  }

  // ---- 総務のまま ----

  /// 満足度の下限に足す点（福利厚生・オフィスの下限に重ねる）.
  static const List<int> generalFloorBonus = [3, 5, 8, 11];

  /// 福利厚生が「充実」以上のとき、さらに下限に足す点.
  static const List<int> generalWelfareExtraFloor = [0, 2, 4, 6];

  /// 帰社日に来た人の満足度の増減に足す点.
  static const List<int> generalReturnDayBonus = [1, 1, 2, 3];

  static int _at(List<int> table, int stage) =>
      stage <= 0 ? 0 : table[(stage > maxStage ? maxStage : stage) - 1];

  static int floorBonusIn(
    PublicDemoHiyori h,
    int month, {
    int welfareLevel = 1,
  }) {
    if (h.path != PublicDemoHiyoriPath.general) return 0;
    final stage = h.effectiveStageIn(month);
    return _at(generalFloorBonus, stage) +
        (welfareLevel >= 2 ? _at(generalWelfareExtraFloor, stage) : 0);
  }

  static int returnDayBonusIn(PublicDemoHiyori h, int month) =>
      h.path == PublicDemoHiyoriPath.general
      ? _at(generalReturnDayBonus, h.effectiveStageIn(month))
      : 0;

  /// 総務の経費の見直しで、毎月浮く額（段階1〜4）.
  static const List<int> generalSaving = [30000, 50000, 80000, 110000];

  static int generalSavingIn(PublicDemoHiyori h, int month) =>
      h.path == PublicDemoHiyoriPath.general
      ? _at(generalSaving, h.effectiveStageIn(month))
      : 0;

  // ---- 営業へ ----

  /// 段階ごとの営業の能力（交渉力・社交性・提案力）.
  static const List<PublicDemoSalesProfile> salesProfileByStage = [
    PublicDemoSalesProfile(
      negotiation: PublicDemoTraitBand.low,
      sociability: PublicDemoTraitBand.medium,
      proposal: PublicDemoTraitBand.low,
    ),
    PublicDemoSalesProfile(
      negotiation: PublicDemoTraitBand.low,
      sociability: PublicDemoTraitBand.high,
      proposal: PublicDemoTraitBand.low,
    ),
    PublicDemoSalesProfile(
      negotiation: PublicDemoTraitBand.low,
      sociability: PublicDemoTraitBand.medium,
      proposal: PublicDemoTraitBand.low,
    ),
    PublicDemoSalesProfile(
      negotiation: PublicDemoTraitBand.low,
      sociability: PublicDemoTraitBand.high,
      proposal: PublicDemoTraitBand.low,
    ),
  ];

  /// [month] に営業として動いているなら、その能力（動いていなければ null）.
  static PublicDemoSalesProfile? salesProfileIn(PublicDemoHiyori h, int month) {
    if (h.path != PublicDemoHiyoriPath.sales) return null;
    final stage = h.effectiveStageIn(month);
    return stage <= 0 ? null : salesProfileByStage[stage - 1];
  }

  // ---- マネージャーへ ----

  /// 1on1の満足度の増分に足す点.
  static const List<int> managerOneOnOneBonus = [2, 3, 4, 5];

  /// 1on1のうち、行動（手番）を使わない回数（月あたり）.
  static const List<int> managerFreeOneOnOnes = [1, 1, 2, 2];

  /// 相談の「話を聞く」が行動を使わなくなる段階.
  static const int managerFreeListenFromStage = 3;

  /// 満足度が警告ラインにこの点まで近づいたら「要注意」と知らせる.
  static const List<int> managerEarlyMargin = [6, 10, 14, 18];

  /// 毎月、全員の満足度に足す点（マネージャーが面倒を見ている）.
  static const List<int> managerMonthlySatisfaction = [1, 1, 2, 2];

  static int monthlySatisfactionIn(PublicDemoHiyori h, int month) =>
      h.path == PublicDemoHiyoriPath.manager
      ? _at(managerMonthlySatisfaction, h.effectiveStageIn(month))
      : 0;

  static int oneOnOneBonusIn(PublicDemoHiyori h, int month) =>
      h.path == PublicDemoHiyoriPath.manager
      ? _at(managerOneOnOneBonus, h.effectiveStageIn(month))
      : 0;

  static int freeOneOnOnesIn(PublicDemoHiyori h, int month) =>
      h.path == PublicDemoHiyoriPath.manager
      ? _at(managerFreeOneOnOnes, h.effectiveStageIn(month))
      : 0;

  static bool freeListenIn(PublicDemoHiyori h, int month) =>
      h.path == PublicDemoHiyoriPath.manager &&
      h.effectiveStageIn(month) >= managerFreeListenFromStage;

  static int earlyMarginIn(PublicDemoHiyori h, int month) =>
      h.path == PublicDemoHiyoriPath.manager
      ? _at(managerEarlyMargin, h.effectiveStageIn(month))
      : 0;

  // ---- 評価（総務・マネージャー） ----

  /// 総務・マネージャーの評価の点（営業は営業の成績で評価する）.
  /// 満足度の平均（40を超えた分を5点で1）・この年度の退職者（0人で4、1人で1）・
  /// 退職予兆が出ていない（2）の合計。11点以上S・8点以上A・4点以上B.
  static int reviewPoints({
    required double averageSatisfaction,
    required int departuresThisYear,
    required int warnedCount,
  }) {
    final sat = ((averageSatisfaction - 40) / 5).floor().clamp(0, 8);
    final dep = departuresThisYear == 0 ? 4 : (departuresThisYear == 1 ? 1 : 0);
    return sat + dep + (warnedCount == 0 ? 2 : 0);
  }

  /// 0=S 1=A 2=B 3=C.
  static int gradeIndexOfPoints(int points) =>
      points >= 11 ? 0 : (points >= 8 ? 1 : (points >= 4 ? 2 : 3));
}

/// ひよりの肩書き・セリフ（段階で少しずつ変わる）.
class PublicDemoHiyoriVoice {
  const PublicDemoHiyoriVoice._();

  /// 肩書き（段階0＝選ぶ前は「総務・案内役」）.
  static String titleOf(PublicDemoHiyori h, int month) {
    final stage = h.stageIn(month);
    final path = h.path;
    if (stage == 0 || path == null) return '総務・案内役';
    const general = ['総務スタッフ', '総務リーダー', '総務課長', '総務部長'];
    const sales = ['営業見習い', '営業', '営業リーダー', '営業部長'];
    const manager = ['マネージャー補佐', 'マネージャー', 'チームマネージャー', '統括マネージャー'];
    return switch (path) {
      PublicDemoHiyoriPath.general => general[stage - 1],
      PublicDemoHiyoriPath.sales => sales[stage - 1],
      PublicDemoHiyoriPath.manager => manager[stage - 1],
    };
  }

  /// 画面の見出し（「ひより（総務リーダー）」）.
  static String headingOf(PublicDemoHiyori h, int month) {
    final stage = h.stageIn(month);
    return stage == 0 ? 'ひより（総務）' : 'ひより（${titleOf(h, month)}）';
  }

  /// 「次は「X」です。」の言い回し. 段階が上がるほど、頼れる言い方になる.
  static String nextLine(PublicDemoHiyori h, int month, String title) =>
      switch (h.stageIn(month)) {
        0 || 1 => '次は「$title」です。',
        2 => '次は「$title」をお願いします。',
        3 => '次は「$title」ですね。進めましょう。',
        _ => '次は「$title」を。判断はお任せします。',
      };

  /// 「今月できることは済みました…」の言い回し.
  static String doneLine(
    PublicDemoHiyori h,
    int month, {
    required bool noMore,
  }) {
    final stage = h.stageIn(month);
    final base = noMore ? '今月の行動は使い切りました。' : '今月できることは済みました。';
    return switch (stage) {
      0 || 1 => '$base月を進めて大丈夫です。',
      2 => '$base月を進めてください。',
      3 => '$base月を進めましょう。',
      _ => '$base月を進めて問題ありません。',
    };
  }

  /// 進路ごとの一言（展開した案内に1行足す。段階1から）.
  static String? pathTip(PublicDemoHiyori h, int month) {
    final stage = h.stageIn(month);
    final path = h.path;
    if (stage == 0 || path == null) return null;
    return switch (path) {
      PublicDemoHiyoriPath.general => '総務の目線：制度と帰社日で、みんなの満足度を下から支えています。',
      PublicDemoHiyoriPath.sales => '営業の目線：私も行動を増やして、取引先を回っています。',
      PublicDemoHiyoriPath.manager => 'マネージャーの目線：満足度が下がりそうな人を、早めにお知らせします。',
    };
  }

  /// 段階が上がった節目の言葉.
  static String growthLine(PublicDemoHiyoriPath path, int stage) =>
      switch ((path, stage)) {
        (PublicDemoHiyoriPath.general, 2) => '総務リーダーになりました。制度のことは、まず私に聞いてください。',
        (PublicDemoHiyoriPath.general, 3) => '総務課長です。みんなが安心して働ける会社にします。',
        (PublicDemoHiyoriPath.general, _) => '総務部長になりました。この会社の土台は、私が守ります。',
        (PublicDemoHiyoriPath.sales, 2) => '営業として一人前になれました。単価の交渉も任せてください。',
        (PublicDemoHiyoriPath.sales, 3) => '営業リーダーです。提案の通し方が、少しずつ分かってきました。',
        (PublicDemoHiyoriPath.sales, _) => '営業部長になりました。取引先は、もう私の顔なじみです。',
        (PublicDemoHiyoriPath.manager, 2) => 'マネージャーとして、みんなの様子が前より見えてきました。',
        (PublicDemoHiyoriPath.manager, 3) => 'チームマネージャーです。不満の芽は、早めに摘みます。',
        (PublicDemoHiyoriPath.manager, _) => '統括マネージャーになりました。誰も置いていきません。',
      };

  /// 進路を選んだときの言葉.
  static String chosenLine(PublicDemoHiyoriPath path) => switch (path) {
    PublicDemoHiyoriPath.general => '総務として、この会社を支え続けます。制度を整えるのは得意です。',
    PublicDemoHiyoriPath.sales => '営業に挑戦します。まだ見習いですが、行動を増やして取引先を回ります。',
    PublicDemoHiyoriPath.manager => 'マネージャーを目指します。みんなの様子を、いちばん近くで見ていきます。',
  };
}
