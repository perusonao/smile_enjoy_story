import '../../domain/models/remote_policy.dart';
import 'public_demo_contract.dart';
import 'public_demo_employee_traits.dart';
import 'public_demo_project_generator.dart';
import 'public_demo_rng.dart';
import 'public_demo_satisfaction.dart';

/// 帰社日（Owner決定 2026-12-17）.
///
/// 毎月「強制／任意／オンライン併用／廃止」の4択。決めなかった月は前の月の
/// 方針がそのまま続く。一度も決めていなければ帰社日はまだ開かず、何も
/// 起きない（前のセーブ・これまでの検証と同じ）.
///
/// - 強制: 全員が来る。全員の満足度が下がるが、パラメータが分かる.
///   リモート案件の人ほど不満が大きく、強制が続くほど不満が大きくなる.
/// - 任意: 来たい人だけ来て、来た人の満足度が少し上がる.
/// - オンライン併用: 強制の効果も不満も半分.
/// - 廃止: 何も起きないが、待機中の人の不満がたまりやすい.
///
/// 交通費・会場費は来た人の数だけ、その月の締めで払う.
enum PublicDemoReturnDayPolicy {
  forced('強制'),
  voluntary('任意'),
  onlineHybrid('オンライン併用'),
  abolished('廃止');

  const PublicDemoReturnDayPolicy(this.label);

  final String label;

  static PublicDemoReturnDayPolicy? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 帰社日のやること（Owner決定 2026-12-20）. 決め方（強制／任意／オンライン
/// 併用）を選んだ月に、1つだけ選ぶ（廃止の月は選ばない）. 効果と費用は
/// 月ごとの選択で、同じものが毎月いちばんよいとは限らない.
enum PublicDemoReturnDayActivity {
  introduction('新入社員の紹介'),
  fieldShare('現場情報の共有'),
  meeting('社内会議'),
  presentation('社内発表'),
  party('親睦会'),
  farewell('退職者挨拶');

  const PublicDemoReturnDayActivity(this.label);

  final String label;

  static PublicDemoReturnDayActivity? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;

  /// 新入社員の紹介: 新人の満足度（定着）.
  static const int introductionDelta = 2;

  /// 現場情報の共有: 来た現場の客先担当者との関係（帰社日の分に上乗せ）.
  static const int fieldShareRelationGain = 2;

  /// 現場情報の共有: 来た人が、ほかの人の現場の分野を学ぶ経験月数.
  static const int fieldShareExperienceMonths = 2;

  /// 社内会議: 来た人の満足度（制度への不満が解ける）.
  static const int meetingDelta = 2;

  /// 社内会議が効くのは、満足度がこれ未満の人だけ.
  static const int meetingBelow = 60;

  /// 社内発表: 発表者が自分の分野でつける経験月数.
  static const int presentationExperienceMonths = 2;

  /// 親睦会: 来た人の満足度.
  static const int partyDelta = 2;

  /// 親睦会: 来た人1人あたりの費用.
  static const int partyCostPerAttendee = 20000;

  /// 退職者挨拶: 残る人の満足度（挨拶なしで去ると同じだけ下がる）.
  static const int farewellDelta = 1;
}

/// 案件の勤務形態（出社／ハイブリッド／リモート）. 案件の
/// [RemotePolicy] をそのまま使う（セーブには増えない）.
enum PublicDemoWorkStyle {
  onsite('出社'),
  hybrid('ハイブリッド'),
  remote('リモート');

  const PublicDemoWorkStyle(this.label);

  final String label;

  static PublicDemoWorkStyle of(RemotePolicy policy) => switch (policy) {
    RemotePolicy.onsite => onsite,
    RemotePolicy.hybrid => hybrid,
    RemotePolicy.remote => remote,
  };

  /// 案件 [projectId] の勤務形態（作れない id なら null）.
  static PublicDemoWorkStyle? ofProject({
    required int runSeed,
    required String projectId,
  }) {
    final candidate = PublicDemoSeededProjectGenerator.regenerate(
      runSeed: runSeed,
      projectId: projectId,
    );
    return candidate == null ? null : of(candidate.project.remotePolicy);
  }
}

/// 案件面談の形式（リモート案件はオンライン、出社案件は対面、ハイブリッド
/// 案件は案件ごとにどちらか）.
enum PublicDemoInterviewFormat {
  online('オンライン面談'),
  inPerson('対面面談');

  const PublicDemoInterviewFormat(this.label);

  final String label;

  /// 「オンライン」「対面」.
  String get shortLabel => switch (this) {
    online => 'オンライン',
    inPerson => '対面',
  };

  static PublicDemoInterviewFormat forStyle(
    PublicDemoWorkStyle style, {
    required int runSeed,
    required String projectId,
  }) => switch (style) {
    PublicDemoWorkStyle.remote => online,
    PublicDemoWorkStyle.onsite => inPerson,
    PublicDemoWorkStyle.hybrid =>
      PublicDemoRng.random(
                runSeed: runSeed,
                month: 0,
                namespace: PublicDemoRngNamespace.clientBook,
                identifier: 'interview-format:$projectId',
              ).nextInt(2) ==
              0
          ? online
          : inPerson,
  };

  /// 案件 [projectId] の面談の形式（作れない id なら対面）.
  static PublicDemoInterviewFormat forProject({
    required int runSeed,
    required String projectId,
  }) {
    final style = PublicDemoWorkStyle.ofProject(
      runSeed: runSeed,
      projectId: projectId,
    );
    return style == null
        ? inPerson
        : forStyle(style, runSeed: runSeed, projectId: projectId);
  }

  // 同席の効き方（上位会社面談だけ）.

  /// オンライン: 社長の補足が伝わりにくい（補足1回ごとに下がる）.
  static const int onlineSupportPenalty = 3;

  /// 対面: 社長の補足が表情ごと伝わる（補足1回ごとに上がる）.
  static const int inPersonSupportBonus = 2;

  /// 対面で本人だけで受けると、表情が伝わる: 社交性が高い人は上がり、
  /// 低い人は下がる.
  static const int inPersonAloneSociability = 3;

  /// 同席したときの、補足1回の効き方.
  int get supportEffect => switch (this) {
    online => -onlineSupportPenalty,
    inPerson => inPersonSupportBonus,
  };

  /// 本人だけで受けるときの、見込みの増減.
  int aloneAdjustment(PublicDemoTraitBand sociability) =>
      switch ((this, sociability)) {
        (inPerson, PublicDemoTraitBand.high) => inPersonAloneSociability,
        (inPerson, PublicDemoTraitBand.low) => -inPersonAloneSociability,
        _ => 0,
      };

  /// 同席シート・面談画面の1行.
  String get attendNote => switch (this) {
    online => '画面越しなので、社長の補足が伝わりにくい',
    inPerson => '顔を合わせるので、表情や補足が伝わりやすい',
  };
}

/// 帰社日でのその人の立場.
enum PublicDemoReturnDayRole {
  onsite,
  hybrid,
  remote,

  /// 待機・研修中（案件に出ていない）.
  waiting;

  static PublicDemoReturnDayRole ofStyle(PublicDemoWorkStyle style) =>
      switch (style) {
        PublicDemoWorkStyle.onsite => onsite,
        PublicDemoWorkStyle.hybrid => hybrid,
        PublicDemoWorkStyle.remote => remote,
      };

  String get label => switch (this) {
    onsite => '出社',
    hybrid => 'ハイブリッド',
    remote => 'リモート',
    waiting => '待機',
  };
}

/// 1人分の帰社日の見込み（または結果）.
class PublicDemoReturnDayPerson {
  const PublicDemoReturnDayPerson({
    required this.engineerId,
    required this.role,
    required this.attends,
    required this.satisfactionDelta,
    required this.revealChance,
  });

  final String engineerId;
  final PublicDemoReturnDayRole role;

  /// 会社に来る（オンライン併用ではつないだ人も数える）.
  final bool attends;

  /// 締めで動く満足度.
  final int satisfactionDelta;

  /// パラメータが1つ分かる見込み（%）.
  final int revealChance;
}

class PublicDemoReturnDay {
  const PublicDemoReturnDay._();

  /// 帰社日がある月（満足度が動き出す月から、年度の最終月の前まで）.
  /// 製品版3モード: [runEndMonth] はプレイの最後の月（体験版は3月）.
  static bool activeIn(
    int month, {
    int runEndMonth = PublicDemoContract.fiscalYearLastMonth,
  }) =>
      month >= PublicDemoSatisfaction.firstEffectiveMonth &&
      month < runEndMonth;

  /// 交通費・会場費（会社に来た人1人あたり）.
  static const int costPerAttendee = 5000;

  /// オンライン併用の配信費（参加した人1人あたり）.
  static const int onlineCostPerAttendee = 2000;

  /// 任意で来た人の満足度.
  static const int voluntaryAttendDelta = 1;

  /// 強制のときの満足度（立場ごと）.
  static int forcedDeltaFor(PublicDemoReturnDayRole role) => switch (role) {
    PublicDemoReturnDayRole.onsite => -1,
    PublicDemoReturnDayRole.hybrid => -2,
    PublicDemoReturnDayRole.remote => -3,
    PublicDemoReturnDayRole.waiting => -1,
  };

  /// 強制が続いた月ごとに、さらに下がる分（[maxStreak] か月分まで）.
  static const int forcedStreakPenalty = 1;

  static const int maxStreak = 2;

  /// 我慢が苦手な人は、強制でさらに下がる.
  static const int lowPatiencePenalty = 1;

  /// 廃止の月の、待機中の人の満足度.
  static const int abolishedWaitingDelta = -2;

  /// 強制で、来た人のパラメータが1つ分かる見込み（%）.
  /// 2026-12-21: 参加形態の差を緩める（強制100/任意0 → 75/25）.
  static const int forcedRevealChance = 75;

  /// オンライン併用.
  static const int onlineRevealChance = 40;

  /// 任意で来た人.
  static const int voluntaryRevealChance = 25;

  /// 帰社日で分かるパラメータ（分かっていない最初の1つ）.
  static const List<PublicDemoTrait> revealOrder = [
    PublicDemoTrait.sociability,
    PublicDemoTrait.patience,
    PublicDemoTrait.ambition,
    PublicDemoTrait.proposal,
  ];

  /// [policy] の月に [role] の人が来るか（任意なら本人次第）.
  static bool attends(
    PublicDemoReturnDayPolicy policy,
    PublicDemoReturnDayRole role,
    PublicDemoTraitBand sociability,
  ) => switch (policy) {
    PublicDemoReturnDayPolicy.forced ||
    PublicDemoReturnDayPolicy.onlineHybrid => true,
    PublicDemoReturnDayPolicy.abolished => false,
    PublicDemoReturnDayPolicy.voluntary => switch (role) {
      PublicDemoReturnDayRole.onsite || PublicDemoReturnDayRole.waiting => true,
      PublicDemoReturnDayRole.hybrid => sociability != PublicDemoTraitBand.low,
      PublicDemoReturnDayRole.remote => sociability == PublicDemoTraitBand.high,
    },
  };

  /// [policy] の月の、1人分の見込み. [forcedStreak] はこの月の前に強制
  /// （オンライン併用は半分と数える）が続いた月の数.
  static PublicDemoReturnDayPerson personFor({
    required String engineerId,
    required PublicDemoReturnDayPolicy policy,
    required PublicDemoReturnDayRole role,
    required PublicDemoEmployeeTraits traits,
    required int forcedStreak,
  }) {
    final sociability = traits.bandOf(PublicDemoTrait.sociability);
    final lowPatience =
        traits.bandOf(PublicDemoTrait.patience) == PublicDemoTraitBand.low;
    final streak = forcedStreak.clamp(0, maxStreak);
    final come = attends(policy, role, sociability);
    final delta = switch (policy) {
      PublicDemoReturnDayPolicy.forced =>
        forcedDeltaFor(role) -
            forcedStreakPenalty * streak -
            (lowPatience ? lowPatiencePenalty : 0),
      PublicDemoReturnDayPolicy.onlineHybrid =>
        // 効果も不満も半分（0 に向けて丸める）.
        (forcedDeltaFor(role) ~/ 2) - streak ~/ 2,
      PublicDemoReturnDayPolicy.voluntary => come ? voluntaryAttendDelta : 0,
      PublicDemoReturnDayPolicy.abolished =>
        role == PublicDemoReturnDayRole.waiting ? abolishedWaitingDelta : 0,
    };
    return PublicDemoReturnDayPerson(
      engineerId: engineerId,
      role: role,
      attends: come,
      satisfactionDelta: delta,
      revealChance: switch (policy) {
        PublicDemoReturnDayPolicy.forced => forcedRevealChance,
        PublicDemoReturnDayPolicy.onlineHybrid => onlineRevealChance,
        PublicDemoReturnDayPolicy.voluntary =>
          come ? voluntaryRevealChance : 0,
        PublicDemoReturnDayPolicy.abolished => 0,
      },
    );
  }

  /// [policy] の月に払うお金（[attendees] 人）.
  static int costFor(PublicDemoReturnDayPolicy policy, int attendees) =>
      switch (policy) {
        PublicDemoReturnDayPolicy.forced ||
        PublicDemoReturnDayPolicy.voluntary => costPerAttendee * attendees,
        PublicDemoReturnDayPolicy.onlineHybrid =>
          onlineCostPerAttendee * attendees,
        PublicDemoReturnDayPolicy.abolished => 0,
      };
}
