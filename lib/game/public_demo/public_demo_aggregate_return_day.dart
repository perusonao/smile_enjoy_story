part of 'public_demo_aggregate.dart';

/// 帰社日（Owner決定 2026-12-17）: 毎月「強制／任意／オンライン併用／廃止」.
///
/// 方針は何回でも選び直せる（行動は使わない）。月末の締めで、その月の方針の
/// とおりに満足度が動き、来た人の交通費・会場費を払い、強制（オンライン
/// 併用は半分の見込み）なら来た人のパラメータが1つ分かる.
extension PublicDemoReturnDayCommands on PublicDemoAggregate {
  /// 今月の方針（一度も決めていなければ null）.
  PublicDemoReturnDayPolicy? get returnDayPolicy =>
      management.returnDayPolicyIn(state.month);

  /// 今月は帰社日があるか.
  bool get returnDayActive =>
      PublicDemoReturnDay.activeIn(
        state.month,
        runEndMonth: state.runEndMonth,
      ) &&
      !state.financialStatus.isTerminal;

  /// 方針を選べない理由（選べるなら null）.
  String? get returnDayBlockReason {
    if (!PublicDemoReturnDay.activeIn(
      state.month,
      runEndMonth: state.runEndMonth,
    )) {
      return '帰社日は${PublicDemoSatisfaction.firstEffectiveMonth}月から';
    }
    if (state.financialStatus.isTerminal || state.isCloseBlocked) {
      return '今は決められない';
    }
    return null;
  }

  /// 今月の帰社日の方針を [policy] にする（来月からも続く）.
  PublicDemoAggregate chooseReturnDay(PublicDemoReturnDayPolicy policy) {
    if (returnDayBlockReason != null) return this;
    if (management.returnDayChosenIn(state.month) &&
        returnDayPolicy == policy) {
      return this;
    }
    return _copyWith(
      state: state.withManagement(
        management.copyWith(
          returnDayChoices: {
            ...management.returnDayChoices,
            '${state.month}': policy.name,
          },
        ),
      ),
    );
  }

  /// [engineerId] の帰社日での立場（今月の案件の勤務形態か、待機）.
  PublicDemoReturnDayRole returnDayRoleOf(String engineerId) {
    if (management.isTransferredToSales(engineerId)) {
      return PublicDemoReturnDayRole.onsite;
    }
    if (!workflow
        .assignedEngineerIds(month: state.month)
        .contains(engineerId)) {
      return PublicDemoReturnDayRole.waiting;
    }
    final projectId = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull
        ?.projectId;
    final style = projectId == null
        ? null
        : PublicDemoWorkStyle.ofProject(runSeed: runSeed, projectId: projectId);
    // 案件の分からない古い契約の行はハイブリッドと見る.
    return PublicDemoReturnDayRole.ofStyle(style ?? PublicDemoWorkStyle.hybrid);
  }

  /// 今月の方針が [policy] なら、社員それぞれがどうなるか（社員の並び順）.
  List<PublicDemoReturnDayPerson> returnDayPreview([
    PublicDemoReturnDayPolicy? policy,
  ]) {
    final chosen = policy ?? returnDayPolicy;
    if (chosen == null) return const [];
    final streak = management.returnDayPressureStreakBefore(state.month);
    return [
      for (final engineer in workflow.engineers)
        PublicDemoReturnDay.personFor(
          engineerId: engineer.id,
          policy: chosen,
          role: returnDayRoleOf(engineer.id),
          traits: traitsOf(engineer.id),
          forcedStreak: streak,
        ),
    ];
  }

  /// 今月の帰社日に払うお金（[policy] を選んだら）.
  int returnDayCostOf([PublicDemoReturnDayPolicy? policy]) {
    final chosen = policy ?? returnDayPolicy;
    if (chosen == null) return 0;
    return PublicDemoReturnDay.costFor(
      chosen,
      returnDayPreview(chosen).where((p) => p.attends).length,
    );
  }

  /// [month] の締めで払う帰社日のお金（締める前の集約から）.
  int _returnDayCashFor(int month) =>
      month == state.month && returnDayActive ? returnDayCostOf() : 0;

  /// 締めのあとに残す、帰社日の払ったお金の記録（お金の結果の内訳に使う）.
  PublicDemoAggregate _withReturnDayCost(PublicDemoAggregate closed) {
    if (identical(closed, this)) return closed;
    final cost = _returnDayCashFor(state.month);
    if (cost == 0) return closed;
    final m = closed.management;
    return closed._copyWith(
      state: closed.state.withManagement(
        m.copyWith(
          returnDayCosts: {...m.returnDayCosts, '${state.month}': cost},
        ),
      ),
    );
  }

  /// 締めで、満足度の増減（[deltas] に足す）と、分かったパラメータを
  /// [m] に入れる. [stillHere] は締めのあとも残っている社員.
  PublicDemoManagementState _applyReturnDayClose(
    PublicDemoManagementState m,
    Map<String, int> deltas,
    List<PublicDemoManagementEvent> events, {
    required bool Function(String engineerId) stillHere,
  }) {
    if (!returnDayActive) return m;
    final month = state.month;
    final policy = returnDayPolicy;
    if (policy == null) return m;
    final people = returnDayPreview(policy);
    var next = m;
    var revealed = 0;
    for (final person in people) {
      if (!stillHere(person.engineerId)) continue;
      if (person.satisfactionDelta != 0) {
        deltas[person.engineerId] =
            (deltas[person.engineerId] ?? 0) + person.satisfactionDelta;
      }
      if (!person.attends || person.revealChance <= 0) continue;
      final known = next.knowledgeOf(person.engineerId);
      final trait = PublicDemoReturnDay.revealOrder
          .where((t) => !known.knowsClearly(t))
          .firstOrNull;
      if (trait == null) continue;
      final roll = PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.employeeTraits,
        identifier: 'return-day:${person.engineerId}',
      ).nextInt(100);
      if (roll >= person.revealChance) continue;
      next = next.withKnowledge(
        person.engineerId,
        (k) => k.reveal([trait], PublicDemoTraitClarity.clear),
      );
      revealed++;
      final band = traitsOf(person.engineerId).bandOf(trait);
      events.add(
        PublicDemoManagementEvent(
          month: month,
          kind: PublicDemoManagementEventKind.traitRevealed,
          engineerId: person.engineerId,
          text:
              '帰社日で${_engineerName(person.engineerId)}の${trait.label}が分かった'
              '（${band.label}：${PublicDemoTraitWords.phrase(trait, band)}）',
        ),
      );
    }
    final came = people.where((p) => p.attends).length;
    final unhappy = people.where((p) => p.satisfactionDelta < 0).length;
    events.add(
      PublicDemoManagementEvent(
        month: month,
        kind: PublicDemoManagementEventKind.returnDay,
        text: switch (policy) {
          PublicDemoReturnDayPolicy.abolished =>
            '帰社日はなし（廃止）${unhappy > 0 ? '。待機中の$unhappy人が不満' : ''}',
          _ =>
            '帰社日（${policy.label}）：$came人が参加'
                '${revealed > 0 ? '・$revealed人のことが分かった' : ''}'
                '${unhappy > 0 ? '・$unhappy人が不満' : ''}',
        },
      ),
    );
    return next;
  }
}
