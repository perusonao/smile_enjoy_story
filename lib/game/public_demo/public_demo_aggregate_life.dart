part of 'public_demo_aggregate.dart';

/// 社員の私生活エピソード（Owner決定 2026-12-20）の操作.
///
/// 結果は月末の締めで出る（[_resolveLife]）。来月のエピソードの抽選は
/// [_closeLife]。数値と表は [PublicDemoLife] / [PublicDemoLifeKind].
extension PublicDemoLifeCommands on PublicDemoAggregate {
  PublicDemoLife get life => management.journey.life;

  PublicDemoAggregate _withLife(
    PublicDemoLife next, {
    PublicDemoState? base,
    PublicDemoManagementState? managed,
  }) {
    final m = managed ?? management;
    return _copyWith(
      state: (base ?? state).withManagement(
        m.copyWith(journey: m.journey.copyWith(life: next)),
      ),
    );
  }

  /// 今月起きていて、まだ対応を選んでいない私生活エピソード.
  List<PublicDemoLifeEpisode> get openLifeEpisodes => [
    for (final e in life.items)
      if (e.month == state.month &&
          !e.answered &&
          workflow.engineers.any((x) => x.id == e.engineerId))
        e,
  ];

  PublicDemoLifeEpisode? lifeEpisodeOf(String engineerId) =>
      life.episodeIn(engineerId, state.month);

  /// [response] を選んだときに払うお金（円）.
  int lifeCostOf(PublicDemoLifeResponse response) => response.cash == 0
      ? 0
      : (response.cash * _troubleScalePercent / 100).round();

  /// この対応を選べない理由（選べるなら null）.
  String? lifeBlockReason(String engineerId, String responseId) {
    final episode = lifeEpisodeOf(engineerId);
    if (episode == null) return '今は対象の出来事がありません';
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (episode.answered) return 'もう答えた';
    final response = episode.kind.responseFor(responseId);
    if (response == null) return 'この対応は選べない';
    if (response.usesAction && state.salesRemaining <= 0) {
      return '今月の行動を使い切りました。月を進めると回復します';
    }
    if (lifeCostOf(response) > _spendableCash) {
      return publicDemoShortCashReason(lifeCostOf(response));
    }
    return null;
  }

  /// 対応を選ぶ. 行動とお金は今、満足度などの結果は今月の締めで出る.
  PublicDemoAggregate respondToLife(String engineerId, String responseId) {
    if (lifeBlockReason(engineerId, responseId) != null) return this;
    final episode = lifeEpisodeOf(engineerId)!;
    final response = episode.kind.responseFor(responseId)!;
    final cost = lifeCostOf(response);
    var m = management;
    if (cost > 0) m = m.withEventCash(state.month, cost);
    return _withLife(
      life.withResponse(engineerId, state.month, responseId),
      base: response.usesAction ? state.useSalesSlot() : state,
      managed: m.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.journey,
          engineerId: engineerId,
          text:
              '${_engineerName(engineerId)}の${episode.kind.label}：'
              '${response.label}'
              '${cost > 0 ? '（${_manYen(cost)}）' : ''}',
        ),
      ),
    );
  }

  // ---- 締め ----

  /// 今月のエピソードの結果を締めに反映する（満足度・退職予兆・勤怠の問題）.
  /// 選ばなかったものは「何もしない」と同じ. [deltas]・[forcedWarnings]・
  /// [events] は呼び出し側のものに書き足す.
  PublicDemoManagementState _resolveLife({
    required PublicDemoManagementState m,
    required int month,
    required PublicDemoWorkflowState nextWorkflow,
    required Map<String, int> deltas,
    required Set<String> forcedWarnings,
    required List<PublicDemoManagementEvent> events,
  }) {
    var result = m;
    for (final e in m.journey.life.items) {
      if (e.month != month) continue;
      final id = e.engineerId;
      if (!nextWorkflow.engineers.any((x) => x.id == id)) continue;
      final r = e.response;
      if (r.satisfaction != 0) {
        deltas[id] = (deltas[id] ?? 0) + r.satisfaction;
      }
      if (r.forcesWarning) forcedWarnings.add(id);
      if (r.attendanceIssue) {
        result = result.copyWith(
          attendanceIssueMonths: {...result.attendanceIssueMonths, id: month},
        );
      }
      String signed(int v) => v > 0 ? '+$v' : '$v';
      final effects = [
        if (r.satisfaction != 0) '満足度${signed(r.satisfaction)}',
        if (r.forcesWarning) '退職の予兆が出た',
        if (r.attendanceIssue) '本業に響いている',
      ];
      events.add(
        PublicDemoManagementEvent(
          month: month,
          kind: PublicDemoManagementEventKind.journey,
          engineerId: id,
          text:
              '${_engineerName(id)}の${e.kind.label}：'
              '${e.answered ? '「${r.label}」で対応' : '対応を決めないまま月末になった'}'
              '${effects.isEmpty ? '' : '（${effects.join('・')}）'}',
        ),
      );
    }
    return result;
  }

  /// 締めの終わりに: 来月のエピソードを抽選し、片付いたものを消す.
  /// 月に1件まで、同じ人は [PublicDemoLife.cooldownMonths] か月あける.
  PublicDemoManagementState _closeLife({
    required PublicDemoManagementState m,
    required PublicDemoTroubles troubles,
    required int month,
    required bool yearEnd,
    required Set<String> departedIds,
    required PublicDemoState nextState,
    required PublicDemoWorkflowState nextWorkflow,
    required PublicDemoPendingTeamContract? pending,
    required List<PublicDemoManagementEvent> events,
  }) {
    final current = m.journey.life;
    final next = month + 1;
    final kept = <PublicDemoLifeEpisode>[
      for (final e in current.items)
        if (e.month > month && !departedIds.contains(e.engineerId)) e,
    ];
    var lastMonths = current.lastMonths;
    if (!yearEnd &&
        next < state.runEndMonth &&
        next > PublicDemoSatisfaction.firstEffectiveMonth) {
      final hits = <(PublicDemoLifeKind, String)>[];
      for (final engineer in nextWorkflow.engineers) {
        final id = engineer.id;
        final last = lastMonths[id];
        if ((last != null && next - last < PublicDemoLife.cooldownMonths) ||
            (pending?.memberIds.contains(id) ?? false) ||
            nextState.management.isTransferredToSales(id) ||
            troubles.items.any((t) => t.engineerId == id && t.month == next) ||
            m.nurture.episodes.any(
              (x) => x.engineerId == id && x.month == next,
            )) {
          continue;
        }
        final ambition = traitsOf(id).bandOf(PublicDemoTrait.ambition);
        for (final kind in PublicDemoLifeKind.values) {
          if (kind.skipsFounder && PublicDemoSatisfaction.isFounder(id)) {
            continue;
          }
          if (PublicDemoLife.roll(
            runSeed: runSeed,
            month: month,
            engineerId: id,
            kind: kind,
            bp: kind.bpFor(ambition),
          )) {
            hits.add((kind, id));
          }
        }
      }
      if (hits.isNotEmpty) {
        int order((PublicDemoLifeKind, String) h) => PublicDemoLife.pickOrder(
          runSeed: runSeed,
          month: month,
          engineerId: h.$2,
          kind: h.$1,
        );
        hits.sort((a, b) => order(a).compareTo(order(b)));
        final (kind, id) = hits.first;
        kept.add(
          PublicDemoLifeEpisode(engineerId: id, kind: kind, month: next),
        );
        lastMonths = {...lastMonths, id: next};
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.journey,
            engineerId: id,
            text:
                '${_engineerName(id)}に「${kind.label}」：${kind.story}'
                '（来月中に対応を決める）',
          ),
        );
      }
    }
    final stillHere = {for (final e in nextWorkflow.engineers) e.id};
    final life = current.copyWith(
      items: kept,
      lastMonths: {
        for (final entry in lastMonths.entries)
          if (stillHere.contains(entry.key) && !departedIds.contains(entry.key))
            entry.key: entry.value,
      },
    );
    return m.copyWith(journey: m.journey.copyWith(life: life));
  }
}
