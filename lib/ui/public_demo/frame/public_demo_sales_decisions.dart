import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_exact_man.dart';
import '../../../game/public_demo/public_demo_assignment_pricing.dart';
import '../../../game/public_demo/public_demo_bonus.dart';
import '../../../game/public_demo/public_demo_settlement.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_annual_income.dart';
import '../../../game/public_demo/public_demo_foreign.dart';
import '../../../game/public_demo/public_demo_assignment.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_client_catalog.dart';
import '../../../game/public_demo/public_demo_position.dart';
import '../../../game/public_demo/public_demo_contract_talks.dart';
import '../../../game/public_demo/public_demo_contract.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_management_state.dart'
    show PublicDemoSecondStaffKind;
import '../../../game/public_demo/public_demo_employee_traits.dart';
import '../../../game/public_demo/public_demo_engineer_runtime.dart';
import '../../../game/public_demo/public_demo_fiscal_close_id.dart';
import '../../../game/public_demo/public_demo_first_ask.dart';
import '../../../game/public_demo/public_demo_founder_follow_up.dart';
import '../../../game/public_demo/public_demo_hiring_interview.dart';
import '../../../game/public_demo/public_demo_interview.dart';
import '../../../game/public_demo/public_demo_interview_game.dart';
import '../../../game/public_demo/public_demo_interview_judgement.dart';
import '../../../game/public_demo/public_demo_internal_training_transaction.dart';
import '../../../game/public_demo/public_demo_project_generator.dart';
import '../../../game/public_demo/public_demo_rate_negotiation.dart';
import '../../../game/public_demo/public_demo_recovery.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_recruitment_medium.dart';
import '../../../game/public_demo/public_demo_recruitment_season.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import '../../../game/public_demo/public_demo_salary.dart';
import '../../../game/public_demo/public_demo_sales_applicant.dart';
import '../../../game/public_demo/public_demo_sales_team.dart';
import '../../../game/public_demo/public_demo_salary_finance.dart';
import '../../../game/public_demo/public_demo_salary_offer.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import '../../../game/public_demo/public_demo_sales_rep.dart';
import '../../../game/public_demo/public_demo_skill_sheet_padding.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../../game/public_demo/public_demo_workflow_state.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_nurture_card.dart';
import 'public_demo_nurture_decisions.dart';
import 'public_demo_office_decisions.dart';
import 'public_demo_person_profile.dart';

/// 第3.5段階（モックv2の遷移）: 営業・採用・6月継続・夏の賞与・営業担当の判断。
///
/// 旧画面（案件を見る一覧・詳しい操作）を通らずに、案件カード→判断シート→
/// 進行中（人ごとの行）→「次：上位会社面談に同席する」→判断シート→面談ミニゲーム→結果、と進む。
/// どの判断も aggregate 自身のコマンドを、戦略ボット（経済検証）と同じ
/// 順番で呼ぶ（ドメインと経済は変えない）。
class PublicDemoSalesDecisions {
  const PublicDemoSalesDecisions._();

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String nameOf(PublicDemoAggregate aggregate, String engineerId) =>
      _nameOf(aggregate, engineerId);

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
      aggregate.state.salesRemaining > 0 ? null : '今月の行動は使い切り（来月回復）';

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
            !aggregate.isNextPlacementCommitted(engineer.id) &&
            !aggregate.isInHouseDeveloper(engineer.id) &&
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

  /// 待機中だが、力が案件の基準（[PublicDemoEngineerRuntime
  /// .fieldSalesCapabilityRequirement]）に届かず、まだ案件に提案できない社員.
  static List<PublicDemoEngineerSales> untrainedIdleEngineers(
    PublicDemoAggregate aggregate,
  ) {
    final state = aggregate.state;
    return [
      for (final engineer in aggregate.workflow.engineers)
        if (!PublicDemoFrameDisplay.isWorking(aggregate, engineer.id) &&
            !PublicDemoFrameDisplay.isPending(aggregate, engineer.id) &&
            !aggregate.isNextPlacementCommitted(engineer.id) &&
            !aggregate.isInHouseDeveloper(engineer.id) &&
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
      if (aggregate.state.trainingSelections.containsKey(engineerId)) {
        final language = PublicDemoClientBook.languageLabel(
          aggregate.trainingLanguageFor(engineerId),
        );
        return (text: '研修中：$languageの経験を1年分埋める', ok: true);
      }
      if (!aggregate.canProposeEngineer(engineerId)) {
        return (text: '佐藤健が参画すると提案できる', ok: false);
      }
      if (!_hasTurn(aggregate)) {
        return (text: '今月の行動なし（本人だけなら提案できる）', ok: false);
      }
      final project = bestProjectFor(aggregate, engineerId);
      if (project == null) return (text: '今月提案できる案件なし', ok: false);
      return (text: '提案できる案件：${project.title}', ok: true);
    }
    return null;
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

  /// 見込みの円の下に出すスキルの一致の度合い。「高」が並んでも違いが分かる
  /// ように、経験と案件の条件の差で示す（力や相性の点数は出さない: 2026-12-16）.
  static String matchMargin(PublicDemoOfferFit fit) {
    if (!fit.holdsLanguage) return '未経験';
    final months = fit.relevantMonths - fit.requiredYears * 12;
    if (months == 0) return '条件ちょうど';
    final years = PublicDemoClientBook.yearsLabel(months.abs());
    return months > 0 ? '余裕$years' : '不足$years';
  }

  /// 帳簿の案件の見込み（高・中・低）を判断シートの円に.
  static PublicDemoChance chanceOfOffer(PublicDemoOfferFit fit) =>
      switch (fit.outlook) {
        PublicDemoOfferOutlook.high => PublicDemoChance.high,
        PublicDemoOfferOutlook.medium => PublicDemoChance.medium,
        PublicDemoOfferOutlook.low => PublicDemoChance.low,
      };

  /// 「枠1/2人」（提案画面の取引先ごとの枠: 今の人数／上限）. 帳簿の取引先の
  /// 案件でなければ null。[excluding] はこれから提案する本人（数えない）.
  static String? seatNote(
    PublicDemoAggregate aggregate,
    String projectId, {
    String? excluding,
  }) {
    final clientId = PublicDemoClientBook.parseId(projectId)?.clientId;
    if (clientId == null) return null;
    final taken = aggregate
        .clientHeadcount(clientId, excluding: excluding)
        .length;
    final capacity = aggregate.clientCapacity(clientId);
    // 上限に届いているかは、数字を比べなくても分かるようにする.
    return '枠$taken/$capacity人${taken >= capacity ? '（満員）' : ''}';
  }

  /// 提案の選択肢の1行「対象：佐藤 健さん　利用中：鈴木 葵」（2027-01-02:
  /// 顔のアイコンと枠の数だけでは、誰の提案で誰が枠を使うか分からなかった）.
  static String peopleLine(
    PublicDemoAggregate aggregate,
    String projectId, {
    required String name,
    String? excluding,
  }) => [
    '対象：$nameさん',
    ?_seatUsers(aggregate, projectId, excluding: excluding),
  ].join('　');

  /// 「利用中：佐藤 健、鈴木 葵」. 帳簿の取引先でなければ null、空なら null.
  static String? _seatUsers(
    PublicDemoAggregate aggregate,
    String projectId, {
    String? excluding,
  }) {
    final clientId = PublicDemoClientBook.parseId(projectId)?.clientId;
    if (clientId == null) return null;
    final names = aggregate.clientSeatNames(clientId, excluding: excluding);
    // 名前に「・」を含む人（チャン クアン・フンさん）がいるので「、」で区切る.
    return names.isEmpty ? null : '利用中：${names.join('、')}';
  }

  /// 「アクシスソフト（初取引）・SE／単価62万円・金融・出社」.
  static String clientLine(
    PublicDemoAggregate aggregate,
    PublicDemoProjectCandidate project,
  ) {
    final parsed = PublicDemoClientBook.parseId(project.id);
    final trust = parsed == null
        ? null
        : aggregate.clientBook.trustOf(parsed.clientId);
    // 帰社日（2026-12-17）: 勤務形態（出社／ハイブリッド／リモート）も添える.
    return '${project.clientName}${trust == null ? '' : '（${trust.label}）'}'
        '・${PublicDemoPosition.lineFor(aggregate.quotedRateOf(project.id, project.monthlyRate), position: PublicDemoClientBook.positionFor(project.id, project.monthlyRate), range: project.project.settlementRange)}'
        '${aggregate.rateNewsTagOf(project.id)}'
        '・${PublicDemoField.label(project.project.industry)}'
        '・${PublicDemoWorkStyle.of(project.project.remotePolicy).label}';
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

  /// [engineerId] を [projectId] に無理なく提案できるか（参画上限で満員の取引先・
  /// 枠満員・見送り済み等のブロック理由がなく、かつ帳簿の案件なら成功率が「低」でない）.
  static bool isProjectRecommendedFor(
    PublicDemoAggregate aggregate,
    String engineerId,
    String projectId,
  ) {
    if (aggregate.proposalBlockReason(engineerId, projectId) != null) {
      return false;
    }
    final fit = aggregate.offerFitFor(engineerId, projectId);
    if (fit != null && fit.outlook == PublicDemoOfferOutlook.low) {
      return false;
    }
    return true;
  }

  /// [engineerId] に一番合う今月の案件（相性順）.
  static PublicDemoProjectCandidate? bestProjectFor(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final runtime = aggregate.state.runtimeForOrNull(engineerId);
    if (runtime == null) return null;
    // 序盤の選択肢を絞る（2026-12-16）: 出せる案件（断られた・枠が埋まった
    // ものを除く）から、見込み×単価が一番よいもの.
    final candidates = [
      for (final candidate in aggregate.projectCandidatesForMonth(
        aggregate.state.month,
      ))
        if (aggregate.proposalBlockReason(engineerId, candidate.id) == null)
          candidate,
    ];
    if (candidates.isEmpty) return null;
    int value(PublicDemoProjectCandidate candidate) =>
        (aggregate.offerFitFor(engineerId, candidate.id)?.chance ?? 50) *
        candidate.monthlyRate;
    final ranked = [...candidates]
      ..sort((a, b) => value(b).compareTo(value(a)));
    return ranked.first;
  }

  /// ガイド・推奨提案用: 参画上限満員の取引先や成功率の低い（△）案件を除いて
  /// [engineerId] に提案できる一番よい今月の案件.
  static PublicDemoProjectCandidate? recommendedProjectFor(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final runtime = aggregate.state.runtimeForOrNull(engineerId);
    if (runtime == null) return null;
    final candidates = [
      for (final candidate in aggregate.projectCandidatesForMonth(
        aggregate.state.month,
      ))
        if (isProjectRecommendedFor(aggregate, engineerId, candidate.id))
          candidate,
    ];
    if (candidates.isEmpty) return null;
    int value(PublicDemoProjectCandidate candidate) =>
        (aggregate.offerFitFor(engineerId, candidate.id)?.chance ?? 50) *
        candidate.monthlyRate;
    final ranked = [...candidates]
      ..sort((a, b) => value(b).compareTo(value(a)));
    return ranked.first;
  }

  /// 今月の案件ごとの「出せない理由」（同じ理由は1つにまとめる）. 取引先枠が
  /// 満員の理由を先に並べる（Owner決定 2026-12-21: 満員の理由をその場で明示）.
  static List<String> proposalBlockReasons(
    PublicDemoAggregate aggregate,
    String engineerId, {
    int max = 3,
  }) {
    final seen = <String>{};
    final full = <String>[];
    final others = <String>[];
    for (final candidate in aggregate.projectCandidatesForMonth(
      aggregate.state.month,
    )) {
      final reason = aggregate.proposalBlockReason(engineerId, candidate.id);
      if (reason == null || !seen.add(reason)) continue;
      final clientId = PublicDemoClientBook.parseId(candidate.id)?.clientId;
      final isFull =
          clientId != null &&
          aggregate.clientFullReason(clientId, excluding: engineerId) == reason;
      (isFull ? full : others).add(reason);
    }
    return [...full, ...others].take(max).toList();
  }

  /// 待機中の [engineerId] の提案の見立て（社員詳細の提案ボタン用）. [project]
  /// は今出せる一番よい案件（なければ null）. 出せないとき [blocked] に、取引先枠が
  /// 満員の理由などをその場で書く. 出せても、満員の取引先があるなら [fullNote] に.
  static ({
    PublicDemoProjectCandidate? project,
    String? blocked,
    String? blockedShort,
    String? fullNote,
  })
  idleProposalOutlook(PublicDemoAggregate aggregate, String engineerId) {
    final project =
        recommendedProjectFor(aggregate, engineerId) ??
        bestProjectFor(aggregate, engineerId);
    final reasons = proposalBlockReasons(aggregate, engineerId);
    if (project != null) {
      final full = [
        for (final reason in reasons)
          if (reason.contains('取引先枠は満員')) reason,
      ];
      return (
        project: project,
        blocked: null,
        blockedShort: null,
        fullNote: full.isEmpty ? null : full.first,
      );
    }
    // 詳細の1行には短い言い方（誰で埋まっているか・今の枠）を出す.
    String? shortReason;
    for (final candidate in aggregate.projectCandidatesForMonth(
      aggregate.state.month,
    )) {
      final clientId = PublicDemoClientBook.parseId(candidate.id)?.clientId;
      final reason = aggregate.proposalBlockReason(engineerId, candidate.id);
      if (clientId == null || reason == null) continue;
      if (aggregate.clientFullReason(clientId, excluding: engineerId) ==
          reason) {
        shortReason = aggregate.clientFullReason(
          clientId,
          excluding: engineerId,
          short: true,
        );
        break;
      }
    }
    return (
      project: null,
      blocked: reasons.isEmpty ? '今月提案できる案件がない' : reasons.join('\n'),
      blockedShort: shortReason ?? reasons.firstOrNull ?? '今月提案できる案件がない',
      fullNote: null,
    );
  }

  /// ホームのカードに出す理由. 満員の人数は省き、誰で埋まっているかは
  /// 名前を姓名とも出す（2026-12-31: 姓だけ・「…」にしない）.
  static String _cardReason(String reason) => reason
      .replaceFirst(RegExp(r'（[^（）]*まで）$'), '')
      .replaceFirst(RegExp(r'：今\d+人／上限\d+人（'), '（');

  /// 待機中の社員を今月提案できないときの、ホームのミッションのカード（理由つき。
  /// 2026-12-27）. 提案できる人は [pending] の「提案する」判断が出るので、ここは
  /// 理由を示すだけ. 待機中の人がいなければ null.
  static PublicDemoPendingDecision? blockedIdleDecision(
    PublicDemoAggregate aggregate,
  ) {
    if (aggregate.state.isCloseBlocked || aggregate.state.fiscalYearCompleted) {
      return null;
    }
    final idle = idleEngineers(aggregate);
    final untrained = untrainedIdleEngineers(aggregate);
    final waiting = [...idle, ...untrained];
    if (waiting.isEmpty) return null;
    final engineer = waiting.first;
    final trainingNeeded = !idle.contains(engineer);
    final others = waiting.length - 1;
    final String reason;
    if (trainingNeeded) {
      reason = aggregate.state.trainingSelections.containsKey(engineer.id)
          ? '研修中。案件の基準の技術力にまだ届かない'
          : '技術力が案件の基準に届かない';
    } else if (!aggregate.canProposeEngineer(engineer.id)) {
      reason = '佐藤健が参画すると提案できる';
    } else if (!_hasTurn(aggregate)) {
      reason = '今月の行動は使い切り（本人だけなら提案できる）';
    } else {
      final outlook = idleProposalOutlook(aggregate, engineer.id);
      // カードは2行なので、枠の決まり方の括弧は省き、満員の説明は名前が切れない
      // 長さにする（詳しくはシート）.
      reason = outlook.project == null
          ? _cardReason(outlook.blockedShort!)
          : '見込みの低い案件しかない';
    }
    return PublicDemoPendingDecision(
      id: 'idle-blocked-${engineer.id}',
      kind: PublicDemoDecisionKind.idleBlocked,
      title: '${engineer.name.split(' ').first}さんの提案が難しい',
      detail: '理由：$reason${others > 0 ? '（待機はほか$others人）' : ''}',
      costLabel: 'なし',
      importance: placeIdleImportance,
      engineerId: engineer.id,
      personId: engineer.id,
      buttonLabel: trainingNeeded ? '社員の様子を見る' : '案件と理由を見る',
    );
  }

  /// 社員詳細の「案件を提案する」で開く、提案先の選択（Owner決定 2026-12-21）.
  /// 出せる案件（見込みの高い順）に加え、出せない案件は理由つきで（取引先枠が
  /// 満員ならその場で理由を明示）. 選んだら、ふだんの提案の流れ（盛る→同席）へ.
  static PublicDemoDecisionSpec employeeProposeSpec(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final name = _nameOf(aggregate, engineerId);
    final cost = PublicDemoFrameDisplay.laborCostOf(aggregate, engineerId);
    final noTurn = _noTurn(aggregate);
    final all = aggregate.projectCandidatesForMonth(aggregate.state.month);
    int value(PublicDemoProjectCandidate candidate) =>
        (aggregate.offerFitFor(engineerId, candidate.id)?.chance ?? 50) *
        candidate.monthlyRate;
    final open = [
      for (final candidate in all)
        if (aggregate.proposalBlockReason(engineerId, candidate.id) == null)
          candidate,
    ]..sort((a, b) => value(b).compareTo(value(a)));
    // 出せない案件は、理由ごとに1件だけ（同じ会社の満員は1つにまとめる）.
    final blockedSeen = <String>{};
    final blocked = <(PublicDemoProjectCandidate, String)>[];
    for (final candidate in [
      ...all,
    ]..sort((a, b) => b.monthlyRate.compareTo(a.monthlyRate))) {
      final reason = aggregate.proposalBlockReason(engineerId, candidate.id);
      if (reason == null || !blockedSeen.add(reason)) continue;
      blocked.add((candidate, reason));
    }
    final shownOpen = open.take(open.isEmpty ? 0 : 2).toList();
    final shownBlocked = blocked.take(shownOpen.isEmpty ? 3 : 1).toList();
    PublicDemoDecisionOption option(
      PublicDemoProjectCandidate candidate, {
      String? blockedReason,
    }) {
      final fit = aggregate.offerFitFor(engineerId, candidate.id);
      return PublicDemoDecisionOption(
        id: 'project:${candidate.id}',
        label: candidate.title,
        cost: '提案は無料',
        outcome: blockedReason ?? clientLine(aggregate, candidate),
        slotNote: seatNote(aggregate, candidate.id, excluding: engineerId),
        peopleLine: peopleLine(
          aggregate,
          candidate.id,
          name: name,
          excluding: engineerId,
        ),
        chance: blockedReason != null || fit == null
            ? null
            : chanceOfOffer(fit),
        chanceNote: blockedReason != null || fit == null
            ? null
            : matchMargin(fit),
        chanceReason: fit?.proposalLine,
        ifDeclined: cost > 0 ? '待機のまま（月−${publicDemoManYen(cost)}）' : '待機のまま',
        disabledReason: blockedReason,
        warning: blockedReason != null
            ? null
            : deficitWarningFor(aggregate, engineerId, candidate.id),
      );
    }

    return PublicDemoDecisionSpec(
      tall: true,
      id: 'employee-propose-$engineerId',
      title: '$nameを提案する案件を選ぶ',
      situation:
          '待機中は給与だけ出ていく${cost > 0 ? '（月−${publicDemoManYen(cost)}）' : ''}。'
          '提案は無料、面談に同席すると行動1'
          '${noTurn == null ? '' : '（$noTurn。本人だけなら受けられる）'}',
      hiyoriOpinion: proposalProjectsOpinion([
        for (final c in shownOpen) aggregate.offerFitFor(engineerId, c.id),
      ], whenReachable: '見込みが高い案件を選びましょう。満員の会社は、空くまで待ちます。'),
      salesOpinion: '待機が続くほど給与だけ出ていきます。出せる案件にすぐ出しましょう。',
      salesVoiceName: _voice(aggregate),
      options: [
        for (final c in shownOpen) option(c),
        for (final (c, reason) in shownBlocked)
          option(c, blockedReason: reason),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '今は提案しない',
          cost: 'なし',
          outcome: '社員詳細に戻る。行動もお金もかかりません',
          ifDeclined: '案件を選んで提案する',
        ),
      ],
    );
  }

  static String _rangeSuffixOf(
    PublicDemoAggregate aggregate,
    String projectId,
  ) {
    final range = projectById(aggregate, projectId)?.project.settlementRange;
    return range == null ? '' : PublicDemoSettlement.suffix(range);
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

  /// 参画中の案件名. 取引先の帳簿の案件なら、提案のときと同じ案件名
  /// （保存された名前が「新規開発支援」の仮名でも、途中で名前を変えない）.
  static String assignmentTitle(
    PublicDemoAggregate aggregate,
    PublicDemoAssignment assignment,
  ) {
    final projectId = assignment.projectId;
    if (projectId != null) {
      final title = projectById(aggregate, projectId)?.title;
      if (title != null) return title;
    }
    return assignment.projectName;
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

    // 7月・12月: 賞与の査定（決めないと月を締められない）.
    if (state.bonusDecisionPending) {
      final season = PublicDemoBonus.seasonLabel(month);
      items.add(
        PublicDemoPendingDecision(
          id: 'summer-bonus',
          kind: PublicDemoDecisionKind.summerBonus,
          title: '$seasonの賞与を査定する',
          detail: '決めないと${publicDemoMonthLabel(month)}を締められない',
          costLabel: '賞与',
          importance: 5,
          buttonLabel: '賞与を査定する',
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

    // 合格オファー（Owner決定 2026-12-19）: 客先面談に合格した人は、月を進める
    // 前にどの案件に参画するか（または全部断るか）を決める。参画を決めたあと
    // に、その案件の単価交渉（[rateOfferDecisionFor]）をする.
    for (final engineer in workflow.engineers) {
      final decision = joinOfferDecisionFor(aggregate, engineer.id);
      if (decision != null) items.add(decision);
    }

    // 提案中 → 上位会社面談（行動1）→ 客先面談（行動なし）.
    for (final engineer in proposedEngineers(aggregate)) {
      final atClient =
          engineer.stage == PublicDemoSalesStage.partnerInterviewPassed;
      // 2026-12-17: 同席しないで本人だけで受けることもできる（行動なし）ので、
      // 行動が残っていなくても出す.
      final interview = atClient ? '客先面談' : '上位会社面談';
      final project = proposedProjectTitle(aggregate, engineer.id);
      items.add(
        PublicDemoPendingDecision(
          id: 'attend-${engineer.id}',
          kind: PublicDemoDecisionKind.attendInterview,
          title: atClient ? '次：客先面談の結果を受ける' : '次：$interviewに同席するか決める',
          detail: '${engineer.name}${project == null ? '' : '・$project'}',
          costLabel: atClient ? 'なし' : '同席は行動1',
          importance: 8,
          engineerId: engineer.id,
          personId: engineer.id,
          projectId: aggregate.matchingProposalFor(engineer.id)?.projectId,
          buttonLabel: atClient ? '客先面談の結果を受ける' : '$interviewに同席',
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
                detail:
                    '試用は6月末まで。${assignmentTitle(aggregate, assignment)}で7月以降も続けるか確かめる',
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
                detail:
                    '今の契約は${PublicDemoContractPeriod.range(aggregate.contractStartMonthOf(assignment), 6)}。別の案件に提案する',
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
    // 参画上限で満員の取引先や成功率の低い（△）案件だけのときは推奨しない
    // （営業タブから手動で挑むこと自体は可能）.
    if (hasTurn) {
      for (final engineer in idleEngineers(aggregate)) {
        final project = recommendedProjectFor(aggregate, engineer.id);
        if (project == null) continue;
        final cost = PublicDemoFrameDisplay.laborCostOf(aggregate, engineer.id);
        items.add(
          PublicDemoPendingDecision(
            id: 'place-${engineer.id}',
            kind: PublicDemoDecisionKind.placeIdle,
            title: '待機中の${engineer.name}を案件に提案する',
            detail: cost > 0
                ? '待機中は給与だけ出ていく（月−${publicDemoManYen(cost)}）'
                : '待機中は売上がない',
            costLabel: '面談で行動1',
            // 判断の先頭に固定（Owner決定 2026-12-21）: 待機中の人を案件に
            // 提案するのが、毎月いちばん先にやること（初回だけ強制の問い
            // 〔重要度4・5〕のほかは、どの判断よりも前）.
            importance: placeIdleImportance,
            engineerId: engineer.id,
            personId: engineer.id,
            projectId: project.id,
            buttonLabel: '案件に提案する',
          ),
        );
      }
    }

    // 序盤の選択肢を絞る（2026-12-16）: 研修は、面談で落ちたときか待機が
    // 続いたときに開く。効果は「対象技術の経験不足を1年分埋める」.
    for (final engineer in idleEngineers(aggregate)) {
      if (!canTrain(aggregate, engineer.id)) continue;
      final language = PublicDemoClientBook.languageLabel(
        aggregate.trainingLanguageFor(engineer.id),
      );
      items.add(
        PublicDemoPendingDecision(
          id: 'train-${engineer.id}',
          kind: PublicDemoDecisionKind.trainIdle,
          title: '${engineer.name}を研修に出すか',
          detail: '$languageの経験不足を1年分埋める',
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
          title: '入社前の${applicant.name}を案件に提案する',
          detail: '書類選考のみ（面談なし）。入社と同時に稼働できる',
          costLabel: needsTurn ? '行動1' : 'なし',
          importance: 16,
          applicantId: applicant.id,
          personId: applicant.id,
          // 公開版4〜9月検証: カードの題名（案件に出す）とボタンの文言を揃える.
          buttonLabel: '案件に提案するか決める',
        ),
      );
    }

    // 採用: 面接の済んだ人 → 採否、応募者 → 面接.
    for (final applicant in workflow.applicants) {
      if (applicant.hasJoined) continue;
      switch (applicant.stage) {
        case PublicDemoApplicantStage.interviewed
            when aggregate.hiringInterviewPending(applicant.id):
          // 採用面談ミニゲーム（2026-12-18）: 面接（行動1）は使い済み。
          // 3問が終わるまで、採否ではなく面接の続きを出す.
          items.add(
            PublicDemoPendingDecision(
              id: 'candidate-${applicant.id}',
              kind: PublicDemoDecisionKind.candidateInterview,
              title: '${applicant.name}との面接の続き',
              detail:
                  '質問はあと${PublicDemoHiringRun.questionCount - (aggregate.hiringChoicesOf(applicant.id)?.length ?? 0)}問',
              costLabel: 'なし',
              importance: 20,
              applicantId: applicant.id,
              personId: applicant.id,
              buttonLabel: '面接を続ける',
            ),
          );
        case PublicDemoApplicantStage.interviewed:
          items.add(
            PublicDemoPendingDecision(
              id: 'hire-${applicant.id}',
              kind: PublicDemoDecisionKind.hireDecision,
              title: '${applicant.name}を採用するか',
              detail:
                  aggregate.resumeFor(applicant.id)?.impression ??
                  PublicDemoAnnualIncome.requestedLabel(applicant.requestedMonthlySalary),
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
              title: '${applicant.name}と面接するか',
              detail: () {
                final resume = aggregate.resumeFor(applicant.id);
                return resume == null
                    ? PublicDemoAnnualIncome.requestedLabel(
                        applicant.requestedMonthlySalary,
                      )
                    : '${resume.skillLine}・${resume.salaryLine}';
              }(),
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
      // 初回だけ強制（Owner決定 2026-12-19）: 2人参画したあとの最初の1回.
      final first = !aggregate.firstAskAnswered(PublicDemoFirstAsk.recruitment);
      items.add(
        PublicDemoPendingDecision(
          id: 'recruit',
          kind: PublicDemoDecisionKind.recruit,
          title: first ? '募集を始めますか？' : '求人を出すか',
          detail: first ? '2人とも参画しました。始めるか、まだしないかを選ぶ' : '応募は0〜3名。来ない月もある',
          costLabel: first ? '始めるなら10万円〜' : '10万円',
          importance: first ? 5 : 45,
          buttonLabel: first ? '決める' : '求人を決める',
          forced: first,
        ),
      );
    }

    // 営業の複数採用（Owner決定 2026-12-20）: 職種を選んで募集する.
    // 営業職の求人は、エンジニアの求人とは別の枠（月1回）.
    if (aggregate.firstAskAnswered(PublicDemoFirstAsk.recruitment) &&
        aggregate.salesRecruitShown &&
        !aggregate.salesTeam.recruitedMonths.contains(aggregate.state.month) &&
        !aggregate.state.isCloseBlocked) {
      items.add(salesRecruitDecision);
    }

    // 新規開拓（佐藤健の参画後。タイプを選ぶと、進みが月末にたまる）.
    if (aggregate.canStartProspecting) {
      // 初回だけ強制（Owner決定 2026-12-19）: 最初の参画が決まったあとの1回.
      final first = !aggregate.firstAskAnswered(PublicDemoFirstAsk.clients);
      items.add(
        PublicDemoPendingDecision(
          id: 'prospect',
          kind: PublicDemoDecisionKind.prospect,
          title: first ? '取引先を増やしますか？' : '新しい取引先を開拓するか',
          detail: first
              ? '最初の参画が決まりました。増やすタイプを選ぶか、しないかを選ぶ'
              : '開拓が終わると、その会社の案件に提案できる',
          costLabel: first ? '増やすなら行動1' : '行動1',
          importance: first ? 4 : 40,
          buttonLabel: first ? '決める' : '開拓先を選ぶ',
          forced: first,
        ),
      );
    }

    // 営業担当の応募者（2026-12-17）: 技術者と同じく、面接 → 採用の提示.
    final salesApplicant = aggregate.management.salesApplicant;
    if (salesApplicant != null && PublicDemoSalesRep.canHire(state)) {
      if (salesApplicant.interviewed &&
          aggregate.hiringInterviewPending(salesApplicant.id)) {
        // 採用面談ミニゲーム（2026-12-18）: 面接は使い済み。続きから.
        items.add(
          PublicDemoPendingDecision(
            id: 'sales-candidate',
            kind: PublicDemoDecisionKind.salesRep,
            title: '営業の${salesApplicant.name}との面接の続き',
            detail:
                '質問はあと${PublicDemoHiringRun.questionCount - (aggregate.hiringChoicesOf(salesApplicant.id)?.length ?? 0)}問',
            costLabel: 'なし',
            importance: 50,
            buttonLabel: '面接を続ける',
            personId: salesApplicant.personId,
          ),
        );
      } else if (!salesApplicant.interviewed) {
        if (hasTurn) {
          items.add(
            PublicDemoPendingDecision(
              id: 'sales-candidate',
              kind: PublicDemoDecisionKind.salesRep,
              title: '営業の${salesApplicant.name}と面接するか',
              detail:
                  '${salesApplicant.background}・${PublicDemoAnnualIncome.requestedLabel(salesApplicant.requestedSalary)}',
              costLabel: '行動1',
              importance: 50,
              buttonLabel: '面接するか決める',
              personId: salesApplicant.personId,
            ),
          );
        }
      } else {
        items.add(
          PublicDemoPendingDecision(
            id: 'sales-hire',
            kind: PublicDemoDecisionKind.salesRep,
            title: '営業の${salesApplicant.name}を採用するか',
            detail:
                '${salesApplicant.abilities.summary}・翌月から毎月の行動回数+${PublicDemoSalesRep.capacityGainFor(state, salesApplicant.abilities)}（月給${publicDemoManYen(salesApplicant.requestedSalary)}）',
            costLabel:
                '人件費 月${publicDemoManYen(PublicDemoSalary.laborCostFor(salesApplicant.requestedSalary))}',
            importance: 50,
            buttonLabel: '採否を決める',
            personId: salesApplicant.personId,
          ),
        );
      }
    }

    // 製品版3モード 調整4（Owner決定 2026-12-18）: 2年目から、営業2人目か
    // マネージャーのどちらか1名を雇える（どちらも行動+2）.
    if (PublicDemoSecondStaff.canHire(state)) {
      items.add(
        PublicDemoPendingDecision(
          id: secondStaffDecisionId,
          kind: PublicDemoDecisionKind.salesRep,
          title: '営業2人目かマネージャーを雇うか',
          detail: 'どちらも翌月から毎月の行動回数+${PublicDemoSecondStaff.addedSalesCapacity}',
          costLabel:
              '人件費 月${publicDemoManYen(PublicDemoSecondStaff.monthlyLaborCostFor(PublicDemoSecondStaffKind.sales))}〜',
          importance: 48,
          buttonLabel: '雇うか決める',
        ),
      );
    }

    // 昇給の相談と、創業メンバーとの話（会話の窓）.
    for (final applicant in workflow.joinedApplicants) {
      if (!aggregate.canRequestRaise(applicant)) continue;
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

  /// 「待機中の人を案件に提案する」判断の重要度（小さいほど先頭）.
  static const int placeIdleImportance = 6;

  /// 営業職の求人の判断の id.
  static const String salesRecruitDecisionId = 'recruit-sales';

  /// 営業職の求人の判断. 判断待ちに並ぶほか、営業タブの常設の入口（見送った
  /// あとも、枠が空いている間はいつでも募集を再開できる）からも開く.
  static const PublicDemoPendingDecision salesRecruitDecision =
      PublicDemoPendingDecision(
        id: salesRecruitDecisionId,
        kind: PublicDemoDecisionKind.recruit,
        title: '営業職の求人を出すか',
        detail: '月給18〜40万円・能力に幅がある。来ない月もある',
        costLabel: '10万円〜',
        importance: 46,
        buttonLabel: '求人を決める',
      );

  static bool canRecruit(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    return state.month >= 5 &&
        aggregate.recruitmentUnlocked &&
        state.isRecruitmentMediaWindowMonth(state.month) &&
        state.canUseRecruitmentMediaInMonth(state.month) &&
        !state.isCloseBlocked;
  }

  static bool canTrain(PublicDemoAggregate aggregate, String engineerId) {
    final state = aggregate.state;
    return aggregate.trainingUnlockedFor(engineerId) &&
        !PublicDemoFrameDisplay.isWorking(aggregate, engineerId) &&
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
    PublicDemoDecisionKind.rateOffer => rateOfferSpec(aggregate, decision),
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
    PublicDemoDecisionKind.prospect =>
      decision.forced
          ? _prospectFirstSpec(aggregate, decision)
          : _prospectSpec(aggregate, decision),
    PublicDemoDecisionKind.salesRep =>
      decision.id == secondStaffDecisionId
          ? _secondStaffSpec(aggregate, decision)
          : _salesRepSpec(aggregate, decision),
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
    final projectId = decision.projectId ?? '';
    final project = projectById(aggregate, projectId);
    // 合格オファーを保持している人も、別の案件に提案できる（2026-12-19）.
    final idle = [
      ...idleEngineers(aggregate),
      ...aggregate.offerHoldingEngineers,
    ];
    // 序盤の選択肢を絞る（2026-12-16）: 出せる人を先に、見込みの高い順.
    int rank(PublicDemoEngineerSales engineer) {
      final blocked =
          aggregate.proposalBlockReason(engineer.id, projectId) != null;
      final chance = aggregate.offerFitFor(engineer.id, projectId)?.chance ?? 0;
      return (blocked ? 0 : 1000) + chance;
    }

    final ranked = [...idle]..sort((a, b) => rank(b).compareTo(rank(a)));
    final shown = ranked.take(2).toList();
    final noTurn = _noTurn(aggregate);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: project?.title ?? decision.title,
      situation: project == null
          ? '今月の案件ではありません'
          : [
              clientLine(aggregate, project),
              ?seatNote(aggregate, projectId),
              // 枠を誰が使っているか（2027-01-02 昼テストプレイ）.
              ?_seatUsers(aggregate, projectId),
            ].join('・'),
      hiyoriOpinion: _proposalPeopleOpinion(aggregate, [
        for (final engineer in shown)
          if (project != null &&
              aggregate.proposalBlockReason(engineer.id, projectId) == null)
            (engineer.name, aggregate.offerFitFor(engineer.id, projectId)),
      ]),
      salesOpinion: '落ちても、今月もう1件に出し直せます。',
      salesVoiceName: _voice(aggregate),
      options: [
        for (final engineer in shown)
          () {
            final cost = PublicDemoFrameDisplay.laborCostOf(
              aggregate,
              engineer.id,
            );
            final fit = aggregate.offerFitFor(engineer.id, projectId);
            // プレイ検証の指摘7: 提案そのものは行動を使わない（使うのは次の
            // 面談同席）。表示を実際の消費に合わせる.
            // 2026-12-17: 提案のあとは、盛るか・同席するかを決めて、面談の
            // 合否まで続けて進む（同席しなければ行動は使わない）.
            return PublicDemoDecisionOption(
              id: 'propose:${engineer.id}',
              label: '${engineer.name}をこの案件に提案する',
              cost: '提案は無料',
              outcome: noTurn == null
                  ? '続けて、盛るかと面談の同席（行動1）を決める'
                  : '続けて盛るかを決める。今月は同席できず本人だけで受ける',
              chance: fit == null ? null : chanceOfOffer(fit),
              chanceNote: fit == null ? null : matchMargin(fit),
              chanceReason: fit?.proposalLine,
              ifDeclined: cost > 0
                  ? '待機のまま（月−${publicDemoManYen(cost)}）'
                  : '待機のまま',
              disabledReason: project == null
                  ? '今月の案件ではありません'
                  : aggregate.proposalBlockReason(engineer.id, projectId),
              personId: engineer.id,
              warning:
                  project == null ||
                      aggregate.proposalBlockReason(engineer.id, projectId) !=
                          null
                  ? null
                  : deficitWarningFor(aggregate, engineer.id, projectId),
            );
          }(),
        PublicDemoDecisionOption(
          id: _skip,
          label: shown.isEmpty ? '提案できる人がいない' : 'この案件は今月見送る',
          cost: 'なし',
          outcome: '今月は提案しない。行動もお金もかかりません',
          ifDeclined: '誰かを提案する',
        ),
      ],
    );
  }

  /// 経験が案件の条件（技術と年数）に届いているか.
  static bool meetsRequirement(PublicDemoOfferFit fit) =>
      fit.holdsLanguage && fit.shortMonths == 0;

  /// 届いていない理由の短い言い方（「PHPは未経験」「Javaの経験が足りない」）.
  static String _shortfall(PublicDemoOfferFit fit) {
    final language = PublicDemoClientBook.languageLabel(fit.language);
    return fit.holdsLanguage ? '$languageの経験が足りない' : '$languageは未経験';
  }

  /// 1件に誰を出すかの助言. [people] は出せる人とその見込み（2026-12-23:
  /// 未経験の人しかいないのに「条件に届く人を出しましょう」と出ていた）.
  static String _proposalPeopleOpinion(
    PublicDemoAggregate aggregate,
    List<(String, PublicDemoOfferFit?)> people,
  ) {
    final known = [
      for (final (name, fit) in people)
        if (fit != null) (name, fit),
    ];
    if (known.isEmpty) return '経験と案件の条件を見て選びましょう。';
    for (final (name, fit) in known) {
      if (meetsRequirement(fit)) return '経験が条件に届くのは$nameさんです。';
    }
    final (name, best) = known.reduce(
      (a, b) => b.$2.chance > a.$2.chance ? b : a,
    );
    return '条件に届く人はいません（$nameさんは${_shortfall(best)}）。'
        'それでも出せます。見込みは「${chanceOfOffer(best).label}」です。';
  }

  /// 1人をどの案件に出すかの助言. 条件に届く案件があれば [whenReachable]、
  /// なければ、届かないことと出したときの見込み（一番高いもの）を正直に言う.
  static String proposalProjectsOpinion(
    List<PublicDemoOfferFit?> fits, {
    required String whenReachable,
  }) {
    final known = [for (final fit in fits) ?fit];
    if (known.isEmpty || known.any(meetsRequirement)) return whenReachable;
    final best = known.reduce((a, b) => b.chance > a.chance ? b : a);
    return '経験が条件に届く案件はありません。それでも出せます。'
        '見込みは高くて「${chanceOfOffer(best).label}」です。';
  }

  static const String _overallLegend =
      '％＝上位会社と客先の2回とも通る見込み（下は1回目・2回目の内訳）。'
      '${PublicDemoChance.percentLegend}';

  /// 面談の点数の境目（[chanceOfScore] と同じ）.
  static const String interviewScoreLegend =
      '面談の点数：高=70点以上・中=60〜69点・低=59点以下（60点で合格）';

  static PublicDemoDecisionSpec _attendSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final project = proposedProjectTitle(aggregate, id);
    final atClient =
        aggregate.workflow.engineers
            .where((e) => e.id == id)
            .firstOrNull
            ?.stage ==
        PublicDemoSalesStage.partnerInterviewPassed;
    final fit = aggregate.proposedOfferFitFor(id);
    final PublicDemoChance chance;
    final PublicDemoChance aloneChance;
    // 成功率は数値も先に出し、結果のあとで初めて%が出ることがないようにする
    // （テストプレイ 2026-12-24 夜）.
    int? percent;
    int? alonePercent;
    // 2段階の内訳（1回目＝上位会社、2回目＝客先）. 通しの％だけを出すと、
    // 次の客先面談の％と比べて「下がった／上がった」と読めてしまう.
    String? stages;
    String? aloneStages;
    final String reason;
    if (fit != null) {
      // 同席・本人だけの成功率は、判定と同じ面談の計算から出す（2026-12-24:
      // 表示と判定が食い違わないように）. 客先面談は判定そのものの合格率.
      (int, String?) percentOf(bool attended) {
        final plan = aggregate.interviewPlanFor(
          id,
          partner: !atClient,
          attended: attended && !atClient,
        );
        if (plan == null) {
          return (chancePercentWithPadding(fit, fit.chance), null);
        }
        final step = plan
            .play(plan.attended ? plan.bestMoves : plan.autoMoves)
            .effectiveRate;
        if (atClient) return (step, null);
        // 2回目は、客先の判定そのものの合格率（実務未経験の上限などが
        // かかった値）を使う. 上限のない素の値を掛けると、次の画面の
        // 「客先の合格率」より通しの％が高く出ていた. 盛って出している分の
        // 突っ込み（1回目で起きる）は、1回目に含める.
        final client = _clientPassRate(aggregate, id) ?? fit.clientStepRate;
        final first = chancePercentWithPadding(fit, step);
        return (
          chancePercentWithPadding(
            fit,
            (step * client / 100).round().clamp(5, 95),
          ),
          '上位$first%\n客先$client%',
        );
      }

      (percent, stages) = percentOf(true);
      (alonePercent, aloneStages) = percentOf(false);
      // 1回の面談の合格率（%）は判定どおりに出し、札は未経験なら「中」まで.
      chance = ratingFor(fit, percent);
      aloneChance = ratingFor(fit, alonePercent);
      reason = [
        fit.conditionLine,
        ?fit.riskLine,
        if (!fit.hasLanguageExperience) '未経験の評価は「中」まで',
        if (fit.padded && !atClient) '盛った分を突っ込まれることも',
      ].join('・');
    } else {
      final scores = interviewScores(aggregate, id);
      final low = atClient
          ? scores.client
          : (scores.partner < scores.client ? scores.partner : scores.client);
      chance = chanceOfScore(low);
      aloneChance = chance;
      reason = '面談の受け答えと経験で決まる';
    }
    if (atClient) {
      return PublicDemoDecisionSpec(
        id: decision.id,
        title: '$nameの客先面談',
        chanceLegend: fit == null
            ? interviewScoreLegend
            : '％＝2回目の客先面談に通る見込み（1回目の出来を反映済み）。'
                  '${PublicDemoChance.percentLegend}',
        situation: '1回目の上位会社面談は合格。次は2回目の客先面談（合格で受注）',
        hiyoriOpinion: '客先面談は本人だけで受けます。',
        salesOpinion: '今月決めれば早く稼げます。',
        salesVoiceName: _voice(aggregate),
        options: [
          PublicDemoDecisionOption(
            id: 'attend',
            label: '客先面談に進む',
            cost: 'なし',
            outcome: '客先面談をその場で行う。合格なら受注',
            chance: chance,
            chanceNote: percent == null ? null : '$percent%',
            chanceReason: reason,
            ifDeclined: '提案中のまま',
            warning: _proposedDeficit(aggregate, id),
          ),
        ],
      );
    }
    final noTurn = _noTurn(aggregate);
    // 面談ミニゲーム（2026-12-17）: 本人だけで受ける方が向いている人だと
    // 分かっていれば（社交性・提案力・交渉力のうち2つ以上が高と判明）、
    // ひよりが本人に任せるよう勧める.
    final knowledge = aggregate.traitKnowledgeOf(id);
    final traits = aggregate.traitsOf(id);
    // 面談形式（2026-12-17）: オンラインは補足が伝わりにくく、対面は表情ごと
    // 伝わりやすい.
    final attendPlan = aggregate.interviewPlanFor(
      id,
      partner: true,
      attended: true,
    );
    final format = attendPlan?.format;
    // 同席判断（2026-12-21）: 相手担当のタイプと案件の厳しさで、同席した方が
    // いい面談と、本人だけの方が伸びる面談が分かれる.
    final advice = attendPlan?.advice;
    // カードの文言は、ひよりの助言と同じ向き（[advice.fit]）にそろえる
    // （2026-12-23: 「同席して」の助言に赤字で反対の材料が出ていた）. 成功率は
    // 判定と同じ計算の値をそのまま出す（丸めて合わせない）.
    const eitherLine = 'どちらでも同じ（合格率はほぼ変わらない）';
    final knownAlone =
        fit != null &&
        [
                  PublicDemoTrait.sociability,
                  PublicDemoTrait.proposal,
                  PublicDemoTrait.negotiation,
                ]
                .where(
                  (t) =>
                      knowledge.clarityOf(t) != null &&
                      traits.bandOf(t) == PublicDemoTraitBand.high,
                )
                .length >=
            2;
    // 同席の方が成功率が低いときは、下げている材料を画面に出す（カードの
    // 「どちらでも同じ」でも、数字の差の理由は分かるようにする）.
    final lowers =
        advice != null &&
        percent != null &&
        alonePercent != null &&
        percent < alonePercent;
    final lowerFactors = [
      if (lowers)
        for (final factor in advice.attendFactors)
          if (!factor.good) factor.text,
    ];
    // 「本人だけ向き」は、一番の理由を赤の−の行に出しているので、重ねずに
    // 「成功率が下がる」ことと残りの理由だけを足す.
    final aloneFit = advice?.fit == PublicDemoAttendFit.alone;
    final otherLowers = aloneFit && lowerFactors.isNotEmpty
        ? lowerFactors.skip(1).toList()
        : lowerFactors;
    final String? lowerNote = !lowers
        ? null
        : aloneFit
        ? '同席すると成功率が下がる'
              '${otherLowers.isEmpty ? '' : '：${otherLowers.first}'}'
        : '同席で下がる理由：${otherLowers.take(2).join('／')}';
    return PublicDemoDecisionSpec(
      id: decision.id,
      chanceLegend: fit == null ? interviewScoreLegend : _overallLegend,
      title: '$nameの上位会社面談に同席するか',
      situation:
          '提案中${project == null ? '' : '：$project'}'
          '${format == null ? '' : '（${format.label}）'}。'
          '上位会社面談→客先面談に合格で受注',
      hiyoriOpinion: fit?.padded == true
          ? advice == null || advice.fit == PublicDemoAttendFit.attend
                ? '盛って出しています。突っ込まれないよう、同席して支えましょう。'
                : '盛って出しています。${advice.headline}'
          // 勧めは判定と同じ合格率の差から決まる。結果に出す理由と同じ1行.
          : advice != null
          ? advice.hiyoriLine
          : knownAlone
          ? '$nameさんは一人の方が話せるタイプです。任せてみましょう。'
          : switch (chance) {
              PublicDemoChance.high => '経験は条件に届いています。同席しましょう。',
              PublicDemoChance.medium => '五分五分です。同席すれば少し上がります。',
              PublicDemoChance.low => '経験が条件に足りません。取り下げも考えましょう。',
            },
      salesOpinion:
          advice?.fit == PublicDemoAttendFit.alone &&
              advice?.type == PublicDemoInterviewerType.handsOn
          ? '補足は嫌がる相手です。本人に任せるかを、今月決めましょう。'
          : '同席の手間を惜しまず、今月決めましょう。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'attend',
          label: '同席して面談に臨む',
          cost: '行動1',
          outcome: '3問の面談で、補足するか本人に任せるかを選ぶ',
          merit: switch (advice?.fit) {
            PublicDemoAttendFit.attend => advice!.reason,
            PublicDemoAttendFit.either => eitherLine,
            PublicDemoAttendFit.alone => null,
            null => '補足できて手応えを上げられる',
          },
          demerit: switch (advice?.fit) {
            PublicDemoAttendFit.alone => '${advice!.reason}。行動を1回使う',
            PublicDemoAttendFit.attend => '行動を1回使う',
            PublicDemoAttendFit.either => '行動を1回使う',
            null => '行動を1回使う。補足しすぎると本人が答えられないと見られる',
          },
          lowerNote: lowerNote,
          chance: chance,
          chanceNote: percent == null ? null : '$percent%',
          chanceStages: stages,
          chanceReason: reason,
          ifDeclined: '同席なしで受けるか、取り下げる',
          disabledReason: noTurn,
          warning: _proposedDeficit(aggregate, id),
        ),
        PublicDemoDecisionOption(
          id: 'alone',
          label: '同席せず本人だけで受ける',
          cost: 'なし',
          outcome: '本人が3問に答える。ボタンで1問ずつ進めて合否を見る',
          merit: switch (advice?.fit) {
            PublicDemoAttendFit.alone => advice!.reason,
            PublicDemoAttendFit.either => eitherLine,
            _ => null,
          },
          demerit: advice?.fit == PublicDemoAttendFit.attend
              ? '同席した方が通りやすい'
              : null,
          chance: aloneChance,
          chanceNote: alonePercent == null ? null : '$alonePercent%',
          chanceStages: aloneStages,
          chanceReason: reason,
          ifDeclined: '行動を使わない',
          warning: _proposedDeficit(aggregate, id),
        ),
        const PublicDemoDecisionOption(
          id: 'withdraw',
          label: '提案を取り下げる',
          cost: 'なし',
          outcome: 'この案件には提案しない。今月ほかの案件に提案し直せる',
          ifDeclined: '面談に進む',
          pass: true,
        ),
      ],
    );
  }

  /// [engineerId] が [projectId] に参画すると赤字になるなら、その警告.
  static String? deficitWarningFor(
    PublicDemoAggregate aggregate,
    String engineerId,
    String projectId,
  ) {
    final price = PublicDemoAssignmentPricing.bookContractPrice(
      state: aggregate.state,
      engineerId: engineerId,
      projectId: projectId,
    );
    final labor = PublicDemoFrameDisplay.laborCostOf(aggregate, engineerId);
    if (price == null || labor <= 0) return null;
    return publicDemoDeficitWarning(monthlyRate: price.$2, laborCost: labor);
  }

  /// 提案中の案件の赤字警告.
  static String? _proposedDeficit(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final projectId = aggregate.workflow
        .matchingProposalFor(engineerId)
        ?.projectId;
    return projectId == null
        ? null
        : deficitWarningFor(aggregate, engineerId, projectId);
  }

  /// 合格率（%）を高・中・低の札にする. 案件の言語が実務未経験なら「高」に
  /// しない.
  static PublicDemoChance ratingFor(PublicDemoOfferFit fit, int percent) {
    final rating = PublicDemoChance.ofPercent(percent);
    return !fit.hasLanguageExperience && rating == PublicDemoChance.high
        ? PublicDemoChance.medium
        : rating;
  }

  /// 盛って出しているときは、上位会社面談で突っ込まれる分だけ下げた見込み（%）.
  static int chancePercentWithPadding(PublicDemoOfferFit fit, int percent) =>
      fit.padded
      ? percent * (100 - PublicDemoSkillSheetPadding.probeChance) ~/ 100
      : percent;

  /// 提案のあと「スキルシートをどう出すか」（2026-12-17）.
  static PublicDemoDecisionSpec skillSheetSpec(
    PublicDemoAggregate aggregate, {
    required String engineerId,
    required String projectId,
  }) {
    final name = _nameOf(aggregate, engineerId);
    final project = projectById(aggregate, projectId);
    final honest = aggregate.offerFitFor(engineerId, projectId, padded: false);
    final padded = aggregate.offerFitFor(engineerId, projectId, padded: true);
    final rate = project == null
        ? null
        : aggregate.quotedRateOf(projectId, project.monthlyRate);
    return PublicDemoDecisionSpec(
      id: 'skill-sheet-$engineerId',
      title: '$nameのスキルシートをどう出すか',
      situation: project == null
          ? '経歴どおりに出すか、経験を1年盛るか'
          : '${project.title}・${honest?.conditionLine ?? ''}'
                '${aggregate.rateNewsTagOf(projectId)}',
      hiyoriOpinion: 'そのまま出しましょう。盛ると、あとで困ります。',
      salesOpinion: '1年盛れば単価が上がって、面談も通りやすいですよ。',
      salesVoiceName: _voice(aggregate),
      // 「盛る」の初出（8月ごろ）: 何を盛るのか、評判・信頼度への響きを先に伝える.
      facts: [
        '盛る＝スキルシートの経験を1年長く書く',
        '得：単価+5万円/月・面談が通りやすい',
        '損：突っ込まれて見送り、参画後にばれると契約終了・評判−${PublicDemoSkillSheetPadding.exposureReputation}・その客先の信頼度が初取引に戻る',
      ],
      options: [
        PublicDemoDecisionOption(
          id: 'honest',
          label: 'そのまま出す',
          cost: 'なし',
          outcome: rate == null
              ? '経歴どおり。あとで困ることはない'
              : '単価帯${PublicDemoProjectBands.rateBandFor(rate)}のまま。あとで困らない',
          chance: honest == null ? null : chanceOfOffer(honest),
          chanceNote: honest == null ? null : matchMargin(honest),
          chanceReason: honest == null
              ? null
              : [honest.conditionLine, ?honest.riskLine].join('・'),
          ifDeclined: '盛った経歴で出す',
          pass: true,
        ),
        PublicDemoDecisionOption(
          id: 'pad',
          label: '少し盛る（経験+1年）',
          cost: 'リスクあり',
          outcome: rate == null
              ? '単価帯が1段上がる。面談も通りやすい'
              : '単価帯が${PublicDemoProjectBands.rateBandFor(rate + PublicDemoSkillSheetPadding.rateBump)}に上がる',
          chance: padded == null
              ? null
              : ratingFor(
                  padded,
                  chancePercentWithPadding(padded, padded.chance),
                ),
          chanceNote: padded == null ? null : matchMargin(padded),
          chanceReason: padded == null
              ? null
              : '${padded.conditionLine}・突っ込まれることも',
          ifDeclined: 'リスクを負わない',
          disabledReason: padded == null ? '取引先の案件ではありません' : null,
        ),
      ],
    );
  }

  /// 「少し盛る」を選んだときの、ひよりの「本当にやりますか」.
  static PublicDemoDecisionSpec paddingConfirmSpec(
    PublicDemoAggregate aggregate, {
    required String engineerId,
  }) {
    final name = _nameOf(aggregate, engineerId);
    return PublicDemoDecisionSpec(
      id: 'padding-confirm-$engineerId',
      title: '本当にやりますか？',
      situation: '盛ると単価は5万円上がりますが、ばれたら取り返せません',
      hiyoriOpinion:
          '本当にやりますか？ 面談で突っ込まれたら落ちますし、'
          '参画しても$nameさんの満足度が下がり、ばれたら途中で契約が終わります。',
      salesOpinion: '単価が5万円上がるのは大きいです。',
      salesVoiceName: _voice(aggregate),
      facts: const ['面談で突っ込まれる', '参画中は満足度が毎月下がる', 'ばれると契約終了・評判ダウン'],
      options: [
        const PublicDemoDecisionOption(
          id: 'honest',
          label: 'やめて、そのまま出す',
          cost: 'なし',
          outcome: '経歴どおりに出す',
          ifDeclined: '盛ったまま出す',
          pass: true,
        ),
        PublicDemoDecisionOption(
          id: 'pad',
          label: '盛って出す',
          cost: 'リスクあり',
          outcome:
              '単価+5万円/月。毎月${PublicDemoSkillSheetPadding.exposureChance}%ほどでばれる',
          ifDeclined: 'リスクを負わない',
        ),
      ],
    );
  }

  /// [engineerId] の面談同席の判断（提案中でなければ null）.
  static PublicDemoPendingDecision? attendDecisionFor(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) =>
      pending(aggregate).where((d) => d.id == 'attend-$engineerId').firstOrNull;

  static PublicDemoDecisionSpec _startSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final name = _nameOf(aggregate, decision.engineerId!);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameを稼働させる',
      situation: '受注済み。${PublicDemoContract.workStartReason(aggregate.state.month)}',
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

  /// 入社前の提案の選択肢の id（`project:<案件id>`）.
  static const String preEntryOptionPrefix = 'project:';

  /// 入社前の提案で、一度に見せる案件の数.
  static const int preEntryChoices = 3;

  /// 入社前の提案の案件（見込みの高い順、同じなら単価の高い順）。選考まで
  /// 進んでいて案件が決まっている人は、その案件だけ.
  static List<(PublicDemoProjectCandidate, PublicDemoPreEntryOffer)>
  preEntryCandidates(PublicDemoAggregate aggregate, String applicantId) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return const [];
    final decided = switch (applicant.stage) {
      PublicDemoApplicantStage.preEntryIntroduced ||
      PublicDemoApplicantStage.preEntryPartnerPassed ||
      PublicDemoApplicantStage.preEntryClientPassed =>
        applicant.preEntryProjectId,
      _ => null,
    };
    if (decided != null) {
      final project = projectById(aggregate, decided);
      final offer = aggregate.preEntryOfferFor(applicantId, decided);
      return project == null || offer == null ? const [] : [(project, offer)];
    }
    final open = [
      for (final project in aggregate.preEntryProjectsFor(applicantId))
        if (aggregate.preEntryOfferFor(applicantId, project.id)
            case final offer?)
          (project, offer),
    ];
    int rank(PublicDemoPreEntryOffer offer) =>
        (offer.passes ? 1 : 0) * 100000000 + offer.margin;
    open.sort((a, b) => rank(b.$2).compareTo(rank(a.$2)));
    return open.take(preEntryChoices).toList();
  }

  /// 「見込み粗利+9万円/月（単価50万円−人件費41万円）」.
  static String preEntryMoneyLine(PublicDemoPreEntryOffer offer) =>
      '単価${publicDemoExactManYen(offer.monthlyRate)}・'
      '粗利${publicDemoExactManYen(offer.margin, signed: true)}/月';

  static PublicDemoChance preEntryChance(PublicDemoPreEntryOffer offer) =>
      !offer.passes
      ? PublicDemoChance.low
      : offer.score >= 70 && !offer.unexperienced
      ? PublicDemoChance.high
      : PublicDemoChance.medium;

  static PublicDemoDecisionSpec _preEntrySpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == decision.applicantId)
        .firstOrNull;
    final free =
        applicant?.stage == PublicDemoApplicantStage.preEntryPartnerPassed ||
        applicant?.stage == PublicDemoApplicantStage.preEntryClientPassed;
    final candidates = preEntryCandidates(
      aggregate,
      decision.applicantId ?? '',
    );
    final labor = candidates.firstOrNull?.$2.laborCost;
    final joinMonth = publicDemoMonthLabel(aggregate.state.month + 1);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '入社前の${applicant?.name ?? ''}を案件に提案するか',
      chanceLegend:
          '書類選考の点数：高=70点以上・中=${PublicDemoWorkflowState.preEntryPassScore}〜69点'
          '・低=${PublicDemoWorkflowState.preEntryPassScore - 1}点以下'
          '（未経験の技術は中まで。単価の高い案件は不合格）',
      situation: candidates.isEmpty
          ? (aggregate.preEntryUnavailableReason(decision.applicantId ?? '') ??
                '今月は入社前に出せる案件がない')
          : '面談はなく書類選考のみ。受かれば$joinMonthの入社月から稼働。'
                '${labor == null ? '' : '人件費は月${publicDemoExactManYen(labor)}'}',
      hiyoriOpinion: '入社前の書類選考は少し厳しめです。粗利も確かめましょう。',
      salesOpinion: '待機なしで入れば一番得です。',
      salesVoiceName: _voice(aggregate),
      tall: true,
      options: [
        for (final (project, offer) in candidates)
          PublicDemoDecisionOption(
            id: '$preEntryOptionPrefix${project.id}',
            label: project.title,
            slotNote: seatNote(
              aggregate,
              project.id,
              excluding: applicant?.id,
            ),
            peopleLine: peopleLine(
              aggregate,
              project.id,
              name: applicant?.name ?? '',
              excluding: applicant?.id,
            ),
            cost: free ? '行動は使わない' : '行動を1回使います',
            outcome: preEntryMoneyLine(offer),
            chance: preEntryChance(offer),
            chanceNote: '${offer.score}点',
            chanceReason: [
              project.clientName,
              offer.languageMonths > 0
                  ? '${PublicDemoClientBook.languageLabel(offer.language)} '
                        '${PublicDemoClientBook.yearsLabel(offer.languageMonths)}'
                        '（求める経験${offer.requiredYears}年）'
                  : '${PublicDemoClientBook.languageLabel(offer.language)}は未経験'
                        '（点数−${PublicDemoApplicant.preEntryUnexperiencedPenalty}'
                        '${offer.blockedByBand ? '・単価の高い案件は未経験では通らない' : ''}）',
              '合格${PublicDemoWorkflowState.preEntryPassScore}点',
            ].join('・'),
            warning: publicDemoDeficitWarning(
              monthlyRate: offer.monthlyRate,
              laborCost: offer.laborCost,
            ),
            ifDeclined: '入社してから営業する',
            disabledReason: free ? null : _noTurn(aggregate),
          ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '入社前の提案は見送る',
          cost: 'なし',
          outcome: '今月は提案しない。行動もお金もかかりません',
          ifDeclined: '案件を選んで提案する',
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
      situation: assignment == null
          ? ''
          : '${assignmentTitle(aggregate, assignment)}${assignment.contractEndMonth == null ? '' : '（${aggregate.contractPeriodRangeOf(assignment)}）'}',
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
          ifDeclined: '確かめないまま6月を終えると、参画は6月末で終わる',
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
      chanceLegend: interviewScoreLegend,
      situation: assignment == null
          ? '今の契約は6月末まで'
          : '今の契約は${PublicDemoContractPeriod.range(aggregate.contractStartMonthOf(assignment), 6)}',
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

  /// 履歴書の3行（技術と経験年数・希望給与・人柄の1行）.
  static String resumeLines(PublicDemoApplicantResume resume) =>
      '${resume.careerLine}・${resume.skillLine}・${resume.salaryLine}\n'
      '勤務形態の希望：${resume.workPreference.label}\n'
      '「${resume.selfPr}」';

  /// 面談しない応募者がいつまで待ってくれるか.
  static String waitLine(PublicDemoAggregate aggregate, String applicantId) {
    final applied = aggregate.clientBook.appliedMonthOf(applicantId);
    if (applied == null || applied >= aggregate.state.month) {
      return '来月までは待ってくれる。その後は他社へ';
    }
    return '今月のうちに会わないと他社に決まる';
  }

  /// 面接のあと返事を保留した応募者がいつまで待ってくれるか
  /// （Owner決定 2026-12-21: 保留は1〜2か月で他社に決まる）.
  static String holdLine(PublicDemoAggregate aggregate, String applicantId) {
    final applied = aggregate.clientBook.appliedMonthOf(applicantId);
    if (applied == null) return '返事を待ってくれるのは1〜2か月。その後は他社へ';
    final last = applied + PublicDemoClientBook.heldApplicantMonths;
    return '返事を待ってくれるのは${publicDemoMonthLabel(last)}末まで。その後は他社へ';
  }

  static PublicDemoDecisionOption? _moveOfficeOption(
    PublicDemoAggregate aggregate,
  ) {
    if (!aggregate.officeIsFull) return null;
    final next = aggregate.officeStage.next;
    if (next == null) return null;
    return PublicDemoDecisionOption(
      id: 'move-office',
      label: '移転先を選ぶ',
      cost: '行動1・${publicDemoManYen(aggregate.officeMoveCostTo(next))}',
      payment: aggregate.officeMoveCostTo(next) > 0
          ? PublicDemoPaymentTiming.monthEnd
          : null,
      outcome:
          '${next.label}なら最大${next.capacity}人（家賃 月${publicDemoManYen(next.monthlyRent)}）',
      ifDeclined: '今のオフィスのまま',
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
    final resume = aggregate.resumeFor(decision.applicantId ?? '');
    final pending = aggregate.hiringInterviewPending(
      decision.applicantId ?? '',
    );
    final officeWarning = aggregate.officeIsFull && !pending
        ? PublicDemoOfficeDecisions.fullWarning(aggregate)
        : null;
    final moveOption = pending ? null : _moveOfficeOption(aggregate);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: pending ? '$nameとの面接の続き' : '$nameと面接するか',
      situation: [
        if (officeWarning != null) '⚠ $officeWarning',
        if (resume != null) resumeLines(resume),
      ].join('\n'),
      hiyoriOpinion: officeWarning != null
          ? 'このまま採用しても席が足りません。先にオフィスを移転しましょう。'
          : '会ってみると、人柄と給与の相談の余地が分かります。',
      salesOpinion: '早く採れば早く稼げます。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'interview',
          label: pending ? '面接を続ける' : '面接する',
          cost: pending ? '行動は使用済み' : '行動1',
          outcome: pending ? '残りの質問で、人柄と給与の本音を聞く' : '聞き方しだいで、人柄と給与の本音が分かる',
          ifDeclined: pending
              ? '採否は決められない'
              : waitLine(aggregate, decision.applicantId ?? ''),
          disabledReason: pending
              ? null
              : (officeWarning ?? _noTurn(aggregate)),
        ),
        if (moveOption != null) moveOption,
        PublicDemoDecisionOption(
          id: 'decline',
          label: 'この人は見送る',
          cost: 'なし',
          outcome: pending ? '面接はここで終了。人件費は増えない' : '人件費は増えない',
          ifDeclined: '面接する',
        ),
      ],
    );
  }

  static PublicDemoSalaryOffer? offerFor(
    PublicDemoAggregate aggregate,
    String applicantId, {
    int discount = 0,
  }) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return null;
    return PublicDemoSalaryOfferEvaluator.evaluate(
      applicant: applicant,
      offeredMonthlySalary: applicant.requestedMonthlySalary - discount,
    );
  }

  /// 「人件費＝月給36万円＋社会保険など15%＝月41万円」（360幅で1行に収まる長さ）.
  static String laborCostLine(int salary) {
    final extra = PublicDemoSalary.employerCostPercent - 100; // 会社負担の割合（%）.
    return '人件費＝月給${publicDemoManYen(salary)}+社会保険など$extra%'
        '＝月${publicDemoManYen(PublicDemoSalary.laborCostFor(salary))}';
  }

  /// 入社前提案で狙える単価（Owner決定 2026-12-27）: その人を今月実際に
  /// 出せる案件の単価の幅（採用画面の目安と同じ値）. 出せない理由があれば
  /// 理由を書く.
  static String? _preEntryRateLine(
    PublicDemoAggregate aggregate,
    String? applicantId,
  ) {
    if (applicantId == null) return null;
    final range = aggregate.preEntryRateRangeFor(applicantId);
    if (range == null) {
      final reason = aggregate.preEntryUnavailableReason(applicantId);
      return reason == null ? null : '単価の目安は出せません（$reason）';
    }
    final (low, high) = range;
    final rate = low == high
        ? publicDemoManYen(low)
        : '${(low / 10000).round()}〜${publicDemoManYen(high)}';
    return '入社前提案で狙える単価の目安 $rate/月';
  }

  static PublicDemoDecisionSpec _hireSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final applicant = aggregate.workflow.applicants
        .where((a) => a.id == decision.applicantId)
        .firstOrNull;
    final resume = aggregate.resumeFor(decision.applicantId ?? '');
    final offer = offerFor(aggregate, decision.applicantId ?? '');
    final salary = applicant?.requestedMonthlySalary ?? 0;
    final accepted = offer?.accepted ?? false;
    final room = resume?.salaryRoom ?? 0;
    final lowered = salary - room;
    // オフィス4段階: 人数が最大を超える採用はできない.
    final full = aggregate.officeIsFull
        ? PublicDemoOfficeDecisions.fullWarning(aggregate)
        : null;
    final moveOption = _moveOfficeOption(aggregate);
    // 取引先枠（2026-12-29）: 採用して待機になる見込みを、確定の前に出す.
    final slot = applicant == null
        ? null
        : aggregate.hireSlotForecast(
            inexperienced: !applicant.canEnterPreJoinSales,
            monthlySalary: salary,
          );
    // 判断シートは360×800に収めるので1行だけ（内訳は営業タブの「枠」）.
    final slotWarning = slot != null && slot.warns
        ? '⚠ 取引先の枠が満員。採用すると待機の見込み'
        : null;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${applicant?.name ?? ''}を採用するか',
      // 序盤の選択肢を絞る（2026-12-16）: 面談で分かった人柄と給与交渉の余地.
      situation: [
        if (full != null) '⚠ $full',
        if (resume?.impression != null) '人柄：${resume!.impression}',
        if (resume?.negotiationLine != null) resume!.negotiationLine!,
        holdLine(aggregate, decision.applicantId ?? ''),
        laborCostLine(salary),
        ?_preEntryRateLine(aggregate, decision.applicantId),
      ].join('\n'),
      hiyoriOpinion: full != null
          ? '先にオフィスを移転してから採用しましょう。'
          : '待機が増えるなら、急がなくて大丈夫です。',
      salesOpinion: '人がいないと上の案件は取れません。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'hire',
          label: '希望どおり月給${publicDemoManYen(salary)}で採用',
          cost:
              '人件費 月${publicDemoManYen(PublicDemoSalary.laborCostFor(salary))}',
          // PR #275再検証: 成功率の円は成否のある判断だけに出す.
          outcome: '来月入社。営業に出せる',
          warning: slotWarning,
          ifDeclined: '人件費は増えない',
          // 採用面談ミニゲーム: 本音を聞けていない人は、断られるかどうかを
          // 先に教えない（提示して初めて分かる）.
          disabledReason:
              full ??
              (accepted || aggregate.hasHiringInterview(applicant?.id ?? '')
                  ? null
                  : 'この条件では入社しない'),
        ),
        if (moveOption != null)
          moveOption
        else if (room > 0)
          PublicDemoDecisionOption(
            id: 'hire-low',
            label: '月給${publicDemoManYen(lowered)}で相談して採用',
            cost:
                '人件費 月${publicDemoManYen(PublicDemoSalary.laborCostFor(lowered))}',
            outcome: '来月入社。満足度は少し低めから始まる',
            ifDeclined: '希望どおりで採るか見送る',
            disabledReason: full,
          ),
        const PublicDemoDecisionOption(
          id: 'decline',
          label: 'この人の採用は見送る',
          cost: 'なし',
          outcome: '面接を終了する。人件費は増えない',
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
    final affordable = publicDemoCanAfford(aggregate.state.cash, paid.cost);
    if (decision.id == salesRecruitDecisionId) {
      return PublicDemoDecisionSpec(
        id: decision.id,
        title: '営業職の求人を出すか',
        situation:
            '営業は全体で${PublicDemoSalesTeam.maxStaff}名まで（今${aggregate.management.salesStaffCount}名）。'
            '応募者の月給は18〜40万円で、能力は面接でわかる。エンジニアの求人とは別に月1回まで',
        hiyoriOpinion: '能力の高い営業ほど行動・単価交渉・担当者との関係に効きますが、月給も上がります。',
        salesOpinion: '営業が増えれば行動が増えます。2人目以降は効きが小さくなります。',
        salesVoiceName: _voice(aggregate),
        options: [
          PublicDemoDecisionOption(
            id: 'recruit:salesPaid',
            label: '求人媒体に出す',
            cost: publicDemoManYen(paid.cost),
            payment: PublicDemoPaymentTiming.now,
            outcome: '営業の応募が来やすい（85%）',
            ifDeclined: '営業の応募者は増えない',
            disabledReason: aggregate.salesRecruitBlockReason(paid: true),
          ),
          PublicDemoDecisionOption(
            id: 'recruit:salesFree',
            label: '無料の求人に出す',
            cost: 'なし',
            outcome: '営業の応募が来ることがある（55%）',
            ifDeclined: '営業の応募者は増えない',
            disabledReason: aggregate.salesRecruitBlockReason(paid: false),
          ),
          const PublicDemoDecisionOption(
            id: _skip,
            label: '営業の求人は今月出さない',
            cost: 'なし',
            outcome: '人件費は増えない',
            ifDeclined: '求人を出す',
          ),
        ],
      );
    }
    final first = decision.forced;
    // 資金不足の月は求人を出せない（無料も）. 押せるのに何も起きない状態にしない.
    final restricted = aggregate.state.isFinanciallyRestricted
        ? '資金不足の月は出せない'
        : null;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: first ? '募集を始めますか？' : '求人を出すか',
      situation: first
          ? '2人とも参画しました。人を増やすなら求人を出します。初回だけ、始める／まだしないを必ず選びます。求人は月に1回まで、来ない月もある'
          : '月に1回まで。応募はすぐ届く。来ない月もある',
      hiyoriOpinion: '採っても案件がないと待機になります。',
      salesOpinion: '人が増えれば稼ぐ力が上がります。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'recruit:engineer',
          label: '求人媒体に出す',
          cost: publicDemoManYen(paid.cost),
          payment: PublicDemoPaymentTiming.now,
          outcome: PublicDemoRecruitmentSeason.isQuiet(aggregate.state.month)
              ? '応募は0〜1名（閑散期）'
              : '応募は0〜3名',
          ifDeclined: '応募者は増えない',
          disabledReason:
              restricted ??
              (affordable ? null : publicDemoShortCashReason(paid.cost)),
        ),
        PublicDemoDecisionOption(
          id: 'recruit:free',
          label: '無料の求人に出す',
          cost: 'なし',
          outcome: '応募は0〜2名',
          ifDeclined: '応募者は増えない',
          disabledReason: restricted,
        ),
        if (first)
          const PublicDemoDecisionOption(
            id: 'recruit:later',
            label: 'まだしない',
            cost: 'なし',
            outcome: '人件費は増えない。あとから求人を出せる（2回目以降は任意）',
            ifDeclined: '求人を出す',
            pass: true,
          )
        else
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

  static PublicDemoDecisionSpec _prospectSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final block = aggregate.prospectBlockReason();
    // 具体的な会社名で選ぶ（Owner決定 2026-12-20）. 会社ごとに得意分野・規模・
    // 単価・厳しさ・紹介の傾向が違い、信頼度（数値）が上がるほどよい案件・人材が
    // 紹介される.
    PublicDemoDecisionOption option(PublicDemoCompanyProfile company) {
      final points = aggregate.clientBook.pointsOf(company.id);
      final partner = company.isPartner;
      return PublicDemoDecisionOption(
        id: 'prospect:${company.id}',
        label: partner ? '${company.name}（協力会社のBP）' : company.name,
        cost: '行動1',
        outcome: company.traitLine,
        merit: company.referral,
        demerit: partner
            ? '今の信頼度$points/100 → 開拓で+${PublicDemoClientBook.partnerProspectGain}'
            : '信頼度は20前後から始まる。上げるには受注と更新',
        ifDeclined: '取引先は今のまま',
        disabledReason: block,
      );
    }

    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '開拓する会社を選ぶ',
      // 開拓の進捗と開通条件を明示する（Owner決定 2026-12-21）: 始めたら
      // 何月から提案できるか、間に合わないなら始められない理由もここに出す.
      situation: [
        '会社を指定して開拓する。${aggregate.prospectConditionLine}',
        if (block == null)
          '今月始めると${aggregate.prospectProposableLabel}'
        else
          block,
      ].join('\n'),
      hiyoriOpinion: 'まずは通りやすい会社が安心です。',
      salesOpinion: '高い単価の会社を取れば、売上が一気に伸びます。',
      salesVoiceName: _voice(aggregate),
      options: [for (final c in aggregate.prospectCandidates) option(c)],
    );
  }

  /// 初回だけ強制の「取引先を増やしますか？」（Owner決定 2026-12-19）.
  ///
  /// 判断シートの選択肢は3つまでなので、「増やす／しない」の2択にして、
  /// 「増やす」を選んだら続けてタイプを選ぶシート（[prospectTypeSpec]）を開く.
  static PublicDemoDecisionSpec _prospectFirstSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final block = aggregate.prospectBlockReason();
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '取引先を増やしますか？',
      situation: '最初の参画が決まりました。取引先を増やすなら、次に会社のタイプを選びます。初回だけ、増やす／しないを必ず選びます',
      hiyoriOpinion: 'まずは今の取引先でしっかり稼ぐのも手です。',
      salesOpinion: '取引先が増えれば、出せる案件が広がります。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: prospectYesOptionId,
          label: '増やす',
          cost: '行動1',
          outcome: '次に会社のタイプを選ぶ',
          ifDeclined: '取引先は今のまま',
          disabledReason: block,
        ),
        const PublicDemoDecisionOption(
          id: 'prospect:none',
          label: 'しない',
          cost: 'なし',
          outcome: '取引先は今のまま。あとから開拓できる（2回目以降は任意）',
          ifDeclined: '取引先を増やす',
          pass: true,
        ),
      ],
    );
  }

  /// 初回強制で「増やす」を選んだあとに開く、会社のタイプを選ぶシート.
  static PublicDemoDecisionSpec prospectTypeSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => _prospectSpec(aggregate, decision);

  /// 初回強制の「増やす」の選択肢（このあとタイプを選ぶ）.
  static const String prospectYesOptionId = 'prospect:yes';

  static int julyMonthlyExpenses(PublicDemoAggregate aggregate) =>
      PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        hires: aggregate.workflow.joinedApplicants,
        month: 7,
      );

  /// 製品版3モード 調整4: 2人目（営業2人目／マネージャー）の判断の id.
  static const String secondStaffDecisionId = 'second-staff';

  static PublicDemoDecisionSpec _secondStaffSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    const added = PublicDemoSecondStaff.addedSalesCapacity;
    final full = aggregate.officeIsFull
        ? PublicDemoOfficeDecisions.fullWarning(aggregate)
        : null;
    final blocker = PublicDemoSecondStaff.blockerFor(aggregate.state) ?? full;
    final moveOption = _moveOfficeOption(aggregate);
    String labor(PublicDemoSecondStaffKind kind) =>
        publicDemoManYen(PublicDemoSecondStaff.monthlyLaborCostFor(kind));
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '営業2人目かマネージャーを雇うか',
      situation: [
        if (full != null) '⚠ $full',
        'どちらか1名だけ。案件には参画しない',
        '営業2人目：毎月の行動回数+$added',
        'マネージャー：毎月の行動回数+$added、全員の満足度が毎月+${PublicDemoSecondStaff.managerSatisfactionDelta}',
      ].join('\n'),
      hiyoriOpinion: full != null
          ? '先にオフィスを移転してから雇いましょう。'
          : 'マネージャーは高いけれど、人が辞めにくくなります。',
      salesOpinion: '行動が増えれば、大きい案件も回せます。',
      salesVoiceName: _voice(aggregate),
      options: [
        for (final kind in PublicDemoSecondStaffKind.values)
          PublicDemoDecisionOption(
            id: 'second:${kind.name}',
            label: '${kind.label}を雇う',
            cost: '人件費 月${labor(kind)}',
            outcome: kind == PublicDemoSecondStaffKind.manager
                ? '来月から毎月の行動回数+$added、満足度が毎月+${PublicDemoSecondStaff.managerSatisfactionDelta}'
                : '来月から毎月の行動回数+$added',
            ifDeclined: '行動は今のまま',
            disabledReason: blocker,
          ),
        if (moveOption != null) moveOption,
      ],
    );
  }

  static PublicDemoDecisionSpec _salesRepSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final applicant = aggregate.management.salesApplicant;
    final name = applicant?.name ?? '';
    final requested =
        applicant?.requestedSalary ?? PublicDemoSalesApplicant.legacySalary;
    final salary = publicDemoManYen(requested);
    final labor = publicDemoManYen(PublicDemoSalary.laborCostFor(requested));
    final base = aggregate.state.salesCapacity;
    final added = applicant == null
        ? 0
        : PublicDemoSalesRep.capacityGainFor(
            aggregate.state,
            applicant.abilities,
          );
    final pending = aggregate.hiringInterviewPending(applicant?.id ?? '');
    final full = aggregate.officeIsFull
        ? PublicDemoOfficeDecisions.fullWarning(aggregate)
        : null;
    final moveOption = _moveOfficeOption(aggregate);
    final situation = [
      if (full != null && !pending) '⚠ $full',
      '履歴書：${applicant == null ? '' : '${applicant.ageAt(aggregate.state.month)}歳・${applicant.gender.label}・日本・${applicant.background}'}・${PublicDemoAnnualIncome.requestedLabel(requested)}',
      if (applicant != null && applicant.interviewed)
        '面接でわかった能力：${applicant.abilities.summary}'
      else
        '能力（交渉力・社交性・提案力）は面接でわかる',
      '案件には参画せず、営業だけを担当する（${PublicDemoSalesTeam.maxStaff}名まで。2人目以降は効きが小さくなる）',
    ].join('\n');
    if (applicant == null || !applicant.interviewed || pending) {
      return PublicDemoDecisionSpec(
        id: decision.id,
        title: pending ? '営業の$nameとの面接の続き' : '営業の$nameと面接するか',
        situation: situation,
        hiyoriOpinion: full != null && !pending
            ? 'このまま採用しても席が足りません。先にオフィスを移転しましょう。'
            : '会ってみると、来てくれそうかが分かります。',
        salesOpinion: '行動が増えれば待機を減らせます。',
        salesVoiceName: _voice(aggregate),
        options: [
          PublicDemoDecisionOption(
            id: 'interview',
            label: pending ? '面接を続ける' : '面接する',
            personId: applicant?.personId,
            cost: pending ? '行動は使用済み' : '行動1',
            outcome: '聞き方しだいで本音が分かり、そのうえで採用を提示する',
            ifDeclined: 'この人は応募者のまま待つ',
            disabledReason: pending ? null : (full ?? _noTurn(aggregate)),
          ),
          if (!pending && moveOption != null) moveOption,
          PublicDemoDecisionOption(
            id: 'decline',
            label: 'この人は見送る',
            cost: 'なし',
            outcome: pending
                ? '面接はここで終了。行動は月$base回のまま'
                : '人件費は増えない。行動は月$base回のまま',
            ifDeclined: '面接する',
          ),
        ],
      );
    }
    final percent = aggregate.salesOfferChance;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '営業の$nameを採用するか',
      situation: situation,
      // Owner実プレイ指摘: 月給は固定（歩合なし）。社会保険込みの人件費と
      // 同じ数字だけを使い、「固定費」とは呼ばない.
      hiyoriOpinion: full != null
          ? '先にオフィスを移転してから採用を提示しましょう。'
          : '月給$salary固定（歩合なし）。社会保険込みで人件費は月$labor増えます。'
                '${added <= 0 ? '今の営業の人数だと、この人を足しても行動は増えません。' : ''}',
      salesOpinion: '行動が増えれば待機を減らせます。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'hire-rep',
          label: '$nameに採用を提示する',
          personId: applicant.personId,
          cost: '人件費 月$labor',
          outcome: '受ければ来月入社。行動が月$base→${base + added}回',
          chance: PublicDemoChance.ofPercent(percent),
          chanceNote: '$percent%',
          chanceReason: '断られると、この人は来ない',
          ifDeclined: '行動は月$base回のまま',
          // オフィス4段階: 営業担当も人数に数える.
          disabledReason: full,
        ),
        if (moveOption != null) moveOption,
        PublicDemoDecisionOption(
          id: 'decline',
          label: 'この人の採用は見送る',
          cost: 'なし',
          outcome: '面接を終了する。行動は月$base回のまま',
          ifDeclined: '採用を提示する',
        ),
      ],
    );
  }

  /// 社員パラメータ（2026-12-16）: 分かったパラメータの札（数字は出さない）。
  /// うっすらは「高そう」。分からないものは並べず、数だけ出す.
  static ({List<String> facts, String? note}) traitFacts(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final traits = aggregate.traitsOf(engineerId);
    final known = aggregate.traitKnowledgeOf(engineerId);
    final facts = <String>[];
    for (final trait in PublicDemoTrait.displayOrder) {
      final clarity = known.clarityOf(trait);
      if (clarity == null) continue;
      final band = traits.bandOf(trait);
      facts.add(
        clarity == PublicDemoTraitClarity.faint
            ? '${trait.label} ${band.label}そう'
            : '${trait.label} ${band.label}・${PublicDemoTraitWords.phrase(trait, band)}',
      );
    }
    if (known.knowsFeelings) {
      facts.add(
        '本音・${PublicDemoTraitWords.feelings(traits.dislikesEngineering)}',
      );
    }
    final unknown =
        PublicDemoTrait.values.where((t) => known.clarityOf(t) == null).length +
        (known.knowsFeelings ? 0 : 1);
    return (
      facts: facts,
      note: unknown == 0
          ? null
          : facts.isEmpty
          ? '人柄や技術力はまだ分からない（面談・参画・1on1で分かる）'
          : 'まだ分からない：あと$unknown項目',
    );
  }

  static PublicDemoDecisionSpec _employeeSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final sat = aggregate.satisfactionByEngineerId[id] ?? 50;
    final inSales = PublicDemoFrameDisplay.isInSales(aggregate, id);
    final working = PublicDemoFrameDisplay.isWorking(aggregate, id);
    final canTalk = aggregate.canPlayOneOnOne(id);
    final talkPending = aggregate.oneOnOnePending(id);
    final trainable = !inSales && canTrain(aggregate, id);
    final language = PublicDemoClientBook.languageLabel(
      aggregate.trainingLanguageFor(id),
    );
    final suggested = !inSales && aggregate.salesTransferSuggested(id);
    final known = aggregate.traitKnowledgeOf(id);
    final wanted = known.knowsFeelings && aggregate.wantsSalesTransfer(id);
    final transferBlock = aggregate.salesTransferBlockReason(id);
    // 待機中（案件に提案できる人）だけ、提案ボタンを出す.
    final proposeOutlook =
        !inSales && !working && idleEngineers(aggregate).any((e) => e.id == id)
        ? idleProposalOutlook(aggregate, id)
        : null;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: name,
      situation:
          '満足度$sat・${inSales
              ? PublicDemoFrameDisplay.salesPlaceOf(aggregate, id)
              : working
              ? '参画中'
              : PublicDemoFrameDisplay.of(aggregate).faces.any((f) => f.engineerId == id && f.state == PublicDemoFaceState.pending)
              ? '参画決定・来月から稼働'
              : '待機中'}',
      // 社員詳細（Owner決定 2026-12-18）: 札の代わりにパラメータ欄と
      // スキルシート欄をタブで出す.
      profile: PublicDemoPersonProfile.ofEmployee(aggregate, id),
      profileAggregate: aggregate,
      profileActionsLabel: working && !inSales ? '1on1・契約' : '研修・1on1',
      hiyoriOpinion: suggested
          ? (wanted
                ? '本人は営業をやりたがっています。給与はそのままです。'
                : '本音をまだ聞いていません。望まない転換は退職につながります。')
          : '話を聞くと気持ちが上向きます。',
      salesOpinion: suggested
          ? '営業に回れば、行動が月${aggregate.transferCapacityGain(decision.engineerId!)}回増えます（能力しだい）。'
          : '研修で経験が埋まれば、条件の厳しい案件も通りやすくなります。',
      salesVoiceName: _voice(aggregate),
      options: [
        // 撤退・契約終了・相談（2026-12-18）: 参画中の人は、研修と配置転換の
        // 代わりに「契約を延長しない」「途中で撤退する」を出す.
        if (working && !inSales) ...[
          _talkOption(aggregate, id, canTalk, talkPending),
          if (aggregate.isForeignEngineer(id)) _studyOption(aggregate, id),
          ..._contractOptions(aggregate, id),
        ] else ...[
          // 待機中は、社員詳細から直接提案できる（Owner決定 2026-12-21）.
          if (!inSales && proposeOutlook != null)
            _proposeOption(aggregate, id, proposeOutlook),
          PublicDemoDecisionOption(
            id: 'train',
            label: '社内研修',
            cost: publicDemoManYen(PublicDemoInternalTrainingTransaction.cost),
            payment: PublicDemoPaymentTiming.now,
            outcome: '$languageの経験不足を1年分埋める・満足度が少し上がる',
            ifDeclined: '経験は今のまま',
            disabledReason: trainable
                ? null
                : inSales
                ? '営業として働いている'
                : working
                ? '参画中は研修できない'
                : aggregate.state.trainingSelections.containsKey(id)
                ? '今月はもう研修に出した'
                : !aggregate.trainingUnlockedFor(id)
                ? '面談で落ちたときか、待機が2か月続くと開く'
                : '今月は研修できない',
          ),
          _talkOption(aggregate, id, canTalk, talkPending),
          if (aggregate.isForeignEngineer(id)) _studyOption(aggregate, id),
          if (suggested)
            PublicDemoDecisionOption(
              id: 'transfer',
              label: '営業へ配置転換',
              cost: '行動1',
              outcome: wanted
                  ? '翌月から毎月の行動回数+${aggregate.transferCapacityGain(id)}・給与そのまま・本人の希望'
                  : known.knowsFeelings
                  ? '翌月から毎月の行動回数+${aggregate.transferCapacityGain(id)}・本人は望んでいない（退職の予兆）'
                  : '翌月から毎月の行動回数+${aggregate.transferCapacityGain(id)}・望まなければ退職の予兆',
              ifDeclined: 'エンジニアのまま',
              disabledReason: transferBlock,
            )
          else if (proposeOutlook == null)
            const PublicDemoDecisionOption(
              id: _skip,
              label: '今は何もしない',
              cost: 'なし',
              outcome: '研修も1on1もしない',
              ifDeclined: '研修か1on1',
            ),
        ],
      ],
    );
  }

  /// 社員詳細の「案件を提案する」. 出せる案件があればその最有力を、出せなければ
  /// 取引先枠が満員などの理由をその場で出す.
  static PublicDemoDecisionOption _proposeOption(
    PublicDemoAggregate aggregate,
    String id,
    ({
      PublicDemoProjectCandidate? project,
      String? blocked,
      String? blockedShort,
      String? fullNote,
    })
    outlook,
  ) {
    final project = outlook.project;
    final fit = project == null ? null : aggregate.offerFitFor(id, project.id);
    final cost = PublicDemoFrameDisplay.laborCostOf(aggregate, id);
    return PublicDemoDecisionOption(
      id: 'propose',
      label: '案件を提案する',
      cost: '提案は無料',
      outcome: project == null
          ? '今は出せる案件がない'
          : '最有力：${project.title}。案件を選んで提案する',
      chance: fit == null ? null : chanceOfOffer(fit),
      chanceReason: fit?.conditionLine,
      // 満員の理由は幅いっぱいの行に出す（先頭の1件. ほかは案件選びで見える）.
      demerit: outlook.blockedShort ?? outlook.fullNote,
      ifDeclined: cost > 0 ? '待機のまま（月−${publicDemoManYen(cost)}）' : '待機のまま',
      disabledReason: outlook.blocked == null ? null : '今は出せる案件がない',
    );
  }

  /// 日本語研修（2026-12-20）: 外国籍の人の日本語レベルを1つ上げる.
  static PublicDemoDecisionOption _studyOption(
    PublicDemoAggregate aggregate,
    String id,
  ) {
    final level = aggregate.japaneseLevelOf(id);
    final months = aggregate.japaneseStudyMonthsOf(level);
    return PublicDemoDecisionOption(
      id: 'jpstudy',
      label:
          '日本語研修（${PublicDemoForeign.label(level)}→'
          '${PublicDemoForeign.label(level + 1)}）',
      cost: '${publicDemoManYen(aggregate.japaneseStudyCostOf(level))}+行動1',
      payment: PublicDemoPaymentTiming.monthEnd,
      outcome: '$monthsか月で日本語が1つ上がる。求める日本語が高い案件を提案しやすくなる',
      ifDeclined: '日本語は今のまま',
      disabledReason: aggregate.japaneseStudyBlockReason(id),
    );
  }

  /// 1on1ミニゲーム（Owner決定 2026-12-19）: 3問で聞き方を選ぶ。ゲージが
  /// 高いほど本音が分かって満足度が上がり、外すと分からず、聞きすぎると
  /// 負担で少し下がる。途中でやめた1on1は続きから（行動は使用済み）.
  static PublicDemoDecisionOption _talkOption(
    PublicDemoAggregate aggregate,
    String id,
    bool canTalk,
    bool pending,
  ) => PublicDemoDecisionOption(
    id: 'talk',
    label: pending ? '1on1の続き' : '1on1で話す',
    cost: pending ? '行動は使用済み' : '行動1',
    outcome: '顔と様子を見て聞き方を3択で選ぶ（途中終了可）。本音が分かるほど満足度が上がる',
    ifDeclined: '満足度は今の流れのまま',
    disabledReason: canTalk
        ? null
        : (aggregate.oneOnOneBlockReason(id) ?? _noTurn(aggregate)),
  );

  /// 撤退・契約を延長しない を押したあとの確認（2026-12-20: 1on1と同じ見た目で
  /// 確認なしに押せてしまった）. 確認は1回だけ.
  static PublicDemoDecisionSpec contractConfirmSpec(
    PublicDemoAggregate aggregate, {
    required String engineerId,
    required String optionId,
  }) {
    final name = _nameOf(aggregate, engineerId);
    final withdraw = optionId == 'withdraw';
    return PublicDemoDecisionSpec(
      id: 'contract-confirm-$engineerId',
      title: withdraw ? '$nameを現場から撤退させますか？' : '$nameの契約を延長しませんか？',
      situation: withdraw
          ? '今月末で引き上げ、来月は待機になります。評判と取引先の関係が下がります'
          : '満了の月で契約が終わり、待機に戻ります。あとで取り消せます',
      hiyoriOpinion: withdraw
          ? '取引先との関係に響きます。よく考えて決めましょう。'
          : '待機中は人件費だけがかかります。',
      salesOpinion: '次の案件の見込みがあるなら、決めても大丈夫です。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: optionId,
          label: withdraw ? '撤退させる' : '延長しない',
          destructive: true,
          cost: withdraw
              ? '評判−${PublicDemoContractTalks.withdrawalReputation}'
              : 'なし',
          ifDeclined: '',
        ),
        const PublicDemoDecisionOption(
          id: 'cancel',
          label: 'やめる',
          cost: 'なし',
          outcome: '今のまま続ける',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  /// 撤退・契約終了・相談（2026-12-18）: 参画中の社員の契約の選択肢.
  static List<PublicDemoDecisionOption> _contractOptions(
    PublicDemoAggregate aggregate,
    String id,
  ) {
    final contract = aggregate.workingContractOf(id);
    final end = contract?.contractEndMonth;
    final endLabel = end == null ? '' : publicDemoMonthLabel(end);
    final period = contract == null || end == null
        ? ''
        : '契約期間${aggregate.contractPeriodRangeOf(contract)}。';
    return [
      if (aggregate.isNonRenewal(id))
        PublicDemoDecisionOption(
          id: 'keepRenewal',
          label: '「延長しない」を取り消す',
          cost: 'なし',
          outcome: '$period$endLabel末の更新はふつうに判断する',
          ifDeclined: '$endLabel末で契約を終えて待機に戻る',
        )
      else
        PublicDemoDecisionOption(
          id: 'nonRenewal',
          label: '契約を延長しない',
          destructive: true,
          cost: 'なし',
          outcome: '$period$endLabel末の満了で終わり、待機に戻る（評判は下がらない）',
          ifDeclined: '期限の月に更新するか決める',
          disabledReason: aggregate.nonRenewalBlockReason(id),
        ),
      if (aggregate.isWithdrawing(id))
        const PublicDemoDecisionOption(
          id: 'keepWorking',
          label: '撤退を取り消す',
          cost: 'なし',
          outcome: '今の現場で働き続ける',
          ifDeclined: '今月末で現場から引き上げる',
        )
      else
        PublicDemoDecisionOption(
          id: 'withdraw',
          label: '途中で撤退する',
          destructive: true,
          cost:
              '評判−${PublicDemoContractTalks.withdrawalReputation}・同じ取引先の関係−${PublicDemoContractTalks.withdrawalColleagueRelation}',
          outcome: '今月末で引き上げ、来月は待機。信頼の取引先は顔なじみに戻る',
          ifDeclined: '契約の期限まで働く',
          disabledReason: aggregate.withdrawalBlockReason(id),
        ),
    ];
  }

  /// 1on1の結果: 分かったこと（忍耐力・向上心・本音）を1行で.
  static PublicDemoDecisionOutcome oneOnOneOutcome(
    PublicDemoAggregate after,
    String engineerId,
  ) {
    final traits = after.traitsOf(engineerId);
    String part(PublicDemoTrait trait) {
      final band = traits.bandOf(trait);
      return '${trait.label} ${band.label}（${PublicDemoTraitWords.phrase(trait, band)}）';
    }

    final dislikes = traits.dislikesEngineering;
    return PublicDemoDecisionOutcome(
      success: true,
      title: '1on1で話した',
      line:
          '${part(PublicDemoTrait.patience)}・${part(PublicDemoTrait.ambition)}',
      detail: dislikes
          ? '本音：${PublicDemoTraitWords.feelings(true)}。営業への配置転換を考えられる'
          : '本音：${PublicDemoTraitWords.feelings(false)}',
      personId: engineerId,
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
        if (optionId == 'withdraw') {
          return PublicDemoDecisionResult(
            aggregate.withdrawProposal(decision.engineerId!),
          );
        }
        return attend(
          aggregate,
          decision.engineerId!,
          attended: optionId != 'alone',
        );
      case PublicDemoDecisionKind.rateOffer:
        return decideRateOffer(
          aggregate,
          decision.engineerId!,
          negotiate: optionId == 'negotiate',
        );
      case PublicDemoDecisionKind.startWork:
        return PublicDemoDecisionResult(
          aggregate.recoverAssignment(decision.engineerId!),
        );
      case PublicDemoDecisionKind.preEntrySales:
        // 案件を選んだときだけ進める（自動では決めない）.
        if (!optionId.startsWith(preEntryOptionPrefix)) {
          return PublicDemoDecisionResult(aggregate);
        }
        return _preEntry(
          aggregate,
          decision.applicantId!,
          optionId.substring(preEntryOptionPrefix.length),
        );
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
        return PublicDemoDecisionResult(
          result.aggregate,
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: true,
            title: '面談しました',
            line: result.aggregate.resumeFor(id)?.impression ?? '次は採用するか決めます',
            personId: id,
          ),
        );
      case PublicDemoDecisionKind.hireDecision:
        final id = decision.applicantId!;
        if (optionId == 'decline') {
          return PublicDemoDecisionResult(aggregate.rejectApplicant(id));
        }
        final discount = optionId == 'hire-low'
            ? aggregate.resumeFor(id)?.salaryRoom ?? 0
            : 0;
        final offer = offerFor(aggregate, id, discount: discount);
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
            line: '来月入社します',
            personId: id,
          ),
        );
      case PublicDemoDecisionKind.recruit:
        if (optionId == 'recruit:later') {
          return PublicDemoDecisionResult(
            aggregate.answerFirstAsk(PublicDemoFirstAsk.recruitment),
          );
        }
        if (optionId == 'recruit:salesPaid' ||
            optionId == 'recruit:salesFree') {
          final next = aggregate.recruitSalesJob(
            paid: optionId == 'recruit:salesPaid',
          );
          if (identical(next, aggregate)) {
            return PublicDemoDecisionResult(aggregate);
          }
          return PublicDemoDecisionResult(
            next,
            PublicDemoDecisionFollowUp.none,
            PublicDemoDecisionOutcome(
              success: next.management.salesApplicant != null,
              title: next.management.salesApplicant != null
                  ? '営業の応募が来た'
                  : '応募は来なかった',
              line: next.management.salesApplicant != null
                  ? '${next.management.salesApplicant!.name}：${next.management.salesApplicant!.background}'
                  : '営業の求人に応募はなかった',
              personId: next.management.salesApplicant?.personId,
            ),
          );
        }
        final medium = optionId == 'recruit:engineer'
            ? PublicDemoRecruitmentMedium.engineer
            : PublicDemoRecruitmentMedium.free;
        final result = aggregate.recruit(medium);
        if (!result.isSuccess || result.aggregate == null) {
          return PublicDemoDecisionResult(aggregate);
        }
        // 営業の求人と同じく、何人来たか（来なかったか）をその場で知らせる.
        final arrived = result.generatedApplicants;
        return PublicDemoDecisionResult(
          result.aggregate!.answerFirstAsk(PublicDemoFirstAsk.recruitment),
          PublicDemoDecisionFollowUp.openPeople,
          PublicDemoDecisionOutcome(
            success: arrived.isNotEmpty,
            title: arrived.isEmpty ? '応募は来なかった' : '応募が${arrived.length}人来た',
            line: arrived.isEmpty
                ? '求人に応募はなかった。来月また出せる'
                : '${arrived.map((a) => a.name).join('、')}。社員タブで面接できる',
          ),
        );
      case PublicDemoDecisionKind.prospect:
        if (optionId == 'prospect:none') {
          return PublicDemoDecisionResult(
            aggregate.answerFirstAsk(PublicDemoFirstAsk.clients),
          );
        }
        // 会社名の指定（2026-12-20）. 旧来のタイプ指定（prospect:easy など）も受ける.
        final companyId = optionId.startsWith('prospect:')
            ? optionId.substring('prospect:'.length)
            : null;
        final type = PublicDemoProspectType.values
            .where((t) => 'prospect:${t.name}' == optionId)
            .firstOrNull;
        final next = type != null
            ? aggregate.startProspecting(type)
            : companyId == null
            ? aggregate
            : aggregate.startProspectingCompany(companyId);
        if (identical(next, aggregate)) {
          return PublicDemoDecisionResult(aggregate);
        }
        final started = next.clientBook.prospect?.clientId;
        final startedName = started == null
            ? ''
            : PublicDemoCompanyCatalog.nameOf(started);
        return PublicDemoDecisionResult(
          next.answerFirstAsk(PublicDemoFirstAsk.clients),
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: true,
            title: '開拓を始めた',
            line:
                '$startedNameを開拓中（0/${PublicDemoClientBook.prospectGoal}）。'
                '${next.prospectProposableLabel}',
          ),
        );
      case PublicDemoDecisionKind.salesRep
          when decision.id == secondStaffDecisionId:
        final kind = PublicDemoSecondStaffKind.values
            .where((k) => 'second:${k.name}' == optionId)
            .firstOrNull;
        if (kind == null) return PublicDemoDecisionResult(aggregate);
        final next = aggregate.hireSecondStaff(kind);
        if (identical(next, aggregate)) {
          return PublicDemoDecisionResult(aggregate);
        }
        return PublicDemoDecisionResult(
          next,
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: true,
            title: '採用決定',
            line:
                '${kind.label}が来月から入る（毎月の行動回数+${PublicDemoSecondStaff.addedSalesCapacity}）',
          ),
        );
      case PublicDemoDecisionKind.salesRep:
        final applicant = aggregate.management.salesApplicant;
        if (applicant == null) return PublicDemoDecisionResult(aggregate);
        if (optionId == 'decline') {
          return PublicDemoDecisionResult(aggregate.declineSalesApplicant());
        }
        if (!applicant.interviewed) {
          final next = aggregate.interviewSalesApplicant();
          if (identical(next, aggregate)) {
            return PublicDemoDecisionResult(aggregate);
          }
          return PublicDemoDecisionResult(
            next,
            PublicDemoDecisionFollowUp.none,
            PublicDemoDecisionOutcome(
              success: true,
              title: '面談しました',
              line: '次は採用を提示するか決めます',
              personId: applicant.personId,
            ),
          );
        }
        final reasons = PublicDemoHiringInterview.salesDeclineReasons(
          annual: applicant.requestedAnnual,
          requested: applicant.requestedAnnual,
          chance: aggregate.salesOfferChanceAt(applicant.requestedAnnual),
          run: aggregate.hiringRunFor(applicant.id),
        );
        final next = aggregate.offerSalesApplicant();
        if (identical(next, aggregate)) {
          return PublicDemoDecisionResult(aggregate);
        }
        final hired =
            next.management.salesStaffCount >
            aggregate.management.salesStaffCount;
        return PublicDemoDecisionResult(
          next,
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: hired,
            title: hired ? '採用決定' : '入社を断られた',
            line: hired
                ? '${applicant.name}が来月入社します（毎月の行動回数+${PublicDemoSalesRep.capacityGainFor(aggregate.state, applicant.abilities)}）'
                : '${applicant.name}は他の会社に決めた\n'
                      '理由：${reasons.join('。')}',
            personId: applicant.personId,
          ),
        );
      case PublicDemoDecisionKind.employee:
      case PublicDemoDecisionKind.trainIdle:
        final id = decision.engineerId!;
        // 育成とエピソード（2026-12-18）:「育成」タブの特訓・職種変更.
        if (optionId.startsWith(PublicDemoNurtureActions.prefix)) {
          return PublicDemoNurtureDecisions.applyEmployeeAction(
            aggregate,
            id,
            optionId,
          );
        }
        if (optionId == 'train') {
          return PublicDemoDecisionResult(aggregate.selectInternalTraining(id));
        }
        if (optionId == 'jpstudy') {
          final next = aggregate.startJapaneseStudy(id);
          if (identical(next, aggregate)) {
            return PublicDemoDecisionResult(aggregate);
          }
          final from = aggregate.japaneseLevelOf(id);
          return PublicDemoDecisionResult(
            next,
            PublicDemoDecisionFollowUp.none,
            PublicDemoDecisionOutcome(
              success: true,
              title: '日本語研修を始めた',
              line:
                  '${PublicDemoForeign.label(from)}→${PublicDemoForeign.label(from + 1)}'
                  '・${aggregate.japaneseStudyMonthsOf(from)}か月',
              detail:
                  '費用${publicDemoManYen(aggregate.japaneseStudyCostOf(from))}は今月の締めで払う',
              personId: id,
            ),
          );
        }
        if (optionId == 'talk') {
          final next = aggregate.holdOneOnOne(id);
          if (identical(next, aggregate)) {
            return PublicDemoDecisionResult(aggregate);
          }
          return PublicDemoDecisionResult(
            next,
            PublicDemoDecisionFollowUp.none,
            oneOnOneOutcome(next, id),
          );
        }
        // 撤退・契約終了・相談（2026-12-18）.
        if (optionId == 'nonRenewal' || optionId == 'keepRenewal') {
          return PublicDemoDecisionResult(
            aggregate.setNonRenewal(id, on: optionId == 'nonRenewal'),
          );
        }
        if (optionId == 'withdraw' || optionId == 'keepWorking') {
          return PublicDemoDecisionResult(
            aggregate.setWithdrawal(id, on: optionId == 'withdraw'),
          );
        }
        if (optionId == 'transfer') {
          final next = aggregate.transferToSales(id);
          if (identical(next, aggregate)) {
            return PublicDemoDecisionResult(aggregate);
          }
          final wanted = aggregate.wantsSalesTransfer(id);
          return PublicDemoDecisionResult(
            next,
            PublicDemoDecisionFollowUp.none,
            PublicDemoDecisionOutcome(
              success: wanted,
              title: '営業へ配置転換',
              line:
                  '来月から営業として毎月の行動回数+${aggregate.transferCapacityGain(id)}。給与はそのまま',
              detail: wanted
                  ? '本人の希望どおりで、満足度が上がった'
                  : '本人は望んでいない。満足度が大きく下がり、退職の予兆が出た',
              personId: id,
            ),
          );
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
    bool padded = false,
  }) {
    var current = aggregate;
    if (PublicDemoFrameDisplay.isReleased(current, engineerId)) {
      current = current.endAssignment(engineerId);
    }
    // 合格オファー（2026-12-19）: オファーを保持したまま、別の案件にも提案できる
    // （参画を決めたあとは、保持するオファーがないので提案できない）.
    current = current.parkHeldOffer(engineerId);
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
              .proposeMatch(
                engineerId: engineerId,
                projectId: projectId,
                padded: padded,
              )
              .introduceProject(engineerId);
        default:
          break;
      }
      if (identical(before, current)) break;
    }
    // 選んだ案件で提案できていなければ、前の提案（盛って出した案件かも
    // しれない）のまま面談へ進めない（テストプレイ 2026-12-24 夜: 「そのまま
    // 出す」を選んだのに盛り表示になった）.
    if (stageOf() != PublicDemoSalesStage.introduced ||
        current.matchingProposalFor(engineerId)?.projectId != projectId) {
      return PublicDemoDecisionResult(aggregate);
    }
    return PublicDemoDecisionResult(current);
  }

  /// 面談: 上位会社面談（同席なら行動1、本人だけなら行動なし）→ 客先面談の
  /// 結果 → 受注 → 稼働まで、続けて自動で進む（2026-12-17）。画面では
  /// [attendPartner] と [receiveClientResult] を分けて呼ぶ（Owner決定
  /// 2026-12-19）が、ボットや検証はこの1回で進める.
  ///
  /// 面談ミニゲーム（2026-12-17）: [moves] は同席したときの3問の振る舞い
  /// （null なら一番よい振る舞い）.
  static PublicDemoDecisionResult attend(
    PublicDemoAggregate aggregate,
    String engineerId, {
    bool attended = true,
    List<PublicDemoInterviewMove>? moves,
  }) {
    var current = aggregate;
    final stage = aggregate.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    if (stage == PublicDemoSalesStage.introduced) {
      final partner = attendPartner(
        aggregate,
        engineerId,
        attended: attended,
        moves: moves,
      );
      if (identical(partner.aggregate, aggregate) ||
          partner.outcome?.success != true) {
        return partner;
      }
      current = partner.aggregate;
    }
    return receiveClientResult(current, engineerId);
  }

  /// 上位会社との面談だけを行う（Owner決定 2026-12-19）. 合格なら上位面談に
  /// 合格した段階（客先の結果は未連絡）で止まり、ライン未満ならその場で
  /// 不合格（客先には進まない）.
  static PublicDemoDecisionResult attendPartner(
    PublicDemoAggregate aggregate,
    String engineerId, {
    bool attended = true,
    List<PublicDemoInterviewMove>? moves,
  }) {
    PublicDemoSalesStage? stageOf(PublicDemoAggregate a) => a.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    if (stageOf(aggregate) != PublicDemoSalesStage.introduced) {
      return PublicDemoDecisionResult(aggregate);
    }
    final fit = aggregate.proposedOfferFitFor(engineerId);
    final projectId = aggregate.matchingProposalFor(engineerId)?.projectId;
    final probed =
        projectId != null && aggregate.paddingProbedFor(engineerId, projectId);
    // 記録と同じ計算の進行（見送りの理由をここから出す）.
    final run = aggregate.bookInterviewRunFor(
      engineerId,
      partner: true,
      attended: attended,
      moves: moves,
    );
    var current = aggregate.recordEngineerInterviewResult(
      engineerId: engineerId,
      type: PublicDemoInterviewType.partner,
      attended: attended,
      moves: moves,
    );
    if (identical(current, aggregate)) {
      return PublicDemoDecisionResult(aggregate);
    }
    if (stageOf(current) == PublicDemoSalesStage.partnerInterviewFailed) {
      // 合格オファーを保持しているなら、追加の提案が見送られてもオファーは残る.
      current = current.restoreHeldOffer(engineerId);
      return PublicDemoDecisionResult(
        current,
        PublicDemoDecisionFollowUp.none,
        PublicDemoDecisionOutcome(
          success: false,
          title: probed ? '盛った経歴を突っ込まれた' : '上位会社面談で見送り',
          line: failureLine(
            current,
            engineerId,
            fit,
            reason: probed
                ? '経験年数を細かく聞かれて答えに詰まり、見送られた'
                : run?.playFailureReason,
          ),
          personId: engineerId,
        ),
      );
    }
    return PublicDemoDecisionResult(
      current,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: '上位会社面談に合格',
        line: '客先面談の結果は、上位会社の担当から連絡が来ます',
        personId: engineerId,
      ),
    );
  }

  /// 上位面談に合格した人の、客先面談の結果を受ける（Owner決定 2026-12-19）.
  /// 客先面談には同席できないので、上位会社の担当からの連絡で合否と理由を知る.
  /// 合格なら受注（または単価交渉）へ、見送りなら理由1行.
  static PublicDemoDecisionResult receiveClientResult(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    var current = aggregate;
    PublicDemoSalesStage? stageOf() => current.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    final project = proposedProjectTitle(aggregate, engineerId);
    final fit = aggregate.proposedOfferFitFor(engineerId);
    // 客先判定の理由（2026-12-21）: 結果を受ける前の状態から求める.
    final basis = aggregate.clientJudgementLinesFor(engineerId);
    final rate = _clientPassRate(aggregate, engineerId);
    if (stageOf() == PublicDemoSalesStage.partnerInterviewPassed) {
      current = current.recordEngineerInterviewResult(
        engineerId: engineerId,
        type: PublicDemoInterviewType.client,
      );
      if (stageOf() == PublicDemoSalesStage.clientInterviewFailed) {
        // 合格オファーを保持しているなら、追加の提案が見送られてもオファーは残る.
        current = current.restoreHeldOffer(engineerId);
        return PublicDemoDecisionResult(
          current,
          PublicDemoDecisionFollowUp.none,
          PublicDemoDecisionOutcome(
            success: false,
            title: '客先面談で見送り',
            line: failureLine(current, engineerId, fit),
            personId: engineerId,
            basis: [?clientMissLine(rate), ...basis],
          ),
        );
      }
    }
    // 単価交渉（Owner決定 2026-12-18）: 帳簿の案件は、合格の直後に「提示単価
    // のまま受ける／単価を交渉する」を決めてから受注する.
    final offer = current.newContractOfferFor(engineerId);
    if (offer != null) {
      return PublicDemoDecisionResult(
        current,
        PublicDemoDecisionFollowUp.none,
        PublicDemoDecisionOutcome(
          success: true,
          title: '客先面談も合格！',
          line:
              '提示単価は${publicDemoManYen(offer.offeredRate)}/月'
              '${_rangeSuffixOf(current, offer.projectId)}'
              '${switch (current.rateBreakdownOf(offer.projectId, engineerId: engineerId)) {
                final text? => '（$text）',
                null => '',
              }}。'
              '合格オファーとして月末まで保持される',
          personId: engineerId,
          detail: current.interviewKeyFactorLineFor(engineerId, passed: true),
          basis: basis,
        ),
      );
    }
    final ordered = completeOrder(current, engineerId, project: project);
    final done = ordered.outcome;
    if (done == null) return ordered;
    return PublicDemoDecisionResult(
      ordered.aggregate,
      ordered.followUp,
      PublicDemoDecisionOutcome(
        success: done.success,
        title: done.title,
        line: done.line,
        personId: done.personId,
        detail: done.detail,
        basis: basis,
      ),
    );
  }

  /// 合格オファー（Owner決定 2026-12-19）: 参画先を決める判断（保持している
  /// オファーがなければ null）。選ぶ画面は比較画面（[PublicDemoOfferComparison]）.
  static PublicDemoPendingDecision? joinOfferDecisionFor(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final held = aggregate.heldOffersFor(engineerId);
    if (held.isEmpty) return null;
    final name = _nameOf(aggregate, engineerId);
    return PublicDemoPendingDecision(
      id: 'join-offer-$engineerId',
      kind: PublicDemoDecisionKind.joinOffer,
      title: '$nameの参画先を決める',
      detail: held.length == 1
          ? '合格オファー1件。月を進める前に決める'
          : '合格オファー${held.length}件を比べて、月を進める前に決める',
      costLabel: 'なし',
      importance: 7,
      engineerId: engineerId,
      personId: engineerId,
      projectId: held.first.projectId,
      buttonLabel: '参画先を決める',
    );
  }

  /// 単価交渉（Owner決定 2026-12-18）: 客先面談に合格し、単価をまだ決めて
  /// いない人の判断（いなければ null）.
  static PublicDemoPendingDecision? rateOfferDecisionFor(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final offer = aggregate.newContractOfferFor(engineerId);
    if (offer == null) return null;
    final name = _nameOf(aggregate, engineerId);
    final project = proposedProjectTitle(aggregate, engineerId);
    return PublicDemoPendingDecision(
      id: 'rate-offer-$engineerId',
      kind: PublicDemoDecisionKind.rateOffer,
      title: '$nameの単価を決める',
      detail:
          '客先面談に合格${project == null ? '' : '・$project'}。'
          '提示単価${publicDemoManYen(offer.offeredRate)}/月'
          '${_rangeSuffixOf(aggregate, offer.projectId)}',
      costLabel: '交渉は行動1',
      importance: 9,
      engineerId: engineerId,
      personId: engineerId,
      projectId: offer.projectId,
      buttonLabel: '単価を決める',
    );
  }

  /// 単価交渉（Owner決定 2026-12-18）: 「提示単価のまま受ける／単価を交渉
  /// する」の2択.
  static PublicDemoDecisionSpec rateOfferSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final offer = aggregate.newContractOfferFor(id)!;
    final project = proposedProjectTitle(aggregate, id);
    // ポジションと単価を並べる（2026-12-20）.
    final range = projectById(
      aggregate,
      offer.projectId,
    )?.project.settlementRange;
    final offered = PublicDemoPosition.lineFor(
      offer.offeredRate,
      position: offer.tier,
      range: range,
    );
    final raised = PublicDemoPosition.lineFor(
      offer.raisedRate,
      position: offer.tier,
      range: range,
    );
    final engineerPosition = PublicDemoEngineerPosition.forEngineer(
      state: aggregate.state,
      workflow: aggregate.workflow,
      engineerId: id,
    );
    final gapNote = engineerPosition == null
        ? ''
        : '（${PublicDemoPositionRules.noteFor(engineerPosition, offer.tier)}）';
    final chance = PublicDemoChance.ofPercent(offer.chance);
    final breakdown = aggregate.rateBreakdownOf(
      offer.projectId,
      engineerId: id,
    );
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameの単価をどうするか',
      situation:
          '客先面談に合格${project == null ? '' : '：$project'}。'
          '提示は$offered$gapNote'
          '${range == null ? '' : '\n受取の目安: ${PublicDemoSettlement.scenarioLine(offer.offeredRate, range)}'}'
          '${breakdown == null ? '' : '\n内訳：$breakdown'}',
      hiyoriOpinion: switch (chance) {
        PublicDemoChance.high => '話が通りやすい相手です。交渉してみましょう。',
        PublicDemoChance.medium => '五分五分です。関係を大事にするなら、そのまま受けましょう。',
        PublicDemoChance.low => '通りにくそうです。このまま受けましょう。',
      },
      salesOpinion: '単価+5万円/月は、1年で60万円の差です。',
      salesVoiceName: _voice(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'accept',
          label: '提示単価のまま受ける（$offered）',
          cost: 'なし',
          outcome: '$offeredで受注。客先との関係はそのまま',
          ifDeclined: '単価を交渉する',
          pass: true,
          warning: publicDemoDeficitWarning(
            monthlyRate: offer.offeredRate,
            laborCost: PublicDemoFrameDisplay.laborCostOf(aggregate, id),
          ),
        ),
        PublicDemoDecisionOption(
          id: 'negotiate',
          label: '単価を交渉する',
          cost: '行動1',
          outcome:
              '通れば$raisedで受注。だめなら$offeredのままで、'
              '客先との関係が少し下がる（−${PublicDemoRateNegotiation.newContractFailRelationPenalty}。'
              '会社の信頼度・担当者との関係は下がらない）',
          chance: chance,
          chanceNote: '${offer.chance}%',
          chanceReason: offer.reason,
          ifDeclined: '単価は上がらないが、関係は下がらない',
          disabledReason: offer.blockReason,
          warning: publicDemoDeficitWarning(
            monthlyRate: offer.raisedRate,
            laborCost: PublicDemoFrameDisplay.laborCostOf(aggregate, id),
          ),
        ),
      ],
    );
  }

  /// 単価交渉（Owner決定 2026-12-18）: 2択の結果で受注を決め、稼働まで進める.
  static PublicDemoDecisionResult decideRateOffer(
    PublicDemoAggregate aggregate,
    String engineerId, {
    required bool negotiate,
  }) {
    final offer = aggregate.newContractOfferFor(engineerId);
    if (offer == null) return PublicDemoDecisionResult(aggregate);
    final decided = negotiate
        ? aggregate.negotiateNewContractRate(engineerId)
        : aggregate.acceptNewContractOffer(engineerId);
    if (identical(decided, aggregate)) {
      return PublicDemoDecisionResult(aggregate);
    }
    final result = completeOrder(decided, engineerId);
    final outcome = result.outcome;
    if (!negotiate || outcome == null) return result;
    final won = decided.clientBook.isRateNegotiated(
      engineerId,
      offer.projectId,
    );
    return PublicDemoDecisionResult(
      result.aggregate,
      result.followUp,
      PublicDemoDecisionOutcome(
        success: true,
        title: won ? '交渉成立！受注' : '交渉は通らず。受注',
        line: won ? outcome.line : '${outcome.line}。単価は上がらず、客先との関係が少し下がった',
        personId: engineerId,
        detail: outcome.detail,
      ),
    );
  }

  /// 落ちた理由（1行）と、同じ月にもう1件へ出し直せるか.
  /// 客先の結果を受ける前に出す1行（テストプレイ 2026-12-24 夜: 合格率が
  /// 結果のあとで初めて出ていた）. 客先の判定と同じ合格率と、不安材料.
  static String? clientOutlookLine(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final rate = _clientPassRate(aggregate, engineerId);
    if (rate == null) return null;
    final risk = aggregate.proposedOfferFitFor(engineerId)?.riskLine;
    // 88%でも100回に12回は見送り。「ほぼ受かる」と読めないように、外れる
    // 回数も並べて出す.
    return '客先の合格率 $rate%（見送りも100回中${100 - rate}回）'
        '${risk == null ? '' : '\n$risk'}';
  }

  /// 客先面談の結果を決める合格率（%。判定と同じ進行）.
  static int? _clientPassRate(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final plan = aggregate.interviewPlanFor(
      engineerId,
      partner: false,
      attended: false,
    );
    return plan?.play(plan.autoMoves).effectiveRate;
  }

  /// 見送りになったとき、判定の理由の先頭に出す1行. 見込みが高めだった
  /// 見送り（[PublicDemoChance.high]）は、外れる回数に入ったと分かるように書く.
  static String? clientMissLine(int? rate) {
    if (rate == null ||
        PublicDemoChance.ofPercent(rate) != PublicDemoChance.high) {
      return null;
    }
    return '合格率$rate%でも100回に${100 - rate}回は見送り。今回はその${100 - rate}回に入った';
  }

  static String failureLine(
    PublicDemoAggregate after,
    String engineerId,
    PublicDemoOfferFit? fit, {
    String? reason,
  }) {
    reason ??= fit?.failureReason ?? '見送られた';
    final retry =
        after.state.salesRemaining > 0 &&
        after
            .projectCandidatesForMonth(after.state.month)
            .any((p) => after.proposalBlockReason(engineerId, p.id) == null);
    return retry ? '$reason。今月もう1件に提案し直せる' : '$reason。来月また提案できる';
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
    // 社員パラメータ（2026-12-16）: 受注の結果に「何が効いたか」を1行出す.
    final keyFactor = aggregate.interviewKeyFactorLineFor(
      engineerId,
      passed: true,
    );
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
            ? '${project ?? '案件'}で今月から稼働${rate == null ? '' : '（単価${publicDemoManYen(rate)}/月）'}'
            : '${project ?? '案件'}で来月から稼働',
        personId: engineerId,
        // 稼働開始月の理由も添える.
        detail: [
          PublicDemoContract.workStartReason(aggregate.state.month),
          ?keyFactor,
        ].join('\n'),
      ),
    );
  }

  static PublicDemoDecisionResult _preEntry(
    PublicDemoAggregate aggregate,
    String applicantId,
    String projectId,
  ) {
    var current = aggregate.selectPreEntryProject(applicantId, projectId);
    final chosen = current.workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (chosen?.preEntryProjectId != projectId) {
      return PublicDemoDecisionResult(aggregate);
    }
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
    final offer = current.preEntryOfferFor(applicantId, projectId);
    final orderLine = current.preEntryOrderLine(applicantId);
    final title = projectById(current, projectId)?.title ?? '案件';
    return PublicDemoDecisionResult(
      current,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: success,
        title: success ? '受注！' : '書類選考で見送り',
        line: success
            ? '${publicDemoMonthLabel(current.state.month + 1)}の入社月から'
                  '「$title」で稼働します'
            : '「$title」は見送り。入社してから営業します',
        personId: applicantId,
        // 決まった取引先・案件・単価（Owner決定 2026-12-27）と、粗利・赤字.
        detail: success && offer != null
            ? [
                ?orderLine,
                preEntryMoneyLine(offer),
                ?publicDemoDeficitWarning(
                  monthlyRate: offer.monthlyRate,
                  laborCost: offer.laborCost,
                ),
              ].join('\n')
            : null,
        needsSheet: success,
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
        line: offered
            ? '${assignmentTitle(aggregate, assignment)}で続けます'
            : '別の案件を探せます',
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
}
