import 'public_demo_emergency_loan.dart';
import 'public_demo_hiyori.dart';
import 'public_demo_management_state.dart';
import 'public_demo_numbers.dart';
import 'public_demo_office.dart';
import 'public_demo_organization_effects.dart';
import 'public_demo_offer_candidate.dart';
import 'public_demo_partner_staff.dart';
import 'public_demo_random_event.dart';
import 'public_demo_reputation.dart';
import 'public_demo_assignment.dart';
import 'public_demo_assignment_pricing.dart';
import 'public_demo_sales.dart';
import 'public_demo_recruitment_medium.dart';
import 'public_demo_salary.dart';
import 'public_demo_sales_rep.dart';
import 'public_demo_satisfaction.dart';
import 'public_demo_state.dart';
import 'public_demo_team_project.dart';
import 'public_demo_welfare.dart';
import 'public_demo_workflow_state.dart';

/// 再設計 第1段階（2026-12-15 Owner決定 1）: 年度末評価 = 企業価値.
///
/// 企業価値 = 純資金 + 稼ぐ力（月の参画粗利 × 6。参画決定の人を含む）−
/// 実績の浅い分 − 定着の割引
/// − 待機コスト − 固定費（管理費・家賃）− 賞与の積立
/// （BPの契約の残り・自社開発の収益は別に調整する）
///
/// 終盤バランス（Owner承認 2026-12-29）: 稼ぐ力は将来6か月の見込みなので、
/// 同じ6か月に出ていく費用も引く。
/// * 固定費 = （管理費 + 家賃）× 6. 管理費は総務・営業の人の人件費、福利厚生、
///   リーダー手当. 移転費用や認証の申請などの一度きりの費用は含めない.
/// * 賞与の積立 = 社員の標準の賞与（年2回・各1か月分）の6か月分 =
///   月給1か月分.
/// * 実績の浅い分: 自社社員の黒字の粗利は、今の契約で請求した月数
///   （最大6）までしか数えない（[provenMonthsFor]）. 2月に採用して3月に参画
///   させた人は、6か月分ではなく1か月分になる. 赤字の粗利はそのまま数える.
///
/// * 純資金 = 現金 + 売掛金 − 借入残 ([PublicDemoState.totalLoanBalance]、創業融資と
///   緊急融資の合計)
///   ＋ オフィスの敷金（オフィス4段階 2026-12-16 Owner決定: 敷金は資産として
///   数える）.
/// * 参画粗利 = 稼働中の各契約の（単価 − 人件費）の月額合計. 人件費 =
///   給与 × 1.15 ([PublicDemoSalary.laborCostFor]).
/// * 待機コスト = 待機中エンジニアの人件費の月額合計 × 6. The Owner formula
///   names it without a horizon; it is taken over the same six months as
///   参画粗利, so the value reads as "net cash + the next half-year's
///   earning power" (the proposal's 月次利益×6) — see the PR body.
/// * 営業担当の人件費は管理部門と同じ固定費で、参画粗利からは引かない
///   （現預金の減りとして効く。第2段階）.
/// * 定着係数 = 社員の平均満足度（[PublicDemoSatisfaction]）で 70以上 1.0 / 50〜69 0.85 / 50未満 0.7.
/// * 退職の損失（第3段階 2026-12-15 Owner決定）= 退職者数 × 採用費相当
///   ([replacementCostPerDeparture])。1人を埋め直すのに要る求人費と採用面接の
///   手番を円に換算したもの。現金は減らさず、評価にだけ効かせる。
///
/// * 資金ショート歴（2026-12-20 Owner決定）= 緊急融資を受けた会社は
///   [PublicDemoEmergencyLoan.creditPenalty] を差し引く. 借入残の減点・利息の
///   支払い（現金の減り）に加えた、銀行の信用が落ちた分の評価.
///
/// **万円の単位でそろえる（2026-12-23 定期テストプレイ）**: 画面は万円で出す
/// ので、各項目（現金・売掛金・借入残・敷金・1人ごとの粗利と待機の人件費・
/// 稼ぐ力・退職の損失）を先に万円へ四捨五入してから足し引きする。画面の
/// 内訳を足すと必ず表示の企業価値になり、社員カードの粗利の合計は上部の
/// 稼ぐ力と一致する（[PublicDemoNumbers] と同じ定義）.
///
/// Read at any month as a running projection (会計の「評価見込み」); the
/// figure at the March close is the year-end evaluation.
class PublicDemoEnterpriseValue {
  const PublicDemoEnterpriseValue._();

  /// 円を万円の単位にそろえる（四捨五入した円）.
  static int roundToMan(int yen) => PublicDemoNumbers.man(yen) * 10000;

  /// [month] に請求がある自社社員と、その単価（単価が未定の契約は
  /// [PublicDemoAssignmentPricing.unpricedAssignmentRate]）. 稼ぐ力と社員カード
  /// の粗利は、この同じ名簿から出す.
  static Map<String, int> billedRatesOf(
    PublicDemoWorkflowState workflow, {
    required int month,
  }) {
    final billing = workflow.assignedEngineerIds(month: month);
    return {
      for (final assignment in workflow.assignments)
        if (billing.contains(assignment.engineerId))
          assignment.engineerId:
              assignment.monthlyRate ??
              PublicDemoAssignmentPricing.unpricedAssignmentRate,
    };
  }

  /// 参画が決まっていて、まだ請求が始まっていない社員（来月から稼働）。
  /// 待機コストに数えず（2026-12-24 定期テストプレイ）、稼ぐ力に含める
  /// （2026-12-31 夜テストプレイ）。増員の要請に出すと決めた人と、受注した
  /// チーム案件の開始待ちの人（2026-12-31 Owner決定。契約はどちらも今月の
  /// 締めでできる）も含める。契約が終わって続かないと決まった人（次の受注も
  /// ない）は含めない.
  static Set<String> pendingJoinIdsOf({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    final month = state.month;
    final staffRequestId = _staffRequestIdOf(state);
    final billing = workflow.assignedEngineerIds(month: month);
    bool released(String id) => workflow.assignments.any(
      (a) =>
          a.engineerId == id &&
          a.nextOrderStatus == PublicDemoNextOrderStatus.notOffered &&
          a.replacementStage != PublicDemoReplacementStage.ordered,
    );
    return {
      for (final engineer in workflow.engineers)
        if (engineer.stage == PublicDemoSalesStage.ordered &&
            !billing.contains(engineer.id) &&
            !released(engineer.id))
          engineer.id,
      for (final a in workflow.assignments)
        if (a.replacementStage == PublicDemoReplacementStage.ordered &&
            !billing.contains(a.engineerId))
          a.engineerId,
      if (staffRequestId != null &&
          !billing.contains(staffRequestId) &&
          workflow.engineers.any((e) => e.id == staffRequestId))
        staffRequestId,
      for (final id in _pendingTeamOf(state)?.memberIds ?? const <String>[])
        if (!billing.contains(id) && workflow.engineers.any((e) => e.id == id))
          id,
    };
  }

  static PublicDemoPendingTeamContract? _pendingTeamOf(PublicDemoState state) =>
      state.isCloseBlocked ? null : state.management.pendingTeamContract;

  static String? _staffRequestIdOf(PublicDemoState state) =>
      state.isCloseBlocked
      ? null
      : state.management.staffRequestCommittedIdIn(state.month);

  /// 参画決定の社員の「単価 − 人件費」の行（社員の並び順）. 単価は、契約が
  /// まだできていなければ、締めで付く単価と同じ元から引く.
  static List<PublicDemoEarningLine> pendingJoinLinesOf({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    final pending = pendingJoinIdsOf(state: state, workflow: workflow);
    final applicants = workflow.joinedApplicants.toList(growable: false);
    final staffRequestId = _staffRequestIdOf(state);
    final team = _pendingTeamOf(state);
    int rateOf(PublicDemoEngineerSales engineer) {
      // 締めではチーム案件の契約が増員より先にできるので、ここも先に見る.
      if (team != null && team.memberIds.contains(engineer.id)) {
        return PublicDemoTeamProject.contractRateFor(
          kind: team.kind,
          runSeed: state.runSeed,
          startMonth: state.month + 1,
          engineerId: engineer.id,
        );
      }
      if (engineer.id == staffRequestId) {
        return PublicDemoRandomEvent.staffRequestRate(
          runSeed: state.runSeed,
          startMonth: state.month + 1,
          engineerId: engineer.id,
        );
      }
      final row = workflow.assignments
          .where((a) => a.engineerId == engineer.id)
          .firstOrNull;
      final projectId =
          engineer.genuineInterviewProjectId ??
          workflow.offerCandidates
              .where(
                (c) =>
                    c.engineerId == engineer.id &&
                    c.stage == PublicDemoOfferCandidateStage.ordered,
              )
              .lastOrNull
              ?.projectId ??
          row?.projectId;
      final rowRate = row?.projectId == projectId ? row?.monthlyRate : null;
      return rowRate ??
          PublicDemoAssignmentPricing.bookContractPrice(
            state: state,
            engineerId: engineer.id,
            projectId: projectId,
          )?.$2 ??
          PublicDemoAssignmentPricing.unpricedAssignmentRate;
    }

    return [
      for (final engineer in workflow.engineers)
        if (pending.contains(engineer.id))
          PublicDemoEarningLine(
            name: engineer.name,
            rate: rateOf(engineer),
            cost: PublicDemoSalary.laborCostFor(
              state.management.salaryAfterRetirement(
                engineer.id,
                PublicDemoSalary.currentMonthlySalaryFor(
                      engineer.id,
                      applicants: applicants,
                      month: state.month,
                    ) ??
                    0,
                state.month,
              ),
            ),
          ),
    ];
  }

  /// Months of earning power the value counts.
  static const int earningPowerMonths = 6;

  /// 標準の賞与は年2回・各1か月分（[PublicDemoBonus]）なので、6か月では
  /// 月給の1か月分.
  static const int bonusReserveSalaryMonths = 2 * earningPowerMonths ~/ 12;

  /// 稼ぐ力に数える月数: 今の契約で請求した月数（今月の請求分を含む）、
  /// 最大 [earningPowerMonths].
  static int provenMonthsFor(int monthsCredited, {required bool monthClosed}) =>
      (monthsCredited + (monthClosed ? 0 : 1)).clamp(0, earningPowerMonths);

  /// 月々の管理費（家賃を除く）: 総務・営業の人の人件費、福利厚生、
  /// リーダー手当. 月末の締めで実際に払う額と同じ元の値を使う.
  static int monthlyIndirectCostOf({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    final management = state.management;
    final month = state.month;
    final applicants = workflow.joinedApplicants.toList(growable: false);
    final generalAffairs =
        PublicDemoSalary.laborCostFor(
          PublicDemoHiyoriRules.baseSalary +
              PublicDemoHiyoriRules.extraSalaryIn(
                management.journey.hiyori,
                month,
              ),
        ) -
        PublicDemoHiyoriRules.generalSavingIn(management.journey.hiyori, month);
    // 営業へ配置転換した社員は待機に数えないので、人件費はここで数える.
    var transferred = 0;
    for (final engineer in workflow.engineers) {
      if (!management.isTransferredToSales(engineer.id)) continue;
      transferred += PublicDemoSalary.laborCostFor(
        management.salaryAfterRetirement(
          engineer.id,
          PublicDemoSalary.currentMonthlySalaryFor(
                engineer.id,
                applicants: applicants,
                month: month,
              ) ??
              0,
          month,
        ),
      );
    }
    return roundToMan(generalAffairs) +
        roundToMan(
          PublicDemoSalesRep.hiredLaborIn(management, month: month) +
              PublicDemoSecondStaff.laborCostIn(state, month) +
              transferred,
        ) +
        roundToMan(
          PublicDemoWelfare.costFor(
            management,
            month,
            headcount: workflow.engineers.length,
          ),
        ) +
        roundToMan(PublicDemoOrgEffects.allowanceCostIn(state, month));
  }

  /// 求人費（エンジニア向け求人媒体の掲載料、10万円）.
  static int get departureRecruitmentCost =>
      PublicDemoRecruitmentMedium.engineer.cost;

  /// 手番1回の円換算: 営業担当は人件費 [PublicDemoSalesRep.monthlyLaborCost]
  /// （給与22万円×1.15＝25.3万円/月）で手番を月 +2 回増やすので、1回＝12.65万円.
  static int get turnValue =>
      PublicDemoSalesRep.monthlyLaborCost ~/
      PublicDemoSalesRep.addedSalesCapacity;

  /// 埋め直しに要る採用面接の手番（1人につき1回）.
  static const int departureInterviewTurns = 1;

  /// 退職1名あたりの採用費相当（＝求人10万円＋面接1手番12.65万円＝22.65万円）.
  static int get replacementCostPerDeparture =>
      departureRecruitmentCost + turnValue * departureInterviewTurns;

  /// 退職1名あたりの損失: 採用費相当に、第4段階の評判の分
  /// ([PublicDemoReputation.departureReputationCost]、評判−10で次の採用者の
  /// 希望給与が1万円上がる6か月分＝6.9万円) を足したもの。評判を外した比較
  /// では採用費相当だけ。
  static int get departureLossPerPerson =>
      replacementCostPerDeparture +
      PublicDemoReputation.departureReputationCost;

  static double retentionCoefficientFor(double averageSatisfaction) {
    if (averageSatisfaction >= 70) return 1.0;
    if (averageSatisfaction >= 50) return 0.85;
    return 0.7;
  }

  /// 今月の稼ぐ力の内訳: 請求する人（自社社員・BP）ごとの単価と人件費
  /// （BPは支払い）。[evaluate] の参画粗利はこの行の合計なので、内訳の合計は
  /// 上部の「今月の稼ぐ力」と必ず一致する.
  static List<PublicDemoEarningLine> earningLinesOf({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    final applicants = workflow.joinedApplicants.toList(growable: false);
    final billing = workflow.assignedEngineerIds(month: state.month);
    return [
      for (final assignment in workflow.assignments)
        if (billing.contains(assignment.engineerId))
          PublicDemoEarningLine(
            name:
                workflow.engineers
                    .where((e) => e.id == assignment.engineerId)
                    .firstOrNull
                    ?.name ??
                applicants
                    .where((a) => a.id == assignment.engineerId)
                    .firstOrNull
                    ?.name ??
                '社員',
            rate:
                assignment.monthlyRate ??
                PublicDemoAssignmentPricing.unpricedAssignmentRate,
            cost: PublicDemoSalary.laborCostFor(
              state.management.salaryAfterRetirement(
                assignment.engineerId,
                PublicDemoSalary.currentMonthlySalaryFor(
                      assignment.engineerId,
                      applicants: applicants,
                      month: state.month,
                    ) ??
                    0,
                state.month,
              ),
            ),
          ),
      for (final c in PublicDemoPartnerStaff.activeIn(
        state.management,
        state.month,
      ))
        PublicDemoEarningLine(
          name: c.name,
          rate: c.rate,
          cost: c.payment,
          partner: true,
        ),
    ];
  }

  static PublicDemoEnterpriseValueBreakdown evaluate({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    int departureCount = 0,
    int? year,
  }) {
    final applicants = workflow.joinedApplicants.toList(growable: false);
    int laborCostOf(String engineerId) => PublicDemoSalary.laborCostFor(
      state.management.salaryAfterRetirement(
        engineerId,
        PublicDemoSalary.currentMonthlySalaryFor(
              engineerId,
              applicants: applicants,
              month: state.month,
            ) ??
            0,
        state.month,
      ),
    );

    final billing = workflow.assignedEngineerIds(month: state.month);
    final lines = earningLinesOf(state: state, workflow: workflow);
    final grossProfit = lines
        .where((l) => !l.partner)
        .fold<int>(0, (sum, l) => sum + l.gross);
    // [earningLinesOf] の自社社員の行は、請求する契約と同じ順.
    final billedAssignments = [
      for (final a in workflow.assignments)
        if (billing.contains(a.engineerId)) a,
    ];
    var provenGross = 0;
    for (var i = 0; i < billedAssignments.length; i++) {
      final gross = lines[i].gross;
      provenGross +=
          gross *
          (gross < 0
              ? earningPowerMonths
              : provenMonthsFor(
                  billedAssignments[i].monthsCredited,
                  monthClosed: state.fiscalYearCompleted,
                ));
    }
    // 参画決定の人: まだ請求していないので、実績の月数は0か月の扱い
    // （参画した最初の月と同じ数え方）.
    var pendingGross = 0;
    for (final line in pendingJoinLinesOf(state: state, workflow: workflow)) {
      pendingGross += line.gross;
      provenGross +=
          line.gross *
          (line.gross < 0
              ? earningPowerMonths
              : provenMonthsFor(0, monthClosed: state.fiscalYearCompleted));
    }
    var bonusReserve = 0;
    for (final engineer in workflow.engineers) {
      bonusReserve += roundToMan(
        state.management.salaryAfterRetirement(
              engineer.id,
              PublicDemoSalary.currentMonthlySalaryFor(
                    engineer.id,
                    applicants: applicants,
                    month: state.month,
                  ) ??
                  0,
              state.month,
            ) *
            bonusReserveSalaryMonths,
      );
    }

    final rosterIds = <String>{
      for (final engineer in workflow.engineers) engineer.id,
      for (final applicant in applicants) applicant.id,
    };
    final pendingJoin = pendingJoinIdsOf(state: state, workflow: workflow);
    var waitingMonthlyCost = 0;
    for (final id in rosterIds) {
      // 営業へ配置転換した社員は、雇った営業担当と同じく待機に数えない.
      if (state.management.isTransferredToSales(id)) continue;
      // 自社開発に回っている社員も、待機に数えない（稼ぎは開発費として
      // 払った分と、リリース後の収益で見る）.
      if (state.management.inHouse.developerIdsIn(state.month).contains(id)) {
        continue;
      }
      if (!billing.contains(id) && !pendingJoin.contains(id)) {
        waitingMonthlyCost += roundToMan(laborCostOf(id));
      }
    }

    // 再設計 第2段階: 満足度 (morale + management changes), not the raw
    // morale stage 1 read.
    final morale = PublicDemoSatisfaction.byEngineerId(
      state: state,
      workflow: workflow,
    ).values.toList();
    final averageSatisfaction = morale.isEmpty
        ? 0.0
        : morale.fold<int>(0, (sum, value) => sum + value) / morale.length;
    final coefficient = retentionCoefficientFor(averageSatisfaction);

    // オフィス4段階: 預けている敷金は戻ってくるお金なので資産に数える。
    // 移転した月の締めが済むまでは、まだ前のオフィスの敷金.
    final deposit = PublicDemoOffice.depositHeld(
      state.management,
      month: state.month,
      monthClosed: state.fiscalYearCompleted,
    );
    final creditPenalty = state.emergencyLoanTaken
        ? PublicDemoEmergencyLoan.creditPenalty
        : 0;
    // BP人材（2026-12-18）: BPの粗利は、契約の残り（最大6か月）だけ数える.
    // 退職がないので定着係数はかけない.
    final partnerEarningPower = PublicDemoPartnerStaff.earningPower(
      state.management,
      month: state.month,
      monthClosed: state.fiscalYearCompleted,
      horizon: earningPowerMonths,
    );
    // 自社開発（2026-12-21）: リリース済みの収益の見込み（大ヒットは長く数える）.
    final inHouseValue = state.management.inHouse.valueIn(
      state.month,
      monthClosed: state.fiscalYearCompleted,
    );
    return PublicDemoEnterpriseValueBreakdown(
      cash: state.cash,
      pendingRevenue: state.pendingRevenue,
      loanBalance: state.totalLoanBalance,
      creditPenalty: creditPenalty,
      officeDeposit: deposit,
      monthlyGrossProfit: grossProfit,
      monthlyPendingGross: pendingGross,
      monthlyWaitingCost: waitingMonthlyCost,
      provenGrossProfit: provenGross,
      monthlyIndirectCost: monthlyIndirectCostOf(
        state: state,
        workflow: workflow,
      ),
      monthlyRent: roundToMan(
        PublicDemoOffice.rentFor(state.management, state.month),
      ),
      bonusReserve: bonusReserve,
      averageSatisfaction: averageSatisfaction,
      retentionCoefficient: coefficient,
      departureCount: departureCount,
      partnerEarningPower: partnerEarningPower,
      inHouseEarningPower: inHouseValue,
      monthlyPartnerGross: lines
          .where((l) => l.partner)
          .fold<int>(0, (sum, l) => sum + l.gross),
      // 製品版3モード 調整5: 称号の線は年数で変わる.
      year: year ?? PublicDemoCalendar.yearOf(state.month),
    );
  }
}

/// 稼ぐ力の内訳の1行（1人ぶんの「単価 − 人件費」。BPは「単価 − 支払い」）.
class PublicDemoEarningLine {
  const PublicDemoEarningLine({
    required this.name,
    required this.rate,
    required this.cost,
    this.partner = false,
  });

  final String name;
  final int rate;
  final int cost;
  final bool partner;

  int get gross => PublicDemoNumbers.grossYen(rate, cost);
}

class PublicDemoEnterpriseValueBreakdown {
  const PublicDemoEnterpriseValueBreakdown({
    required this.cash,
    required this.pendingRevenue,
    required this.loanBalance,
    this.creditPenalty = 0,
    this.officeDeposit = 0,
    required this.monthlyGrossProfit,
    required this.monthlyWaitingCost,
    required this.averageSatisfaction,
    required this.retentionCoefficient,
    this.departureCount = 0,
    this.partnerEarningPower = 0,
    this.inHouseEarningPower = 0,
    this.monthlyPartnerGross = 0,
    this.monthlyPendingGross = 0,
    this.year = 1,
    this.provenGrossProfit,
    this.monthlyIndirectCost = 0,
    this.monthlyRent = 0,
    this.bonusReserve = 0,
  });

  /// 自社社員の粗利を、請求した月数（最大6）ずつ足した合計. null なら全員が
  /// 6か月分の実績あり（[monthlyGrossProfit] と [monthlyPendingGross] の × 6）.
  final int? provenGrossProfit;

  /// 月々の管理費（総務・営業の人件費、福利厚生、手当）.
  final int monthlyIndirectCost;

  /// 月々の家賃.
  final int monthlyRent;

  /// 社員の賞与の積立（6か月分）.
  final int bonusReserve;

  /// 何年目の評価か（称号の線を決める）.
  final int year;

  final int cash;
  final int pendingRevenue;
  final int loanBalance;

  /// 資金ショート歴（緊急融資を受けた）の減点（円）. 受けていなければ 0.
  final int creditPenalty;

  /// オフィスの敷金（資産。オフィス4段階）.
  final int officeDeposit;

  /// 参画粗利（月額）.
  final int monthlyGrossProfit;

  /// 参画決定（来月から稼働）の社員の粗利（月額）. 今月の請求はないので、
  /// 今月の稼ぐ力（[monthlyEarningPower]）には入れない.
  final int monthlyPendingGross;

  /// 待機中エンジニアの人件費（月額）.
  final int monthlyWaitingCost;
  final double averageSatisfaction;
  final double retentionCoefficient;

  /// 年度中の退職者数（第3段階）.
  final int departureCount;

  /// BP人材（2026-12-18）: BPの稼ぐ力（契約の残り月、最大6か月 × 粗利）.
  final int partnerEarningPower;

  /// 自社開発（2026-12-21）: リリースした自社プロダクトの収益の見込み.
  final int inHouseEarningPower;

  /// BP人材: 今月働いているBPの粗利（月額）.
  final int monthlyPartnerGross;

  /// 企業価値（円. 万円の単位）. 画面に出す内訳（[netCash]・[earningPower]・[waitingCost]・
  /// [departureLoss]・[creditPenalty]）の足し引きそのもの（2026-12-23）.
  /// 値を別に持たないので、どの画面でも内訳を足すと表示の企業価値になり、
  /// 称号（[title]）もこの値で決まる.
  int get value =>
      netCash +
      earningPower -
      unprovenDiscount -
      retentionDiscount -
      partnerShortfall +
      inHouseValue -
      waitingCost -
      fixedCost -
      bonusReserve -
      departureLoss -
      creditPenalty;

  int get _provenGross =>
      provenGrossProfit ??
      (monthlyGrossProfit + monthlyPendingGross) *
          PublicDemoEnterpriseValue.earningPowerMonths;

  /// 参画の実績が浅く、まだ数えない分.
  int get unprovenDiscount =>
      (monthlyGrossProfit + monthlyPendingGross) *
          PublicDemoEnterpriseValue.earningPowerMonths -
      _provenGross;

  /// 固定費（管理費＋家賃の6か月分）.
  int get fixedCost =>
      (monthlyIndirectCost + monthlyRent) *
      PublicDemoEnterpriseValue.earningPowerMonths;

  /// 純資金: 現金 + 売掛金 − 借入残 + 敷金.
  int get netCash =>
      PublicDemoEnterpriseValue.roundToMan(cash) +
      PublicDemoEnterpriseValue.roundToMan(pendingRevenue) -
      PublicDemoEnterpriseValue.roundToMan(loanBalance) +
      PublicDemoEnterpriseValue.roundToMan(officeDeposit);

  /// 実績のある参画粗利 × 定着係数（自社社員の分）.
  int get ownEarningPower => PublicDemoEnterpriseValue.roundToMan(
    (_provenGross * retentionCoefficient).round(),
  );

  /// 今月の稼ぐ力（月額）: 参画粗利（自社社員 ＋ BP）。上部の帯も会計・節目も
  /// この1つの値を使う（2026-12-24: 画面ごとに違う数字を出さない）.
  int get monthlyEarningPower => monthlyGrossProfit + monthlyPartnerGross;

  /// 稼ぐ力（6か月分）: 今月の稼ぐ力に参画決定の人の粗利を足した月額 × 6.
  /// 実績の浅い分・定着係数・BPの契約の残りの分は、別の行で差し引く.
  int get earningPower =>
      (monthlyEarningPower + monthlyPendingGross) *
      PublicDemoEnterpriseValue.earningPowerMonths;

  /// 定着の割引: 自社社員の稼ぐ力のうち、定着係数で数えない分.
  int get retentionDiscount => _provenGross - ownEarningPower;

  /// BPの契約の残りが6か月に満たず、数えない分.
  int get partnerShortfall =>
      monthlyPartnerGross * PublicDemoEnterpriseValue.earningPowerMonths -
      PublicDemoEnterpriseValue.roundToMan(partnerEarningPower);

  /// 自社開発の収益の見込み（稼ぐ力とは別に足す）.
  int get inHouseValue =>
      PublicDemoEnterpriseValue.roundToMan(inHouseEarningPower);

  /// 待機コスト（6か月分）.
  int get waitingCost =>
      monthlyWaitingCost * PublicDemoEnterpriseValue.earningPowerMonths;

  /// 退職の損失（退職者数 × 採用費相当）.
  int get departureLoss => PublicDemoEnterpriseValue.roundToMan(
    departureCount * PublicDemoEnterpriseValue.departureLossPerPerson,
  );

  PublicDemoCompanyTitle get title =>
      PublicDemoCompanyTitle.forYearValue(value, year: year);
}

/// 年度末の称号.
enum PublicDemoCompanyTitle {
  s('S', '業界で名前が出る会社'),
  a('A', '頼られる会社'),
  b('B', '手堅く伸びる会社'),
  c('C', '堅実な小さな会社'),
  d('D', '立て直しが要る会社');

  const PublicDemoCompanyTitle(this.label, this.description);

  final String label;
  final String description;

  /// 1年目の下限（円）. Owner決定 2026-12-29: 企業価値が固定費・賞与と実績の
  /// 浅い分を引くようになったので、全ての線を一律 [lineEasing] 下げた
  /// （S1200 / A900 / B600 / C300万円）.
  static const int sThreshold = 15000000 - lineEasing;
  static const int aThreshold = 12000000 - lineEasing;
  static const int bThreshold = 9000000 - lineEasing;
  static const int cThreshold = 6000000 - lineEasing;

  /// Owner決定 2026-12-29: 全ての年の線と目的達成の目標を下げた額（円）.
  static const int lineEasing = 3000000;

  /// [lineEasing] を引く前の S の下限（円）. A・B・C の割合の元.
  ///
  /// 製品版3モード 調整5（Owner決定 2026-12-18）: 年数別の S.
  /// 1年目 1,500万円 / 2年目 3,500万円 / 3年目 6,500万円. 4年目より先
  /// （破産までモード）は1年ごとに上げる（仕様外の決定）.
  ///
  /// 後半の緩和（Owner決定 2026-12-21）: 5・10年のテストプレイで、Sの余裕が
  /// 3年目 +1,246万円から10年目 +793万円へ縮んだ. 3〜5年目は今まで通り
  /// 3,000万円ずつ（5年目 1億2,500万円）、6年目からは2,500万円ずつ上げる
  /// （10年目 2億5,000万円）.
  static int _baseForYear(int year) {
    if (year <= 1) return 15000000;
    if (year == 2) return 35000000;
    if (year <= 5) return 65000000 + (year - 3) * 30000000;
    return 125000000 + (year - 5) * 25000000;
  }

  /// [year] 年目の S の下限（円）.
  static int sThresholdForYear(int year) => _baseForYear(year) - lineEasing;

  /// [year] 年目の称号の線（C・B・A・S の下限. 円. 小さい順）.
  /// 年度結果に「あと何万円で次の称号か」を出すために使う（Owner決定
  /// 2026-12-21）. 判定（[forYearValue]）もこの線を使う: 緩和前の S の
  /// 4割・6割・8割・10割から、それぞれ [lineEasing] を引いた額.
  static List<(PublicDemoCompanyTitle, int)> linesForYear(int year) {
    final base = _baseForYear(year);
    return [
      (c, base * 4 ~/ 10 - lineEasing),
      (b, base * 6 ~/ 10 - lineEasing),
      (a, base * 8 ~/ 10 - lineEasing),
      (s, base - lineEasing),
    ];
  }

  /// [value] の次の称号の線（すでに S なら null）と、そこまでの不足（円）.
  static (PublicDemoCompanyTitle, int)? nextLine(
    int value, {
    required int year,
  }) {
    for (final (title, line) in linesForYear(year)) {
      if (value < line) return (title, line - value);
    }
    return null;
  }

  static PublicDemoCompanyTitle forYearValue(int value, {required int year}) {
    if (year <= 1) return forValue(value);
    for (final (title, line) in linesForYear(year).reversed) {
      if (value >= line) return title;
    }
    return d;
  }

  /// 目的達成モードの称号（仕様外の決定）: 目標に届いた年数で決める.
  /// 2年以内 S / 3年 A / 4年 B / 5年 C / 届かなければ D.
  static PublicDemoCompanyTitle forGoalYears(int? yearsTaken) =>
      switch (yearsTaken) {
        null => d,
        <= 2 => s,
        3 => a,
        4 => b,
        _ => c,
      };

  static PublicDemoCompanyTitle forValue(
    int value, {
    int sThreshold = PublicDemoCompanyTitle.sThreshold,
  }) {
    if (value >= sThreshold) return s;
    if (value >= aThreshold) return a;
    if (value >= bThreshold) return b;
    if (value >= cThreshold) return c;
    return d;
  }
}
