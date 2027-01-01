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
      // 撤退・契約終了・相談（2026-12-18）: 「契約を延長しない」を選んで
      // あれば、最後の月は「契約を終える」.
      (management.contractTalks.nonRenewals.contains(engineerId)
          ? PublicDemoRenewalChoice.end
          : PublicDemoRenewalChoice.renewSame);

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
      trustBonus:
          PublicDemoRateNegotiation.renewalTrustBonusFor(trust) +
          // 客先担当者（2026-12-20）: 関係が深いほど交渉が通りやすい.
          (clientId == null ? 0 : contacts.negotiationBonusOf(clientId)),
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
        newsPoints: renewalNewsPointsFor(assignment),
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

  /// 今月の出来事が、月末の締めで [engineerId] の単価に与える増減（未回答
  /// なら「選ばない場合」の分）. 更新の前後の単価を締める前に出すのに使う.
  int pendingRateDeltaFor(String engineerId) {
    if (!PublicDemoRandomEvent.enabled || state.month >= state.runEndMonth) {
      return 0;
    }
    final event = management.randomEventFor(state.month);
    if (event == null || event.kind == PublicDemoRandomEventKind.companyTrip) {
      return 0;
    }
    final choice = management.randomEventChoiceFor(state.month);
    final effect = PublicDemoRandomEvent.effectFor(
      event: event,
      optionId: choice?.split(':').first,
      success:
          choice != null && !choice.endsWith(PublicDemoRandomEvent.failSuffix),
      targetWorking: workflow
          .assignedEngineerIds(month: state.month)
          .contains(event.targetId),
      misfortune: PublicDemoRandomEvent.misfortuneOf(
        runSeed: state.runSeed,
        event: event,
      ),
      trip: null,
    );
    return effect.rate[engineerId] ?? 0;
  }

  /// 更新の前後の単価（今の単価・交渉しない場合の更新後・交渉が通った場合）.
  ({int before, int delta, int sameAfter, int raisedAfter})
  renewalRatePreviewOf(PublicDemoAssignment assignment) {
    final before = assignment.monthlyRate ?? 0;
    final delta = pendingRateDeltaFor(assignment.engineerId);
    return (
      before: before,
      delta: delta,
      sameAfter: before + delta,
      raisedAfter: renewalRaisedRateFor(assignment) + delta,
    );
  }

  /// この人がこの参画先で参画を始めた月（試用期間を含む、請求の始まる月）.
  int contractStartMonthOf(PublicDemoAssignment assignment) =>
      PublicDemoContractPeriod.startMonth(
        month: state.month,
        monthsCredited: assignment.monthsCredited,
        working: workflow
            .assignedEngineerIds(month: state.month)
            .contains(assignment.engineerId),
        monthClosed: state.fiscalYearCompleted,
      );

  /// 今の契約の開始月. 1回目の契約は参画開始の月. 更新したあとは、今の
  /// 期間の最初の月（前の期間とつなげて「5月〜12月末」と出さない）.
  int contractTermStartMonthOf(PublicDemoAssignment assignment) {
    final joined = contractStartMonthOf(assignment);
    final end = assignment.contractEndMonth;
    final term = assignment.contractTermMonths;
    if (assignment.renewalCount == 0 || end == null || term == null) {
      return joined;
    }
    final renewed = end - term + 1;
    return renewed > joined ? renewed : joined;
  }

  /// 今の契約の「5月〜9月末（あと3か月）」. 期限のない契約は null.
  String? contractPeriodLabelOf(PublicDemoAssignment assignment) {
    final end = assignment.contractEndMonth;
    if (end == null) return null;
    return PublicDemoContractPeriod.label(
      state.month,
      contractTermStartMonthOf(assignment),
      end,
    );
  }

  /// 今の契約の「5月〜9月末」（残りを付けない形）. 期限のない契約は null.
  String? contractPeriodRangeOf(PublicDemoAssignment assignment) {
    final end = assignment.contractEndMonth;
    if (end == null) return null;
    return PublicDemoContractPeriod.range(
      contractTermStartMonthOf(assignment),
      end,
    );
  }

  /// 更新した場合の次の期間（今の契約の翌月から。「10月〜12月末」）.
  /// 期限のない契約は null.
  String? renewalPeriodRangeOf(PublicDemoAssignment assignment) {
    final end = assignment.contractEndMonth;
    final term = assignment.contractTermMonths;
    if (end == null || term == null) return null;
    return PublicDemoContractPeriod.range(end + 1, end + term);
  }

  /// 更新した契約に添える「（参画開始5月）」. 1回目の契約は期間の最初の月が
  /// 参画開始なので空.
  String joinedNoteOf(PublicDemoAssignment assignment) =>
      contractTermStartMonthOf(assignment) == contractStartMonthOf(assignment)
      ? ''
      : '（参画開始${publicDemoMonthLabel(contractStartMonthOf(assignment))}）';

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
      return '単価が上限（${PublicDemoRateNegotiation.ceilingFor(tier) ~/ 10000}万円/月）';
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
    final talks = management.contractTalks;
    final flagged = talks.nonRenewals.contains(engineerId);
    if (!contractsEndingThisMonth.any((a) => a.engineerId == engineerId) ||
        _isPendingTeamMember(engineerId) ||
        current == choice &&
            (management.renewalChoices.containsKey(engineerId) || flagged)) {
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
          // 撤退・契約終了・相談（2026-12-18）: 最後の月に答えを選び直したら、
          // 「契約を延長しない」はその答えに置き換わる.
          contractTalks: flagged
              ? talks.copyWith(
                  nonRenewals: {...talks.nonRenewals}..remove(engineerId),
                )
              : null,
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
    final started = _startOneOnOne(engineerId);
    if (identical(started, this)) return this;
    // 社員パラメータ（2026-12-16）: 1on1で忍耐力・向上心・本音が分かる.
    return started._revealOnOneOnOne(engineerId);
  }

  /// A 1on1 begins: one 手番 is spent and the month is recorded (shared by
  /// [holdOneOnOne] and the 1on1 mini-game, 2026-12-19). Unchanged when the
  /// 1on1 cannot be held.
  PublicDemoAggregate _startOneOnOne(String engineerId) {
    if (!PublicDemoSatisfaction.canHoldOneOnOne(
      state: state,
      workflow: workflow,
      engineerId: engineerId,
    )) {
      return this;
    }
    final name = _engineerName(engineerId);
    // ひよりの成長（マネージャーへ）: 月に決まった回数までは行動を使わない.
    final slotted = PublicDemoSatisfaction.freeOneOnOnesLeft(state) > 0
        ? state
        : state.useSalesSlot();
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
    );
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
    final event = management.randomEventFor(state.month);
    return event == null ? null : _withStaffRequestCandidate(event);
  }

  /// 増員の要請の候補から、参画決定済みの人を除く（2027-01-01）。出来事は前の
  /// 月の締めで引くので、返事の前に候補の参画が決まることがある。そのときは
  /// 出せる待機の人（満足度がいちばん低い人、[PublicDemoRandomEvent.draw] と
  /// 同じ選び方）に差し替える。出せる人がいなければ元のまま（選べない理由を
  /// 出す）。返事をしたあとは差し替えない.
  PublicDemoRandomEventInstance _withStaffRequestCandidate(
    PublicDemoRandomEventInstance event,
  ) {
    if (event.kind != PublicDemoRandomEventKind.staffRequest ||
        management.randomEventChoiceFor(state.month) != null ||
        !_isPlacementDecided(event.targetId!)) {
      return event;
    }
    final satisfaction = satisfactionByEngineerId;
    String? best;
    for (final engineer in workflow.engineers) {
      if (_isPlacementDecided(engineer.id) ||
          staffRequestUnavailableReason(engineer.id) != null) {
        continue;
      }
      if (best == null ||
          (satisfaction[engineer.id] ?? 50) < (satisfaction[best] ?? 50)) {
        best = engineer.id;
      }
    }
    return best == null ? event : event.withTarget(best);
  }

  /// 参画中、または参画が決まっている（受注・合格・次の案件の発注・チーム
  /// 案件の開始待ち）.
  bool _isPlacementDecided(String engineerId) =>
      _isPendingTeamMember(engineerId) ||
      workflow.assignedEngineerIds(month: state.month).contains(engineerId) ||
      workflow.engineers.any(
        (e) =>
            e.id == engineerId &&
            (e.stage == PublicDemoSalesStage.clientInterviewPassed ||
                e.stage == PublicDemoSalesStage.ordered),
      ) ||
      workflow.assignments.any(
        (a) =>
            a.engineerId == engineerId &&
            a.replacementStage == PublicDemoReplacementStage.ordered,
      );

  /// 増員の要請に出すことが決まった社員（今月の締めで契約ができ、来月から
  /// 参画）. それまでの間も、どの画面でも「参画決定」として扱う.
  String? get staffRequestCommittedId => currentRandomEvent == null
      ? null
      : management.staffRequestCommittedIdIn(state.month);

  /// 来月からの参画が決まっていて、営業を勧めない人（増員の要請に出すと決まった
  /// 人・受注したチーム案件の開始待ちの人）. 段階は待機・スキルシートのまま
  /// なので、段階だけでは分からない（2026-12-31: 参画決定済みの人に
  /// スキルシート確認・営業開始を出さない）.
  bool isNextPlacementCommitted(String engineerId) =>
      staffRequestCommittedId == engineerId || _isPendingTeamMember(engineerId);

  /// 増員の要請の相手 [engineerId] を、今は出せない理由（出せるなら null）.
  /// 出来事は前の月の締めで引くので、当月の営業で状況が変わっていることがある.
  String? staffRequestUnavailableReason(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return '在籍していない';
    if (workflow.assignedEngineerIds(month: state.month).contains(engineerId) ||
        engineer.stage == PublicDemoSalesStage.clientInterviewPassed ||
        engineer.stage == PublicDemoSalesStage.ordered ||
        _isPendingTeamMember(engineerId)) {
      return '参画先が決まっている';
    }
    if (heldOffersFor(engineerId).isNotEmpty) return '合格オファーを持っている';
    if (engineer.stage == PublicDemoSalesStage.introduced ||
        engineer.stage == PublicDemoSalesStage.partnerInterviewPassed) {
      return '別の案件を提案中';
    }
    if (state.management.isTransferredToSales(engineerId)) return '営業に移った';
    if (management.contractWork.isStaffed(engineerId, state.month)) {
      return '受託案件を担当中';
    }
    if (isInHouseDeveloper(engineerId)) return '自社開発中';
    return null;
  }

  /// Whether this month's random event still waits for a decision.
  bool get randomEventIsOpen =>
      currentRandomEvent != null &&
      management.randomEventChoiceFor(state.month) == null;

  /// 社員旅行（2026-12-20）: [destination] を選んだとき（null ならやらない）の結果.
  PublicDemoTripResult tripResultFor(
    PublicDemoRandomEventInstance event,
    PublicDemoTripDestination? destination,
  ) => PublicDemoCompanyTrip.resolve(
    state: state,
    workflow: workflow,
    event: event,
    destination: destination,
    sociabilityOf: (id) => traitsOf(id).bandOf(PublicDemoTrait.sociability),
  );

  /// The options of this month's random event.
  List<PublicDemoRandomEventOption> get randomEventOptions {
    final event = currentRandomEvent;
    if (event == null) return const [];
    return [
          for (final option in PublicDemoRandomEvent.optionsFor(
            event: event,
            state: state,
            workflow: workflow,
            sociabilityOf: (id) =>
                traitsOf(id).bandOf(PublicDemoTrait.sociability),
          ))
            if (event.kind == PublicDemoRandomEventKind.staffRequest &&
                option.id == 'send' &&
                staffRequestUnavailableReason(event.targetId!) != null)
              option.disabled(
                '${_engineerName(event.targetId!)}は'
                '${staffRequestUnavailableReason(event.targetId!)}',
              )
            else
              event.kind == PublicDemoRandomEventKind.companyTrip &&
                      !_canSpend(option.cost)
                  ? PublicDemoRandomEventOption(
                      id: option.id,
                      label: option.label,
                      outcome: option.outcome,
                      cost: option.cost,
                      merit: option.merit,
                      demerit: option.demerit,
                      resultDetail: option.resultDetail,
                      disabledReason: publicDemoShortCashReason(option.cost),
                    )
                  : option.id == 'borrow' && state.isFinanciallyRestricted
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
            PublicDemoRandomEvent.moneyScalePercentOf(event.kind, state),
          ),
        )
        .toList();
  }

  /// 今月の出来事で [optionId] を選び、成否が [success] だったときの結果
  /// （決める処理と、判断シートの予告が同じ計算を使う）.
  PublicDemoRandomEventEffect? randomEventEffectOf(
    String optionId, {
    required bool success,
    PublicDemoTripResult? trip,
  }) {
    final event = currentRandomEvent;
    if (event == null) return null;
    return PublicDemoRandomEvent.scaledEffect(
      PublicDemoRandomEvent.effectFor(
        event: event,
        optionId: optionId,
        success: success,
        targetWorking: workflow
            .assignedEngineerIds(month: state.month)
            .contains(event.targetId),
        misfortune: PublicDemoRandomEvent.misfortuneOf(
          runSeed: state.runSeed,
          event: event,
        ),
        trip: trip,
      ),
      PublicDemoRandomEvent.moneyScalePercentOf(event.kind, state),
    );
  }

  /// [nominal]（満足度の増減の指定値）で、画面の満足度が実際に何点動くか
  /// （上限100・下限で頭打ちになる分を除いた値。2026-12-25 テストプレイ:
  /// 予告と結果の数値が食い違った）. [alreadyApplied] は、反映したあとの
  /// 盤面から「何点動いたか」を読むとき.
  Map<String, int> satisfactionChangeOf(
    Map<String, int> nominal, {
    bool alreadyApplied = false,
  }) {
    final sign = alreadyApplied ? -1 : 1;
    final deltas = {...management.satisfactionDeltas};
    nominal.forEach((id, delta) {
      deltas[id] = (deltas[id] ?? 0) + sign * delta;
    });
    final other = _copyWith(
      state: state.withManagement(
        management.copyWith(satisfactionDeltas: deltas),
      ),
    ).satisfactionByEngineerId;
    final now = satisfactionByEngineerId;
    return {
      for (final id in nominal.keys)
        if (now[id] != null && other[id] != null)
          id: sign * (other[id]! - now[id]!),
    };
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
    final trip = event.kind == PublicDemoRandomEventKind.companyTrip
        ? tripResultFor(event, PublicDemoTripDestination.fromOptionId(optionId))
        : null;
    final effect = randomEventEffectOf(optionId, success: success, trip: trip);
    if (effect == null) return this;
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
          // 社員旅行: 実際に行った人を残す（締めの演出で使う）.
          randomEvents: trip == null
              ? null
              : {
                  ...m.randomEvents,
                  '${state.month}': event.withAttendees(trip.attendees),
                },
        )
        .withEventCash(state.month, effect.cashAtClose);
    // 増員の要請で候補を差し替えたときは、返事をした相手を残す.
    if (event.kind == PublicDemoRandomEventKind.staffRequest) {
      m = m.copyWith(
        randomEvents: {...m.randomEvents, '${state.month}': event},
      );
    }
    if (effect.laterCash != 0 && effect.laterCashMonth != null) {
      m = m.withEventCash(effect.laterCashMonth!, effect.laterCash);
    }
    if (effect.reputation != 0 && PublicDemoReputation.enabled) {
      final before = m.reputation;
      m = m.copyWith(
        reputationValue: PublicDemoReputation.clamp(
          m.reputation + effect.reputation,
        ),
      );
      // 評判が動いた理由を残す（2026-12-22: 何が何点動いたかを内訳で読める）.
      if (m.reputation != before) {
        m = m.withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.reputation,
            text:
                '会社の評判 $before→${m.reputation}'
                '（月の出来事の対応 ${PublicDemoReputation.signedText(m.reputation - before)}）',
          ),
        );
      }
    }
    if (effect.addsReferral) {
      // 採用市場の好転する亜種は、2人に声をかける.
      final keys = [
        event.archetypeKey,
        if (event.kind == PublicDemoRandomEventKind.hiringMarket && event.good)
          PublicDemoEventArc.openArchetypes(
            state,
          ).where((k) => k != event.archetypeKey).firstOrNull,
      ];
      for (final key in keys) {
        final archetype = PublicDemoCandidateArchetype.all
            .where((a) => a.key == key)
            .firstOrNull;
        if (archetype != null && !m.metArchetypes.contains(archetype.key)) {
          nextWorkflow = nextWorkflow.withGeneratedApplicants([
            archetype.toApplicant(month: state.month),
          ]);
          m = m.copyWith(metArchetypes: [...m.metArchetypes, archetype.key]);
        }
      }
    }
    if (effect.losesCandidate) m = _withLostCandidate(m, event);
    if (effect.loan > 0) {
      next = next.takeExtraLoan(effect.loan);
    }
    if (effect.declaresSideJob) {
      m = m.copyWith(
        troubles: m.troubles.withMark(
          PublicDemoTroubles.markDeclared,
          event.targetId!,
          state.month,
        ),
      );
    }
    m = m.withEvent(
      PublicDemoManagementEvent(
        month: state.month,
        kind: PublicDemoManagementEventKind.randomEvent,
        engineerId: event.targetId ?? event.clientEngineerId,
        text: '${randomEventHeading(event)}：${effect.text}',
      ),
    );
    return _copyWith(state: next.withManagement(m), workflow: nextWorkflow);
  }

  /// 名指しの候補が他社に決まった（もう紹介されない）.
  PublicDemoManagementState _withLostCandidate(
    PublicDemoManagementState m,
    PublicDemoRandomEventInstance event,
  ) {
    final key = event.archetypeKey;
    return key == null || m.metArchetypes.contains(key)
        ? m
        : m.copyWith(metArchetypes: [...m.metArchetypes, key]);
  }

  /// 今月出ている兆候（翌月の出来事の予告。なければ null）.
  PublicDemoEventSign? get currentEventSign => state.isCloseBlocked
      ? null
      : management.eventSigns['${state.month}'];

  /// 兆候に備える（行動1）. 好転する亜種が出やすくなり、交渉や催促も通りやすい.
  PublicDemoAggregate prepareForEventSign() {
    final sign = currentEventSign;
    if (sign == null || sign.prepared || state.salesRemaining <= 0) return this;
    return _copyWith(
      state: state.useSalesSlot().withManagement(
        management
            .copyWith(
              eventSigns: {
                ...management.eventSigns,
                '${state.month}': sign.markPrepared(),
              },
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.randomEvent,
                engineerId: sign.targetId ?? sign.clientEngineerId,
                text: '${sign.kind.title}の兆しに備えた',
              ),
            ),
      ),
    );
  }

  /// 兆候の文（誰の・どこの話かが分かるように）.
  String eventSignText(PublicDemoEventSign sign) {
    final place = assignmentPlaceOf(sign.clientEngineerId);
    final client = place?.client ?? '客先';
    final title = place?.title ?? '案件';
    return switch (sign.kind) {
      PublicDemoRandomEventKind.rateRevision =>
        '$clientで来期の予算を見直すという噂。「$title」の単価も話に出そうだ',
      PublicDemoRandomEventKind.sideJobRequest =>
        '${_engineerName(sign.targetId!)}が定時後に勉強会へ通い始めた。何か考えていそうだ',
      PublicDemoRandomEventKind.latePayment =>
        '$clientの経理の返事が遅くなってきた。「$title」の支払いが心配だ',
      PublicDemoRandomEventKind.hiringMarket =>
        '採用市場が動きそうだ。来月の出来事のあと3か月は、求職者が増えて希望年収も上がる見通し',
      _ => sign.kind.title,
    };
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
      !hiringInterviewPending(management.salesApplicant!.id) &&
      PublicDemoSalesRep.canHire(state) &&
      !officeIsFull;

  /// 採用を提示して入社を決めてくれる確率（%）. 評判が低いと下がる.
  int get salesOfferChance =>
      (_salesBaseOfferChance + _salesHiringPercentDelta).clamp(5, 95);

  /// 提示年収 [annual]（円）での入社確率（%）. 希望年収より1%低い（高い）と
  /// 1ポイント下がる（上がる）.
  int salesOfferChanceAt(int annual) {
    final applicant = management.salesApplicant;
    if (applicant == null) return salesOfferChance;
    final shift =
        (PublicDemoAnnualIncome.percentOf(annual, applicant.requestedAnnual) -
                100)
            .round();
    return (salesOfferChance + shift).clamp(5, 95).toInt();
  }

  bool get _salesLowReputation =>
      PublicDemoReputation.enabled &&
      management.reputation < PublicDemoReputation.fewerApplicantsBelow;

  /// 面談の聞き方の補正を含まない入社確率（面談の記録がない人は、これが
  /// そのまま [salesOfferChance]）.
  int get _salesBaseOfferChance =>
      PublicDemoSalesApplicant.baseOfferChance -
      (_salesLowReputation ? PublicDemoSalesApplicant.lowReputationPenalty : 0);

  /// 営業担当の応募者に採用を提示する（成功率 [salesOfferChance]）.
  /// 受ければ翌月入社（行動+2、人件費はその月から）. 断られれば応募者はいなくなる.
  ///
  /// 提示年収 [annualIncome]（円・賞与込み。null は希望年収）で入社確率が変わり、
  /// 入社すれば月給は年収から逆算した額になる（Owner決定 2026-12-21）.
  PublicDemoAggregate offerSalesApplicant({int? annualIncome}) {
    final applicant = management.salesApplicant;
    if (applicant == null || !canOfferSalesApplicant) return this;
    final requestedAnnual = applicant.requestedAnnual;
    final annual = annualIncome ?? requestedAnnual;
    final monthly = PublicDemoAnnualIncome.monthlyFor(
      annual: annual,
      requestedAnnual: requestedAnnual,
      requestedMonthlySalary: applicant.requestedSalary,
    );
    final accepted = PublicDemoSalesApplicant.accepts(
      runSeed: state.runSeed,
      month: state.month,
      applicantId: applicant.id,
      chance: salesOfferChanceAt(annual),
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
    final tenth = management.salesRepHiredMonth == null
        ? cleared.copyWith(
            salesRepHiredMonth: state.month,
            salesRepName: applicant.name,
            journey: cleared.journey.copyWith(
              salesTeam: cleared.journey.salesTeam.copyWith(
                legacySalary: monthly,
                legacyProfile: applicant.abilities,
              ),
            ),
          )
        : cleared.copyWith(
            journey: cleared.journey.copyWith(
              salesTeam: cleared.journey.salesTeam.copyWith(
                members: [
                  ...cleared.journey.salesTeam.members,
                  PublicDemoSalesMember(
                    id: applicant.id,
                    name: applicant.name,
                    hiredMonth: state.month,
                    salary: monthly,
                    profile: applicant.abilities,
                  ),
                ],
              ),
            ),
          );
    return _copyWith(
      state: state.withManagement(
        tenth.withEvent(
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
                text: '${kind.label}の採用が決まった（来月から毎月の行動回数+2）',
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
        ? '・プラスだった点：メンバーの提案力'
        : !accepted && proposalBonus < 0
        ? '・マイナスだった点：メンバーの提案の弱さ'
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
              text:
                  '${kind.label}を受注（$names、${PublicDemoContractPeriod.range(state.month + 1, state.month + PublicDemoTeamProject.termMonths)}$keyFactor）',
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

  /// 定年・再雇用: この締めで払う退職金から、再雇用の給与の下がり分を引いた額.
  int retirementExpenseAdjustmentFor(int month) =>
      PublicDemoRetirementCost.severanceIn(management.retirements, month) -
      PublicDemoRetirementCost.salarySavingIn(
        management.retirements,
        workflow,
        month,
      );

  /// Extra monthly expense stage 2 adds to a close of [month]: the sales
  /// rep's labor cost once they work here, minus the labor cost of a
  /// founder who already left (their salary sits in the baseline).
  int managementExpenseAdjustmentFor(int month) {
    // 配置転換した社員の給与はもとのまま（雇った営業担当だけ足す）.
    var adjustment = PublicDemoSalesRep.hiredLaborIn(management, month: month);
    // 製品版 調整4: 2人目（営業2人目／マネージャー）の人件費.
    adjustment += PublicDemoSecondStaff.laborCostIn(state, month);
    // BP人材（2026-12-18）: 協力会社への支払い（その月の締めで払う）.
    adjustment += PublicDemoPartnerStaff.paymentIn(management, month);
    // 第4段階: money the month's random event settles at this close.
    adjustment += management.eventCashFor(month);
    adjustment += officeExpenseAdjustmentFor(month);
    // ひよりの成長: 進路と段階で上がった月給（総務の元の給与との差）.
    adjustment +=
        PublicDemoSalary.laborCostFor(
          PublicDemoHiyoriRules.baseSalary +
              PublicDemoHiyoriRules.extraSalaryIn(
                management.journey.hiyori,
                month,
              ),
        ) -
        PublicDemoSalary.laborCostFor(PublicDemoHiyoriRules.baseSalary);
    // ひより（総務）の経費の見直し: 備品・手続き・外注の無駄を減らす（進路調整 2026-12-20）.
    adjustment -= PublicDemoHiyoriRules.generalSavingIn(
      management.journey.hiyori,
      month,
    );
    // 福利厚生パッケージ（2026-12-18）: 1人あたりの費用（締めで払う）.
    adjustment += welfareCostFor(month);
    // 紹介手当（2026-12-27）: 紹介で入社した人が働き始めた月の締めで払う.
    adjustment += referralCostFor(month);
    // 定年・再雇用: 再雇用の給与の下がり分と、この締めで払う退職金.
    adjustment += retirementExpenseAdjustmentFor(month);
    // 組織編成（2026-12-20）: リーダー手当（人件費に入る）.
    adjustment += PublicDemoOrgEffects.allowanceCostIn(state, month);
    // Pマーク／ISMS（2026-12-20）: 申請費用・維持費（締めで払う）.
    adjustment += PublicDemoPrivacy.costIn(management, month);
    // 自社開発（2026-12-21）: 開発費（締めで払う）.
    adjustment += management.inHouse.costIn(month);
    // 受託案件（2026-12-21）: 残業代・違約金（出）と納品の報酬（入）.
    adjustment += management.contractWork.cashIn(month);
    // 帰社日（2026-12-17）: 来た人の交通費・会場費.
    adjustment += _returnDayCashFor(month);
    // 撤退・契約終了・相談（2026-12-18）: 引き留めの昇給（人件費）.
    final talks = management.contractTalks;
    for (final id in talks.raises.keys) {
      final raise = talks.raiseIn(id, month);
      if (raise > 0 && workflow.engineers.any((e) => e.id == id)) {
        adjustment += PublicDemoSalary.laborCostFor(raise);
      }
    }
    for (final departure in management.departures) {
      final labor = PublicDemoSalary.laborCostFor(departure.monthlySalary);
      if (departure.wasFounder && departure.month < month) {
        // 創業メンバーの給与は固定の支出に入っているので、その元の額を戻す
        // （再雇用で下がった月給で辞めても、二重に下げない）.
        adjustment -= PublicDemoSalary.laborCostFor(
          PublicDemoSalary.currentMonthlySalaryFor(
                departure.engineerId,
                applicants: const [],
              ) ??
              departure.monthlySalary,
        );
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
      // 入社前提案で枠を押さえている、入社前の人.
      workflow.applicants
          .where((applicant) => applicant.id == engineerId)
          .firstOrNull
          ?.name ??
      engineerId;

  /// The joined engineer's runtime: an archetype candidate's own traits,
  /// otherwise the seeded applicant's (stage 1).
  PublicDemoEngineerRuntime _runtimeForJoined(
    PublicDemoApplicant applicant,
    int runSeed, {
    int? joinMonth,
  }) =>
      PublicDemoCandidateArchetype.forApplicantId(applicant.id)?.runtime() ??
      PublicDemoEngineerRuntime.fromApplicant(
        applicant,
        // 外国籍の仕組み（2026-12-20）: 入社した人の国籍・語学・在留資格.
        language: joinMonth == null
            ? null
            : PublicDemoForeign.profileForJoined(
                applicant: applicant,
                runSeed: runSeed,
                joinMonth: joinMonth,
              ),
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
    int capacity,
  ) {
    final transferId = m.activeTransferIdIn(month + 1);
    return PublicDemoManagementEvent(
      month: month,
      kind: PublicDemoManagementEventKind.salesRepJoined,
      engineerId: transferId,
      text: transferId == null
          ? '営業担当が入社した（今月から毎月の行動回数+$capacity）'
          : '${_engineerName(transferId)}が営業として動き始めた'
                '（今月から毎月の行動回数+$capacity）',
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
        ._afterPrivacyClose(closedMonth: state.month)
        ._afterInHouseClose(closedMonth: state.month)
        ._afterContractClose(closedMonth: state.month)
        ._afterForeignClose(closedMonth: state.month)
        ._afterReferralClose(closedMonth: state.month)
        ._withMilestonesIfClosed(before: this)
        ._withMonthPlan(before: this);
  }

  PublicDemoAggregate _afterAprilCloseManagement(PublicDemoAggregate closed) {
    if (identical(closed, this) || closed.state.financialStatus.isTerminal) {
      return closed;
    }
    return _withAprilSalesRep(_withAprilRetirement(closed));
  }

  /// 定年・再雇用: 4月の締めは退職の処理を通らないので、定年退職を
  /// ここで行う（ほかの締めと同じく、評判や同僚の満足度には数えない）.
  PublicDemoAggregate _withAprilRetirement(PublicDemoAggregate closed) {
    var m = closed.state.management;
    var nextState = closed.state;
    var nextWorkflow = closed.workflow;
    for (final engineer in [...closed.workflow.engineers]) {
      final record = m.retirements[engineer.id];
      if (record == null || state.month < record.endMonth) continue;
      final reason = record.reemployed
          ? PublicDemoDepartureReason.reemploymentEnd
          : PublicDemoDepartureReason.retirement;
      nextWorkflow = nextWorkflow.removeDepartedEngineer(engineer.id);
      nextState = nextState.recordDeparture(
        engineerId: engineer.id,
        assignedCount: nextWorkflow
            .assignedEngineerIds(month: nextState.month)
            .length,
      );
      m = m.copyWith(
        satisfactionDeltas: {...m.satisfactionDeltas}..remove(engineer.id),
        departures: [
          ...m.departures,
          PublicDemoDeparture(
            engineerId: engineer.id,
            name: engineer.name,
            month: state.month,
            monthlySalary: record.salaryBefore,
            wasFounder: PublicDemoSatisfaction.isFounder(engineer.id),
            reason: reason,
            joinedMonth: m.joinMonths[engineer.id],
          ),
        ],
        events: [
          ...m.events,
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.retirement,
            engineerId: engineer.id,
            text:
                '${engineer.name}が${reason.label}で退職した'
                '（退職金${record.severance ~/ 10000}万円）',
          ),
        ],
      );
    }
    if (identical(m, closed.state.management)) return closed;
    return PublicDemoAggregate._(
      state: nextState.withManagement(m),
      workflow: nextWorkflow,
    );
  }

  PublicDemoAggregate _withAprilSalesRep(PublicDemoAggregate closed) {
    final m = closed.state.management;
    if (!_salesRepJoinsAfter(m, state.month)) return closed;
    final added = PublicDemoSalesRep.memberCapacityIn(
      closed.state,
      month: state.month + 1,
    );
    return PublicDemoAggregate._(
      state: closed.state
          .copyWith(salesCapacity: closed.state.salesCapacity + added)
          .withManagement(
            m.copyWith(
              events: [
                ...m.events,
                _salesRepJoinedEvent(m, state.month, added),
              ],
            ),
          ),
      workflow: closed.workflow,
    );
  }

  /// 取引先の倒産の兆し: 1か月目の兆しの次の締めで噂を出し、兆しがなければ
  /// まれに新しい兆し（支払いの遅れ）を始める.
  PublicDemoManagementState _closeClientOmen({
    required PublicDemoManagementState m,
    required int month,
    required PublicDemoState nextState,
    required PublicDemoWorkflowState nextWorkflow,
    required List<PublicDemoManagementEvent> events,
  }) {
    // 来月も参画している人の、参画先.
    final billing = nextWorkflow.assignedEngineerIds(month: month + 1);
    final working = [
      for (final a in nextWorkflow.assignments)
        if (billing.contains(a.engineerId))
          ?PublicDemoClientBankruptcy.clientOf(nextState, a),
    ];
    // 影響を受ける全員: 来月も参画している社員と、席のあるBP人材.
    List<String> peopleAt(String clientId) => [
      for (final a in nextWorkflow.assignments)
        if (billing.contains(a.engineerId) &&
            PublicDemoClientBankruptcy.clientOf(nextState, a) == clientId)
          _engineerName(a.engineerId),
      for (final c in m.partnerContracts)
        if (c.clientId == clientId && c.holdsSeatIn(month + 1)) 'BP${c.name}',
    ];
    // 未入金: 締めた月にこの取引先へ請求した分（翌月入金）.
    List<({String name, int yen})> unpaidAt(String clientId) {
      final clientByEngineer = {
        for (final a in workflow.assignments)
          a.engineerId: PublicDemoClientBankruptcy.clientOf(state, a),
      };
      return [
        for (final b in PublicDemoAssignmentPricing.assignedBillings(
          state: state,
          workflow: workflow,
        ))
          if (b.engineerId case final id?)
            if (clientByEngineer[id] == clientId)
              (name: _engineerName(id), yen: b.amount),
        for (final c in PublicDemoPartnerStaff.activeIn(
          state.management,
          month,
        ))
          if (c.clientId == clientId) (name: 'BP${c.name}', yen: c.rate),
      ];
    }

    void note(String text) => events.add(
      PublicDemoManagementEvent(
        month: month,
        kind: PublicDemoManagementEventKind.clientBankruptcy,
        text: text,
      ),
    );

    final omen = PublicDemoClientBankruptcy.activeOmen(m.clientBook);
    if (omen != null) {
      if (month == omen.since + 1) {
        note(
          PublicDemoClientBankruptcy.rumorText(
            omen.clientId,
            people: peopleAt(omen.clientId),
            unpaid: unpaidAt(omen.clientId),
          ),
        );
      }
      return m;
    }
    final target = PublicDemoClientBankruptcy.drawOmen(
      state: nextState,
      book: m.clientBook,
      month: month,
      workingClientIds: working.toSet(),
    );
    if (target == null) return m;
    note(
      PublicDemoClientBankruptcy.paymentDelayText(
        target,
        people: peopleAt(target),
        unpaid: unpaidAt(target),
      ),
    );
    return m.copyWith(
      clientBook: m.clientBook.copyWith(
        omenMonths: {...m.clientBook.omenMonths, target: month},
      ),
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
        _withOrgPrune(
          _afterCloseManagement(_withWelfareCost(_withReturnDayCost(closed))),
        ),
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

    // 退職の記録（2026-12-21）: この締めで名簿に加わった人は翌月から働く.
    // 働き始めた月を残し、退職の記録の在籍期間に使う（創業メンバーは
    // 4月から数えるので残さない）.
    final rosterBefore = {for (final e in workflow.engineers) e.id};
    final joinMonths = {...m.joinMonths};
    for (final e in nextWorkflow.engineers) {
      if (rosterBefore.contains(e.id) ||
          PublicDemoSatisfaction.isFounder(e.id)) {
        continue;
      }
      joinMonths.putIfAbsent(e.id, () => month + 1);
    }
    if (joinMonths.length != m.joinMonths.length) {
      m = m.copyWith(joinMonths: joinMonths);
    }

    // 1. Satisfaction: what each engineer did this month.
    // 賞与の査定（2026-12-21）: 査定で決めた賞与は個人ごとに効く（下の
    // [_bonusClose]）. 昔の一律の賞与だけ、全員+6.
    final bonusPaid =
        month == 7 &&
        !m.bonus.isDecidedIn(month) &&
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
    // 組織編成（2026-12-20）: リーダーの気分・負荷・休職・適性の判明.
    final orgClose = _applyOrganizationClose(
      m,
      deltas,
      events,
      stillHere: (id) =>
          nextWorkflow.engineers.any((e) => e.id == id) ||
          !workflow.engineers.any((e) => e.id == id),
    );
    m = orgClose.m;
    // 帰社日のやること（2026-12-20）: 現場情報の共有・社内発表で分野の経験がつく.
    final experienceGains = <String, Map<Industry, int>>{
      ...returnDayExperienceGains(),
    };
    orgClose.gains.forEach((id, gain) {
      experienceGains[id] = {...?experienceGains[id], ...gain};
    });
    if (experienceGains.isNotEmpty) {
      nextState = nextState.copyWith(
        engineerRuntimes: [
          for (final runtime in nextState.engineerRuntimes)
            if (experienceGains[runtime.engineerId] case final gain?)
              runtime.copyWith(
                industryExperience: {
                  ...runtime.industryExperience,
                  for (final entry in gain.entries)
                    entry.key:
                        (runtime.industryExperience[entry.key] ?? 0) +
                        entry.value,
                },
              )
            else
              runtime,
        ],
      );
    }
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
          trip: randomEvent.kind == PublicDemoRandomEventKind.companyTrip
              ? tripResultFor(
                  randomEvent,
                  PublicDemoTripDestination.fromOptionId(optionId),
                )
              : null,
        ),
        PublicDemoRandomEvent.moneyScalePercentOf(randomEvent.kind, state),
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
                '${randomEventHeading(randomEvent)}：${PublicDemoRandomEvent.bankruptcyCloseText(optionId: optionId, success: success, misfortune: misfortune)}'
                '${misfortune ? '（${clientBankruptcyImpactLine(randomEvent, ended: eventEffect.endContract.isNotEmpty)}）' : ''}',
          ),
        );
      }
      if (choice == null) {
        if (eventEffect.losesCandidate) {
          m = _withLostCandidate(m, randomEvent);
        }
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
            text:
                '${randomEventHeading(randomEvent)}：${eventEffect.text}'
                '${randomEvent.kind == PublicDemoRandomEventKind.clientBankruptcy && misfortune ? '（${clientBankruptcyImpactLine(randomEvent, ended: true)}）' : ''}',
          ),
        );
      }
    }

    // 撤退・契約終了・相談（2026-12-18）: 今月の相談の答えが出る.
    var talks = m.contractTalks;
    final forcedWarnings = <String>{...orgClose.warnings};
    final acceptedResignations = <String>{};
    final pullOuts = <String>{...talks.withdrawals};
    final reassigned = <String>{};
    final strain = {...talks.strainMonths};
    if (!yearEnd) {
      for (final c in talks.consultations) {
        if (c.month != month) continue;
        final id = c.engineerId;
        if (!nextWorkflow.engineers.any((e) => e.id == id)) continue;
        final name = _engineerName(id);
        var delta = 0;
        String? text;
        final remedy = c.remedy;
        if (remedy != null) {
          final matched = remedy == c.reason.remedy;
          delta = matched
              ? PublicDemoContractTalks.matchedRemedyDelta
              : PublicDemoContractTalks.otherRemedyDelta;
          strain.remove(id);
          if (remedy == PublicDemoRetentionRemedy.reassign) reassigned.add(id);
          text = matched
              ? '$nameは納得して残ることにした（${remedy.label}・満足度+$delta）'
              : '$nameはひとまず残ることにした（${remedy.label}・満足度+$delta）';
        } else {
          switch (c.response) {
            case PublicDemoConsultationResponse.keepGoing:
              delta = PublicDemoContractTalks.pressedDelta;
              forcedWarnings.add(id);
              strain[id] = month;
              text = '$nameにそのまま続けるよう伝えた（満足度$delta）';
            case PublicDemoConsultationResponse.acceptResignation:
              acceptedResignations.add(id);
            case PublicDemoConsultationResponse.pullOut:
              delta = PublicDemoContractTalks.pulledOutDelta;
              pullOuts.add(id);
              text = '$nameを現場から引き上げる（満足度+$delta）';
            case null:
              if (c.heard) {
                delta = PublicDemoContractTalks.heardOnlyDelta;
                text = '$nameは話を聞いてもらえて少し落ち着いた（満足度+$delta）';
              } else {
                delta = PublicDemoContractTalks.pressedDelta;
                forcedWarnings.add(id);
                strain[id] = month;
                text = '$nameの「${c.kind.label}」に答えなかった（満足度$delta）';
              }
          }
        }
        if (delta != 0) deltas[id] = (deltas[id] ?? 0) + delta;
        if (text != null) {
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.consultation,
              engineerId: id,
              text: text,
            ),
          );
        }
      }
    }

    // トラブルイベント（2026-12-18）: 今月のトラブルの対応の結果が出る.
    // 選ばなかったものは「放置」と同じ. 行動とお金は答えた時に払っている.
    var troubles = m.troubles;
    final troubleHits =
        <({String clientId, String engineerId, int drop, String text})>[];
    final troubleRelations = <String, int>{};
    if (!yearEnd) {
      final trained = troubles.trainedIn(month);
      final billedNow = workflow.assignedEngineerIds(month: month);
      for (final t in troubles.items) {
        if (t.month != month) continue;
        final id = t.engineerId;
        if (!nextWorkflow.engineers.any((e) => e.id == id)) continue;
        final site = billedNow.contains(id)
            ? workflow.assignments
                  .where((a) => a.engineerId == id && a.hasContractTerm)
                  .firstOrNull
            : null;
        final clientId = site == null
            ? null
            : PublicDemoAssignmentPricing.clientIdFor(state, site);
        final bookClient =
            clientId != null && m.clientBook.trustOf(clientId) != null
            ? clientId
            : null;
        final outcome = PublicDemoTroubles.outcomeOf(
          t,
          trained: trained,
          onSite: site != null,
          certDamagePercent: PublicDemoPrivacy.leakDamagePercentIn(m, month),
        );
        final r = outcome.response;
        final name = _engineerName(id);
        if (outcome.satisfaction != 0) {
          deltas[id] = (deltas[id] ?? 0) + outcome.satisfaction;
        }
        eventReputation += outcome.reputation;
        if (outcome.relation != 0) troubleRelations[id] = outcome.relation;
        if (r.forcesWarning) forcedWarnings.add(id);
        if (r.attendanceIssue) {
          m = m.copyWith(
            attendanceIssueMonths: {...m.attendanceIssueMonths, id: month},
          );
        }
        if (r.restrains) {
          troubles = troubles.withMark(
            PublicDemoTroubles.markRestrain,
            id,
            month,
          );
        }
        if (r.debtRisk) {
          troubles = troubles.withMark(PublicDemoTroubles.markDebt, id, month);
        }
        if (r.warns) {
          troubles = troubles.withMark(
            PublicDemoTroubles.markWarned,
            id,
            month,
          );
        }
        if (r.declares) {
          troubles = troubles.withMark(
            PublicDemoTroubles.markDeclared,
            id,
            month,
          );
        }
        String signed(int v) => v > 0 ? '+$v' : '$v';
        final effects = [
          if (outcome.satisfaction != 0) '満足度${signed(outcome.satisfaction)}',
          if (outcome.reputation != 0) '評判${signed(outcome.reputation)}',
          if (outcome.relation != 0) '客先との関係${signed(outcome.relation)}',
        ];
        final head =
            '$nameの${t.kind.label}：'
            '${t.answered ? '「${r.label}」で対応' : '対応を決めないまま月末になった（${r.label}）'}'
            '${effects.isEmpty ? '' : '（${effects.join('・')}）'}';
        if (bookClient != null && outcome.trustDrop > 0) {
          troubleHits.add((
            clientId: bookClient,
            engineerId: id,
            drop: outcome.trustDrop,
            text: head,
          ));
        } else {
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.trouble,
              engineerId: id,
              text: head,
            ),
          );
        }
      }
    }

    // 私生活エピソード（2026-12-20）: 今月の対応の結果が出る.
    if (!yearEnd) {
      m = _resolveLife(
        m: m,
        month: month,
        nextWorkflow: nextWorkflow,
        deltas: deltas,
        forcedWarnings: forcedWarnings,
        events: events,
      );
    }

    // 賞与の査定（2026-12-21）: 期内の活躍を積み、賞与の月なら個人ごとの
    // 満足度・退職予兆・評判を反映する.
    final bonusStep = _bonusClose(
      m: m,
      month: month,
      closed: closed,
      nextWorkflow: nextWorkflow,
      deltas: deltas,
      forcedWarnings: forcedWarnings,
      events: events,
    );
    m = bonusStep.m;
    final bonusReputation = bonusStep.reputation;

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
    // 更新の結果の表示: 変更前の単価と結果（単価が確定したあとで文を作る）.
    final renewalFacts = <String, (PublicDemoRenewalOutcome, int, String)>{};
    final endedIds = <String>{};
    // スキルシートの案件履歴（2026-12-20）: 契約の終わり方.
    final endReasons = <String, String>{};
    // 外国籍エンジニアの仕組み（2026-12-20）: 在留期限が今月で切れる（更新して
    // いない）人。参画中の契約はこの月で終わり、来月から待機になる.
    final visaStops = <String>{
      if (!yearEnd)
        for (final runtime in nextState.engineerRuntimes)
          if (runtime.language case final lang?)
            if (lang.visaExpiryMonth != null &&
                !lang.visaLapsed &&
                lang.visaExpiryMonth! <= month &&
                nextWorkflow.engineers.any((e) => e.id == runtime.engineerId))
              runtime.engineerId,
    };
    // 取引先の倒産（準委任契約は委任者の破産手続開始で終了）: 参画中の全員の
    // 契約が、更新などより先にまとめて終わる.
    final bankruptClientId = !yearEnd && PublicDemoClientBankruptcy.enabled
        ? PublicDemoClientBankruptcy.bankruptAtCloseOf(m.clientBook, month)
        : null;
    final bankruptEnded = <String>{};
    if (bankruptClientId != null) {
      for (final assignment in nextWorkflow.assignments) {
        if (billedIds.contains(assignment.engineerId) &&
            PublicDemoClientBankruptcy.clientOf(state, assignment) ==
                bankruptClientId) {
          bankruptEnded.add(assignment.engineerId);
          endedIds.add(assignment.engineerId);
          endReasons[assignment.engineerId] =
              PublicDemoClientBankruptcy.endReason;
        }
      }
    }
    for (final assignment in nextWorkflow.assignments) {
      if (!billedIds.contains(assignment.engineerId) ||
          !assignment.hasContractTerm ||
          bankruptEnded.contains(assignment.engineerId)) {
        continue;
      }
      final sat = satisfaction[assignment.engineerId] ?? 50;
      relationDeltas[assignment.engineerId] =
          PublicDemoContract.monthlyRelationDeltaFor(sat) +
          // トラブルイベント（2026-12-18）: 対応で下がる客先との関係.
          (troubleRelations[assignment.engineerId] ?? 0);
      if (visaStops.contains(assignment.engineerId)) {
        endedIds.add(assignment.engineerId);
        endReasons[assignment.engineerId] = '在留資格の期限切れで終了';
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.foreign,
            engineerId: assignment.engineerId,
            text:
                '${assignment.engineerName}（${assignmentTitleOf(assignment)}）: '
                '在留期限が切れて、参画が止まった（来月から待機）',
          ),
        );
        continue;
      }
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
        endReasons[assignment.engineerId] = '盛りがばれて終了';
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
                '${assignment.engineerName}（${assignmentTitleOf(assignment)}）: '
                '盛った経歴がばれて、契約は今月末で終了',
          ),
        );
        continue;
      }
      if (yearEnd || assignment.contractEndMonth != month) continue;
      final choice =
          m.renewalChoices[assignment.engineerId] ??
          // 撤退・契約終了・相談（2026-12-18）: 「契約を延長しない」.
          (talks.nonRenewals.contains(assignment.engineerId)
              ? PublicDemoRenewalChoice.end
              : PublicDemoRenewalChoice.renewSame);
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
        // 業界ニュース（2026-12-20）: 分野の需要で、更新の通りやすさが動く.
        newsPoints: renewalNewsPointsFor(assignment, month: month),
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
        endReasons[assignment.engineerId] = '更新せず契約満了';
      }
      final heading = '$name（${assignmentTitleOf(assignment)}）';
      if (outcome.continues && assignment.monthlyRate != null) {
        renewalFacts[assignment.engineerId] = (
          outcome,
          assignment.monthlyRate!,
          heading,
        );
      }
      events.add(
        PublicDemoManagementEvent(
          month: month,
          kind: PublicDemoManagementEventKind.renewal,
          engineerId: assignment.engineerId,
          text: '$heading: ${outcome.label}',
        ),
      );
    }
    // 撤退・契約終了・相談（2026-12-18）: 途中撤退・現場変更と、先月の
    // 即日退職で空いた現場.
    final filledVacancies = <PublicDemoVacancy>[];
    final vacancyClients = <String>{};
    if (!yearEnd) {
      String? clientKeyOf(PublicDemoAssignment a) =>
          PublicDemoAssignmentPricing.clientIdFor(state, a) ??
          'project:${assignmentTitleOf(a)}';
      void shakeColleagues(PublicDemoAssignment leaving, int penalty) {
        final key = clientKeyOf(leaving);
        for (final other in nextWorkflow.assignments) {
          if (other.engineerId == leaving.engineerId ||
              !other.hasContractTerm ||
              !billedIds.contains(other.engineerId) ||
              endedIds.contains(other.engineerId) ||
              clientKeyOf(other) != key) {
            continue;
          }
          relationDeltas[other.engineerId] =
              (relationDeltas[other.engineerId] ?? 0) - penalty;
        }
      }

      for (final assignment in [...nextWorkflow.assignments]) {
        final id = assignment.engineerId;
        final withdrawing = pullOuts.contains(id);
        if ((!withdrawing && !reassigned.contains(id)) ||
            !assignment.hasContractTerm ||
            !billedIds.contains(id) ||
            endedIds.contains(id) ||
            renewals.containsKey(id)) {
          continue;
        }
        endedIds.add(id);
        endReasons[id] = withdrawing ? '途中で引き上げ' : '配置転換で終了';
        if (withdrawing) {
          eventReputation -= PublicDemoContractTalks.withdrawalReputation;
          shakeColleagues(
            assignment,
            PublicDemoContractTalks.withdrawalColleagueRelation,
          );
          // 信頼していた取引先は顔なじみに戻る（それより下には下げない）.
          final clientId = PublicDemoAssignmentPricing.clientIdFor(
            state,
            assignment,
          );
          if (clientId != null &&
              m.clientBook.trustOf(clientId) == PublicDemoClientTrust.trusted) {
            m = m.copyWith(
              clientBook: m.clientBook.copyWith(
                trust: {
                  ...m.clientBook.trust,
                  clientId: PublicDemoClientTrust.familiar,
                },
              ),
            );
          }
        } else {
          shakeColleagues(
            assignment,
            PublicDemoContractTalks.reassignColleagueRelation,
          );
        }
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.withdrawal,
            engineerId: id,
            text: withdrawing
                ? '${assignment.engineerName}を${assignmentTitleOf(assignment)}から途中で引き上げた'
                      '（評判−${PublicDemoContractTalks.withdrawalReputation}・'
                      '同じ取引先の関係が下がる）'
                : '${assignment.engineerName}は${assignmentTitleOf(assignment)}を抜け、来月から待機',
          ),
        );
      }

      // 取引先の信頼が底を割ったとき: その取引先に参画している全員（社員・BP）
      // の契約が今月末で終わる. 終わった人数を返す.
      int endClientContracts(String clientId) {
        final members = [
          for (final a in nextWorkflow.assignments)
            if (a.hasContractTerm &&
                billedIds.contains(a.engineerId) &&
                !endedIds.contains(a.engineerId) &&
                PublicDemoAssignmentPricing.clientIdFor(state, a) == clientId)
              a,
        ];
        for (final a in members) {
          endedIds.add(a.engineerId);
          endReasons[a.engineerId] = '取引先の信頼が下がり終了';
          renewals.remove(a.engineerId);
        }
        final partners = <PublicDemoPartnerContract>[];
        var partnersEnded = 0;
        for (final c in m.partnerContracts) {
          if (c.clientId != clientId || c.endMonth <= month) {
            partners.add(c);
            continue;
          }
          partnersEnded++;
          if (c.startMonth > month) continue;
          partners.add(
            PublicDemoPartnerContract(
              candidateId: c.candidateId,
              name: c.name,
              companyName: c.companyName,
              projectId: c.projectId,
              projectName: c.projectName,
              clientId: c.clientId,
              rate: c.rate,
              payment: c.payment,
              startMonth: c.startMonth,
              endMonth: month,
            ),
          );
        }
        m = m.copyWith(partnerContracts: partners);
        return members.length + partnersEnded;
      }

      // 取引先の倒産: BP人材の契約も同じ月末で終わる.
      if (bankruptClientId != null) {
        final bpEnded = [
          for (final c in m.partnerContracts)
            if (c.clientId == bankruptClientId && c.endMonth > month) c.name,
        ];
        endClientContracts(bankruptClientId);
        vacancyClients.add(bankruptClientId);
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.clientBankruptcy,
            text: PublicDemoClientBankruptcy.bankruptcyText(bankruptClientId, [
              for (final id in bankruptEnded) _engineerName(id),
              for (final name in bpEnded) 'BP$name',
            ]),
          ),
        );
        m = m.copyWith(
          clientBook: m.clientBook.copyWith(
            bankruptMonths: {
              ...m.clientBook.bankruptMonths,
              bankruptClientId: month,
            },
          ),
        );
      }

      for (final vacancy in talks.vacancies) {
        if (vacancy.month != month) continue;
        // 倒れた取引先の空き現場は、当てても始まらない（信頼度も動かさない）.
        if (bankruptClientId != null &&
            (vacancy.clientId ?? vacancy.linkedClientId) == bankruptClientId) {
          continue;
        }
        final filled = vacancy.fill != null;
        if (filled) filledVacancies.add(vacancy);
        final clientId = vacancy.clientId;
        if (clientId != null) vacancyClients.add(clientId);
        final before = clientId == null ? null : m.clientBook.trustOf(clientId);
        if (clientId == null || before == null) {
          if (!filled) {
            events.add(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.vacancy,
                text: '${vacancy.projectName}に代わりを当てられず、契約は終わった',
              ),
            );
          }
          continue;
        }
        // 当てれば1段、当てられなければ2段下がる. 底（初取引）を割ったら、
        // その取引先の参画メンバー全員の契約が終わる.
        final dropped = before.index - (filled ? 1 : 2);
        final after = PublicDemoClientTrust.values[dropped < 0 ? 0 : dropped];
        m = m.copyWith(
          clientBook: m.clientBook.copyWith(
            trust: {...m.clientBook.trust, clientId: after},
          ),
        );
        if (dropped < 0 && !filled) {
          final count = endClientContracts(clientId);
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.vacancy,
              text:
                  '${vacancy.projectName}に代わりを当てられず、取引先の信頼が底を割った。'
                  '${count == 0 ? '契約は終わった' : 'ほかの$count人の契約も今月末で終わる'}',
            ),
          );
        } else {
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.vacancy,
              text: filled
                  ? '${vacancy.projectName}の穴は埋めたが、取引先の信頼 ${before.label}→${after.label}'
                  : '${vacancy.projectName}に代わりを当てられず契約は終わった。取引先の信頼 ${before.label}→${after.label}',
            ),
          );
        }
      }

      // トラブルイベント（2026-12-18）: 対応で決まった取引先の信頼度の下がり.
      // 2段下がって底（初取引）を割ると、その取引先の全員の契約が終わる.
      for (final hit in troubleHits) {
        final before = m.clientBook.trustOf(hit.clientId);
        if (before == null) continue;
        vacancyClients.add(hit.clientId);
        final dropped = before.index - hit.drop;
        final after = PublicDemoClientTrust.values[dropped < 0 ? 0 : dropped];
        m = m.copyWith(
          clientBook: m.clientBook.copyWith(
            trust: {...m.clientBook.trust, hit.clientId: after},
          ),
        );
        if (hit.drop >= 2 && dropped < 0) {
          final count = endClientContracts(hit.clientId);
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.trouble,
              engineerId: hit.engineerId,
              text:
                  '${hit.text}。取引先の信頼が底を割った。'
                  '${count == 0 ? '契約は終わった' : '参画中の$count人の契約が今月末で終わる'}',
            ),
          );
        } else if (after != before) {
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.trouble,
              engineerId: hit.engineerId,
              text: '${hit.text}。取引先の信頼 ${before.label}→${after.label}',
            ),
          );
        }
      }
    }

    // 序盤の選択肢を絞る（2026-12-16）: 契約が更新された取引先は「信頼」に.
    for (final engineerId in renewals.keys) {
      final assignment = nextWorkflow.assignments
          .where((a) => a.engineerId == engineerId)
          .firstOrNull;
      final clientId = assignment == null
          ? null
          : PublicDemoAssignmentPricing.clientIdFor(state, assignment);
      if (clientId != null &&
          m.clientBook.trustOf(clientId) != null &&
          // 撤退・契約終了・相談: 穴が空いた取引先は、更新があっても戻らない.
          !vacancyClients.contains(clientId)) {
        final trustBefore = m.clientBook.trustOf(clientId);
        m = m.copyWith(clientBook: m.clientBook.withRenewal(clientId));
        if (trustBefore != m.clientBook.trustOf(clientId)) {
          m = PublicDemoSalesReview.credit(
            m,
            month: month,
            kind: PublicDemoSalesCredit.trust,
          );
        }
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
        if (hasContract(id) && !renewals.containsKey(id)) {
          endedIds.add(id);
          endReasons[id] = '出来事で契約終了';
        }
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
      // 単価の変更の通知（2027-01-01）: 出来事で動く前の単価を控える.
      // 出来事の更新（[extendContract]）で単価が動くときも通知する.
      final eventRenewed = {
        for (final id in eventEffect?.extendContract.keys ?? const <String>[])
          if (renewals.containsKey(id) && renewals[id] != 0) id,
      };
      final ratesBefore = {
        for (final a in nextWorkflow.assignments)
          if ((rateDeltas.containsKey(a.engineerId) ||
                  eventRenewed.contains(a.engineerId)) &&
              a.monthlyRate != null)
            a.engineerId: a.monthlyRate!,
      };
      nextWorkflow = nextWorkflow.applyContractChanges(
        relationDeltas: relationDeltas,
        renewals: renewals,
        endedIds: endedIds,
        rateDeltas: rateDeltas,
      );
      // 更新の結果に、実際の更新前後の単価を書く.
      for (var i = 0; i < events.length; i++) {
        final event = events[i];
        final fact = renewalFacts[event.engineerId];
        if (fact == null ||
            event.kind != PublicDemoManagementEventKind.renewal) {
          continue;
        }
        final after = nextWorkflow.assignments
            .where((a) => a.engineerId == event.engineerId)
            .firstOrNull
            ?.monthlyRate;
        if (after == null) continue;
        final (outcome, before, heading) = fact;
        events[i] = PublicDemoManagementEvent(
          month: event.month,
          kind: event.kind,
          engineerId: event.engineerId,
          text:
              '$heading: ${PublicDemoContract.renewalResultText(outcome: outcome, before: before, after: after, raise: renewals[event.engineerId] ?? 0, eventDelta: rateDeltas[event.engineerId] ?? 0)}',
        );
      }
      for (final MapEntry(key: id, value: before) in ratesBefore.entries) {
        final after = nextWorkflow.assignments
            .where((a) => a.engineerId == id)
            .firstOrNull
            ?.monthlyRate;
        if (after == null || after == before) continue;
        final raise = renewals[id] ?? 0;
        final cause = PublicDemoRandomEvent.rateCauseLabel(
          randomEvent!.kind,
          m.randomEventChoiceFor(month)?.split(':').first,
        );
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.rateChange,
            engineerId: id,
            text: PublicDemoContract.rateChangeText(
              name: _engineerName(id),
              before: before,
              after: after,
              causes: [
                if (raise != 0)
                  (eventRenewed.contains(id) ? cause : '単価交渉が成立', raise),
                if (rateDeltas[id] case final delta?) (cause, delta),
              ],
            ),
          ),
        );
      }
      // 案件履歴に残す「盛り」は、印を外す前に控える.
      final paddedEnded = {
        for (final a in ended)
          if (a.projectId != null &&
              m.clientBook.isPadded(a.engineerId, a.projectId!))
            a.engineerId,
      };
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
                      endReason: endReasons[endedRow.engineerId],
                      padded: paddedEnded.contains(endedRow.engineerId),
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
    // 定年・再雇用: この締めで定年退職・再雇用が満了する人（下の退職と違い、
    // 評判・同僚の満足度・退職の上限には数えない）.
    final retiredIds = <String>{};
    final newVacancies = <PublicDemoVacancy>[];
    final colleagueShakes = <String, int>{};
    void depart(
      PublicDemoEngineerSales engineer,
      String text, {
      required PublicDemoDepartureReason reason,
      PublicDemoManagementEventKind kind =
          PublicDemoManagementEventKind.departure,
    }) {
      final id = engineer.id;
      departures.add(
        PublicDemoDeparture(
          engineerId: id,
          name: engineer.name,
          month: month,
          monthlySalary: m.salaryAfterRetirement(
            id,
            PublicDemoSalary.currentMonthlySalaryFor(
                  id,
                  applicants: nextWorkflow.joinedApplicants,
                  month: month,
                ) ??
                0,
            month,
          ),
          wasFounder: PublicDemoSatisfaction.isFounder(id),
          reason: reason,
          joinedMonth: m.joinMonths[id],
        ),
      );
      warnings.remove(id);
      departedIds.add(id);
      events.add(
        PublicDemoManagementEvent(
          month: month,
          kind: kind,
          engineerId: id,
          text: text,
        ),
      );
    }

    // 定年・再雇用: 定年退職（断った人）と、65歳になる前の年度末を迎えた
    // 再雇用の人。年度の終わりで続けられるプレイでは、3月の締めでも行う.
    // [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
    if (!yearEnd || state.playMode.canContinueAfterYearEnd) {
      for (final engineer in [...nextWorkflow.engineers]) {
        final record = m.retirements[engineer.id];
        if (record == null || month < record.endMonth) continue;
        final reason = record.reemployed
            ? PublicDemoDepartureReason.reemploymentEnd
            : PublicDemoDepartureReason.retirement;
        depart(
          engineer,
          '${engineer.name}が${reason.label}で退職した'
          '（退職金${record.severance ~/ 10000}万円）',
          reason: reason,
          kind: PublicDemoManagementEventKind.retirement,
        );
        retiredIds.add(engineer.id);
      }
    }

    if (!yearEnd) {
      // 撤退・契約終了・相談（2026-12-18）: 退職を受け入れた人（1年の上限に
      // かかわらず、本人の希望どおり辞める）.
      for (final engineer in [...nextWorkflow.engineers]) {
        if (departedIds.contains(engineer.id)) continue;
        if (!acceptedResignations.contains(engineer.id)) continue;
        depart(
          engineer,
          '${engineer.name}の退職を受け入れた',
          reason: PublicDemoDepartureReason.consultation,
        );
      }
      for (final engineer in [...nextWorkflow.engineers]) {
        final id = engineer.id;
        if (departedIds.contains(id)) continue;
        final sat = satisfaction[id] ?? 50;
        final warnedAt = warnings[id];
        // 撤退・契約終了・相談: 即日退職・退職代行. 相談を放っておいた・
        // 無理に続けさせた人か、予兆が出たまま満足度が極端に下がった人だけ.
        final strained =
            talks.strainedIn(id, month) &&
            sat < PublicDemoContractTalks.suddenQuitStrainThreshold;
        final extreme =
            warnedAt != null &&
            warnedAt < month &&
            sat < PublicDemoContractTalks.suddenQuitExtremeThreshold;
        // 創業メンバーは即日退職しない（会社を一緒に立ち上げた人が退職代行で
        // 消えるのは理不尽なため。通常の退職予兆からの退職はこれまでどおり）.
        if ((strained || extreme) &&
            !PublicDemoSatisfaction.isFounder(id) &&
            !PublicDemoSatisfaction.departureCapReached(
              state: state,
              departures: departures,
              month: month,
            ) &&
            PublicDemoContractTalks.rollSuddenQuit(
              runSeed: state.runSeed,
              month: month,
              engineerId: id,
            )) {
          final agency = PublicDemoContractTalks.viaAgency(
            runSeed: state.runSeed,
            month: month,
            engineerId: id,
          );
          final site = nextWorkflow.assignments
              .where(
                (a) =>
                    a.engineerId == id &&
                    a.hasContractTerm &&
                    billedIds.contains(id) &&
                    !endedIds.contains(id) &&
                    a.contractEndMonth! > month,
              )
              .firstOrNull;
          depart(
            engineer,
            agency
                ? '退職代行から連絡：${engineer.name}は今日で退職（満足度$sat/100）'
                : '${engineer.name}が今日で辞めると言って出社しなくなった（満足度$sat/100）',
            reason: agency
                ? PublicDemoDepartureReason.agency
                : PublicDemoDepartureReason.suddenQuit,
            kind: PublicDemoManagementEventKind.suddenQuit,
          );
          if (site != null) {
            final clientId = PublicDemoAssignmentPricing.clientIdFor(
              state,
              site,
            );
            final key = clientId ?? 'project:${assignmentTitleOf(site)}';
            for (final other in nextWorkflow.assignments) {
              if (other.engineerId == id ||
                  !other.hasContractTerm ||
                  !billedIds.contains(other.engineerId) ||
                  endedIds.contains(other.engineerId) ||
                  (PublicDemoAssignmentPricing.clientIdFor(state, other) ??
                          'project:${assignmentTitleOf(other)}') !=
                      key) {
                continue;
              }
              colleagueShakes[other.engineerId] =
                  (colleagueShakes[other.engineerId] ?? 0) -
                  PublicDemoContractTalks.withdrawalColleagueRelation;
            }
            if (month + 1 < state.runEndMonth) {
              newVacancies.add(
                PublicDemoVacancy(
                  key: id,
                  month: month + 1,
                  quitterName: engineer.name,
                  projectName: assignmentTitleOf(site),
                  rate: site.monthlyRate ?? 0,
                  endMonth: site.contractEndMonth!,
                  termMonths: site.contractTermMonths ?? 3,
                  clientRelation: site.clientRelation ?? 50,
                  clientId: clientId,
                  linkedClientId: site.clientId,
                  projectId: site.projectId,
                  tier: site.priceTier,
                ),
              );
              events.add(
                PublicDemoManagementEvent(
                  month: month,
                  kind: PublicDemoManagementEventKind.vacancy,
                  engineerId: id,
                  text:
                      '${assignmentTitleOf(site)}に穴が空いた。来月中に代わりを当てないと'
                      '契約が終わり、取引先の信頼が大きく下がる',
                ),
              );
            }
          }
          continue;
        }
        // 外国籍エンジニアの仕組み（2026-12-20）: 帰国・母国転職の予兆。
        // 満足度が高いと起きにくい。気持ちの芽が出た月の翌月に1on1で話せば
        // 予兆にならずに落ち着く（察知できる）。放っておくと予兆（猶予2か月）
        // になり、持ち直さなければ帰国する.
        final language = nextState.runtimeForOrNull(id)?.language;
        if (language != null &&
            language.isForeign &&
            !PublicDemoSatisfaction.isFounder(id)) {
          final signal = language.homeReturnSignalMonth;
          void setLanguage(
            PublicDemoLanguageProfile Function(PublicDemoLanguageProfile) f,
          ) {
            nextState = nextState.copyWith(
              engineerRuntimes: [
                for (final r in nextState.engineerRuntimes)
                  if (r.engineerId == id && r.language != null)
                    r.copyWith(language: f(r.language!))
                  else
                    r,
              ],
            );
          }

          final talked = m.hadOneOnOne(id, month);
          if (signal != null && warnedAt != null && warnedAt == signal) {
            // 予兆が出ている.
            if (month < warnedAt + PublicDemoSatisfaction.graceMonths) continue;
            final calmed =
                sat >= PublicDemoForeign.homeReturnKeepSatisfaction ||
                ((talked || m.hadOneOnOne(id, month - 1)) &&
                    sat >= PublicDemoForeign.homeReturnKeepTalkedSatisfaction);
            if (calmed) {
              warnings.remove(id);
              setLanguage((p) => p.copyWith(clearHomeReturnSignal: true));
              events.add(
                PublicDemoManagementEvent(
                  month: month,
                  kind: PublicDemoManagementEventKind.warningCleared,
                  engineerId: id,
                  text: '${engineer.name}は帰国を思いとどまった（満足度$sat）',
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
            depart(
              engineer,
              '${engineer.name}が母国へ帰国した（満足度$sat）',
              reason: PublicDemoDepartureReason.returnHome,
            );
            continue;
          }
          if (warnedAt == null && signal != null) {
            // 気持ちの芽が出ている（まだ予兆ではない）.
            if (signal >= month) continue;
            if (sat >= PublicDemoForeign.homeReturnFadeSatisfaction ||
                (talked &&
                    sat >= PublicDemoForeign.homeReturnTalkedSatisfaction)) {
              setLanguage((p) => p.copyWith(clearHomeReturnSignal: true));
              if (talked) {
                events.add(
                  PublicDemoManagementEvent(
                    month: month,
                    kind: PublicDemoManagementEventKind.warningCleared,
                    engineerId: id,
                    text: '${engineer.name}と話して、母国への帰国の考えは落ち着いた',
                  ),
                );
              }
              continue;
            }
            warnings[id] = month;
            setLanguage((p) => p.copyWith(homeReturnSignalMonth: month));
            events.add(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.departureWarning,
                engineerId: id,
                text:
                    '${engineer.name}に帰国の予兆（母国で働くことを考えている・満足度$sat）。'
                    '${PublicDemoSatisfaction.graceMonths}か月以内に持ち直さないと帰国',
              ),
            );
            continue;
          }
          if (warnedAt == null &&
              signal == null &&
              PublicDemoForeign.rollHomeReturn(
                runSeed: state.runSeed,
                month: month,
                engineerId: id,
                satisfaction: sat,
              )) {
            // 気持ちの芽（予兆の前。1on1で察知できる）.
            setLanguage((p) => p.copyWith(homeReturnSignalMonth: month));
            continue;
          }
        }
        if (warnedAt == null) {
          if (forcedWarnings.contains(id) &&
              sat >= PublicDemoSatisfaction.warningThreshold) {
            // 相談を放っておいた・続けるよう伝えた → 退職予兆.
            warnings[id] = month;
            events.add(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.departureWarning,
                engineerId: id,
                text:
                    '${engineer.name}に退職の予兆（満足度$sat/100）。'
                    '${PublicDemoSatisfaction.graceMonths}か月以内に満足度${PublicDemoSatisfaction.departureThreshold}以上へ戻さないと退職',
              ),
            );
            continue;
          }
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
                    '${engineer.name}に退職の予兆（満足度$sat/100）。'
                    '${PublicDemoSatisfaction.graceMonths}か月以内に満足度${PublicDemoSatisfaction.departureThreshold}以上へ戻さないと退職',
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
              text: '${engineer.name}は持ち直した（満足度$sat/100）',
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
        depart(
          engineer,
          '${engineer.name}が退職した（満足度$sat/100）',
          reason: PublicDemoSatisfaction.departureReasonFrom(
            PublicDemoSatisfaction.monthlyDeltaFor(
              state: state,
              workflow: workflow,
              engineerId: id,
              month: month,
              summerBonusPaidThisMonth: bonusPaid,
            ).reasons,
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
      for (final engineer in [
        if (!retiredIds.contains(id)) ...nextWorkflow.engineers,
      ]) {
        deltas[engineer.id] =
            (deltas[engineer.id] ?? 0) +
            PublicDemoSatisfaction.colleagueDepartureDelta;
      }
      rosterChanged = true;
    }
    // 撤退・契約終了・相談（2026-12-18）: 即日退職で、同じ取引先にいる
    // 仲間の客先との関係が下がる.
    if (colleagueShakes.isNotEmpty) {
      nextWorkflow = nextWorkflow.applyContractChanges(
        relationDeltas: {
          for (final entry in colleagueShakes.entries)
            if (!departedIds.contains(entry.key)) entry.key: entry.value,
        },
      );
    }

    // 定年・再雇用: 再雇用の途中で辞めた人の退職金は、次の締めで払う.
    var retirements = m.retirements;
    for (final id in departedIds.difference(retiredIds)) {
      final record = retirements[id];
      if (record == null || !record.reemployed) continue;
      retirements = {...retirements, id: record.payingAt(month + 1)};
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
              id: PublicDemoTeamProject.contractRateFor(
                kind: pending.kind,
                runSeed: state.runSeed,
                startMonth: start,
                engineerId: id,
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
        !bankruptEnded.contains(randomEvent!.clientEngineerId) &&
        randomEvent.targetId != null) {
      final id = randomEvent.targetId!;
      final stillWaiting =
          nextWorkflow.engineers.any((e) => e.id == id) &&
          !nextWorkflow.assignedEngineerIds(month: month + 1).contains(id) &&
          !(pending?.memberIds.contains(id) ?? false);
      final client = nextWorkflow.assignments
          .where((a) => a.engineerId == randomEvent.clientEngineerId)
          .firstOrNull;
      if (stillWaiting) {
        const tier = PublicDemoPosition.pg;
        final start = month + 1;
        nextWorkflow = nextWorkflow.startTeamContract(
          memberIds: [id],
          // 案件名は、声をかけてきた現場の案件名（仮の行の名前にしない）.
          projectName:
              assignmentPlaceOf(randomEvent.clientEngineerId)?.title ??
              client?.projectName ??
              '増員案件',
          tier: tier,
          rates: {
            id: PublicDemoRandomEvent.staffRequestRate(
              runSeed: state.runSeed,
              startMonth: start,
              engineerId: id,
            ),
          },
          endMonth: start + PublicDemoRandomEvent.staffRequestTermMonths - 1,
          termMonths: PublicDemoRandomEvent.staffRequestTermMonths,
          clientRelation: client?.clientRelation ?? 60,
          clientId: client == null
              ? null
              : PublicDemoClientBankruptcy.clientOf(state, client),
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

    // 撤退・契約終了・相談（2026-12-18）: 空いた現場に当てた人は来月から.
    for (final vacancy in filledVacancies) {
      final start = month + 1;
      final endMonth = max(
        vacancy.endMonth,
        month + PublicDemoContractTalks.replacementMinimumMonths,
      );
      final relation =
          (vacancy.clientRelation -
                  PublicDemoContractTalks.replacementRelationPenalty)
              .clamp(0, 100);
      final staffId = vacancy.staffId;
      if (staffId != null) {
        final available =
            nextWorkflow.engineers.any((e) => e.id == staffId) &&
            !nextWorkflow.assignments.any((a) => a.engineerId == staffId) &&
            !(pending?.memberIds.contains(staffId) ?? false);
        if (!available) {
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.vacancy,
              engineerId: staffId,
              text: '${_engineerName(staffId)}は${vacancy.projectName}に入れなかった',
            ),
          );
          continue;
        }
        nextWorkflow = nextWorkflow.startTeamContract(
          memberIds: [staffId],
          projectName: vacancy.projectName,
          projectId: vacancy.projectId,
          tier: vacancy.tier ?? PublicDemoPosition.pg,
          rates: {staffId: vacancy.rate},
          endMonth: endMonth,
          termMonths: vacancy.termMonths,
          clientRelation: relation,
          clientId: vacancy.clientId ?? vacancy.linkedClientId,
        );
        nextState = nextState.copyWith(
          trainingSelections: {
            for (final entry in nextState.trainingSelections.entries)
              if (entry.key != staffId) entry.key: entry.value,
          },
        );
        rosterChanged = true;
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.vacancy,
            engineerId: staffId,
            text:
                '${_engineerName(staffId)}が${publicDemoMonthLabel(start)}から'
                '${vacancy.projectName}に入る',
          ),
        );
        continue;
      }
      final projectId = vacancy.projectId;
      final clientId = vacancy.clientId;
      final parsed = projectId == null
          ? null
          : PublicDemoClientBook.parseId(projectId);
      if (vacancy.partnerId == null || parsed == null || clientId == null) {
        continue;
      }
      final partner = PublicDemoPartnerStaff.replacementCandidateFor(
        runSeed: state.runSeed,
        month: vacancy.month,
        key: vacancy.key,
        language: PublicDemoClientBook.languageFor(
          parsed.clientId,
          parsed.kind,
        ),
      );
      m = m.copyWith(
        partnerContracts: [
          ...m.partnerContracts,
          PublicDemoPartnerContract(
            candidateId: partner.id,
            name: partner.name,
            companyName: partner.companyName,
            projectId: projectId!,
            projectName: vacancy.projectName,
            clientId: clientId,
            rate: vacancy.rate,
            payment: PublicDemoPartnerStaff.paymentFor(
              vacancy.rate,
              partner.sharePercent,
            ),
            startMonth: start,
            endMonth: endMonth,
          ),
        ],
      );
      events.add(
        PublicDemoManagementEvent(
          month: month,
          kind: PublicDemoManagementEventKind.vacancy,
          text:
              'BPの${partner.name}が${publicDemoMonthLabel(start)}から'
              '${vacancy.projectName}に入る',
        ),
      );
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
    if (!yearEnd || retiredIds.isNotEmpty) {
      // 営業の複数採用（2026-12-20）: 動く人の顔ぶれと能力で、行動の増えが
      // 変わる（入社・退職で差分だけ動かす）.
      final capNow = PublicDemoSalesRep.memberCapacityIn(
        state.withManagement(m),
        month: month,
      );
      final capNext = PublicDemoSalesRep.memberCapacityIn(
        nextState.withManagement(afterDepartures),
        month: month + 1,
      );
      final headNow = PublicDemoSalesRep.headcountIn(
        state.withManagement(m),
        month: month,
      );
      final headNext = PublicDemoSalesRep.headcountIn(
        nextState.withManagement(afterDepartures),
        month: month + 1,
      );
      if (capNext != capNow) {
        nextState = nextState.copyWith(
          salesCapacity: max(
            PublicDemoSalesRep.baseSalesCapacity,
            nextState.salesCapacity + capNext - capNow,
          ),
        );
      }
      if (headNext > headNow) {
        events.add(
          _salesRepJoinedEvent(afterDepartures, month, capNext - capNow),
        );
      }
    }

    // 撤退・契約終了・相談（2026-12-18）: 来月の相談と、相談まわりの片付け.
    talks = _closeContractTalks(
      talks: talks,
      month: month,
      yearEnd: yearEnd,
      strain: strain,
      departedIds: departedIds,
      newVacancies: newVacancies,
      nextState: nextState.withManagement(
        m.copyWith(satisfactionDeltas: deltas),
      ),
      nextWorkflow: nextWorkflow,
      pending: pending,
      events: events,
    );

    // トラブルイベント（2026-12-18）: 来月のトラブルの抽選と、片付け.
    final (closedTroubles, revealedTraits) = _closeTroubles(
      troubles: troubles,
      month: month,
      yearEnd: yearEnd,
      departedIds: departedIds,
      nextState: nextState.withManagement(
        m.copyWith(satisfactionDeltas: deltas),
      ),
      nextWorkflow: nextWorkflow,
      pending: pending,
      events: events,
    );
    troubles = closedTroubles;
    revealedTraits.forEach((id, trait) {
      m = m.withKnowledge(
        id,
        (known) => known.reveal([trait], PublicDemoTraitClarity.clear),
      );
    });

    // 育成とエピソード（2026-12-18）: 教育方針の成長と、来月の物語の抽選.
    m = _closeNurture(
      m: m,
      month: month,
      yearEnd: yearEnd,
      departedIds: departedIds,
      nextState: nextState.withManagement(
        m.copyWith(satisfactionDeltas: deltas),
      ),
      nextWorkflow: nextWorkflow,
      pending: pending,
      events: events,
    );

    // 私生活エピソード（2026-12-20）: 来月のエピソードの抽選と、片付け.
    m = _closeLife(
      m: m,
      troubles: troubles,
      month: month,
      yearEnd: yearEnd,
      departedIds: departedIds,
      nextState: nextState.withManagement(
        m.copyWith(satisfactionDeltas: deltas),
      ),
      nextWorkflow: nextWorkflow,
      pending: pending,
      events: events,
    );

    // 客先担当者（2026-12-20）: 帰社日の報告と、担当者の異動.
    m = _closeContacts(m: m, month: month, yearEnd: yearEnd, events: events);

    // 取引先の倒産: 兆しを進める（倒れた取引先の未参画の営業はなくす）.
    if (bankruptClientId != null) {
      nextWorkflow = nextWorkflow.dropPendingWorkFor(
        (projectId) =>
            PublicDemoClientBook.parseId(projectId)?.clientId ==
            bankruptClientId,
      );
    }
    if (!yearEnd && PublicDemoClientBankruptcy.enabled) {
      m = _closeClientOmen(
        m: m,
        month: month,
        nextState: nextState.withManagement(m),
        nextWorkflow: nextWorkflow,
        events: events,
      );
    }

    // 第4段階: the company's reputation.
    var reputation = m.reputationValue;
    if (PublicDemoReputation.enabled) {
      final settled = PublicDemoSatisfaction.byEngineerId(
        state: nextState.withManagement(m.copyWith(satisfactionDeltas: deltas)),
        workflow: nextWorkflow,
      );
      final breakdown = PublicDemoReputation.breakdownFor(
        month: month,
        departures: departedIds.length - retiredIds.length,
        satisfaction: settled.values,
        renewals: renewals.length,
        welfare: PublicDemoWelfare.packageIn(m, month),
        acquired: [
          for (final kind in PublicDemoCertKind.values)
            if (m.privacy.appliedMonthOf(kind) case final at?)
              if (month == at + kind.reviewMonths) kind,
        ],
        bonus: bonusReputation,
        events: eventReputation,
      );
      final change = breakdown.total;
      if (change != 0) {
        final before = m.reputation;
        reputation = PublicDemoReputation.clamp(before + change);
        // 評判が下限・上限で動かなくても、理由は残す（なぜ下がり続けるのかを
        // 画面で読めるように）.
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.reputation,
            text: '会社の評判 $before→$reputation（${breakdown.reasonText}）',
          ),
        );
      }
    }

    m = m.copyWith(
      reputationValue: reputation,
      satisfactionDeltas: deltas,
      warningMonths: warnings,
      departures: departures,
      retirements: retirements,
      renewalChoices: const {},
      contractTalks: talks,
      troubles: troubles,
      pendingTeamContract: pending,
      clearPendingTeamContract: pending == null,
      events: [...m.events, ...events],
      // 第3段階: the 会計 cash chart's past line.
      cashHistory: {...m.cashHistory, '$month': nextState.cash},
    );
    // 第4段階: draw next month's random event.
    if (!yearEnd && PublicDemoRandomEvent.enabled) {
      bool thisYear(int month) =>
          PublicDemoCalendar.yearOf(month) ==
          PublicDemoCalendar.yearOf(nextState.month);
      final busyIds = {
        for (final t in m.troubles.items)
          if (t.month == nextState.month) t.engineerId,
        for (final e in m.nurture.episodes)
          if (e.month == nextState.month) e.engineerId,
        for (final e in m.journey.life.items)
          if (e.month == nextState.month) e.engineerId,
      };
      // 兆候のある4件: 先月の兆候があれば、それが今月の出来事。
      final sign = m.eventSigns['${nextState.month - 1}'];
      var drawn = sign == null
          ? null
          : PublicDemoEventArc.instanceFor(
              sign: sign,
              state: nextState.withManagement(m),
              workflow: nextWorkflow,
              billedIds: billedIds,
              busyIds: busyIds,
            );
      if (sign != null && drawn == null) {
        m = m.withEvent(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.randomEvent,
            text: '${sign.kind.title}の兆しは、状況が変わって立ち消えた',
          ),
        );
      }
      drawn ??= PublicDemoRandomEvent.draw(
        state: nextState.withManagement(m),
        workflow: nextWorkflow,
        // 製品版3モード: 同じ出来事は1年に1回まで（年が変われば、また起きる）.
        alreadyHappened: m.randomEvents.values
            .where((e) => thisYear(e.month))
            .map((e) => e.kind),
        reputation: m.reputation,
        busyIds: busyIds,
      );
      if (drawn != null) {
        m = m.copyWith(
          randomEvents: {...m.randomEvents, '${drawn.month}': drawn},
        );
        // 支払い遅延: 今月入るはずの代金の一部が翌月になる（好転する亜種は
        // 来月分が今月に前倒し）。起きた時点で確定し、資金の見込みにも出る.
        if (drawn.kind == PublicDemoRandomEventKind.latePayment) {
          final shift = drawn.good
              ? -PublicDemoRandomEvent.latePaymentAmount
              : PublicDemoRandomEvent.latePaymentAmount;
          m = m
              .withEventCash(drawn.month, shift)
              .withEventCash(drawn.month + 1, -shift);
        }
      }
      // 翌月の兆候（この月が4件の本番なら立てない = 同じ月に重ならない）.
      final next = PublicDemoEventArc.drawSign(
        state: nextState.withManagement(m),
        workflow: nextWorkflow,
        taken: {
          for (final e in m.randomEvents.values)
            if (thisYear(e.month)) e.kind,
          for (final s in m.eventSigns.values)
            if (thisYear(s.eventMonth)) s.kind,
        },
        monthHasArc:
            drawn != null && PublicDemoEventArc.kinds.contains(drawn.kind),
      );
      if (next != null) {
        m = m
            .copyWith(
              eventSigns: {...m.eventSigns, '${nextState.month}': next},
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.randomEvent,
                engineerId: next.targetId ?? next.clientEngineerId,
                text:
                    '気になる兆し：'
                    '${PublicDemoAggregate._(state: nextState.withManagement(m), workflow: nextWorkflow).eventSignText(next)}',
              ),
            );
      }
    }
    // 節目演出は、締めの最後（[_afterBookClose]）で足す（2026-12-23）. ここ
    // では BP・自社開発・契約・取引先の締めがまだなので、企業価値の節目や
    // 忘年会の数字が、締め終わった盤面の企業価値と食い違った.
    return _withHiyoriGrowthAfterClose(
      PublicDemoAggregate._(
        state: nextState.withManagement(m),
        workflow: nextWorkflow,
      ),
      month: month,
    );
  }
}
