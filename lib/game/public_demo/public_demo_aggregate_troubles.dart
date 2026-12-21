part of 'public_demo_aggregate.dart';

/// トラブルイベント（Owner決定 2026-12-18）の操作.
///
/// 結果は月末の締めで出る（[_afterCloseManagement] の中）。来月のトラブルの
/// 抽選は [_closeTroubles]。数値と表は [PublicDemoTroubles] /
/// [PublicDemoTroubleKind].
extension PublicDemoTroubleCommands on PublicDemoAggregate {
  PublicDemoTroubles get troubles => management.troubles;

  PublicDemoAggregate _withTroubles(
    PublicDemoTroubles next, {
    PublicDemoState? base,
    PublicDemoManagementState? managed,
  }) => _copyWith(
    state: (base ?? state).withManagement(
      (managed ?? management).copyWith(troubles: next),
    ),
  );

  /// 今月起きていて、まだ対応を選んでいないトラブル.
  List<PublicDemoTrouble> get openTroubles => [
    for (final t in troubles.items)
      if (t.month == state.month &&
          !t.answered &&
          workflow.engineers.any((e) => e.id == t.engineerId))
        t,
  ];

  PublicDemoTrouble? troubleOf(String engineerId) =>
      troubles.troubleIn(engineerId, state.month);

  /// 今月、セキュリティ研修が効いているか.
  bool get securityTrained => troubles.trainedIn(state.month);

  int get _troubleScalePercent =>
      PublicDemoRandomEvent.moneyScalePercentFor(state);

  /// [response] を選んだときに払うお金（円）.
  int troubleCostOf(
    PublicDemoTrouble trouble,
    PublicDemoTroubleResponse response,
  ) => PublicDemoTroubles.costOf(
    trouble.kind,
    response,
    trained: securityTrained,
    scalePercent: _troubleScalePercent,
    certDamagePercent: PublicDemoPrivacy.leakDamagePercentIn(
      management,
      state.month,
    ),
  );

  /// 今月に使えるお金（その月の締めで精算するものを引いたあと）.
  int get _spendableCash => state.cash - management.eventCashFor(state.month);

  /// 費用 [cost] を今月使えるお金で払えるか. 0円以下は現金がマイナスでも払える.
  bool _canSpend(int cost) => cost <= 0 || cost <= _spendableCash;

  /// 本人が今月、参画している現場（なければ null）.
  PublicDemoAssignment? troubleSiteOf(String engineerId) {
    if (!workflow
        .assignedEngineerIds(month: state.month)
        .contains(engineerId)) {
      return null;
    }
    return workflow.assignments
        .where((a) => a.engineerId == engineerId && a.hasContractTerm)
        .firstOrNull;
  }

  /// 本人の現場の取引先（帳簿の取引先でなければ null）.
  String? troubleClientOf(String engineerId) {
    final site = troubleSiteOf(engineerId);
    if (site == null) return null;
    final clientId = PublicDemoAssignmentPricing.clientIdFor(state, site);
    return clientId != null && management.clientBook.trustOf(clientId) != null
        ? clientId
        : null;
  }

  /// この対応を選べない理由（選べるなら null）.
  String? troubleBlockReason(String engineerId, String responseId) {
    final trouble = troubleOf(engineerId);
    if (trouble == null) return '今は対象の出来事がありません';
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (trouble.answered) return 'もう答えた';
    final response = trouble.kind.responseFor(responseId);
    if (response == null) return 'この対応は選べない';
    if (response.usesAction && state.salesRemaining <= 0) {
      return '今月の行動は使い切り（来月回復）';
    }
    if (!_canSpend(troubleCostOf(trouble, response))) {
      return publicDemoShortCashReason(troubleCostOf(trouble, response));
    }
    return null;
  }

  /// 対応を選ぶ. 行動とお金は今、そのほかの結果は今月の締めで出る.
  PublicDemoAggregate respondToTrouble(String engineerId, String responseId) {
    if (troubleBlockReason(engineerId, responseId) != null) return this;
    final trouble = troubleOf(engineerId)!;
    final response = trouble.kind.responseFor(responseId)!;
    final cost = troubleCostOf(trouble, response);
    var m = management;
    if (cost > 0) m = m.withEventCash(state.month, cost);
    if (response.repaidNextMonth > 0 && state.month + 1 < state.runEndMonth) {
      m = m.withEventCash(state.month + 1, -response.repaidNextMonth);
    }
    final next = _withTroubles(
      troubles.withResponse(engineerId, state.month, responseId),
      base: response.usesAction ? state.useSalesSlot() : state,
      managed: m.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.trouble,
          engineerId: engineerId,
          text:
              '${_engineerName(engineerId)}の${trouble.kind.label}：'
              '${response.label}'
              '${cost > 0 ? '（${_manYen(cost)}）' : ''}',
        ),
      ),
    );
    return next;
  }

  /// 印のキー（'<印>:<社員id>'）の社員id.
  String _markOwner(String key) => key.substring(key.indexOf(':') + 1);

  String _manYen(int yen) => yen % 10000 == 0 ? '${yen ~/ 10000}万円' : '$yen円';

  // ---- セキュリティ研修 ----

  /// 今月、セキュリティ研修を勧めるか（効いていない月の、10月・年度のはじめの
  /// 4月（2年目以降）か、セキュリティのトラブルのあと）.
  bool get canOfferSecurityTraining {
    if (state.isCloseBlocked ||
        state.month >= state.runEndMonth ||
        workflow.engineers.isEmpty ||
        securityTrained ||
        troubles.trainedMonth == state.month) {
      return false;
    }
    final inYear = PublicDemoCalendar.monthOfYear(state.month);
    final regular =
        inYear == 10 ||
        (inYear == 4 && PublicDemoCalendar.yearOf(state.month) >= 2);
    return regular || troubles.incidentRecentIn(state.month);
  }

  int get securityTrainingCost =>
      (PublicDemoTroubles.trainingCost * _troubleScalePercent / 100).round();

  String? get securityTrainingBlockReason {
    if (!canOfferSecurityTraining) return '今は受けられない';
    if (!_canSpend(securityTrainingCost)) {
      return publicDemoShortCashReason(securityTrainingCost);
    }
    return null;
  }

  /// セキュリティ研修を受けさせる（行動は使わない）. 来月から1年、
  /// セキュリティのトラブルが起きにくく、被害も小さくなる.
  PublicDemoAggregate trainSecurity() {
    if (securityTrainingBlockReason != null) return this;
    final cost = securityTrainingCost;
    return _withTroubles(
      troubles.copyWith(trainedMonth: state.month),
      managed: management
          .withEventCash(state.month, cost)
          .withEvent(
            PublicDemoManagementEvent(
              month: state.month,
              kind: PublicDemoManagementEventKind.securityTraining,
              text:
                  'セキュリティ研修を受けさせた（${_manYen(cost)}）。'
                  '来月から1年、情報漏洩・端末紛失が起きにくく、被害も小さくなる',
            ),
          ),
    );
  }

  // ---- 締め ----

  /// 締めの終わりに: 来月のトラブルを抽選し、片付いたものを消す.
  /// 戻り値は新しい帳簿と、分かった特性（社員id → 素行／勤怠）.
  (PublicDemoTroubles, Map<String, PublicDemoTrait>) _closeTroubles({
    required PublicDemoTroubles troubles,
    required int month,
    required bool yearEnd,
    required Set<String> departedIds,
    required PublicDemoState nextState,
    required PublicDemoWorkflowState nextWorkflow,
    required PublicDemoPendingTeamContract? pending,
    required List<PublicDemoManagementEvent> events,
  }) {
    final next = month + 1;
    final kept = <PublicDemoTrouble>[
      for (final t in troubles.items)
        if (t.month > month && !departedIds.contains(t.engineerId)) t,
    ];
    var result = troubles;
    final revealed = <String, PublicDemoTrait>{};
    if (!yearEnd &&
        next < state.runEndMonth &&
        next > PublicDemoSatisfaction.firstEffectiveMonth) {
      final assignedNext = nextWorkflow.assignedEngineerIds(month: next);
      final hits = <(PublicDemoTroubleKind, String)>[];
      for (final engineer in nextWorkflow.engineers) {
        final id = engineer.id;
        final last = troubles.lastMonths[id];
        if ((last != null && next - last < PublicDemoTroubles.cooldownMonths) ||
            (pending?.memberIds.contains(id) ?? false) ||
            nextState.management.isTransferredToSales(id)) {
          continue;
        }
        final traits = traitsOf(id);
        final onSite = assignedNext.contains(id);
        for (final kind in PublicDemoTroubleKind.values) {
          if (kind.onSite && !onSite) continue;
          final band = traits.bandOf(
            kind.trigger == PublicDemoTroubleTrigger.conduct
                ? PublicDemoTrait.conduct
                : PublicDemoTrait.attendance,
          );
          final bp = troubles.chanceBp(
            kind: kind,
            band: band,
            engineerId: id,
            month: next,
            certChancePercent: PublicDemoPrivacy.leakChancePercentIn(
              nextState.management,
              next,
            ),
          );
          if (PublicDemoTroubles.roll(
            runSeed: runSeed,
            month: month,
            engineerId: id,
            kind: kind,
            bp: bp,
          )) {
            hits.add((kind, id));
          }
        }
      }
      if (hits.isNotEmpty) {
        // 当たったうちから、決まった順で人数に応じた件数まで選ぶ（同じ人は1件）.
        hits.sort(
          (a, b) =>
              PublicDemoTroubles.pickOrder(
                runSeed: runSeed,
                month: month,
                engineerId: a.$2,
                kind: a.$1,
              ).compareTo(
                PublicDemoTroubles.pickOrder(
                  runSeed: runSeed,
                  month: month,
                  engineerId: b.$2,
                  kind: b.$1,
                ),
              ),
        );
        final cap = PublicDemoTroubles.monthlyCap(
          nextWorkflow.engineers.length,
        );
        final picked = <String>{};
        for (final (kind, id) in hits) {
          if (picked.length >= cap) break;
          if (!picked.add(id)) continue;
          kept.add(PublicDemoTrouble(engineerId: id, kind: kind, month: next));
          result = result.copyWith(
            lastMonths: {...result.lastMonths, id: next},
            lastSecurityMonth: kind.isSecurity
                ? next
                : result.lastSecurityMonth,
          );
          revealed[id] = kind.trigger == PublicDemoTroubleTrigger.conduct
              ? PublicDemoTrait.conduct
              : PublicDemoTrait.attendance;
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.trouble,
              engineerId: id,
              text:
                  '${_engineerName(id)}に「${kind.label}」：${kind.story}'
                  '（来月中に対応を決める）',
            ),
          );
        }
      }
    }
    final stillHere = {for (final e in nextWorkflow.engineers) e.id};
    return (
      result.copyWith(
        items: kept,
        lastMonths: {
          for (final entry in result.lastMonths.entries)
            if (stillHere.contains(entry.key) &&
                !departedIds.contains(entry.key))
              entry.key: entry.value,
        },
        marks: {
          for (final entry in result.marks.entries)
            if (stillHere.contains(_markOwner(entry.key)) &&
                !departedIds.contains(_markOwner(entry.key)))
              entry.key: entry.value,
        },
      ),
      revealed,
    );
  }
}
