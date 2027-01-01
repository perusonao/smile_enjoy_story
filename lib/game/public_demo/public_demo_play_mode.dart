/// 製品版3モード（Owner決定 2026-12-18）: 年をまたいで遊ぶための暦と、
/// 遊び方（モード）.
///
/// 内部の月は1年目の4月=4 … 3月=15 のまま数え続ける（2年目の4月=16、
/// 3年目の4月=28 …）. こうすると1年目だけの決まり（4〜7月の立ち上げ、
/// 夏の賞与、創業融資）は今の数字のまま一度きりで終わり、案件 id や乱数の
/// 流れも年ごとに別になる. 季節で決まる仕組み（採用の時期、季節の出来事）
/// は [PublicDemoCalendar.monthOfYear] で暦の月に直して読む.
library;

/// 年をまたぐ内部月の読み方.
class PublicDemoCalendar {
  const PublicDemoCalendar._();

  /// 1年目の4月.
  static const int firstMonth = 4;

  /// 1年目の3月（年度の最後の月）.
  static const int firstYearLastMonth = 15;

  static const int monthsPerYear = 12;

  /// 何年目か（1始まり）.
  static int yearOf(int month) =>
      month < firstMonth ? 1 : (month - firstMonth) ~/ monthsPerYear + 1;

  /// その年の中での月（4〜15. 1年目の数え方に直したもの）.
  static int monthOfYear(int month) => month < firstMonth
      ? month
      : (month - firstMonth) % monthsPerYear + firstMonth;

  /// 暦の月（1〜12）.
  static int calendarMonth(int month) {
    final inYear = monthOfYear(month);
    return inYear > 12 ? inYear - 12 : inYear;
  }

  /// [year] 年目の [inYear]（4〜15）の内部月.
  static int monthFor({required int year, required int inYear}) =>
      inYear + monthsPerYear * (year - 1);

  /// [month] を含む年度の3月.
  static int fiscalYearEndOf(int month) =>
      monthFor(year: yearOf(month), inYear: firstYearLastMonth);

  /// [month] が年度の3月か.
  static bool isFiscalYearEnd(int month) =>
      monthOfYear(month) == firstYearLastMonth;

  /// [year] 年目の3月.
  static int lastMonthOfYear(int year) =>
      monthFor(year: year, inYear: firstYearLastMonth);
}

/// 遊び方の種類.
enum PublicDemoPlayModeKind {
  /// 1年目の体験版（今までと同じ. 古いセーブもこれ）.
  trial,

  /// 年数を決める（1〜3年）.
  fixedYears,

  /// 目的達成（企業価値の目標に届いたら終わり）.
  goal,

  /// 破産まで（破産するまで続く）.
  untilBankruptcy,
}

/// 目的達成モードの目標（Owner決定 2026-12-18. 2026-12-29 に称号の線と同じく
/// 一律300万円下げた）.
enum PublicDemoGoalLevel {
  entry('入門', 22000000),
  main('本命', 27000000),
  challenge('挑戦', 37000000);

  const PublicDemoGoalLevel(this.label, this.targetValue);

  final String label;

  /// 届けば達成になる企業価値（円）.
  final int targetValue;

  static PublicDemoGoalLevel? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 遊び方. [PublicDemoState.playMode] に持つ.
class PublicDemoPlayMode {
  const PublicDemoPlayMode._({
    required this.kind,
    required this.years,
    required this.goal,
    required this.runEndMonth,
    this.yearValues = const [],
    this.yearStartCashes = const [],
    this.yearStartHires = const [],
  });

  /// 1年目の体験版. 3月で終わる.
  static const PublicDemoPlayMode trial = PublicDemoPlayMode._(
    kind: PublicDemoPlayModeKind.trial,
    years: 1,
    goal: null,
    runEndMonth: PublicDemoCalendar.firstYearLastMonth,
  );

  /// [体験版1年制限] 切り替え箇所はここ（1か所）. 関係する分岐の一覧は
  /// `docs/TRIAL_BUILD_SWITCHES.md`.
  ///
  /// リリース時に体験版を1年制限へ切り替えるためのフラグ（Owner決定 2026-12-21）.
  ///
  /// - `true`（テスト版・既定）: 公開版（体験版）でも年度末から次期へ進み続けられ、
  ///   最大3年の上限も外して5年・10年以上までテストプレイできる。
  /// - `false`（リリース時: `--dart-define=SES_TRIAL_UNLIMITED_YEARS=false` または
  ///   この定数の `defaultValue` を `false` に変更）: 体験版（[PublicDemoPlayModeKind.trial]）は
  ///   1年目の年度末で終了し、2年目へ進めない。
  static const bool trialUnlimitedYears = bool.fromEnvironment(
    'SES_TRIAL_UNLIMITED_YEARS',
    defaultValue: true,
  );

  /// テスト用の上書き（null なら [trialUnlimitedYears] を使う）.
  static bool? trialUnlimitedYearsForTesting;

  static bool get isTrialUnlimitedYears =>
      trialUnlimitedYearsForTesting ?? trialUnlimitedYears;

  /// 年数を決めるモードで選べる年数（製品版のモード選択画面の3ボタン）.
  static const List<int> fixedYearChoices = [1, 2, 3];

  /// 仕様外の決定: 目的達成モードは5年目の3月まで. 届かなければ未達で終わる.
  static const int goalMaxYears = 5;

  /// 仕様外の決定: 破産までモードも10年目の3月で打ち切る（終わらない
  /// プレイを防ぐ）.
  static const int untilBankruptcyMaxYears = 10;

  factory PublicDemoPlayMode.fixedYears(int years) {
    final clamped = years < 1 ? 1 : years;
    return PublicDemoPlayMode._(
      kind: PublicDemoPlayModeKind.fixedYears,
      years: clamped,
      goal: null,
      runEndMonth: PublicDemoCalendar.lastMonthOfYear(clamped),
    );
  }

  factory PublicDemoPlayMode.goal(PublicDemoGoalLevel level) =>
      PublicDemoPlayMode._(
        kind: PublicDemoPlayModeKind.goal,
        years: goalMaxYears,
        goal: level,
        runEndMonth: PublicDemoCalendar.lastMonthOfYear(goalMaxYears),
      );

  factory PublicDemoPlayMode.untilBankruptcy() => PublicDemoPlayMode._(
    kind: PublicDemoPlayModeKind.untilBankruptcy,
    years: untilBankruptcyMaxYears,
    goal: null,
    runEndMonth: PublicDemoCalendar.lastMonthOfYear(untilBankruptcyMaxYears),
  );

  final PublicDemoPlayModeKind kind;

  /// 遊ぶ年数（目的達成・破産までは上限の年数）.
  final int years;

  /// 目的達成モードの目標. それ以外は null.
  final PublicDemoGoalLevel? goal;

  /// このプレイの最後の月（この月の締めで終わる）. 目的達成モードで目標に
  /// 届いた年は、その年の3月に縮む（[endingAt]）.
  final int runEndMonth;

  /// 締め終えた年ごとの企業価値（1年目から順に）. 年の変わり目の結果と
  /// 最後の結果に使う.
  final List<int> yearValues;

  /// 2年目以降の、各年の初め（4月）の現金と、そこまでの採用数（1年目から順に.
  /// 1年目は入らない＝創業時の値）. 年度結果の「期首→期末」に使う.
  final List<int> yearStartCashes;
  final List<int> yearStartHires;

  /// [year] 年目の期首の現金（記録がなければ null）.
  int? startCashOf(int year) => year >= 2 && year - 2 < yearStartCashes.length
      ? yearStartCashes[year - 2]
      : null;

  /// [year] 年目の期首までの採用数（記録がなければ null）.
  int? startHiresOf(int year) => year >= 2 && year - 2 < yearStartHires.length
      ? yearStartHires[year - 2]
      : null;

  bool get isTrial => kind == PublicDemoPlayModeKind.trial;

  /// 製品版のモード（体験版以外）.
  bool get isProduct => !isTrial;

  bool get isUntilBankruptcy => kind == PublicDemoPlayModeKind.untilBankruptcy;

  bool get isGoal => kind == PublicDemoPlayModeKind.goal;

  /// 最後の年.
  int get lastYear => PublicDemoCalendar.yearOf(runEndMonth);

  /// [month] の締めでプレイが終わるか.
  bool endsAt(int month) => month >= runEndMonth;

  /// [month]（年度の3月）で終わるプレイ.
  PublicDemoPlayMode endingAt(int month) => PublicDemoPlayMode._(
    kind: kind,
    years: years,
    goal: goal,
    runEndMonth: month,
    yearValues: yearValues,
    yearStartCashes: yearStartCashes,
    yearStartHires: yearStartHires,
  );

  /// 年度の終わりで「次の年へ進める」遊び方か.
  ///
  /// - テスト版（[isTrialUnlimitedYears] == true）: 体験版・年数モードとも
  ///   年数上限なしで年度末から次期へ進み続けられる（5年・10年までテスト可）.
  /// - リリース時（[isTrialUnlimitedYears] == false）: 体験版は1年目の年度末で
  ///   終了し、年数モードのみ [fixedYearChoices.last] まで継続可能.
  /// 目的達成・破産までは、もともと続けて遊ぶので対象外.
  // [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
  bool get canContinueAfterYearEnd => isTrialUnlimitedYears
      ? (kind == PublicDemoPlayModeKind.trial ||
            kind == PublicDemoPlayModeKind.fixedYears)
      : (kind == PublicDemoPlayModeKind.fixedYears &&
            lastYear < fixedYearChoices.last);

  /// 年度の終わりから、もう1年続けるモード（年ごとの記録を引き継ぐ）.
  /// [year] 年目の企業価値 [value] を残し、次の年の期首の現金と採用数を記録する.
  PublicDemoPlayMode continuedFrom({
    required int year,
    required int value,
    required int startCash,
    required int startHires,
  }) {
    final next = PublicDemoPlayMode.fixedYears(lastYear + 1);
    final withValue = withYearValue(year, value);
    return PublicDemoPlayMode._(
      kind: next.kind,
      years: next.years,
      goal: null,
      runEndMonth: next.runEndMonth,
      yearValues: withValue.yearValues,
      yearStartCashes: [...yearStartCashes, startCash],
      yearStartHires: [...yearStartHires, startHires],
    );
  }

  /// [year] 年目（2以上）の期首の現金と採用数を残したもの（年をまたいで自動で
  /// 続くモード用. 「N年目へ進む」を押すモードは [continuedFrom] が残す）.
  /// すでにあれば上書き（緊急融資のあとなど、作り直しても同じ結果になる）.
  /// Owner決定 2026-12-21: 3年目以降の年度結果で、期首が創業時の現金のまま・
  /// 採用が累計のままになり、数字が食い違っていた.
  PublicDemoPlayMode withYearStart({
    required int year,
    required int cash,
    required int hires,
  }) {
    final index = year - 2;
    if (index < 0) return this;
    List<int> put(List<int> list, int value) {
      if (index > list.length) return list;
      final out = [...list];
      if (index < out.length) {
        out[index] = value;
      } else {
        out.add(value);
      }
      return out;
    }

    return PublicDemoPlayMode._(
      kind: kind,
      years: years,
      goal: goal,
      runEndMonth: runEndMonth,
      yearValues: yearValues,
      yearStartCashes: put(yearStartCashes, cash),
      yearStartHires: put(yearStartHires, hires),
    );
  }

  /// 締め終えた年の企業価値を足したもの.
  PublicDemoPlayMode withYearValue(int year, int value) => PublicDemoPlayMode._(
    kind: kind,
    years: years,
    goal: goal,
    runEndMonth: runEndMonth,
    yearValues: [
      for (var i = 0; i < year - 1; i++)
        i < yearValues.length ? yearValues[i] : 0,
      value,
    ],
    yearStartCashes: yearStartCashes,
    yearStartHires: yearStartHires,
  );

  /// 同じ遊び方で新しい期を始めるときの、まっさらなモード（年ごとの記録と、
  /// 目標達成で縮んだ最後の月を戻す）.
  PublicDemoPlayMode get freshRun => switch (kind) {
    PublicDemoPlayModeKind.trial => trial,
    PublicDemoPlayModeKind.fixedYears => PublicDemoPlayMode.fixedYears(years),
    PublicDemoPlayModeKind.goal => PublicDemoPlayMode.goal(goal!),
    PublicDemoPlayModeKind.untilBankruptcy =>
      PublicDemoPlayMode.untilBankruptcy(),
  };

  /// 画面に出すモード名.
  String get label => switch (kind) {
    PublicDemoPlayModeKind.trial => '1年目',
    PublicDemoPlayModeKind.fixedYears => '$years年プレイ',
    PublicDemoPlayModeKind.goal =>
      '目的達成（${goal!.label} ${goal!.targetValue ~/ 10000}万円）',
    PublicDemoPlayModeKind.untilBankruptcy => '破産まで',
  };

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'years': years,
    if (goal != null) 'goal': goal!.name,
    'runEndMonth': runEndMonth,
    if (yearValues.isNotEmpty) 'yearValues': yearValues,
    if (yearStartCashes.isNotEmpty) 'yearStartCashes': yearStartCashes,
    if (yearStartHires.isNotEmpty) 'yearStartHires': yearStartHires,
  };

  static List<int> _intList(Object? raw) => raw is List
      ? List.unmodifiable([
          for (final value in raw)
            if (value is int) value,
        ])
      : const <int>[];

  /// 古いセーブ（モードがない）は体験版.
  static PublicDemoPlayMode fromJson(Object? raw) {
    if (raw is! Map) return trial;
    final kind = PublicDemoPlayModeKind.values
        .where((value) => value.name == raw['kind'])
        .firstOrNull;
    if (kind == null || kind == PublicDemoPlayModeKind.trial) return trial;
    final years = raw['years'] is int ? raw['years'] as int : 1;
    final end = raw['runEndMonth'];
    final values = raw['yearValues'] is List
        ? [
            for (final value in raw['yearValues'] as List)
              if (value is int) value,
          ]
        : const <int>[];
    final base = switch (kind) {
      PublicDemoPlayModeKind.trial => trial,
      PublicDemoPlayModeKind.fixedYears => PublicDemoPlayMode.fixedYears(years),
      PublicDemoPlayModeKind.goal => PublicDemoPlayMode.goal(
        PublicDemoGoalLevel.fromName(raw['goal']) ?? PublicDemoGoalLevel.main,
      ),
      PublicDemoPlayModeKind.untilBankruptcy =>
        PublicDemoPlayMode.untilBankruptcy(),
    };
    return PublicDemoPlayMode._(
      kind: base.kind,
      years: base.years,
      goal: base.goal,
      runEndMonth:
          end is int &&
              end >= PublicDemoCalendar.firstYearLastMonth &&
              end <= base.runEndMonth &&
              PublicDemoCalendar.isFiscalYearEnd(end)
          ? end
          : base.runEndMonth,
      yearValues: List.unmodifiable(values),
      yearStartCashes: _intList(raw['yearStartCashes']),
      yearStartHires: _intList(raw['yearStartHires']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PublicDemoPlayMode &&
      other.kind == kind &&
      other.years == years &&
      other.goal == goal &&
      other.runEndMonth == runEndMonth &&
      _sameValues(other.yearValues, yearValues) &&
      _sameValues(other.yearStartCashes, yearStartCashes) &&
      _sameValues(other.yearStartHires, yearStartHires);

  static bool _sameValues(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    kind,
    years,
    goal,
    runEndMonth,
    Object.hashAll(yearValues),
    Object.hashAll(yearStartCashes),
    Object.hashAll(yearStartHires),
  );
}
