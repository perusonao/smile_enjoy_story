part of 'public_demo_aggregate.dart';

/// BP人材（Owner決定 2026-12-18）: 協力会社の人材を自社の取引先の案件へ
/// 提案する. 提案は行動1で、上位会社面談と客先面談をまとめて受ける（社長は
/// 同席しない）. 受注すると翌月から契約の終わりまで働き、終われば契約も
/// 終わる.
extension PublicDemoPartnerCommands on PublicDemoAggregate {
  /// BP人材が開いていない理由（開いていれば null）.
  String? get partnerLockReason => PublicDemoPartnerStaff.unlockReason(
    year: state.year,
    engineerCount: state.engineerCount,
  );

  bool get partnerUnlocked => partnerLockReason == null;

  /// 今月、BPを出せる取引先の案件（直契約のプライム案件は除く）.
  List<String> get partnerProjectIds => clientBook.projectIdsFor(
    state.month,
    runSeed: runSeed,
    log: management.industryNews,
  );

  /// 今月、協力会社から紹介された候補（開いていなければ空）.
  List<PublicDemoPartnerCandidate> get partnerCandidates {
    if (!partnerUnlocked) return const [];
    final languages = <ProgrammingLanguage>[];
    for (final id in partnerProjectIds) {
      final parsed = PublicDemoClientBook.parseId(id);
      if (parsed == null) continue;
      final language = PublicDemoClientBook.languageFor(
        parsed.clientId,
        parsed.kind,
      );
      if (!languages.contains(language)) languages.add(language);
    }
    return PublicDemoPartnerStaff.candidatesFor(
      runSeed: runSeed,
      month: state.month,
      languages: languages,
      partnerPoints: partnerPoints,
    );
  }

  /// 協力会社ごとの信頼度（取引前の会社は入っていない）.
  Map<String, int> get partnerPoints => {
    for (final company in PublicDemoCompanyCatalog.partners)
      if (clientBook.trustPoints.containsKey(company.id))
        company.id: clientBook.pointsOf(company.id),
  };

  PublicDemoPartnerCandidate? partnerCandidate(String candidateId) =>
      partnerCandidates.where((c) => c.id == candidateId).firstOrNull;

  /// 今月 [candidateId] をもう提案したか.
  bool partnerTried(String candidateId) => management.partnerAttempts.any(
    (a) => a.month == state.month && a.candidateId == candidateId,
  );

  /// 今の月に働いているBPの契約.
  List<PublicDemoPartnerContract> get activePartnerContracts =>
      PublicDemoPartnerStaff.activeIn(management, state.month).toList();

  /// 受注して来月から働くBPの契約.
  List<PublicDemoPartnerContract> get upcomingPartnerContracts => [
    for (final contract in management.partnerContracts)
      if (contract.startMonth > state.month) contract,
  ];

  /// [candidateId] を今月提案できない理由（できるなら null）.
  String? partnerBlockReason(String candidateId) {
    if (partnerLockReason case final reason?) return reason;
    if (state.isCloseBlocked) return '今は提案できない';
    if (state.month >= state.runEndMonth) return '最後の月は提案できない';
    if (partnerCandidate(candidateId) == null) return '今月の候補ではない';
    if (partnerTried(candidateId)) return '今月はもう提案した';
    if (state.fiscalYearCompleted || state.salesRemaining <= 0) {
      return '今月の行動は使い切り（来月回復）';
    }
    return null;
  }

  /// BPを [projectId] に出せない理由（出せるなら null）.
  String? partnerProjectBlockReason(String projectId) {
    final parsed = PublicDemoClientBook.parseId(projectId);
    if (parsed == null || parsed.month != state.month) {
      return '今月の案件ではない';
    }
    if (parsed.kind == PublicDemoOfferKind.directPrime) {
      return '直契約にはBPを出せない';
    }
    if (management.partnerAttempts.any(
      (a) => a.month == state.month && a.projectId == projectId && !a.passed,
    )) {
      return '今月はこの案件でBPが見送られた';
    }
    if (seatsLeft(projectId) <= 0) return 'この案件の枠は埋まった';
    final here = clientHeadcount(parsed.clientId);
    if (here.length >= clientCapacity(parsed.clientId)) {
      return 'この会社は今${here.length}人で手いっぱい';
    }
    return null;
  }

  /// [projectId] の単価（BPはその案件の単価のまま出す）.
  int partnerRateFor(String projectId) {
    final parsed = PublicDemoClientBook.parseId(projectId)!;
    return PublicDemoClientBook.rateFor(
      runSeed: runSeed,
      month: parsed.month,
      clientId: parsed.clientId,
      kind: parsed.kind,
    );
  }

  /// [candidate] を [projectId] に出したときの合格見込み（%）.
  int partnerChanceFor(PublicDemoPartnerCandidate candidate, String projectId) {
    final parsed = PublicDemoClientBook.parseId(projectId)!;
    // BP試用（2026-12-18）: また頼みたい会社の人は、見込みが少し上がる.
    final favoriteBonus =
        management.nurture.bpFavorites.contains(candidate.companyName)
        ? PublicDemoBpTrial.favoriteBonus
        : 0;
    final chance = PublicDemoPartnerStaff.chanceFor(
      candidate: candidate,
      clientId: parsed.clientId,
      kind: parsed.kind,
      trust:
          clientBook.trustOf(parsed.clientId) ??
          PublicDemoClientTrust.firstDeal,
      salesRepBonus: PublicDemoSalesRep.proposalBonusIn(
        state,
        month: state.month,
      ),
      officeUpperBandBonus: officeStage.upperBandChanceBonus,
      certTrustBonus: PublicDemoPrivacy.trustBonusIn(management, state.month),
      certUpperBandBonus: PublicDemoPrivacy.upperBandBonusIn(
        management,
        state.month,
      ),
      // 業界ニュース（2026-12-20）: 分野の需要.
      newsChanceBonus: PublicDemoIndustryNews.chanceBonusIn(
        management,
        runSeed,
        state.month,
        PublicDemoClientBook.specialtyFieldFor(parsed.clientId),
      ),
    );
    return (chance + favoriteBonus).clamp(5, 95);
  }

  /// [candidate] の一番よい出し先（見込み×粗利が一番大きい案件）.
  PublicDemoPartnerPlan? bestPartnerPlanFor(
    PublicDemoPartnerCandidate candidate,
  ) {
    PublicDemoPartnerPlan? best;
    for (final projectId in partnerProjectIds) {
      if (partnerProjectBlockReason(projectId) != null) continue;
      final plan = partnerPlanFor(candidate, projectId);
      if (best == null || plan.expectedGross > best.expectedGross) best = plan;
    }
    return best;
  }

  PublicDemoPartnerPlan partnerPlanFor(
    PublicDemoPartnerCandidate candidate,
    String projectId,
  ) {
    final rate = partnerRateFor(projectId);
    final parsed = PublicDemoClientBook.parseId(projectId)!;
    final client = PublicDemoCompanyCatalog.nameOf(parsed.clientId);
    final language = PublicDemoClientBook.languageFor(
      parsed.clientId,
      parsed.kind,
    );
    return PublicDemoPartnerPlan(
      candidate: candidate,
      projectId: projectId,
      clientId: parsed.clientId,
      projectName:
          '$client・${parsed.kind.title}（${PublicDemoClientBook.languageLabel(language)}）',
      requiredYears: parsed.kind.requiredYears,
      rate: rate,
      payment: PublicDemoPartnerStaff.paymentFor(rate, candidate.sharePercent),
      chance: partnerChanceFor(candidate, projectId),
    );
  }

  /// [candidateId] を [projectId] に提案する（行動1）. 上位会社面談と客先
  /// 面談をまとめて受け、受注すれば翌月から働く. 出せなければ `this`.
  PublicDemoAggregate proposePartner(String candidateId, String projectId) {
    if (partnerBlockReason(candidateId) != null ||
        partnerProjectBlockReason(projectId) != null) {
      return this;
    }
    final candidate = partnerCandidate(candidateId)!;
    final plan = partnerPlanFor(candidate, projectId);
    final step = PublicDemoPartnerStaff.stepRateFor(plan.chance);
    final month = state.month;
    final passedPartner = PublicDemoPartnerStaff.rollStep(
      runSeed: runSeed,
      month: month,
      candidateId: candidateId,
      projectId: projectId,
      step: 'partner',
      rate: step,
    );
    final passed =
        passedPartner &&
        PublicDemoPartnerStaff.rollStep(
          runSeed: runSeed,
          month: month,
          candidateId: candidateId,
          projectId: projectId,
          step: 'client',
          rate: step,
        );
    var m = management.copyWith(
      partnerAttempts: [
        ...management.partnerAttempts,
        PublicDemoPartnerAttempt(
          month: month,
          candidateId: candidateId,
          projectId: projectId,
          passed: passed,
        ),
      ],
    );
    final who = '${candidate.name}（${candidate.companyName}）';
    if (passed) {
      final start = month + 1;
      final term = PublicDemoPartnerStaff.termFor(
        runSeed: runSeed,
        startMonth: start,
        candidateId: candidateId,
      );
      final contract = PublicDemoPartnerContract(
        candidateId: candidateId,
        name: candidate.name,
        companyName: candidate.companyName,
        projectId: projectId,
        projectName: plan.projectName,
        clientId: plan.clientId,
        rate: plan.rate,
        payment: plan.payment,
        startMonth: start,
        endMonth: start + term - 1,
      );
      m = m
          .copyWith(partnerContracts: [...m.partnerContracts, contract])
          .withEvent(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.partnerStaff,
              text:
                  'BP：$whoが${plan.projectName}に決まった'
                  '（来月から$termか月・粗利${PublicDemoNumbers.grossMan(plan.rate, plan.payment)}万円/月）',
            ),
          );
    } else {
      m = m.withEvent(
        PublicDemoManagementEvent(
          month: month,
          kind: PublicDemoManagementEventKind.partnerStaff,
          text:
              'BP：$whoは${plan.projectName}の'
              '${passedPartner ? '客先面談' : '上位会社面談'}で見送られた',
        ),
      );
    }
    return _copyWith(state: state.useSalesSlot().withManagement(m));
  }

  /// 締めのあと: 今月の提案を消し、終わった契約を出来事に残す.
  PublicDemoAggregate _afterPartnerClose({required int closedMonth}) {
    final m = management;
    if (m.partnerContracts.isEmpty && m.partnerAttempts.isEmpty) return this;
    var next = m.copyWith(partnerAttempts: const []);
    for (final contract in m.partnerContracts) {
      if (contract.endMonth != closedMonth) continue;
      next = next.withEvent(
        PublicDemoManagementEvent(
          month: closedMonth,
          kind: PublicDemoManagementEventKind.partnerStaff,
          text:
              'BP：${contract.name}（${contract.companyName}）の契約が終わった'
              '（${contract.projectName}）',
        ),
      );
    }
    return _copyWith(state: state.withManagement(next));
  }
}

/// BPの候補を一件に出したときの見通し.
class PublicDemoPartnerPlan {
  const PublicDemoPartnerPlan({
    required this.candidate,
    required this.projectId,
    required this.clientId,
    required this.projectName,
    required this.requiredYears,
    required this.rate,
    required this.payment,
    required this.chance,
  });

  final PublicDemoPartnerCandidate candidate;
  final String projectId;
  final String clientId;
  final String projectName;
  final int requiredYears;
  final int rate;
  final int payment;

  /// 合格見込み（%）.
  final int chance;

  int get gross => rate - payment;

  /// 見込み × 粗利（出し先を選ぶ目安）.
  int get expectedGross => gross * chance;
}
