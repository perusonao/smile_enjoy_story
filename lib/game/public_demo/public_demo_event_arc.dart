import 'public_demo_candidate_archetype.dart';
import 'public_demo_client_bankruptcy.dart';
import 'public_demo_random_event.dart';
import 'public_demo_rng.dart';
import 'public_demo_satisfaction.dart';
import 'public_demo_state.dart';
import 'public_demo_troubles.dart';
import 'public_demo_workflow_state.dart';

/// 兆候のある出来事（Owner決定 2027-01-01: 単価改定・副業相談・支払い遅延・
/// 採用市場）.
///
/// この4件は月の抽選（[PublicDemoRandomEvent.draw]）には入らず、次の2か月で
/// 起きる。
/// 1. 兆候の月: 締めで [PublicDemoEventSign] を1件だけ立てる。プレイヤーは
///    行動1回で「備える」ことができる。
/// 2. 本番の月: 次の締めで、その兆候の出来事が月の出来事になる。備えと今の
///    状態で好転する亜種（[PublicDemoRandomEventInstance.good]）が出る。
///
/// 同月に重ならないこと: 兆候は、その月の出来事が4件のどれでもなく、翌月が
/// 本番を出せる月のときにだけ立てる。1か月に兆候か本番のどちらか1つ。
///
/// 抽選はすべて (runSeed, 月) から決まり、読み直しても変わらない。
class PublicDemoEventArc {
  const PublicDemoEventArc._();

  static const Set<PublicDemoRandomEventKind> kinds = {
    PublicDemoRandomEventKind.rateRevision,
    PublicDemoRandomEventKind.sideJobRequest,
    PublicDemoRandomEventKind.latePayment,
    PublicDemoRandomEventKind.hiringMarket,
  };

  /// 本番を出す暦の月。10月は山場、11月は社員旅行があるので出さない。
  static const Set<int> eventMonthsOfYear = {7, 8, 9, 12, 14};

  /// 兆候が立つ確率（％。立てられる月ごと）.
  static const int signChancePercent = 40;

  /// 好転する確率（％）: 基本・備えたとき・状態がよいときの上乗せ.
  static const int goodBasePercent = 15;
  static const int goodPreparedBonus = 25;
  static const int goodConditionBonus = 10;

  /// 取引を撤退・停止した客先が、案件を出さなくなる月数.
  static const int suspensionMonths = 3;

  /// 採用市場の波の長さ（本番の翌月から）.
  static const int hiringWaveMonths = 3;
  static const int hiringWaveRollBonus = 20;
  static const int hiringWaitRollBonus = 25;
  static const int hiringWaveSalaryPremium = 20000;

  /// [state] の月（締めのあとの新しい月）に立てる兆候（なければ null）.
  ///
  /// [taken] は今年もう起きた・兆候が出た種類、[monthHasArc] はこの月の
  /// 出来事が4件のどれかのとき。
  static PublicDemoEventSign? drawSign({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required Set<PublicDemoRandomEventKind> taken,
    required bool monthHasArc,
  }) {
    if (!PublicDemoRandomEvent.enabled || monthHasArc) return null;
    final month = state.month;
    final next = month + 1;
    if (!eventMonthsOfYear.contains(PublicDemoCalendar.monthOfYear(next)) ||
        next > state.runEndMonth) {
      return null;
    }
    final random = PublicDemoRng.random(
      runSeed: state.runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.randomEvent,
      identifier: 'sign',
    );
    if (random.nextInt(100) >= signChancePercent) return null;
    final candidates = <PublicDemoEventSign>[
      for (final kind in PublicDemoRandomEventKind.values)
        if (kinds.contains(kind) && !taken.contains(kind))
          ?_signFor(kind, state, workflow, random.nextInt(1 << 20)),
    ];
    return candidates.isEmpty
        ? null
        : candidates[random.nextInt(candidates.length)];
  }

  static PublicDemoEventSign? _signFor(
    PublicDemoRandomEventKind kind,
    PublicDemoState state,
    PublicDemoWorkflowState workflow,
    int pick,
  ) {
    final eventMonth = state.month + 1;
    T? one<T>(List<T> list) => list.isEmpty ? null : list[pick % list.length];
    switch (kind) {
      case PublicDemoRandomEventKind.rateRevision:
      case PublicDemoRandomEventKind.latePayment:
        // 本番の月より後まで続く契約だけ（その月で切れる契約は、いつもの更新が
        // 優先されて出来事の答えが効かない）.
        final target = one(_clientTargets(kind, state, workflow, eventMonth));
        return target == null
            ? null
            : PublicDemoEventSign(
                kind: kind,
                eventMonth: eventMonth,
                clientEngineerId: target,
              );
      case PublicDemoRandomEventKind.sideJobRequest:
        final target = one(_sideJobTargets(state, workflow));
        return target == null
            ? null
            : PublicDemoEventSign(
                kind: kind,
                eventMonth: eventMonth,
                targetId: target,
              );
      case PublicDemoRandomEventKind.hiringMarket:
        // 今採る相手が残っている年内だけ（1〜3月は入社が年度をまたぐ）.
        if (PublicDemoCalendar.monthOfYear(eventMonth) > 12) return null;
        final key = one(openArchetypes(state));
        return key == null || _staff(state, workflow).isEmpty
            ? null
            : PublicDemoEventSign(
                kind: kind,
                eventMonth: eventMonth,
                archetypeKey: key,
              );
      default:
        return null;
    }
  }

  /// 兆候 [sign] の本番。状況が変わって相手がいなくなっていれば null。
  /// [billedIds] は直前の締めで請求した人（支払い遅延は今月入る代金が要る）.
  static PublicDemoRandomEventInstance? instanceFor({
    required PublicDemoEventSign sign,
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required Set<String> billedIds,
    Set<String> busyIds = const {},
  }) {
    if (state.month != sign.eventMonth) return null;
    final kind = sign.kind;
    var members = const <String>[];
    var target = sign.targetId;
    final client = sign.clientEngineerId;
    var archetype = sign.archetypeKey;
    var condition = false;
    switch (kind) {
      case PublicDemoRandomEventKind.rateRevision:
        if (!_clientTargets(
          kind,
          state,
          workflow,
          state.month,
        ).contains(client)) {
          return null;
        }
        condition = _relation(workflow, client) >= 70;
      case PublicDemoRandomEventKind.latePayment:
        if (state.month >= state.runEndMonth ||
            !billedIds.contains(client) ||
            !_clientTargets(
              kind,
              state,
              workflow,
              state.month,
            ).contains(client)) {
          return null;
        }
        condition = _relation(workflow, client) >= 70;
      case PublicDemoRandomEventKind.sideJobRequest:
        if (busyIds.contains(target) ||
            !_sideJobTargets(state, workflow).contains(target)) {
          return null;
        }
        condition =
            (PublicDemoSatisfaction.byEngineerId(
                  state: state,
                  workflow: workflow,
                )[target] ??
                50) >=
            60;
      case PublicDemoRandomEventKind.hiringMarket:
        members = _staff(state, workflow);
        final open = openArchetypes(state);
        if (members.isEmpty || open.isEmpty) return null;
        if (!open.contains(archetype)) archetype = open.first;
        condition = state.management.reputation >= 60;
      default:
        return null;
    }
    final chance =
        goodBasePercent +
        (sign.prepared ? goodPreparedBonus : 0) +
        (condition ? goodConditionBonus : 0);
    final good =
        PublicDemoRng.random(
          runSeed: state.runSeed,
          month: state.month,
          namespace: PublicDemoRngNamespace.randomEvent,
          identifier: 'variant:${kind.name}',
        ).nextInt(100) <
        chance;
    return PublicDemoRandomEventInstance(
      kind: kind,
      month: state.month,
      targetId: target,
      clientEngineerId: client,
      clientId: sign.kind == PublicDemoRandomEventKind.rateRevision ||
              sign.kind == PublicDemoRandomEventKind.latePayment
          ? _clientIdOf(state, workflow, client)
          : null,
      archetypeKey: archetype,
      memberIds: List.unmodifiable(members),
      good: good,
      prepared: sign.prepared,
    );
  }

  static int _relation(PublicDemoWorkflowState workflow, String? id) =>
      workflow.assignments
          .where((a) => a.engineerId == id)
          .firstOrNull
          ?.clientRelation ??
      50;

  static String? _clientIdOf(
    PublicDemoState state,
    PublicDemoWorkflowState workflow,
    String? id,
  ) {
    final assignment = workflow.assignments
        .where((a) => a.engineerId == id)
        .firstOrNull;
    return assignment == null
        ? null
        : PublicDemoClientBankruptcy.clientOf(state, assignment);
  }

  /// 単価改定・支払い遅延の相手になれる人。取引先の倒産の兆しが出ている
  /// 客先は、そちらの話と混ざるので除く。
  static List<String> _clientTargets(
    PublicDemoRandomEventKind kind,
    PublicDemoState state,
    PublicDemoWorkflowState workflow,
    int continuingAfter,
  ) {
    final billing = workflow.assignedEngineerIds(month: state.month);
    final omen = PublicDemoClientBankruptcy.activeOmen(
      state.management.clientBook,
    );
    return [
      for (final engineer in workflow.engineers)
        if (billing.contains(engineer.id))
          if (workflow.assignments
                  .where(
                    (a) => a.engineerId == engineer.id && a.hasContractTerm,
                  )
                  .firstOrNull
              case final a?
              when a.monthlyRate != null &&
                  (kind != PublicDemoRandomEventKind.latePayment ||
                      a.monthlyRate! >=
                          PublicDemoRandomEvent.latePaymentAmount) &&
                  (a.contractEndMonth ?? 0) > continuingAfter &&
                  (omen == null ||
                      PublicDemoClientBankruptcy.clientOf(state, a) !=
                          omen.clientId))
            engineer.id,
    ];
  }

  static List<String> _sideJobTargets(
    PublicDemoState state,
    PublicDemoWorkflowState workflow,
  ) => [
    for (final engineer in workflow.engineers)
      if (!PublicDemoSatisfaction.isFounder(engineer.id) &&
          !state.management.isTransferredToSales(engineer.id) &&
          !state.management.troubles.markedIn(
            PublicDemoTroubles.markDeclared,
            engineer.id,
            state.month,
          ))
        engineer.id,
  ];

  static List<String> _staff(
    PublicDemoState state,
    PublicDemoWorkflowState workflow,
  ) => [
    for (final engineer in workflow.engineers)
      if (!PublicDemoSatisfaction.isFounder(engineer.id) &&
          !state.management.isTransferredToSales(engineer.id))
        engineer.id,
  ];

  /// まだ会っていない名指しの候補.
  static List<String> openArchetypes(PublicDemoState state) => [
    for (final archetype in PublicDemoCandidateArchetype.all)
      if (!state.management.metArchetypes.contains(archetype.key))
        archetype.key,
  ];

  // ------------------------------------------------------------------
  // 出来事のあとに残る効き（保存済みの出来事と答えから作り直す）
  // ------------------------------------------------------------------

  /// [month] に効いている採用市場の波（なければ null）. [waited] は「待つ」を
  /// 選んだ回、[good] は優秀な人が流れてくる回.
  static ({bool waited, bool good})? hiringWaveIn(
    Map<String, PublicDemoRandomEventInstance> events,
    Map<String, String> choices,
    int month,
  ) {
    for (var back = 1; back <= hiringWaveMonths; back++) {
      final event = events['${month - back}'];
      if (event?.kind == PublicDemoRandomEventKind.hiringMarket) {
        return (
          waited: choices['${month - back}'] == 'wait',
          good: event!.good,
        );
      }
    }
    return null;
  }

  /// [month] に案件を出さない客先（撤退・取引停止のあと）.
  static Set<String> suspendedClientIds(
    Map<String, PublicDemoRandomEventInstance> events,
    Map<String, String> choices,
    int month,
  ) => {
    for (var back = 1; back <= suspensionMonths; back++)
      if (events['${month - back}'] case final event?
          when event.clientId != null &&
              (choices['${month - back}'] == 'withdraw' ||
                  choices['${month - back}'] == 'stop'))
        event.clientId!,
  };
}

/// 兆候: 翌月の出来事の予告。
class PublicDemoEventSign {
  const PublicDemoEventSign({
    required this.kind,
    required this.eventMonth,
    this.targetId,
    this.clientEngineerId,
    this.archetypeKey,
    this.prepared = false,
  });

  final PublicDemoRandomEventKind kind;

  /// 本番が起きる月（兆候の月の翌月）.
  final int eventMonth;
  final String? targetId;
  final String? clientEngineerId;
  final String? archetypeKey;

  /// 行動1回で備えたか.
  final bool prepared;

  PublicDemoEventSign markPrepared() => PublicDemoEventSign(
    kind: kind,
    eventMonth: eventMonth,
    targetId: targetId,
    clientEngineerId: clientEngineerId,
    archetypeKey: archetypeKey,
    prepared: true,
  );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'eventMonth': eventMonth,
    if (targetId != null) 'targetId': targetId,
    if (clientEngineerId != null) 'clientEngineerId': clientEngineerId,
    if (archetypeKey != null) 'archetypeKey': archetypeKey,
    if (prepared) 'prepared': true,
  };

  factory PublicDemoEventSign.fromJson(Map<String, dynamic> json) {
    final kind = PublicDemoRandomEventKind.fromName(json['kind']);
    final month = json['eventMonth'];
    final target = json['targetId'];
    final client = json['clientEngineerId'];
    final archetype = json['archetypeKey'];
    final prepared = json['prepared'] ?? false;
    if (kind == null ||
        !PublicDemoEventArc.kinds.contains(kind) ||
        month is! int ||
        (target != null && target is! String) ||
        (client != null && client is! String) ||
        (archetype != null && archetype is! String) ||
        prepared is! bool) {
      throw const FormatException('Invalid event sign');
    }
    return PublicDemoEventSign(
      kind: kind,
      eventMonth: month,
      targetId: target as String?,
      clientEngineerId: client as String?,
      archetypeKey: archetype as String?,
      prepared: prepared,
    );
  }
}
