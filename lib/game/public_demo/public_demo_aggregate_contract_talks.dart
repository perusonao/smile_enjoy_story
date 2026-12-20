part of 'public_demo_aggregate.dart';

/// 撤退・契約終了・相談イベント（Owner決定 2026-12-18）の操作.
///
/// 締めでの処理は [_afterCloseManagement] の中（相談の結果・途中撤退・
/// 延長しない・即日退職・代わりの人）. 数値は [PublicDemoContractTalks].
extension PublicDemoContractTalkCommands on PublicDemoAggregate {
  PublicDemoContractTalks get contractTalks => management.contractTalks;

  PublicDemoAggregate _withTalks(
    PublicDemoContractTalks talks, {
    PublicDemoState? base,
  }) => _copyWith(
    state: (base ?? state).withManagement(
      management.copyWith(contractTalks: talks),
    ),
  );

  /// 今月参画していて、期限のある契約（なければ null）.
  PublicDemoAssignment? workingContractOf(String engineerId) {
    if (!workflow
        .assignedEngineerIds(month: state.month)
        .contains(engineerId)) {
      return null;
    }
    return workflow.assignments
        .where((a) => a.engineerId == engineerId && a.hasContractTerm)
        .firstOrNull;
  }

  // ---- 契約を延長しない ----

  bool isNonRenewal(String engineerId) =>
      contractTalks.nonRenewals.contains(engineerId);

  /// 「契約を延長しない」を選べない理由（選べるなら null）.
  String? nonRenewalBlockReason(String engineerId) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    final contract = workingContractOf(engineerId);
    if (contract == null) return '参画中の契約がない';
    if (contract.contractEndMonth! >= state.runEndMonth) {
      return '最後の月まで続く契約';
    }
    if (_isPendingTeamMember(engineerId)) return 'チーム案件に移る';
    if (contractTalks.withdrawals.contains(engineerId)) return '今月で引き上げる';
    return null;
  }

  /// 契約を延長しない（[on]）／取り消す. 契約の最後の月の締めで終わり、
  /// 待機に戻る. 行動は使わない.
  PublicDemoAggregate setNonRenewal(String engineerId, {required bool on}) {
    final flagged = isNonRenewal(engineerId);
    if (flagged == on) return this;
    if (on && nonRenewalBlockReason(engineerId) != null) return this;
    final talks = contractTalks.copyWith(
      nonRenewals: on
          ? {...contractTalks.nonRenewals, engineerId}
          : ({...contractTalks.nonRenewals}..remove(engineerId)),
    );
    // 最後の月の更新の判断で選んだ答えは、延長しないに置き換える.
    final choices = {...management.renewalChoices};
    var base = state;
    if (on && choices.containsKey(engineerId)) {
      if (choices[engineerId] == PublicDemoRenewalChoice.negotiateRaise) {
        base = state.copyWith(salesUsed: state.salesUsed - 1);
      }
      choices.remove(engineerId);
    }
    return _copyWith(
      state: base.withManagement(
        management.copyWith(contractTalks: talks, renewalChoices: choices),
      ),
    );
  }

  // ---- 途中撤退 ----

  bool isWithdrawing(String engineerId) =>
      contractTalks.withdrawals.contains(engineerId);

  /// 途中で撤退できない理由（できるなら null）.
  String? withdrawalBlockReason(String engineerId) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (state.month >= state.runEndMonth) return '最後の月は撤退しない';
    final contract = workingContractOf(engineerId);
    if (contract == null) return '参画中の契約がない';
    if (contract.contractEndMonth! <= state.month) return '今月末で期限';
    if (_isPendingTeamMember(engineerId)) return 'チーム案件に移る';
    return null;
  }

  /// 今月の締めで現場から引き上げる（[on]）／取り消す. 評判−3、同じ
  /// 取引先の仲間の客先との関係−10、信頼の取引先は顔なじみに.
  PublicDemoAggregate setWithdrawal(String engineerId, {required bool on}) {
    if (isWithdrawing(engineerId) == on) return this;
    if (on && withdrawalBlockReason(engineerId) != null) return this;
    return _withTalks(
      contractTalks.copyWith(
        withdrawals: on
            ? {...contractTalks.withdrawals, engineerId}
            : ({...contractTalks.withdrawals}..remove(engineerId)),
        nonRenewals: on
            ? ({...contractTalks.nonRenewals}..remove(engineerId))
            : null,
      ),
    );
  }

  // ---- 相談 ----

  /// 今月来ていて、まだ答えていない相談.
  List<PublicDemoConsultation> get openConsultations => [
    for (final c in contractTalks.consultations)
      if (c.month == state.month &&
          !c.answered &&
          workflow.engineers.any((e) => e.id == c.engineerId))
        c,
  ];

  PublicDemoConsultation? consultationOf(String engineerId) =>
      contractTalks.consultationIn(engineerId, state.month);

  bool _canAnswer(PublicDemoConsultation? c) =>
      c != null &&
      !c.answered &&
      !state.isCloseBlocked &&
      workflow.engineers.any((e) => e.id == c.engineerId);

  /// 話を聞く（行動1）. 理由が分かる.
  PublicDemoAggregate listenToConsultation(String engineerId) {
    final c = consultationOf(engineerId);
    // ひよりの成長（マネージャーへ・3段階から）: 話を聞くのに行動を使わない.
    final freeListen = PublicDemoHiyoriRules.freeListenIn(
      management.journey.hiyori,
      state.month,
    );
    if (!_canAnswer(c) ||
        c!.heard ||
        (state.salesRemaining <= 0 && !freeListen)) {
      return this;
    }
    final next = _withTalks(
      contractTalks.withConsultation(c.copyWith(heard: true)),
      base: freeListen ? state : state.useSalesSlot(),
    );
    return next._copyWith(
      state: next.state.withManagement(
        next.management.withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.consultation,
            engineerId: engineerId,
            text: '${_engineerName(engineerId)}の話を聞いた：${c.reason.label}',
          ),
        ),
      ),
    );
  }

  /// 引き留めの手を打てない理由（打てるなら null）.
  String? remedyBlockReason(
    String engineerId,
    PublicDemoRetentionRemedy remedy,
  ) {
    final c = consultationOf(engineerId);
    if (!_canAnswer(c)) return 'もう答えた';
    if (!c!.heard) return '先に話を聞く';
    switch (remedy) {
      case PublicDemoRetentionRemedy.reassign:
        final contract = workingContractOf(engineerId);
        if (contract == null) return '参画中の現場がない';
        if (state.month >= state.runEndMonth) return '最後の月は変えられない';
        if (_isPendingTeamMember(engineerId)) return 'チーム案件に移る';
        return null;
      case PublicDemoRetentionRemedy.training:
        if (!publicDemoCanAfford(
          state.cash,
          PublicDemoContractTalks.trainingCost,
        )) {
          return publicDemoShortCashReason(
            PublicDemoContractTalks.trainingCost,
          );
        }
        return null;
      case PublicDemoRetentionRemedy.raise:
        if (contractTalks.raises.containsKey(engineerId)) {
          return 'もう昇給した';
        }
        return null;
    }
  }

  /// 引き留めの手を打つ（話を聞いたあと）. 現場を変える＝今月の締めで
  /// 契約を終えて待機に戻す、研修＝5万円、昇給＝翌月から月2万円.
  PublicDemoAggregate retainWith(
    String engineerId,
    PublicDemoRetentionRemedy remedy,
  ) {
    if (remedyBlockReason(engineerId, remedy) != null) return this;
    final c = consultationOf(engineerId)!;
    var talks = contractTalks.withConsultation(c.copyWith(remedy: remedy));
    var base = state;
    switch (remedy) {
      case PublicDemoRetentionRemedy.reassign:
        talks = talks.copyWith(
          nonRenewals: {...talks.nonRenewals}..remove(engineerId),
        );
      case PublicDemoRetentionRemedy.training:
        const cost = PublicDemoContractTalks.trainingCost;
        base = state
            .copyWith(cash: state.cash - cost)
            .recordTrainingSpend(cost);
      case PublicDemoRetentionRemedy.raise:
        talks = talks.copyWith(
          raises: {...talks.raises, engineerId: state.month + 1},
        );
    }
    final next = _withTalks(talks, base: base);
    return next._copyWith(
      state: next.state.withManagement(
        next.management.withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.consultation,
            engineerId: engineerId,
            text: '${_engineerName(engineerId)}を引き留めた（${remedy.label}）',
          ),
        ),
      ),
    );
  }

  /// 相談への答え（そのまま続けるよう伝える／退職を受け入れる／現場から
  /// 引き上げる）. 結果は今月の締めで出る.
  String? responseBlockReason(
    String engineerId,
    PublicDemoConsultationResponse response,
  ) {
    final c = consultationOf(engineerId);
    if (!_canAnswer(c)) return 'もう答えた';
    switch (response) {
      case PublicDemoConsultationResponse.keepGoing:
        return null;
      case PublicDemoConsultationResponse.acceptResignation:
        return c!.kind == PublicDemoConsultationKind.quitCompany
            ? null
            : '退職の相談ではない';
      case PublicDemoConsultationResponse.pullOut:
        if (c!.kind != PublicDemoConsultationKind.leaveSite) {
          return '現場の相談ではない';
        }
        return withdrawalBlockReason(engineerId);
    }
  }

  PublicDemoAggregate respondToConsultation(
    String engineerId,
    PublicDemoConsultationResponse response,
  ) {
    if (responseBlockReason(engineerId, response) != null) return this;
    final c = consultationOf(engineerId)!;
    var talks = contractTalks.withConsultation(c.copyWith(response: response));
    if (response == PublicDemoConsultationResponse.pullOut) {
      talks = talks.copyWith(
        nonRenewals: {...talks.nonRenewals}..remove(engineerId),
      );
    }
    return _withTalks(talks);
  }

  // ---- 代わりの人 ----

  /// 今月、代わりを当てられる空いた現場.
  List<PublicDemoVacancy> get openVacancies => [
    for (final v in contractTalks.vacancies)
      if (v.month == state.month) v,
  ];

  PublicDemoVacancy? vacancyOf(String key) =>
      contractTalks.vacancyIn(key, state.month);

  /// 空いた現場に当てられる待機社員（いちばん力のある人）.
  String? replacementStaffFor(PublicDemoVacancy vacancy) {
    final assignedNow = workflow.assignedEngineerIds(month: state.month);
    final taken = {
      for (final v in openVacancies)
        if (v.staffId != null) v.staffId!,
    };
    String? best;
    var bestCapability = -1;
    for (final engineer in workflow.engineers) {
      final id = engineer.id;
      if (assignedNow.contains(id) ||
          taken.contains(id) ||
          management.isTransferredToSales(id) ||
          state.trainingSelections.containsKey(id) ||
          _isPendingTeamMember(id) ||
          workflow.assignments.any((a) => a.engineerId == id) ||
          workflow.offerCandidates.any(
            (c) => c.engineerId == id && _isLiveOffer(c),
          )) {
        continue;
      }
      final capability = state.runtimeForOrNull(id)?.actualCapability ?? 0;
      if (capability > bestCapability) {
        best = id;
        bestCapability = capability;
      }
    }
    return best;
  }

  bool _isLiveOffer(PublicDemoOfferCandidate candidate) =>
      candidate.stage == PublicDemoOfferCandidateStage.proposed ||
      candidate.stage == PublicDemoOfferCandidateStage.partnerInterviewPassed ||
      candidate.stage == PublicDemoOfferCandidateStage.clientInterviewPassed ||
      candidate.stage == PublicDemoOfferCandidateStage.ordered;

  /// 空いた現場に協力会社が出せる人（BPが開いていて、取引先の案件のとき）.
  PublicDemoPartnerCandidate? replacementPartnerFor(PublicDemoVacancy vacancy) {
    final projectId = vacancy.projectId;
    final parsed = projectId == null
        ? null
        : PublicDemoClientBook.parseId(projectId);
    if (!partnerUnlocked || parsed == null) return null;
    return PublicDemoPartnerStaff.replacementCandidateFor(
      runSeed: runSeed,
      month: state.month,
      key: vacancy.key,
      language: PublicDemoClientBook.languageFor(parsed.clientId, parsed.kind),
    );
  }

  String? vacancyBlockReason(PublicDemoVacancy vacancy) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (state.month >= state.runEndMonth) return '最後の月は当てられない';
    if (vacancy.fill != null) return 'もう当てた';
    if (state.salesRemaining <= 0) return '今月の行動は使い切り（来月回復）';
    return null;
  }

  /// 空いた現場に待機社員を当てる（行動1）. 今月の締めで翌月からの契約に.
  PublicDemoAggregate fillVacancyWithStaff(String key) {
    final vacancy = vacancyOf(key);
    if (vacancy == null || vacancyBlockReason(vacancy) != null) return this;
    final staff = replacementStaffFor(vacancy);
    if (staff == null) return this;
    return _fillVacancy(vacancy, 'staff:$staff', _engineerName(staff));
  }

  /// 空いた現場にBPを当てる（行動1）.
  PublicDemoAggregate fillVacancyWithPartner(String key) {
    final vacancy = vacancyOf(key);
    if (vacancy == null || vacancyBlockReason(vacancy) != null) return this;
    final partner = replacementPartnerFor(vacancy);
    if (partner == null) return this;
    return _fillVacancy(vacancy, 'partner:${partner.id}', partner.name);
  }

  PublicDemoAggregate _fillVacancy(
    PublicDemoVacancy vacancy,
    String fill,
    String name,
  ) {
    final next = _withTalks(
      contractTalks.withVacancy(vacancy.withFill(fill)),
      base: state.useSalesSlot(),
    );
    return next._copyWith(
      state: next.state.withManagement(
        next.management.withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.vacancy,
            text: '${vacancy.projectName}の穴に$nameを当てる（来月から）',
          ),
        ),
      ),
    );
  }

  // ---- 締め ----

  /// 締めの終わりに: 来月の相談を出し、今月の相談・撤退・空いた現場を
  /// 片付ける. `this` は締める前、[nextState]・[nextWorkflow] は締めたあと.
  PublicDemoContractTalks _closeContractTalks({
    required PublicDemoContractTalks talks,
    required int month,
    required bool yearEnd,
    required Map<String, int> strain,
    required Set<String> departedIds,
    required List<PublicDemoVacancy> newVacancies,
    required PublicDemoState nextState,
    required PublicDemoWorkflowState nextWorkflow,
    required PublicDemoPendingTeamContract? pending,
    required List<PublicDemoManagementEvent> events,
  }) {
    final next = month + 1;
    final consultations = <PublicDemoConsultation>[
      for (final c in talks.consultations)
        if (c.month > month && !departedIds.contains(c.engineerId)) c,
    ];
    final lastConsult = {...talks.lastConsultMonths};
    if (!yearEnd && next < state.runEndMonth) {
      final satisfaction = PublicDemoSatisfaction.byEngineerId(
        state: nextState,
        workflow: nextWorkflow,
      );
      final assignedNext = nextWorkflow.assignedEngineerIds(month: next);
      for (final engineer in nextWorkflow.engineers) {
        final id = engineer.id;
        final sat = satisfaction[id] ?? 50;
        final last = lastConsult[id];
        if (consultations.any((c) => c.engineerId == id) ||
            (last != null &&
                next - last < PublicDemoContractTalks.consultCooldownMonths) ||
            (pending?.memberIds.contains(id) ?? false)) {
          continue;
        }
        final site = assignedNext.contains(id)
            ? nextWorkflow.assignments
                  .where((a) => a.engineerId == id && a.hasContractTerm)
                  .firstOrNull
            : null;
        final siteReason = site == null
            ? null
            : _siteMismatchOf(id, site, nextState, nextWorkflow, month);
        PublicDemoConsultationKind? kind;
        PublicDemoConsultationReason? reason;
        if (sat < PublicDemoContractTalks.quitConsultThreshold &&
            PublicDemoContractTalks.rollConsultation(
              runSeed: runSeed,
              month: month,
              engineerId: id,
              kind: PublicDemoConsultationKind.quitCompany,
              chance: PublicDemoContractTalks.quitConsultChance,
            )) {
          kind = PublicDemoConsultationKind.quitCompany;
          reason = _quitReasonOf(
            id,
            site: site,
            siteReason: siteReason,
            nextState: nextState,
            nextWorkflow: nextWorkflow,
            month: month,
          );
        } else if (site != null &&
            siteReason != null &&
            site.contractEndMonth! > next &&
            !talks.nonRenewals.contains(id) &&
            sat < PublicDemoContractTalks.leaveSiteConsultThreshold &&
            PublicDemoContractTalks.rollConsultation(
              runSeed: runSeed,
              month: month,
              engineerId: id,
              kind: PublicDemoConsultationKind.leaveSite,
              chance: PublicDemoContractTalks.leaveSiteConsultChance,
            )) {
          kind = PublicDemoConsultationKind.leaveSite;
          reason = siteReason;
        }
        if (kind == null || reason == null) continue;
        consultations.add(
          PublicDemoConsultation(
            engineerId: id,
            kind: kind,
            reason: reason,
            month: next,
          ),
        );
        lastConsult[id] = next;
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.consultation,
            engineerId: id,
            text: '${engineer.name}から「${kind.label}」と相談があった（来月中に答える）',
          ),
        );
      }
    }
    final stillContracted = {
      for (final a in nextWorkflow.assignments)
        if (a.hasContractTerm && a.contractEndMonth! > month) a.engineerId,
    };
    return talks.copyWith(
      nonRenewals: {
        for (final id in talks.nonRenewals)
          if (stillContracted.contains(id)) id,
      },
      withdrawals: const {},
      consultations: consultations,
      lastConsultMonths: {
        for (final entry in lastConsult.entries)
          if (!departedIds.contains(entry.key)) entry.key: entry.value,
      },
      strainMonths: {
        for (final entry in strain.entries)
          if (!departedIds.contains(entry.key) &&
              month - entry.value < PublicDemoContractTalks.strainMonthsKept)
            entry.key: entry.value,
      },
      raises: {
        for (final entry in talks.raises.entries)
          if (!departedIds.contains(entry.key)) entry.key: entry.value,
      },
      vacancies: [
        for (final v in talks.vacancies)
          if (v.month > month) v,
        ...newVacancies,
      ],
    );
  }

  int _levelOf(PublicDemoState s, String id) {
    final runtime = s.runtimeForOrNull(id);
    return runtime == null
        ? 1
        : PublicDemoEngineerLevel.fromCapability(runtime.actualCapability);
  }

  /// 「現場を抜けたい」の理由（案件が合っていれば null）.
  PublicDemoConsultationReason? _siteMismatchOf(
    String id,
    PublicDemoAssignment site,
    PublicDemoState s,
    PublicDemoWorkflowState w,
    int month,
  ) {
    final projectId = site.projectId;
    if (projectId != null && s.management.clientBook.isPadded(id, projectId)) {
      return PublicDemoConsultationReason.padded;
    }
    if (PublicDemoSatisfaction.isRateSeeker(id)) {
      final salary =
          PublicDemoSatisfaction.salaryWithRaiseOf(
            state: s,
            workflow: w,
            engineerId: id,
            month: month,
          ) ??
          0;
      if ((site.monthlyRate ?? 0) < salary * 2) {
        return PublicDemoConsultationReason.underpaid;
      }
    }
    final tier = site.priceTier;
    if (tier == null) return null;
    final level = _levelOf(s, id);
    // 格が入っているポジションより2段以上上なら、もったいない（2026-12-20）.
    final engineerPosition = PublicDemoEngineerPosition.forEngineer(
      state: s,
      workflow: w,
      engineerId: id,
    );
    if (engineerPosition != null &&
        PublicDemoPositionRules.gap(engineerPosition, tier) >=
            PublicDemoPositionRules.underusedConsultGap) {
      return PublicDemoConsultationReason.underused;
    }
    if (level < tier.requiredLevel) {
      return PublicDemoConsultationReason.skillGap;
    }
    return null;
  }

  /// 「会社を辞めたい」の理由.
  PublicDemoConsultationReason _quitReasonOf(
    String id, {
    required PublicDemoAssignment? site,
    required PublicDemoConsultationReason? siteReason,
    required PublicDemoState nextState,
    required PublicDemoWorkflowState nextWorkflow,
    required int month,
  }) {
    final salary = PublicDemoSatisfaction.salaryWithRaiseOf(
      state: nextState,
      workflow: nextWorkflow,
      engineerId: id,
      month: month + 1,
    );
    final market = PublicDemoSatisfaction.marketSalaryFor(
      _levelOf(nextState, id),
      raisePercent: PublicDemoSatisfaction.expectationRaisePercentFor(
        nextState,
      ),
    );
    if (salary != null &&
        salary < market &&
        !nextState.management.contractTalks.raises.containsKey(id)) {
      return PublicDemoConsultationReason.lowPay;
    }
    if (site != null) {
      return siteReason ?? PublicDemoConsultationReason.burnout;
    }
    if (nextState.management.isTransferredToSales(id)) {
      return PublicDemoConsultationReason.growth;
    }
    return PublicDemoConsultationReason.longWait;
  }
}
