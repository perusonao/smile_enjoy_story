import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_assignment.dart';
import '../../../game/public_demo/public_demo_engineer_runtime.dart';
import '../../../game/public_demo/public_demo_fiscal_close_id.dart';
import '../../../game/public_demo/public_demo_founder_follow_up.dart';
import '../../../game/public_demo/public_demo_hiring_offer.dart';
import '../../../game/public_demo/public_demo_interview.dart';
import '../../../game/public_demo/public_demo_internal_training_transaction.dart';
import '../../../game/public_demo/public_demo_matching_fit.dart';
import '../../../game/public_demo/public_demo_monthly_close.dart';
import '../../../game/public_demo/public_demo_project_generator.dart';
import '../../../game/public_demo/public_demo_proposal_condition.dart';
import '../../../game/public_demo/public_demo_raise.dart';
import '../../../game/public_demo/public_demo_recovery.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_recruitment_medium.dart';
import '../../../game/public_demo/public_demo_salary.dart';
import '../../../game/public_demo/public_demo_salary_finance.dart';
import '../../../game/public_demo/public_demo_salary_offer.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import '../../../game/public_demo/public_demo_sales_rep.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../../game/public_demo/public_demo_summer_bonus_plan.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 第3.5段階（モックv2の遷移）: 営業・採用・6月継続・夏の賞与・営業担当の判断。
///
/// 旧画面（案件を見る一覧・詳しい操作）を通らずに、案件カード→判断シート→
/// 進行中（人ごとの行）→「次：上位会社面談に同席する」→判断シート→面談ミニゲーム→結果、と進む。
/// どの判断も aggregate 自身のコマンドを、戦略ボット（経済検証）と同じ
/// 順番で呼ぶ（ドメインと経済は変えない）。
class PublicDemoSalesDecisions {
  const PublicDemoSalesDecisions._();

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _nameOf(PublicDemoAggregate aggregate, String engineerId) =>
      aggregate.workflow.engineers
          .where((engineer) => engineer.id == engineerId)
          .firstOrNull
          ?.name ??
      aggregate.workflow.applicants
          .where((a) => a.id == engineerId)
          .firstOrNull
          ?.name ??
      engineerId;

  static int _capabilityOf(PublicDemoAggregate aggregate, String id) =>
      aggregate.state.runtimeForOrNull(id)?.actualCapability ?? 0;

  static String? _noTurn(PublicDemoAggregate aggregate) =>
      aggregate.state.salesRemaining > 0 ? null : '今月の行動が残っていません';

  static bool _hasTurn(PublicDemoAggregate aggregate) =>
      aggregate.state.salesRemaining > 0 &&
      !aggregate.state.fiscalYearCompleted;

  // -------------------------------------------------------------------------
  // 待機中・提案中の社員
  // -------------------------------------------------------------------------

  /// 案件に出せる社員（稼働していない・受注待ちでない・提案中でない）.
  static List<PublicDemoEngineerSales> idleEngineers(
    PublicDemoAggregate aggregate,
  ) {
    final state = aggregate.state;
    return [
      for (final engineer in aggregate.workflow.engineers)
        if (!PublicDemoFrameDisplay.isWorking(aggregate, engineer.id) &&
            !PublicDemoFrameDisplay.isPending(aggregate, engineer.id) &&
            (state.runtimeForOrNull(engineer.id)?.isReadyForFieldSales ??
                false) &&
            (PublicDemoFrameDisplay.isReleased(aggregate, engineer.id) ||
                switch (engineer.stage) {
                  PublicDemoSalesStage.waiting ||
                  PublicDemoSalesStage.skillSheet ||
                  PublicDemoSalesStage.selling ||
                  PublicDemoSalesStage.partnerInterviewFailed ||
                  PublicDemoSalesStage.clientInterviewFailed => true,
                  _ => false,
                }))
          engineer,
    ];
  }

  /// 待機中だが、技術力が案件の基準（[PublicDemoEngineerRuntime
  /// .fieldSalesCapabilityRequirement]）に届かず、まだ案件に出せない社員.
  static List<PublicDemoEngineerSales> untrainedIdleEngineers(
    PublicDemoAggregate aggregate,
  ) {
    final state = aggregate.state;
    return [
      for (final engineer in aggregate.workflow.engineers)
        if (!PublicDemoFrameDisplay.isWorking(aggregate, engineer.id) &&
            !PublicDemoFrameDisplay.isPending(aggregate, engineer.id) &&
            state.runtimeForOrNull(engineer.id) != null &&
            !state.runtimeForOrNull(engineer.id)!.isReadyForFieldSales &&
            (PublicDemoFrameDisplay.isReleased(aggregate, engineer.id) ||
                switch (engineer.stage) {
                  PublicDemoSalesStage.waiting ||
                  PublicDemoSalesStage.skillSheet ||
                  PublicDemoSalesStage.selling ||
                  PublicDemoSalesStage.partnerInterviewFailed ||
                  PublicDemoSalesStage.clientInterviewFailed => true,
                  _ => false,
                }))
          engineer,
    ];
  }

  /// 提案中（面談同席を待っている）社員.
  static List<PublicDemoEngineerSales> proposedEngineers(
    PublicDemoAggregate aggregate,
  ) => [
    for (final engineer in aggregate.workflow.engineers)
      if (!PublicDemoFrameDisplay.isWorking(aggregate, engineer.id) &&
          (engineer.stage == PublicDemoSalesStage.introduced ||
              engineer.stage == PublicDemoSalesStage.partnerInterviewPassed))
        engineer,
  ];

  /// Owner実プレイ指摘: 待機の人ごとの「次にやること」か「出せない理由」.
  /// ok は案件に向けて進められるとき true（顔の横に緑、不足は赤）.
  static ({String text, bool ok})? waitingNote(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final engineer = aggregate.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return null;
    if (proposedEngineers(aggregate).any((e) => e.id == engineerId)) {
      final atClient =
          engineer.stage == PublicDemoSalesStage.partnerInterviewPassed;
      return (text: atClient ? '提案中：次は客先面談' : '提案中：次は上位会社面談', ok: true);
    }
    if (idleEngineers(aggregate).any((e) => e.id == engineerId)) {
      if (!_hasTurn(aggregate)) return (text: '出せる。今月の行動なし', ok: false);
      final project = bestProjectFor(aggregate, engineerId);
      if (project == null) return (text: '不足：今月合う案件なし', ok: false);
      return (text: '案件に出せる：${project.title}', ok: true);
    }
    if (untrainedIdleEngineers(aggregate).any((e) => e.id == engineerId)) {
      final capability = _capabilityOf(aggregate, engineerId);
      const need = PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement;
      // Owner決定 2026-12-16: 数値は案件側の条件と分かる形で出す.
      if (aggregate.state.trainingSelections.containsKey(engineerId)) {
        return (text: '研修中：求める技術力$need・今$capability', ok: true);
      }
      return (
        text: '$noProjectLine（求める技術力$need・今$capability）',
        ok: false,
      );
    }
    return null;
  }

  /// Owner決定 2026-12-16: 技術力60に届かない人のバッジ.
  static const String noProjectLine = '今の経験・技術力では、提案できる案件がありません';

  /// 提案条件 案B（Owner決定 2026-12-16）: [engineerId] を [project] に出した
  /// ときの面談の見込み（高／中／低）と理由1行。単価帯の条件に届かなくても
  /// 提案はでき、見込みが大きく下がる。数値は出さない（HIDDEN-PARAMS-1）.
  static ({PublicDemoChance chance, String reason, PublicDemoProposalGap? gap})?
  proposalOutlook(
    PublicDemoAggregate aggregate,
    String engineerId,
    PublicDemoProjectCandidate project,
  ) {
    final runtime = aggregate.state.runtimeForOrNull(engineerId);
    if (runtime == null) return null;
    final gap = aggregate.proposalGapFor(engineerId, project.id);
    final rate = PublicDemoProposalCondition.estimatedRate(
      runtime: runtime,
      project: project.project,
      penalty: PublicDemoProposalCondition.penaltyFor(gap),
    );
    final prospect = PublicDemoEngineerProjectFit.compute(
      runtime: runtime,
      project: project.project,
    ).prospect;
    return (
      chance: switch (PublicDemoProposalCondition.chanceOf(rate)) {
        PublicDemoInterviewChance.high => PublicDemoChance.high,
        PublicDemoInterviewChance.medium => PublicDemoChance.medium,
        PublicDemoInterviewChance.low => PublicDemoChance.low,
      },
      reason: PublicDemoProposalCondition.reasonFor(
        gap: gap,
        prospect: prospect,
      ),
      gap: gap,
    );
  }

  /// 上位会社面談と客先面談の点（同じ人なら案件によらず同じ）.
  static ({int partner, int client}) interviewScores(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final engineer = aggregate.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return (partner: 0, client: 0);
    final capability = _capabilityOf(aggregate, engineerId);
    return (
      partner: PublicDemoInterviewEvaluator.evaluate(
        type: PublicDemoInterviewType.partner,
        profile: engineer.interviewProfile,
        actualCapability: capability,
      ).score,
      client: PublicDemoInterviewEvaluator.evaluate(
        type: PublicDemoInterviewType.client,
        profile: engineer.interviewProfile,
        actualCapability: capability,
      ).score,
    );
  }

  static PublicDemoChance chanceOfScore(int score) => score >= 70
      ? PublicDemoChance.high
      : score >= 60
      ? PublicDemoChance.medium
      : PublicDemoChance.low;

  static PublicDemoChance interviewChance(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final scores = interviewScores(aggregate, engineerId);
    return chanceOfScore(
      scores.partner < scores.client ? scores.partner : scores.client,
    );
  }

  /// [engineerId] に一番合う今月の案件（相性順）.
  static PublicDemoProjectCandidate? bestProjectFor(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final runtime = aggregate.state.runtimeForOrNull(engineerId);
    if (runtime == null) return null;
    final candidates = aggregate.projectCandidatesForMonth(
      aggregate.state.month,
    );
    if (candidates.isEmpty) return null;
    // 案B: 条件を満たす案件を先に、その中で相性順・単価の高い順.
    int unmet(PublicDemoProjectCandidate c) =>
        aggregate.proposalGapFor(engineerId, c.id)?.meetsConditions ?? true
        ? 0
        : 1;
    final ranked = [...candidates]
      ..sort((a, b) {
        final ua = unmet(a);
        final ub = unmet(b);
        if (ua != ub) return ua.compareTo(ub);
        final fa = PublicDemoEngineerProjectFit.compute(
          runtime: runtime,
          project: a.project,
        ).prospect.index;
        final fb = PublicDemoEngineerProjectFit.compute(
          runtime: runtime,
          project: b.project,
        ).prospect.index;
        return fa != fb
            ? fa.compareTo(fb)
            : b.monthlyRate.compareTo(a.monthlyRate);
      });
    return ranked.first;
  }

  static PublicDemoProjectCandidate? projectById(
    PublicDemoAggregate aggregate,
    String projectId,
  ) {
    // 前の月に提案した案件も、面談・結果待ちのあいだは同じ案件として見せる.
    for (var month = aggregate.state.month; month >= 1; month--) {
      final hit = aggregate
          .projectCandidatesForMonth(month)
          .where((c) => c.id == projectId)
          .firstOrNull;
      if (hit != null) return hit;
    }
    return null;
  }

  static String? proposedProjectTitle(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final projectId = aggregate.matchingProposalFor(engineerId)?.projectId;
    if (projectId == null) return null;
    return projectById(aggregate, projectId)?.title;
  }

  // -------------------------------------------------------------------------
  // 判断待ち（ホームの「次にやること」の候補）
  // -------------------------------------------------------------------------

  static List<PublicDemoPendingDecision> pending(
    PublicDemoAggregate aggregate,
  ) {
    final state = aggregate.state;
    final month = state.month;
    final workflow = aggregate.workflow;
    final items = <PublicDemoPendingDecision>[];
    final hasTurn = _hasTurn(aggregate);

    // 7月: 夏の賞与（決めないと月を締められない）.
    if (month == 7 && !state.summerBonusDecisionConfirmed) {
      items.add(
        const PublicDemoPendingDecision(
          id: 'summer-bonus',
          kind: PublicDemoDecisionKind.summerBonus,
          title: '夏の賞与を決める',
          detail: '決めないと7月を締められない',
          costLabel: '賞与',
          importance: 5,
          buttonLabel: '賞与を決める',
        ),
      );
    }

    // 受注済みで今月から稼働できる人.
    for (final engineer in workflow.engineers) {
      if (engineer.stage != PublicDemoSalesStage.ordered) continue;
      if (!PublicDemoRecoveryEligibility.isEligible(
        state: state,
        workflow: workflow,
        engineerId: engineer.id,
      )) {
        continue;
      }
      items.add(
        PublicDemoPendingDecision(
          id: 'start-${engineer.id}',
          kind: PublicDemoDecisionKind.startWork,
          title: '${engineer.name}を稼働させる',
          detail: '受注済み。今月から売上になる',
          costLabel: 'なし',
          importance: 6,
          engineerId: engineer.id,
          personId: engineer.id,
          buttonLabel: '稼働させる',
        ),
      );
    }

    // 提案中 → 上位会社面談（行動1）→ 客先面談（行動なし）.
    for (final engineer in proposedEngineers(aggregate)) {
      final atClient =
          engineer.stage == PublicDemoSalesStage.partnerInterviewPassed;
      if (!atClient && !hasTurn) continue;
      final interview = atClient ? '客先面談' : '上位会社面談';
      final project = proposedProjectTitle(aggregate, engineer.id);
      items.add(
        PublicDemoPendingDecision(
          id: 'attend-${engineer.id}',
          kind: PublicDemoDecisionKind.attendInterview,
          title: '次：$interviewに同席する',
          detail: '${engineer.name}${project == null ? '' : '・$project'}',
          costLabel: atClient ? 'なし' : '行動1',
          importance: 8,
          engineerId: engineer.id,
          personId: engineer.id,
          projectId: aggregate.matchingProposalFor(engineer.id)?.projectId,
          buttonLabel: '$interviewに同席',
        ),
      );
    }

    // 6月: 7月以降の継続と、続かない人の次の案件.
    if (month == 6) {
      for (final assignment in workflow.assignments) {
        switch (assignment.nextOrderStatus) {
          case PublicDemoNextOrderStatus.undecided:
          case PublicDemoNextOrderStatus.offered:
            items.add(
              PublicDemoPendingDecision(
                id: 'continue-${assignment.engineerId}',
                kind: PublicDemoDecisionKind.continuation,
                title: '${assignment.engineerName}の7月以降',
                detail: '${assignment.projectName}で続けられるか確かめる',
                costLabel: 'なし',
                importance: 12,
                engineerId: assignment.engineerId,
                personId: assignment.engineerId,
                buttonLabel: '確かめる',
              ),
            );
          case PublicDemoNextOrderStatus.accepted:
            break;
          case PublicDemoNextOrderStatus.notOffered:
            final stage = assignment.replacementStage;
            if (stage == PublicDemoReplacementStage.ordered) break;
            final needsTurn =
                stage != PublicDemoReplacementStage.partnerPassed &&
                stage != PublicDemoReplacementStage.clientPassed;
            if (needsTurn && !hasTurn) break;
            items.add(
              PublicDemoPendingDecision(
                id: 'replace-${assignment.engineerId}',
                kind: PublicDemoDecisionKind.replacement,
                title: '${assignment.engineerName}の次の案件',
                detail: '7月で今の契約が終わる。別の案件に出す',
                costLabel: needsTurn ? '行動1' : 'なし',
                importance: 14,
                engineerId: assignment.engineerId,
                personId: assignment.engineerId,
                buttonLabel: '次の案件を探す',
              ),
            );
        }
      }
    }

    // 待機中 → 案件に入れる（営業タブの該当案件へ）.
    if (hasTurn) {
      for (final engineer in idleEngineers(aggregate)) {
        final project = bestProjectFor(aggregate, engineer.id);
        if (project == null) continue;
        final cost = PublicDemoFrameDisplay.laborCostOf(aggregate, engineer.id);
        items.add(
          PublicDemoPendingDecision(
            id: 'place-${engineer.id}',
            kind: PublicDemoDecisionKind.placeIdle,
            title: '待機中の${engineer.name}を案件に入れる',
            detail: cost > 0
                ? '待機中は給与だけ出ていく（月−${publicDemoManYen(cost)}）'
                : '待機中は売上がない',
            costLabel: '面談で行動1',
            importance: 15,
            engineerId: engineer.id,
            personId: engineer.id,
            projectId: project.id,
            buttonLabel: '案件に提案する',
          ),
        );
      }
    }

    // 待機中だがまだ案件に出せない → 研修で力を伸ばす（プレイ検証の指摘3:
    // 技術力が足りない待機者は、これまで次にやることに一度も出なかった）.
    for (final engineer in untrainedIdleEngineers(aggregate)) {
      if (!canTrain(aggregate, engineer.id)) continue;
      final capability = _capabilityOf(aggregate, engineer.id);
      items.add(
        PublicDemoPendingDecision(
          id: 'train-${engineer.id}',
          kind: PublicDemoDecisionKind.trainIdle,
          title: '待機中の${engineer.name}を研修で伸ばす',
          detail:
              '求める技術力${PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement}・今$capability',
          costLabel: publicDemoManYen(
            PublicDemoInternalTrainingTransaction.cost,
          ),
          importance: 16,
          engineerId: engineer.id,
          personId: engineer.id,
          buttonLabel: '研修を決める',
        ),
      );
    }

    // 入社前の営業（入社と同時に稼働させる）.
    for (final applicant in workflow.applicants) {
      if (applicant.hasJoined) continue;
      final stage = applicant.stage;
      final active = switch (stage) {
        PublicDemoApplicantStage.offerAccepted =>
          applicant.canEnterPreJoinSales,
        PublicDemoApplicantStage.preEntrySkillSheet ||
        PublicDemoApplicantStage.preEntrySelling ||
        PublicDemoApplicantStage.preEntryIntroduced ||
        PublicDemoApplicantStage.preEntryPartnerPassed ||
        PublicDemoApplicantStage.preEntryClientPassed => true,
        _ => false,
      };
      if (!active) continue;
      final needsTurn =
          stage != PublicDemoApplicantStage.preEntryPartnerPassed &&
          stage != PublicDemoApplicantStage.preEntryClientPassed;
      if (needsTurn && !hasTurn) continue;
      items.add(
        PublicDemoPendingDecision(
          id: 'preentry-${applicant.id}',
          kind: PublicDemoDecisionKind.preEntrySales,
          title: '入社前の${applicant.name}を案件に出す',
          detail: '入社と同時に稼働できれば待機がない',
          costLabel: needsTurn ? '行動1' : 'なし',
          importance: 16,
          applicantId: applicant.id,
          personId: applicant.id,
          // 公開版4〜9月検証: カードの題名（案件に出す）とボタンの文言を揃える.
          buttonLabel: '案件に出すか決める',
        ),
      );
    }

    // 採用: 面接の済んだ人 → 採否、応募者 → 面接.
    for (final applicant in workflow.applicants) {
      if (applicant.hasJoined) continue;
      switch (applicant.stage) {
        case PublicDemoApplicantStage.interviewed:
          items.add(
            PublicDemoPendingDecision(
              id: 'hire-${applicant.id}',
              kind: PublicDemoDecisionKind.hireDecision,
              title: '${applicant.name}を採用するか',
              detail:
                  '希望月給${publicDemoManYen(applicant.requestedMonthlySalary)}・面接${applicant.interviewScore}点',
              costLabel: '人件費',
              importance: 22,
              applicantId: applicant.id,
              personId: applicant.id,
              buttonLabel: '採否を決める',
            ),
          );
        case PublicDemoApplicantStage.applied:
        case PublicDemoApplicantStage.resumeReviewed:
          if (!hasTurn) break;
          items.add(
            PublicDemoPendingDecision(
              id: 'candidate-${applicant.id}',
              kind: PublicDemoDecisionKind.candidateInterview,
              title: '${applicant.name}と採用面接する',
              detail:
                  '希望月給${publicDemoManYen(applicant.requestedMonthlySalary)}',
              costLabel: '行動1',
              importance: 25,
              applicantId: applicant.id,
              personId: applicant.id,
              buttonLabel: '面接するか決める',
            ),
          );
        default:
          break;
      }
    }

    // 求人媒体.
    if (canRecruit(aggregate)) {
      items.add(
        const PublicDemoPendingDecision(
          id: 'recruit',
          kind: PublicDemoDecisionKind.recruit,
          title: '求人を出すか',
          detail: '応募者が来月までに集まる',
          costLabel: '10万円',
          importance: 45,
          buttonLabel: '求人を決める',
        ),
      );
    }

    // 営業担当.
    if (PublicDemoSalesRep.canHire(state)) {
      items.add(
        PublicDemoPendingDecision(
          id: 'sales-rep',
          kind: PublicDemoDecisionKind.salesRep,
          title: '営業担当を採用するか',
          detail:
              '${PublicDemoSalesRep.candidateName}・翌月から行動+${PublicDemoSalesRep.addedSalesCapacity}（月給${publicDemoManYen(PublicDemoSalesRep.monthlySalary)}固定）',
          costLabel:
              '人件費 月${publicDemoManYen(PublicDemoSalesRep.monthlyLaborCost)}',
          importance: 50,
          buttonLabel: '採用を決める',
          personId: PublicDemoSalesRep.personId,
        ),
      );
    }

    // 昇給の相談と、創業メンバーとの話（会話の窓）.
    for (final applicant in workflow.joinedApplicants) {
      if (!applicant.canRequestRaiseIn(month)) continue;
      items.add(
        PublicDemoPendingDecision(
          id: 'raise-${applicant.id}',
          kind: PublicDemoDecisionKind.raise,
          title: '${applicant.name}の昇給の相談',
          detail: '給与を上げるか決める',
          costLabel: '人件費',
          importance: 55,
          applicantId: applicant.id,
          personId: applicant.id,
          buttonLabel: '相談に乗る',
        ),
      );
    }
    final assignedIds = workflow.assignedEngineerIds(month: month);
    for (final engineer in workflow.engineers) {
      if (!PublicDemoFounderFollowUp.isEligible(
        engineer: engineer,
        month: month,
        assignedEngineerIds: assignedIds,
      )) {
        continue;
      }
      items.add(
        PublicDemoPendingDecision(
          id: 'founder-${engineer.id}',
          kind: PublicDemoDecisionKind.founderFollowUp,
          title: '${engineer.name}と話す',
          detail: '創業メンバーの気持ちを聞く',
          costLabel: 'なし',
          importance: 56,
          engineerId: engineer.id,
          personId: engineer.id,
          buttonLabel: '話を聞く',
        ),
      );
    }
    return items;
  }

  static bool canRecruit(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    return state.month >= 5 &&
        state.isRecruitmentMediaWindowMonth(state.month) &&
        state.canUseRecruitmentMediaInMonth(state.month) &&
        !state.isCloseBlocked;
  }

  static bool canTrain(PublicDemoAggregate aggregate, String engineerId) {
    final state = aggregate.state;
    return !PublicDemoFrameDisplay.isWorking(aggregate, engineerId) &&
        !state.trainingSelections.containsKey(engineerId) &&
        !state.isCloseBlocked &&
        !state.isFinanciallyRestricted &&
        state.cash >= PublicDemoInternalTrainingTransaction.cost;
  }

  // -------------------------------------------------------------------------
  // 判断シート
  // -------------------------------------------------------------------------

  /// 案件カードのタップで開く判断シートの判断.
  static PublicDemoPendingDecision projectDecision(
    PublicDemoAggregate aggregate,
    String projectId,
  ) {
    final project = projectById(aggregate, projectId);
    return PublicDemoPendingDecision(
      id: 'project-$projectId',
      kind: PublicDemoDecisionKind.proposeProject,
      title: project?.title ?? '案件',
      detail: '',
      costLabel: '面談で行動1',
      importance: 0,
      projectId: projectId,
    );
  }

  /// 社員カードのタップで開く判断シートの判断.
  static PublicDemoPendingDecision employeeDecision(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) => PublicDemoPendingDecision(
    id: 'employee-$engineerId',
    kind: PublicDemoDecisionKind.employee,
    title: _nameOf(aggregate, engineerId),
    detail: '',
    costLabel: '',
    importance: 0,
    engineerId: engineerId,
    personId: engineerId,
  );

  static PublicDemoDecisionSpec? specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => switch (decision.kind) {
    PublicDemoDecisionKind.proposeProject => _projectSpec(aggregate, decision),
    PublicDemoDecisionKind.attendInterview => _attendSpec(aggregate, decision),
    PublicDemoDecisionKind.startWork => _startSpec(aggregate, decision),
    PublicDemoDecisionKind.preEntrySales => _preEntrySpec(aggregate, decision),
    PublicDemoDecisionKind.continuation => _continuationSpec(
      aggregate,
      decision,
    ),
    PublicDemoDecisionKind.replacement => _replacementSpec(aggregate, decision),
    PublicDemoDecisionKind.candidateInterview => _candidateSpec(
      aggregate,
      decision,
    ),
    PublicDemoDecisionKind.hireDecision => _hireSpec(aggregate, decision),
    PublicDemoDecisionKind.recruit => _recruitSpec(aggregate, decision),
    PublicDemoDecisionKind.summerBonus => _bonusSpec(aggregate, decision),
    PublicDemoDecisionKind.salesRep => _salesRepSpec(aggregate, decision),
    PublicDemoDecisionKind.employee ||
    PublicDemoDecisionKind.trainIdle => _employeeSpec(aggregate, decision),
    _ => null,
  };

  static String? _voice(PublicDemoAggregate aggregate) =>
      PublicDemoDecisions.salesVoiceNameFor(aggregate);

  static PublicDemoDecisionSpec _projectSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final project = projectById(aggregate, decision.projectId ?? '');
    final idle = idleEngineers(aggregate);
    final runtimeOf = aggregate.state.runtimeForOrNull;
    final ranked = [...idle]
      ..sort((a, b) {
        int rank(PublicDemoEngineerSales e) {
          final runtime = runtimeOf(e.id);
          if (runtime == null || project == null) return 9;
          return PublicDemoEngineerProjectFit.compute(
            runtime: runtime,
            project: project.project,
          ).prospect.index;
        }

        return rank(a).compareTo(rank(b));
      });
    final shown = ranked.take(2).toList();
    final noTurn = _noTurn(aggregate);
    final tier = PublicDemoProjectTier.forProjectId(project?.id);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: project?.title ?? decision.title,
      situation: project == null
          ? '今月の案件ではありません'
          : tier == null
          ? '${project.clientName}・単価帯${PublicDemoProjectBands.rateBandFor(project.monthlyRate)}'
          : '${project.clientName}・${PublicDemoProjectTier.bandLabel(tier)}。${PublicDemoProjectTier.conditionWords(tier)}（届かなくても出せるが、面談は厳しい）',
      hiyoriOpinion: '相性の良い人を出しましょう。',
      salesOpinion: '待機を減らすのが先です。',
      salesVoiceName: _voice(aggregate),
      options: [
        for (final engineer in shown)
          () {
            final cost = PublicDemoFrameDisplay.laborCostOf(
              aggregate,
              engineer.id,
            );
            final outlook = project == null
                ? null
                : proposalOutlook(aggregate, engineer.id, project);
            // プレイ検証の指摘7: 提案そのものは行動を使わない（使うのは次の
            // 面談同席）。表示を実際の消費に合わせる.
            return PublicDemoDecisionOption(
              id: 'propose:${engineer.id}',
              label: '${engineer.name}を出す',
              cost: '提案は無料',
              outcome: '提案中になる。次の面談同席で行動1',
              chance: outlook?.chance,
              chanceNote: outlook?.gap?.meetsConditions == false
                  ? '条件外'
                  : null,
              chanceReason: outlook == null
                  ? null
                  : '面談の見込み：${outlook.reason}',
              ifDeclined: cost > 0
                  ? '待機のまま（月−${publicDemoManYen(cost)}）'
                  : '待機のまま',
              disabledReason: project == null
                  ? '今月の案件ではありません'
                  : noTurn == null
                  ? null
                  : '面談同席に使う行動が残っていません',
              personId: engineer.id,
            );
          }(),
        PublicDemoDecisionOption(
          id: _skip,
          label: shown.isEmpty ? '出せる人がいない' : 'この案件は今月見送る',
          cost: 'なし',
          outcome: '行動を他に回せる',
          ifDeclined: '誰かを提案する',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _attendSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final project = proposedProjectTitle(aggregate, id);
    final proposedId = aggregate.matchingProposalFor(id)?.projectId;
    final candidate = proposedId == null
        ? null
        : projectById(aggregate, proposedId);
    final outlook = candidate == null
        ? null
        : proposalOutlook(aggregate, id, candidate);
    final scores = interviewScores(aggregate, id);
    final atClient =
        aggregate.workflow.engineers
            .where((e) => e.id == id)
            .firstOrNull
            ?.stage ==
        PublicDemoSalesStage.partnerInterviewPassed;
    final low = atClient
        ? scores.client
        : (scores.partner < scores.client ? scores.partner : scores.client);
    final interview = atClient ? '客先面談' : '上位会社面談';
    final chance = outlook?.chance ?? chanceOfScore(low);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameの$interviewに同席するか',
      situation: atClient
          ? '上位会社面談は合格。次は客先面談（合格で受注）'
          : '提案中${project == null ? '' : '：$project'}。上位会社面談→客先面談に合格で受注',
      hiyoriOpinion: switch (chance) {
        PublicDemoChance.high => '受かりやすい人です。同席しましょう。',
        PublicDemoChance.medium => '五分五分です。補足で押し上げましょう。',
        PublicDemoChance.low =>
          outlook?.gap?.meetsConditions == false
              ? '条件に届いていないので、かなり厳しいです。'
              : '今は受かりにくいです。',
      },
      salesOpinion: '今月決めれば早く稼げます。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'attend',
          label: '同席して$interviewに臨む',
          cost: atClient ? 'なし' : '行動1',
          outcome: atClient ? '客先面談をその場で行う。合格なら受注' : '上位会社面談をその場で行う。合格なら客先面談へ',
          chance: chance,
          chanceNote: outlook?.gap?.meetsConditions == false ? '条件外' : null,
          chanceReason: outlook == null
              ? '面談の点数（スキルと人柄）$low点・合格60点'
              : '面談の見込み：${outlook.reason}',
          ifDeclined: '提案中のまま来月へ',
          disabledReason: atClient ? null : _noTurn(aggregate),
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '今月は同席しない',
          cost: 'なし',
          outcome: '面談は進まず、提案中のまま来月へ',
          ifDeclined: '面談が進む',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _startSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final name = _nameOf(aggregate, decision.engineerId!);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameを稼働させる',
      situation: '受注済み',
      hiyoriOpinion: '今月から売上になります。',
      salesOpinion: 'すぐ入ってもらいましょう。',
      salesVoiceName: _voice(aggregate),
      options: const [
        PublicDemoDecisionOption(
          id: 'start',
          label: '今月から稼働',
          cost: 'なし',
          outcome: '今月から単価が売上になる',
          ifDeclined: '待機のまま',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _preEntrySpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == decision.applicantId)
        .firstOrNull;
    final score = applicant?.salesSkillFit ?? 0;
    final free =
        applicant?.stage == PublicDemoApplicantStage.preEntryPartnerPassed ||
        applicant?.stage == PublicDemoApplicantStage.preEntryClientPassed;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '入社前の${applicant?.name ?? ''}を案件に出すか',
      situation: '入社と同時に稼働させる',
      hiyoriOpinion: '入社前の面談は少し厳しめです。',
      salesOpinion: '待機なしで入れば一番得です。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'attend',
          label: '面談に同席して案件に出す',
          cost: free ? 'なし' : '行動1',
          outcome: '受かれば入社月から稼働',
          chance: score >= 70
              ? PublicDemoChance.high
              : score >= 65
              ? PublicDemoChance.medium
              : PublicDemoChance.low,
          chanceNote: '$score点',
          chanceReason: '入社前のスキルシート $score点（合格65点）',
          ifDeclined: '入社してから営業する',
          disabledReason: free ? null : _noTurn(aggregate),
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: 'この案件は今月見送る',
          cost: 'なし',
          outcome: '行動を他に回せる',
          ifDeclined: '面談に同席する',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _continuationSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final assignment = aggregate.workflow.assignments
        .where((a) => a.engineerId == id)
        .firstOrNull;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${_nameOf(aggregate, id)}の7月以降',
      situation: assignment?.projectName ?? '',
      hiyoriOpinion: '続けられるなら一番安心です。',
      salesOpinion: '断られたらすぐ次を探しましょう。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'confirm',
          label: '客先に確かめる',
          cost: 'なし',
          // Owner実プレイ指摘: 成否のない確認には成功率の円を出さない.
          outcome: '続くなら7月以降もそのまま。断られたら次の案件を探す',
          ifDeclined: '7月以降が決まらない',
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '客先への確認はあとにする',
          cost: 'なし',
          outcome: '今は決めない',
          ifDeclined: '客先に確かめる',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _replacementSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final assignment = aggregate.workflow.assignments
        .where((a) => a.engineerId == id)
        .firstOrNull;
    final capability = _capabilityOf(aggregate, id);
    final partner = assignment?.replacementPartnerScoreFor(capability) ?? 0;
    final client = assignment?.replacementClientScoreFor(capability) ?? 0;
    final stage = assignment?.replacementStage;
    final free =
        stage == PublicDemoReplacementStage.partnerPassed ||
        stage == PublicDemoReplacementStage.clientPassed;
    final low = free ? client : (partner < client ? partner : client);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${_nameOf(aggregate, id)}の次の案件',
      situation: '今の契約は6月で終わる',
      hiyoriOpinion: '7月に待機が出ないようにしましょう。',
      salesOpinion: '別の案件ならすぐ当てられます。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'replace',
          label: '別の案件で面談に臨む',
          cost: free ? 'なし' : '行動1',
          outcome: '受かれば7月から切り替え',
          chance: chanceOfScore(low),
          chanceNote: '$low点',
          chanceReason: '面談の点数（スキルと人柄）$low点・合格60点',
          ifDeclined: '7月から待機',
          disabledReason: free ? null : _noTurn(aggregate),
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '次の案件は今月見送る',
          cost: 'なし',
          outcome: '行動を他に回せる',
          ifDeclined: '次の案件を探す',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _candidateSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == decision.applicantId)
        .firstOrNull;
    final name = applicant?.name ?? '';
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameと面接するか',
      situation:
          '希望月給${publicDemoManYen(applicant?.requestedMonthlySalary ?? 0)}・経験${((applicant?.experienceMonths ?? 0) / 12).floor()}年',
      hiyoriOpinion: '面接で具体例が出るかを見ましょう。',
      salesOpinion: '早く採れば早く稼げます。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'interview',
          label: '採用面接する',
          cost: '行動1',
          outcome: '面接の点を見て採否を決める',
          ifDeclined: 'この人は採らない',
          disabledReason: _noTurn(aggregate),
        ),
        const PublicDemoDecisionOption(
          id: 'decline',
          label: 'この人の面接は見送る',
          cost: 'なし',
          outcome: '人件費は増えない',
          ifDeclined: '面接する',
        ),
      ],
    );
  }

  static PublicDemoSalaryOffer? offerFor(
    PublicDemoAggregate aggregate,
    String applicantId,
  ) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return null;
    return PublicDemoSalaryOfferEvaluator.evaluate(
      applicant: applicant,
      offeredMonthlySalary: applicant.requestedMonthlySalary,
    );
  }

  /// 採用条件の再設計（Owner決定 2026-12-16）: 希望より [percent]% 下げた
  /// 月給で提示する。受けるかどうかは [PublicDemoHiringOffer.decide] の
  /// 1回の抽選で決まり、断られたらこの候補者は採れない.
  static PublicDemoDecisionResult _offerBelowRequest(
    PublicDemoAggregate aggregate,
    String applicantId,
    int percent,
  ) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null || percent <= 0) {
      return PublicDemoDecisionResult(aggregate);
    }
    final offered = PublicDemoHiringOffer.discounted(
      applicant.requestedMonthlySalary,
      percent,
    );
    final offer = PublicDemoHiringOffer.decide(
      runSeed: aggregate.state.runSeed,
      month: aggregate.state.month,
      applicant: applicant,
      offered: offered,
    );
    final next = aggregate.acceptOffer(
      applicantId: applicantId,
      offer: offer,
      fiscalCloseId: PublicDemoFiscalCloseId.forMonth(aggregate.state.month),
    );
    if (identical(next, aggregate)) return PublicDemoDecisionResult(aggregate);
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      offer.accepted
          ? PublicDemoDecisionOutcome(
              success: true,
              title: '採用決定',
              line: '月給${publicDemoManYen(offered)}で受けてくれました。月末に入社します',
              personId: applicantId,
            )
          : PublicDemoDecisionOutcome(
              success: false,
              title: '提示を断られました',
              line: '効いたこと：希望より${percent ~/ 10}割低い月給が響いた',
              personId: applicantId,
            ),
    );
  }

  /// 「人件費＝月給36万円＋社会保険など15%＝月41万円」（360幅で1行に収まる長さ）.
  static String laborCostLine(int salary) {
    final extra = PublicDemoSalary.employerCostPercent - 100; // 会社負担の割合（%）.
    return '人件費＝月給${publicDemoManYen(salary)}＋社会保険など$extra%'
        '＝月${publicDemoManYen(PublicDemoSalary.laborCostFor(salary))}';
  }

  static PublicDemoDecisionSpec _hireSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == decision.applicantId)
        .firstOrNull;
    final offer = offerFor(aggregate, decision.applicantId ?? '');
    final salary = applicant?.requestedMonthlySalary ?? 0;
    final accepted = offer?.accepted ?? false;
    // 採用条件の再設計（Owner決定 2026-12-16）: 希望より下げて提示できる.
    // 成否は高／中／低と理由1行で示す（1割まで高、2割で中、それ以下は低）.
    PublicDemoDecisionOption discountOption(int percent) {
      final offered = PublicDemoHiringOffer.discounted(salary, percent);
      final chance = PublicDemoHiringOffer.chanceFor(
        requested: salary,
        offered: offered,
      );
      return PublicDemoDecisionOption(
        id: 'offer:$percent',
        label: '${percent ~/ 10}割下げて月給${publicDemoManYen(offered)}で提示',
        cost:
            '人件費 月${publicDemoManYen(PublicDemoSalary.laborCostFor(offered))}',
        outcome: '受けたら月末に入社。断られたらこの人は採れない',
        chance: switch (chance) {
          PublicDemoHiringChance.certain ||
          PublicDemoHiringChance.high => PublicDemoChance.high,
          PublicDemoHiringChance.medium => PublicDemoChance.medium,
          PublicDemoHiringChance.low => PublicDemoChance.low,
        },
        chanceReason: PublicDemoHiringOffer.reasonFor(chance),
        ifDeclined: '人件費は増えない',
        disabledReason: accepted ? null : 'この人は希望どおりでも入社しない',
      );
    }

    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${applicant?.name ?? ''}を採用するか',
      // 公開版4〜9月検証: 月給と人件費の差（36万→41万）を1行で説明する.
      situation:
          '面接${applicant?.interviewScore ?? 0}点\n${laborCostLine(salary)}',
      hiyoriOpinion: '待機が増えるなら、急がなくて大丈夫です。',
      salesOpinion: '人がいないと上の案件は取れません。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'hire',
          label: '月給${publicDemoManYen(salary)}で採用',
          cost:
              '人件費 月${publicDemoManYen(PublicDemoSalary.laborCostFor(salary))}',
          // PR #275再検証: 成功率の円は成否のある判断だけに出す。採用は
          // 希望どおりの給与なら必ず入社するので、円を出さない.
          outcome: accepted ? '希望どおりの給与なので、月末に必ず入社。営業に出せる' : '月末に入社。営業に出せる',
          ifDeclined: '人件費は増えない',
          disabledReason: accepted ? null : 'この条件では入社しない',
        ),
        if (salary > 0) ...[discountOption(10), discountOption(20)],
        const PublicDemoDecisionOption(
          id: 'decline',
          label: 'この人の採用は見送る',
          cost: 'なし',
          outcome: '人件費は増えない',
          ifDeclined: '採用する',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _recruitSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final paid = PublicDemoRecruitmentMedium.engineer;
    final free = PublicDemoRecruitmentMedium.free;
    final affordable = aggregate.state.cash >= paid.cost;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '求人を出すか',
      situation: '月に1回まで',
      hiyoriOpinion: '採っても案件がないと待機になります。',
      salesOpinion: '人が増えれば稼ぐ力が上がります。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'recruit:engineer',
          label: '求人媒体（${paid.applicantCount}名）',
          cost: publicDemoManYen(paid.cost),
          outcome: '応募者が${paid.applicantCount}名来る',
          ifDeclined: '応募者は増えない',
          disabledReason: affordable ? null : '現金が足りません',
        ),
        PublicDemoDecisionOption(
          id: 'recruit:free',
          label: '無料の求人（${free.applicantCount}名）',
          cost: 'なし',
          outcome: '応募者が${free.applicantCount}名来る',
          ifDeclined: '応募者は増えない',
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '求人は今月出さない',
          cost: 'なし',
          outcome: '人件費は増えない',
          ifDeclined: '求人を出す',
        ),
      ],
    );
  }

  static int julyMonthlyExpenses(PublicDemoAggregate aggregate) =>
      PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        hires: aggregate.workflow.joinedApplicants,
        month: 7,
      );

  static PublicDemoDecisionSpec _bonusSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    PublicDemoDecisionOption option(
      PublicDemoSummerBonusPlan plan,
      String label,
    ) {
      final preview = PublicDemoMonthlyClose.previewJuly(
        state: aggregate.state,
        monthlyExpenses: julyMonthlyExpenses(aggregate),
        applicants: aggregate.workflow.joinedApplicants,
        plan: plan,
        assignedRates: aggregate.billingRates,
      );
      return PublicDemoDecisionOption(
        id: 'bonus:${plan.name}',
        label: label,
        cost: plan == PublicDemoSummerBonusPlan.none
            ? 'なし'
            : publicDemoManYen(preview.bonusAmount),
        outcome: '月末の現金 ${publicDemoManYen(preview.projectedCash)}',
        ifDeclined: '',
      );
    }

    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '夏の賞与',
      situation: '7月末に支払う',
      hiyoriOpinion: '払えば満足度が上がります。',
      salesOpinion: '現金は営業と採用に回したいです。',
      salesVoiceName: _voice(aggregate),
      options: [
        option(PublicDemoSummerBonusPlan.none, 'なし'),
        option(PublicDemoSummerBonusPlan.half, '0.5か月分'),
        option(PublicDemoSummerBonusPlan.one, '1か月分'),
      ],
    );
  }

  static PublicDemoDecisionSpec _salesRepSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    const name = PublicDemoSalesRep.candidateName;
    final salary = publicDemoManYen(PublicDemoSalesRep.monthlySalary);
    final labor = publicDemoManYen(PublicDemoSalesRep.monthlyLaborCost);
    const base = PublicDemoSalesRep.baseSalesCapacity;
    const added = PublicDemoSalesRep.addedSalesCapacity;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '営業担当を採用するか',
      situation: '候補は$name。案件には出ず、営業だけを担当する（1名まで）',
      // Owner実プレイ指摘: 月給は固定（歩合なし）。社会保険込みの人件費と
      // 同じ数字だけを使い、「固定費」とは呼ばない.
      hiyoriOpinion: '月給$salary固定（歩合なし）。社会保険込みで人件費は月$labor増えます。',
      salesOpinion: '行動が増えれば待機を減らせます。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'hire-rep',
          label: '$nameを採用する',
          personId: PublicDemoSalesRep.personId,
          cost: '人件費 月$labor',
          outcome: '月給$salary固定（歩合なし）。翌月から今月の行動が$base→${base + added}回',
          ifDeclined: '行動は月$base回のまま',
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '営業担当は今は採用しない',
          cost: 'なし',
          outcome: '人件費は増えない。行動は月$base回のまま',
          ifDeclined: '$nameを採用する',
          pass: true,
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _employeeSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final sat = aggregate.satisfactionByEngineerId[id] ?? 50;
    final working = PublicDemoFrameDisplay.isWorking(aggregate, id);
    final canTalk = PublicDemoSatisfaction.canHoldOneOnOne(
      state: aggregate.state,
      workflow: aggregate.workflow,
      engineerId: id,
    );
    final trainable = canTrain(aggregate, id);
    final capability = _capabilityOf(aggregate, id);
    final ready =
        aggregate.state.runtimeForOrNull(id)?.isReadyForFieldSales ?? true;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: name,
      situation:
          '満足度$sat・${working
              ? '参画中'
              : PublicDemoFrameDisplay.of(aggregate).faces.any((f) => f.engineerId == id && f.state == PublicDemoFaceState.pending)
              ? '参画決定・来月から稼働'
              : '待機中'}${ready ? '' : '・$noProjectLine（求める技術力${PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement}・今$capability）'}',
      hiyoriOpinion: '話を聞くと気持ちが上向きます。',
      salesOpinion: '研修で技術力がつけば単価が上がります。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'train',
          label: '社内研修',
          cost: publicDemoManYen(PublicDemoInternalTrainingTransaction.cost),
          outcome: '月末に技術力が伸びる',
          ifDeclined: '技術力は今のまま',
          disabledReason: trainable
              ? null
              : working
              ? '参画中は研修できない'
              : '今月は研修できない',
        ),
        PublicDemoDecisionOption(
          id: 'talk',
          label: '1on1で話す',
          cost: '行動1',
          outcome: '月末に満足度が上がる',
          ifDeclined: '満足度は今の流れのまま',
          disabledReason: canTalk ? null : (_noTurn(aggregate) ?? '今月はもう話した'),
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '今は何もしない',
          cost: 'なし',
          outcome: '研修も1on1もしない',
          ifDeclined: '研修か1on1',
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 適用
  // -------------------------------------------------------------------------

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
    String optionId,
  ) {
    if (optionId == _skip) return PublicDemoDecisionResult(aggregate);
    switch (decision.kind) {
      case PublicDemoDecisionKind.placeIdle:
        return PublicDemoDecisionResult(
          aggregate,
          PublicDemoDecisionFollowUp.openSales,
        );
      case PublicDemoDecisionKind.proposeProject:
        if (!optionId.startsWith('propose:')) {
          return PublicDemoDecisionResult(aggregate);
        }
        return propose(
          aggregate,
          engineerId: optionId.substring('propose:'.length),
          projectId: decision.projectId!,
        );
      case PublicDemoDecisionKind.attendInterview:
        return attend(aggregate, decision.engineerId!);
      case PublicDemoDecisionKind.startWork:
        return PublicDemoDecisionResult(
          aggregate.recoverAssignment(decision.engineerId!),
        );
      case PublicDemoDecisionKind.preEntrySales:
        return _preEntry(aggregate, decision.applicantId!);
      case PublicDemoDecisionKind.continuation:
        return _continue(aggregate, decision.engineerId!);
      case PublicDemoDecisionKind.replacement:
        return _replace(aggregate, decision.engineerId!);
      case PublicDemoDecisionKind.candidateInterview:
        final id = decision.applicantId!;
        if (optionId == 'decline') {
          final applicant = aggregate.workflow.applicants
              .where((a) => a.id == id)
              .firstOrNull;
          final reviewed = applicant?.stage == PublicDemoApplicantStage.applied
              ? aggregate.reviewResume(id)
              : aggregate;
          return PublicDemoDecisionResult(reviewed.rejectApplicant(id));
        }
        final result = aggregate.completeInterview(id);
        if (!result.isCompleted) return PublicDemoDecisionResult(aggregate);
        final interviewed = result.aggregate.workflow.applicants
            .where((a) => a.id == id)
            .firstOrNull;
        return PublicDemoDecisionResult(
          result.aggregate,
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: true,
            title: '面接 ${interviewed?.interviewScore ?? 0}点',
            line: '次は採用するか決めます',
            personId: id,
          ),
        );
      case PublicDemoDecisionKind.hireDecision:
        final id = decision.applicantId!;
        if (optionId == 'decline') {
          return PublicDemoDecisionResult(aggregate.rejectApplicant(id));
        }
        if (optionId.startsWith('offer:')) {
          return _offerBelowRequest(
            aggregate,
            id,
            int.tryParse(optionId.substring('offer:'.length)) ?? 0,
          );
        }
        final offer = offerFor(aggregate, id);
        if (offer == null || !offer.accepted) {
          return PublicDemoDecisionResult(aggregate);
        }
        return PublicDemoDecisionResult(
          aggregate.acceptOffer(
            applicantId: id,
            offer: offer,
            fiscalCloseId: PublicDemoFiscalCloseId.forMonth(
              aggregate.state.month,
            ),
          ),
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: true,
            title: '採用決定',
            line: '月末に入社します',
            personId: id,
          ),
        );
      case PublicDemoDecisionKind.recruit:
        final medium = optionId == 'recruit:engineer'
            ? PublicDemoRecruitmentMedium.engineer
            : PublicDemoRecruitmentMedium.free;
        final result = aggregate.recruit(medium);
        if (!result.isSuccess || result.aggregate == null) {
          return PublicDemoDecisionResult(aggregate);
        }
        return PublicDemoDecisionResult(
          result.aggregate!,
          PublicDemoDecisionFollowUp.openPeople,
        );
      case PublicDemoDecisionKind.summerBonus:
        final plan = PublicDemoSummerBonusPlan.values
            .where((p) => 'bonus:${p.name}' == optionId)
            .firstOrNull;
        if (plan == null) return PublicDemoDecisionResult(aggregate);
        return PublicDemoDecisionResult(
          aggregate.confirmSummerBonusDecision(plan),
        );
      case PublicDemoDecisionKind.salesRep:
        return PublicDemoDecisionResult(aggregate.hireSalesRep());
      case PublicDemoDecisionKind.employee:
      case PublicDemoDecisionKind.trainIdle:
        final id = decision.engineerId!;
        if (optionId == 'train') {
          return PublicDemoDecisionResult(aggregate.selectInternalTraining(id));
        }
        if (optionId == 'talk') {
          return PublicDemoDecisionResult(aggregate.holdOneOnOne(id));
        }
        return PublicDemoDecisionResult(aggregate);
      default:
        return PublicDemoDecisionResult(aggregate);
    }
  }

  /// 案件カードの判断シートから: [engineerId] を [projectId] に提案する（無料）。
  /// 段階は 待機→スキルシート→営業中→提案→紹介 と、戦略ボットと同じ順に進む.
  static PublicDemoDecisionResult propose(
    PublicDemoAggregate aggregate, {
    required String engineerId,
    required String projectId,
  }) {
    var current = aggregate;
    if (PublicDemoFrameDisplay.isReleased(current, engineerId)) {
      current = current.endAssignment(engineerId);
    }
    PublicDemoSalesStage? stageOf() => current.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    for (var step = 0; step < 6; step++) {
      final stage = stageOf();
      final before = current;
      switch (stage) {
        case PublicDemoSalesStage.waiting:
          current = current.startSkillSheetReview(engineerId);
        case PublicDemoSalesStage.skillSheet:
        case PublicDemoSalesStage.partnerInterviewFailed:
        case PublicDemoSalesStage.clientInterviewFailed:
          current = current.beginSelling(engineerId);
        case PublicDemoSalesStage.selling:
          current = current
              .proposeMatch(engineerId: engineerId, projectId: projectId)
              .introduceProject(engineerId);
        default:
          break;
      }
      if (identical(before, current)) break;
    }
    if (stageOf() != PublicDemoSalesStage.introduced) {
      return PublicDemoDecisionResult(aggregate);
    }
    return PublicDemoDecisionResult(current);
  }

  /// 面談同席: 上位会社面談（行動1）→ 客先面談 → 受注 → 稼働（7〜2月）.
  static PublicDemoDecisionResult attend(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    var current = aggregate;
    PublicDemoSalesStage? stageOf() => current.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    final project = proposedProjectTitle(aggregate, engineerId);
    if (stageOf() == PublicDemoSalesStage.introduced) {
      final next = current.recordEngineerInterviewResult(
        engineerId: engineerId,
        type: PublicDemoInterviewType.partner,
      );
      if (identical(next, current)) return PublicDemoDecisionResult(aggregate);
      current = next;
      if (stageOf() == PublicDemoSalesStage.partnerInterviewFailed) {
        return PublicDemoDecisionResult(
          current,
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: false,
            title: '上位会社の面談で見送り',
            line: '別の案件にまた出せます',
            personId: engineerId,
          ),
        );
      }
    }
    if (stageOf() == PublicDemoSalesStage.partnerInterviewPassed) {
      current = current.recordEngineerInterviewResult(
        engineerId: engineerId,
        type: PublicDemoInterviewType.client,
      );
      if (stageOf() == PublicDemoSalesStage.clientInterviewFailed) {
        return PublicDemoDecisionResult(
          current,
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: false,
            title: '客先面談で見送り',
            line: '別の案件にまた出せます',
            personId: engineerId,
          ),
        );
      }
    }
    return completeOrder(current, engineerId, project: project);
  }

  /// 客先面談に合格した人の受注を確定し、稼働（参画決定）まで進める。
  /// 面談ミニゲームの後にも同じ処理で受注を確定する（Owner確認: 同席したら
  /// ミニゲームへ。結果で受注／不採用が決まる）.
  static PublicDemoDecisionResult completeOrder(
    PublicDemoAggregate aggregate,
    String engineerId, {
    String? project,
  }) {
    var current = aggregate;
    PublicDemoSalesStage? stageOf() => current.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    project ??= proposedProjectTitle(aggregate, engineerId);
    if (stageOf() == PublicDemoSalesStage.clientInterviewPassed) {
      current = current.recordOrder(engineerId);
    }
    if (stageOf() != PublicDemoSalesStage.ordered) {
      return PublicDemoDecisionResult(current);
    }
    current = current.recoverAssignment(engineerId);
    final working = PublicDemoFrameDisplay.isWorking(current, engineerId);
    final rate = current.workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull
        ?.monthlyRate;
    return PublicDemoDecisionResult(
      current,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: '受注！',
        line: working
            ? '${project ?? '案件'}で今月から稼働${rate == null ? '' : '（単価${publicDemoManYen(rate)}）'}'
            : '${project ?? '案件'}で来月から稼働',
        personId: engineerId,
      ),
    );
  }

  static PublicDemoDecisionResult _preEntry(
    PublicDemoAggregate aggregate,
    String applicantId,
  ) {
    var current = aggregate;
    PublicDemoApplicantStage? stageOf() => current.workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull
        ?.stage;
    for (var step = 0; step < 8; step++) {
      final before = current;
      switch (stageOf()) {
        case PublicDemoApplicantStage.offerAccepted:
          current = current.beginPreEntrySkillSheet(applicantId);
        case PublicDemoApplicantStage.preEntrySkillSheet:
          current = current.beginPreEntrySelling(applicantId);
        case PublicDemoApplicantStage.preEntrySelling:
          current = current.introducePreEntryProject(applicantId);
        case PublicDemoApplicantStage.preEntryIntroduced:
          current = current.recordPreEntryPartnerInterviewResult(applicantId);
        case PublicDemoApplicantStage.preEntryPartnerPassed:
          current = current.recordPreEntryClientInterviewResult(applicantId);
        case PublicDemoApplicantStage.preEntryClientPassed:
          current = current.recordJuneOrder(applicantId);
        default:
          break;
      }
      if (identical(before, current)) break;
    }
    final stage = stageOf();
    if (identical(current, aggregate)) {
      return PublicDemoDecisionResult(aggregate);
    }
    final success = stage == PublicDemoApplicantStage.juneOrdered;
    return PublicDemoDecisionResult(
      current,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: success,
        title: success ? '受注！' : '面談で見送り',
        line: success ? '入社と同時に稼働します' : '入社してから営業します',
        personId: applicantId,
      ),
    );
  }

  static PublicDemoDecisionResult _continue(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final assignment = aggregate.workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    if (assignment == null) return PublicDemoDecisionResult(aggregate);
    var current = aggregate;
    if (assignment.nextOrderStatus == PublicDemoNextOrderStatus.undecided) {
      current = current.withAssignmentUpdate(
        engineerId,
        nextOrderStatus:
            assignment.willOfferNextMonthFor(
              _capabilityOf(aggregate, engineerId),
            )
            ? PublicDemoNextOrderStatus.offered
            : PublicDemoNextOrderStatus.notOffered,
      );
    }
    final now = current.workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    final offered = now?.nextOrderStatus == PublicDemoNextOrderStatus.offered;
    if (offered) {
      current = current.withAssignmentUpdate(
        engineerId,
        nextOrderStatus: PublicDemoNextOrderStatus.accepted,
      );
    }
    return PublicDemoDecisionResult(
      current,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: offered,
        title: offered ? '7月以降も継続' : '6月で終了',
        line: offered ? '${assignment.projectName}で続けます' : '別の案件を探せます',
        personId: engineerId,
      ),
    );
  }

  static PublicDemoDecisionResult _replace(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    var current = aggregate;
    PublicDemoAssignment? row() => current.workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    final capability = _capabilityOf(aggregate, engineerId);
    for (var step = 0; step < 6; step++) {
      final assignment = row();
      if (assignment == null) break;
      final before = current;
      switch (assignment.replacementStage) {
        case PublicDemoReplacementStage.none:
        case PublicDemoReplacementStage.partnerFailed:
        case PublicDemoReplacementStage.clientFailed:
          if (step > 0) break;
          current = current.withAssignmentUpdate(
            engineerId,
            replacementStage: PublicDemoReplacementStage.selling,
          );
        case PublicDemoReplacementStage.selling:
          current = current.withAssignmentUpdate(
            engineerId,
            replacementStage: PublicDemoReplacementStage.introduced,
          );
        case PublicDemoReplacementStage.introduced:
          if (current.state.salesRemaining <= 0) break;
          current = current.consumeSlotAndSetReplacementStage(
            engineerId,
            assignment.replacementPartnerScoreFor(capability) >= 60
                ? PublicDemoReplacementStage.partnerPassed
                : PublicDemoReplacementStage.partnerFailed,
          );
        case PublicDemoReplacementStage.partnerPassed:
          current = current.withAssignmentUpdate(
            engineerId,
            replacementStage:
                assignment.replacementClientScoreFor(capability) >= 60
                ? PublicDemoReplacementStage.clientPassed
                : PublicDemoReplacementStage.clientFailed,
          );
        case PublicDemoReplacementStage.clientPassed:
          current = current.withAssignmentUpdate(
            engineerId,
            replacementStage: PublicDemoReplacementStage.ordered,
          );
        case PublicDemoReplacementStage.ordered:
          break;
      }
      if (identical(before, current)) break;
    }
    final success =
        row()?.replacementStage == PublicDemoReplacementStage.ordered;
    if (identical(current, aggregate)) {
      return PublicDemoDecisionResult(aggregate);
    }
    return PublicDemoDecisionResult(
      current,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: success,
        title: success ? '受注！' : '面談で見送り',
        line: success ? '7月から別の案件に切り替え' : '7月から待機になる',
        personId: engineerId,
      ),
    );
  }
}

/// 案件の単価帯（5万円刻み）.
class PublicDemoProjectBands {
  const PublicDemoProjectBands._();

  static String rateBandFor(int rate) {
    final low = (rate ~/ 50000) * 5;
    return '$low〜${low + 5}万円';
  }

  /// 提案条件 案B（Owner決定 2026-12-16）: 今月の案件は単価帯（入門・標準・
  /// 上位）で見せる。受注した単価もこの帯の中で決まる.
  static String bandFor(PublicDemoProjectCandidate project) =>
      switch (PublicDemoProjectTier.forProjectId(project.id)) {
        final tier? => PublicDemoProjectTier.bandLabel(tier),
        null => rateBandFor(project.monthlyRate),
      };
}
