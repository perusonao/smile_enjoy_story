import 'public_demo_employee_traits.dart';
import 'public_demo_management_state.dart';
import 'public_demo_random_event.dart';
import 'public_demo_rng.dart';
import 'public_demo_state.dart';
import 'public_demo_welfare.dart';
import 'public_demo_workflow_state.dart';

/// 社員旅行の行き先（予算の3段階）.
///
/// 遠いほど高く、参加した人の満足度が大きく上がる。そのかわり参画中の人は
/// 客先との調整がつきにくくなり、行けない人が増える.
enum PublicDemoTripDestination {
  near('near', '近場の日帰り', '日帰りのバーベキューと観光', 20000, 4, 10, 1),
  onsen('onsen', '温泉の一泊', '温泉宿で一泊の宴会', 50000, 7, 0, 2),
  far('far', '遠方の二泊三日', '飛行機で行く二泊三日の旅', 100000, 11, -15, 3);

  const PublicDemoTripDestination(
    this.optionId,
    this.label,
    this.scene,
    this.costPerPerson,
    this.satisfaction,
    this.attendanceAdjust,
    this.missDip,
  );

  /// 判断シートの選択肢 id（セーブにも残る）.
  final String optionId;
  final String label;

  /// 判断シートの一文.
  final String scene;

  /// 参加者1人あたりの費用（円）.
  final int costPerPerson;

  /// 参加した人の満足度.
  final int satisfaction;

  /// 参画中の人の参加しやすさへの上乗せ（％。日帰りは調整が楽、遠方は難しい）.
  final int attendanceAdjust;

  /// 行きたかったのに行けなかった人の満足度の下がり幅（下がることがある）.
  final int missDip;

  static PublicDemoTripDestination? fromOptionId(Object? id) =>
      values.where((v) => v.optionId == id).firstOrNull;
}

/// 社員旅行の結果（誰が行き、誰の満足度がどう動き、いくらかかるか）.
class PublicDemoTripResult {
  const PublicDemoTripResult({
    required this.destination,
    this.attendees = const [],
    this.blocked = const [],
    this.satisfaction = const {},
    this.cost = 0,
    this.expecters = const [],
  });

  /// 行き先（やらないなら null）.
  final PublicDemoTripDestination? destination;

  /// 参加した人.
  final List<String> attendees;

  /// 客先との調整がつかず、行けなかった人.
  final List<String> blocked;

  /// 満足度の動き（社員id → 差）.
  final Map<String, int> satisfaction;

  /// 締めで払う費用（円。福利厚生『手厚い』の補助を引いたあと）.
  final int cost;

  /// やらないことで不満がたまった（期待していた）人.
  final List<String> expecters;
}

/// 社員旅行（年1回の判断イベント）.
///
/// 毎年11月に出る。行き先と予算を選ぶか、やらない。
/// - 費用は参加した人数ぶん. 福利厚生『手厚い』の会社は一部が補助される.
/// - 参画中の人は客先との調整がいる（客先との関係が良いほど通る）. 待機の人は
///   調整が要らない. 『手厚い』の会社は参加率が上がる.
/// - 行けなかった人は、満足度が少し下がることがある.
/// - やらない年が続くと、旅行を期待していた人の満足度が少し下がる.
///
/// 数値はAIの判断（PR本文に1000シードの比較を記録）.
class PublicDemoCompanyTrip {
  const PublicDemoCompanyTrip._();

  /// 出る月（年の中の月。11月＝紅葉の季節）.
  static const int monthOfYear = 11;

  /// 選択肢 id: やらない.
  static const String skipOptionId = 'skip';

  /// 費用のうち、福利厚生『手厚い』が出す割合（％）.
  static const int generousSubsidyPercent = 30;

  /// 参画中の人が行ける確率の土台（客先との関係別、％）.
  static int baseAttendancePercent(int relation) => relation >= 70
      ? 80
      : relation >= 50
      ? 60
      : 35;

  /// 『手厚い』の会社で上がる参加率（％ポイント）.
  static const int generousAttendanceBonus = 15;

  /// 行けなかった人の満足度が下がる見込み（％）.
  static const int missDipChancePercent = 50;

  /// やらないことで不満がたまる大きさ（1回目）と、やらない年が続くごとの上乗せ・上限.
  static const int skipPenaltyBase = 2;
  static const int skipPenaltyPerStreak = 1;
  static const int skipPenaltyMax = 4;

  static bool isTripMonth(int month) =>
      PublicDemoCalendar.monthOfYear(month) == monthOfYear;

  /// [month] の旅行の選択（選んでいない・見送りなら null）.
  static PublicDemoTripDestination? choiceIn(
    PublicDemoManagementState management,
    int month,
  ) {
    final event = management.randomEventFor(month);
    if (event == null || event.kind != PublicDemoRandomEventKind.companyTrip) {
      return null;
    }
    final choice = management.randomEventChoiceFor(month);
    return PublicDemoTripDestination.fromOptionId(choice?.split(':').first);
  }

  /// 旅行のあった年のうち、[month] より前の年の記録（古い順。やった＝行き先、
  /// やらなかった＝null）.
  static List<PublicDemoTripDestination?> historyBefore(
    PublicDemoManagementState management,
    int month,
  ) {
    final months = [
      for (final event in management.randomEvents.values)
        if (event.kind == PublicDemoRandomEventKind.companyTrip &&
            event.month < month)
          event.month,
    ]..sort();
    return [for (final m in months) choiceIn(management, m)];
  }

  /// 直前までに、やらない年が何年続いているか.
  static int skippedStreakBefore(
    PublicDemoManagementState management,
    int month,
  ) {
    var streak = 0;
    for (final past in historyBefore(management, month).reversed) {
      if (past != null) break;
      streak++;
    }
    return streak;
  }

  /// 前の旅行に行った人.
  static Set<String> attendeesOfLastTrip(
    PublicDemoManagementState management,
    int month,
  ) {
    final events = [
      for (final event in management.randomEvents.values)
        if (event.kind == PublicDemoRandomEventKind.companyTrip &&
            event.month < month &&
            choiceIn(management, event.month) != null)
          event,
    ]..sort((a, b) => a.month.compareTo(b.month));
    return events.isEmpty ? const {} : events.last.attendeeIds.toSet();
  }

  /// 旅行を期待している人. 前の旅行に行った人、社交的な人、そして福利厚生が
  /// 『手厚い』（社員旅行が載っている）会社の全員.
  static Set<String> expecters({
    required PublicDemoManagementState management,
    required int month,
    required Iterable<String> memberIds,
    required PublicDemoTraitBand Function(String id) sociabilityOf,
  }) {
    final generous =
        PublicDemoWelfare.packageIn(management, month) ==
        PublicDemoWelfarePackage.generous;
    final went = attendeesOfLastTrip(management, month);
    return {
      for (final id in memberIds)
        if (generous ||
            went.contains(id) ||
            sociabilityOf(id) == PublicDemoTraitBand.high)
          id,
    };
  }

  /// 旅行の結果. [destination] が null なら「やらない」.
  ///
  /// 人ごとの参加・不参加は (runSeed, 月, 人) で決まる。同じ状況なら同じ結果.
  static PublicDemoTripResult resolve({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required PublicDemoRandomEventInstance event,
    required PublicDemoTripDestination? destination,
    required PublicDemoTraitBand Function(String id) sociabilityOf,
  }) {
    final management = state.management;
    final month = event.month;
    final members = event.memberIds;
    if (destination == null) {
      final streak = skippedStreakBefore(management, month);
      final penalty = (skipPenaltyBase + skipPenaltyPerStreak * streak).clamp(
        skipPenaltyBase,
        skipPenaltyMax,
      );
      final expecting = expecters(
        management: management,
        month: month,
        memberIds: members,
        sociabilityOf: sociabilityOf,
      );
      return PublicDemoTripResult(
        destination: null,
        expecters: [
          for (final id in members)
            if (expecting.contains(id)) id,
        ],
        satisfaction: {for (final id in expecting) id: -penalty},
      );
    }
    final working = workflow.assignedEngineerIds(month: month).toSet();
    final generous =
        PublicDemoWelfare.packageIn(management, month) ==
        PublicDemoWelfarePackage.generous;
    final attendees = <String>[];
    final blocked = <String>[];
    final satisfaction = <String, int>{};
    for (final id in members) {
      if (!working.contains(id) || _coordinated(
        state: state,
        workflow: workflow,
        month: month,
        id: id,
        destination: destination,
        generous: generous,
      )) {
        attendees.add(id);
        satisfaction[id] = destination.satisfaction;
      } else {
        blocked.add(id);
        if (_missDipRolls(state.runSeed, month, id)) {
          satisfaction[id] = -destination.missDip;
        }
      }
    }
    final gross = destination.costPerPerson * attendees.length;
    final cost = generous ? gross * (100 - generousSubsidyPercent) ~/ 100 : gross;
    return PublicDemoTripResult(
      destination: destination,
      attendees: attendees,
      blocked: blocked,
      satisfaction: satisfaction,
      cost: cost,
    );
  }

  static bool _coordinated({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required int month,
    required String id,
    required PublicDemoTripDestination destination,
    required bool generous,
  }) {
    final relation =
        workflow.assignments
            .where((a) => a.engineerId == id)
            .firstOrNull
            ?.clientRelation ??
        50;
    final percent =
        (baseAttendancePercent(relation) +
                destination.attendanceAdjust +
                (generous ? generousAttendanceBonus : 0))
            .clamp(5, 95);
    return PublicDemoRng.random(
          runSeed: state.runSeed,
          month: month,
          namespace: PublicDemoRngNamespace.randomEvent,
          identifier: 'trip:attend:$id',
        ).nextInt(100) <
        percent;
  }

  static bool _missDipRolls(int runSeed, int month, String id) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.randomEvent,
        identifier: 'trip:miss:$id',
      ).nextInt(100) <
      missDipChancePercent;
}

/// 旅先でこぼれる本音と私生活の話（1人1行）.
class PublicDemoTripTalk {
  const PublicDemoTripTalk._();

  /// 満足度・状況から話の種類を決め、同じ種類の中から(シード, 人)で選ぶ.
  static String lineFor({
    required int runSeed,
    required int month,
    required String engineerId,
    required int satisfaction,
    required bool warned,
    required bool highAmbition,
    required PublicDemoTripDestination destination,
  }) {
    final pool = warned
        ? _warned
        : satisfaction < 35
        ? _low
        : destination == PublicDemoTripDestination.far && satisfaction >= 50
        ? _privateFar
        : satisfaction >= 70
        ? _privateHigh
        : highAmbition
        ? _ambitious
        : _middle;
    return pool[PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.milestones,
      identifier: 'trip:$engineerId',
    ).nextInt(pool.length)];
  }

  static const List<String> _privateHigh = [
    '実は来年、結婚しようと思ってるんです。まだ内緒ですよ。',
    '最近、子どもと旅行に行く約束をしたんです。今日の下見になりました。',
    '地元の母に、いい会社だよって電話で話しました。',
  ];
  static const List<String> _privateFar = [
    '休みの日は、ひとりでキャンプに行くのが趣味なんです。',
    '実家の両親に、こういう旅をプレゼントしたくなりました。',
    'いつか家を買うのが夢で。この会社なら頑張れそうです。',
  ];
  static const List<String> _middle = [
    '普段しゃべらない人と話せて、楽しかったです。',
    'お風呂のあとのビール、最高でした。',
    '来年も、また行けるといいですね。',
  ];
  static const List<String> _ambitious = [
    '旅先でも、次の資格のことを考えてしまいます。',
    'みんなの現場の話、勉強になりました。',
    '来年は、もう少し大きな案件に挑戦します。',
  ];
  static const List<String> _low = [
    '楽しいんですが…帰ったらまた仕事かと思うと、少し。',
    '本音を言うと、このままでいいのか迷ってます。',
    '転職の話が、頭をよぎる夜もあります。',
  ];
  static const List<String> _warned = [
    '実は…辞めるかどうか、まだ迷っています。',
    'この会社が嫌なわけじゃないんです。ただ、少し疲れました。',
    '社長、あとで少し話を聞いてもらえますか。',
  ];
}
