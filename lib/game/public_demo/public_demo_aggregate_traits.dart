part of 'public_demo_aggregate.dart';

/// 社員パラメータと配置転換（Owner決定 2026-12-16）.
///
/// - パラメータ11種は最初は「？」。採用面接・面談同席・参画1か月・1on1・
///   問題が起きたときに、少しずつ分かる（全部が見えることはない）.
/// - 分かった値は高／中／低の帯と一言で見せる（数字は出さない）.
/// - 配置転換はエンジニア→営業のみ。給与はそのまま、営業担当として行動+2.
extension PublicDemoEmployeeTraitCommands on PublicDemoAggregate {
  /// [engineerId] の元のパラメータ（採用のときに決まっていた値。育成の
  /// 成長ポイントを足す前）.
  PublicDemoEmployeeTraits baseTraitsOf(String engineerId) {
    final applicant = workflow.applicants
        .where((a) => a.id == engineerId)
        .firstOrNull;
    final generated = PublicDemoEmployeeTraits.of(
      runSeed: runSeed,
      engineerId: engineerId,
      interviewScore: applicant?.interviewScore,
    );
    // 社員エディット（2026-12-18）: 自分で決めた能力が元の能力になる.
    return management.editor.of(engineerId)?.abilities == null
        ? generated
        : generated.withAuthored(management.editor.of(engineerId)!.abilities!);
  }

  /// [engineerId] のパラメータ（真の値。画面には分かった分だけ出す）。
  /// 育成とエピソード（2026-12-18）: 元の帯に、特訓・出来事・教育で貯めた
  /// 成長ポイントを足した「今の帯」.
  PublicDemoEmployeeTraits traitsOf(String engineerId) => baseTraitsOf(
    engineerId,
  ).grown(management.nurture.growth[engineerId]);

  /// [engineerId] について分かったこと.
  PublicDemoTraitKnowledge traitKnowledgeOf(String engineerId) =>
      management.knowledgeOf(engineerId);

  /// 案件面談の見込みに渡す、[engineerId] のパラメータと今の状態.
  PublicDemoInterviewTraitInput interviewTraitsFor(
    String engineerId,
    String projectId,
  ) {
    final traits = traitsOf(engineerId);
    final category = PublicDemoProjectCategory.ofProjectId(projectId);
    final satisfaction = PublicDemoSatisfaction.byEngineerId(
      state: state,
      workflow: workflow,
    )[engineerId];
    return PublicDemoInterviewTraitInput(
      tech: traits.bandOf(category.trait),
      sociability: traits.bandOf(PublicDemoTrait.sociability),
      lowSatisfaction:
          satisfaction != null &&
          satisfaction < PublicDemoInterviewFactors.lowSatisfactionThreshold,
      attendanceIssue: management.attendanceIssueAffects(
        engineerId,
        state.month,
      ),
      orgBonus: PublicDemoOrgEffects.interviewBonusFor(
        state,
        workflow,
        engineerId,
      ),
    );
  }

  /// 結果で開示する「何が効いたか」（帳簿の案件でなければ null）.
  String? interviewKeyFactorLineFor(String engineerId, {required bool passed}) {
    final projectId =
        workflow.matchingProposalFor(engineerId)?.projectId ??
        workflow.engineers
            .where((e) => e.id == engineerId)
            .firstOrNull
            ?.genuineInterviewProjectId;
    if (projectId == null) return null;
    return offerFitFor(
      engineerId,
      projectId,
    )?.keyFactorLine(passed: passed, repName: salesStaffName);
  }

  /// 今動いている営業の人の名前（雇った営業担当か、配置転換した社員）.
  String get salesStaffName {
    final transferId = management.activeTransferIdIn(state.month);
    if (transferId != null) return _engineerName(transferId);
    return salesRepName;
  }

  /// 営業へ配置転換した社員（去った人を除く）の名前。いなければ null.
  String? get transferredSalesName {
    for (final id in management.salesTransfers.keys) {
      if (management.departures.any((d) => d.engineerId == id)) continue;
      return _engineerName(id);
    }
    return null;
  }

  PublicDemoAggregate _withKnowledge(
    String engineerId,
    Iterable<PublicDemoTrait> traits,
    PublicDemoTraitClarity clarity, {
    bool feelings = false,
  }) => _copyWith(
    state: state.withManagement(
      management.withKnowledge(
        engineerId,
        (known) => known.reveal(traits, clarity, feelings: feelings),
      ),
    ),
  );

  /// 採用面接: 技術力の一部（得意な言語の分野）と社交性がうっすら分かる.
  PublicDemoAggregate _revealOnRecruitmentInterview(String applicantId) {
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return this;
    final language = _runtimeForJoined(applicant, runSeed).primaryLanguage;
    return _withKnowledge(applicantId, [
      PublicDemoProjectCategory.ofLanguage(language).trait,
      PublicDemoTrait.sociability,
    ], PublicDemoTraitClarity.faint);
  }

  /// 面談同席（上位会社面談）: 社交性と提案力が分かる.
  PublicDemoAggregate _revealOnAttendance(String engineerId) => _withKnowledge(
    engineerId,
    const [PublicDemoTrait.sociability, PublicDemoTrait.proposal],
    PublicDemoTraitClarity.clear,
  );

  /// 1on1: 忍耐力・向上心・本音（エンジニアが嫌かどうか）が分かる.
  PublicDemoAggregate _revealOnOneOnOne(String engineerId) => _withKnowledge(
    engineerId,
    const [PublicDemoTrait.patience, PublicDemoTrait.ambition],
    PublicDemoTraitClarity.clear,
    feelings: true,
  );

  // -------------------------------------------------------------------------
  // 月末: 参画1か月で技術力、問題が起きたら健康・勤怠・素行、
  // 営業1か月で交渉力が分かる
  // -------------------------------------------------------------------------

  /// 健康・勤怠・素行の問題が起きる確率（%）。帯ごと.
  static int problemChance(PublicDemoTrait trait, PublicDemoTraitBand band) =>
      switch ((trait, band)) {
        (PublicDemoTrait.attendance, PublicDemoTraitBand.low) => 10,
        (PublicDemoTrait.attendance, PublicDemoTraitBand.medium) => 2,
        (PublicDemoTrait.health, PublicDemoTraitBand.low) => 6,
        (PublicDemoTrait.conduct, PublicDemoTraitBand.low) => 6,
        _ => 0,
      };

  /// [before] は締める前の集約（その月に稼働した人・案件を読む）.
  PublicDemoAggregate _afterTraitClose({
    required PublicDemoAggregate before,
    required int closedMonth,
  }) {
    if (state.financialStatus.isTerminal) return this;
    var m = management;
    final events = <PublicDemoManagementEvent>[];
    final onRoster = {for (final e in workflow.engineers) e.id};
    String nameOf(String id) => _engineerName(id);

    // 参画1か月: その案件の種類の技術力.
    final billed = before.workflow.assignedEngineerIds(month: closedMonth);
    for (final id in billed) {
      if (!onRoster.contains(id)) continue;
      final assignment = before.workflow.assignments
          .where((a) => a.engineerId == id)
          .firstOrNull;
      final category = PublicDemoProjectCategory.ofProjectId(
        assignment?.projectId ??
            before.workflow.engineers
                .where((e) => e.id == id)
                .firstOrNull
                ?.genuineInterviewProjectId,
      );
      if (m.knowledgeOf(id).knowsClearly(category.trait)) continue;
      m = m.withKnowledge(
        id,
        (known) => known.reveal([category.trait], PublicDemoTraitClarity.clear),
      );
      final band = traitsOf(id).bandOf(category.trait);
      events.add(
        PublicDemoManagementEvent(
          month: closedMonth,
          kind: PublicDemoManagementEventKind.traitRevealed,
          engineerId: id,
          text:
              '${nameOf(id)}の${category.trait.label}の技術力が分かった'
              '（${band.label}：${PublicDemoTraitWords.phrase(category.trait, band)}）',
        ),
      );
    }

    // 体調不良の出来事: 健康が分かる.
    final event = PublicDemoRandomEvent.enabled
        ? m.randomEventFor(closedMonth)
        : null;
    final sickId = event?.kind == PublicDemoRandomEventKind.illness
        ? event?.targetId
        : null;
    if (sickId != null && onRoster.contains(sickId)) {
      m = m.withKnowledge(
        sickId,
        (known) => known.reveal([
          PublicDemoTrait.health,
        ], PublicDemoTraitClarity.clear),
      );
    }

    // 健康・勤怠・素行の問題（低い人ほど起きやすい）.
    if (closedMonth >= PublicDemoSatisfaction.firstEffectiveMonth &&
        closedMonth < state.runEndMonth) {
      final attendanceIssues = {...m.attendanceIssueMonths};
      for (final id in onRoster) {
        final traits = traitsOf(id);
        for (final trait in const [
          PublicDemoTrait.attendance,
          PublicDemoTrait.health,
          PublicDemoTrait.conduct,
        ]) {
          if (trait == PublicDemoTrait.health && id == sickId) continue;
          final chance = problemChance(trait, traits.bandOf(trait));
          if (chance <= 0) continue;
          final roll = PublicDemoRng.random(
            runSeed: runSeed,
            month: closedMonth,
            namespace: PublicDemoRngNamespace.employeeTraits,
            identifier: 'problem:$id:${trait.name}',
          ).nextInt(100);
          if (roll >= chance) continue;
          m = m.withKnowledge(
            id,
            (known) => known.reveal([trait], PublicDemoTraitClarity.clear),
          );
          if (trait == PublicDemoTrait.attendance) {
            attendanceIssues[id] = closedMonth;
          }
          events.add(
            PublicDemoManagementEvent(
              month: closedMonth,
              kind: PublicDemoManagementEventKind.employeeProblem,
              engineerId: id,
              text: switch (trait) {
                PublicDemoTrait.attendance =>
                  '${nameOf(id)}の遅刻・欠勤が続いた（来月の面談に響く）',
                PublicDemoTrait.health => '${nameOf(id)}が体調を崩して数日休んだ',
                _ => '${nameOf(id)}の言葉づかいに、取引先から注意があった',
              },
            ),
          );
        }
      }
      m = m.copyWith(attendanceIssueMonths: attendanceIssues);
    }

    // 営業として1か月動いた: 交渉力が分かる.
    for (final entry in m.salesTransfers.entries) {
      if (entry.value + 1 != closedMonth || !onRoster.contains(entry.key)) {
        continue;
      }
      m = m.withKnowledge(
        entry.key,
        (known) => known.reveal([
          PublicDemoTrait.negotiation,
        ], PublicDemoTraitClarity.clear),
      );
      final band = traitsOf(entry.key).bandOf(PublicDemoTrait.negotiation);
      events.add(
        PublicDemoManagementEvent(
          month: closedMonth,
          kind: PublicDemoManagementEventKind.traitRevealed,
          engineerId: entry.key,
          text:
              '${nameOf(entry.key)}の交渉力が分かった'
              '（${band.label}：${PublicDemoTraitWords.phrase(PublicDemoTrait.negotiation, band)}）',
        ),
      );
    }

    if (identical(m, management) && events.isEmpty) return this;
    return _copyWith(
      state: state.withManagement(m.copyWith(events: [...m.events, ...events])),
    );
  }

  // -------------------------------------------------------------------------
  // 配置転換（エンジニア→営業のみ）
  // -------------------------------------------------------------------------

  /// 配置転換を勧められるか: 本人がエンジニアを嫌がっている（1on1で
  /// 分かった）か、技術力が伸び悩み（低いと分かった）社交性が高く
  /// （分かった）交渉力が高い.
  bool salesTransferSuggested(String engineerId) {
    final traits = traitsOf(engineerId);
    final known = traitKnowledgeOf(engineerId);
    if (known.knowsFeelings && traits.dislikesEngineering) return true;
    final stagnant = PublicDemoTrait.values.any(
      (trait) =>
          trait.isTech &&
          known.knowsClearly(trait) &&
          traits.bandOf(trait) == PublicDemoTraitBand.low,
    );
    return stagnant &&
        known.clarityOf(PublicDemoTrait.sociability) != null &&
        traits.bandOf(PublicDemoTrait.sociability) ==
            PublicDemoTraitBand.high &&
        traits.bandOf(PublicDemoTrait.negotiation) == PublicDemoTraitBand.high;
  }

  /// 配置転換できない理由（できるなら null）.
  String? salesTransferBlockReason(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return 'この社員はいない';
    if (management.isTransferredToSales(engineerId)) return 'もう営業として働いている';
    if (!salesTransferSuggested(engineerId)) return '営業に向いているかまだ分からない';
    if (management.salesStaffCount >= PublicDemoSalesTeam.maxStaff) {
      return '営業の人はもういっぱい（${PublicDemoSalesTeam.maxStaff}名まで）';
    }
    if (state.month < PublicDemoSatisfaction.firstEffectiveMonth ||
        state.month >= state.runEndMonth ||
        state.isCloseBlocked) {
      return '今は配置転換できない';
    }
    final busy =
        workflow.assignedEngineerIds(month: state.month).contains(engineerId) ||
        workflow.assignments.any(
          (a) =>
              a.engineerId == engineerId &&
              (a.contractEndMonth ?? state.runEndMonth) >= state.month,
        ) ||
        switch (engineer.stage) {
          PublicDemoSalesStage.introduced ||
          PublicDemoSalesStage.partnerInterviewPassed ||
          PublicDemoSalesStage.clientInterviewPassed ||
          PublicDemoSalesStage.ordered => true,
          _ => false,
        } ||
        management.pendingTeamContract?.memberIds.contains(engineerId) == true ||
        management.staffRequestCommittedIdIn(state.month) == engineerId;
    if (busy) return '案件に参画中は配置転換できない';
    if (state.trainingSelections.containsKey(engineerId)) {
      return '研修中は配置転換できない';
    }
    if (state.salesRemaining <= 0) return '今月の行動は使い切り（来月回復）';
    return null;
  }

  bool canTransferToSales(String engineerId) =>
      salesTransferBlockReason(engineerId) == null;

  /// 本人が営業への転換を望んでいる（本音がエンジニアを嫌がっている）.
  bool wantsSalesTransfer(String engineerId) =>
      traitsOf(engineerId).dislikesEngineering;

  /// 満足度の変化: 望んでいれば上がり、望まなければ大きく下がる.
  static const int wantedTransferDelta = 15;
  static const int unwantedTransferDelta = -35;

  /// エンジニア→営業の配置転換（行動1）。給与はそのまま、翌月から営業担当
  /// として行動+2。望まない転換は満足度が大きく下がり、退職の予兆が出る.
  PublicDemoAggregate transferToSales(String engineerId) {
    if (!canTransferToSales(engineerId)) return this;
    final wanted = wantsSalesTransfer(engineerId);
    final name = _engineerName(engineerId);
    final delta = wanted ? wantedTransferDelta : unwantedTransferDelta;
    var next = management.copyWith(
      salesTransfers: {...management.salesTransfers, engineerId: state.month},
      satisfactionDeltas: {
        ...management.satisfactionDeltas,
        engineerId: management.satisfactionDeltaFor(engineerId) + delta,
      },
    );
    next = next.withEvent(
      PublicDemoManagementEvent(
        month: state.month,
        kind: PublicDemoManagementEventKind.salesTransfer,
        engineerId: engineerId,
        text: wanted
            ? '$nameを営業へ配置転換した（本人の希望。来月から毎月の行動回数+${transferCapacityGain(engineerId)}）'
            : '$nameを営業へ配置転換した（本人は望んでいない。来月から毎月の行動回数+${transferCapacityGain(engineerId)}）',
      ),
    );
    if (!wanted && !next.isWarned(engineerId)) {
      final satisfaction = PublicDemoSatisfaction.byEngineerId(
        state: state.withManagement(next),
        workflow: workflow,
      )[engineerId];
      next = next
          .copyWith(
            warningMonths: {...next.warningMonths, engineerId: state.month},
          )
          .withEvent(
            PublicDemoManagementEvent(
              month: state.month,
              kind: PublicDemoManagementEventKind.departureWarning,
              engineerId: engineerId,
              text:
                  '$nameに退職の予兆（満足度${satisfaction ?? '?'}/100）。'
                  '${PublicDemoSatisfaction.graceMonths}か月以内に${PublicDemoDepartureTerms.keepConditionFor(homeReturn: false)}へ戻さないと退職',
            ),
          );
    }
    return _copyWith(state: state.useSalesSlot().withManagement(next));
  }
}
