import 'package:smile_enjoy_story/domain/domain.dart'
    show Industry, RemotePolicy;
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_bonus.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_in_house.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_summer_bonus_plan.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_annual_income.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_life_events.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_talks.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_team_project.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recovery.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_finance.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_skill_sheet_padding.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiyori.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_organization.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract_work.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_privacy_cert.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_referral.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_welfare.dart';

/// Issue #223 (FIRST-FUN-YEAR Seeded Balance Fix) Fresh Audit harness: a
/// generalization of [PublicDemoSeededPlaythroughBot]
/// (`public_demo_seeded_playthrough_bot.dart`, Issue #217/#218) that plays
/// one of four named, seed-independent DECISION POLICIES
/// ([PublicDemoStrategyKind]) instead of that bot's single fixed "recruit
/// once in May, train the moment anyone dips under threshold, accept every
/// applicant the evaluator would" policy.
///
/// Every policy still drives [PublicDemoAggregate] through ONLY real,
/// production commands — the exact same generic sales pipeline
/// (`startSkillSheetReview` -> `beginSelling` -> `introduceProject` ->
/// partner interview -> client interview -> `recordOrder`), the same
/// recruitment/pre-entry/join pipeline, and the same July-continuation /
/// month-7-14 Recovery mechanics [PublicDemoSeededPlaythroughBot] already
/// exercises. Only the DECISIONS a policy makes at each choice point differ:
/// whether/when to buy recruitment media, whether to be selective about
/// which interviewed applicant actually gets an offer, whether to keep
/// training a below-threshold waiting engineer, how large a cash buffer to
/// insist on before discretionary spending, and whether to release a
/// declined July continuation back to Sales so it can pursue a new order.
///
/// Recruitment media stays legal every month 4-8
/// ([PublicDemoState.canUseRecruitmentMediaInMonth]) and — since Issue #221/
/// #222 generalized the join step to every month-end close, not just
/// May's — a June/July/August hire now genuinely joins and gets staffed,
/// so a policy MAY recruit repeatedly across that whole window, unlike
/// [PublicDemoSeededPlaythroughBot]'s single May-only purchase (documented
/// there as a now-STALE "known limitation": see this class's own Growth
/// policy, which deliberately exploits the fixed window).
class PublicDemoStrategyBot {
  const PublicDemoStrategyBot._();

  static const int firstMonth = 4;
  static const int lastMonth = 15;

  static PublicDemoStrategyPlaythroughResult run(
    int seed,
    PublicDemoStrategyPolicy policy, {
    // Lets a test look at the aggregate as each month opens (before any
    // decision that month). Observation only.
    void Function(PublicDemoAggregate aggregate)? onMonthStart,
    // Lets a test look at the aggregate after every command the bot makes
    // inside a month — the moments the real game saves. Observation only.
    void Function(PublicDemoAggregate aggregate)? onStep,
    // 製品版3モード: 遊び方（体験版は今までと同じ1年）.
    PublicDemoPlayMode playMode = PublicDemoPlayMode.trial,
    // 公開版でも2年目へ: 年度の終わりで「次の年へ進む」を選んで、この年数まで
    // 続ける（1なら今までどおり1年で終わる）.
    int continueYears = 1,
  }) {
    _onStep = onStep;
    var aggregate = PublicDemoAggregate.start(
      runSeed: seed,
      playMode: playMode,
    );
    _tally = PublicDemoInterviewTally();
    final cashByMonth = <int, int>{};
    final engagementByEngineerMonth = <String, Map<int, bool>>{};
    final hiresByMonth = <int, int>{};
    final recruitmentSpendByMonth = <int, int>{};
    var totalTrainingSpend = 0;
    int? terminalMonth;
    int? rescueMonth;
    PublicDemoFinancialStatus? terminalStatus;
    final joinedIdsSoFar = <String>{};

    void recordEngagement(
      int month,
      Iterable<String> engagedIds,
      Iterable<String> rosterIds,
    ) {
      for (final id in rosterIds) {
        final byMonth = engagementByEngineerMonth.putIfAbsent(id, () => {});
        byMonth[month] = engagedIds.contains(id);
      }
    }

    void recordNewJoins(int month) {
      final joinedNow = aggregate.workflow.joinedApplicantIds
          .where((id) => !joinedIdsSoFar.contains(id))
          .toList();
      if (joinedNow.isNotEmpty) {
        hiresByMonth[month] = (hiresByMonth[month] ?? 0) + joinedNow.length;
        joinedIdsSoFar.addAll(joinedNow);
      }
    }

    for (
      var month = firstMonth;
      month <= aggregate.state.runEndMonth;
      month++
    ) {
      if (aggregate.state.isCloseBlocked) break;
      // 製品版3モード: 採用の月は暦の月で読み、採用の上限は1年ごとに足す.
      final inYear = PublicDemoCalendar.monthOfYear(month);
      final year = PublicDemoCalendar.yearOf(month);
      _year = year;

      // 再設計 第1段階: a loan-taking policy takes the founding loan the
      // moment May opens, before any spending decision that month.
      if (month == 5 && policy.takeFoundingLoan) {
        aggregate = aggregate.takeFoundingLoan();
      }

      onMonthStart?.call(aggregate);

      // 再設計 第2段階: management decisions come first in the month — they
      // spend 手番 before the sales pipeline does.
      aggregate = _manage(aggregate, policy);
      onStep?.call(aggregate);

      if (policy.recruitMonths.contains(inYear) &&
          (policy.maxTotalHires == null ||
              _committedHires(aggregate) < policy.maxTotalHires! * year)) {
        final cashBefore = aggregate.state.cash;
        aggregate = _maybeRecruit(aggregate, policy);
        onStep?.call(aggregate);
        final spent = cashBefore - aggregate.state.cash;
        if (spent > 0) recruitmentSpendByMonth[month] = spent;
      }

      switch (month) {
        case 4:
          aggregate = _trainThenAdvance(
            aggregate,
            policy,
            onTrainingSpend: (c) => totalTrainingSpend += c,
          );
          final orderedNow = aggregate.workflow.engineers
              .where((e) => e.stage == PublicDemoSalesStage.ordered)
              .map((e) => e.id)
              .toSet();
          recordEngagement(
            4,
            orderedNow,
            aggregate.workflow.engineers.map((e) => e.id),
          );
          aggregate = aggregate.closeApril(
            monthlyExpenses: _monthlyExpensesFor(aggregate),
          );

        case 5:
          aggregate = _trainThenAdvance(
            aggregate,
            policy,
            onTrainingSpend: (c) => totalTrainingSpend += c,
          );
          aggregate = aggregate.closeMay(
            week: 9,
            monthlyExpenses: _monthlyExpensesFor(aggregate),
          );
          recordNewJoins(5);
          final assignedIds5 = aggregate.workflow.assignedEngineerIds(month: 5);
          recordEngagement(
            5,
            assignedIds5,
            aggregate.workflow.engineers.map((e) => e.id),
          );

        case 6:
          aggregate = _trainThenAdvance(
            aggregate,
            policy,
            onTrainingSpend: (c) => totalTrainingSpend += c,
          );
          aggregate = _decideJulyContinuation(aggregate);
          onStep?.call(aggregate);
          final assignedInJuly = aggregate.workflow.assignments
              .where(
                (a) =>
                    a.nextOrderStatus == PublicDemoNextOrderStatus.accepted ||
                    a.replacementStage == PublicDemoReplacementStage.ordered,
              )
              .length;
          aggregate = aggregate.closeJune(
            assignedInJuly: assignedInJuly,
            monthlyExpenses: _monthlyExpensesFor(aggregate),
          );
          recordNewJoins(6);
          final assignedIds6 = aggregate.workflow.assignedEngineerIds(month: 6);
          recordEngagement(
            6,
            assignedIds6,
            aggregate.workflow.engineers.map((e) => e.id),
          );
          if (policy.releaseDeclinedAssignments) {
            for (final a in aggregate.workflow.assignments.toList()) {
              if (a.nextOrderStatus == PublicDemoNextOrderStatus.notOffered) {
                aggregate = aggregate.endAssignment(a.engineerId);
                onStep?.call(aggregate);
              }
            }
          }

        case 7:
          aggregate = _trainThenAdvance(
            aggregate,
            policy,
            onTrainingSpend: (c) => totalTrainingSpend += c,
          );
          aggregate = _recoverEligibleOrders(aggregate);
          final assignedIds7 = aggregate.workflow.assignedEngineerIds(month: 7);
          recordEngagement(
            7,
            assignedIds7,
            aggregate.workflow.engineers.map((e) => e.id),
          );
          aggregate = _applyBonus(aggregate, policy);
          aggregate = aggregate.closeJuly(
            monthlyExpenses: _monthlyExpensesFor(aggregate),
          );
          recordNewJoins(7);

        default:
          aggregate = _trainThenAdvance(
            aggregate,
            policy,
            onTrainingSpend: (c) => totalTrainingSpend += c,
          );
          if (PublicDemoRecoveryEligibility.isMonthEligible(
            month,
            runEndMonth: aggregate.state.runEndMonth,
          )) {
            aggregate = _recoverEligibleOrders(aggregate);
          }
          final assignedIdsN = aggregate.workflow.assignedEngineerIds(
            month: month,
          );
          recordEngagement(
            month,
            assignedIdsN,
            aggregate.workflow.engineers.map((e) => e.id),
          );
          aggregate = _applyBonus(aggregate, policy);
          aggregate = aggregate.closeOrdinaryMonth(
            monthlyExpenses: _monthlyExpensesFor(aggregate),
          );
          recordNewJoins(month);
      }

      // 月末の資金ショート（2026-12-20）: 現金がマイナスで締めたら、緊急融資を
      // 受けるか（初期値）、受けずにゲームオーバーにするか（検証用）を選ぶ.
      if (aggregate.isRescuePending) {
        if (declineEmergencyLoan) {
          aggregate = aggregate.declineEmergencyLoan();
        } else {
          aggregate = aggregate.takeEmergencyLoan();
          rescueMonth ??= month;
        }
      }
      onStep?.call(aggregate);
      cashByMonth[month] = aggregate.state.cash;
      if (aggregate.canContinueToNextYear && year < continueYears) {
        aggregate = aggregate.continueToNextYear();
        onStep?.call(aggregate);
      }
      if (terminalMonth == null && aggregate.state.financialStatus.isTerminal) {
        terminalMonth = month;
        terminalStatus = aggregate.state.financialStatus;
      }
    }

    _onStep = null;
    return PublicDemoStrategyPlaythroughResult(
      seed: seed,
      policy: policy,
      finalAggregate: aggregate,
      cashByMonth: cashByMonth,
      engagementByEngineerMonth: engagementByEngineerMonth,
      hiresByMonth: hiresByMonth,
      recruitmentSpendByMonth: recruitmentSpendByMonth,
      totalTrainingSpend: totalTrainingSpend,
      terminalMonth: terminalMonth,
      terminalStatus: terminalStatus,
      reachedMarch: aggregate.state.fiscalYearCompleted,
      rescueMonth: rescueMonth,
      interviewTally: _tally,
    );
  }

  /// 受託案件（2026-12-21）: オファーを受けるか（検証用. 初期値は受けない
  /// ＝ これまでの出力と変わらない）.
  static PublicDemoContractStyle contractStyle = PublicDemoContractStyle.none;

  /// 受託案件: 進捗が遅れたときの対応（検証用）.
  static PublicDemoContractDelayStyle contractDelayStyle =
      PublicDemoContractDelayStyle.smart;

  /// 紹介手当（2026-12-27）: 通年の額（検証用. 初期値はなし）.
  static PublicDemoReferralAllowance referralStyle =
      PublicDemoReferralAllowance.none;

  /// 定年・再雇用（検証用. 60歳以上の社員がいないプレイでは何もしない）.
  static PublicDemoRetirementStyle retirementStyle =
      PublicDemoRetirementStyle.reemploy;

  static PublicDemoAggregate _applyRetirement(PublicDemoAggregate aggregate) {
    var current = aggregate;
    for (final id in current.retirementDueIds) {
      final terms = current.retirementTermsOf(id)!;
      final reemploy =
          terms.canReemploy &&
          switch (retirementStyle) {
            PublicDemoRetirementStyle.reemploy => true,
            PublicDemoRetirementStyle.retire => false,
            PublicDemoRetirementStyle.whenAssigned => terms.monthlyRate != null,
          };
      current = current.decideRetirement(id, reemploy: reemploy);
    }
    return current;
  }

  static PublicDemoAggregate _applyContractWork(PublicDemoAggregate aggregate) {
    if (contractStyle == PublicDemoContractStyle.none) return aggregate;
    var current = aggregate;
    final offer = current.contractOffer;
    if (offer != null) {
      final always = contractStyle == PublicDemoContractStyle.always;
      final eligible = always
          ? current.contractEligibleByCapability
          : current.contractEligibleByIdleness;
      final take = switch (contractStyle) {
        PublicDemoContractStyle.none => false,
        PublicDemoContractStyle.always => eligible.length >= offer.headcount,
        // 待機が長い人だけで足り、失敗しても耐えられる資金があり、単価から
        // 察する要求の重さに対して担当の力が十分なときだけ.
        PublicDemoContractStyle.selective =>
          eligible.length >= offer.headcount &&
              eligible
                  .take(offer.headcount)
                  .every((e) => current.contractIdleMonthsOf(e.id) >= 1) &&
              current.state.cash >= offer.penalty * 4 &&
              _teamOutputPercent(current, offer, eligible) * 100 >=
                  PublicDemoContractRules.difficultyHintFromRate(
                        offer.feePerPersonMonth,
                        _tierOf(current, offer.clientId),
                      ) *
                      95,
      };
      if (take) {
        current = current.acceptContractWork([
          for (final e in eligible.take(offer.headcount)) e.id,
        ]);
        _onStep?.call(current);
      } else if (contractStyle == PublicDemoContractStyle.selective) {
        current = current.declineContractWork();
        _onStep?.call(current);
      }
    }
    final due = current.contractDelayDue;
    if (due != null) {
      final action = _chooseDelayAction(current, due);
      current = current.answerContractDelay(action);
      _onStep?.call(current);
    }
    return current;
  }

  static int _tierOf(PublicDemoAggregate aggregate, String clientId) {
    final points = aggregate.clientBook.pointsOf(clientId);
    return points >= 70 ? 2 : (points >= 40 ? 1 : 0);
  }

  /// 上位の人から [offer] の人数だけ当てたときの、1人あたりの進み（標準＝100）.
  static int _teamOutputPercent(
    PublicDemoAggregate current,
    PublicDemoContractOffer offer,
    List<PublicDemoEngineerSales> eligible,
  ) {
    final team = eligible.take(offer.headcount).toList();
    if (team.isEmpty) return 0;
    var sum = 0;
    for (final e in team) {
      sum += PublicDemoContractRules.productivityPercent(
        current.state.runtimeForOrNull(e.id)?.actualCapability ?? 0,
      );
    }
    return sum *
        97 ~/
        100 *
        PublicDemoContractRules.teamEfficiencyPercent(team.length) ~/
        100 ~/
        team.length;
  }

  static PublicDemoContractDelayAction _chooseDelayAction(
    PublicDemoAggregate current,
    PublicDemoContractWorkProject project,
  ) {
    PublicDemoContractDelayAction pick(PublicDemoContractDelayAction a) =>
        current.contractDelayBlocker(a) == null
        ? a
        : PublicDemoContractDelayAction.hold;
    switch (contractDelayStyle) {
      case PublicDemoContractDelayStyle.hold:
        return PublicDemoContractDelayAction.hold;
      case PublicDemoContractDelayStyle.overtime:
        return pick(PublicDemoContractDelayAction.overtime);
      case PublicDemoContractDelayStyle.negotiate:
        return pick(PublicDemoContractDelayAction.negotiate);
      case PublicDemoContractDelayStyle.smart:
        final projected = current.contractProjectedPercent(project);
        final remaining = project.deadlineMonth - current.state.month + 1;
        // 少し足りない → 残業. 大きく足りず、期間が残っている → 増員か交渉.
        if (projected >= 85 || remaining <= 1) {
          return pick(PublicDemoContractDelayAction.overtime);
        }
        if (current.contractAddCandidates.isNotEmpty &&
            remaining >= 2 &&
            current.contractDelayBlocker(
                  PublicDemoContractDelayAction.addMember,
                ) ==
                null) {
          return PublicDemoContractDelayAction.addMember;
        }
        if (current.contractDelayBlocker(
              PublicDemoContractDelayAction.negotiate,
            ) ==
            null) {
          return PublicDemoContractDelayAction.negotiate;
        }
        return pick(PublicDemoContractDelayAction.overtime);
    }
  }

  /// 月末の資金ショートで緊急融資を断ってゲームオーバーにする（検証用.
  /// 初期値は融資を受ける）.
  static bool declineEmergencyLoan = false;

  static PublicDemoInterviewTally _tally = PublicDemoInterviewTally();
  static int _year = 1;
  static void Function(PublicDemoAggregate aggregate)? _onStep;

  /// Applicants already holding (or past) an accepted offer — the hires a
  /// capped policy has committed to.
  static int _committedHires(PublicDemoAggregate aggregate) => aggregate
      .workflow
      .applicants
      .where(
        (a) =>
            a.hasJoined ||
            const {
              PublicDemoApplicantStage.offerAccepted,
              PublicDemoApplicantStage.preEntrySkillSheet,
              PublicDemoApplicantStage.preEntrySelling,
              PublicDemoApplicantStage.preEntryIntroduced,
              PublicDemoApplicantStage.preEntryPartnerPassed,
              PublicDemoApplicantStage.preEntryPartnerFailed,
              PublicDemoApplicantStage.preEntryClientPassed,
              PublicDemoApplicantStage.preEntryClientFailed,
              PublicDemoApplicantStage.juneOrdered,
            }.contains(a.stage),
      )
      .length;

  /// 再設計 第2段階: engineers with no contract next month plus hires
  /// still waiting to join without an order — the people a new hire would
  /// queue behind.
  static int _idleHeadcount(PublicDemoAggregate aggregate) {
    final assigned = aggregate.workflow.assignedEngineerIds(
      month: aggregate.state.month,
    );
    final idleEngineers = aggregate.workflow.engineers
        .where((e) => !assigned.contains(e.id))
        .length;
    final pendingJoins = aggregate.workflow.applicants
        .where(
          (a) =>
              !a.hasJoined &&
              a.stage != PublicDemoApplicantStage.juneOrdered &&
              const {
                PublicDemoApplicantStage.offerAccepted,
                PublicDemoApplicantStage.preEntrySkillSheet,
                PublicDemoApplicantStage.preEntrySelling,
                PublicDemoApplicantStage.preEntryIntroduced,
                PublicDemoApplicantStage.preEntryPartnerPassed,
                PublicDemoApplicantStage.preEntryPartnerFailed,
                PublicDemoApplicantStage.preEntryClientPassed,
                PublicDemoApplicantStage.preEntryClientFailed,
              }.contains(a.stage),
        )
        .length;
    return idleEngineers + pendingJoins;
  }

  static int _capabilityFor(PublicDemoAggregate aggregate, String engineerId) =>
      aggregate.state.runtimeForOrNull(engineerId)?.actualCapability ?? 0;

  static int _monthlyExpensesFor(PublicDemoAggregate aggregate) =>
      PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        hires: aggregate.workflow.joinedApplicants,
        month: aggregate.state.month,
      );

  /// Pマーク／ISMS（2026-12-20）: [policy] の認証の方針で、今月申請できるなら
  /// 申請する（申請では行動を使わない）.
  static PublicDemoAggregate _applyHiyori(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    final path = policy.hiyoriPath;
    if (path == null) return aggregate;
    var current = aggregate;
    if (current.hiyoriOfferOpen) {
      current = current.chooseHiyoriPath(path);
    }
    for (final person in current.salesReviewPending) {
      if (person.id != PublicDemoHiyori.personId) continue;
      current = current.answerSalesReview(
        person.id,
        raise: current.salesGradeOf(person.id).isGood,
      );
    }
    return current;
  }

  /// 賞与の査定（2026-12-21）: 7月と12月の賞与を、方針に合わせて決める。
  /// 払えない査定は、標準→減額→なしの順に下げて決める（なしは常に決められる）.
  static PublicDemoAggregate _applyBonus(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    if (policy.bonusStyle == PublicDemoBonusStyle.skip ||
        !aggregate.bonusDecisionPending) {
      return aggregate;
    }
    final members = aggregate.bonusMembers;
    Map<String, PublicDemoSummerBonusPlan> uniform(
      PublicDemoSummerBonusPlan plan,
    ) => {for (final m in members) m.id: plan};
    final wanted = switch (policy.bonusStyle) {
      PublicDemoBonusStyle.skip => uniform(PublicDemoSummerBonusPlan.one),
      PublicDemoBonusStyle.allRaise => uniform(
        PublicDemoSummerBonusPlan.oneAndHalf,
      ),
      PublicDemoBonusStyle.allStandard => uniform(
        PublicDemoSummerBonusPlan.one,
      ),
      PublicDemoBonusStyle.allNone => uniform(PublicDemoSummerBonusPlan.none),
      PublicDemoBonusStyle.merit => {
        for (final m in members)
          m.id: m.standing == PublicDemoBonusStanding.standout
              ? PublicDemoSummerBonusPlan.oneAndHalf
              : PublicDemoSummerBonusPlan.one,
      },
    };
    for (final plans in [
      wanted,
      uniform(PublicDemoSummerBonusPlan.one),
      uniform(PublicDemoSummerBonusPlan.half),
      uniform(PublicDemoSummerBonusPlan.none),
    ]) {
      final next = aggregate.confirmBonusAssessment(plans);
      if (!identical(next, aggregate)) {
        _onStep?.call(next);
        return next;
      }
    }
    return aggregate;
  }

  static PublicDemoAggregate _applyForeign(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    var current = aggregate;
    for (final engineer in current.workflow.engineers.toList()) {
      if (!current.isForeignEngineer(engineer.id)) continue;
      // 期限が近い・切れた人は更新する（お金と行動が足りなければ見送る）.
      if (current.visaRenewalDue(engineer.id) &&
          current.visaRenewalBlockReason(engineer.id) == null) {
        current = current.renewVisa(engineer.id);
        _onStep?.call(current);
      }
      if (policy.foreign == PublicDemoForeignStyle.study &&
          current.state.cash >= current.japaneseStudyCostOf(5) * 8 &&
          current.japaneseStudyBlockReason(engineer.id) == null &&
          current.japaneseLevelOf(engineer.id) <= 3) {
        current = current.startJapaneseStudy(engineer.id);
        _onStep?.call(current);
      }
    }
    return current;
  }

  /// 組織編成（2026-12-20）: 開いていれば、職種ごとにグループを作り、リーダーと
  /// 手当を決める。慎重・手厚い編成は、人数が目安を超えたら昇進か分割で受け皿を
  /// 広げ、適性が低いと分かったリーダーは理由を伝えて外す。雑な編成は何も直さない.
  static PublicDemoAggregate _applyOrganization(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    final style = policy.orgStyle;
    if (style == PublicDemoOrgStyle.none || aggregate.orgBlockReason != null) {
      return aggregate;
    }
    var current = aggregate;
    final tidy = style != PublicDemoOrgStyle.eager;
    final allowance = switch (style) {
      PublicDemoOrgStyle.none || PublicDemoOrgStyle.eager => 0,
      PublicDemoOrgStyle.careful => 10000,
      PublicDemoOrgStyle.generous => 30000,
    };
    for (final field in PublicDemoOrgField.values) {
      final free = current.orgUnassigned(field);
      final groups = current.organization.ofField(field).toList();
      if (groups.isEmpty) {
        if (free.length < (field == PublicDemoOrgField.admin ? 1 : 2)) continue;
        current = current.createOrgGroup(
          field,
          memberIds: [for (final p in free) p.id],
        );
      } else {
        groups.sort((a, b) => a.memberIds.length.compareTo(b.memberIds.length));
        for (final p in free) {
          current = current.assignToOrgGroup(groups.first.id, p.id);
        }
      }
      for (final id in [
        for (final g in current.organization.ofField(field)) g.id,
      ]) {
        current = _tendGroup(current, id, style, tidy, allowance);
      }
      // 人数が目安を超えたまま昇進もできないなら、グループを分ける.
      if (tidy &&
          current.organization.groups.length < PublicDemoOrgRules.maxGroups) {
        for (final g in current.organization.ofField(field).toList()) {
          final status = current.orgStatusOf(g.id);
          if (status == null || status.over <= 0) continue;
          final movers = [
            for (final id in g.memberIds)
              if (id != g.leaderId) id,
          ].reversed.take(status.over).toList();
          if (movers.isEmpty) continue;
          for (final id in movers) {
            current = current.removeFromOrgGroup(id);
          }
          current = current.createOrgGroup(field, memberIds: movers);
          for (final created in current.organization.ofField(field)) {
            current = _tendGroup(current, created.id, style, tidy, allowance);
          }
          break;
        }
      }
    }
    return current;
  }

  static PublicDemoAggregate _tendGroup(
    PublicDemoAggregate aggregate,
    String groupId,
    PublicDemoOrgStyle style,
    bool tidy,
    int allowance,
  ) {
    var current = aggregate;
    var group = current.organization.groupById(groupId);
    if (group == null) return current;
    final field = group.field;
    // 適性が低いと分かったリーダーは、理由を伝えて外す.
    if (tidy &&
        group.hasLeader &&
        current.orgFitViewOf(group.leaderId!, field).band ==
            PublicDemoLeaderFit.low &&
        current.orgDemoteBlockReason(groupId) == null) {
      current = current.demoteOrgLeader(groupId, explain: true);
      group = current.organization.groupById(groupId);
      if (group == null) return current;
    }
    if (!group.hasLeader && !group.onLeaveIn(current.state.month)) {
      String? pick;
      var bestScore = -1;
      for (final id in group.memberIds) {
        if (!tidy) {
          pick = id;
          break;
        }
        final view = current.orgFitViewOf(id, field);
        final band = view.band;
        if (band == PublicDemoLeaderFit.low) continue;
        final score =
            (band == PublicDemoLeaderFit.high
                ? 30
                : band == PublicDemoLeaderFit.mid
                ? 20
                : 10) +
            view.clear;
        if (score > bestScore) {
          bestScore = score;
          pick = id;
        }
      }
      if (pick != null) {
        current = current.setOrgLeader(groupId, pick);
        current = current.setOrgAllowance(groupId, allowance);
      }
    }
    group = current.organization.groupById(groupId);
    if (group != null && group.hasLeader && group.allowance != allowance) {
      current = current.setOrgAllowance(groupId, allowance);
    }
    if (tidy) {
      while (true) {
        final status = current.orgStatusOf(groupId);
        final wants =
            style == PublicDemoOrgStyle.generous ||
            (status != null && status.over > 0);
        if (!wants || current.orgPromoteBlockReason(groupId) != null) break;
        current = current.promoteOrgLeader(groupId);
      }
    }
    return current;
  }

  static PublicDemoAggregate _applyPrivacy(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    final style = policy.privacy;
    if (style == PublicDemoPrivacyStyle.none) return aggregate;
    var current = aggregate;
    final pmarkTime = switch (style) {
      PublicDemoPrivacyStyle.none => false,
      PublicDemoPrivacyStyle.early =>
        current.state.month >= PublicDemoPrivacy.firstApplyMonth,
      PublicDemoPrivacyStyle.whenOffered ||
      PublicDemoPrivacyStyle.withIsms => current.privacyOfferOpen,
      // 余裕があるときだけ（手元資金が申請費用の6倍以上）.
      PublicDemoPrivacyStyle.ifRich =>
        current.privacyOfferOpen &&
            current.state.cash >= PublicDemoCertKind.pmark.applyCost * 6,
    };
    if (pmarkTime &&
        current.privacyCert.appliedMonthOf(PublicDemoCertKind.pmark) == null &&
        current.certApplyBlockers(PublicDemoCertKind.pmark).isEmpty) {
      current = current.applyForCertification(PublicDemoCertKind.pmark);
      _onStep?.call(current);
    }
    if (style == PublicDemoPrivacyStyle.withIsms &&
        current.privacyCert.appliedMonthOf(PublicDemoCertKind.isms) == null &&
        current.certApplyBlockers(PublicDemoCertKind.isms).isEmpty &&
        current.state.cash >= PublicDemoCertKind.isms.applyCost * 3) {
      current = current.applyForCertification(PublicDemoCertKind.isms);
      _onStep?.call(current);
    }
    return current;
  }

  /// 業界ニュース（2026-12-20）: 効いている悪いニュースに対応する. 状況を見て
  /// 対応するのは、手元資金に余裕があり、実際に損が出る見込みのときだけ
  /// （影響する分野の取引先が複数の案件を出している／この月に採用する）.
  static PublicDemoAggregate _applyNews(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    final style = PublicDemoNewsStyle.current;
    if (style == PublicDemoNewsStyle.never) return aggregate;
    var current = aggregate;
    for (final item in current.activeNews) {
      if (current.newsResponseBlockReason(item) != null) continue;
      final kind = item.kind;
      final worth =
          style == PublicDemoNewsStyle.always ||
          (current.state.cash >= 3000000 &&
              ((kind.offerDelta < 0 &&
                      current.management.clientBook.clientIds.any(
                        (id) =>
                            kind.affects(
                              PublicDemoClientBook.specialtyFieldFor(id),
                            ) &&
                            current.management.clientBook.kindsFor(id).length >
                                1,
                      )) ||
                  (kind.applicantRoll < 0 &&
                      policy.recruitMonths.contains(
                        PublicDemoCalendar.monthOfYear(current.state.month),
                      ))));
      if (!worth) continue;
      current = current.respondToNews(item.startMonth);
      _onStep?.call(current);
    }
    return current;
  }

  static PublicDemoAggregate _advanceAllPossible(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    var current = aggregate;
    final exhaustedThisMonth = <String>{};
    // 福利厚生パッケージ（2026-12-18）: 見直せる月に、決めた段階へ変える.
    if (current.canReviewWelfare &&
        current.welfarePackage != policy.welfare &&
        current.welfareChangeBlockers(policy.welfare).isEmpty) {
      current = current.changeWelfare(policy.welfare);
      _onStep?.call(current);
    }
    // Pマーク／ISMS（2026-12-20）: 方針に合わせて申請する.
    current = _applyPrivacy(current, policy);
    // 受託案件（2026-12-21）: 方針に合わせてオファーを受け、遅れに対応する.
    current = _applyContractWork(current);
    // 業界ニュース（2026-12-20）: 悪いニュースに、方針に合わせて対応する.
    current = _applyNews(current, policy);
    // ひよりの成長（2026-12-20）: 進路イベントで選び、評価ではよい成績なら上げる.
    current = _applyHiyori(current, policy);
    // 外国籍エンジニア（2026-12-20）: 在留資格の更新と日本語研修.
    current = _applyForeign(current, policy);
    // 組織編成（2026-12-20）: 方針に合わせてグループ・リーダー・手当を決める.
    current = _applyOrganization(current, policy);
    // BP人材（2026-12-18）: いつもBP優先なら、自社の営業より先に出す.
    if (policy.partnerStyle == PublicDemoPartnerStyle.always) {
      current = _proposePartners(current);
    }
    while (true) {
      final afterFree = _advanceFreeSteps(current, policy, exhaustedThisMonth);
      final progressedFree = !identical(afterFree, current);
      current = afterFree;
      if (current.state.salesRemaining <= 0 ||
          current.state.fiscalYearCompleted) {
        if (!progressedFree) break;
        continue;
      }
      final afterSlot = _spendOneSlot(current, exhaustedThisMonth, policy);
      if (identical(afterSlot, current) && !progressedFree) break;
      current = afterSlot;
      _onStep?.call(current);
    }
    // A 行動 left over after the pipeline goes to 新規開拓.
    final prospected = _maybeProspect(current);
    if (!identical(prospected, current)) {
      current = prospected;
      _onStep?.call(current);
    }
    // BP人材（2026-12-18）: 余った行動でBPを出す.
    if (policy.partnerStyle == PublicDemoPartnerStyle.spare) {
      current = _proposePartners(current);
    }
    return current;
  }

  /// BP人材（2026-12-18）: 紹介された協力会社の人を、見込みのある案件へ
  /// 出せるだけ出す（受かりそうな人から。見込みが低い、支払いに資金が
  /// 足りないときは出さない）.
  static PublicDemoAggregate _proposePartners(PublicDemoAggregate aggregate) {
    var current = aggregate;
    while (true) {
      PublicDemoPartnerPlan? best;
      for (final candidate in current.partnerCandidates) {
        if (current.partnerBlockReason(candidate.id) != null) continue;
        final plan = current.bestPartnerPlanFor(candidate);
        if (plan == null || plan.chance < _minPartnerChance) continue;
        if (current.state.cash < plan.payment * 2) continue;
        if (best == null || plan.expectedGross > best.expectedGross) {
          best = plan;
        }
      }
      if (best == null) return current;
      current = current.proposePartner(best.candidate.id, best.projectId);
      _onStep?.call(current);
    }
  }

  static const _minPartnerChance = 30;

  static PublicDemoAggregate _advanceFreeSteps(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
    Set<String> exhaustedThisMonth,
  ) {
    var current = aggregate;
    var changed = true;
    while (changed) {
      changed = false;
      for (final engineer in current.workflow.engineers) {
        final before = current;
        switch (engineer.stage) {
          case PublicDemoSalesStage.waiting:
            current = current.startSkillSheetReview(engineer.id);
          case PublicDemoSalesStage.skillSheet:
          case PublicDemoSalesStage.partnerInterviewFailed:
          case PublicDemoSalesStage.clientInterviewFailed:
            current = current.beginSelling(engineer.id);
          case PublicDemoSalesStage.selling:
            // 序盤の選択肢（2026-12-16）: the player picks one of this
            // month's offers for the engineer — the best expected value
            // among the ones still open to them — and only then introduces.
            final offer = _bestOfferFor(current, engineer.id, policy);
            if (offer == null) break;
            current = current
                .proposeMatch(
                  engineerId: engineer.id,
                  projectId: offer.projectId,
                  padded: offer.padded,
                )
                .introduceProject(engineer.id);
          case PublicDemoSalesStage.introduced
              when _interviewsAlone(current, engineer.id, policy):
            current = current.recordEngineerInterviewResult(
              engineerId: engineer.id,
              type: PublicDemoInterviewType.partner,
              attended: false,
            );
            final aloneStage = current.workflow.engineers
                .firstWhere((candidate) => candidate.id == engineer.id)
                .stage;
            _tally.recordPartner(
              passed: aloneStage == PublicDemoSalesStage.partnerInterviewPassed,
            );
          case PublicDemoSalesStage.partnerInterviewPassed:
            current = current.recordEngineerInterviewResult(
              engineerId: engineer.id,
              type: PublicDemoInterviewType.client,
            );
            final resultStage = current.workflow.engineers
                .firstWhere((candidate) => candidate.id == engineer.id)
                .stage;
            _tally.recordClient(
              passed: resultStage == PublicDemoSalesStage.clientInterviewPassed,
            );
          case PublicDemoSalesStage.clientInterviewPassed:
            // 単価交渉（2026-12-18）: 帳簿の案件は、方針どおりに提示単価で
            // 受けるか交渉してから受注する.
            final offer = current.newContractOfferFor(engineer.id);
            final negotiate =
                offer != null &&
                offer.canNegotiate &&
                switch (policy.rateStyle) {
                  PublicDemoRateStyle.accept => false,
                  PublicDemoRateStyle.always => true,
                  // 見込みが中以上なら交渉する. 低くても、待機の人がほかに
                  // いなくて行動が余っていれば交渉する（行動を使い道のない
                  // ときに回す）.
                  PublicDemoRateStyle.smart =>
                    current.state.salesRemaining >= 2 &&
                        (offer.chance >= 40 ||
                            current.state.engineersWaiting <= 1),
                };
            current = negotiate
                ? current.negotiateNewContractRate(engineer.id)
                : current.recordOrder(engineer.id);
          case PublicDemoSalesStage.introduced:
          case PublicDemoSalesStage.ordered:
            break;
        }
        if (!identical(current, before)) {
          changed = true;
          _onStep?.call(current);
        }
      }
      for (final applicant in current.workflow.applicants) {
        final before = current;
        switch (applicant.stage) {
          case PublicDemoApplicantStage.interviewed:
            // Hire decision: a selective policy only extends the offer to
            // an applicant whose visible-at-this-point signals clear its
            // own bar — real player judgement, never a hidden-field/
            // omniscient shortcut. [PublicDemoApplicant.salesSkillFit] is
            // deliberately EXCLUDED from the pre-hire candidate SkillSheet
            // (see `PublicDemoCandidateSkillSheetDisplayData`'s own class
            // doc) and is only ever revealed during the POST-offer
            // pre-entry sales interviews (上位会社面談/客先面談,
            // `public_demo_01_placeholder_screen.dart`'s own `pi`/`ci`) — a
            // real player deciding whether to extend an offer has never
            // seen it. [interviewScore]/[acceptanceScore] are the real
            // signals a player has at this exact point: both are revealed
            // by 採用面談 (`completeInterview`, the transition into this
            // very `interviewed` stage) — see the same class doc's "each is
            // information the player only ever learns by actually running
            // an interview step" note. [requestedMonthlySalary] is
            // résumé-visible from the moment the applicant appears. A
            // non-selective policy (Growth/Poor decisions) makes an offer
            // to everyone the real [PublicDemoSalaryOfferEvaluator] says
            // would accept, exactly like the original
            // [PublicDemoSeededPlaythroughBot].
            final underHireCap =
                (policy.maxTotalHires == null ||
                    _committedHires(current) < policy.maxTotalHires! * _year) &&
                (policy.maxIdleForOffer == null ||
                    _idleHeadcount(current) < policy.maxIdleForOffer!);
            final foreignOk = switch (policy.foreign) {
              PublicDemoForeignStyle.neutral ||
              PublicDemoForeignStyle.study => true,
              PublicDemoForeignStyle.avoid => !applicant.isForeign,
              PublicDemoForeignStyle.only => applicant.isForeign,
            };
            final passesSelection =
                underHireCap &&
                foreignOk &&
                (!policy.selectiveHiring ||
                    (applicant.interviewScore >= policy.minQualityForHire &&
                        applicant.acceptanceScore >= policy.minQualityForHire &&
                        applicant.requestedMonthlySalary <=
                            policy.maxSalaryForHire &&
                        applicant.experienceMonths >=
                            policy.minExperienceMonthsForHire));
            if (passesSelection) {
              final offer = PublicDemoSalaryOfferEvaluator.evaluateAnnual(
                applicant: applicant,
                annualIncome: policy.offerStyle.annualFor(
                  applicant.requestedAnnual,
                ),
              );
              // 希望どおりは、受けてくれるときだけ提示する（これまでと同じ）.
              // 最安・高めは、受けてくれるか分からなくても提示する.
              if (offer.accepted ||
                  policy.offerStyle != PublicDemoOfferStyle.requested) {
                // オフィス4段階: いっぱいなら、移転できるときだけ移転して採る.
                current = _makeRoom(current, policy);
                current = current.acceptOffer(
                  applicantId: applicant.id,
                  offer: offer,
                  fiscalCloseId: PublicDemoFiscalCloseId.forMonth(
                    current.state.month,
                  ),
                );
              }
            }
          case PublicDemoApplicantStage.offerAccepted:
            // 第4段階: 未経験の若手（小西）は入社前の営業に出られない —
            // the command is a no-op for them, but still returns a new
            // aggregate, which would loop here forever.
            if (applicant.canEnterPreJoinSales) {
              current = current.beginPreEntrySkillSheet(applicant.id);
            }
          case PublicDemoApplicantStage.preEntrySkillSheet:
            current = current.beginPreEntrySelling(applicant.id);
          case PublicDemoApplicantStage.preEntrySelling:
            // 入社前の案件はプレイヤーが選ぶ（2026-12-28）: 受かる案件のうち
            // 単価のいちばん高いもの. 受かる案件がなければ見送る.
            if (current.state.salesRemaining <= 0) break;
            final offers = [
              for (final project in current.preEntryProjectsFor(applicant.id))
                if (current.preEntryOfferFor(applicant.id, project.id)
                    case final offer?)
                  if (offer.passes) offer,
            ]..sort((a, b) => b.monthlyRate.compareTo(a.monthlyRate));
            if (offers.isEmpty) break;
            final introduced = current
                .selectPreEntryProject(applicant.id, offers.first.projectId)
                .introducePreEntryProject(applicant.id);
            // 提案が実際に進んだときだけ反映する.
            if (introduced.workflow.applicants
                    .firstWhere((c) => c.id == applicant.id)
                    .stage !=
                PublicDemoApplicantStage.preEntrySelling) {
              current = introduced;
            }
          case PublicDemoApplicantStage.preEntryPartnerPassed:
            current = current.recordPreEntryClientInterviewResult(applicant.id);
            final clientStage = current.workflow.applicants
                .firstWhere((candidate) => candidate.id == applicant.id)
                .stage;
            if (clientStage != PublicDemoApplicantStage.preEntryPartnerPassed) {
              _tally.recordClient(
                passed:
                    clientStage ==
                    PublicDemoApplicantStage.preEntryClientPassed,
              );
            }
          case PublicDemoApplicantStage.preEntryClientPassed:
            current = current.recordJuneOrder(applicant.id);
          case PublicDemoApplicantStage.preEntryPartnerFailed:
          case PublicDemoApplicantStage.preEntryClientFailed:
            break;
          case PublicDemoApplicantStage.applied:
          case PublicDemoApplicantStage.resumeReviewed:
          case PublicDemoApplicantStage.rejected:
          case PublicDemoApplicantStage.offerDeclined:
          case PublicDemoApplicantStage.preEntryIntroduced:
          case PublicDemoApplicantStage.juneOrdered:
            break;
        }
        if (!identical(current, before)) {
          changed = true;
          _onStep?.call(current);
        }
      }
    }
    return current;
  }

  /// The offer a sensible player would pick for [engineerId] this month:
  /// open to them (not blocked), highest chance × monthly rate. `null`
  /// when nothing is open (the founder gate, a same-month rejection on
  /// every offer, every seat taken).
  static ({String projectId, bool padded})? _bestOfferFor(
    PublicDemoAggregate aggregate,
    String engineerId,
    PublicDemoStrategyPolicy policy,
  ) {
    ({String projectId, bool padded})? best;
    var bestValue = -1.0;
    for (final project in aggregate.projectCandidatesForMonth(
      aggregate.state.month,
    )) {
      if (aggregate.proposalBlockReason(engineerId, project.id) != null) {
        continue;
      }
      final honest = aggregate.offerFitFor(
        engineerId,
        project.id,
        padded: false,
      );
      if (honest == null) continue;
      // スキルシートの「盛り」: 方針どおりに盛るかを決め、盛るなら盛った
      // 見込みと単価で比べる（突っ込まれる・ばれるリスクは見ない＝盛りっぱなし）.
      final pad =
          PublicDemoClientBook.isBookProjectId(project.id) &&
          switch (policy.padding) {
            PublicDemoPaddingStyle.never => false,
            PublicDemoPaddingStyle.always => true,
            PublicDemoPaddingStyle.whenShort => honest.shortMonths > 0,
          };
      final fit = pad
          ? aggregate.offerFitFor(engineerId, project.id, padded: true)!
          : honest;
      final rate =
          project.monthlyRate +
          (pad ? PublicDemoSkillSheetPadding.rateBump : 0);
      var value = fit.chance * rate.toDouble();
      // 分野の狙い（2026-12-20・検証用）: 決めた分野の会社の案件を優先する.
      final focus = PublicDemoFieldFocus.current;
      final parsed = PublicDemoClientBook.parseId(project.id);
      if (focus != null &&
          parsed != null &&
          PublicDemoClientBook.specialtyFieldFor(parsed.clientId) == focus) {
        value += 1e12;
      }
      // 市場の常駐化（2026-12-24・検証用）: 勤務形態の狙い.
      value += switch (PublicDemoWorkStyleFocus.current) {
        null => 0,
        PublicDemoWorkStyleChoice.onsite =>
          switch (project.project.remotePolicy) {
            RemotePolicy.onsite => 2e12,
            RemotePolicy.weeklyThree => 1e12,
            _ => 0,
          },
        PublicDemoWorkStyleChoice.remote =>
          switch (project.project.remotePolicy) {
            RemotePolicy.remote => 2e12,
            RemotePolicy.hybrid => 1e12,
            _ => 0,
          },
        PublicDemoWorkStyleChoice.fit =>
          aggregate
                      .workPreferenceFor(engineerId)
                      .fitFor(
                        PublicDemoWorkStyle.of(project.project.remotePolicy),
                      ) ==
                  PublicDemoWorkFit.ok
              ? 1e12
              : 0,
      };
      if (value > bestValue) {
        bestValue = value;
        best = (projectId: project.id, padded: pad);
      }
    }
    return best;
  }

  /// 新規開拓: start a prospect when the company has room for one. The
  /// type follows the roster — a team project only pays with two idle
  /// people, a premium one wants an experienced engineer.
  static PublicDemoAggregate _maybeProspect(PublicDemoAggregate aggregate) {
    if (!aggregate.canStartProspecting) return aggregate;
    // 分野の狙い（2026-12-20・検証用）: 決めた分野の会社が開拓できるなら、まず
    // その会社を開拓する（いつもその分野を育てる人）.
    final focus = PublicDemoFieldFocus.current;
    if (focus != null) {
      final pick = aggregate.prospectCandidates
          .where((c) => !c.isPartner && c.field == focus)
          .firstOrNull;
      if (pick != null) return aggregate.startProspectingCompany(pick.id);
    }
    final idle = _idleHeadcount(aggregate);
    final type = idle >= 2
        ? PublicDemoProspectType.team
        : PublicDemoProspectType.easy;
    return aggregate.startProspecting(type);
  }

  /// 面談ミニゲーム（2026-12-17）: [engineerId] の上位会社面談を本人だけで
  /// 受けさせるか（帳簿の案件だけ）.
  static bool _interviewsAlone(
    PublicDemoAggregate aggregate,
    String engineerId,
    PublicDemoStrategyPolicy policy,
  ) {
    final plan = aggregate.interviewPlanFor(engineerId, partner: true);
    if (plan == null) return false;
    return switch (policy.attendStyle) {
      PublicDemoAttendStyle.never => true,
      PublicDemoAttendStyle.smart => plan.prefersAlone,
      _ => false,
    };
  }

  static PublicDemoAggregate _spendOneSlot(
    PublicDemoAggregate aggregate,
    Set<String> exhaustedThisMonth,
    PublicDemoStrategyPolicy policy,
  ) {
    for (final engineer in aggregate.workflow.engineers) {
      if (engineer.stage == PublicDemoSalesStage.introduced &&
          !exhaustedThisMonth.contains(engineer.id)) {
        final plan = aggregate.interviewPlanFor(engineer.id, partner: true);
        final next = aggregate.recordEngineerInterviewResult(
          engineerId: engineer.id,
          type: PublicDemoInterviewType.partner,
          attended: !_interviewsAlone(aggregate, engineer.id, policy),
          moves:
              plan != null &&
                  policy.attendStyle == PublicDemoAttendStyle.overSupport
              ? [
                  for (final _ in plan.questions)
                    PublicDemoInterviewMove.support,
                ]
              : null,
        );
        final resultStage = next.workflow.engineers
            .firstWhere((candidate) => candidate.id == engineer.id)
            .stage;
        _tally.recordPartner(
          passed: resultStage == PublicDemoSalesStage.partnerInterviewPassed,
        );
        return next;
      }
    }
    for (final applicant in aggregate.workflow.applicants) {
      if (applicant.stage == PublicDemoApplicantStage.applied &&
          _hasRoomToHire(aggregate, policy)) {
        final result = aggregate.completeInterview(applicant.id);
        return result.aggregate;
      }
    }
    for (final applicant in aggregate.workflow.applicants) {
      if (applicant.stage == PublicDemoApplicantStage.preEntryIntroduced) {
        final next = aggregate.recordPreEntryPartnerInterviewResult(
          applicant.id,
        );
        final stage = next.workflow.applicants
            .firstWhere((candidate) => candidate.id == applicant.id)
            .stage;
        _tally.recordPartner(
          passed: stage == PublicDemoApplicantStage.preEntryPartnerPassed,
        );
        return next;
      }
    }
    return aggregate;
  }

  /// オフィス4段階: いっぱいなら、ひとつ上の段階へ移る. 規律のある方針は
  /// 移転後も「[PublicDemoStrategyPolicy.officeMoveReserveMonths]か月分の
  /// 支払い＋余裕資金」が残るときだけ移る. 「判断ミス多め」
  /// （[PublicDemoStrategyPolicy.ignoreCashBufferForRecruitment]）は払える
  /// かぎり移る.
  static PublicDemoAggregate _makeRoom(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    final next = aggregate.officeStage.next;
    if (!aggregate.officeIsFull || next == null) return aggregate;
    if (aggregate.officeMoveBlockers(next).isNotEmpty) return aggregate;
    if (!_canAffordMove(aggregate, policy)) return aggregate;
    return aggregate.moveOffice(next);
  }

  static bool _canAffordMove(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    final next = aggregate.officeStage.next;
    if (next == null) return false;
    final after = aggregate.state.cash - aggregate.officeMoveCostTo(next);
    if (policy.ignoreCashBufferForRecruitment) return after >= 0;
    return after >=
        _monthlyExpensesFor(aggregate) * policy.officeMoveReserveMonths +
            policy.cashBufferForDiscretionarySpend;
  }

  /// オフィス4段階: 今の人数で、もう1人採れる見込みがあるか（空きがある、
  /// または移転できる）. 規律のある方針は、見込みがないあいだ求人も面接も
  /// しない. 「判断ミス多め」は気にせず続ける.
  static bool _hasRoomToHire(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) =>
      policy.ignoreCashBufferForRecruitment ||
      !aggregate.officeIsFull ||
      _canAffordMove(aggregate, policy);

  /// 再設計 第2段階: this month's management decisions — hire the sales
  /// rep, propose a lead/team project, hold 1on1s for anyone under a
  /// departure warning, and choose how to renew the contracts ending now.
  /// 自社開発（2026-12-21）: 方針どおりに始める・撤退する.
  static PublicDemoAggregate _manageInHouse(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    final style = policy.inHouseStyle;
    if (style == PublicDemoInHouseStyle.skip) return aggregate;
    var current = aggregate;
    final running = current.inHouseCurrent;
    if (running != null) {
      if (style != PublicDemoInHouseStyle.judged) return current;
      // 見極める: 3か月たって、手応えが「いまひとつ」以下ばかりなら撤退する.
      final feels = running.feelsThrough(current.state.month - 1);
      if (feels.length >= 3) {
        final good = feels
            .where(
              (f) =>
                  f == PublicDemoInHouseFeel.great ||
                  f == PublicDemoInHouseFeel.good,
            )
            .length;
        final bad = feels.where((f) => f == PublicDemoInHouseFeel.bad).length;
        if (good == 0 && bad >= 2) return current.withdrawInHouse();
      }
      return current;
    }
    if (!current.inHouseUnlocked) return current;
    final candidates = current.inHouseCandidateIds;
    if (candidates.isEmpty) return current;
    switch (style) {
      case PublicDemoInHouseStyle.skip:
        return current;
      case PublicDemoInHouseStyle.alwaysTool:
      case PublicDemoInHouseStyle.alwaysApp:
      case PublicDemoInHouseStyle.alwaysAi:
        final theme = switch (style) {
          PublicDemoInHouseStyle.alwaysTool =>
            PublicDemoInHouseTheme.businessTool,
          PublicDemoInHouseStyle.alwaysApp => PublicDemoInHouseTheme.mobileApp,
          _ => PublicDemoInHouseTheme.aiService,
        };
        return current.startInHouse(theme, [candidates.first]);
      case PublicDemoInHouseStyle.judged:
        // 時間: リリースのあと、収益が3か月以上入る見込み.
        final month = current.state.month;
        if (month + PublicDemoInHouse.devMonths + 2 >
            current.state.runEndMonth) {
          return current;
        }
        // 資金: 開発の6か月ぶんの開発費を払っても、まだ余裕がある.
        if (current.state.cash < 5000000) return current;
        // 稼ぎ頭は回さない（直近の単価が高い人）。分かっている相性だけで、
        // 収益の見込みが一番大きい（人・テーマ）を選ぶ.
        PublicDemoInHouseTheme? bestTheme;
        String? bestId;
        double bestValue = 0;
        for (final id in candidates) {
          final rate = current.inHouseRecentRateOf(id);
          if (rate != null && rate >= 900000) continue;
          final member = current.inHouseMemberOf(id);
          for (final theme in PublicDemoInHouseTheme.values) {
            final fit = PublicDemoInHouse.teamFit(theme, [
              member,
            ], knownOnly: true);
            if (PublicDemoInHouse.oddsForFit(fit) ==
                PublicDemoInHouseOdds.low) {
              continue;
            }
            final chances = PublicDemoInHouse.chancesForFit(theme, fit);
            final value =
                chances.hit * theme.hitRevenue +
                chances.modest * theme.modestRevenue -
                100 * theme.monthlyFeePerPerson * 0.5;
            if (bestTheme == null || value > bestValue) {
              bestTheme = theme;
              bestId = id;
              bestValue = value;
            }
          }
        }
        if (bestTheme == null || bestId == null) return current;
        return current.startInHouse(bestTheme, [bestId]);
    }
  }

  static PublicDemoAggregate _manage(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    var current = aggregate;
    final month = current.state.month;
    if (current.state.isCloseBlocked) return current;

    // 定年・再雇用は、ほかの判断より先に決める.
    current = _applyRetirement(current);

    // 紹介手当（2026-12-27）: 決めた額にする（資金不足で上げられなければ次の月）.
    current = current.changeReferralAllowance(referralStyle);

    // 自社開発（2026-12-21）: 担当は、営業より先に決める.
    current = _manageInHouse(current, policy);

    // 帰社日（2026-12-17）: 決めた方針を毎月選ぶ（行動は使わない）.
    final returnDay = _returnDayChoice(current, policy);
    if (returnDay != null) {
      current = current.chooseReturnDay(returnDay);
      current = _chooseReturnDayActivity(current);
    }

    // 営業担当の応募者（2026-12-17）: [salesRepHireMonth] 以降に営業の
    // 応募が来ていれば、面接（行動1）して採用を提示する.
    final repFrom = policy.salesRepHireMonth;
    if (repFrom != null && month >= repFrom) {
      current = _recruitAndHireSales(current, policy);
    }

    // 再設計 第4段階: this month's random event.
    if (current.randomEventIsOpen && !policy.ignoreRandomEvents) {
      final choice = _randomEventChoice(current, policy);
      if (choice != null) current = current.chooseRandomEventOption(choice);
    }

    // 撤退・契約終了・相談（2026-12-18）: 人を大事にする方針は、相談の話を
    // 聞いて理由に合う手で引き留め、即日退職で空いた現場に代わりを当てる.
    // 1on1をしない方針（判断ミス多めなど）は、そのまま続けるよう伝える.
    current = _answerConsultations(current, policy);
    current = _answerTroubles(current, policy);
    current = _answerLife(current, policy);
    current = _entertainContacts(current, policy, spareOnly: false);
    if (policy.useOneOnOne) {
      for (final vacancy in current.openVacancies) {
        if (current.vacancyBlockReason(vacancy) != null) continue;
        final staffed = current.fillVacancyWithStaff(vacancy.key);
        current = identical(staffed, current)
            ? current.fillVacancyWithPartner(vacancy.key)
            : staffed;
      }
    }

    if (policy.pursueTeamProjects) {
      // The bigger team project first: a Lv4 leader is the scarce piece.
      for (final kind in PublicDemoTeamProjectKind.values.reversed) {
        final members = PublicDemoTeamProject.suggestedMembers(
          state: current.state,
          workflow: current.workflow,
          kind: kind,
        );
        if (members == null) continue;
        if (current.teamProjectBlockers(kind, members).isNotEmpty) continue;
        current = current.proposeTeamProject(kind, members);
      }
    }

    if (policy.useOneOnOne) {
      final satisfaction = current.satisfactionByEngineerId;
      final ids = [...satisfaction.keys]
        ..sort((a, b) => satisfaction[a]!.compareTo(satisfaction[b]!));
      // 1on1 spends a 手番 that 面談同席 also needs. While anyone is
      // waiting for a project, placing them comes first: only a departure
      // warning is worth the 手番 then. A preventive 1on1 for low
      // satisfaction waits for a month with nobody on the bench.
      final benchEmpty = current.state.engineersWaiting <= 0;
      for (final id in ids) {
        final sat = satisfaction[id]!;
        final warned = current.management.isWarned(id);
        if (!warned &&
            (!benchEmpty || sat >= policy.oneOnOneBelowSatisfaction)) {
          continue;
        }
        current = current.holdOneOnOne(id);
      }
    }

    final satisfaction = current.satisfactionByEngineerId;
    for (final assignment in current.contractsEndingThisMonth) {
      final sat = satisfaction[assignment.engineerId] ?? 50;
      final relation = assignment.clientRelation ?? 50;
      final negotiate = switch (policy.renewalStyle) {
        PublicDemoRenewalStyle.keep => false,
        PublicDemoRenewalStyle.careful => relation >= 65 && sat >= 60,
        PublicDemoRenewalStyle.aggressive => relation >= 55 && sat >= 50,
        PublicDemoRenewalStyle.always => true,
      };
      // A raise negotiation spends a 手番 too; with someone on the bench
      // a sensible player keeps it for placing them (判断ミス多め doesn't).
      final benchWaiting = current.state.engineersWaiting > 0;
      if (benchWaiting &&
          policy.renewalStyle != PublicDemoRenewalStyle.always) {
        continue;
      }
      if (negotiate) {
        current = current.setRenewalChoice(
          assignment.engineerId,
          PublicDemoRenewalChoice.negotiateRaise,
        );
      }
    }
    // 兆候のある出来事（2027-01-01）: 待機の人がいなければ備える。採用を進める
    // 方針は、行動を面談と営業に残す.
    if (current.currentEventSign != null &&
        !policy.ignoreRandomEvents &&
        policy.recruitMonths.isEmpty &&
        current.state.engineersWaiting <= 0) {
      current = current.prepareForEventSign();
    }
    return current;
  }

  /// トラブルイベント（2026-12-18）: 人を大事にする方針は、行動とお金が
  /// 足りる限り、いちばん質のよい対応を選ぶ（上から順に試す）. 1on1を
  /// しない方針（判断ミス多めなど）は、トラブルを放置する.
  static PublicDemoAggregate _answerTroubles(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    if (!policy.useOneOnOne) return aggregate;
    var current = aggregate;
    for (final trouble in current.openTroubles) {
      for (final response in trouble.kind.responses) {
        if (response.isLeave) continue;
        if (current.troubleBlockReason(trouble.engineerId, response.id) ==
            null) {
          current = current.respondToTrouble(trouble.engineerId, response.id);
          break;
        }
      }
    }
    return current;
  }

  /// 営業の複数採用（2026-12-20）: [PublicDemoSalesStyle] の方針で、営業の求人を
  /// 出し、面接して、採用するかを決める.
  static PublicDemoAggregate _recruitAndHireSales(
    PublicDemoAggregate input,
    PublicDemoStrategyPolicy policy,
  ) {
    var current = input;
    final style = PublicDemoSalesStyle.current;
    final applicant = current.management.salesApplicant;
    if (applicant == null) {
      if (current.management.salesStaffCount >= style.target) return current;
      final paid = current.state.cash >= 1500000;
      if (current.salesRecruitBlockReason(paid: paid) == null) {
        current = current.recruitSalesJob(paid: paid);
      }
      return current;
    }
    if (!applicant.interviewed && current.state.salesRemaining > 0) {
      current = current.interviewSalesApplicant();
    }
    final met = current.management.salesApplicant;
    if (met == null || !met.interviewed) return current;
    final gain = PublicDemoSalesRep.capacityGainFor(
      current.state,
      met.abilities,
    );
    if (current.management.salesStaffCount < style.target &&
        style.accepts(gain: gain, salary: met.requestedSalary)) {
      return _makeRoom(
        current,
        PublicDemoStrategyPolicy.standard,
      ).offerSalesApplicant(
        annualIncome: policy.offerStyle.annualFor(met.requestedAnnual),
      );
    }
    return current.declineSalesApplicant();
  }

  /// 私生活エピソード（2026-12-20）: [PublicDemoLifeStyle] の方針で答える.
  /// 1on1をしない方針（判断ミス多めなど）は答えない（何もしない）.
  static PublicDemoAggregate _answerLife(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    if (!policy.useOneOnOne ||
        PublicDemoLifeStyle.current == PublicDemoLifeStyle.never) {
      return aggregate;
    }
    var current = aggregate;
    for (final episode in current.openLifeEpisodes) {
      final id = episode.engineerId;
      final kind = episode.kind;
      final satisfaction = current.satisfactionByEngineerId[id] ?? 50;
      final order = switch (PublicDemoLifeStyle.current) {
        PublicDemoLifeStyle.gift => [PublicDemoLifeKind.giftId],
        PublicDemoLifeStyle.leave => [PublicDemoLifeKind.leaveId],
        // 状況を見る: 困る話は必ず対応（行動が余っていれば休み、なければお金）。
        // 良い話は、満足度が低い人か、お金に余裕があるときだけ祝う.
        _ =>
          kind.good
              ? (satisfaction < 60 || current.state.cash > 4000000
                    ? [PublicDemoLifeKind.giftId]
                    : <String>[])
              : (current.state.salesRemaining >= 2
                    ? [PublicDemoLifeKind.leaveId, PublicDemoLifeKind.giftId]
                    : [PublicDemoLifeKind.giftId, PublicDemoLifeKind.leaveId]),
      };
      for (final option in order) {
        if (current.lifeBlockReason(id, option) == null) {
          current = current.respondToLife(id, option);
          break;
        }
      }
    }
    return current;
  }

  /// 撤退・契約終了・相談（2026-12-18）: 今月来ている相談への答え.
  static PublicDemoAggregate _answerConsultations(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    var current = aggregate;
    for (final consultation in current.openConsultations) {
      final id = consultation.engineerId;
      if (!policy.useOneOnOne) {
        current = current.respondToConsultation(
          id,
          PublicDemoConsultationResponse.keepGoing,
        );
        continue;
      }
      current = current.listenToConsultation(id);
      if (!(current.consultationOf(id)?.heard ?? false)) continue;
      // 現場を変えると売上が止まるので、稼働中の人は研修か昇給で引き留める
      // （理由に合う手より満足度の上がりは小さい）.
      final matched = consultation.reason.remedy;
      final order = [
        if (matched != PublicDemoRetentionRemedy.reassign) matched,
        PublicDemoRetentionRemedy.training,
        PublicDemoRetentionRemedy.raise,
      ];
      for (final remedy in order) {
        if (current.remedyBlockReason(id, remedy) == null) {
          current = current.retainWith(id, remedy);
          break;
        }
      }
    }
    return current;
  }

  /// 検証用（2026-12-20）: 帰社日のやることを固定する. null なら、退職者が
  /// いれば退職者挨拶、いなければやらない.
  static PublicDemoReturnDayActivity? debugFixedReturnDayActivity;

  static PublicDemoAggregate _chooseReturnDayActivity(
    PublicDemoAggregate aggregate,
  ) {
    final fixed = debugFixedReturnDayActivity;
    if (fixed != null &&
        aggregate.returnDayActivityBlockReason(fixed) == null) {
      return aggregate.chooseReturnDayActivity(fixed);
    }
    if (aggregate.returnDayActivityBlockReason(
          PublicDemoReturnDayActivity.farewell,
        ) ==
        null) {
      return aggregate.chooseReturnDayActivity(
        PublicDemoReturnDayActivity.farewell,
      );
    }
    return aggregate;
  }

  /// 帰社日（2026-12-17）: [policy] が今月選ぶ方針（選ばないなら null）.
  /// 状況で選ぶ方針は、満足度の増減（不満の大きい人ほど重く見る）と
  /// お金を比べて、いちばんよいものを選ぶ.
  static PublicDemoReturnDayPolicy? _returnDayChoice(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    if (aggregate.returnDayBlockReason != null) return null;
    final fixed = switch (policy.returnDay) {
      PublicDemoReturnDayStyle.none => null,
      PublicDemoReturnDayStyle.forced => PublicDemoReturnDayPolicy.forced,
      PublicDemoReturnDayStyle.voluntary => PublicDemoReturnDayPolicy.voluntary,
      PublicDemoReturnDayStyle.onlineHybrid =>
        PublicDemoReturnDayPolicy.onlineHybrid,
      PublicDemoReturnDayStyle.abolished => PublicDemoReturnDayPolicy.abolished,
      PublicDemoReturnDayStyle.adaptive => null,
    };
    if (policy.returnDay != PublicDemoReturnDayStyle.adaptive) return fixed;
    final satisfaction = aggregate.satisfactionByEngineerId;
    PublicDemoReturnDayPolicy? best;
    var bestValue = 0.0;
    for (final option in PublicDemoReturnDayPolicy.values) {
      var value = -aggregate.returnDayCostOf(option) / 2500;
      for (final person in aggregate.returnDayPreview(option)) {
        final sat = satisfaction[person.engineerId] ?? 50;
        value += person.satisfactionDelta * (sat < 60 ? 2 : 1);
      }
      if (best == null || value > bestValue) {
        best = option;
        bestValue = value;
      }
    }
    return best;
  }

  /// 再設計 第4段階: how a sensible player answers the month's random
  /// event (`null` = leave it). A policy without 1on1s spends nothing on
  /// people (引き抜き・体調・資格 are left alone) — that is what the 1on1
  /// comparison measures.
  /// 残り8件の出来事にお金を出してよい現金の下限（1か月の固定費を少し超える額）.
  /// これを割る月は、行動で済む手か、何もしないを選ぶ.
  static const int _goodEventCashFloor = 1500000;

  static String? _randomEventChoice(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    final event = aggregate.currentRandomEvent;
    if (event == null) return null;
    final state = aggregate.state;
    final options = {
      for (final option in aggregate.randomEventOptions)
        if (option.disabledReason == null) option.id: option,
    };
    final turns = state.salesRemaining > 0;
    // 待機の人がいない月の行動（営業に回さなくてよい行動）.
    final freeTurn = turns && state.engineersWaiting <= 0;
    bool affordable(String id) =>
        options.containsKey(id) &&
        state.cash - (options[id]!.cost) >=
            policy.cashBufferForDiscretionarySpend;
    // 残り8件: お金を出すのは、現金に余裕がある月だけ.
    bool spareCash(String id) =>
        affordable(id) && state.cash - options[id]!.cost >= _goodEventCashFloor;
    final relation =
        aggregate.workflow.assignments
            .where((a) => a.engineerId == event.clientEngineerId)
            .firstOrNull
            ?.clientRelation ??
        50;
    final sat = aggregate.satisfactionByEngineerId[event.targetId] ?? 50;
    final peopleCare = policy.useOneOnOne;
    switch (event.kind) {
      case PublicDemoRandomEventKind.poachRumor:
        if (!peopleCare) return null;
        if (turns) return 'talk';
        return spareCash('allowance') ? 'allowance' : null;
      case PublicDemoRandomEventKind.referral:
        final hiring =
            policy.recruitMonths.isNotEmpty &&
            (policy.maxTotalHires == null ||
                _committedHires(aggregate) < policy.maxTotalHires! * _year);
        return hiring && affordable('meet') ? 'meet' : null;
      case PublicDemoRandomEventKind.illness:
        if (!peopleCare) return null;
        if (turns && relation >= 60) return 'lighten';
        return affordable('rest') ? 'rest' : null;
      case PublicDemoRandomEventKind.certification:
        if (!peopleCare) return null;
        if (turns && state.engineersWaiting <= 0) return 'study';
        return affordable('exam') ? 'exam' : null;
      case PublicDemoRandomEventKind.budgetCut:
        if (turns && relation >= 45) return 'negotiate';
        return 'meetHalfway';
      case PublicDemoRandomEventKind.staffRequest:
        return turns ? 'send' : 'decline';
      case PublicDemoRandomEventKind.fireSupport:
        if (turns && options.containsKey('sendWaiting')) return 'sendWaiting';
        return sat >= 55 ? 'stretch' : null;
      case PublicDemoRandomEventKind.earlyEnd:
        if (turns && relation >= 50) return 'visit';
        return 'discount';
      case PublicDemoRandomEventKind.taxAdvice:
        return affordable('advisor') ? 'advisor' : null;
      case PublicDemoRandomEventKind.extraLoan:
        return state.cash < 500000 ? 'borrow' : null;
      // 残り8件（2026-12-17）. 待機の人がいる月は、行動を営業に回す
      // （お金で済む手があればそちらを選ぶ）.
      case PublicDemoRandomEventKind.summerHeat:
        if (!peopleCare) return null;
        if (freeTurn && relation >= 60) return 'consult';
        return affordable('allowance') ? 'allowance' : null;
      case PublicDemoRandomEventKind.yearEndParty:
        if (!peopleCare) return null;
        return spareCash('companyPaid') ? 'companyPaid' : null;
      case PublicDemoRandomEventKind.fiscalRush:
        if (turns && options.containsKey('sendWaiting')) return 'sendWaiting';
        final workerSat =
            aggregate.satisfactionByEngineerId[event.clientEngineerId] ?? 50;
        return options.containsKey('overtime') && workerSat >= 55
            ? 'overtime'
            : null;
      case PublicDemoRandomEventKind.clientReorg:
        if (freeTurn && relation >= 50) return 'greet';
        if (spareCash('handover')) return 'handover';
        return turns ? 'greet' : null;
      case PublicDemoRandomEventKind.lifeEvent:
        if (!peopleCare) return null;
        if (spareCash('gift')) return 'gift';
        return freeTurn ? 'leave' : null;
      case PublicDemoRandomEventKind.certPassed:
        if (freeTurn && options.containsKey('raise')) return 'raise';
        return peopleCare && spareCash('bonus') ? 'bonus' : null;
      case PublicDemoRandomEventKind.clientBankruptcy:
        if (freeTurn && relation >= 60) return 'prepay';
        if (spareCash('insurance')) return 'insurance';
        return turns ? 'prepay' : null;
      case PublicDemoRandomEventKind.companyTrip:
        return _tripChoice(policy.tripStyle, peopleCare, spareCash, options);
      case PublicDemoRandomEventKind.rateRevision:
        if (freeTurn && options.containsKey('negotiate')) return 'negotiate';
        return options.containsKey('accept') ? 'accept' : null;
      case PublicDemoRandomEventKind.sideJobRequest:
        if (freeTurn && options.containsKey('conditional')) return 'conditional';
        return peopleCare && spareCash('allowance') ? 'allowance' : null;
      case PublicDemoRandomEventKind.latePayment:
        if (event.good) return freeTurn ? 'thank' : null;
        if (freeTurn && options.containsKey('chase')) return 'chase';
        // 現金が少ないときだけ、分割で半分を今月に受け取る.
        return state.cash < _goodEventCashFloor &&
                options.containsKey('installment')
            ? 'installment'
            : null;
      case PublicDemoRandomEventKind.hiringMarket:
        final hiring =
            policy.recruitMonths.isNotEmpty &&
            (policy.maxTotalHires == null ||
                _committedHires(aggregate) < policy.maxTotalHires! * _year);
        if (hiring && affordable('now')) return 'now';
        return peopleCare && spareCash('care') ? 'care' : null;
      case PublicDemoRandomEventKind.poachDrive:
        if (!peopleCare) return null;
        if (freeTurn) return 'talkAll';
        if (spareCash('bonusAll')) return 'bonusAll';
        return turns ? 'talkAll' : null;
    }
  }

  /// 社員旅行（2026-12-20）: 方針に合う行き先（やらないなら null＝見送り）.
  static String? _tripChoice(
    PublicDemoTripStyle style,
    bool peopleCare,
    bool Function(String id) spareCash,
    Map<String, PublicDemoRandomEventOption> options,
  ) {
    switch (style) {
      case PublicDemoTripStyle.skip:
        return null;
      case PublicDemoTripStyle.near:
        return options.containsKey('near') ? 'near' : null;
      case PublicDemoTripStyle.onsen:
        return options.containsKey('onsen') ? 'onsen' : null;
      case PublicDemoTripStyle.far:
        return options.containsKey('far') ? 'far' : null;
      case PublicDemoTripStyle.situational:
        // 人を大事にする方針で、手元資金に余裕がある年だけやる（余裕に合わせて
        // 行き先を選ぶ）.
        if (!peopleCare) return null;
        for (final id in const ['onsen', 'near']) {
          if (spareCash(id)) return id;
        }
        return null;
    }
  }

  static PublicDemoAggregate _maybeRecruit(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy,
  ) {
    if (aggregate.state.isFinanciallyRestricted) return aggregate;
    if (!aggregate.recruitmentUnlocked) return aggregate;
    if (!aggregate.state.canUseRecruitmentMediaInMonth(aggregate.state.month)) {
      return aggregate;
    }
    if (!_hasRoomToHire(aggregate, policy)) return aggregate;
    const medium = PublicDemoRecruitmentMedium.engineer;
    if (!policy.ignoreCashBufferForRecruitment &&
        aggregate.state.cash - medium.cost <
            policy.cashBufferForDiscretionarySpend) {
      return aggregate;
    }
    if (aggregate.state.cash < medium.cost) return aggregate;
    final result = aggregate.recruit(medium);
    return result.aggregate ?? aggregate;
  }

  static PublicDemoAggregate _trainThenAdvance(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy, {
    required void Function(int cost) onTrainingSpend,
  }) {
    var current = aggregate;
    if (policy.trainWaitingEngineers) {
      final assignedIds = current.workflow.assignedEngineerIds(
        month: current.state.month,
      );
      for (final engineer in current.workflow.engineers) {
        if (assignedIds.contains(engineer.id)) continue;
        if (current.state.trainingSelections.containsKey(engineer.id)) continue;
        if (!current.trainingUnlockedFor(engineer.id)) continue;
        if (current.state.isFinanciallyRestricted) continue;
        if (!policy.ignoreCashBufferForRecruitment &&
            current.state.cash - 30000 <
                policy.cashBufferForDiscretionarySpend) {
          continue;
        }
        if (current.state.cash < 30000) continue;
        final before = current.state.cash;
        current = current.selectInternalTraining(engineer.id);
        onTrainingSpend(before - current.state.cash);
      }
    }
    return _entertainContacts(
      _advanceAllPossible(current, policy),
      policy,
      spareOnly: true,
    );
  }

  /// 客先担当者（2026-12-20）: [PublicDemoContactStyle] の方針で接待する.
  /// [spareOnly] は営業の仕事を終えたあとの余った行動で、そうでなければ
  /// 月の初めに行動を先に使う.
  static PublicDemoAggregate _entertainContacts(
    PublicDemoAggregate aggregate,
    PublicDemoStrategyPolicy policy, {
    required bool spareOnly,
  }) {
    if (!policy.useOneOnOne) return aggregate;
    final style = PublicDemoContactStyle.current;
    if (style == PublicDemoContactStyle.never ||
        (style == PublicDemoContactStyle.smart) != spareOnly) {
      return aggregate;
    }
    var current = aggregate;
    for (var i = 0; i < 2; i++) {
      final clientId = current.entertainCandidate;
      if (clientId == null ||
          current.entertainBlockReason(clientId) != null ||
          (spareOnly && current.state.cash < 3000000)) {
        break;
      }
      current = current.entertainContact(clientId);
    }
    return current;
  }

  static PublicDemoAggregate _decideJulyContinuation(
    PublicDemoAggregate aggregate,
  ) {
    var current = aggregate;
    for (final assignment in current.workflow.assignments) {
      if (assignment.nextOrderStatus != PublicDemoNextOrderStatus.undecided) {
        continue;
      }
      final willOffer = assignment.willOfferNextMonthFor(
        _capabilityFor(current, assignment.engineerId),
      );
      current = current.withAssignmentUpdate(
        assignment.engineerId,
        nextOrderStatus: willOffer
            ? PublicDemoNextOrderStatus.offered
            : PublicDemoNextOrderStatus.notOffered,
      );
      if (willOffer) {
        current = current.withAssignmentUpdate(
          assignment.engineerId,
          nextOrderStatus: PublicDemoNextOrderStatus.accepted,
        );
      }
    }
    return current;
  }

  static PublicDemoAggregate _recoverEligibleOrders(
    PublicDemoAggregate aggregate,
  ) {
    var current = aggregate;
    for (final engineer in current.workflow.engineers) {
      if (engineer.stage != PublicDemoSalesStage.ordered) continue;
      current = current.recoverAssignment(engineer.id);
      _onStep?.call(current);
    }
    return current;
  }
}

/// Names the four Fresh-Audit decision policies Issue #223 requires
/// ("A. Conservative", "B. Balanced", "C. Growth", "D. Poor decisions") —
/// every field is a real decision a player makes with the same
/// résumé-visible information a human player has, never a hidden-field or
/// omniscient shortcut.
enum PublicDemoStrategyKind {
  conservative,
  balanced,
  growth,
  poorDecisions,

  /// 再設計 第1段階: 標準 — 1名だけ厳選採用（5〜6月に募集、7月までに入社）.
  standard,

  /// 再設計 第1段階: 成長＋融資 — 成長と同じ積極採用に、5月の創業融資を足す.
  growthWithLoan,
}

/// 再設計 第2段階: how a policy renews an ending contract.
enum PublicDemoRenewalStyle {
  /// Always 同条件で更新.
  keep,

  /// +5万円 only with a good client relation (≥65) and a satisfied
  /// engineer (≥60).
  careful,

  /// +5万円 whenever relation ≥55 and satisfaction ≥50.
  aggressive,

  /// Always +5万円 (判断ミス多め).
  always,
}

/// 面談ミニゲーム（2026-12-17）: 戦略ボットが上位会社面談にどう臨むか.
/// 帰社日（2026-12-17）: ボットの方針の選び方.
enum PublicDemoReturnDayStyle {
  none('決めない'),
  forced('いつも強制'),
  voluntary('いつも任意'),
  onlineHybrid('いつもオンライン併用'),
  abolished('いつも廃止'),
  adaptive('状況で選ぶ');

  const PublicDemoReturnDayStyle(this.label);
  final String label;
}

/// 受託案件（2026-12-21）: 戦略ボットがオファーを受けるか.
enum PublicDemoContractStyle {
  /// 受けない（これまでどおり）.
  none('受託なし'),

  /// 待機の人が足りれば、いつも受ける.
  always('いつも受ける'),

  /// 単価・担当の力・資金を見て、選んで受ける.
  selective('選んで受ける');

  const PublicDemoContractStyle(this.label);
  final String label;
}

/// 受託案件: 進捗が遅れたときの戦略ボットの対応.
enum PublicDemoContractDelayStyle {
  hold('そのまま'),
  overtime('いつも残業'),
  negotiate('いつも交渉'),
  smart('状況を見て');

  const PublicDemoContractDelayStyle(this.label);
  final String label;
}

/// BP人材（2026-12-18）: 戦略ボットが協力会社の人を出すか.
/// Pマーク／ISMS（2026-12-20）: 戦略ボットが認証を取るか.
enum PublicDemoPrivacyStyle {
  /// 取らない（これまでどおり）.
  none('認証なし'),

  /// 判断イベントが出たとき（エンジニア3名以上か7月以降）にPマークを取る.
  whenOffered('Pマーク'),

  /// 申請できる最初の月（5月）にPマークを取る.
  early('Pマーク早め'),

  /// 判断イベントのとき、手元資金が申請費用の6倍以上あるときだけ取る.
  ifRich('Pマーク余裕あれば'),

  /// Pマークを取り、2年目以降に資金があればISMSも取る.
  withIsms('Pマーク＋ISMS');

  const PublicDemoPrivacyStyle(this.label);
  final String label;
}

/// 外国籍エンジニア（2026-12-20）: 戦略ボットの採用・育成方針.
///
/// どの方針でも在留資格は期限までに更新する（切れると参画が止まるため）.
enum PublicDemoForeignStyle {
  /// 国籍を見ない（これまでどおり。更新だけする）.
  neutral('国籍を見ない'),

  /// 外国籍は採らない.
  avoid('外国籍は採らない'),

  /// 外国籍の応募者だけ採る（日本人は採らない）.
  only('外国籍だけ採る'),

  /// 国籍を見ずに採り、外国籍には日本語研修を受けさせる.
  study('国籍を見ない＋日本語研修');

  const PublicDemoForeignStyle(this.label);
  final String label;
}

/// 社員旅行（2026-12-20）: 戦略ボットが社員旅行をどうするか.
enum PublicDemoTripStyle {
  /// いつもやらない.
  skip('旅行なし'),

  /// いつも近場の日帰り.
  near('いつも近場'),

  /// いつも温泉.
  onsen('いつも温泉'),

  /// いつも遠方.
  far('いつも遠方'),

  /// 人を大事にする方針で、資金に余裕がある年だけやる（余裕に合わせて行き先を選ぶ）.
  situational('状況を見て');

  const PublicDemoTripStyle(this.label);
  final String label;
}

enum PublicDemoPartnerStyle {
  /// 出さない（これまでどおり）.
  none('BPなし'),

  /// 自社の営業と新規開拓のあと、余った行動で出す.
  spare('余った行動でBP'),

  /// 毎月まずBPを出してから自社の営業をする.
  always('いつもBP優先');

  const PublicDemoPartnerStyle(this.label);
  final String label;
}

enum PublicDemoAttendStyle {
  /// いつも同席し、よい振る舞いを選ぶ（これまでどおり）.
  always('いつも同席'),

  /// 本人だけで受ける方が向いている人は同席しない.
  smart('向いている人は本人だけ'),

  /// 同席しない（行動を使わない）.
  never('同席しない'),

  /// いつも同席し、毎回補足する（補足しすぎ）.
  overSupport('同席して補足しすぎ');

  const PublicDemoAttendStyle(this.label);
  final String label;
}

/// 単価交渉（2026-12-18）: 戦略ボットが客先面談の合格直後に単価を交渉するか.
enum PublicDemoRateStyle {
  /// 提示単価のまま受ける（これまでどおり）.
  accept('提示単価で受ける'),

  /// いつも交渉する（交渉常時）.
  always('いつも交渉'),

  /// 行動に余裕があるときだけ、見込みが中以上か、ほかに待機の人がいない
  /// ときに交渉する.
  smart('状況を見て交渉');

  const PublicDemoRateStyle(this.label);
  final String label;
}

/// スキルシートの「盛り」（2026-12-17）: 戦略ボットが経験を盛るか.
enum PublicDemoPaddingStyle {
  /// 盛らない（これまでどおり）.
  never('盛らない'),

  /// いつも盛る（盛りっぱなし）.
  always('いつも盛る'),

  /// 経験が条件に足りないときだけ盛る.
  whenShort('足りないときだけ盛る');

  const PublicDemoPaddingStyle(this.label);
  final String label;
}

/// 組織編成（2026-12-20）の検証用の方針.
/// 賞与の査定（2026-12-21）: 7月と12月の賞与の付け方（検証用）.
enum PublicDemoBonusStyle {
  /// 賞与の判断をしない（これまでと同じ. 経済検証の既定）.
  skip('賞与の判断なし'),

  /// 常に全員を増額（1.5か月分）.
  allRaise('常に増額'),

  /// 常に全員を標準（1か月分）.
  allStandard('常に標準'),

  /// 常に全員なし（不支給）.
  allNone('常に不支給'),

  /// 活躍した人だけ増額し、ほかは標準（査定）.
  merit('活躍した人だけ増額');

  const PublicDemoBonusStyle(this.label);
  final String label;
}

/// 自社開発（2026-12-21）: 戦略ボットが自社開発をどうするか.
enum PublicDemoInHouseStyle {
  /// やらない（これまでと同じ. 経済検証の既定）.
  skip('自社開発なし'),

  /// 開けば、いつも待機の1人で業務ツールを作る（撤退しない）.
  alwaysTool('いつも業務ツール'),

  /// 開けば、いつも待機の1人でスマホアプリを作る（撤退しない）.
  alwaysApp('いつもスマホアプリ'),

  /// 開けば、いつも待機の1人でAIサービスを作る（撤退しない）.
  alwaysAi('いつもAI'),

  /// 見極める: 時間と資金に余裕があり、見込みが「中」以上の相性がある人だけ
  /// 回す（稼ぎ頭は回さない）。手応えが続けて悪ければ撤退する.
  judged('見極める');

  const PublicDemoInHouseStyle(this.label);
  final String label;
}

enum PublicDemoOrgStyle {
  /// 組織を作らない（これまでと同じ）.
  none('組織なし'),

  /// 適性が分かる人から選び、手当は月1万円.
  careful('慎重編成'),

  /// 最初に見つけた人をリーダーにし、手当はなし.
  eager('雑な編成'),

  /// 慎重に選び、手当は月3万円。昇進できる限り上げる.
  generous('手厚い編成');

  const PublicDemoOrgStyle(this.label);
  final String label;
}

/// 入社時の提示年収の方針（Owner決定 2026-12-21・検証用）.
enum PublicDemoOfferStyle {
  /// 希望年収どおり（これまでと同じ）。受けてくれるときだけ提示する.
  requested('希望どおり', 100),

  /// いつも最安（希望の7割）. 受けてくれなくても提示する.
  lowest('常に最安', 70),

  /// いつも高め（希望の12割）. 受けてくれなくても提示する.
  high('常に高め', 120);

  const PublicDemoOfferStyle(this.label, this.percent);
  final String label;

  /// 希望年収に対する提示年収の割合（%）.
  final int percent;

  /// 希望年収 [requested]（円）に対する提示年収（10万円刻みに丸める）.
  int annualFor(int requested) => percent == 100
      ? requested
      : (requested * percent / 100 / PublicDemoAnnualIncome.stepYen).round() *
            PublicDemoAnnualIncome.stepYen;
}

class PublicDemoStrategyPolicy {
  const PublicDemoStrategyPolicy({
    required this.kind,
    required this.recruitMonths,
    required this.selectiveHiring,
    required this.minQualityForHire,
    required this.maxSalaryForHire,
    required this.cashBufferForDiscretionarySpend,
    required this.trainWaitingEngineers,
    required this.releaseDeclinedAssignments,
    this.ignoreCashBufferForRecruitment = false,
    this.takeFoundingLoan = false,
    this.maxTotalHires,
    this.minExperienceMonthsForHire = 0,
    this.renewalStyle = PublicDemoRenewalStyle.careful,
    this.useOneOnOne = true,
    this.oneOnOneBelowSatisfaction = 35,
    this.pursueTeamProjects = true,
    this.salesRepHireMonth,
    this.label,
    this.maxIdleForOffer,
    this.ignoreRandomEvents = false,
    this.officeMoveReserveMonths = 2,
    this.padding = PublicDemoPaddingStyle.never,
    this.attendStyle = PublicDemoAttendStyle.always,
    this.returnDay = PublicDemoReturnDayStyle.none,
    this.partnerStyle = PublicDemoPartnerStyle.none,
    this.welfare = PublicDemoWelfarePackage.basic,
    this.rateStyle = PublicDemoRateStyle.accept,
    this.privacy = PublicDemoPrivacyStyle.none,
    this.hiyoriPath,
    this.foreign = PublicDemoForeignStyle.neutral,
    this.tripStyle = PublicDemoTripStyle.situational,
    this.orgStyle = PublicDemoOrgStyle.none,
    this.bonusStyle = PublicDemoBonusStyle.skip,
    this.offerStyle = PublicDemoOfferStyle.requested,
    this.inHouseStyle = PublicDemoInHouseStyle.skip,
  });

  /// 自社開発（2026-12-21）: 初期値はやらない＝これまでと同じ.
  final PublicDemoInHouseStyle inHouseStyle;

  /// This policy with a different 自社開発の方針 (検証用).
  PublicDemoStrategyPolicy withInHouse(PublicDemoInHouseStyle style) => _copy(
    inHouseStyle: style,
    label: style == PublicDemoInHouseStyle.skip
        ? name
        : '$name(${style.label})',
  );

  /// 賞与の査定の付け方（初期値は判断なし＝これまでと同じ）.
  final PublicDemoBonusStyle bonusStyle;

  /// This policy with a different 賞与の付け方 (検証用).
  PublicDemoStrategyPolicy withBonus(PublicDemoBonusStyle style) => _copy(
    bonusStyle: style,
    label: style == PublicDemoBonusStyle.skip ? name : '$name(${style.label})',
  );

  /// 外国籍エンジニア（2026-12-20）: 採用・育成の方針.
  final PublicDemoForeignStyle foreign;

  /// 社員旅行（2026-12-20）: 毎年11月の判断（初期値は状況を見て）.
  final PublicDemoTripStyle tripStyle;

  /// 組織編成の方針.
  final PublicDemoOrgStyle orgStyle;

  /// 入社時の提示年収の方針.
  final PublicDemoOfferStyle offerStyle;

  /// This policy with a different [foreign] style (検証用).
  PublicDemoStrategyPolicy withForeign(PublicDemoForeignStyle style) =>
      _copy(foreign: style, label: '$name(${style.label})');

  /// This policy with a different [offerStyle] (検証用).
  PublicDemoStrategyPolicy withOffer(PublicDemoOfferStyle style) => _copy(
    offerStyle: style,
    label: style == PublicDemoOfferStyle.requested
        ? name
        : '$name(${style.label})',
  );

  /// This policy with a different [tripStyle] (検証用).
  PublicDemoStrategyPolicy withTrip(PublicDemoTripStyle style) =>
      _copy(tripStyle: style, label: '$name(${style.label})');

  /// This policy with a different 組織編成の方針 (検証用).
  PublicDemoStrategyPolicy withOrg(PublicDemoOrgStyle style) => _copy(
    orgStyle: style,
    label: style == PublicDemoOrgStyle.none ? name : '$name(${style.label})',
  );

  PublicDemoStrategyPolicy _copy({
    PublicDemoForeignStyle? foreign,
    PublicDemoTripStyle? tripStyle,
    PublicDemoOrgStyle? orgStyle,
    PublicDemoBonusStyle? bonusStyle,
    PublicDemoOfferStyle? offerStyle,
    PublicDemoInHouseStyle? inHouseStyle,
    required String label,
  }) => PublicDemoStrategyPolicy(
    kind: kind,
    recruitMonths: recruitMonths,
    selectiveHiring: selectiveHiring,
    minQualityForHire: minQualityForHire,
    maxSalaryForHire: maxSalaryForHire,
    cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
    trainWaitingEngineers: trainWaitingEngineers,
    releaseDeclinedAssignments: releaseDeclinedAssignments,
    ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
    takeFoundingLoan: takeFoundingLoan,
    maxTotalHires: maxTotalHires,
    minExperienceMonthsForHire: minExperienceMonthsForHire,
    renewalStyle: renewalStyle,
    useOneOnOne: useOneOnOne,
    oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
    pursueTeamProjects: pursueTeamProjects,
    salesRepHireMonth: salesRepHireMonth,
    maxIdleForOffer: maxIdleForOffer,
    ignoreRandomEvents: ignoreRandomEvents,
    officeMoveReserveMonths: officeMoveReserveMonths,
    padding: padding,
    attendStyle: attendStyle,
    returnDay: returnDay,
    partnerStyle: partnerStyle,
    welfare: welfare,
    rateStyle: rateStyle,
    privacy: privacy,
    hiyoriPath: hiyoriPath,
    foreign: foreign ?? this.foreign,
    tripStyle: tripStyle ?? this.tripStyle,
    orgStyle: orgStyle ?? this.orgStyle,
    bonusStyle: bonusStyle ?? this.bonusStyle,
    offerStyle: offerStyle ?? this.offerStyle,
    inHouseStyle: inHouseStyle ?? this.inHouseStyle,
    label: label,
  );

  /// ひよりの成長（2026-12-20）: 進路イベントで選ぶ進路（null＝選ばない＝今までと同じ）.
  final PublicDemoHiyoriPath? hiyoriPath;

  /// This policy with ひより's [path] chosen at the 進路イベント (検証用).
  PublicDemoStrategyPolicy withHiyori(PublicDemoHiyoriPath? path) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: salesRepHireMonth,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: officeMoveReserveMonths,
        padding: padding,
        attendStyle: attendStyle,
        returnDay: returnDay,
        partnerStyle: partnerStyle,
        welfare: welfare,
        rateStyle: rateStyle,
        privacy: privacy,
        hiyoriPath: path,
        label: path == null ? name : '$name(ひより:${path.label})',
      );

  /// Pマーク／ISMS（2026-12-20）: 認証を取るか.
  final PublicDemoPrivacyStyle privacy;

  /// This policy with a different [privacy] style (検証用).
  PublicDemoStrategyPolicy withPrivacy(PublicDemoPrivacyStyle style) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: salesRepHireMonth,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: officeMoveReserveMonths,
        padding: padding,
        attendStyle: attendStyle,
        returnDay: returnDay,
        partnerStyle: partnerStyle,
        welfare: welfare,
        rateStyle: rateStyle,
        privacy: style,
        label: '$name(${style.label})',
      );

  /// 単価交渉（2026-12-18）: 客先面談の合格直後に単価を交渉するか.
  final PublicDemoRateStyle rateStyle;

  /// This policy with a different [rateStyle] and/or [renewal] style
  /// (単価交渉の検証用).
  PublicDemoStrategyPolicy withNegotiation({
    PublicDemoRateStyle? rate,
    PublicDemoRenewalStyle? renewal,
  }) => PublicDemoStrategyPolicy(
    kind: kind,
    recruitMonths: recruitMonths,
    selectiveHiring: selectiveHiring,
    minQualityForHire: minQualityForHire,
    maxSalaryForHire: maxSalaryForHire,
    cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
    trainWaitingEngineers: trainWaitingEngineers,
    releaseDeclinedAssignments: releaseDeclinedAssignments,
    ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
    takeFoundingLoan: takeFoundingLoan,
    maxTotalHires: maxTotalHires,
    minExperienceMonthsForHire: minExperienceMonthsForHire,
    renewalStyle: renewal ?? renewalStyle,
    useOneOnOne: useOneOnOne,
    oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
    pursueTeamProjects: pursueTeamProjects,
    salesRepHireMonth: salesRepHireMonth,
    maxIdleForOffer: maxIdleForOffer,
    ignoreRandomEvents: ignoreRandomEvents,
    officeMoveReserveMonths: officeMoveReserveMonths,
    padding: padding,
    attendStyle: attendStyle,
    returnDay: returnDay,
    partnerStyle: partnerStyle,
    welfare: welfare,
    rateStyle: rate ?? rateStyle,
    label:
        '$name(${(rate ?? rateStyle).label}'
        '${renewal == null ? '' : '・更新${renewal.name}'})',
  );

  /// 福利厚生パッケージ（2026-12-18）: 2年目以降、見直せる月にこの段階にする.
  final PublicDemoWelfarePackage welfare;

  /// This policy with a different [welfare] (検証用).
  PublicDemoStrategyPolicy withWelfare(PublicDemoWelfarePackage package) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: salesRepHireMonth,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: officeMoveReserveMonths,
        padding: padding,
        attendStyle: attendStyle,
        returnDay: returnDay,
        partnerStyle: partnerStyle,
        welfare: package,
        label: '$name(福利厚生${package.label})',
      );

  /// BP人材（2026-12-18）: 協力会社の人を出すか.
  final PublicDemoPartnerStyle partnerStyle;

  /// This policy with a different [partnerStyle] (検証用).
  PublicDemoStrategyPolicy withPartner(PublicDemoPartnerStyle style) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: salesRepHireMonth,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: officeMoveReserveMonths,
        padding: padding,
        attendStyle: attendStyle,
        returnDay: returnDay,
        partnerStyle: style,
        welfare: welfare,
        label: '$name(${style.label})',
      );

  /// 帰社日（2026-12-17）: 毎月どの方針を選ぶか（none は一度も決めない）.
  final PublicDemoReturnDayStyle returnDay;

  /// This policy with a different [returnDay] (検証用).
  PublicDemoStrategyPolicy withReturnDay(PublicDemoReturnDayStyle style) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: salesRepHireMonth,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: officeMoveReserveMonths,
        padding: padding,
        attendStyle: attendStyle,
        returnDay: style,
        label: '$name(帰社日:${style.label})',
      );

  /// 面談ミニゲーム（2026-12-17）: 上位会社面談に同席するか、どう振る舞うか.
  final PublicDemoAttendStyle attendStyle;

  /// This policy with a different [attendStyle] (検証用).
  PublicDemoStrategyPolicy withAttendStyle(PublicDemoAttendStyle style) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: salesRepHireMonth,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: officeMoveReserveMonths,
        padding: padding,
        attendStyle: style,
        label: '$name(${style.label})',
      );

  /// スキルシートの「盛り」（2026-12-17）: いつ経験を1年盛って出すか.
  final PublicDemoPaddingStyle padding;

  /// This policy with a different [padding] (検証用).
  PublicDemoStrategyPolicy withPadding(PublicDemoPaddingStyle style) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: salesRepHireMonth,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: officeMoveReserveMonths,
        attendStyle: attendStyle,
        padding: style,
        label: '$name(${style.label})',
      );

  /// オフィス4段階: 移転のあとに残しておく支払いの月数（規律のある方針だけ）.
  final int officeMoveReserveMonths;

  /// This policy with a different [officeMoveReserveMonths] (検証用).
  PublicDemoStrategyPolicy withOfficeMoveReserve(int months) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: salesRepHireMonth,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: months,
        padding: padding,
        label: '$name(移転の余裕$monthsか月)',
      );

  /// 再設計 第4段階: leave every random event alone (判断ミス多め).
  final bool ignoreRandomEvents;

  /// 再設計 第2段階: make no new offer while this many people already sit
  /// without work (`null` = no limit).
  final int? maxIdleForOffer;

  /// 再設計 第2段階: how this policy renews a contract that ends.
  final PublicDemoRenewalStyle renewalStyle;

  /// 再設計 第2段階: hold a 1on1 with anyone under a departure warning (or
  /// below [oneOnOneBelowSatisfaction]).
  final bool useOneOnOne;
  final int oneOnOneBelowSatisfaction;

  /// 再設計 第2段階: propose the lead/team project whenever a team with a
  /// Lv4 leader is available.
  final bool pursueTeamProjects;

  /// 再設計 第2段階: the month this policy hires the sales rep (`null` =
  /// never).
  final int? salesRepHireMonth;

  /// Display name for variants (defaults to [kind]'s name).
  final String? label;

  String get name => label ?? kind.name;

  /// This policy with the sales rep hired in [month] (`null` = without).
  /// 第3段階: 1on1 をする／しないの比較用（退職の損失計上の効きを測る）.
  PublicDemoStrategyPolicy withOneOnOne(bool use) => PublicDemoStrategyPolicy(
    kind: kind,
    recruitMonths: recruitMonths,
    selectiveHiring: selectiveHiring,
    minQualityForHire: minQualityForHire,
    maxSalaryForHire: maxSalaryForHire,
    cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
    trainWaitingEngineers: trainWaitingEngineers,
    releaseDeclinedAssignments: releaseDeclinedAssignments,
    ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
    takeFoundingLoan: takeFoundingLoan,
    maxTotalHires: maxTotalHires,
    minExperienceMonthsForHire: minExperienceMonthsForHire,
    renewalStyle: renewalStyle,
    useOneOnOne: use,
    oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
    pursueTeamProjects: pursueTeamProjects,
    salesRepHireMonth: salesRepHireMonth,
    maxIdleForOffer: maxIdleForOffer,
    ignoreRandomEvents: ignoreRandomEvents,
    officeMoveReserveMonths: officeMoveReserveMonths,
    padding: padding,
    label: '$name${use ? '' : '(1on1なし)'}',
  );

  PublicDemoStrategyPolicy withSalesRep(int? month, {String? label}) =>
      PublicDemoStrategyPolicy(
        kind: kind,
        recruitMonths: recruitMonths,
        selectiveHiring: selectiveHiring,
        minQualityForHire: minQualityForHire,
        maxSalaryForHire: maxSalaryForHire,
        cashBufferForDiscretionarySpend: cashBufferForDiscretionarySpend,
        trainWaitingEngineers: trainWaitingEngineers,
        releaseDeclinedAssignments: releaseDeclinedAssignments,
        ignoreCashBufferForRecruitment: ignoreCashBufferForRecruitment,
        takeFoundingLoan: takeFoundingLoan,
        maxTotalHires: maxTotalHires,
        minExperienceMonthsForHire: minExperienceMonthsForHire,
        renewalStyle: renewalStyle,
        useOneOnOne: useOneOnOne,
        oneOnOneBelowSatisfaction: oneOnOneBelowSatisfaction,
        pursueTeamProjects: pursueTeamProjects,
        salesRepHireMonth: month,
        maxIdleForOffer: maxIdleForOffer,
        ignoreRandomEvents: ignoreRandomEvents,
        officeMoveReserveMonths: officeMoveReserveMonths,
        attendStyle: attendStyle,
        padding: padding,
        label: label ?? (month == null ? kind.name : '${kind.name}+営業$month月〜'),
      );

  /// 再設計 第1段階: a selective policy's résumé bar on IT experience
  /// (visible before any interview), how a player picks a 中堅 hire.
  final int minExperienceMonthsForHire;

  /// 再設計 第1段階: take the May founding loan.
  final bool takeFoundingLoan;

  /// Stop buying recruitment media once this many hires are committed
  /// (`null` = no cap).
  final int? maxTotalHires;

  final PublicDemoStrategyKind kind;

  /// Internal months this policy attempts an engineer-medium purchase in —
  /// empty for Conservative. [PublicDemoState.canUseRecruitmentMediaInMonth]
  /// itself allows 4-8, but the Sales tab's own recruitment-media card
  /// (`_recruitmentMediaCardVisible`) only renders from month 5 onward — a
  /// real player can never reach 求人媒体 in April at all — so no policy
  /// here ever includes month 4.
  final Set<int> recruitMonths;

  /// Whether this policy only extends an offer to an interviewed applicant
  /// clearing [minQualityForHire]/[maxSalaryForHire], instead of offering to
  /// every applicant the real [PublicDemoSalaryOfferEvaluator] says would
  /// accept.
  final bool selectiveHiring;
  final int minQualityForHire;
  final int maxSalaryForHire;

  /// Cash buffer this policy insists on keeping before a discretionary
  /// (recruitment/training) spend — mirrors [PublicDemoSeededPlaythroughBot
  /// ._minimumCashBufferForDiscretionarySpend], but tunable per policy so
  /// "Poor decisions" can model a player with no such discipline.
  final int cashBufferForDiscretionarySpend;

  /// Whether this policy keeps training any waiting, below-threshold
  /// engineer back into field-sales eligibility. "Poor decisions" leaves a
  /// below-threshold hire (e.g. Suzuki) untrained — a real, understandable
  /// failure mode (待機放置), not a synthetic penalty.
  final bool trainWaitingEngineers;

  /// Whether this policy releases a declined July continuation back to
  /// Sales ([PublicDemoAggregate.endAssignment]) so it can pursue a new
  /// order. "Poor decisions" leaves it parked instead.
  final bool releaseDeclinedAssignments;

  /// "Poor decisions" only: spends on recruitment even when doing so would
  /// leave cash below [cashBufferForDiscretionarySpend] (still refuses an
  /// outright-unaffordable purchase — the real
  /// [PublicDemoRecruitmentCalculation] cash guard is never bypassed).
  final bool ignoreCashBufferForRecruitment;

  static const conservative = PublicDemoStrategyPolicy(
    kind: PublicDemoStrategyKind.conservative,
    recruitMonths: {},
    selectiveHiring: false,
    minQualityForHire: 0,
    maxSalaryForHire: 0,
    cashBufferForDiscretionarySpend: 300000,
    trainWaitingEngineers: true,
    releaseDeclinedAssignments: true,
    renewalStyle: PublicDemoRenewalStyle.keep,
  );

  static const balanced = PublicDemoStrategyPolicy(
    kind: PublicDemoStrategyKind.balanced,
    recruitMonths: {5},
    selectiveHiring: true,
    minQualityForHire: 45,
    maxSalaryForHire: 380000,
    cashBufferForDiscretionarySpend: 300000,
    trainWaitingEngineers: true,
    releaseDeclinedAssignments: true,
  );

  static const growth = PublicDemoStrategyPolicy(
    kind: PublicDemoStrategyKind.growth,
    recruitMonths: {5, 6, 7, 8},
    selectiveHiring: false,
    minQualityForHire: 0,
    maxSalaryForHire: 1000000,
    cashBufferForDiscretionarySpend: 150000,
    trainWaitingEngineers: true,
    releaseDeclinedAssignments: true,
    renewalStyle: PublicDemoRenewalStyle.aggressive,
  );

  static const poorDecisions = PublicDemoStrategyPolicy(
    kind: PublicDemoStrategyKind.poorDecisions,
    recruitMonths: {5, 6, 7, 8},
    selectiveHiring: false,
    minQualityForHire: 0,
    maxSalaryForHire: 1000000,
    cashBufferForDiscretionarySpend: 0,
    trainWaitingEngineers: false,
    releaseDeclinedAssignments: false,
    ignoreCashBufferForRecruitment: true,
    renewalStyle: PublicDemoRenewalStyle.always,
    useOneOnOne: false,
    pursueTeamProjects: false,
    ignoreRandomEvents: true,
  );

  /// 標準: 中堅を1名だけ厳選して採用する（提案の「中堅1名、7月入社」）.
  /// 中堅かどうかは履歴書で見える IT 経験年数（8年以上）で選ぶ — 採用前に
  /// 見えない salesSkillFit は使わない.
  static const standard = PublicDemoStrategyPolicy(
    kind: PublicDemoStrategyKind.standard,
    recruitMonths: {5, 6},
    selectiveHiring: true,
    minQualityForHire: 45,
    maxSalaryForHire: 380000,
    cashBufferForDiscretionarySpend: 300000,
    trainWaitingEngineers: true,
    releaseDeclinedAssignments: true,
    maxTotalHires: 1,
    minExperienceMonthsForHire: 96,
  );

  static const growthWithLoan = PublicDemoStrategyPolicy(
    kind: PublicDemoStrategyKind.growthWithLoan,
    recruitMonths: {5, 6, 7, 8},
    selectiveHiring: true,
    minQualityForHire: 40,
    maxSalaryForHire: 500000,
    cashBufferForDiscretionarySpend: 150000,
    trainWaitingEngineers: true,
    releaseDeclinedAssignments: true,
    takeFoundingLoan: true,
    renewalStyle: PublicDemoRenewalStyle.aggressive,
    maxIdleForOffer: 3,
    minExperienceMonthsForHire: 60,
  );

  static const all = [conservative, balanced, growth, poorDecisions];

  /// 再設計 第2段階: the months the 営業あり variants start hiring the
  /// sales rep from (2026-12-17: the first sales applicant that comes after
  /// that month; April is no longer possible).
  static const salesRepHireMonths = [5, 6, 8];

  /// 再設計 第1段階のシード検証で比べる戦略: 慎重・標準・成長＋融資・
  /// 判断ミス多め（合格条件の4戦略）に、対照として融資なし成長と
  /// 既存の balanced を並べる.
  static const redesign = [
    conservative,
    standard,
    growthWithLoan,
    poorDecisions,
    growth,
    balanced,
  ];
}

class PublicDemoStrategyPlaythroughResult {
  PublicDemoStrategyPlaythroughResult({
    required this.seed,
    required this.policy,
    required this.finalAggregate,
    required this.cashByMonth,
    required this.engagementByEngineerMonth,
    required this.hiresByMonth,
    required this.recruitmentSpendByMonth,
    required this.totalTrainingSpend,
    required this.terminalMonth,
    required this.terminalStatus,
    required this.reachedMarch,
    this.rescueMonth,
    PublicDemoInterviewTally? interviewTally,
  }) : interviewTally = interviewTally ?? PublicDemoInterviewTally();

  /// 緊急融資を受けた月（受けていなければ `null`）.
  final int? rescueMonth;

  /// 緊急融資を受けたか.
  bool get tookEmergencyLoan => rescueMonth != null;

  /// 上位会社面談・客先面談の実施数と合格数（この1回のプレイ分）.
  final PublicDemoInterviewTally interviewTally;

  /// 年度末の企業価値（完走時）. 完走しなかった回は `null`.
  PublicDemoEnterpriseValueBreakdown? get yearEndValue => reachedMarch
      ? PublicDemoEnterpriseValue.evaluate(
          state: finalAggregate.state,
          workflow: finalAggregate.workflow,
          departureCount: finalAggregate.management.departuresInYearOf(
            finalAggregate.state.month,
          ),
        )
      : null;

  final int seed;
  final PublicDemoStrategyPolicy policy;
  final PublicDemoAggregate finalAggregate;
  final Map<int, int> cashByMonth;
  final Map<String, Map<int, bool>> engagementByEngineerMonth;
  final Map<int, int> hiresByMonth;
  final Map<int, int> recruitmentSpendByMonth;
  final int totalTrainingSpend;
  final int? terminalMonth;
  final PublicDemoFinancialStatus? terminalStatus;
  final bool reachedMarch;

  bool get wentBankrupt =>
      terminalStatus == PublicDemoFinancialStatus.bankruptcy;
  bool get failedMarchCashShortage =>
      terminalStatus == PublicDemoFinancialStatus.marchCashShortageFailure;

  int get totalHires => hiresByMonth.values.fold(0, (a, b) => a + b);
  int get totalRecruitmentSpend =>
      recruitmentSpendByMonth.values.fold(0, (a, b) => a + b);

  int get minCash => cashByMonth.values.isEmpty
      ? 0
      : cashByMonth.values.reduce((a, b) => a < b ? a : b);

  /// The first internal month any hire actually joined, or null if nobody
  /// besides the founding pair ever joined.
  int? get firstHireMonth {
    if (hiresByMonth.isEmpty) return null;
    return hiresByMonth.keys.reduce((a, b) => a < b ? a : b);
  }

  int longestNoOrderStreak(String engineerId) {
    final byMonth = engagementByEngineerMonth[engineerId];
    if (byMonth == null || byMonth.isEmpty) return 0;
    final months = byMonth.keys.toList()..sort();
    var longest = 0;
    var current = 0;
    for (final month in months) {
      if (byMonth[month] == false) {
        current += 1;
        if (current > longest) longest = current;
      } else {
        current = 0;
      }
    }
    return longest;
  }
}

/// 面談の実施数と合格数（シード検証で「実ゲームの面談成功率」を出すため）.
class PublicDemoInterviewTally {
  PublicDemoInterviewTally();

  int partnerAttempts = 0;
  int partnerPasses = 0;
  int clientAttempts = 0;
  int clientPasses = 0;

  void recordPartner({required bool passed}) {
    partnerAttempts += 1;
    if (passed) partnerPasses += 1;
  }

  void recordClient({required bool passed}) {
    clientAttempts += 1;
    if (passed) clientPasses += 1;
  }
}

/// 私生活エピソード（2026-12-20）: 検証用の答え方（シードごとにどれが一番
/// よかったかを数える。いつも同じ答え方が最適にならないかを見る）.
enum PublicDemoLifeStyle {
  smart('状況を見て'),
  gift('いつもお金で'),
  leave('いつも休みで'),
  never('いつも何もしない');

  const PublicDemoLifeStyle(this.label);

  final String label;

  /// いま使う答え方（Isolate ごとに持つ。既定は状況を見て）.
  static PublicDemoLifeStyle current = PublicDemoLifeStyle.smart;

  static T using<T>(PublicDemoLifeStyle style, T Function() body) {
    final before = current;
    current = style;
    try {
      return body();
    } finally {
      current = before;
    }
  }
}

/// 客先担当者（2026-12-20）: 検証用の接待の仕方（いつも接待が最適にならないかを
/// 見る）.
enum PublicDemoContactStyle {
  smart('余った行動で'),
  always('いつも先に'),
  never('接待しない');

  const PublicDemoContactStyle(this.label);

  final String label;

  /// いま使う仕方（Isolate ごとに持つ。既定は余った行動で）.
  static PublicDemoContactStyle current = PublicDemoContactStyle.smart;

  static T using<T>(PublicDemoContactStyle style, T Function() body) {
    final before = current;
    current = style;
    try {
      return body();
    } finally {
      current = before;
    }
  }
}

/// 営業の複数採用（2026-12-20）: 検証用の採り方（何人まで・どんな人を採るか）.
/// いつも同じ採り方が最適にならないかを見る.
enum PublicDemoSalesStyle {
  /// 能力の高い人だけ（行動+2以上）を2人まで.
  smart('見極めて2人まで', target: 2, minGain: 2),

  /// 1人だけ、行動+2以上の人を採る.
  one('見極めて1人だけ', target: 1, minGain: 2),

  /// 来た人を1人だけ、誰でも採る（これまでの動き）.
  anyOne('誰でも1人だけ', target: 1, minGain: 0),

  /// 来た人をいつも採る（3人まで）.
  all('誰でも3人まで', target: 3, minGain: 0),

  /// 営業を採らない.
  none('採らない', target: 0, minGain: 0);

  const PublicDemoSalesStyle(
    this.label, {
    required this.target,
    required this.minGain,
  });

  final String label;
  final int target;
  final int minGain;

  bool accepts({required int gain, required int salary}) =>
      gain >= minGain && (minGain == 0 || salary <= 300000);

  static PublicDemoSalesStyle current = PublicDemoSalesStyle.smart;

  static T using<T>(PublicDemoSalesStyle style, T Function() body) {
    final before = current;
    current = style;
    try {
      return body();
    } finally {
      current = before;
    }
  }
}

/// 業界ニュース（2026-12-20）: 検証用の対応の仕方（いつも対応するのが最適に
/// ならないかを見る）.
enum PublicDemoNewsStyle {
  smart('状況を見て対応'),
  always('悪いニュースはいつも対応'),
  never('対応しない');

  const PublicDemoNewsStyle(this.label);

  final String label;

  /// いま使う仕方（Isolate ごとに持つ。既定は状況を見て対応）.
  static PublicDemoNewsStyle current = PublicDemoNewsStyle.smart;

  static T using<T>(PublicDemoNewsStyle style, T Function() body) {
    final before = current;
    current = style;
    try {
      return body();
    } finally {
      current = before;
    }
  }
}

/// 業界ニュース（2026-12-20）: 検証用の分野の狙い. null は「市況を見る」（単価が
/// 動いた案件を値打ちで選ぶ。これまでどおり）。分野を決めると、その分野の
/// 会社の案件を先に選ぶ（いつも同じ分野が最適にならないかを見る）.
class PublicDemoFieldFocus {
  const PublicDemoFieldFocus._();

  static Industry? current;

  static T using<T>(Industry? focus, T Function() body) {
    final before = current;
    current = focus;
    try {
      return body();
    } finally {
      current = before;
    }
  }
}

/// 市場の常駐化（2026-12-24・検証用）: 勤務形態の選び方.
enum PublicDemoWorkStyleChoice {
  onsite('常駐中心'),
  remote('リモート中心'),
  fit('希望に合わせる');

  const PublicDemoWorkStyleChoice(this.label);

  final String label;
}

class PublicDemoWorkStyleFocus {
  const PublicDemoWorkStyleFocus._();

  static PublicDemoWorkStyleChoice? current;

  static T using<T>(PublicDemoWorkStyleChoice? choice, T Function() body) {
    final before = current;
    current = choice;
    try {
      return body();
    } finally {
      current = before;
    }
  }
}

/// 定年の答え方（検証用）.
enum PublicDemoRetirementStyle { reemploy, retire, whenAssigned }
