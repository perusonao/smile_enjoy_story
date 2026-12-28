part of 'public_demo_aggregate.dart';

/// 自社開発（Owner決定 2026-12-21）: 状態・開始・毎月の手応え・撤退・リリース.
///
/// 担当に選ばれたエンジニアは、開発の6か月のあいだ参画に出せない（営業も
/// 案件の提案もできない）。開発費は毎月の締めで払う。リリースの締めで結果
/// （大ヒット／そこそこ／不発）が決まり、翌月から収益が入る.
extension PublicDemoInHouseCommands on PublicDemoAggregate {
  PublicDemoInHouseLog get inHouseLog => management.inHouse;

  /// 開いていない理由（開いていれば null）.
  String? get inHouseLockReason => PublicDemoInHouse.unlockReason(
    year: state.year,
    engineerCount: state.engineerCount,
  );

  bool get inHouseUnlocked => inHouseLockReason == null;

  /// 今月、開発中の開発（なければ null）.
  PublicDemoInHouseProject? get inHouseCurrent =>
      inHouseLog.developingIn(state.month);

  /// 一番新しい開発（開発中・リリース済み・撤退のどれでも. なければ null）.
  PublicDemoInHouseProject? get inHouseLatest => inHouseLog.projects.lastOrNull;

  /// [engineerId] が今月、開発に回っていて参画に出せないか.
  bool isInHouseDeveloper(String engineerId) =>
      inHouseLog.developerIdsIn(state.month).contains(engineerId);

  /// 画面の入口を出すか（年度が終わっていなければ、開いていなくても出して
  /// 開く条件を見せる）.
  bool get inHouseEntryVisible => !state.isCloseBlocked;

  /// [engineerId] を担当にできない理由（できるなら null）.
  String? inHouseCandidateBlocker(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return 'もう会社にいない';
    if (management.isTransferredToSales(engineerId)) return '営業として働いている';
    if (isInHouseDeveloper(engineerId)) return '自社開発中';
    if (management.staffRequestCommittedIdIn(state.month) == engineerId) {
      return '増員で来月から参画が決まっている';
    }
    if (workflow.assignedEngineerIds(month: state.month).contains(engineerId)) {
      return '参画中（待機の人だけ回せる）';
    }
    if (management.contractWork.isStaffed(engineerId, state.month)) {
      return '受託案件に入っている';
    }
    if (engineer.stage != PublicDemoSalesStage.waiting) {
      return '営業の途中（待機の人だけ回せる）';
    }
    return null;
  }

  /// 担当にできるエンジニア（待機中の人）.
  List<String> get inHouseCandidateIds => [
    for (final e in workflow.engineers)
      if (inHouseCandidateBlocker(e.id) == null) e.id,
  ];

  /// 見込みの計算に渡す、[engineerId] の一人分.
  PublicDemoInHouseMember inHouseMemberOf(String engineerId) {
    final traits = traitsOf(engineerId);
    final knowledge = traitKnowledgeOf(engineerId);
    return PublicDemoInHouseMember(
      id: engineerId,
      name: _engineerName(engineerId),
      bands: {for (final t in PublicDemoTrait.values) t: traits.bandOf(t)},
      known: {
        for (final t in PublicDemoTrait.values)
          if (knowledge.clarityOf(t) != null) t,
      },
    );
  }

  List<PublicDemoInHouseMember> inHouseMembersOf(Iterable<String> ids) => [
    for (final id in ids) inHouseMemberOf(id),
  ];

  /// 画面に出す見込み（高／中／低＋理由1行）.
  PublicDemoInHouseOutlook inHouseOutlookFor(
    PublicDemoInHouseTheme theme,
    Iterable<String> ids,
  ) => PublicDemoInHouse.outlookFor(theme, inHouseMembersOf(ids));

  /// 開発費（1か月ぶん）.
  int inHouseMonthlyFeeFor(PublicDemoInHouseTheme theme, int teamSize) =>
      theme.monthlyFeePerPerson * teamSize;

  /// 参画していた単価の目安（待機に戻る前の直近の契約. なければ null）.
  /// 「この人は参画に出せば、これだけ稼ぐ」の目安.
  int? inHouseRecentRateOf(String engineerId) {
    PublicDemoAssignment? latest;
    for (final a in workflow.assignments) {
      if (a.engineerId != engineerId || a.monthlyRate == null) continue;
      if (latest == null ||
          (a.contractEndMonth ?? 0) >= (latest.contractEndMonth ?? 0)) {
        latest = a;
      }
    }
    return latest?.monthlyRate;
  }

  /// 開始できない理由（空なら開始できる）.
  List<String> inHouseStartBlockers(
    PublicDemoInHouseTheme theme,
    List<String> engineerIds,
  ) => [
    if (state.isCloseBlocked) '年度が終わっています',
    if (inHouseLockReason != null) inHouseLockReason!,
    if (inHouseCurrent != null) 'すでに開発中です',
    if (engineerIds.length < PublicDemoInHouse.minTeam ||
        engineerIds.length > PublicDemoInHouse.maxTeam)
      '担当は${PublicDemoInHouse.minTeam}〜${PublicDemoInHouse.maxTeam}名',
    if (engineerIds.toSet().length != engineerIds.length) '同じ人は2回選べない',
    for (final id in engineerIds)
      if (inHouseCandidateBlocker(id) != null)
        '${_engineerName(id)}は${inHouseCandidateBlocker(id)}',
    if (!PublicDemoInHouse.fitsInRun(
      startMonth: state.month,
      playMode: state.playMode,
    ))
      '開発の6か月が、年度の終わりに間に合わない',
    if (state.isFinanciallyRestricted) '資金不足のあいだは始められません',
    if (!_canSpend(theme.monthlyFeePerPerson * max(1, engineerIds.length)))
      publicDemoShortCashReason(
        theme.monthlyFeePerPerson * max(1, engineerIds.length),
      ),
  ];

  /// 開発を始める（行動は使わない）。開発費は毎月の締めで払う.
  PublicDemoAggregate startInHouse(
    PublicDemoInHouseTheme theme,
    List<String> engineerIds,
  ) {
    if (inHouseStartBlockers(theme, engineerIds).isNotEmpty) return this;
    final members = inHouseMembersOf(engineerIds);
    final chances = PublicDemoInHouse.chancesFor(theme, members);
    final random = PublicDemoRng.random(
      runSeed: state.runSeed,
      month: state.month,
      namespace: PublicDemoRngNamespace.inHouse,
      identifier: '${theme.name}:${engineerIds.join(',')}',
    );
    final roll = random.nextInt(100);
    final key = random.nextInt(1 << 30);
    final project = PublicDemoInHouseProject(
      theme: theme,
      engineerIds: List.unmodifiable(engineerIds),
      startMonth: state.month,
      hitPercent: chances.hit,
      modestPercent: chances.modest,
      roll: roll,
      key: key,
    );
    final names = engineerIds.map(_engineerName).join('・');
    return _copyWith(
      state: state.withManagement(
        management
            .copyWith(inHouse: inHouseLog.withProject(project))
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.inHouse,
                text:
                    '自社開発『${theme.label}』を始めた（担当: $names・'
                    '開発費は毎月${_manYen(theme.monthlyFeePerPerson * engineerIds.length)}・'
                    '${PublicDemoInHouse.devMonths}か月）',
              ),
            ),
      ),
    );
  }

  /// 撤退できない理由（できるなら null）.
  String? get inHouseWithdrawBlocker {
    final current = inHouseCurrent;
    if (current == null) return '開発中の開発がない';
    if (state.isCloseBlocked) return '年度が終わっています';
    if (current.startMonth == state.month) return '始めた月は撤退できない（来月から）';
    return null;
  }

  /// 開発を撤退する。かかった開発費は戻らず、担当はすぐ待機に戻る.
  PublicDemoAggregate withdrawInHouse() {
    if (inHouseWithdrawBlocker != null) return this;
    final current = inHouseCurrent!;
    final deltas = {...management.satisfactionDeltas};
    for (final id in current.engineerIds) {
      final ambition = traitsOf(id).bandOf(PublicDemoTrait.ambition);
      final delta = ambition == PublicDemoTraitBand.high ? -6 : -3;
      deltas[id] = (deltas[id] ?? 0) + delta;
    }
    final paid = inHouseLog.totalFeeThrough(state.month - 1);
    return _copyWith(
      state: state.withManagement(
        management
            .copyWith(
              inHouse: inHouseLog.withWithdrawn(state.month),
              satisfactionDeltas: deltas,
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.inHouse,
                text:
                    '自社開発『${current.theme.label}』から撤退した'
                    '（ここまでの開発費${_manYen(paid)}は戻らない）',
              ),
            ),
      ),
    );
  }

  /// 締めのあと（[closedMonth] を締めた直後）: 毎月の手応えと、リリースの
  /// 結果を記録する（結果は満足度にも響く）.
  PublicDemoAggregate _afterInHouseClose({required int closedMonth}) {
    if (state.financialStatus.isTerminal) return this;
    final log = management.inHouse;
    if (log.isEmpty) return this;
    final project = log.projects
        .where((p) => p.developingIn(closedMonth))
        .firstOrNull;
    if (project == null) return this;
    final index = closedMonth - project.startMonth + 1;
    final feel = project.feelAt(index);
    var events = [...management.events];
    final deltas = {...management.satisfactionDeltas};
    if (closedMonth < project.lastDevMonth) {
      events.add(
        PublicDemoManagementEvent(
          month: closedMonth,
          kind: PublicDemoManagementEventKind.inHouse,
          text:
              '自社開発『${project.theme.label}』$index か月目: '
              '${feel.mark} ${feel.label}',
        ),
      );
    } else {
      final outcome = project.outcome!;
      final revenue = project.monthlyRevenue;
      final tail = switch (outcome) {
        PublicDemoInHouseOutcome.hit => '毎月${_manYen(revenue)}の収益が入る',
        PublicDemoInHouseOutcome.modest => '毎月${_manYen(revenue)}の収益が入る',
        PublicDemoInHouseOutcome.flop => '収益は入らない（開発費と、その間の稼ぎが消えた）',
      };
      events.add(
        PublicDemoManagementEvent(
          month: closedMonth,
          kind: PublicDemoManagementEventKind.inHouse,
          text: '自社開発『${project.theme.label}』をリリース: ${outcome.label}！ $tail',
        ),
      );
      for (final id in project.engineerIds) {
        final ambition = traitsOf(id).bandOf(PublicDemoTrait.ambition);
        final proud = ambition == PublicDemoTraitBand.high;
        final delta = switch (outcome) {
          PublicDemoInHouseOutcome.hit => proud ? 12 : 8,
          PublicDemoInHouseOutcome.modest => proud ? 5 : 3,
          PublicDemoInHouseOutcome.flop => proud ? -8 : -4,
        };
        deltas[id] = (deltas[id] ?? 0) + delta;
      }
    }
    return _copyWith(
      state: state.withManagement(
        management.copyWith(events: events, satisfactionDeltas: deltas),
      ),
    );
  }
}
