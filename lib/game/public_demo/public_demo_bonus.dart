import 'public_demo_play_mode.dart';
import 'public_demo_summer_bonus_plan.dart';

/// 賞与の査定（Owner決定 2026-12-21）.
///
/// 賞与は夏（7月）と冬（12月）の年2回、月を進める前に必ず決める強制イベント。
/// 全員一律ではなく、メンバーごとに4段階（増額1.5か月分・標準1か月分・
/// 減額0.5か月分・なし）を付ける「査定」。
///
/// 効き方:
/// * 活躍した人の増額は満足度が大きく上がる。活躍したのに減額・なしは大きく下がる。
/// * 待機が長かった人への増額は、ほかの全員の満足度に小さく響く（不公平感）。
/// * 業績が悪い期の減額・なしは下がり幅が小さく、業績が良いのに減らすと大きく下がる。
/// * 年収を安く約束した人ほど下がりやすく、退職予兆に近づく（昇給相談は
///   既存の「月給が相場より低い」相談につながる）.
/// * 2回続けて減額・なしの人がいると、評判が下がって応募が減る.
/// * 賞与額は在籍期間で按分する（Owner決定 2026-12-29）. 対象期間は前回の
///   賞与の翌月から今回の賞与の月まで（1回目は4月から）。期間の途中で入社した
///   人は、給与を払った月数ぶんだけ受け取る.
abstract final class PublicDemoBonus {
  /// 賞与の月（7月と12月. 2年目以降も同じ）.
  static bool isBonusMonth(int month) {
    final calendar = PublicDemoCalendar.calendarMonth(month);
    return calendar == 7 || calendar == 12;
  }

  static bool isSummer(int month) =>
      PublicDemoCalendar.calendarMonth(month) == 7;

  static String seasonLabel(int month) => isSummer(month) ? '夏' : '冬';

  /// 4択（画面の並び順: 増額・標準・減額・なし）.
  static const List<PublicDemoSummerBonusPlan> choices = [
    PublicDemoSummerBonusPlan.oneAndHalf,
    PublicDemoSummerBonusPlan.one,
    PublicDemoSummerBonusPlan.half,
    PublicDemoSummerBonusPlan.none,
  ];

  /// 「待機が長かった」とみなす待機月数.
  static const int longWaitMonths = 3;

  /// 待機が長かった人に増額したとき、ほかの全員に響く満足度（1人あたり.
  /// 何人に増額しても [maxSpilloverPenalty] まで）.
  static const int spilloverPenalty = 1;
  static const int maxSpilloverPenalty = 2;

  /// 2回続けて減額・なしの人がいるときの評判の下がり（1人目と、2人目以降1人
  /// あたりの追加. [maxConsecutiveReputationPenalty] まで）.
  static const int consecutiveCutReputation = 12;
  static const int consecutiveCutReputationExtra = 4;
  static const int maxConsecutiveReputationPenalty = 20;

  /// 口コミ（その場の痛み）: 減額・なしにした期は、その場で評判が下がる.
  /// 1人あたり 減額-2／なし-4（業績の倍率は満足度と同じ: 赤字×0.5・黒字厚×1.5）.
  /// 評判が下がると応募が減り、次の採用者の希望給与が上がる（既存の仕組み）。
  /// 増額した人がいると、少し評判が上がる（1人あたり+1・最大+3. 活躍した人かは
  /// 問わない。2026-12-21 評判の回復手段）.
  static const int halfWordOfMouth = 2;
  static const int noneWordOfMouth = 4;
  static const int maxWordOfMouthPenalty = 16;
  static const int raiseWordOfMouth = 1;
  static const int maxRaiseWordOfMouth = 3;

  /// 賞与額の合計: 各人の月給 × 段階の月数 × 在籍した割合.
  static int amountFor({
    required Map<String, PublicDemoSummerBonusPlan> decision,
    required int Function(String engineerId) monthlySalaryOf,
    required PublicDemoBonusTenure Function(String engineerId) tenureOf,
  }) {
    var total = 0;
    decision.forEach((id, plan) {
      total += tenureOf(id).amountOf(monthlySalaryOf(id), plan);
    });
    return total;
  }

  // -------------------------------------------------------------------------
  // 対象期間と在籍期間
  // -------------------------------------------------------------------------

  /// 会社が始まる月（内部の月番号）.
  static const int firstMonth = 4;

  /// [month] 以降で最初の賞与の月.
  static int nextBonusMonthFrom(int month) {
    var m = month;
    while (!isBonusMonth(m)) {
      m++;
    }
    return m;
  }

  /// [bonusMonth] に払う賞与の対象期間の最初の月（前回の賞与の翌月。1回目は
  /// 4月）.
  static int periodStartFor(int bonusMonth) {
    var m = bonusMonth - 1;
    while (m >= firstMonth && !isBonusMonth(m)) {
      m--;
    }
    return m < firstMonth ? firstMonth : m + 1;
  }

  /// [bonusMonth] の賞与に対する在籍. [joinCloseMonth] は入社した月末の締め
  /// （給与は翌月から）. null は創業メンバー（最初から在籍）.
  static PublicDemoBonusTenure tenureFor({
    required int bonusMonth,
    required int? joinCloseMonth,
  }) {
    final start = periodStartFor(bonusMonth);
    final from = joinCloseMonth == null || joinCloseMonth + 1 < start
        ? start
        : joinCloseMonth + 1;
    final worked = bonusMonth - from + 1;
    return PublicDemoBonusTenure(
      workedMonths: worked < 0 ? 0 : worked,
      periodMonths: bonusMonth - start + 1,
    );
  }

  // -------------------------------------------------------------------------
  // 活躍
  // -------------------------------------------------------------------------

  static PublicDemoBonusStanding standingOf(PublicDemoBonusRecord record) {
    final score = record.score;
    if (score < 1 ||
        (record.waits >= longWaitMonths && record.waits >= record.worked)) {
      return PublicDemoBonusStanding.weak;
    }
    if (score >= 6 && record.troubles == 0) {
      return PublicDemoBonusStanding.standout;
    }
    return PublicDemoBonusStanding.steady;
  }

  /// 活躍の1行（参画月数・単価・契約更新・面談合格・待機月数・トラブルから）.
  /// [currentRate] は今の参画先の単価（ホーム・社員画面と同じ
  /// `assignment.monthlyRate`）. 参画していなければ null で、期内の単価は
  /// 「平均」と明記する.
  static String lineFor(PublicDemoBonusRecord record, {int? currentRate}) {
    final parts = <String>[];
    if (record.worked > 0) {
      final current = currentRate != null && currentRate > 0;
      final rate = current ? currentRate : record.averageRate;
      final rateText = rate > 0
          ? '${current ? '今の単価' : '平均単価'}${_man(rate)}万円・'
          : '';
      final head = '$rateText期内${record.worked}か月参画';
      parts.add(record.renewals > 0 ? '$head・契約更新${record.renewals}回' : head);
    }
    if (record.passes > 0) {
      parts.add('面談合格${record.passes}件');
    }
    if (record.waits > 0) {
      parts.add('待機が${record.waits}か月続いた');
    }
    if (record.troubles > 0) {
      parts.add('トラブルが${record.troubles}件あった');
    }
    if (parts.isEmpty) return 'この期の目立った動きはなかった';
    return parts.take(2).join('／');
  }

  static String _man(int yen) => yen % 10000 == 0
      ? '${yen ~/ 10000}'
      : (yen / 10000).toStringAsFixed(1);

  /// 業績が悪い期の初期提案: 活躍していない人は減額から. それ以外は標準.
  static PublicDemoSummerBonusPlan suggestedPlan({
    required PublicDemoBonusStanding standing,
    required PublicDemoBonusFortune fortune,
  }) =>
      fortune == PublicDemoBonusFortune.loss &&
          standing == PublicDemoBonusStanding.weak
      ? PublicDemoSummerBonusPlan.half
      : PublicDemoSummerBonusPlan.one;

  // -------------------------------------------------------------------------
  // 効き方
  // -------------------------------------------------------------------------

  /// 満足度の増減（基準）. 減額・なしは [fortune] と [cheapPercent]（約束した年収が
  /// 希望年収の何%か）で下がり幅が変わる.
  static int satisfactionDeltaFor({
    required PublicDemoSummerBonusPlan plan,
    required PublicDemoBonusStanding standing,
    required PublicDemoBonusFortune fortune,
    int cheapPercent = 100,
  }) {
    final base = switch (plan) {
      PublicDemoSummerBonusPlan.oneAndHalf => switch (standing) {
        PublicDemoBonusStanding.standout => 14,
        PublicDemoBonusStanding.steady => 7,
        PublicDemoBonusStanding.weak => 4,
      },
      PublicDemoSummerBonusPlan.one => switch (standing) {
        PublicDemoBonusStanding.standout => 5,
        PublicDemoBonusStanding.steady => 3,
        PublicDemoBonusStanding.weak => 2,
      },
      PublicDemoSummerBonusPlan.half => switch (standing) {
        PublicDemoBonusStanding.standout => -18,
        PublicDemoBonusStanding.steady => -10,
        PublicDemoBonusStanding.weak => -3,
      },
      PublicDemoSummerBonusPlan.none => switch (standing) {
        PublicDemoBonusStanding.standout => -38,
        PublicDemoBonusStanding.steady => -28,
        PublicDemoBonusStanding.weak => -12,
      },
    };
    if (base >= 0) return base;
    return (base * _fortuneScale(fortune) * cheapScaleFor(cheapPercent))
        .round();
  }

  static double _fortuneScale(PublicDemoBonusFortune fortune) =>
      switch (fortune) {
        PublicDemoBonusFortune.loss => 0.5,
        PublicDemoBonusFortune.thin => 1.0,
        PublicDemoBonusFortune.strong => 1.5,
      };

  /// 年収を安く約束した人ほど、減額・なしで下がりやすい.
  static double cheapScaleFor(int cheapPercent) {
    if (cheapPercent < 90) return 1.5;
    if (cheapPercent < 100) return 1.25;
    return 1.0;
  }

  /// 年収を安く約束した人（希望年収の9割未満）か.
  static bool isCheapPromise(int cheapPercent) => cheapPercent < 90;

  /// 決めた査定の結果（満足度・退職予兆・評判）.
  static PublicDemoBonusOutcome resolve({
    required Map<String, PublicDemoSummerBonusPlan> decision,
    required Map<String, PublicDemoBonusRecord> records,
    required Map<String, String> lastLevels,
    required PublicDemoBonusFortune fortune,
    required Map<String, int> cheapPercents,
  }) {
    final deltas = <String, int>{};
    final warnings = <String>{};
    final lines = <String, String>{};
    var consecutive = 0;
    var longWaitRaised = 0;
    decision.forEach((id, plan) {
      final record = records[id] ?? const PublicDemoBonusRecord();
      final standing = standingOf(record);
      final cheap = cheapPercents[id] ?? 100;
      final delta = satisfactionDeltaFor(
        plan: plan,
        standing: standing,
        fortune: fortune,
        cheapPercent: cheap,
      );
      deltas[id] = delta;
      lines[id] = _reasonOf(plan, standing, delta);
      if (delta <= -6 && isCheapPromise(cheap)) warnings.add(id);
      if (plan.isCut) {
        final before = PublicDemoSummerBonusPlan.values
            .where((p) => p.name == lastLevels[id])
            .firstOrNull;
        if (before != null && before.isCut) consecutive++;
      }
      if (plan == PublicDemoSummerBonusPlan.oneAndHalf &&
          record.waits >= longWaitMonths) {
        longWaitRaised++;
      }
    });
    final spill = longWaitRaised == 0
        ? 0
        : -(longWaitRaised * spilloverPenalty).clamp(0, maxSpilloverPenalty);
    var reputation = 0;
    var wordOfMouth = 0.0;
    var praised = 0;
    decision.forEach((id, plan) {
      if (plan == PublicDemoSummerBonusPlan.oneAndHalf) praised++;
      final per = switch (plan) {
        PublicDemoSummerBonusPlan.half => halfWordOfMouth,
        PublicDemoSummerBonusPlan.none => noneWordOfMouth,
        _ => 0,
      };
      wordOfMouth += per * _fortuneScale(fortune);
    });
    reputation -= wordOfMouth.round().clamp(0, maxWordOfMouthPenalty);
    reputation += (praised * raiseWordOfMouth).clamp(0, maxRaiseWordOfMouth);
    if (consecutive > 0) {
      reputation -=
          (consecutiveCutReputation +
                  (consecutive - 1) * consecutiveCutReputationExtra)
              .clamp(0, maxConsecutiveReputationPenalty);
    }
    return PublicDemoBonusOutcome(
      deltas: deltas,
      forcedWarnings: warnings,
      reasons: lines,
      spillover: spill,
      reputation: reputation,
      consecutiveCuts: consecutive,
    );
  }

  static String _reasonOf(
    PublicDemoSummerBonusPlan plan,
    PublicDemoBonusStanding standing,
    int delta,
  ) {
    final what = switch (plan) {
      PublicDemoSummerBonusPlan.oneAndHalf => '賞与の増額',
      PublicDemoSummerBonusPlan.one => '賞与（標準）',
      PublicDemoSummerBonusPlan.half => '賞与の減額',
      PublicDemoSummerBonusPlan.none => '賞与なし',
    };
    if (delta < 0 && standing == PublicDemoBonusStanding.standout) {
      return '$what（活躍したのに報われなかった）';
    }
    return what;
  }
}

/// 1回の賞与の対象期間のうち、在籍して給与を受けた月数.
class PublicDemoBonusTenure {
  const PublicDemoBonusTenure({
    required this.workedMonths,
    required this.periodMonths,
  });

  final int workedMonths;
  final int periodMonths;

  bool get isFull => workedMonths >= periodMonths;

  /// 月給 [monthlySalary] の人が段階 [plan] で受け取る額（円）.
  int amountOf(int monthlySalary, PublicDemoSummerBonusPlan plan) => isFull
      ? (monthlySalary * plan.months).round()
      : (monthlySalary * plan.months * workedMonths / periodMonths).round();

  /// 「在籍2/4か月分」.
  String get label => '在籍$workedMonths/$periodMonthsか月分';
}

/// 期内の活躍の度合い.
enum PublicDemoBonusStanding { standout, steady, weak }

/// 期内の会社の業績.
enum PublicDemoBonusFortune {
  /// 赤字.
  loss,

  /// 黒字（薄い）.
  thin,

  /// 黒字（厚い: 1か月分の支出以上）.
  strong;

  bool get isProfit => this != PublicDemoBonusFortune.loss;
  String get label => isProfit ? '黒字' : '赤字';
}

/// 査定の結果.
class PublicDemoBonusOutcome {
  const PublicDemoBonusOutcome({
    required this.deltas,
    required this.forcedWarnings,
    required this.reasons,
    required this.spillover,
    required this.reputation,
    required this.consecutiveCuts,
  });

  /// 本人の満足度の増減.
  final Map<String, int> deltas;

  /// 退職予兆が出る人（年収を安く約束した人への大きな減額）.
  final Set<String> forcedWarnings;
  final Map<String, String> reasons;

  /// 待機が長かった人への増額で、ほかの全員（本人以外）に響く増減（0か負）.
  final int spillover;

  /// 評判の増減（2回続けて減額・なしの人がいると下がる）.
  final int reputation;
  final int consecutiveCuts;
}

/// メンバー1人の期内の記録（毎月の締めで積む. 賞与を払うと空に戻る）.
class PublicDemoBonusRecord {
  const PublicDemoBonusRecord({
    this.worked = 0,
    this.rateSum = 0,
    this.renewals = 0,
    this.passes = 0,
    this.bestStreak = 0,
    this.runStreak = 0,
    this.waits = 0,
    this.troubles = 0,
    this.seenRenewalCount = 0,
  });

  /// 参画した月数.
  final int worked;

  /// 参画した月の単価の合計（平均単価を出す）.
  final int rateSum;

  /// 期内に勝ち取った契約更新.
  final int renewals;

  /// 面談の合格件数と、連続合格の最長・今の連続.
  final int passes;
  final int bestStreak;
  final int runStreak;

  /// 待機した月数.
  final int waits;

  /// トラブルの件数.
  final int troubles;

  /// 直近に見た契約の更新回数（増えた分を契約更新として数える）.
  final int seenRenewalCount;

  int get averageRate => worked == 0 ? 0 : rateSum ~/ worked;

  /// 活躍の点数.
  int get score =>
      worked +
      2 * renewals +
      passes +
      (bestStreak >= 3 ? 2 : 0) -
      2 * waits -
      3 * troubles;

  PublicDemoBonusRecord copyWith({
    int? worked,
    int? rateSum,
    int? renewals,
    int? passes,
    int? bestStreak,
    int? runStreak,
    int? waits,
    int? troubles,
    int? seenRenewalCount,
  }) => PublicDemoBonusRecord(
    worked: worked ?? this.worked,
    rateSum: rateSum ?? this.rateSum,
    renewals: renewals ?? this.renewals,
    passes: passes ?? this.passes,
    bestStreak: bestStreak ?? this.bestStreak,
    runStreak: runStreak ?? this.runStreak,
    waits: waits ?? this.waits,
    troubles: troubles ?? this.troubles,
    seenRenewalCount: seenRenewalCount ?? this.seenRenewalCount,
  );

  PublicDemoBonusRecord withWorked(int rate) =>
      copyWith(worked: worked + 1, rateSum: rateSum + rate);

  PublicDemoBonusRecord withWait() => copyWith(waits: waits + 1);

  PublicDemoBonusRecord withTrouble() => copyWith(troubles: troubles + 1);

  /// 契約の更新回数が [count] になった（増えた分だけ契約更新を数える）.
  PublicDemoBonusRecord withRenewalCount(int count) => count > seenRenewalCount
      ? copyWith(
          renewals: renewals + (count - seenRenewalCount),
          seenRenewalCount: count,
        )
      : copyWith(seenRenewalCount: count);

  PublicDemoBonusRecord withInterview({required bool passed}) {
    if (!passed) return copyWith(runStreak: 0);
    final run = runStreak + 1;
    return copyWith(
      passes: passes + 1,
      runStreak: run,
      bestStreak: run > bestStreak ? run : bestStreak,
    );
  }

  /// 新しい期の記録（契約更新の見た回数だけ引き継ぐ）.
  PublicDemoBonusRecord get nextPeriod =>
      PublicDemoBonusRecord(seenRenewalCount: seenRenewalCount);

  bool get isEmpty =>
      worked == 0 &&
      rateSum == 0 &&
      renewals == 0 &&
      passes == 0 &&
      bestStreak == 0 &&
      runStreak == 0 &&
      waits == 0 &&
      troubles == 0 &&
      seenRenewalCount == 0;

  Map<String, dynamic> toJson() => {
    if (worked != 0) 'worked': worked,
    if (rateSum != 0) 'rateSum': rateSum,
    if (renewals != 0) 'renewals': renewals,
    if (passes != 0) 'passes': passes,
    if (bestStreak != 0) 'bestStreak': bestStreak,
    if (runStreak != 0) 'runStreak': runStreak,
    if (waits != 0) 'waits': waits,
    if (troubles != 0) 'troubles': troubles,
    if (seenRenewalCount != 0) 'seenRenewalCount': seenRenewalCount,
  };

  factory PublicDemoBonusRecord.fromJson(Map<String, dynamic> json) {
    int read(String key) {
      final value = json[key];
      if (value == null) return 0;
      if (value is! int || value < 0) {
        throw FormatException('Invalid bonus record $key');
      }
      return value;
    }

    return PublicDemoBonusRecord(
      worked: read('worked'),
      rateSum: read('rateSum'),
      renewals: read('renewals'),
      passes: read('passes'),
      bestStreak: read('bestStreak'),
      runStreak: read('runStreak'),
      waits: read('waits'),
      troubles: read('troubles'),
      seenRenewalCount: read('seenRenewalCount'),
    );
  }
}

/// 賞与の査定の状態（期内の記録・決めた査定・前回の段階）. 何もなければ
/// セーブには書かない（昔のセーブはそのまま読み書きできる）.
class PublicDemoBonusState {
  const PublicDemoBonusState({
    this.records = const {},
    this.periodProfit = 0,
    this.lastLevels = const {},
    this.decisionMonth,
    this.decision = const {},
  });

  static const empty = PublicDemoBonusState();

  /// メンバーごとの期内の記録.
  final Map<String, PublicDemoBonusRecord> records;

  /// 期内の営業利益の合計（賞与を引く前）.
  final int periodProfit;

  /// 前回の賞与で付けた段階（連続の減額・なしを見る）.
  final Map<String, String> lastLevels;

  /// 査定を決めた月と、その査定.
  final int? decisionMonth;
  final Map<String, String> decision;

  bool get isEmpty =>
      records.isEmpty &&
      periodProfit == 0 &&
      lastLevels.isEmpty &&
      decisionMonth == null &&
      decision.isEmpty;

  bool isDecidedIn(int month) => decisionMonth == month;

  /// [month] に決めた査定（決めていなければ null）.
  Map<String, PublicDemoSummerBonusPlan>? decisionIn(int month) {
    if (decisionMonth != month) return null;
    return {
      for (final entry in decision.entries)
        entry.key:
            PublicDemoSummerBonusPlan.values
                .where((p) => p.name == entry.value)
                .firstOrNull ??
            PublicDemoSummerBonusPlan.one,
    };
  }

  PublicDemoBonusRecord recordOf(String id) =>
      records[id] ?? const PublicDemoBonusRecord();

  PublicDemoBonusState copyWith({
    Map<String, PublicDemoBonusRecord>? records,
    int? periodProfit,
    Map<String, String>? lastLevels,
    int? decisionMonth,
    Map<String, String>? decision,
  }) => PublicDemoBonusState(
    records: Map.unmodifiable(records ?? this.records),
    periodProfit: periodProfit ?? this.periodProfit,
    lastLevels: Map.unmodifiable(lastLevels ?? this.lastLevels),
    decisionMonth: decisionMonth ?? this.decisionMonth,
    decision: Map.unmodifiable(decision ?? this.decision),
  );

  PublicDemoBonusState withRecord(String id, PublicDemoBonusRecord record) =>
      copyWith(records: {...records, id: record});

  PublicDemoBonusState withDecision(
    int month,
    Map<String, PublicDemoSummerBonusPlan> plans,
  ) => copyWith(
    decisionMonth: month,
    decision: {for (final e in plans.entries) e.key: e.value.name},
  );

  /// 賞与を払った: 期の記録を空にし、今回の段階を覚える.
  PublicDemoBonusState get afterPayment => PublicDemoBonusState(
    records: {
      for (final entry in records.entries)
        if (!entry.value.nextPeriod.isEmpty) entry.key: entry.value.nextPeriod,
    },
    periodProfit: 0,
    lastLevels: decision.isEmpty ? lastLevels : Map.unmodifiable(decision),
    decisionMonth: decisionMonth,
    decision: const {},
  );

  PublicDemoBonusFortune fortuneFor(int monthlyExpenses) => periodProfit < 0
      ? PublicDemoBonusFortune.loss
      : periodProfit >= monthlyExpenses
      ? PublicDemoBonusFortune.strong
      : PublicDemoBonusFortune.thin;

  Map<String, dynamic> toJson() => {
    if (records.isNotEmpty)
      'records': {
        for (final entry in records.entries) entry.key: entry.value.toJson(),
      },
    if (periodProfit != 0) 'periodProfit': periodProfit,
    if (lastLevels.isNotEmpty) 'lastLevels': lastLevels,
    if (decisionMonth != null) 'decisionMonth': decisionMonth,
    if (decision.isNotEmpty) 'decision': decision,
  };

  factory PublicDemoBonusState.fromJson(Map<String, dynamic> json) {
    Map<String, String> strings(Object? raw) {
      if (raw == null) return const {};
      if (raw is! Map) throw const FormatException('Invalid bonus map');
      final result = <String, String>{};
      for (final entry in raw.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String || value is! String) {
          throw const FormatException('Invalid bonus map entry');
        }
        result[key] = value;
      }
      return Map.unmodifiable(result);
    }

    final recordsRaw = json['records'];
    if (recordsRaw != null && recordsRaw is! Map) {
      throw const FormatException('Invalid bonus records');
    }
    final profit = json['periodProfit'];
    if (profit != null && profit is! int) {
      throw const FormatException('Invalid bonus periodProfit');
    }
    final month = json['decisionMonth'];
    if (month != null && month is! int) {
      throw const FormatException('Invalid bonus decisionMonth');
    }
    return PublicDemoBonusState(
      records: Map.unmodifiable({
        if (recordsRaw != null)
          for (final entry in (recordsRaw as Map).entries)
            entry.key as String: PublicDemoBonusRecord.fromJson(
              (entry.value as Map).cast<String, dynamic>(),
            ),
      }),
      periodProfit: (profit as int?) ?? 0,
      lastLevels: strings(json['lastLevels']),
      decisionMonth: month as int?,
      decision: strings(json['decision']),
    );
  }
}
