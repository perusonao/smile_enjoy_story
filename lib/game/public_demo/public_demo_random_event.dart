import 'public_demo_assignment.dart';
import 'public_demo_candidate_archetype.dart';
import 'public_demo_contract.dart';
import 'public_demo_rng.dart';
import 'public_demo_sales.dart';
import 'public_demo_satisfaction.dart';
import 'public_demo_stage4_rules.dart';
import 'public_demo_state.dart';
import 'public_demo_workflow_state.dart';

/// 再設計 第4段階: 月1件のランダムイベント（10種）.
///
/// 7・8・9・11・12・2月（内部月 7, 8, 9, 11, 12, 14）に1件ずつ起きる。山場の
/// 月（5・6・10・1・3月）と4月には出さない。前月の締めで、その時点の会社の
/// 状態に合うものから1件を引いて保存し、その月のうちに判断する。判断しない
/// まま締めると「選ばない場合」が効く。
///
/// 悪い出来事は、行動（手番）かお金で避けるか軽くできる。金額は月10〜30万円
/// 規模。お金の出入りはその月の締めで精算する（借入だけはその場で入金）.
enum PublicDemoRandomEventKind {
  poachRumor('引き抜きの噂', isBad: true),
  referral('紹介の候補者', isBad: false),
  illness('体調不良', isBad: true),
  certification('資格取得', isBad: false),
  budgetCut('予算削減の打診', isBad: true),
  staffRequest('増員の要請', isBad: false),
  fireSupport('炎上案件の応援', isBad: false),
  earlyEnd('案件の早期終了', isBad: true),
  taxAdvice('税理士の提案', isBad: false),
  extraLoan('銀行の追加融資案内', isBad: false);

  const PublicDemoRandomEventKind(this.title, {required this.isBad});

  final String title;
  final bool isBad;

  static PublicDemoRandomEventKind? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// One event drawn for a month.
class PublicDemoRandomEventInstance {
  const PublicDemoRandomEventInstance({
    required this.kind,
    required this.month,
    this.targetId,
    this.clientEngineerId,
    this.archetypeKey,
  });

  final PublicDemoRandomEventKind kind;
  final int month;

  /// The engineer the event is about (引き抜き・体調・資格・増員/応援で出す人).
  final String? targetId;

  /// The engineer whose client the event is about (予算削減・増員・応援・
  /// 早期終了). Their assignment is the client.
  final String? clientEngineerId;

  /// 紹介の候補者: which named candidate is introduced.
  final String? archetypeKey;

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'month': month,
    if (targetId != null) 'targetId': targetId,
    if (clientEngineerId != null) 'clientEngineerId': clientEngineerId,
    if (archetypeKey != null) 'archetypeKey': archetypeKey,
  };

  factory PublicDemoRandomEventInstance.fromJson(Map<String, dynamic> json) {
    final kind = PublicDemoRandomEventKind.fromName(json['kind']);
    final month = json['month'];
    final target = json['targetId'];
    final client = json['clientEngineerId'];
    final archetype = json['archetypeKey'];
    if (kind == null ||
        month is! int ||
        (target != null && target is! String) ||
        (client != null && client is! String) ||
        (archetype != null && archetype is! String)) {
      throw const FormatException('Invalid random event');
    }
    return PublicDemoRandomEventInstance(
      kind: kind,
      month: month,
      targetId: target as String?,
      clientEngineerId: client as String?,
      archetypeKey: archetype as String?,
    );
  }
}

/// Success chance band shown on the decision sheet.
enum PublicDemoEventChance {
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoEventChance(this.label);

  final String label;

  static PublicDemoEventChance of(int percent) => percent >= 75
      ? high
      : percent >= 50
      ? medium
      : low;
}

/// What an option (or leaving the event alone) does.
class PublicDemoRandomEventEffect {
  const PublicDemoRandomEventEffect({
    this.satisfaction = const {},
    this.reputation = 0,
    this.relation = const {},
    this.rate = const {},
    this.endContract = const {},
    this.extendContract = const {},
    this.cashAtClose = 0,
    this.laterCash = 0,
    this.laterCashMonth,
    this.loan = 0,
    this.startStaffContract = false,
    this.addsReferral = false,
    required this.text,
  });

  /// Engineer id → satisfaction change.
  final Map<String, int> satisfaction;
  final int reputation;

  /// Engineer id (their assignment's client) → relation change.
  final Map<String, int> relation;

  /// Engineer id → monthly unit price change (¥).
  final Map<String, int> rate;

  /// Contracts that end at this month's close.
  final Set<String> endContract;

  /// Contracts renewed now for another term, with this unit price change.
  final Map<String, int> extendContract;

  /// Paid at this month's close (negative = received).
  final int cashAtClose;

  /// Paid at [laterCashMonth]'s close (negative = received).
  final int laterCash;
  final int? laterCashMonth;

  /// Borrowed now (cash in, owed).
  final int loan;

  final bool startStaffContract;
  final bool addsReferral;

  /// Player-facing result line.
  final String text;
}

/// One choice on the event's decision sheet.
class PublicDemoRandomEventOption {
  const PublicDemoRandomEventOption({
    required this.id,
    required this.label,
    required this.outcome,
    this.cost = 0,
    this.usesTurn = false,
    this.chancePercent,
    this.chanceReason,
    this.failOutcome,
    this.disabledReason,
  });

  final String id;
  final String label;

  /// What happens (on success, when it can fail).
  final String outcome;
  final String? failOutcome;

  /// ¥ paid at the month's close (negative = received). 0 = free.
  final int cost;
  final bool usesTurn;

  /// `null` = it always works (no success chance shown).
  final int? chancePercent;
  final String? chanceReason;
  final String? disabledReason;

  PublicDemoEventChance? get chance =>
      chancePercent == null ? null : PublicDemoEventChance.of(chancePercent!);
}

class PublicDemoRandomEvent {
  const PublicDemoRandomEvent._();

  static const Set<int> eventMonths = {7, 8, 9, 11, 12, 14};

  static const String failSuffix = ':fail';

  static bool get enabled => PublicDemoStage4Rules.randomEventsEnabled;

  // ------------------------------------------------------------------
  // 抽選
  // ------------------------------------------------------------------

  /// Draws the event of [state]'s month (the state right after the
  /// previous month's close), or `null` when the month has none or no
  /// event fits the company.
  static PublicDemoRandomEventInstance? draw({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required Iterable<PublicDemoRandomEventKind> alreadyHappened,
    required int reputation,
  }) {
    final month = state.month;
    if (!enabled || !eventMonths.contains(month)) return null;
    final random = PublicDemoRng.random(
      runSeed: state.runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.randomEvent,
      identifier: 'draw',
    );
    final happened = alreadyHappened.toSet();
    final candidates = <PublicDemoRandomEventInstance>[];
    for (final kind in PublicDemoRandomEventKind.values) {
      if (happened.contains(kind)) continue;
      final instance = _candidateFor(
        kind: kind,
        state: state,
        workflow: workflow,
        reputation: reputation,
        randomPick: random.nextInt(1 << 20),
      );
      if (instance != null) candidates.add(instance);
    }
    if (candidates.isEmpty) return null;
    return candidates[random.nextInt(candidates.length)];
  }

  static PublicDemoRandomEventInstance? _candidateFor({
    required PublicDemoRandomEventKind kind,
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required int reputation,
    required int randomPick,
  }) {
    final month = state.month;
    final billing = workflow.assignedEngineerIds(month: month);
    final satisfaction = PublicDemoSatisfaction.byEngineerId(
      state: state,
      workflow: workflow,
    );
    final pendingMembers =
        state.management.pendingTeamContract?.memberIds ?? const <String>[];
    final working = [
      for (final engineer in workflow.engineers)
        if (billing.contains(engineer.id)) engineer.id,
    ];
    final waiting = [
      for (final engineer in workflow.engineers)
        if (!billing.contains(engineer.id) &&
            !pendingMembers.contains(engineer.id) &&
            !state.management.isTransferredToSales(engineer.id) &&
            engineer.stage != PublicDemoSalesStage.ordered)
          engineer.id,
    ];
    PublicDemoAssignment? assignmentOf(String id) => workflow.assignments
        .where((a) => a.engineerId == id && a.hasContractTerm)
        .firstOrNull;
    String? lowestOf(Iterable<String> ids) {
      String? best;
      var lowest = 1 << 30;
      for (final id in ids) {
        final value = satisfaction[id] ?? 50;
        if (value < lowest) {
          lowest = value;
          best = id;
        }
      }
      return best;
    }

    String? pick(List<String> ids) =>
        ids.isEmpty ? null : ids[randomPick % ids.length];

    PublicDemoRandomEventInstance make({
      String? target,
      String? client,
      String? archetype,
    }) => PublicDemoRandomEventInstance(
      kind: kind,
      month: month,
      targetId: target,
      clientEngineerId: client,
      archetypeKey: archetype,
    );

    switch (kind) {
      case PublicDemoRandomEventKind.poachRumor:
        final target = lowestOf([
          for (final id in working)
            if (!PublicDemoSatisfaction.isFounder(id) &&
                (satisfaction[id] ?? 50) < 65)
              id,
        ]);
        return target == null ? null : make(target: target);
      case PublicDemoRandomEventKind.referral:
        if (reputation < 50 || month > 12) return null;
        final met = state.management.metArchetypes;
        final open = [
          for (final archetype in PublicDemoCandidateArchetype.all)
            if (!met.contains(archetype.key)) archetype.key,
        ];
        final key = pick(open);
        return key == null ? null : make(archetype: key);
      case PublicDemoRandomEventKind.illness:
        final target = lowestOf([
          for (final id in working)
            if ((satisfaction[id] ?? 50) < 60 && assignmentOf(id) != null) id,
        ]);
        return target == null ? null : make(target: target, client: target);
      case PublicDemoRandomEventKind.certification:
        final target = pick([
          for (final engineer in workflow.engineers)
            if ((satisfaction[engineer.id] ?? 50) >= 35) engineer.id,
        ]);
        return target == null ? null : make(target: target);
      case PublicDemoRandomEventKind.budgetCut:
        final client = pick([
          for (final id in working)
            if (assignmentOf(id) case final a?
                when (a.monthlyRate ?? 0) >= 500000 &&
                    (a.contractEndMonth ?? 0) > month)
              id,
        ]);
        return client == null ? null : make(client: client);
      case PublicDemoRandomEventKind.staffRequest:
        if (waiting.isEmpty || month >= 14) return null;
        final client = pick([
          for (final id in working)
            if ((assignmentOf(id)?.clientRelation ?? 0) >= 55) id,
        ]);
        if (client == null) return null;
        return make(target: lowestOf(waiting) ?? waiting.first, client: client);
      case PublicDemoRandomEventKind.fireSupport:
        final client = pick([
          for (final id in working)
            if (assignmentOf(id) != null) id,
        ]);
        if (client == null) return null;
        return make(
          target: waiting.isEmpty ? null : waiting.first,
          client: client,
        );
      case PublicDemoRandomEventKind.earlyEnd:
        final client = pick([
          for (final id in working)
            if (assignmentOf(id) case final a?
                when a.contractEndMonth == month + 1 &&
                    (a.clientRelation ?? 0) < 70 &&
                    month + 1 < PublicDemoContract.fiscalYearLastMonth)
              id,
        ]);
        return client == null ? null : make(client: client);
      case PublicDemoRandomEventKind.taxAdvice:
        if (month < 9 || month > 14 || state.cash < 1500000) return null;
        return make();
      case PublicDemoRandomEventKind.extraLoan:
        if (!state.foundingLoanTaken ||
            month < 8 ||
            month > 13 ||
            state.cash >= 2500000) {
          return null;
        }
        return make();
    }
  }

  // ------------------------------------------------------------------
  // 選択肢
  // ------------------------------------------------------------------

  static const int extraLoanPrincipal = 2000000;
  static const int extraLoanFee = 40000;
  static const int taxRefund = 300000;
  static const int taxSmallRefund = 150000;

  static int _relationOf(PublicDemoWorkflowState workflow, String? id) =>
      workflow.assignments
          .where((a) => a.engineerId == id)
          .firstOrNull
          ?.clientRelation ??
      50;

  static String clientNameOf(PublicDemoWorkflowState workflow, String? id) =>
      workflow.assignments
          .where((a) => a.engineerId == id)
          .firstOrNull
          ?.projectName ??
      '客先';

  static String nameOf(PublicDemoWorkflowState workflow, String? id) =>
      workflow.engineers.where((e) => e.id == id).firstOrNull?.name ?? '';

  /// The options of [event] as they stand now (up to 3).
  static List<PublicDemoRandomEventOption> optionsFor({
    required PublicDemoRandomEventInstance event,
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
  }) {
    final sat = event.targetId == null
        ? 50
        : PublicDemoSatisfaction.byEngineerId(
                state: state,
                workflow: workflow,
              )[event.targetId] ??
              50;
    final relation = _relationOf(workflow, event.clientEngineerId);
    final relationReason = '客先との関係${publicDemoRelationLabel(relation)}';
    switch (event.kind) {
      case PublicDemoRandomEventKind.poachRumor:
        return [
          PublicDemoRandomEventOption(
            id: 'talk',
            label: '1on1で話す',
            usesTurn: true,
            chancePercent: sat >= 40 ? 85 : 65,
            chanceReason:
                '満足度$sat${sat >= 40 ? '。まだ話を聞いてくれる' : '。気持ちがかなり離れている'}',
            outcome: '残ってくれる（満足度+10）',
            failOutcome: '迷ったまま（満足度+4）',
          ),
          const PublicDemoRandomEventOption(
            id: 'allowance',
            label: '特別手当を出す',
            cost: 100000,
            outcome: '気持ちが戻る（満足度+7）',
          ),
        ];
      case PublicDemoRandomEventKind.referral:
        final archetype = PublicDemoCandidateArchetype.all
            .where((a) => a.key == event.archetypeKey)
            .firstOrNull;
        return [
          PublicDemoRandomEventOption(
            id: 'meet',
            label: '紹介料を払って会う',
            cost: 100000,
            outcome:
                '${archetype?.name ?? '候補者'}さんが応募者に加わる（希望${_man(archetype?.requestedMonthlySalary ?? 0)}）',
          ),
        ];
      case PublicDemoRandomEventKind.illness:
        return [
          const PublicDemoRandomEventOption(
            id: 'rest',
            label: '代わりを手配して休ませる',
            cost: 150000,
            outcome: '回復する（満足度+6、客先との関係が少し悪くなる）',
          ),
          PublicDemoRandomEventOption(
            id: 'lighten',
            label: '客先と業務量を相談する',
            usesTurn: true,
            chancePercent: relation >= 60 ? 80 : 50,
            chanceReason: relationReason,
            outcome: '仕事が減って持ち直す（満足度+5）',
            failOutcome: '減らせなかった（満足度+1、客先との関係が少し悪くなる）',
          ),
        ];
      case PublicDemoRandomEventKind.certification:
        final working = workflow
            .assignedEngineerIds(month: state.month)
            .contains(event.targetId);
        return [
          PublicDemoRandomEventOption(
            id: 'exam',
            label: '受験費を出す',
            cost: 80000,
            chancePercent: 60,
            chanceReason: '試験の合格率はおよそ6割',
            outcome: working ? '合格して単価+2万円・評判+3' : '合格して満足度+6・評判+3',
            failOutcome: '不合格（満足度+3）',
          ),
          const PublicDemoRandomEventOption(
            id: 'study',
            label: '業務時間で勉強させる',
            usesTurn: true,
            outcome: '満足度+5・評判+2',
          ),
        ];
      case PublicDemoRandomEventKind.budgetCut:
        final chance = relation >= 65
            ? 80
            : relation >= 45
            ? 55
            : 30;
        return [
          PublicDemoRandomEventOption(
            id: 'negotiate',
            label: '単価据え置きで交渉する',
            usesTurn: true,
            chancePercent: chance,
            chanceReason: relationReason,
            outcome: '単価はそのまま（客先との関係が少し良くなる）',
            failOutcome: '単価−3万円・客先との関係が少し悪くなる',
          ),
          const PublicDemoRandomEventOption(
            id: 'meetHalfway',
            label: '1万円だけ下げる',
            outcome: '単価−1万円・客先との関係が少し良くなる',
          ),
        ];
      case PublicDemoRandomEventKind.staffRequest:
        final name = nameOf(workflow, event.targetId);
        return [
          PublicDemoRandomEventOption(
            id: 'send',
            label: '$nameさんを出す',
            usesTurn: true,
            chancePercent: relation >= 65 ? 85 : 60,
            chanceReason: relationReason,
            outcome: '来月から3か月、入門単価で参画',
            failOutcome: '今回は見送られた（客先との関係が少し悪くなる）',
          ),
          const PublicDemoRandomEventOption(
            id: 'decline',
            label: '丁寧に断る',
            outcome: '客先との関係が少し悪くなる',
          ),
        ];
      case PublicDemoRandomEventKind.fireSupport:
        final clientName = nameOf(workflow, event.clientEngineerId);
        final waitingName = nameOf(workflow, event.targetId);
        return [
          PublicDemoRandomEventOption(
            id: 'stretch',
            label: '$clientNameさんが残業で応援',
            cost: -150000,
            outcome: '応援代+15万円・客先との関係が良くなる（満足度−8）',
          ),
          PublicDemoRandomEventOption(
            id: 'sendWaiting',
            label: event.targetId == null ? '待機の人を出す' : '$waitingNameさんを応援に出す',
            usesTurn: true,
            cost: -200000,
            outcome: '応援代+20万円・客先との関係が良くなる',
            disabledReason: event.targetId == null ? '待機している人がいない' : null,
          ),
        ];
      case PublicDemoRandomEventKind.earlyEnd:
        return [
          PublicDemoRandomEventOption(
            id: 'visit',
            label: '出向いて続けてもらう',
            usesTurn: true,
            chancePercent: relation >= 50 ? 75 : 45,
            chanceReason: relationReason,
            outcome: '契約を更新（客先との関係が良くなる）',
            failOutcome: '今月で終了',
          ),
          const PublicDemoRandomEventOption(
            id: 'discount',
            label: '2万円下げて続けてもらう',
            outcome: '単価−2万円で更新（客先との関係が少し良くなる）',
          ),
        ];
      case PublicDemoRandomEventKind.taxAdvice:
        return [
          const PublicDemoRandomEventOption(
            id: 'advisor',
            label: '顧問を頼む',
            cost: 120000,
            chancePercent: 85,
            chanceReason: '税理士の見立て。決算で戻りがある',
            outcome: '3月の決算で30万円戻る',
            failOutcome: '3月に12万円だけ戻る',
          ),
          const PublicDemoRandomEventOption(
            id: 'diy',
            label: '自分で調べてやる',
            usesTurn: true,
            chancePercent: 35,
            chanceReason: '慣れない手続き',
            outcome: '3月の決算で15万円戻る',
            failOutcome: '戻りなし',
          ),
        ];
      case PublicDemoRandomEventKind.extraLoan:
        return [
          const PublicDemoRandomEventOption(
            id: 'borrow',
            label: '200万円借りる',
            cost: extraLoanFee,
            outcome: 'すぐに200万円入金（保証料4万円、返済は創業融資と同じ月10万円）',
          ),
        ];
    }
  }

  /// What happens when the month closes with no choice.
  static String ifDeclinedFor(PublicDemoRandomEventKind kind) => switch (kind) {
    PublicDemoRandomEventKind.poachRumor => '満足度−10・評判−2',
    PublicDemoRandomEventKind.referral => '何も起きない',
    PublicDemoRandomEventKind.illness => '満足度−12・客先との関係が悪くなる・評判−1',
    PublicDemoRandomEventKind.certification => '満足度−3',
    PublicDemoRandomEventKind.budgetCut => '単価−3万円',
    PublicDemoRandomEventKind.staffRequest => '客先との関係が少し悪くなる',
    PublicDemoRandomEventKind.fireSupport => '客先との関係が悪くなる',
    PublicDemoRandomEventKind.earlyEnd => '今月で契約終了',
    PublicDemoRandomEventKind.taxAdvice => '何も起きない',
    PublicDemoRandomEventKind.extraLoan => '何も起きない',
  };

  /// Rolls whether [option] works (always true for an option without a
  /// chance).
  static bool rollsSuccess({
    required PublicDemoState state,
    required PublicDemoRandomEventInstance event,
    required PublicDemoRandomEventOption option,
  }) {
    final chance = option.chancePercent;
    if (chance == null) return true;
    return PublicDemoRng.random(
          runSeed: state.runSeed,
          month: event.month,
          namespace: PublicDemoRngNamespace.randomEvent,
          identifier: '${event.kind.name}:${option.id}',
        ).nextInt(100) <
        chance;
  }

  /// The effect of choosing [optionId] (with [success]) — or of leaving the
  /// event alone when [optionId] is `null`.
  static PublicDemoRandomEventEffect effectFor({
    required PublicDemoRandomEventInstance event,
    required String? optionId,
    required bool success,
    required bool targetWorking,
  }) {
    final t = event.targetId;
    final c = event.clientEngineerId;
    final kind = event.kind;
    if (optionId == null) {
      return switch (kind) {
        PublicDemoRandomEventKind.poachRumor => PublicDemoRandomEventEffect(
          satisfaction: {t!: -10},
          reputation: -2,
          text: '引き抜きの噂を放っておいた。気持ちが離れた',
        ),
        PublicDemoRandomEventKind.illness => PublicDemoRandomEventEffect(
          satisfaction: {t!: -12},
          relation: {c!: -4},
          reputation: -1,
          text: '体調不良のまま働かせた',
        ),
        PublicDemoRandomEventKind.certification => PublicDemoRandomEventEffect(
          satisfaction: {t!: -3},
          text: '資格の相談に応えなかった',
        ),
        PublicDemoRandomEventKind.budgetCut => PublicDemoRandomEventEffect(
          rate: {c!: -30000},
          text: '予算削減を受け入れた（単価−3万円）',
        ),
        PublicDemoRandomEventKind.staffRequest => PublicDemoRandomEventEffect(
          relation: {c!: -3},
          text: '増員の要請に返事をしなかった',
        ),
        PublicDemoRandomEventKind.fireSupport => PublicDemoRandomEventEffect(
          relation: {c!: -5},
          text: '炎上案件の応援を断った',
        ),
        PublicDemoRandomEventKind.earlyEnd => PublicDemoRandomEventEffect(
          endContract: {c!},
          text: '契約が今月で終わった',
        ),
        _ => PublicDemoRandomEventEffect(text: '${kind.title}は見送った'),
      };
    }
    switch ((kind, optionId)) {
      case (PublicDemoRandomEventKind.poachRumor, 'talk'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: success ? 10 : 4},
          reputation: success ? 1 : 0,
          text: success ? '1on1で話し、残ると言ってくれた' : '1on1で話したが、まだ迷っている',
        );
      case (PublicDemoRandomEventKind.poachRumor, 'allowance'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 7},
          cashAtClose: 100000,
          text: '特別手当10万円を出した',
        );
      case (PublicDemoRandomEventKind.referral, 'meet'):
        return const PublicDemoRandomEventEffect(
          cashAtClose: 100000,
          addsReferral: true,
          text: '紹介料10万円で候補者に会うことにした',
        );
      case (PublicDemoRandomEventKind.illness, 'rest'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 6},
          relation: {c!: -2},
          cashAtClose: 150000,
          text: '代わりを手配して休ませた（15万円）',
        );
      case (PublicDemoRandomEventKind.illness, 'lighten'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: success ? 5 : 1},
          relation: success ? const {} : {c!: -3},
          text: success ? '客先と相談して仕事を減らせた' : '業務量は減らせなかった',
        );
      case (PublicDemoRandomEventKind.certification, 'exam'):
        return PublicDemoRandomEventEffect(
          satisfaction: success && targetWorking
              ? const {}
              : {t!: success ? 6 : 3},
          rate: success && targetWorking ? {t!: 20000} : const {},
          reputation: success ? 3 : 0,
          cashAtClose: 80000,
          text: success
              ? (targetWorking ? '資格に合格し、単価が2万円上がる' : '資格に合格した')
              : '資格試験は不合格だった',
        );
      case (PublicDemoRandomEventKind.certification, 'study'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 5},
          reputation: 2,
          text: '業務時間で勉強させた',
        );
      case (PublicDemoRandomEventKind.budgetCut, 'negotiate'):
        return PublicDemoRandomEventEffect(
          relation: {c!: success ? 2 : -2},
          rate: success ? const {} : {c: -30000},
          text: success ? '交渉して単価を据え置けた' : '交渉は不調で単価が3万円下がる',
        );
      case (PublicDemoRandomEventKind.budgetCut, 'meetHalfway'):
        return PublicDemoRandomEventEffect(
          relation: {c!: 3},
          rate: {c: -10000},
          text: '単価を1万円だけ下げた',
        );
      case (PublicDemoRandomEventKind.staffRequest, 'send'):
        return PublicDemoRandomEventEffect(
          relation: success ? const {} : {c!: -1},
          startStaffContract: success,
          text: success ? '増員を受けた（来月から3か月）' : '増員の提案は見送られた',
        );
      case (PublicDemoRandomEventKind.staffRequest, 'decline'):
        return PublicDemoRandomEventEffect(
          relation: {c!: -1},
          text: '増員の要請を断った',
        );
      case (PublicDemoRandomEventKind.fireSupport, 'stretch'):
        return PublicDemoRandomEventEffect(
          satisfaction: {c!: -8},
          relation: {c: 5},
          cashAtClose: -150000,
          text: '残業で炎上案件を応援した（+15万円）',
        );
      case (PublicDemoRandomEventKind.fireSupport, 'sendWaiting'):
        return PublicDemoRandomEventEffect(
          satisfaction: {if (t != null) t: 2},
          relation: {c!: 5},
          cashAtClose: -200000,
          text: '待機の人を応援に出した（+20万円）',
        );
      case (PublicDemoRandomEventKind.earlyEnd, 'visit'):
        return PublicDemoRandomEventEffect(
          relation: success ? {c!: 5} : const {},
          extendContract: success ? {c!: 0} : const {},
          endContract: success ? const {} : {c!},
          text: success ? '出向いて契約を更新してもらえた' : '出向いたが、契約は今月で終わる',
        );
      case (PublicDemoRandomEventKind.earlyEnd, 'discount'):
        return PublicDemoRandomEventEffect(
          relation: {c!: 3},
          extendContract: {c: -20000},
          text: '単価を2万円下げて更新してもらった',
        );
      case (PublicDemoRandomEventKind.taxAdvice, 'advisor'):
        return PublicDemoRandomEventEffect(
          cashAtClose: 120000,
          laterCash: success ? -taxRefund : -120000,
          laterCashMonth: PublicDemoContract.fiscalYearLastMonth,
          text: success ? '税理士に頼んだ（3月に30万円戻る）' : '税理士に頼んだ（3月に12万円戻る）',
        );
      case (PublicDemoRandomEventKind.taxAdvice, 'diy'):
        return PublicDemoRandomEventEffect(
          laterCash: success ? -taxSmallRefund : 0,
          laterCashMonth: PublicDemoContract.fiscalYearLastMonth,
          text: success ? '自分で手続きした（3月に15万円戻る）' : '自分で調べたが、戻りはなかった',
        );
      case (PublicDemoRandomEventKind.extraLoan, 'borrow'):
        return const PublicDemoRandomEventEffect(
          cashAtClose: extraLoanFee,
          loan: extraLoanPrincipal,
          text: '銀行から200万円を追加で借りた',
        );
      default:
        return PublicDemoRandomEventEffect(text: '${kind.title}は見送った');
    }
  }

  static String _man(int yen) => '${(yen / 10000).round()}万円';
}

/// 公開版4〜9月検証: 「関係62」のような数字だけの表示を言葉にする.
/// 客先との関係（0〜100）を「客先との関係は良好（72）」のように読む（返すのは
/// 「は良好（72）」の部分）.
String publicDemoRelationLabel(int relation) {
  final word = relation >= 70
      ? '良好'
      : relation >= 50
      ? 'ふつう'
      : '冷えぎみ';
  return 'は$word（$relation）';
}
