import 'public_demo_assignment.dart';
import 'public_demo_hiyori.dart';
import 'public_demo_management_state.dart';
import 'public_demo_office.dart';
import 'public_demo_organization_effects.dart';
import 'public_demo_position.dart';
import 'public_demo_price_tier.dart';
import 'public_demo_salary.dart';
import 'public_demo_sales_rep.dart';
import 'public_demo_state.dart';
import 'public_demo_welfare.dart';
import 'public_demo_work_style.dart';
import 'public_demo_workflow_state.dart';

/// 再設計 第2段階「判断の密度」: 参画者満足度.
///
/// Stage 1 left 士気・信頼 as decoration: a founder's morale never moved and
/// a hire's only moved on a raise. Stage 2 makes satisfaction a live value
/// every month-end close moves ([monthlyDeltaFor]) and that decides three
/// things: growth speed (the growth engine's morale), whether a client
/// renews ([PublicDemoContract]), and whether the engineer leaves (退職予兆 →
/// 2か月の猶予 → 退職, [warningThreshold]/[departureThreshold]).
///
/// Satisfaction = base + [PublicDemoManagementState.satisfactionDeltas].
/// The base is what stage 1 already had: a founder's interview-profile
/// morale plus their follow-up mental change, a hire's joining morale
/// (which a raise decision still moves).
class PublicDemoSatisfaction {
  const PublicDemoSatisfaction._();

  /// A close that leaves satisfaction below this raises a departure warning.
  static const int warningThreshold = 30;

  /// Two months after the warning, the engineer leaves unless satisfaction
  /// is back to at least this.
  static const int departureThreshold = 35;

  /// Months between the warning and the decision (Owner決定: 予兆から2か月).
  static const int graceMonths = 2;

  /// At most this many departures in the first fiscal year (Owner決定).
  static const int maxDeparturesPerYear = 1;

  /// 製品版3モード: 退職の上限は年度ごと。「破産まで」は2年目から上限なし
  /// （調整3）.
  static bool departureCapReached({
    required PublicDemoState state,
    required List<PublicDemoDeparture> departures,
    required int month,
  }) {
    final year = PublicDemoCalendar.yearOf(month);
    if (state.playMode.isUntilBankruptcy && year >= 2) return false;
    return departures
            .where(
              (d) =>
                  !d.isRetirement && PublicDemoCalendar.yearOf(d.month) == year,
            )
            .length >=
        maxDeparturesPerYear;
  }

  /// First month whose close moves satisfaction (April is the founding
  /// month: nobody has a contract yet, so idling is expected).
  static const int firstEffectiveMonth = 5;

  // Monthly deltas (資料「満足度の変動」).
  static const int assignedFitDelta = 0;
  static const int waitingDelta = -6;

  /// Idle months hurt less for someone who tends to stay (hidden
  /// retention 1–5; every generated hire is 3, archetypes differ).
  static int waitingDeltaFor(int retention) => switch (retention) {
    >= 5 => -4,
    4 => -5,
    3 => waitingDelta,
    _ => -8,
  };
  static const int trainingDelta = -1;
  static const int belowMarketSalaryDelta = -2;

  /// 月末の満足度の理由（月次報告・1on1ミニゲームの「不満」が読む）.
  static const String reasonRateUnderpaid = '単価に不満';
  static const String reasonUnderused = '力を持て余している';
  static const String reasonWaiting = '待機が続いている';
  static const String reasonWorkStyle = '勤務形態が希望と合わない';
  static const String reasonBelowMarket = '給与が相場より低い';
  static const String reasonOrgGoodLeader = '頼れるリーダーのもとで働いている';
  static const String reasonOrgBadLeader = 'リーダーが合わず落ち着かない';
  static const String reasonOrgLeaderGood = 'リーダーとして認められている';
  static const String reasonOrgLeaderHeavy = 'リーダーの負担が重い';
  static const String reasonOrgLeave = '休職して休んでいる';

  /// 退職の記録（2026-12-21）: 退職の月の満足度の理由（[monthlyDeltaFor]）から、
  /// 退職の理由を1つ選ぶ。満足度を下げる力の大きいものを先に（待機は月に
  /// 4〜8、単価志向は3、相場より低い給与は2）. どれも当てはまらなければ
  /// 「満足度の低下」.
  static PublicDemoDepartureReason departureReasonFrom(
    Iterable<String> reasons,
  ) {
    final set = reasons.toSet();
    if (set.contains(reasonWaiting)) return PublicDemoDepartureReason.waiting;
    if (set.contains(reasonWorkStyle)) {
      return PublicDemoDepartureReason.workStyle;
    }
    if (set.contains(reasonUnderused)) {
      return PublicDemoDepartureReason.underused;
    }
    if (set.contains(reasonRateUnderpaid)) {
      return PublicDemoDepartureReason.rate;
    }
    if (set.contains(reasonBelowMarket)) {
      return PublicDemoDepartureReason.salary;
    }
    return PublicDemoDepartureReason.lowSatisfaction;
  }

  static const int oneOnOneDelta = 12;
  static const int repeatedOneOnOneDelta = 8;

  /// Everyone who stays loses this much when a colleague leaves.
  static const int colleagueDepartureDelta = -6;
  static const int summerBonusDelta = 6;

  /// 単価志向の人材: assigned at less than twice their salary.
  static const int rateSeekerUnderpaidDelta = -3;

  /// Market monthly salary by Lv; paying below it costs satisfaction.
  static int marketSalaryFor(int level, {int raisePercent = 0}) {
    final base = switch (level) {
      <= 1 => 240000,
      2 => 300000,
      3 => 360000,
      _ => 420000,
    };
    return raisePercent == 0
        ? base
        : (base * (100 + raisePercent) / 100).round();
  }

  /// 製品版「破産まで」調整3: 2年目から給与の期待（相場）が年に5%ずつ上がる.
  static const int expectationRaiseStepPercent = 5;

  static int expectationRaisePercentFor(PublicDemoState state) =>
      state.playMode.isUntilBankruptcy && state.year >= 2
      ? expectationRaiseStepPercent * (state.year - 1)
      : 0;

  static bool isFounder(String engineerId) =>
      engineerId == 'eng-01' || engineerId == 'eng-02';

  /// Base satisfaction before stage-2 monthly changes.
  static Map<String, int> baseByEngineerId(PublicDemoWorkflowState workflow) {
    final morale = workflow.moraleByEngineerId;
    return {
      for (final engineer in workflow.engineers)
        engineer.id:
            ((morale[engineer.id] ?? engineer.motivation) +
                    (isFounder(engineer.id) ? engineer.mental - 50 : 0))
                .clamp(0, 100),
    };
  }

  /// Current satisfaction of every engineer on the roster.
  static Map<String, int> byEngineerId({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    final base = baseByEngineerId(workflow);
    // オフィス4段階: 広いオフィスほど満足度の下限が上がる.
    // 福利厚生パッケージ（2026-12-18）: 下限に福利厚生の分を重ねる。段階を
    // 下げた直後は、みんなの満足度が一時的に下がる.
    final floor =
        PublicDemoOffice.stageIn(
          state.management,
          state.month,
        ).satisfactionFloor +
        PublicDemoWelfare.floorBonusIn(state.management, state.month) +
        // ひよりの成長（総務のまま）: 制度・福利厚生で満足度を下から支える.
        PublicDemoHiyoriRules.floorBonusIn(
          state.management.journey.hiyori,
          state.month,
          welfareLevel: PublicDemoWelfare.packageIn(
            state.management,
            state.month,
          ).level,
        );
    final dip = PublicDemoWelfare.cutDipIn(state.management, state.month);
    final orgFloors = state.management.journey.organization.isEmpty
        ? const <String, int>{}
        : {
            for (final id in base.keys)
              id: PublicDemoOrgEffects.floorBonusFor(state, workflow, id),
          };
    return {
      for (final entry in base.entries)
        entry.key:
            (entry.value +
                    state.management.satisfactionDeltaFor(entry.key) -
                    dip)
                .clamp(floor + (orgFloors[entry.key] ?? 0), 100),
    };
  }

  static int of({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required String engineerId,
  }) => byEngineerId(state: state, workflow: workflow)[engineerId] ?? 50;

  /// 0–100 label the UI shows next to the number.
  static String labelFor(int satisfaction) {
    if (satisfaction >= 70) return '満足';
    if (satisfaction >= 50) return '普通';
    if (satisfaction >= warningThreshold) return '不満あり';
    return '退職を考えている';
  }

  /// This month's satisfaction change for [engineerId], decided at the
  /// close of [month] from what the engineer did that month. Returns the
  /// change and its reasons (for the monthly report).
  static ({int delta, List<String> reasons}) monthlyDeltaFor({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required String engineerId,
    required int month,
    required bool summerBonusPaidThisMonth,
  }) {
    var delta = 0;
    final reasons = <String>[];
    final assignedIds = workflow.assignedEngineerIds(month: month);
    final runtime = state.runtimeForOrNull(engineerId);
    final level = runtime == null
        ? 1
        : PublicDemoEngineerLevel.fromCapability(runtime.actualCapability);
    if (assignedIds.contains(engineerId)) {
      final assignment = workflow.assignments
          .where((a) => a.engineerId == engineerId)
          .firstOrNull;
      final tier = assignment?.priceTier;
      // 格が入っているポジションより上だと、もったいない使い方（2026-12-20）.
      final engineerPosition = PublicDemoEngineerPosition.forEngineer(
        state: state,
        workflow: workflow,
        engineerId: engineerId,
      );
      final gap = tier == null || engineerPosition == null
          ? 0
          : PublicDemoPositionRules.gap(engineerPosition, tier);
      final underused = PublicDemoPositionRules.underusedDeltaFor(gap);
      if (underused < 0) {
        delta += underused;
        reasons.add(reasonUnderused);
      } else {
        delta += assignedFitDelta;
        reasons.add('案件で力を発揮');
      }
      // 市場の常駐化（2026-12-24）: 希望と合わない勤務形態の現場は、毎月
      // 満足度が下がる（退職予兆につながる）.
      final projectId = assignment?.projectId;
      final style = projectId == null
          ? null
          : PublicDemoWorkStyle.ofProject(
              runSeed: state.runSeed,
              projectId: projectId,
            );
      if (style != null) {
        final fit = PublicDemoWorkPreference.of(
          runSeed: state.runSeed,
          personId: engineerId,
          stored: workflow.applicants
              .where((a) => a.id == engineerId)
              .firstOrNull,
        ).fitFor(style);
        if (fit != PublicDemoWorkFit.ok) {
          delta += fit.satisfactionDelta;
          reasons.add(reasonWorkStyle);
        }
      }
      if (_isRateSeeker(engineerId) && assignment != null) {
        final salary =
            salaryWithRaiseOf(
              state: state,
              workflow: workflow,
              engineerId: engineerId,
              month: month,
            ) ??
            0;
        final rate = assignment.monthlyRate ?? 0;
        if (rate < salary * 2) {
          delta += rateSeekerUnderpaidDelta;
          reasons.add(reasonRateUnderpaid);
        }
      }
    } else if (state.management.contractWork.isStaffed(engineerId, month)) {
      // 受託案件（2026-12-21）: 受託の担当は働いている（待機の減りがない）.
      reasons.add('受託案件で働いている');
    } else if (state.management.isTransferredToSales(engineerId)) {
      // 社員パラメータと配置転換（2026-12-16）: 営業として働いている人は
      // 待機の減りがない.
      reasons.add('営業として働いている');
    } else if (state.trainingSelections.containsKey(engineerId)) {
      delta += trainingDelta;
      reasons.add('研修中');
    } else {
      delta += waitingDeltaFor(runtime?.hidden.retention ?? 3);
      reasons.add(reasonWaiting);
    }
    final salary = salaryWithRaiseOf(
      state: state,
      workflow: workflow,
      engineerId: engineerId,
      month: month,
    );
    // 再雇用の月給は本人が了承した条件なので、相場より低くても下げない.
    if (salary != null &&
        !state.management.isReemployed(engineerId) &&
        salary <
            marketSalaryFor(
              level,
              raisePercent: expectationRaisePercentFor(state),
            )) {
      delta += belowMarketSalaryDelta;
      reasons.add(reasonBelowMarket);
    }
    final management = state.management;
    if (management.hadOneOnOne(engineerId, month)) {
      final repeated = management.hadOneOnOne(engineerId, month - 1);
      // 1on1ミニゲーム（2026-12-19）: 記録があれば、聞き方で決まった増減.
      // 記録がなければ（前のセーブ・戦略ボット）従来の固定の増分.
      final game = management.oneOnOneGameOf(engineerId, month);
      // ひよりの成長（マネージャーへ）: 1on1で話を聞くのが上手くなる.
      final hiyoriBonus = PublicDemoHiyoriRules.oneOnOneBonusIn(
        management.journey.hiyori,
        month,
      );
      if (game != null) {
        delta += game.delta + (game.delta > 0 ? hiyoriBonus : 0);
        reasons.add(game.delta < 0 ? '1on1で聞かれすぎて負担になった' : '1on1で話を聞いた');
      } else {
        delta +=
            (repeated ? repeatedOneOnOneDelta : oneOnOneDelta) + hiyoriBonus;
        reasons.add('1on1で話を聞いた');
      }
    }
    if (summerBonusPaidThisMonth) {
      delta += summerBonusDelta;
      reasons.add('夏季賞与');
    }
    // 製品版 調整4: マネージャーが面倒を見ている.
    if (management.managerActiveIn(month)) {
      delta += PublicDemoSecondStaff.managerSatisfactionDelta;
      reasons.add('マネージャーが面倒を見ている');
    }
    // ひよりの成長（マネージャーへ）: ひよりが面倒を見ている.
    final hiyoriMonthly = PublicDemoHiyoriRules.monthlySatisfactionIn(
      management.journey.hiyori,
      month,
    );
    if (hiyoriMonthly > 0) {
      delta += hiyoriMonthly;
      reasons.add('ひよりが面倒を見ている');
    }
    // 組織編成（2026-12-20）: リーダーとグループの状態.
    if (!management.journey.organization.isEmpty) {
      final org = PublicDemoOrgEffects.statusesIn(
        state,
        month,
        workflow: workflow,
      );
      for (final status in org) {
        if (status.group.leaderId == engineerId && status.group.hasLeader) {
          if (status.onLeave) {
            delta += 3;
            reasons.add(reasonOrgLeave);
          } else if (!status.leaderless) {
            delta += status.leaderDelta;
            reasons.add(
              status.leaderDelta >= 0
                  ? reasonOrgLeaderGood
                  : reasonOrgLeaderHeavy,
            );
          }
        } else if (status.group.memberIds.contains(engineerId) &&
            !status.leaderless &&
            status.memberDelta != 0) {
          delta += status.memberDelta;
          reasons.add(
            status.memberDelta > 0 ? reasonOrgGoodLeader : reasonOrgBadLeader,
          );
        }
      }
    }
    return (delta: delta, reasons: reasons);
  }

  static bool _isRateSeeker(String engineerId) =>
      engineerId == 'archetype-rateSeeker';

  /// 撤退・契約終了・相談（2026-12-18）: 単価のわりに給料が安いと感じる人か.
  static bool isRateSeeker(String engineerId) => _isRateSeeker(engineerId);

  /// 撤退・契約終了・相談（2026-12-18）: 給与に引き留めの昇給を足したもの.
  static int? salaryWithRaiseOf({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required String engineerId,
    required int month,
  }) {
    final base = _salaryOf(engineerId, workflow, month);
    if (base == null) return null;
    return state.management.salaryAfterRetirement(engineerId, base, month) +
        state.management.contractTalks.raiseIn(engineerId, month);
  }

  static int? _salaryOf(
    String engineerId,
    PublicDemoWorkflowState workflow,
    int month,
  ) => PublicDemoSalary.currentMonthlySalaryFor(
    engineerId,
    applicants: workflow.joinedApplicants,
    month: month,
  );

  /// Average satisfaction of the roster (the enterprise value's retention
  /// coefficient reads this).
  static double averageOf(Map<String, int> satisfaction) => satisfaction.isEmpty
      ? 0
      : satisfaction.values.fold<int>(0, (a, b) => a + b) / satisfaction.length;

  /// Whether a 1on1 with [engineerId] can be held this month: on the
  /// roster, not already held with them this month, the year still open,
  /// and a 手番 left. Owner決定（手番の正本）: a 1on1 is one of the five
  /// actions that spend a 手番 (営業提案／面談同席／採用面接／1on1／単価交渉),
  /// so with several people unhappy it competes with sales for the month's
  /// 3 (5 with a sales rep).
  static int oneOnOnesHeldIn(PublicDemoState state, int month) => state
      .management
      .oneOnOneMonths
      .values
      .where((months) => months.contains(month))
      .length;

  /// ひよりの成長（マネージャーへ）: 今月、行動を使わずに1on1できる残り回数.
  static int freeOneOnOnesLeft(PublicDemoState state) {
    final free = PublicDemoHiyoriRules.freeOneOnOnesIn(
      state.management.journey.hiyori,
      state.month,
    );
    final left = free - oneOnOnesHeldIn(state, state.month);
    return left < 0 ? 0 : left;
  }

  static bool canHoldOneOnOne({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required String engineerId,
  }) =>
      !state.isCloseBlocked &&
      state.month >= 5 &&
      (state.salesRemaining > 0 || freeOneOnOnesLeft(state) > 0) &&
      workflow.engineers.any((engineer) => engineer.id == engineerId) &&
      !state.management.hadOneOnOne(engineerId, state.month);

  /// Satisfaction an assignment's engineer contributes to its renewal.
  static int forAssignment({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required PublicDemoAssignment assignment,
  }) => of(state: state, workflow: workflow, engineerId: assignment.engineerId);
}
