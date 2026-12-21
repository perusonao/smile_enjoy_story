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
      return '年度が終わっているため、もう決められません';
    }
    return null;
  }

  /// 今月の帰社日の方針を [policy] にする（来月からも続く）.
  ///
  /// [markChosen] は、前回と同じ方針でも「今月決めた」印を残す（毎月の
  /// 強制の判断を済ませる）. 方針が同じ月に再び選んだだけなら何も変えない.
  PublicDemoAggregate chooseReturnDay(
    PublicDemoReturnDayPolicy policy, {
    bool markChosen = false,
  }) {
    if (returnDayBlockReason != null) return this;
    final chosen = management.returnDayChosenIn(state.month);
    if (returnDayPolicy == policy && (chosen || !markChosen)) {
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
  ///
  /// [activity] を渡さないと、今月選んだやること（親睦会は人数ぶん費用がかかる）.
  int returnDayCostOf([
    PublicDemoReturnDayPolicy? policy,
    PublicDemoReturnDayActivity? activity,
  ]) {
    final chosen = policy ?? returnDayPolicy;
    if (chosen == null) return 0;
    final attendees = returnDayPreview(chosen).where((p) => p.attends).length;
    final what = activity ?? returnDayActivity;
    final party = what == PublicDemoReturnDayActivity.party
        ? PublicDemoReturnDayActivity.partyCostPerAttendee * attendees
        : 0;
    return PublicDemoReturnDay.costFor(chosen, attendees) + party;
  }

  // ---- やること（Owner決定 2026-12-20） ----

  /// 今月のやること（「やらない」・まだ決めていないなら null）.
  ///
  /// 2026-12-21: 今月決めていなければ、前回のやることが続く（今月できない
  /// やること、たとえば新入社員のいない月の紹介は続かない）.
  PublicDemoReturnDayActivity? get returnDayActivity =>
      management.returnDayActivityChosenIn(state.month)
      ? management.returnDayActivityIn(state.month)
      : _carriedReturnDayActivity;

  /// 前回までに決めたやること（続けられなければ null）.
  PublicDemoReturnDayActivity? get _carriedReturnDayActivity {
    for (var m = state.month - 1; m >= 1; m--) {
      if (!management.returnDayActivityChosenIn(m)) continue;
      final activity = management.returnDayActivityIn(m);
      if (activity == null || returnDayActivityBlockReason(activity) != null) {
        return null;
      }
      return activity;
    }
    return null;
  }

  /// 今月のやることを決めた（または前回のやることが続く）か.
  bool get returnDayActivityChosen =>
      management.returnDayActivityChosenIn(state.month) ||
      _hasEarlierActivityChoice;

  bool get _hasEarlierActivityChoice {
    for (var m = state.month - 1; m >= 1; m--) {
      if (management.returnDayActivityChosenIn(m)) return true;
    }
    return false;
  }

  /// 今月は、前回のやることが自動で続くか（変えたい時だけ開く）.
  bool get returnDayActivityContinues =>
      !management.returnDayActivityChosenIn(state.month) &&
      _hasEarlierActivityChoice;

  /// 新入社員・退職者がいる月は、続けるだけでなく選び直す機会を出す.
  bool get returnDayActivityNeedsReview {
    final activity = returnDayActivity;
    return (returnDayNewcomers.isNotEmpty &&
            activity != PublicDemoReturnDayActivity.introduction) ||
        (returnDayLeavers.isNotEmpty &&
            activity != PublicDemoReturnDayActivity.farewell);
  }

  /// 今月退職する社員（退職を受け入れた人と、予兆の猶予が切れて持ち直して
  /// いない人）。即日退職・退職代行は事前に分からないので含まない.
  List<String> get returnDayLeavers {
    final month = state.month;
    final ids = <String>{};
    for (final c in management.contractTalks.consultations) {
      if (c.month == month &&
          c.response == PublicDemoConsultationResponse.acceptResignation) {
        ids.add(c.engineerId);
      }
    }
    final sat = satisfactionByEngineerId;
    for (final entry in management.warningMonths.entries) {
      if (month >= entry.value + PublicDemoSatisfaction.graceMonths &&
          (sat[entry.key] ?? 50) < PublicDemoSatisfaction.departureThreshold) {
        ids.add(entry.key);
      }
    }
    return [
      for (final e in workflow.engineers)
        if (ids.contains(e.id)) e.id,
    ];
  }

  /// まだ紹介していない新入社員.
  List<String> get returnDayNewcomers => [
    for (final e in workflow.engineers)
      if (state.joinedApplicantIds.contains(e.id) &&
          !management.returnDayIntroduced.contains(e.id))
        e.id,
  ];

  /// このやることを選べない理由（選べるなら null）.
  String? returnDayActivityBlockReason(PublicDemoReturnDayActivity activity) {
    final dayBlock = returnDayBlockReason;
    if (dayBlock != null) return dayBlock;
    final policy = returnDayPolicy;
    if (policy == null || policy == PublicDemoReturnDayPolicy.abolished) {
      return '帰社日を開かない月は選べない';
    }
    switch (activity) {
      case PublicDemoReturnDayActivity.introduction:
        if (returnDayNewcomers.isEmpty) return '新入社員がいない';
      case PublicDemoReturnDayActivity.farewell:
        if (returnDayLeavers.isEmpty) return '今月退職する人がいない';
      case PublicDemoReturnDayActivity.fieldShare:
        if (returnDayPreview(policy).where((p) => p.attends).length < 2) {
          return '来る人が2人以上いない';
        }
      case PublicDemoReturnDayActivity.presentation:
      case PublicDemoReturnDayActivity.meeting:
      case PublicDemoReturnDayActivity.party:
        if (!returnDayPreview(policy).any((p) => p.attends)) {
          return '来る人がいない';
        }
    }
    return null;
  }

  /// 今月のやることを決める（null は「やらない」）. 帰社日を開かない月は
  /// 「やらない」しか選べない.
  PublicDemoAggregate chooseReturnDayActivity(
    PublicDemoReturnDayActivity? activity,
  ) {
    if (returnDayBlockReason != null) return this;
    if (activity != null && returnDayActivityBlockReason(activity) != null) {
      return this;
    }
    final value = activity?.name ?? 'none';
    return _copyWith(
      state: state.withManagement(
        management.copyWith(
          returnDayActivities: {
            ...management.returnDayActivities,
            '${state.month}': value,
          },
        ),
      ),
    );
  }

  /// [engineerId] の今月の現場の分野（現場が分からなければ null）.
  Industry? _returnDayFieldOf(String engineerId) {
    final projectId = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull
        ?.projectId;
    if (projectId == null) return null;
    return PublicDemoSeededProjectGenerator.regenerate(
      runSeed: runSeed,
      projectId: projectId,
    )?.project.industry;
  }

  /// 締めで、やることが分野経験に与える増分（社員 → 分野 → 月数）.
  Map<String, Map<Industry, int>> returnDayExperienceGains() {
    final policy = returnDayPolicy;
    final activity = returnDayActivity;
    if (!returnDayActive || policy == null || activity == null) {
      return const {};
    }
    final attendees = [
      for (final p in returnDayPreview(policy))
        if (p.attends) p.engineerId,
    ];
    final gains = <String, Map<Industry, int>>{};
    if (activity == PublicDemoReturnDayActivity.fieldShare) {
      for (final id in attendees) {
        final mine = state.runtimeForOrNull(id)?.industryExperience ?? const {};
        // 自分がまだ経験していない分野のうち、ほかの人の現場の分野を1つ学ぶ.
        for (final other in attendees) {
          if (other == id) continue;
          final field = _returnDayFieldOf(other);
          if (field == null || (mine[field] ?? 0) > 0) continue;
          gains[id] = {
            field: PublicDemoReturnDayActivity.fieldShareExperienceMonths,
          };
          break;
        }
      }
    } else if (activity == PublicDemoReturnDayActivity.presentation) {
      final presenter = returnDayPresenter;
      final field = presenter == null ? null : _returnDayFieldOf(presenter);
      if (presenter != null && field != null) {
        gains[presenter] = {
          field: PublicDemoReturnDayActivity.presentationExperienceMonths,
        };
      }
    }
    return gains;
  }

  /// 社内発表をする人（来た人のうち、いちばん分かっていないことが多い人）.
  String? get returnDayPresenter {
    final policy = returnDayPolicy;
    if (policy == null) return null;
    String? best;
    var bestUnknown = -1;
    for (final p in returnDayPreview(policy)) {
      if (!p.attends) continue;
      final known = management.knowledgeOf(p.engineerId);
      final unknown = PublicDemoTrait.values
          .where((t) => !known.knowsClearly(t))
          .length;
      if (unknown > bestUnknown) {
        best = p.engineerId;
        bestUnknown = unknown;
      }
    }
    return bestUnknown > 0 ? best : null;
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
      // ひよりの成長（総務のまま）: 帰社日に来た人の満足度が上がりやすい.
      final hiyoriBonus = person.attends
          ? PublicDemoHiyoriRules.returnDayBonusIn(hiyori, month) +
                // 組織編成: 総務部のリーダーが帰社日を支える.
                PublicDemoOrgEffects.adminReturnDayBonus(state, month)
          : 0;
      final gain = person.satisfactionDelta + hiyoriBonus;
      if (gain != 0) {
        deltas[person.engineerId] = (deltas[person.engineerId] ?? 0) + gain;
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
    // やること（Owner決定 2026-12-20）.
    final activity = returnDayActivity;
    void bump(String id, int delta) {
      if (delta != 0 && stillHere(id)) deltas[id] = (deltas[id] ?? 0) + delta;
    }

    final attendees = [
      for (final p in people)
        if (p.attends) p.engineerId,
    ];
    switch (activity) {
      case PublicDemoReturnDayActivity.introduction:
        final newcomers = returnDayNewcomers;
        for (final id in newcomers) {
          if (attendees.contains(id)) {
            bump(id, PublicDemoReturnDayActivity.introductionDelta);
          }
        }
        if (newcomers.isNotEmpty) {
          next = next.copyWith(
            returnDayIntroduced: {
              ...next.returnDayIntroduced,
              ...newcomers,
            }.toList(),
          );
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.returnDay,
              text: '帰社日に新入社員${newcomers.length}人を紹介した',
            ),
          );
        }
      case PublicDemoReturnDayActivity.meeting:
        // 制度への不満が解けるのは、不満をためている人だけ.
        final satNow = satisfactionByEngineerId;
        for (final id in attendees) {
          if ((satNow[id] ?? 50) < PublicDemoReturnDayActivity.meetingBelow) {
            bump(id, PublicDemoReturnDayActivity.meetingDelta);
          }
        }
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.returnDay,
            text: '帰社日に社内会議を開いた。制度への不満が少し解けた',
          ),
        );
      case PublicDemoReturnDayActivity.party:
        for (final id in attendees) {
          bump(id, PublicDemoReturnDayActivity.partyDelta);
        }
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.returnDay,
            text: '帰社日に親睦会を開いた（${attendees.length}人）',
          ),
        );
      case PublicDemoReturnDayActivity.fieldShare:
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.returnDay,
            text: '帰社日に各自の現場情報を共有した。客先との関係と分野の知識が広がった',
          ),
        );
      case PublicDemoReturnDayActivity.presentation:
        final presenter = returnDayPresenter;
        if (presenter != null && stillHere(presenter)) {
          final known = next.knowledgeOf(presenter);
          final trait = PublicDemoTrait.values
              .where((t) => !known.knowsClearly(t))
              .firstOrNull;
          if (trait != null) {
            next = next.withKnowledge(
              presenter,
              (k) => k.reveal([trait], PublicDemoTraitClarity.clear),
            );
            final band = traitsOf(presenter).bandOf(trait);
            events.add(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.traitRevealed,
                engineerId: presenter,
                text:
                    '社内発表で${_engineerName(presenter)}の${trait.label}が'
                    '分かった（${band.label}：${PublicDemoTraitWords.phrase(trait, band)}）',
              ),
            );
          }
        }
      case PublicDemoReturnDayActivity.farewell:
      case null:
        break;
    }
    // 退職者挨拶: 今月退職する人がいるとき. 送り出せば残る人の満足度が上がり
    // 退職理由が分かる。選ばなければ挨拶なしで去り、残る人の満足度が下がる.
    final leavers = returnDayLeavers;
    if (leavers.isNotEmpty) {
      final stay = [
        for (final p in people)
          if (!leavers.contains(p.engineerId)) p.engineerId,
      ];
      if (activity == PublicDemoReturnDayActivity.farewell) {
        for (final id in stay) {
          bump(id, PublicDemoReturnDayActivity.farewellDelta);
        }
        final sat = satisfactionByEngineerId;
        for (final id in leavers) {
          final waiting =
              returnDayRoleOf(id) == PublicDemoReturnDayRole.waiting;
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.returnDay,
              engineerId: id,
              text:
                  '${_engineerName(id)}を送り出した。退職の理由：'
                  '${waiting ? '待機が続き、居場所がなかった' : '現場と処遇への不満がたまっていた'}'
                  '（満足度${sat[id] ?? 50}/100）',
            ),
          );
        }
        // 次の退職予兆に気づきやすくなる: いちばん不満の大きい人の我慢の限界が分かる.
        final weakest = stay.isEmpty
            ? null
            : (stay.toList()
                    ..sort((a, b) => (sat[a] ?? 50).compareTo(sat[b] ?? 50)))
                  .first;
        if (weakest != null &&
            !next.knowledgeOf(weakest).knowsClearly(PublicDemoTrait.patience)) {
          next = next.withKnowledge(
            weakest,
            (k) => k.reveal([
              PublicDemoTrait.patience,
            ], PublicDemoTraitClarity.clear),
          );
        }
      } else {
        for (final id in stay) {
          bump(id, -PublicDemoReturnDayActivity.farewellDelta);
        }
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.returnDay,
            text: '退職する人が挨拶なしで去った。残る人の満足度が少し下がった',
          ),
        );
      }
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
