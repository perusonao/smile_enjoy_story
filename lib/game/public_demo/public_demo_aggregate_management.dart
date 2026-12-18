part of 'public_demo_aggregate.dart';

/// 再設計 第2段階「判断の密度」: the management commands and the month-end
/// management step stage 2 adds to [PublicDemoAggregate].
///
/// - 契約期限と更新 ([PublicDemoContract]): [setRenewalChoice], resolved at
///   the contract's last month's close.
/// - 満足度→退職予兆→退職 ([PublicDemoSatisfaction]): moved at every close,
///   [holdOneOnOne] to hold someone back.
/// - 9月リード案件／10月チーム案件 ([PublicDemoTeamProject]):
///   [proposeTeamProject].
/// - 営業担当 ([PublicDemoSalesRep]): 応募者との面接と採用の提示
///   ([interviewSalesApplicant]・[offerSalesApplicant]).
///
/// Every month-end close ([PublicDemoAggregate.closeMay] onward) ends with
/// [_afterClose], which applies the closed month's management facts and
/// leaves the next month ready.
extension PublicDemoManagementCommands on PublicDemoAggregate {
  PublicDemoManagementState get management => state.management;

  /// Current satisfaction of every engineer.
  Map<String, int> get satisfactionByEngineerId =>
      PublicDemoSatisfaction.byEngineerId(state: state, workflow: workflow);

  /// Contracts whose last month is this month (the renewal decisions the
  /// player has to make now).
  List<PublicDemoAssignment> get contractsEndingThisMonth {
    if (state.isCloseBlocked || state.month >= state.runEndMonth) {
      return const [];
    }
    final assigned = workflow.assignedEngineerIds(month: state.month);
    return [
      for (final assignment in workflow.assignments)
        if (assigned.contains(assignment.engineerId) &&
            assignment.contractEndMonth == state.month)
          assignment,
    ];
  }

  /// The renewal choice in effect for [engineerId] this month (the
  /// default is 同条件で更新).
  PublicDemoRenewalChoice renewalChoiceFor(String engineerId) =>
      management.renewalChoices[engineerId] ??
      PublicDemoRenewalChoice.renewSame;

  /// 単価交渉（2026-12-18）: 更新の交渉の成功率に効く、取引先との関係
  /// （初取引・顔なじみ・信頼）と盛り.
  ({PublicDemoClientTrust? trust, int trustBonus, bool padded})
  renewalNegotiationFactorsFor(
    PublicDemoAssignment assignment, {
    PublicDemoClientBook? book,
  }) {
    final clientBook = book ?? management.clientBook;
    final projectId = assignment.projectId;
    final clientId = projectId == null
        ? null
        : PublicDemoClientBook.parseId(projectId)?.clientId ??
              PublicDemoAssignmentPricing.clientIdFor(state, assignment);
    final trust = clientId == null ? null : clientBook.trustOf(clientId);
    return (
      trust: trust,
      trustBonus: PublicDemoRateNegotiation.renewalTrustBonusFor(trust),
      padded:
          projectId != null &&
          clientBook.isPadded(assignment.engineerId, projectId),
    );
  }

  /// 単価交渉（2026-12-18）: 今月末に期限の [assignment] を「単価交渉して
  /// 更新」にしたときの、交渉が通る見込み（%）と理由（判断シートに出す）.
  ({int chance, String reason}) renewalNegotiationOutlookFor(
    PublicDemoAssignment assignment,
  ) {
    final relation = assignment.clientRelation ?? 50;
    final sat = satisfactionByEngineerId[assignment.engineerId] ?? 50;
    final repBonus = PublicDemoSalesRep.negotiationBonusIn(
      state,
      month: state.month,
    );
    final factors = renewalNegotiationFactorsFor(assignment);
    return (
      chance: PublicDemoContract.negotiateChance(
        clientRelation: relation,
        satisfaction: sat,
        salesRepBonus: repBonus,
        trustBonus: factors.trustBonus,
        padded: factors.padded,
      ),
      reason: PublicDemoRateNegotiation.reasonLine(
        trust: factors.trust,
        salesRep: repBonus > 0,
        padded: factors.padded,
        relationLabel: publicDemoRelationLabel(relation),
        satisfaction: sat,
      ),
    );
  }

  /// 単価交渉（2026-12-18）: 「単価交渉して更新」が通ったときの単価.
  int renewalRaisedRateFor(PublicDemoAssignment assignment) =>
      (assignment.monthlyRate ?? 0) + _renewalRaiseFor(assignment);

  /// 単価交渉（2026-12-18）: [assignment] の更新の交渉が通ったときに上がる分
  /// （単価帯の上限+5万円まで。単価のない契約は+5万円）.
  int _renewalRaiseFor(PublicDemoAssignment assignment) {
    final tier = assignment.priceTier;
    final rate = assignment.monthlyRate;
    if (tier == null || rate == null) return PublicDemoContract.negotiatedRaise;
    return PublicDemoRateNegotiation.raiseFor(rate: rate, tier: tier);
  }

  /// 単価交渉（2026-12-18）: 更新の交渉ができない理由（できるなら null）.
  String? renewalNegotiationBlockReason(PublicDemoAssignment assignment) {
    final tier = assignment.priceTier;
    final rate = assignment.monthlyRate;
    if (tier != null &&
        rate != null &&
        !PublicDemoRateNegotiation.hasRoom(rate: rate, tier: tier)) {
      return '単価が上限（${PublicDemoRateNegotiation.ceilingFor(tier) ~/ 10000}万円）';
    }
    return null;
  }

  bool _isPendingTeamMember(String engineerId) =>
      management.pendingTeamContract?.memberIds.contains(engineerId) ?? false;

  /// Records this month's renewal decision for a contract that ends this
  /// month. A no-op for any other engineer, for a member already moving to
  /// an accepted lead/team project, or once the month is closed.
  ///
  /// Owner決定（手番の正本）: 同条件で更新 and 終了 spend no 手番; the +5万円
  /// negotiation (単価交渉) spends one when chosen, and gives it back if the
  /// player switches away from it before the close. Without a 手番 left the
  /// negotiation cannot be chosen.
  PublicDemoAggregate setRenewalChoice(
    String engineerId,
    PublicDemoRenewalChoice choice,
  ) {
    final current = renewalChoiceFor(engineerId);
    if (!contractsEndingThisMonth.any((a) => a.engineerId == engineerId) ||
        _isPendingTeamMember(engineerId) ||
        current == choice &&
            management.renewalChoices.containsKey(engineerId)) {
      return this;
    }
    const negotiate = PublicDemoRenewalChoice.negotiateRaise;
    var slotted = state;
    if (choice == negotiate && current != negotiate) {
      if (state.salesRemaining <= 0) return this;
      // 単価交渉（2026-12-18）: 単価帯の上限+5万円に届いていたら交渉しない.
      final ending = contractsEndingThisMonth
          .where((a) => a.engineerId == engineerId)
          .first;
      if (renewalNegotiationBlockReason(ending) != null) return this;
      slotted = state.useSalesSlot();
    } else if (current == negotiate && choice != negotiate) {
      slotted = state.copyWith(salesUsed: state.salesUsed - 1);
    }
    return _copyWith(
      state: slotted.withManagement(
        management.copyWith(
          renewalChoices: {...management.renewalChoices, engineerId: choice},
        ),
      ),
    );
  }

  /// Holds a 1on1 with [engineerId]: one 手番, satisfaction
  /// [PublicDemoSatisfaction.oneOnOneDelta] at this month's close
  /// ([PublicDemoSatisfaction.repeatedOneOnOneDelta] when they also had one
  /// last month). The way to hold back an engineer under a departure
  /// warning.
  PublicDemoAggregate holdOneOnOne(String engineerId) {
    if (!PublicDemoSatisfaction.canHoldOneOnOne(
      state: state,
      workflow: workflow,
      engineerId: engineerId,
    )) {
      return this;
    }
    final name = _engineerName(engineerId);
    final slotted = state.useSalesSlot();
    return _copyWith(
      state: slotted.withManagement(
        management
            .copyWith(
              oneOnOneMonths: {
                ...management.oneOnOneMonths,
                engineerId: [
                  ...?management.oneOnOneMonths[engineerId],
                  state.month,
                ],
              },
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.oneOnOne,
                engineerId: engineerId,
                text: '$nameと1on1で話した',
              ),
            ),
      ),
      // 社員パラメータ（2026-12-16）: 1on1で忍耐力・向上心・本音が分かる.
    )._revealOnOneOnOne(engineerId);
  }

  /// 再設計 第3段階: the 山場 decision of this month's peak
  /// ([PublicDemoStoryEvent]) — 1月 (引き抜き／創業メンバーの岐路) and 3月
  /// (来期の方針). Records the choice once; an option that spends a 手番
  /// needs one left. 5月・6月・10月 go through their own commands
  /// ([takeFoundingLoan], the recruitment interview, [proposeTeamProject]);
  /// for those this only records that the player passed (option `skip`).
  PublicDemoAggregate chooseStoryOption(
    PublicDemoStoryEventKind kind,
    String optionId,
  ) {
    if (state.isCloseBlocked ||
        state.month != kind.month ||
        management.storyChoices.containsKey(kind.key) ||
        PublicDemoStoryEvent.kindFor(state: state, workflow: workflow) !=
            kind) {
      return this;
    }
    final option = PublicDemoStoryEvent.optionFor(kind, optionId);
    if (option == null) {
      if (optionId != PublicDemoStoryEvent.skipOptionId) return this;
      return _copyWith(
        state: state.withManagement(
          management.copyWith(
            storyChoices: {...management.storyChoices, kind.key: optionId},
          ),
        ),
      );
    }
    if (option.usesTurn && state.salesRemaining <= 0) return this;
    final target = PublicDemoStoryEvent.targetFor(
      kind: kind,
      state: state,
      workflow: workflow,
    );
    final deltas = {...management.satisfactionDeltas};
    if (target != null && option.satisfactionDelta != 0) {
      deltas[target] = (deltas[target] ?? 0) + option.satisfactionDelta;
    }
    final name = target == null ? null : _engineerName(target);
    final next = option.usesTurn ? state.useSalesSlot() : state;
    return _copyWith(
      state: next.withManagement(
        management
            .copyWith(
              satisfactionDeltas: deltas,
              storyChoices: {...management.storyChoices, kind.key: optionId},
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.story,
                engineerId: target,
                text:
                    '${kind.title}：${name == null ? '' : '$name。'}${option.result}',
              ),
            ),
      ),
    );
  }

  /// 再設計 第4段階: this month's random event, still open or already
  /// decided (`null` when the month has none).
  PublicDemoRandomEventInstance? get currentRandomEvent {
    if (state.isCloseBlocked) return null;
    return management.randomEventFor(state.month);
  }

  /// Whether this month's random event still waits for a decision.
  bool get randomEventIsOpen =>
      currentRandomEvent != null &&
      management.randomEventChoiceFor(state.month) == null;

  /// The options of this month's random event.
  List<PublicDemoRandomEventOption> get randomEventOptions {
    final event = currentRandomEvent;
    if (event == null) return const [];
    return [
          for (final option in PublicDemoRandomEvent.optionsFor(
            event: event,
            state: state,
            workflow: workflow,
          ))
            option.id == 'borrow' && state.isFinanciallyRestricted
                ? PublicDemoRandomEventOption(
                    id: option.id,
                    label: option.label,
                    outcome: option.outcome,
                    cost: option.cost,
                    disabledReason: '資金不足の月は借りられない',
                  )
                : option,
        ]
        .map(
          (o) => PublicDemoRandomEvent.scaledOption(
            o,
            PublicDemoRandomEvent.moneyScalePercentFor(state),
          ),
        )
        .toList();
  }

  /// Decides this month's random event. Satisfaction and reputation move
  /// now, money is settled at the close (the extra loan is paid in now),
  /// contract changes happen at the close. A no-op once decided, for an
  /// unknown or disabled option, or when the option needs a 手番 and none
  /// is left.
  PublicDemoAggregate chooseRandomEventOption(String optionId) {
    final event = currentRandomEvent;
    if (event == null || !randomEventIsOpen) return this;
    final option = randomEventOptions
        .where((o) => o.id == optionId)
        .firstOrNull;
    if (option == null || option.disabledReason != null) return this;
    if (option.usesTurn && state.salesRemaining <= 0) return this;
    final success = PublicDemoRandomEvent.rollsSuccess(
      state: state,
      event: event,
      option: option,
    );
    final targetWorking = workflow
        .assignedEngineerIds(month: state.month)
        .contains(event.targetId);
    final effect = PublicDemoRandomEvent.scaledEffect(
      PublicDemoRandomEvent.effectFor(
        event: event,
        optionId: optionId,
        success: success,
        targetWorking: targetWorking,
        misfortune: PublicDemoRandomEvent.misfortuneOf(
          runSeed: state.runSeed,
          event: event,
        ),
      ),
      PublicDemoRandomEvent.moneyScalePercentFor(state),
    );
    var next = option.usesTurn ? state.useSalesSlot() : state;
    var nextWorkflow = workflow;
    var m = management;
    final deltas = {...m.satisfactionDeltas};
    effect.satisfaction.forEach((id, delta) {
      deltas[id] = (deltas[id] ?? 0) + delta;
    });
    m = m
        .copyWith(
          satisfactionDeltas: deltas,
          randomEventChoices: {
            ...m.randomEventChoices,
            '${state.month}': success
                ? optionId
                : '$optionId${PublicDemoRandomEvent.failSuffix}',
          },
        )
        .withEventCash(state.month, effect.cashAtClose);
    if (effect.laterCash != 0 && effect.laterCashMonth != null) {
      m = m.withEventCash(effect.laterCashMonth!, effect.laterCash);
    }
    if (effect.reputation != 0 && PublicDemoReputation.enabled) {
      m = m.copyWith(
        reputationValue: PublicDemoReputation.clamp(
          m.reputation + effect.reputation,
        ),
      );
    }
    if (effect.addsReferral) {
      final archetype = PublicDemoCandidateArchetype.all
          .where((a) => a.key == event.archetypeKey)
          .firstOrNull;
      if (archetype != null && !m.metArchetypes.contains(archetype.key)) {
        nextWorkflow = nextWorkflow.withGeneratedApplicants([
          archetype.toApplicant(),
        ]);
        m = m.copyWith(metArchetypes: [...m.metArchetypes, archetype.key]);
      }
    }
    if (effect.loan > 0) {
      next = next.takeExtraLoan(effect.loan);
    }
    m = m.withEvent(
      PublicDemoManagementEvent(
        month: state.month,
        kind: PublicDemoManagementEventKind.randomEvent,
        engineerId: event.targetId ?? event.clientEngineerId,
        text: '${event.kind.title}：${effect.text}',
      ),
    );
    return _copyWith(state: next.withManagement(m), workflow: nextWorkflow);
  }

  /// 営業担当の応募者と面接する（行動1）. 面接が済むと採用を提示できる.
  PublicDemoAggregate interviewSalesApplicant() {
    final applicant = management.salesApplicant;
    if (applicant == null || applicant.interviewed) return this;
    if (state.isCloseBlocked || state.salesRemaining <= 0) return this;
    return _copyWith(
      state: state.useSalesSlot().withManagement(
        management.copyWith(salesApplicant: applicant.markInterviewed()),
      ),
    );
  }

  /// 営業担当の応募者を見送る（人件費は増えない）.
  PublicDemoAggregate declineSalesApplicant() {
    if (management.salesApplicant == null) return this;
    return _copyWith(
      state: state.withManagement(
        management.copyWith(clearSalesApplicant: true),
      ),
    );
  }

  /// 営業担当の応募者に採用を提示できるか（面接済み・1名まで・オフィスに空き）.
  bool get canOfferSalesApplicant =>
      (management.salesApplicant?.interviewed ?? false) &&
      PublicDemoSalesRep.canHire(state) &&
      !officeIsFull;

  /// 採用を提示して入社を決めてくれる確率（%）. 評判が低いと下がる.
  int get salesOfferChance {
    final low =
        PublicDemoReputation.enabled &&
        management.reputation < PublicDemoReputation.fewerApplicantsBelow;
    return PublicDemoSalesApplicant.baseOfferChance -
        (low ? PublicDemoSalesApplicant.lowReputationPenalty : 0);
  }

  /// 営業担当の応募者に採用を提示する（成功率 [salesOfferChance]）.
  /// 受ければ翌月入社（行動+2、人件費はその月から）. 断られれば応募者はいなくなる.
  PublicDemoAggregate offerSalesApplicant() {
    final applicant = management.salesApplicant;
    if (applicant == null || !canOfferSalesApplicant) return this;
    final accepted = PublicDemoSalesApplicant.accepts(
      runSeed: state.runSeed,
      month: state.month,
      applicantId: applicant.id,
      chance: salesOfferChance,
    );
    final cleared = management.copyWith(clearSalesApplicant: true);
    if (!accepted) {
      return _copyWith(
        state: state.withManagement(
          cleared.withEvent(
            PublicDemoManagementEvent(
              month: state.month,
              kind: PublicDemoManagementEventKind.salesOfferDeclined,
              text: '営業の応募者（${applicant.name}）に入社を断られた',
            ),
          ),
        ),
      );
    }
    return _copyWith(
      state: state.withManagement(
        cleared
            .copyWith(
              salesRepHiredMonth: state.month,
              salesRepName: applicant.name,
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.salesRepHired,
                text: '営業担当（${applicant.name}）の採用が決まった（来月入社）',
              ),
            ),
      ),
    );
  }

  /// 製品版 調整4: 2人目（営業2人目かマネージャー）を雇う。翌月から行動+2.
  PublicDemoAggregate hireSecondStaff(PublicDemoSecondStaffKind kind) {
    if (!PublicDemoSecondStaff.canHire(state) || officeIsFull) return this;
    return _copyWith(
      state: state.withManagement(
        management
            .copyWith(secondStaffKind: kind, secondStaffHiredMonth: state.month)
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.salesRepHired,
                text: '${kind.label}の採用が決まった（来月から行動+2）',
              ),
            ),
      ),
    );
  }

  /// 雇った営業担当の名前（以前のセーブは [PublicDemoSalesRep.candidateName]）.
  String get salesRepName =>
      management.salesRepName ?? PublicDemoSalesRep.candidateName;

  /// 雇った営業担当の顔の絵を決めるID（早川 誠は 'sales-rep'）.
  String get salesRepPersonId =>
      PublicDemoSalesApplicant.personIdFor(salesRepName);

  /// Why [kind] can't be proposed with [memberIds] now (empty = it can).
  List<String> teamProjectBlockers(
    PublicDemoTeamProjectKind kind,
    List<String> memberIds,
  ) => PublicDemoTeamProject.blockersFor(
    state: state,
    workflow: workflow,
    kind: kind,
    memberIds: memberIds,
  );

  /// Proposes a lead/team project with [memberIds] (one 手番). The client
  /// answers at once: accepted → the project starts next month (members on
  /// a contract that ends this month are moved over instead of renewed).
  PublicDemoAggregate proposeTeamProject(
    PublicDemoTeamProjectKind kind,
    List<String> memberIds,
  ) {
    if (teamProjectBlockers(kind, memberIds).isNotEmpty) return this;
    final accepted = PublicDemoTeamProject.rollsAccepted(
      state: state,
      kind: kind,
      memberIds: memberIds,
    );
    final proposalBonus = PublicDemoInterviewFactors.teamProposalBonus([
      for (final id in memberIds) traitsOf(id).bandOf(PublicDemoTrait.proposal),
    ]);
    final keyFactor = accepted && proposalBonus > 0
        ? '・効いたこと：メンバーの提案力'
        : !accepted && proposalBonus < 0
        ? '・響いたこと：メンバーの提案の弱さ'
        : '';
    final slotted = state.useSalesSlot();
    var next = management.copyWith(
      teamProposalMonths: {
        ...management.teamProposalMonths,
        kind.key: [...?management.teamProposalMonths[kind.key], state.month],
      },
    );
    final names = memberIds.map(_engineerName).join('・');
    if (accepted) {
      next = next
          .copyWith(
            wonTeamProjects: [...next.wonTeamProjects, kind],
            pendingTeamContract: PublicDemoPendingTeamContract(
              kind: kind,
              memberIds: List.unmodifiable(memberIds),
              wonMonth: state.month,
              projectName: PublicDemoTeamProject.projectNameFor(kind),
            ),
            renewalChoices: {
              ...next.renewalChoices,
              for (final id in memberIds)
                if (contractsEndingThisMonth.any((a) => a.engineerId == id))
                  id: PublicDemoRenewalChoice.end,
            },
          )
          .withEvent(
            PublicDemoManagementEvent(
              month: state.month,
              kind: PublicDemoManagementEventKind.teamProjectWon,
              text: '${kind.label}を受注（$names、来月から6か月$keyFactor）',
            ),
          );
    } else {
      next = next.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.teamProjectRejected,
          text: '${kind.label}の提案は見送られた（$names$keyFactor）',
        ),
      );
    }
    return _copyWith(state: slotted.withManagement(next));
  }

  /// Extra monthly expense stage 2 adds to a close of [month]: the sales
  /// rep's labor cost once they work here, minus the labor cost of a
  /// founder who already left (their salary sits in the baseline).
  int managementExpenseAdjustmentFor(int month) {
    // 配置転換した社員の給与はもとのまま（雇った営業担当だけ足す）.
    var adjustment = management.hiredSalesRepActiveIn(month)
        ? PublicDemoSalesRep.monthlyLaborCost
        : 0;
    // 製品版 調整4: 2人目（営業2人目／マネージャー）の人件費.
    adjustment += PublicDemoSecondStaff.laborCostIn(state, month);
    // BP人材（2026-12-18）: 協力会社への支払い（その月の締めで払う）.
    adjustment += PublicDemoPartnerStaff.paymentIn(management, month);
    // 第4段階: money the month's random event settles at this close.
    adjustment += management.eventCashFor(month);
    adjustment += officeExpenseAdjustmentFor(month);
    // 福利厚生パッケージ（2026-12-18）: 1人あたりの費用（締めで払う）.
    adjustment += welfareCostFor(month);
    // 帰社日（2026-12-17）: 来た人の交通費・会場費.
    adjustment += _returnDayCashFor(month);
    for (final departure in management.departures) {
      final labor = PublicDemoSalary.laborCostFor(departure.monthlySalary);
      if (departure.wasFounder && departure.month < month) {
        adjustment -= labor;
      }
      // 退職に伴う費用: the month after leaving still costs one month of
      // labor (有給消化と引き継ぎ), so losing someone is never free.
      if (departure.month == month - 1) {
        adjustment += labor;
      }
    }
    return adjustment;
  }

  /// オフィス4段階: what the office adds to a close of [month] over the
  /// baseline's [PublicDemoSalary.otherMonthlyFixedCost] — the difference
  /// in rent after a move, plus the move's own money in the move month
  /// (移転費用 − 戻る敷金).
  int officeExpenseAdjustmentFor(int month) =>
      PublicDemoOffice.rentFor(management, month) -
      PublicDemoSalary.otherMonthlyFixedCost +
      PublicDemoOffice.moveCashFor(management, month);

  String _engineerName(String engineerId) =>
      workflow.engineers
          .where((engineer) => engineer.id == engineerId)
          .firstOrNull
          ?.name ??
      engineerId;

  /// The joined engineer's runtime: an archetype candidate's own traits,
  /// otherwise the seeded applicant's (stage 1).
  PublicDemoEngineerRuntime _runtimeForJoined(
    PublicDemoApplicant applicant,
    int runSeed,
  ) =>
      PublicDemoCandidateArchetype.forApplicantId(applicant.id)?.runtime() ??
      PublicDemoEngineerRuntime.fromApplicant(
        applicant,
        sourceApplicant:
            PublicDemoSeededRecruitmentGenerator.verifiedSourceApplicantFor(
              runSeed: runSeed,
              applicant: applicant,
              salaryPremium: management.salaryPremiums[applicant.id] ?? 0,
            ),
      );

  static bool _salesRepJoinsAfter(PublicDemoManagementState m, int month) =>
      m.salesRepActiveIn(month + 1) && !m.salesRepActiveIn(month);

  PublicDemoManagementEvent _salesRepJoinedEvent(
    PublicDemoManagementState m,
    int month,
  ) {
    final transferId = m.activeTransferIdIn(month + 1);
    return PublicDemoManagementEvent(
      month: month,
      kind: PublicDemoManagementEventKind.salesRepJoined,
      engineerId: transferId,
      text: transferId == null
          ? '営業担当が入社した（今月の行動+${PublicDemoSalesRep.addedSalesCapacity}）'
          : '${_engineerName(transferId)}が営業として動き始めた'
                '（今月の行動+${PublicDemoSalesRep.addedSalesCapacity}）',
    );
  }

  /// プレイ検証の指摘1: April's close runs before [_afterClose] applies
  /// (satisfaction starts in May), so a rep hired in April never added
  /// their 2 actions while their pay was already charged from May. This is
  /// the same "the rep starts working" step, for April's close only.
  PublicDemoAggregate _afterAprilClose(PublicDemoAggregate closed) =>
      _afterBookClose(closed, _afterAprilCloseManagement(closed));

  /// 序盤の選択肢を絞る（2026-12-16）: 毎月の締めのあとに、取引先の帳簿を
  /// 締める（開拓の進み・待機の月数・応募者の辞退）.
  PublicDemoAggregate _afterBookClose(
    PublicDemoAggregate closed,
    PublicDemoAggregate managed,
  ) {
    if (identical(closed, this) || managed.state.financialStatus.isTerminal) {
      return managed;
    }
    return managed
        // 2026-12-17: 面談前の提案は、提案中のまま来月へ持ち越さない.
        ._withdrawUnheardProposals()
        ._closeClientBook(
          closedMonth: state.month,
          assignedInClosedMonth: workflow.assignedEngineerIds(
            month: state.month,
          ),
        )
        ._afterTraitClose(before: this, closedMonth: state.month)
        ._afterPartnerClose(closedMonth: state.month)
        ._withMonthPlan();
  }

  PublicDemoAggregate _afterAprilCloseManagement(PublicDemoAggregate closed) {
    final m = closed.state.management;
    if (identical(closed, this) ||
        closed.state.financialStatus.isTerminal ||
        !_salesRepJoinsAfter(m, state.month)) {
      return closed;
    }
    return PublicDemoAggregate._(
      state: closed.state
          .copyWith(
            salesCapacity:
                closed.state.salesCapacity +
                PublicDemoSalesRep.addedSalesCapacity,
          )
          .withManagement(
            m.copyWith(
              events: [...m.events, _salesRepJoinedEvent(m, state.month)],
            ),
          ),
      workflow: closed.workflow,
    );
  }

  /// The month-end management step. `this` is the aggregate before the
  /// close; [closed] is the close's result. Applies, for the month just
  /// closed: satisfaction changes, client-relation drift, contract
  /// renewals/ends, an accepted lead/team project's start, departure
  /// warnings and departures, and the sales rep's arrival.
  PublicDemoAggregate _afterClose(PublicDemoAggregate closed) =>
      _afterBookClose(
        closed,
        _afterCloseManagement(_withWelfareCost(_withReturnDayCost(closed))),
      );

  PublicDemoAggregate _afterCloseManagement(PublicDemoAggregate closed) {
    final month = state.month;
    if (identical(closed, this) ||
        month < PublicDemoSatisfaction.firstEffectiveMonth ||
        closed.state.financialStatus.isTerminal) {
      return closed;
    }
    // 製品版3モード: 「年度末」はプレイの最後の月. 年の変わり目の3月は
    // 更新・退職などをふつうに進める（体験版は3月=15で今までどおり）.
    final yearEnd = month >= state.runEndMonth;
    var nextState = closed.state;
    var nextWorkflow = closed.workflow;
    var m = nextState.management;
    final events = <PublicDemoManagementEvent>[];
    var rosterChanged = false;

    // 1. Satisfaction: what each engineer did this month.
    final bonusPaid =
        month == 7 &&
        closed.state.summerBonusPaid &&
        (closed.state.summerBonusPaidAmount ?? 0) > 0;
    final deltas = {...m.satisfactionDeltas};
    for (final engineer in workflow.engineers) {
      if (!nextWorkflow.engineers.any((e) => e.id == engineer.id)) continue;
      final change = PublicDemoSatisfaction.monthlyDeltaFor(
        state: state,
        workflow: workflow,
        engineerId: engineer.id,
        month: month,
        summerBonusPaidThisMonth: bonusPaid,
      );
      deltas[engineer.id] = (deltas[engineer.id] ?? 0) + change.delta;
    }
    // スキルシートの「盛り」（2026-12-17）: 盛って参画した人は、経歴と
    // 実力の差に気をもんで、毎月満足度が下がる.
    final paddedWorking = <String>{
      for (final assignment in workflow.assignments)
        if (assignment.projectId != null &&
            m.clientBook.isPadded(
              assignment.engineerId,
              assignment.projectId!,
            ) &&
            workflow
                .assignedEngineerIds(month: month)
                .contains(assignment.engineerId))
          assignment.engineerId,
    };
    for (final id in paddedWorking) {
      if (!nextWorkflow.engineers.any((e) => e.id == id)) continue;
      deltas[id] =
          (deltas[id] ?? 0) -
          PublicDemoSkillSheetPadding.monthlySatisfactionPenalty;
    }
    // 帰社日（2026-12-17）: その月の方針で満足度が動き、パラメータが分かる.
    m = _applyReturnDayClose(
      m,
      deltas,
      events,
      stillHere: (id) => nextWorkflow.engineers.any((e) => e.id == id),
    );
    // A newly joined archetype candidate brings their own morale.
    for (final engineer in nextWorkflow.engineers) {
      if (workflow.engineers.any((e) => e.id == engineer.id)) continue;
      final archetype = PublicDemoCandidateArchetype.forApplicantId(
        engineer.id,
      );
      if (archetype != null) {
        deltas[engineer.id] = archetype.joiningMorale - defaultEmployeeMorale;
      }
    }
    // 第4段階: this month's random event. Left alone → its 「選ばない場合」
    // now; decided → the parts that happen at the close (contracts).
    final randomEvent = PublicDemoRandomEvent.enabled
        ? m.randomEventFor(month)
        : null;
    PublicDemoRandomEventEffect? eventEffect;
    var eventReputation = 0;
    if (randomEvent != null) {
      final choice = m.randomEventChoiceFor(month);
      final optionId = choice?.split(':').first;
      final misfortune = PublicDemoRandomEvent.misfortuneOf(
        runSeed: state.runSeed,
        event: randomEvent,
      );
      final success =
          choice != null && !choice.endsWith(PublicDemoRandomEvent.failSuffix);
      eventEffect = PublicDemoRandomEvent.scaledEffect(
        PublicDemoRandomEvent.effectFor(
          event: randomEvent,
          optionId: optionId,
          success: success,
          targetWorking: workflow
              .assignedEngineerIds(month: month)
              .contains(randomEvent.targetId),
          misfortune: misfortune,
        ),
        PublicDemoRandomEvent.moneyScalePercentFor(state),
      );
      // 残り8件: 取引先の倒産で入らなくなるお金は来月の締めで引く.
      if (!yearEnd && eventEffect.lossAfterClose != 0) {
        m = m.withEventCash(month + 1, eventEffect.lossAfterClose);
      }
      if (choice != null &&
          randomEvent.kind == PublicDemoRandomEventKind.clientBankruptcy) {
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.randomEvent,
            engineerId: randomEvent.clientEngineerId,
            text:
                '${randomEvent.kind.title}：${PublicDemoRandomEvent.bankruptcyCloseText(optionId: optionId, success: success, misfortune: misfortune)}',
          ),
        );
      }
      if (choice == null) {
        eventEffect.satisfaction.forEach((id, delta) {
          if (deltas.containsKey(id) ||
              nextWorkflow.engineers.any((e) => e.id == id)) {
            deltas[id] = (deltas[id] ?? 0) + delta;
          }
        });
        eventReputation = eventEffect.reputation;
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.randomEvent,
            engineerId: randomEvent.targetId ?? randomEvent.clientEngineerId,
            text: '${randomEvent.kind.title}：${eventEffect.text}',
          ),
        );
      }
    }

    m = m.copyWith(satisfactionDeltas: deltas);
    nextState = nextState.withManagement(m);
    var satisfaction = PublicDemoSatisfaction.byEngineerId(
      state: nextState,
      workflow: nextWorkflow,
    );

    // 2. Client relations drift with the engineer's satisfaction; contracts
    //    ending this month are renewed or end.
    final billedIds = workflow.assignedEngineerIds(month: month);
    final relationDeltas = <String, int>{};
    final renewals = <String, int>{};
    final endedIds = <String>{};
    for (final assignment in nextWorkflow.assignments) {
      if (!billedIds.contains(assignment.engineerId) ||
          !assignment.hasContractTerm) {
        continue;
      }
      final sat = satisfaction[assignment.engineerId] ?? 50;
      relationDeltas[assignment.engineerId] =
          PublicDemoContract.monthlyRelationDeltaFor(sat);
      // スキルシートの「盛り」（2026-12-17）: 盛ったことがばれたら、契約は
      // この月で終わり、評判が下がり、取引先との関係は初取引に戻る.
      if (!yearEnd &&
          paddedWorking.contains(assignment.engineerId) &&
          PublicDemoSkillSheetPadding.rollExposure(
            runSeed: state.runSeed,
            month: month,
            engineerId: assignment.engineerId,
          )) {
        endedIds.add(assignment.engineerId);
        eventReputation -= PublicDemoSkillSheetPadding.exposureReputation;
        final clientId = PublicDemoAssignmentPricing.clientIdFor(
          state,
          assignment,
        );
        if (clientId != null && m.clientBook.trustOf(clientId) != null) {
          m = m.copyWith(
            clientBook: m.clientBook.copyWith(
              trust: {
                ...m.clientBook.trust,
                clientId: PublicDemoClientTrust.firstDeal,
              },
            ),
          );
        }
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.paddingExposed,
            engineerId: assignment.engineerId,
            text:
                '${assignment.engineerName}（${assignment.projectName}）: '
                '盛った経歴がばれて、契約は今月で終了',
          ),
        );
        continue;
      }
      if (yearEnd || assignment.contractEndMonth != month) continue;
      final choice =
          m.renewalChoices[assignment.engineerId] ??
          PublicDemoRenewalChoice.renewSame;
      final outcome = PublicDemoContract.resolve(
        runSeed: state.runSeed,
        month: month,
        assignment: assignment.withContractChange(
          clientRelation:
              assignment.clientRelation! +
              relationDeltas[assignment.engineerId]!,
        ),
        choice: choice,
        satisfaction: sat,
        // 社員パラメータ（2026-12-16）: 単価交渉の効きは営業の交渉力で変わる.
        salesRepBonus: PublicDemoSalesRep.negotiationBonusIn(
          state,
          month: month,
        ),
        // 単価交渉（2026-12-18）: 取引先との関係と盛りでも変わる.
        trustBonus: renewalNegotiationFactorsFor(
          assignment,
          book: m.clientBook,
        ).trustBonus,
        padded: renewalNegotiationFactorsFor(
          assignment,
          book: m.clientBook,
        ).padded,
      );
      final name = assignment.engineerName;
      if (outcome.continues) {
        // 単価交渉（2026-12-18）: 上げられるのは単価帯の上限+5万円まで.
        renewals[assignment.engineerId] =
            outcome == PublicDemoRenewalOutcome.raised
            ? _renewalRaiseFor(assignment)
            : 0;
        if (outcome == PublicDemoRenewalOutcome.negotiationFailedButRenewed) {
          relationDeltas[assignment.engineerId] =
              relationDeltas[assignment.engineerId]! -
              PublicDemoContract.failedNegotiationRelationPenalty;
        }
      } else {
        endedIds.add(assignment.engineerId);
      }
      events.add(
        PublicDemoManagementEvent(
          month: month,
          kind: PublicDemoManagementEventKind.renewal,
          engineerId: assignment.engineerId,
          text: '$name（${assignment.projectName}）: ${outcome.label}',
        ),
      );
    }
    // 序盤の選択肢を絞る（2026-12-16）: 契約が更新された取引先は「信頼」に.
    for (final engineerId in renewals.keys) {
      final assignment = nextWorkflow.assignments
          .where((a) => a.engineerId == engineerId)
          .firstOrNull;
      final clientId = assignment == null
          ? null
          : PublicDemoAssignmentPricing.clientIdFor(state, assignment);
      if (clientId != null && m.clientBook.trustOf(clientId) != null) {
        m = m.copyWith(clientBook: m.clientBook.withRenewal(clientId));
      }
    }
    // 第4段階: the random event's contract changes.
    final rateDeltas = <String, int>{};
    if (eventEffect != null && !yearEnd) {
      bool hasContract(String id) => nextWorkflow.assignments.any(
        (a) =>
            a.engineerId == id && a.hasContractTerm && billedIds.contains(id),
      );
      eventEffect.relation.forEach((id, delta) {
        if (hasContract(id)) {
          relationDeltas[id] = (relationDeltas[id] ?? 0) + delta;
        }
      });
      eventEffect.rate.forEach((id, delta) {
        if (hasContract(id) && !endedIds.contains(id)) rateDeltas[id] = delta;
      });
      for (final id in eventEffect.endContract) {
        if (hasContract(id) && !renewals.containsKey(id)) endedIds.add(id);
      }
      eventEffect.extendContract.forEach((id, raise) {
        if (hasContract(id) &&
            !endedIds.contains(id) &&
            !renewals.containsKey(id)) {
          renewals[id] = raise;
        }
      });
    }
    if (relationDeltas.isNotEmpty ||
        renewals.isNotEmpty ||
        endedIds.isNotEmpty ||
        rateDeltas.isNotEmpty) {
      final ended = [
        for (final assignment in nextWorkflow.assignments)
          if (endedIds.contains(assignment.engineerId)) assignment,
      ];
      nextWorkflow = nextWorkflow.applyContractChanges(
        relationDeltas: relationDeltas,
        renewals: renewals,
        endedIds: endedIds,
        rateDeltas: rateDeltas,
      );
      // 契約が終わった人の盛りの印は外す.
      for (final id in endedIds) {
        if (m.clientBook.paddedSkillSheets.containsKey(id)) {
          m = m.copyWith(clientBook: m.clientBook.withPadding(id, null));
        }
        if (m.clientBook.loweredRates.containsKey(id)) {
          m = m.copyWith(clientBook: m.clientBook.withLoweredRate(id, null));
        }
        m = m.copyWith(clientBook: m.clientBook.withNegotiation(id, null));
      }
      if (ended.isNotEmpty) {
        rosterChanged = true;
        nextState = nextState.copyWith(
          engineerRuntimes: [
            for (final runtime in nextState.engineerRuntimes)
              () {
                final endedRow = ended
                    .where((a) => a.engineerId == runtime.engineerId)
                    .firstOrNull;
                if (endedRow == null || endedRow.monthsCredited <= 0) {
                  return runtime;
                }
                return runtime.copyWith(
                  careerHistory: [
                    ...runtime.careerHistory,
                    _careerHistoryEntryFor(
                      endedRow,
                      runtime,
                      endedRow.monthsCredited,
                    ),
                  ],
                );
              }(),
          ],
        );
      }
    }

    // 3. Departure warnings (退職予兆) and departures.
    final warnings = {...m.warningMonths};
    final departures = [...m.departures];
    final departedIds = <String>{};
    if (!yearEnd) {
      for (final engineer in [...nextWorkflow.engineers]) {
        final id = engineer.id;
        final sat = satisfaction[id] ?? 50;
        final warnedAt = warnings[id];
        if (warnedAt == null) {
          if (sat < PublicDemoSatisfaction.warningThreshold &&
              // 福利厚生パッケージ（2026-12-18）: 手厚いと退職予兆は半分.
              (!PublicDemoWelfare.packageIn(m, month).halvesDepartureWarnings ||
                  PublicDemoWelfare.warningRaisedUnderGenerous(
                    runSeed: state.runSeed,
                    month: month,
                    engineerId: id,
                  ))) {
            warnings[id] = month;
            events.add(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.departureWarning,
                engineerId: id,
                text:
                    '${engineer.name}に退職の予兆（満足度$sat）。'
                    '${PublicDemoSatisfaction.graceMonths}か月以内に持ち直さないと退職',
              ),
            );
          }
          continue;
        }
        if (month < warnedAt + PublicDemoSatisfaction.graceMonths) continue;
        if (sat >= PublicDemoSatisfaction.departureThreshold) {
          warnings.remove(id);
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.warningCleared,
              engineerId: id,
              text: '${engineer.name}は持ち直した（満足度$sat）',
            ),
          );
          continue;
        }
        if (PublicDemoSatisfaction.departureCapReached(
          state: state,
          departures: departures,
          month: month,
        )) {
          continue;
        }
        final founder = PublicDemoSatisfaction.isFounder(id);
        departures.add(
          PublicDemoDeparture(
            engineerId: id,
            name: engineer.name,
            month: month,
            monthlySalary:
                PublicDemoSalary.currentMonthlySalaryFor(
                  id,
                  applicants: nextWorkflow.joinedApplicants,
                  month: month,
                ) ??
                0,
            wasFounder: founder,
          ),
        );
        warnings.remove(id);
        departedIds.add(id);
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.departure,
            engineerId: id,
            text: '${engineer.name}が退職した（満足度$sat）',
          ),
        );
      }
    }
    for (final id in departedIds) {
      nextWorkflow = nextWorkflow.removeDepartedEngineer(id);
      nextState = nextState.recordDeparture(
        engineerId: id,
        assignedCount: nextWorkflow
            .assignedEngineerIds(month: nextState.month)
            .length,
      );
      deltas.remove(id);
      // A colleague leaving shakes everyone who stays.
      for (final engineer in nextWorkflow.engineers) {
        deltas[engineer.id] =
            (deltas[engineer.id] ?? 0) +
            PublicDemoSatisfaction.colleagueDepartureDelta;
      }
      rosterChanged = true;
    }

    // 4. An accepted lead/team project starts next month.
    var pending = m.pendingTeamContract;
    if (pending != null && pending.wonMonth == month && !yearEnd) {
      final members = [
        for (final id in pending.memberIds)
          if (nextWorkflow.engineers.any((e) => e.id == id)) id,
      ];
      final tier = PublicDemoTeamProject.tierFor(pending.kind);
      if (members.length >= tier.headcount) {
        final start = month + 1;
        nextWorkflow = nextWorkflow.startTeamContract(
          memberIds: members,
          projectName: pending.projectName,
          tier: tier,
          rates: {
            for (final id in members)
              id: PublicDemoPriceTierRate.draw(
                tier: tier,
                runSeed: state.runSeed,
                month: start,
                contractIdentity: '${pending.kind.name}:$id',
              ),
          },
          endMonth: start + PublicDemoTeamProject.termMonths - 1,
          termMonths: PublicDemoTeamProject.termMonths,
          clientRelation: 70,
        );
        nextState = nextState.copyWith(
          trainingSelections: {
            for (final entry in nextState.trainingSelections.entries)
              if (!members.contains(entry.key)) entry.key: entry.value,
          },
        );
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.teamProjectStarted,
            text: '${pending.kind.label}「${pending.projectName}」が来月から始まる',
          ),
        );
      } else {
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.teamProjectRejected,
            text: '${pending.kind.label}は体制が組めず辞退した',
          ),
        );
      }
      pending = null;
      rosterChanged = true;
    }

    // 第4段階: 増員の要請を受けた → the waiting engineer starts next month.
    if (eventEffect != null &&
        eventEffect.startStaffContract &&
        !yearEnd &&
        randomEvent!.targetId != null) {
      final id = randomEvent.targetId!;
      final stillWaiting =
          nextWorkflow.engineers.any((e) => e.id == id) &&
          !nextWorkflow.assignedEngineerIds(month: month + 1).contains(id) &&
          !(pending?.memberIds.contains(id) ?? false);
      final client = nextWorkflow.assignments
          .where((a) => a.engineerId == randomEvent.clientEngineerId)
          .firstOrNull;
      if (stillWaiting) {
        const tier = PublicDemoPriceTier.entry;
        final start = month + 1;
        nextWorkflow = nextWorkflow.startTeamContract(
          memberIds: [id],
          projectName: client?.projectName ?? '増員案件',
          tier: tier,
          rates: {
            id: PublicDemoPriceTierRate.draw(
              tier: tier,
              runSeed: state.runSeed,
              month: start,
              contractIdentity: 'staffRequest:$id',
            ),
          },
          endMonth: start + 2,
          termMonths: 3,
          clientRelation: client?.clientRelation ?? 60,
        );
        nextState = nextState.copyWith(
          trainingSelections: {
            for (final entry in nextState.trainingSelections.entries)
              if (entry.key != id) entry.key: entry.value,
          },
        );
        rosterChanged = true;
      }
    }

    if (rosterChanged) {
      final assigned = nextWorkflow
          .assignedEngineerIds(month: nextState.month)
          .length;
      nextState = nextState.copyWith(
        engineersAssigned: assigned,
        engineersWaiting: nextState.engineerCount - assigned,
      );
    }

    // 5. The sales rep starts working (a hired rep, or an engineer moved to
    //    sales this month). 社員パラメータ（2026-12-16）: 営業へ配置転換した
    //    社員が辞めたら、行動+2もなくなる.
    final afterDepartures = m.copyWith(departures: departures);
    if (!yearEnd) {
      final activeNow = m.salesRepActiveIn(month);
      final activeNext = afterDepartures.salesRepActiveIn(month + 1);
      if (!activeNow && activeNext) {
        nextState = nextState.copyWith(
          salesCapacity:
              nextState.salesCapacity + PublicDemoSalesRep.addedSalesCapacity,
        );
        events.add(_salesRepJoinedEvent(afterDepartures, month));
      } else if (activeNow && !activeNext) {
        nextState = nextState.copyWith(
          salesCapacity: max(
            PublicDemoSalesRep.baseSalesCapacity,
            nextState.salesCapacity - PublicDemoSalesRep.addedSalesCapacity,
          ),
        );
      }
    }

    // 第4段階: the company's reputation.
    var reputation = m.reputationValue;
    if (PublicDemoReputation.enabled) {
      final settled = PublicDemoSatisfaction.byEngineerId(
        state: nextState.withManagement(m.copyWith(satisfactionDeltas: deltas)),
        workflow: nextWorkflow,
      );
      final change =
          PublicDemoReputation.monthlyDeltaFor(
            departures: departedIds.length,
            satisfaction: settled.values,
          ) +
          eventReputation;
      if (change != 0) {
        final before = m.reputation;
        reputation = PublicDemoReputation.clamp(before + change);
        if (reputation != before) {
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.reputation,
              text: '会社の評判 $before→$reputation',
            ),
          );
        }
      }
    }

    m = m.copyWith(
      reputationValue: reputation,
      satisfactionDeltas: deltas,
      warningMonths: warnings,
      departures: departures,
      renewalChoices: const {},
      pendingTeamContract: pending,
      clearPendingTeamContract: pending == null,
      events: [...m.events, ...events],
      // 第3段階: the 会計 cash chart's past line.
      cashHistory: {...m.cashHistory, '$month': nextState.cash},
    );
    // 第4段階: draw next month's random event.
    if (!yearEnd && PublicDemoRandomEvent.enabled) {
      final drawn = PublicDemoRandomEvent.draw(
        state: nextState.withManagement(m),
        workflow: nextWorkflow,
        // 製品版3モード: 同じ出来事は1年に1回まで（年が変われば、また起きる）.
        alreadyHappened: m.randomEvents.values
            .where(
              (e) =>
                  PublicDemoCalendar.yearOf(e.month) ==
                  PublicDemoCalendar.yearOf(nextState.month),
            )
            .map((e) => e.kind),
        reputation: m.reputation,
      );
      if (drawn != null) {
        m = m.copyWith(
          randomEvents: {...m.randomEvents, '${drawn.month}': drawn},
        );
      }
    }
    return PublicDemoAggregate._(
      state: nextState.withManagement(m),
      workflow: nextWorkflow,
    );
  }
}
