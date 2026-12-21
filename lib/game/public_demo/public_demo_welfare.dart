import 'public_demo_management_state.dart';
import 'public_demo_play_mode.dart';
import 'public_demo_rng.dart';

/// 福利厚生パッケージ3段階（Owner決定 2026-12-18）.
///
/// 会社の福利厚生を「基本・充実・手厚い」の3段階から選ぶ。上の段階ほど
/// 毎月のお金がかかるが、満足度が下がりにくく、応募が増える.
///
/// - 1年目は基本で固定。2年目以降、4月と10月にだけ段階を変えられる.
/// - 変えた月から新しい段階（その月の締めから新しい費用）.
/// - 段階を下げると、満足度が一時的に下がる（[cutDipPerStep]）.
/// - 費用は名簿のエンジニア1人あたり。締めで払う（AIの判断。PR本文に記載）.
enum PublicDemoWelfarePackage {
  /// 交通費・有給・慶弔見舞金。人件費に込み（追加0円）。効果なし.
  basic(1, '基本', '交通費・有給・慶弔見舞金', 0, 0, 0),

  /// 資格手当・研修補助・慶弔休暇・健康診断。1人月1.5万円.
  fulfilling(2, '充実', '資格手当・研修補助・慶弔休暇・健康診断', 15000, 10, 1),

  /// 社宅補助・社員旅行・家族手当。1人月4万円.
  generous(3, '手厚い', '社宅補助・社員旅行・家族手当', 40000, 20, 2);

  const PublicDemoWelfarePackage(
    this.level,
    this.label,
    this.contents,
    this.monthlyCostPerPerson,
    this.satisfactionFloorBonus,
    this.extraApplicants,
  );

  /// 段階（1〜3）.
  final int level;
  final String label;

  /// この段階で増える中身（下の段階の中身も含む）.
  final String contents;

  /// 1人あたりの月の費用（基本は人件費に込みで0円）.
  final int monthlyCostPerPerson;

  /// 満足度の下限に足す点（オフィスの下限に重ねる）.
  final int satisfactionFloorBonus;

  /// 求人を出したときに増える応募の人数.
  final int extraApplicants;

  /// 応募者の希望給与を下げる割合（％）.
  int get requestedSalaryCutPercent => this == generous ? 5 : 0;

  /// 退職予兆が半分になる.
  bool get halvesDepartureWarnings => this == generous;

  /// 画面に出す効果の一行（「満足度が下がりにくい（下限+10）・求人の応募が毎回+1人」）.
  String get effectLabel => switch (this) {
    basic => '効果なし',
    fulfilling => '満足度が下がりにくい（下限+10）・求人の応募が毎回+1人',
    generous => '満足度が下がりにくい（下限+20）・求人の応募が毎回+2人・応募者の希望給与−5%・退職の予兆が出る確率は半分',
  };

  static PublicDemoWelfarePackage? fromLevel(Object? level) =>
      values.where((package) => package.level == level).firstOrNull;
}

/// 福利厚生の状態の読み方（[PublicDemoManagementState.welfareChanges] から）.
class PublicDemoWelfare {
  const PublicDemoWelfare._();

  static const PublicDemoWelfarePackage initialPackage =
      PublicDemoWelfarePackage.basic;

  /// 段階を変えられる最初の年（1年目は基本で固定）.
  static const int firstChangeYear = 2;

  /// 段階を変えられる月（年の中の月。4月と10月）.
  static const Set<int> changeMonthsOfYear = {4, 10};

  /// 段階を1つ下げるごとの満足度の一時的な低下（AIの判断。PR本文に記載）。
  /// 下げた月と次の月はこの分、その次の月は半分、そのあとは元どおり.
  static const int cutDipPerStep = 8;

  /// 手厚いとき、退職予兆が出る見込み（％）.
  static const int generousWarningChancePercent = 50;

  /// [month] に段階を変えられる時期か（2年目以降の4月・10月）.
  static bool isChangeMonth(int month) =>
      PublicDemoCalendar.yearOf(month) >= firstChangeYear &&
      changeMonthsOfYear.contains(PublicDemoCalendar.monthOfYear(month));

  /// 次に段階を変えられる月（[month] が変えられる月ならその月）.
  static int nextChangeMonthFrom(int month) {
    var m = month;
    while (!isChangeMonth(m)) {
      m++;
    }
    return m;
  }

  /// [month] の段階（その月に変えていれば変えた後）.
  static PublicDemoWelfarePackage packageIn(
    PublicDemoManagementState management,
    int month,
  ) {
    var package = initialPackage;
    var latest = -1;
    for (final entry in management.welfareChanges.entries) {
      final changed = int.tryParse(entry.key);
      if (changed == null || changed > month || changed < latest) continue;
      final to = PublicDemoWelfarePackage.fromLevel(entry.value);
      if (to == null) continue;
      latest = changed;
      package = to;
    }
    return package;
  }

  /// [month] より前の段階.
  static PublicDemoWelfarePackage packageBefore(
    PublicDemoManagementState management,
    int month,
  ) => packageIn(management, month - 1);

  static bool changedIn(PublicDemoManagementState management, int month) =>
      management.welfareChanges.containsKey('$month');

  /// [month] の締めで払う福利厚生の費用（[headcount] はエンジニアの人数）.
  static int costFor(
    PublicDemoManagementState management,
    int month, {
    required int headcount,
  }) => packageIn(management, month).monthlyCostPerPerson * headcount;

  /// [month] の満足度の下限に足す点.
  static int floorBonusIn(PublicDemoManagementState management, int month) =>
      packageIn(management, month).satisfactionFloorBonus;

  /// 段階を下げたことによる、[month] の満足度の一時的な低下（0以上）.
  static int cutDipIn(PublicDemoManagementState management, int month) {
    var dip = 0;
    for (final (ago, share) in const [(0, 2), (1, 2), (2, 1)]) {
      final changed = month - ago;
      if (!changedIn(management, changed)) continue;
      final steps =
          packageBefore(management, changed).level -
          packageIn(management, changed).level;
      if (steps <= 0) continue;
      dip += steps * cutDipPerStep * share ~/ 2;
    }
    return dip;
  }

  /// 手厚いとき、満足度が下がった [engineerId] に今月の締めで退職予兆が
  /// 出るか（半分の見込み。(runSeed, 月, 人) で決まる）.
  static bool warningRaisedUnderGenerous({
    required int runSeed,
    required int month,
    required String engineerId,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.welfare,
        identifier: 'warning:$engineerId',
      ).nextInt(100) <
      generousWarningChancePercent;

  /// 手厚いときの希望給与の下げ幅（1万円単位に丸める。AIの判断）.
  static int requestedSalaryCut(
    int requestedMonthlySalary,
    PublicDemoWelfarePackage package,
  ) {
    final percent = package.requestedSalaryCutPercent;
    if (percent == 0) return 0;
    return (requestedMonthlySalary * percent / 100 / 10000).round() * 10000;
  }
}
