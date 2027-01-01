import 'public_demo_contract_period.dart';
import 'public_demo_assignment.dart';
import 'public_demo_candidate_archetype.dart';
import 'public_demo_company_trip.dart';
import 'public_demo_employee_traits.dart';
import 'public_demo_event_arc.dart';
import 'public_demo_return_day.dart';
import 'public_demo_position.dart';
import 'public_demo_price_tier.dart';
import 'public_demo_rng.dart';
import 'public_demo_sales.dart';
import 'public_demo_satisfaction.dart';
import 'public_demo_stage4_rules.dart';
import 'public_demo_state.dart';
import 'public_demo_welfare.dart';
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
///
/// 残り8件（Owner承認 2026-12-17）: 季節ものと変数の多い8件を同じ月1件の
/// 抽選に足す。良い出来事4・悪い出来事4。季節ものは季節の月にだけ出る
/// （夏の暑さ＝8月、忘年会＝12月、年度末の駆け込み＝2月）.
enum PublicDemoRandomEventKind {
  poachRumor('引き抜きの噂', isBad: true),
  referral('紹介の応募者', isBad: false),
  illness('体調不良', isBad: true),
  certification('資格取得', isBad: false),
  budgetCut('予算削減の打診', isBad: true),
  staffRequest('増員の要請', isBad: false),
  fireSupport('炎上案件の応援', isBad: false),
  earlyEnd('案件の早期終了', isBad: true),
  taxAdvice('税理士の提案', isBad: false),
  extraLoan('銀行の追加融資案内', isBad: false),
  summerHeat('夏の暑さ', isBad: true),
  yearEndParty('年末の忘年会', isBad: false),
  fiscalRush('年度末の駆け込み案件', isBad: false),
  clientReorg('客先の組織変更', isBad: true),
  lifeEvent('社員の結婚・出産', isBad: false),
  certPassed('資格試験の合格発表', isBad: false),
  clientBankruptcy('取引先の倒産リスク', isBad: true),
  poachDrive('競合の引き抜き強化', isBad: true),

  /// 社員旅行（2026-12-20）: 毎年11月に必ず出る年1回の判断（抽選ではない）.
  /// 行き先と予算を選ぶか、やらない。[PublicDemoCompanyTrip]
  companyTrip('社員旅行', isBad: false),

  /// Owner決定 2027-01-01: 追加の4件（客先の単価改定・社員の副業相談・
  /// 取引先の支払い遅延・採用市場の変化）. 保存済みの並びを崩さないよう末尾に足す.
  rateRevision('客先の単価改定', isBad: true),
  sideJobRequest('社員の副業相談', isBad: true),
  latePayment('取引先の支払い遅延', isBad: true),
  hiringMarket('採用市場の変化', isBad: true);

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
    this.memberIds = const [],
    this.attendeeIds = const [],
    this.clientId,
    this.good = false,
    this.prepared = false,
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

  /// 残り8件: everyone the event touches (夏の暑さ＝出社案件の人、忘年会＝
  /// 全員、引き抜き強化＝狙われやすい人). Empty for the other kinds.
  final List<String> memberIds;

  /// 社員旅行: 実際に行った人（選んだときに決まる。古いセーブには無い）.
  final List<String> attendeeIds;

  /// 単価改定・支払い遅延の取引先（撤退・停止のあと、案件を出さなくする）.
  final String? clientId;

  /// 兆候のある4件: 好転する亜種か、兆候の月に備えたか.
  final bool good;
  final bool prepared;

  /// 悪い出来事として見せるか（好転した亜種は良い出来事）.
  bool get isBad => kind.isBad && !good;

  /// 相手（[targetId]）だけを替えた同じ出来事.
  PublicDemoRandomEventInstance withTarget(String id) =>
      PublicDemoRandomEventInstance(
        kind: kind,
        month: month,
        targetId: id,
        clientEngineerId: clientEngineerId,
        archetypeKey: archetypeKey,
        memberIds: memberIds,
        attendeeIds: attendeeIds,
        clientId: clientId,
        good: good,
        prepared: prepared,
      );

  /// 行った人を記録した同じ出来事.
  PublicDemoRandomEventInstance withAttendees(List<String> ids) =>
      PublicDemoRandomEventInstance(
        kind: kind,
        month: month,
        targetId: targetId,
        clientEngineerId: clientEngineerId,
        archetypeKey: archetypeKey,
        memberIds: memberIds,
        attendeeIds: List.unmodifiable(ids),
        clientId: clientId,
        good: good,
        prepared: prepared,
      );

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'month': month,
    if (targetId != null) 'targetId': targetId,
    if (clientEngineerId != null) 'clientEngineerId': clientEngineerId,
    if (archetypeKey != null) 'archetypeKey': archetypeKey,
    if (memberIds.isNotEmpty) 'memberIds': memberIds,
    if (attendeeIds.isNotEmpty) 'attendeeIds': attendeeIds,
    if (clientId != null) 'clientId': clientId,
    if (good) 'good': true,
    if (prepared) 'prepared': true,
  };

  factory PublicDemoRandomEventInstance.fromJson(Map<String, dynamic> json) {
    final kind = PublicDemoRandomEventKind.fromName(json['kind']);
    final month = json['month'];
    final target = json['targetId'];
    final client = json['clientEngineerId'];
    final archetype = json['archetypeKey'];
    final members = json['memberIds'] ?? const <Object?>[];
    if (members is! List || members.any((id) => id is! String)) {
      throw const FormatException('Invalid random event members');
    }
    final attendees = json['attendeeIds'] ?? const <Object?>[];
    if (attendees is! List || attendees.any((id) => id is! String)) {
      throw const FormatException('Invalid random event attendees');
    }
    final clientId = json['clientId'];
    final good = json['good'] ?? false;
    final prepared = json['prepared'] ?? false;
    if (kind == null ||
        month is! int ||
        (clientId != null && clientId is! String) ||
        good is! bool ||
        prepared is! bool ||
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
      memberIds: List.unmodifiable(members.cast<String>()),
      attendeeIds: List.unmodifiable(attendees.cast<String>()),
      clientId: clientId as String?,
      good: good,
      prepared: prepared,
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
    this.lossAfterClose = 0,
    this.declaresSideJob = false,
    this.losesCandidate = false,
    required this.text,
  });

  /// 残り8件（取引先の倒産）: 来月の締めで入らなくなるお金. この月の締めの
  /// あとに来月の分へ付ける（判断した時点では見せない）.
  final int lossAfterClose;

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

  /// 副業の相談: 扱いを決めた（以後、その人の「副業バレ」は起きない）.
  final bool declaresSideJob;

  /// 採用市場: 名指しの候補を他社に取られる（もう紹介されない）.
  final bool losesCandidate;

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
    this.merit,
    this.demerit,
    this.resultDetail,
    this.failDetail,
  });

  final String id;
  final String label;

  /// 残り8件: 選んだときの得・損を言葉で1行ずつ（数値だけにしない）.
  final String? merit;
  final String? demerit;

  /// 結果シートの補足1行（うまくいったとき／だめだったとき）.
  final String? resultDetail;
  final String? failDetail;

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

  /// 同じ選択肢を、[reason] で押せなくしたもの.
  PublicDemoRandomEventOption disabled(String reason) =>
      PublicDemoRandomEventOption(
        id: id,
        label: label,
        outcome: outcome,
        cost: cost,
        usesTurn: usesTurn,
        chancePercent: chancePercent,
        chanceReason: chanceReason,
        failOutcome: failOutcome,
        disabledReason: reason,
        merit: merit,
        demerit: demerit,
        resultDetail: resultDetail,
        failDetail: failDetail,
      );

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
  ///
  /// [busyIds] はその月にすでに出来事（トラブル・社員の物語・私生活）がある
  /// 人。引いた出来事の主役がその人と重なったときだけ、その人を除いて引き直す
  /// （重ならない月の結果は変わらない）.
  static PublicDemoRandomEventInstance? draw({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required Iterable<PublicDemoRandomEventKind> alreadyHappened,
    required int reputation,
    Set<String> busyIds = const {},
  }) {
    PublicDemoRandomEventInstance? drawWith(Set<String> excluded) => _draw(
      state: state,
      workflow: workflow,
      alreadyHappened: alreadyHappened,
      reputation: reputation,
      busyIds: excluded,
    );
    final drawn = drawWith(const {});
    return drawn != null &&
            _starsOnePerson.contains(drawn.kind) &&
            busyIds.contains(drawn.targetId)
        ? drawWith(busyIds)
        : drawn;
  }

  /// 社員1人が主役になる出来事.
  static const Set<PublicDemoRandomEventKind> _starsOnePerson = {
    PublicDemoRandomEventKind.poachRumor,
    PublicDemoRandomEventKind.illness,
    PublicDemoRandomEventKind.certification,
    PublicDemoRandomEventKind.lifeEvent,
    PublicDemoRandomEventKind.certPassed,
  };

  static PublicDemoRandomEventInstance? _draw({
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required Iterable<PublicDemoRandomEventKind> alreadyHappened,
    required int reputation,
    required Set<String> busyIds,
  }) {
    final month = state.month;
    // 製品版3モード: 出来事のある月は暦の月で読む（2年目以降も同じ季節に）.
    if (!enabled ||
        !eventMonths.contains(PublicDemoCalendar.monthOfYear(month))) {
      return null;
    }
    final random = PublicDemoRng.random(
      runSeed: state.runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.randomEvent,
      identifier: 'draw',
    );
    final happened = alreadyHappened.toSet();
    // 社員旅行（2026-12-20）: 毎年11月に必ず出す（ほかの出来事の抽選より先）.
    if (PublicDemoCompanyTrip.isTripMonth(month) &&
        !happened.contains(PublicDemoRandomEventKind.companyTrip)) {
      final trip = _candidateFor(
        kind: PublicDemoRandomEventKind.companyTrip,
        state: state,
        workflow: workflow,
        reputation: reputation,
        randomPick: 0,
      );
      if (trip != null) return trip;
    }
    final candidates = <PublicDemoRandomEventInstance>[];
    for (final kind in PublicDemoRandomEventKind.values) {
      // 兆候のある4件は [PublicDemoEventArc] が出す.
      if (kind == PublicDemoRandomEventKind.companyTrip ||
          PublicDemoEventArc.kinds.contains(kind)) {
        continue;
      }
      if (happened.contains(kind)) continue;
      final instance = _candidateFor(
        kind: kind,
        state: state,
        workflow: workflow,
        reputation: reputation,
        randomPick: random.nextInt(1 << 20),
        busyIds: busyIds,
      );
      if (instance != null) candidates.add(instance);
    }
    if (candidates.isEmpty) return null;
    // 残り8件: 出やすさに重みを付ける（[weightOf]）.
    final weighted = [
      for (final candidate in candidates)
        for (var i = 0; i < weightOf(candidate.kind); i++) candidate,
    ];
    return weighted[random.nextInt(weighted.length)];
  }

  /// 抽選の重み. 元の10件は2、残り8件のうち季節のない5件は1（元の10件の
  /// 出やすさを崩しすぎない）、季節ものは季節の月に6（元の10件の3倍）.
  static int weightOf(PublicDemoRandomEventKind kind) {
    if (seasonOf(kind) != null) return seasonalWeight;
    return kind.index < firstAddedKindIndex ? 2 : 1;
  }

  /// 残り8件の最初（[PublicDemoRandomEventKind.summerHeat]）の index.
  static final int firstAddedKindIndex =
      PublicDemoRandomEventKind.summerHeat.index;

  /// 季節もの: 出てよい月（内部月）. 季節のない出来事は null.
  static Set<int>? seasonOf(PublicDemoRandomEventKind kind) => switch (kind) {
    PublicDemoRandomEventKind.summerHeat => const {8},
    PublicDemoRandomEventKind.yearEndParty => const {12},
    PublicDemoRandomEventKind.fiscalRush => const {14},
    _ => null,
  };

  /// 季節の月での引きやすさ（[weightOf]、元の10件の3倍）.
  static const int seasonalWeight = 6;

  /// 出社案件かどうか. 案件の勤務形態（[PublicDemoWorkStyle]、帰社日と同じ
  /// 判定）が「完全常駐」「週3出社」のときだけ出社扱いにする. ハイブリッドと
  /// フルリモートは出社扱いにしない. 案件の id から作り直せないときも出社扱いにしない.
  static bool isOnsiteAssignment({
    required int runSeed,
    required PublicDemoAssignment assignment,
  }) {
    final projectId = assignment.projectId;
    if (projectId == null) return false;
    final style = PublicDemoWorkStyle.ofProject(
      runSeed: runSeed,
      projectId: projectId,
    );
    return style == PublicDemoWorkStyle.onsite ||
        style == PublicDemoWorkStyle.weeklyThree;
  }

  /// 取引先の倒産リスク: 本当に倒れるか（4割、シードで決まる）.
  static bool misfortuneOf({
    required int runSeed,
    required PublicDemoRandomEventInstance event,
  }) =>
      event.kind == PublicDemoRandomEventKind.clientBankruptcy &&
      PublicDemoRng.random(
            runSeed: runSeed,
            month: event.month,
            namespace: PublicDemoRngNamespace.randomEvent,
            identifier: 'bankruptcy:${event.clientEngineerId}',
          ).nextInt(100) <
          bankruptcyChancePercent;

  static const int bankruptcyChancePercent = 40;

  static PublicDemoRandomEventInstance? _candidateFor({
    required PublicDemoRandomEventKind kind,
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required int reputation,
    required int randomPick,
    Set<String> busyIds = const {},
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
            engineer.stage != PublicDemoSalesStage.ordered &&
            engineer.stage != PublicDemoSalesStage.clientInterviewPassed)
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
      List<String> members = const [],
    }) => PublicDemoRandomEventInstance(
      kind: kind,
      month: month,
      targetId: target,
      clientEngineerId: client,
      archetypeKey: archetype,
      memberIds: List.unmodifiable(members),
    );

    final season = seasonOf(kind);
    if (season != null &&
        !season.contains(PublicDemoCalendar.monthOfYear(month))) {
      return null;
    }
    // 契約が来月以降も続く稼働中の人（組織変更・倒産リスク・合格発表）.
    final continuing = [
      for (final id in working)
        if (assignmentOf(id) case final a?
            when (a.contractEndMonth ?? 0) > month)
          id,
    ];

    switch (kind) {
      case PublicDemoRandomEventKind.poachRumor:
        final target = lowestOf([
          for (final id in working)
            if (!PublicDemoSatisfaction.isFounder(id) &&
                !busyIds.contains(id) &&
                (satisfaction[id] ?? 50) < 65)
              id,
        ]);
        return target == null ? null : make(target: target);
      case PublicDemoRandomEventKind.referral:
        if (reputation < 50 || PublicDemoCalendar.monthOfYear(month) > 12) {
          return null;
        }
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
            if (!busyIds.contains(id) &&
                (satisfaction[id] ?? 50) < 60 &&
                assignmentOf(id) != null)
              id,
        ]);
        return target == null ? null : make(target: target, client: target);
      case PublicDemoRandomEventKind.certification:
        final target = pick([
          for (final engineer in workflow.engineers)
            if (!busyIds.contains(engineer.id) &&
                (satisfaction[engineer.id] ?? 50) >= 35)
              engineer.id,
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
        if (waiting.isEmpty || month >= state.runEndMonth - 1) return null;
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
                    month + 1 < state.runEndMonth)
              id,
        ]);
        return client == null ? null : make(client: client);
      case PublicDemoRandomEventKind.taxAdvice:
        final inYear = PublicDemoCalendar.monthOfYear(month);
        if (inYear < 9 || inYear > 14 || state.cash < 1500000) return null;
        return make();
      case PublicDemoRandomEventKind.extraLoan:
        if (!state.foundingLoanTaken ||
            PublicDemoCalendar.monthOfYear(month) < 8 ||
            PublicDemoCalendar.monthOfYear(month) > 13 ||
            state.cash >= 2500000) {
          return null;
        }
        return make();
      case PublicDemoRandomEventKind.summerHeat:
        final onsite = [
          for (final id in working)
            if (assignmentOf(id) case final a?
                when isOnsiteAssignment(runSeed: state.runSeed, assignment: a))
              id,
        ];
        if (onsite.isEmpty) return null;
        return make(
          target: lowestOf(onsite),
          client: lowestOf(onsite),
          members: onsite,
        );
      case PublicDemoRandomEventKind.yearEndParty:
        final everyone = [
          for (final engineer in workflow.engineers)
            if (!state.management.isTransferredToSales(engineer.id))
              engineer.id,
        ];
        if (everyone.length < 2) return null;
        return make(target: lowestOf(everyone), members: everyone);
      case PublicDemoRandomEventKind.fiscalRush:
        if (waiting.isEmpty && working.isEmpty) return null;
        return make(
          target: waiting.isEmpty ? null : waiting.first,
          client: pick(working),
        );
      case PublicDemoRandomEventKind.clientReorg:
        final client = pick(continuing);
        return client == null ? null : make(client: client);
      case PublicDemoRandomEventKind.lifeEvent:
        final target = pick([
          for (final engineer in workflow.engineers)
            if (!PublicDemoSatisfaction.isFounder(engineer.id) &&
                !state.management.isTransferredToSales(engineer.id) &&
                !busyIds.contains(engineer.id) &&
                (satisfaction[engineer.id] ?? 50) >= 30)
              engineer.id,
        ]);
        if (target == null) return null;
        return make(
          target: target,
          client: working.contains(target) ? target : null,
        );
      case PublicDemoRandomEventKind.certPassed:
        final target = pick([
          for (final engineer in workflow.engineers)
            if (!state.management.isTransferredToSales(engineer.id) &&
                !busyIds.contains(engineer.id) &&
                (satisfaction[engineer.id] ?? 50) >= 35)
              engineer.id,
        ]);
        if (target == null) return null;
        return make(
          target: target,
          client: continuing.contains(target) ? target : null,
        );
      case PublicDemoRandomEventKind.clientBankruptcy:
        // 取引先の倒産は、兆しから始まる [PublicDemoClientBankruptcy] に
        // 置き換えた（全員の契約が終わる）。月の抽選ではもう出さない。
        // 保存済みの出来事は、これまでどおり決着させる.
        return null;
      case PublicDemoRandomEventKind.companyTrip:
        final everyone = [
          for (final engineer in workflow.engineers)
            if (!state.management.isTransferredToSales(engineer.id))
              engineer.id,
        ];
        if (everyone.length < 2 || month >= state.runEndMonth) return null;
        return make(target: lowestOf(everyone), members: everyone);
      case PublicDemoRandomEventKind.poachDrive:
        final targets = [
          for (final engineer in workflow.engineers)
            if (!PublicDemoSatisfaction.isFounder(engineer.id) &&
                !state.management.isTransferredToSales(engineer.id) &&
                (satisfaction[engineer.id] ?? 50) < 70)
              engineer.id,
        ];
        if (targets.length < 2) return null;
        return make(target: lowestOf(targets), members: targets);
      case PublicDemoRandomEventKind.rateRevision:
      case PublicDemoRandomEventKind.sideJobRequest:
      case PublicDemoRandomEventKind.latePayment:
      case PublicDemoRandomEventKind.hiringMarket:
        // [PublicDemoEventArc] が兆候から作る.
        return null;
    }
  }

  // ------------------------------------------------------------------
  // 選択肢
  // ------------------------------------------------------------------

  /// 増員の要請で決まる契約の月数（入門単価）.
  static const int staffRequestTermMonths = 3;

  /// 増員の要請で [engineerId] が [startMonth] から入るときの単価.
  static int staffRequestRate({
    required int runSeed,
    required int startMonth,
    required String engineerId,
  }) => PublicDemoPriceTierRate.draw(
    tier: PublicDemoPosition.pg,
    runSeed: runSeed,
    month: startMonth,
    contractIdentity: 'staffRequest:$engineerId',
  );

  static const int extraLoanPrincipal = 2000000;
  static const int extraLoanFee = 40000;
  static const int taxRefund = 300000;
  static const int taxSmallRefund = 150000;

  // 残り8件のお金（1件あたり10〜30万円前後に収める）.
  static const int heatAllowancePerPerson = 20000;
  static const int partyCostPerPerson = 10000;
  static const int rushWaitingPay = 300000;
  static const int rushOvertimePay = 150000;
  static const int reorgHandoverCost = 30000;
  static const int lifeGift = 50000;
  static const int certBonus = 30000;
  static const int certRaise = 20000;

  /// 出来事で単価が動いた理由（単価の変更の通知に出す. 2027-01-01）.
  /// [optionId] は選んだ答え（未回答なら null）.
  static String rateCauseLabel(
    PublicDemoRandomEventKind kind,
    String? optionId,
  ) => switch ((kind, optionId)) {
    (PublicDemoRandomEventKind.budgetCut, null) => '客先の予算削減（回答なしで受け入れ）',
    (PublicDemoRandomEventKind.budgetCut, 'negotiate') => '客先の予算削減（交渉は不調）',
    (PublicDemoRandomEventKind.budgetCut, _) => '客先の予算削減（値下げ幅を抑えて合意）',
    (PublicDemoRandomEventKind.certification, _) => '資格試験に合格',
    (PublicDemoRandomEventKind.certPassed, _) => '資格の合格を客先が評価',
    (PublicDemoRandomEventKind.rateRevision, null) => '客先の単価改定（回答なし）',
    (PublicDemoRandomEventKind.rateRevision, 'accept') => '客先の単価改定（改定案を受けた）',
    (PublicDemoRandomEventKind.rateRevision, _) => '客先の単価改定（交渉の結果）',
    (PublicDemoRandomEventKind.sideJobRequest, _) => '副業の経験が本業に活きた',
    (PublicDemoRandomEventKind.latePayment, _) => '支払いの件のあとの交渉',
    _ => kind.title,
  };
  static const int bankruptcyLoss = 300000;
  static const int bankruptcyInsurance = 50000;
  static const int poachBonusPerPerson = 20000;

  // 追加の4件（2027-01-01）. 単価改定（月額）.
  static const int revisionCut = 10000;
  static const int revisionRaise = 20000;
  static const int revisionBigRaise = 30000;
  static const int revisionFailCut = 20000;
  // 副業の相談.
  static const int sideJobAllowance = 50000;
  static const int sideJobSkillRaise = 20000;
  static const int sideJobSmallRaise = 10000;
  // 支払い遅延.
  static const int latePaymentAmount = 300000;
  static const int shortLoanInterest = 20000;
  static const int followUpRaise = 10000;
  // 採用市場.
  static const int hiringPerkPerPerson = 10000;
  static const int hiringAdCost = 100000;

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
    PublicDemoTraitBand Function(String id)? sociabilityOf,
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
                '満足度$sat/100${sat >= 40 ? '。まだ話を聞いてくれる' : '。気持ちがかなり離れている'}',
            outcome: '残ってくれる（満足度+10）',
            failOutcome: '迷ったまま（満足度+4）',
            merit: '残ってくれる（満足度+10）',
            demerit: '行動1回使う。だめなら迷ったまま（満足度+4）',
          ),
          const PublicDemoRandomEventOption(
            id: 'allowance',
            label: '特別手当を出す',
            cost: 100000,
            outcome: '気持ちが戻る（満足度+7）',
            merit: '気持ちが戻る（満足度+7）',
            demerit: '10万円かかる',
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
                '${archetype?.name ?? '応募者'}さんが応募者に加わる（希望${_man(archetype?.requestedMonthlySalary ?? 0)}）',
            merit: '応募者が1人増える',
            demerit: '紹介料10万円かかる',
          ),
        ];
      case PublicDemoRandomEventKind.illness:
        return [
          const PublicDemoRandomEventOption(
            id: 'rest',
            label: '代わりを手配して休ませる',
            cost: 150000,
            outcome: '回復する（満足度+6、客先との関係が少し悪くなる）',
            merit: '本人が回復する（満足度+6）',
            demerit: '15万円かかる。客先との関係が少し悪くなる',
          ),
          PublicDemoRandomEventOption(
            id: 'lighten',
            label: '客先と業務量を相談する',
            usesTurn: true,
            chancePercent: relation >= 60 ? 80 : 50,
            chanceReason: relationReason,
            outcome: '仕事が減って持ち直す（満足度+5）',
            failOutcome: '減らせなかった（満足度+1、客先との関係が少し悪くなる）',
            merit: '仕事が減って持ち直す（満足度+5）',
            demerit: '行動1回使う。だめなら満足度+1・客先との関係が少し悪くなる',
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
            outcome: working ? '合格して単価+2万円/月・評判+3' : '合格して満足度+6・評判+3',
            failOutcome: '不合格（満足度+3）',
            merit: '合格すれば評判+3（働いていれば単価+2万円/月、待機中なら満足度+6）',
            demerit: '8万円かかる。不合格（4割）なら満足度+3どまり',
          ),
          const PublicDemoRandomEventOption(
            id: 'study',
            label: '業務時間で勉強させる',
            usesTurn: true,
            outcome: '満足度+5・評判+2',
            merit: '満足度+5・評判+2',
            demerit: '行動1回使う',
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
            failOutcome: '単価−3万円/月・客先との関係が少し悪くなる',
            merit: '通れば単価はそのまま（客先との関係が少し良くなる）',
            demerit: '行動1回使う。だめなら単価−3万円/月・客先との関係が少し悪くなる',
          ),
          const PublicDemoRandomEventOption(
            id: 'meetHalfway',
            label: '1万円だけ下げる',
            outcome: '単価−1万円/月・客先との関係が少し良くなる',
            merit: '客先との関係が少し良くなる',
            demerit: '単価−1万円/月',
          ),
        ];
      case PublicDemoRandomEventKind.staffRequest:
        final name = nameOf(workflow, event.targetId);
        // 締めで付く単価と同じ元（[staffRequestRate]）を金額で出す.
        final terms =
            '${PublicDemoContractPeriod.range(event.month + 1, event.month + staffRequestTermMonths)}、'
            '単価${_man(staffRequestRate(runSeed: state.runSeed, startMonth: event.month + 1, engineerId: event.targetId!))}/月で参画';
        return [
          PublicDemoRandomEventOption(
            id: 'send',
            label: '$nameさんを出す',
            usesTurn: true,
            chancePercent: relation >= 65 ? 85 : 60,
            chanceReason: relationReason,
            outcome: terms,
            failOutcome: '今回は見送られた（客先との関係が少し悪くなる）',
            merit: terms,
            demerit: '行動1回使う。見送られると客先との関係が少し悪くなる',
          ),
          const PublicDemoRandomEventOption(
            id: 'decline',
            label: '丁寧に断る',
            outcome: '客先との関係が少し悪くなる',
            merit: '行動もお金もかからない',
            demerit: '客先との関係が少し悪くなる',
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
            merit: '応援代+15万円・客先との関係が良くなる',
            demerit: '本人の満足度−8',
          ),
          PublicDemoRandomEventOption(
            id: 'sendWaiting',
            label: event.targetId == null ? '待機の人を出す' : '$waitingNameさんを応援に出す',
            usesTurn: true,
            cost: -200000,
            outcome: '応援代+20万円・客先との関係が良くなる',
            disabledReason: event.targetId == null ? '待機している人がいない' : null,
            merit: '応援代+20万円・客先との関係が良くなる',
            demerit: '行動1回使う',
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
            failOutcome: '今月末で終了',
            merit: '契約を更新できる（客先との関係が良くなる）',
            demerit: '行動1回使う。だめなら今月末で契約終了',
          ),
          const PublicDemoRandomEventOption(
            id: 'discount',
            label: '2万円下げて続けてもらう',
            outcome: '単価−2万円/月で更新（客先との関係が少し良くなる）',
            merit: '契約が続く（客先との関係が少し良くなる）',
            demerit: '単価−2万円/月',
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
            merit: '3月の決算で30万円戻る',
            demerit: '12万円かかる。うまくいかないと戻りは12万円だけ',
          ),
          const PublicDemoRandomEventOption(
            id: 'diy',
            label: '自分で調べてやる',
            usesTurn: true,
            chancePercent: 35,
            chanceReason: '慣れない手続き',
            outcome: '3月の決算で15万円戻る',
            failOutcome: '戻りなし',
            merit: 'うまくいけば3月の決算で15万円戻る',
            demerit: '行動1回使う。成功率35%、だめなら戻りなし',
          ),
        ];
      case PublicDemoRandomEventKind.extraLoan:
        return [
          const PublicDemoRandomEventOption(
            id: 'borrow',
            label: '200万円借りる',
            cost: extraLoanFee,
            outcome: 'すぐに200万円入金（保証料4万円、返済は創業融資と同じ月10万円）',
            merit: 'すぐに200万円入金',
            demerit: '保証料4万円。返済は創業融資と同じ月10万円',
          ),
        ];
      case PublicDemoRandomEventKind.summerHeat:
        final n = event.memberIds.length;
        final cost = heatAllowancePerPerson * n;
        return [
          PublicDemoRandomEventOption(
            id: 'allowance',
            label: '暑さ対策の手当を出す',
            cost: cost,
            outcome: '出社の$n人の満足度が下がらない',
            merit: '夏バテを防げる（$n人の満足度−6がなくなる）',
            demerit: '1人2万円、${_man(cost)}かかる',
            resultDetail: '冷たい飲み物と小さな扇風機を配った。今月は誰も夏バテしない',
          ),
          PublicDemoRandomEventOption(
            id: 'consult',
            label: '客先に時差出勤を相談',
            usesTurn: true,
            chancePercent: relation >= 60 ? 80 : 50,
            chanceReason: relationReason,
            outcome: '暑い時間の通勤を避けられる（満足度が下がらない）',
            failOutcome: '一部だけ認められた（満足度−3）',
            merit: 'お金をかけずに夏バテを防げる',
            demerit: '行動1回使う。だめなら不満が半分残る（満足度−3）',
            resultDetail: '時差出勤が認められ、朝夕の涼しい時間に通えるようになった',
            failDetail: '時差出勤は一部だけ。暑さの不満が少し残った',
          ),
        ];
      case PublicDemoRandomEventKind.yearEndParty:
        final n = event.memberIds.length;
        final cost = partyCostPerPerson * n;
        final anyWorking = event.memberIds.any(
          workflow.assignedEngineerIds(month: state.month).contains,
        );
        return [
          PublicDemoRandomEventOption(
            id: 'companyPaid',
            label: '会社持ちで開く',
            cost: cost,
            outcome: '$n人全員の満足度+5',
            merit: '1年の労をねぎらえる。全員の気持ちが上向く（満足度+5）',
            demerit: '1人1万円、${_man(cost)}かかる',
            resultDetail: 'にぎやかな忘年会になった。「来年もがんばろう」と声が上がった',
          ),
          PublicDemoRandomEventOption(
            id: 'withClients',
            label: '客先も招いて開く',
            cost: cost,
            usesTurn: true,
            outcome: '全員の満足度+3・客先との関係が少し良くなる',
            merit: '客先と打ち解けて、次の更新が楽になる（客先との関係+3）',
            demerit: '行動1回使う。社員は気をつかい満足度は+3どまり',
            resultDetail: '客先の担当者とも打ち解けた。来年の話も出た',
            disabledReason: anyWorking ? null : '案件に入っている人がいない',
          ),
        ];
      case PublicDemoRandomEventKind.companyTrip:
        return _tripOptions(
          event: event,
          state: state,
          workflow: workflow,
          sociabilityOf: sociabilityOf ?? (_) => PublicDemoTraitBand.medium,
        );
      case PublicDemoRandomEventKind.fiscalRush:
        final waitingName = nameOf(workflow, event.targetId);
        final workerName = nameOf(workflow, event.clientEngineerId);
        return [
          PublicDemoRandomEventOption(
            id: 'sendWaiting',
            label: event.targetId == null
                ? '待機の人を1か月出す'
                : '$waitingNameさんを1か月出す',
            usesTurn: true,
            cost: -rushWaitingPay,
            outcome: '作業代+30万円（待機の人が稼ぐ）',
            merit: '待機の人がお金を生む。3月の現金に余裕ができる（+30万円）',
            demerit: '行動1回使う',
            resultDetail: '年度内に終わらせたい作業を引き受け、とても感謝された',
            disabledReason: event.targetId == null ? '待機している人がいない' : null,
          ),
          PublicDemoRandomEventOption(
            id: 'overtime',
            label: event.clientEngineerId == null
                ? '稼働中の人が残業で受ける'
                : '$workerNameさんが残業で受ける',
            cost: -rushOvertimePay,
            outcome: '作業代+15万円（$workerNameさんは満足度−6）',
            merit: '行動を使わずに稼げる（+15万円）',
            demerit: '$workerNameさんが疲れる（満足度−6）',
            resultDetail: '残業で間に合わせた。売上は増えたが、本人はくたくた',
            disabledReason: event.clientEngineerId == null
                ? '案件に入っている人がいない'
                : null,
          ),
        ];
      case PublicDemoRandomEventKind.clientReorg:
        return [
          PublicDemoRandomEventOption(
            id: 'greet',
            label: '新しい担当者にあいさつ',
            usesTurn: true,
            chancePercent: relation >= 50 ? 85 : 60,
            chanceReason: relationReason,
            outcome: '顔を覚えてもらえる（客先との関係+3）',
            failOutcome: '話がかみ合わない（客先との関係−3）',
            merit: 'うまくいけば前より仲良くなれる（客先との関係+3）',
            demerit: '行動1回使う。だめでも放っておくよりずっと軽い（客先との関係−3）',
            resultDetail: '新しい担当者に顔と名前を覚えてもらえた',
            failDetail: '新しい担当者とは話がかみ合わなかった',
          ),
          const PublicDemoRandomEventOption(
            id: 'handover',
            label: '引き継ぎ資料と手土産を送る',
            cost: reorgHandoverCost,
            outcome: '落ち込みを小さくできる（客先との関係−2）',
            merit: '行動を使わずに済み、必ず効く',
            demerit: '関係は少し下がる（−2）。3万円かかる',
            resultDetail: '引き継ぎ資料のおかげで、前の担当者の評価が伝わった',
          ),
        ];
      case PublicDemoRandomEventKind.lifeEvent:
        final working = event.clientEngineerId != null;
        return [
          const PublicDemoRandomEventOption(
            id: 'gift',
            label: 'お祝い金を出す',
            cost: lifeGift,
            outcome: '満足度+6・評判+1',
            merit: '大事にされていると感じてもらえる（満足度+6）',
            demerit: '5万円かかる',
            resultDetail: 'お祝い金を渡した。照れながら喜んでくれた',
          ),
          PublicDemoRandomEventOption(
            id: 'leave',
            label: '休みを取りやすくする',
            usesTurn: true,
            outcome: working ? '満足度+8・評判+2（客先との関係が少し悪くなる）' : '満足度+8・評判+2',
            merit: '働きやすい会社だと評判になる（満足度+8・評判+2）',
            demerit: working ? '行動1回使う。休む間、客先が少し困る（客先との関係−2）' : '行動1回使う',
            resultDetail: '休みの段取りを一緒に考えた。家族からもお礼が届いた',
          ),
        ];
      case PublicDemoRandomEventKind.certPassed:
        return [
          PublicDemoRandomEventOption(
            id: 'raise',
            label: '客先に伝えて単価交渉',
            usesTurn: true,
            chancePercent: relation >= 60 ? 80 : 55,
            chanceReason: relationReason,
            outcome: '来月から単価+2万円/月',
            failOutcome: '今回は見送り（損はない）',
            merit: '月の売上が2万円増え、契約が続くあいだずっと効く',
            demerit: '行動1回使う。だめでも損はない',
            resultDetail: '資格が評価され、来月から単価が2万円/月上がる',
            failDetail: '「次の更新で考えます」と言われた',
            disabledReason: event.clientEngineerId == null
                ? '続く案件に入っていない'
                : null,
          ),
          const PublicDemoRandomEventOption(
            id: 'bonus',
            label: '合格祝いを出す',
            cost: certBonus,
            outcome: '満足度+5・評判+2',
            merit: '本人の満足度が上がり、会社の評判も上がる',
            demerit: '3万円かかる',
            resultDetail: '合格祝いを渡した。次の資格にも挑戦したいそうだ',
          ),
        ];
      case PublicDemoRandomEventKind.clientBankruptcy:
        return [
          const PublicDemoRandomEventOption(
            id: 'insurance',
            label: '取引の保険に入る',
            cost: bankruptcyInsurance,
            outcome: '倒れても30万円は保険で戻る',
            merit: '必ず損を防げる（倒産しても30万円は戻る）',
            demerit: '5万円かかる。倒れたら契約は終わり、担当の人は待機に',
            resultDetail: '保険に入った。倒れても30万円は戻る（契約は終わる）',
          ),
          PublicDemoRandomEventOption(
            id: 'prepay',
            label: '支払いの前倒しを頼む',
            usesTurn: true,
            chancePercent: relation >= 60 ? 80 : 55,
            chanceReason: relationReason,
            outcome: '先にお金をもらい、倒れても引き継ぎ先と契約が続く',
            failOutcome: '断られた（倒れたら30万円の損と契約終了）',
            merit: 'お金をかけずに損を防ぎ、倒れても契約は続く',
            demerit: '行動1回使う。断られたら放っておくのと同じ',
            resultDetail: '今月分を先に払ってもらえた。もし倒れても、引き継ぎ先と話がついている',
            failDetail: '前倒しは断られた。あとは倒れないことを祈るしかない',
          ),
        ];
      case PublicDemoRandomEventKind.poachDrive:
        final n = event.memberIds.length;
        final cost = poachBonusPerPerson * n;
        return [
          PublicDemoRandomEventOption(
            id: 'talkAll',
            label: '全員と短く面談する',
            usesTurn: true,
            outcome: '$n人とも気持ちが離れない（満足度+2）',
            merit: 'お金をかけずに全員を引き止められる',
            demerit: '行動1回使う',
            resultDetail: '一人ひとりと話した。「声をかけてくれてうれしい」と言われた',
          ),
          PublicDemoRandomEventOption(
            id: 'bonusAll',
            label: '全員に寸志を出す',
            cost: cost,
            outcome: '$n人とも気持ちが離れない（満足度+1）',
            merit: '行動を使わずに引き止められる',
            demerit: '1人2万円、${_man(cost)}かかる',
            resultDetail: '寸志を配った。ひとまず引き抜きの話は落ち着いた',
          ),
        ];
      case PublicDemoRandomEventKind.rateRevision:
        final good = event.good;
        final chance = (relation >= 60 ? 65 : 40) + (event.prepared ? 20 : 0);
        return [
          PublicDemoRandomEventOption(
            id: 'accept',
            label: good ? '好条件で受ける' : '改定案を受け入れる',
            outcome: good
                ? '単価+2万円/月で次の期まで更新（客先との関係が良くなる）'
                : '単価−1万円/月で次の期まで更新（客先との関係が良くなる）',
            merit: '次の期まで契約が確定する',
            demerit: good ? '更新の間は単価を上げ直せない' : '単価−1万円/月',
          ),
          PublicDemoRandomEventOption(
            id: 'negotiate',
            label: '条件をつけて交渉する',
            usesTurn: true,
            chancePercent: chance,
            chanceReason:
                '$relationReason${event.prepared ? '。実績をまとめてある' : ''}',
            outcome: good
                ? '単価+3万円/月で次の期まで更新'
                : '単価+2万円/月で次の期まで更新',
            failOutcome: good
                ? '単価+1万円/月で更新（客先との関係が少し悪くなる）'
                : '単価−2万円/月・更新は保留（客先との関係が悪くなる）',
            merit: good ? '通れば単価+3万円/月' : '通れば単価+2万円/月',
            demerit: good
                ? '行動1回使う。だめなら+1万円どまり・関係が少し悪化'
                : '行動1回使う。だめなら単価−2万円/月・関係が悪化',
          ),
          const PublicDemoRandomEventOption(
            id: 'withdraw',
            label: 'この客先から撤退する',
            outcome: '今月末で契約終了。人が空き、次の案件に出せる（客先は3か月案件を出さない）',
            merit: '人が空く（満足度+4）',
            demerit: '来月から売上なし。客先は3か月案件を出さない',
          ),
        ];
      case PublicDemoRandomEventKind.sideJobRequest:
        final good = event.good;
        final working = workflow
            .assignedEngineerIds(month: state.month)
            .contains(event.targetId);
        return [
          PublicDemoRandomEventOption(
            id: 'allow',
            label: '許可する',
            outcome: good
                ? (working
                      ? '満足度+8・本業に活きて単価+2万円/月'
                      : '満足度+8・経験が社内に広がり評判+2')
                : (working ? '満足度+8（疲れが出て客先との関係−4）' : '満足度+8・評判+1'),
            merit: good ? '本人が伸びる（満足度+8）' : '本人が喜ぶ（満足度+8）',
            demerit: good
                ? '本業以外の時間が増える'
                : (working ? '疲れと掛け持ちで客先との関係−4' : '今の現場がない間は効きが小さい'),
          ),
          PublicDemoRandomEventOption(
            id: 'conditional',
            label: '条件をつけて許可する',
            usesTurn: true,
            outcome: good && working
                ? '満足度+5・単価+1万円/月（上限を決める）'
                : '満足度+5（競合と時間の上限を決める）',
            merit: '本業への影響を抑えて認められる（満足度+5）',
            demerit: '行動1回使う。満足度の上がりは小さめ',
          ),
          PublicDemoRandomEventOption(
            id: 'forbid',
            label: '認めない（制限する）',
            outcome: good ? '本業は守れるが、強い不満が残る（満足度−9）' : '本業は守れるが、不満が残る（満足度−6）',
            merit: '疲れや競合の心配がない',
            demerit:
                '不満は退職の原因に。隠れて始めるおそれも',
          ),
          const PublicDemoRandomEventOption(
            id: 'allowance',
            label: '手当を出して本業に専念',
            cost: sideJobAllowance,
            outcome: '副業はせず、手当で折り合う（満足度+3）',
            merit: '疲れや競合の心配がない（満足度+3）',
            demerit: '5万円かかる。経験は積めない',
          ),
        ];
      case PublicDemoRandomEventKind.latePayment:
        if (event.good) {
          return [
            const PublicDemoRandomEventOption(
              id: 'thank',
              label: 'お礼に訪ねる',
              usesTurn: true,
              outcome: '客先との関係が良くなる（+8）',
              merit: '次の更新が通りやすくなる（関係+8）',
              demerit: '行動1回使う',
            ),
            PublicDemoRandomEventOption(
              id: 'askRaise',
              label: '単価の相談をする',
              usesTurn: true,
              chancePercent: relation >= 60 ? 65 : 45,
              chanceReason: relationReason,
              outcome: '単価+1万円/月',
              failOutcome: '見送り（客先との関係−3）',
              merit: '通れば単価+1万円/月',
              demerit: '行動1回使う。だめなら関係が少し悪化',
            ),
          ];
        }
        final chance = (relation >= 60 ? 70 : 45) + (event.prepared ? 20 : 0);
        return [
          PublicDemoRandomEventOption(
            id: 'chase',
            label: '催促する',
            usesTurn: true,
            chancePercent: chance,
            chanceReason:
                '$relationReason${event.prepared ? '。支払条件を確認してある' : ''}',
            outcome: '30万円が今月入る（関係−3）',
            failOutcome: '30万円は来月（関係−6）',
            merit: '通れば30万円が今月入る',
            demerit: '行動1回使う。だめなら関係−6',
          ),
          const PublicDemoRandomEventOption(
            id: 'installment',
            label: '分割払いを受け入れる',
            outcome: '今月15万円・来月15万円（関係+5）',
            merit: '半分が今月入り、関係も良くなる（+5）',
            demerit: '残り15万円は来月',
          ),
          const PublicDemoRandomEventOption(
            id: 'stop',
            label: '取引を停止する',
            outcome: '30万円を今月回収し、今月末で契約終了',
            merit: '30万円を今月回収。遅れる相手と縁を切れる',
            demerit: '来月から売上なし。関係−20・3か月案件なし',
          ),
          const PublicDemoRandomEventOption(
            id: 'loan',
            label: '短期融資を受ける',
            cost: shortLoanInterest,
            outcome: '今月30万円を借り、来月32万円を返す',
            merit: '今月の現金が守れる。客先との関係はそのまま',
            demerit: '利息2万円。来月の返済は32万円',
          ),
        ];
      case PublicDemoRandomEventKind.hiringMarket:
        final archetype = PublicDemoCandidateArchetype.all
            .where((a) => a.key == event.archetypeKey)
            .firstOrNull;
        final perk = hiringPerkPerPerson * event.memberIds.length;
        final name = archetype?.name ?? '候補者';
        final salary = _man(archetype?.requestedMonthlySalary ?? 0);
        return [
          PublicDemoRandomEventOption(
            id: 'now',
            label: event.good ? '今すぐ2人に声をかける' : '今のうちに採りに行く',
            cost: hiringAdCost,
            outcome: event.good
                ? '$nameさんら2人が今の希望給与で応募する'
                : '$nameさんが今の希望給与（$salary）で応募する',
            merit: event.good ? '優秀な人を値上がり前に確保できる' : '値上がり前の給与で選考できる',
            demerit: '紹介料10万円。あとから来る人とは比べられない',
          ),
          PublicDemoRandomEventOption(
            id: 'wait',
            label: '応募が増えるのを待つ',
            usesTurn: true,
            outcome: event.good
                ? '来月から3か月、応募がさらに増える（希望給与+2万円/月）'
                : '来月から3か月、応募が増える（希望給与+2万円/月）',
            merit: '募集の準備をして、多くの応募から選べる',
            demerit: '行動1回。希望給与+2万円/月、$nameさんは他社へ',
          ),
          PublicDemoRandomEventOption(
            id: 'care',
            label: '今いる社員の待遇を整える',
            cost: perk,
            outcome: '社員の不安がやわらぐ（満足度+3）',
            merit: '辞めにくくなる（満足度+3）',
            demerit: '1人1万円、${_man(perk)}かかる。$nameさんは他社へ',
          ),
        ];
    }
  }

  /// What happens when the month closes with no choice.
  static String ifDeclinedFor(
    PublicDemoRandomEventKind kind, {
    bool good = false,
  }) => switch (kind) {
    PublicDemoRandomEventKind.poachRumor => '満足度−10・評判−2',
    PublicDemoRandomEventKind.referral => '何も起きない',
    PublicDemoRandomEventKind.illness => '満足度−12・客先との関係が悪くなる・評判−1',
    PublicDemoRandomEventKind.certification => '満足度−3',
    PublicDemoRandomEventKind.budgetCut => '単価−3万円/月',
    PublicDemoRandomEventKind.staffRequest => '客先との関係が少し悪くなる',
    PublicDemoRandomEventKind.fireSupport => '客先との関係が悪くなる',
    PublicDemoRandomEventKind.earlyEnd => '今月末で契約終了',
    PublicDemoRandomEventKind.taxAdvice => '何も起きない',
    PublicDemoRandomEventKind.extraLoan => '何も起きない',
    PublicDemoRandomEventKind.summerHeat => '出社の人の満足度−6',
    PublicDemoRandomEventKind.yearEndParty => '何も起きない',
    PublicDemoRandomEventKind.fiscalRush => '何も起きない',
    PublicDemoRandomEventKind.clientReorg => '客先との関係−8',
    PublicDemoRandomEventKind.lifeEvent => '満足度−3',
    PublicDemoRandomEventKind.certPassed => '満足度−2',
    PublicDemoRandomEventKind.clientBankruptcy => '4割の確率で倒産し、30万円が入らず契約も終わる',
    PublicDemoRandomEventKind.poachDrive => '狙われた人の満足度−6・評判−1',
    PublicDemoRandomEventKind.companyTrip => '旅行を期待していた人の満足度が下がる',
    PublicDemoRandomEventKind.rateRevision =>
      good ? '単価+1万円/月（更新はしない）' : '単価−1万円/月・客先との関係が少し悪くなる',
    PublicDemoRandomEventKind.sideJobRequest => '満足度−4',
    PublicDemoRandomEventKind.latePayment =>
      good ? '早めの入金だけを受け取る' : '30万円の入金が来月にずれる',
    PublicDemoRandomEventKind.hiringMarket => '社員の満足度−3・候補者は他社へ',
  };

  /// 残り8件: 「選ばない場合」を言葉で（数値だけにしない）. ほかは null.
  static String? ifDeclinedMeaningFor(PublicDemoRandomEventKind kind) =>
      switch (kind) {
        PublicDemoRandomEventKind.summerHeat => '暑さで出社の人が夏バテする',
        PublicDemoRandomEventKind.clientReorg => '新しい担当者に知られないまま。次の更新が通りにくくなる',
        PublicDemoRandomEventKind.lifeEvent => 'お祝いがなく、少しさびしい思いをさせる',
        PublicDemoRandomEventKind.certPassed => 'せっかくの合格に何もなく、少しがっかりさせる',
        PublicDemoRandomEventKind.clientBankruptcy => '倒れたら売上が消え、担当の人は待機になる',
        PublicDemoRandomEventKind.poachDrive => '他社の誘いに気持ちが揺れ、辞める人が出やすくなる',
        PublicDemoRandomEventKind.yearEndParty => '今年は忘年会なし。損はない',
        PublicDemoRandomEventKind.fiscalRush => '作業は他社に回る。損はない',
        PublicDemoRandomEventKind.sideJobRequest => '返事がなく、会社への不満が残る',
        PublicDemoRandomEventKind.hiringMarket => '他社の待遇の話に気持ちが揺れる',
        PublicDemoRandomEventKind.companyTrip =>
          '今年は旅行なし。期待していた人は少しがっかりする（やらない年が続くほど大きい）',
        _ => null,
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
    bool misfortune = false,
    PublicDemoTripResult? trip,
  }) {
    final t = event.targetId;
    final c = event.clientEngineerId;
    final kind = event.kind;
    final members = event.memberIds;
    Map<String, int> each(int delta) => {for (final id in members) id: delta};
    if (optionId == null) {
      return switch (kind) {
        PublicDemoRandomEventKind.summerHeat => PublicDemoRandomEventEffect(
          satisfaction: each(-6),
          text: '暑さ対策をしなかった。出社の人が夏バテした',
        ),
        PublicDemoRandomEventKind.clientReorg => PublicDemoRandomEventEffect(
          relation: {c!: -8},
          text: '新しい担当者にあいさつしないまま。縁が薄くなった',
        ),
        PublicDemoRandomEventKind.lifeEvent => PublicDemoRandomEventEffect(
          satisfaction: {t!: -3},
          text: 'お祝いをしなかった',
        ),
        PublicDemoRandomEventKind.certPassed => PublicDemoRandomEventEffect(
          satisfaction: {t!: -2},
          text: '合格に何もしなかった',
        ),
        PublicDemoRandomEventKind.clientBankruptcy =>
          misfortune
              ? PublicDemoRandomEventEffect(
                  endContract: {c!},
                  lossAfterClose: bankruptcyLoss,
                  text: '取引先が倒産した。30万円が入らず、契約も今月末で終わる',
                )
              : const PublicDemoRandomEventEffect(text: '取引先はなんとか持ちこたえた'),
        PublicDemoRandomEventKind.poachDrive => PublicDemoRandomEventEffect(
          satisfaction: each(-6),
          reputation: -1,
          text: '引き抜きの誘いを放っておいた。気持ちが揺れている',
        ),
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
          text: '予算削減を受け入れた（単価−3万円/月）',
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
          text: '契約が今月末で終わった',
        ),
        PublicDemoRandomEventKind.companyTrip => _tripEffect(trip),
        PublicDemoRandomEventKind.rateRevision =>
          event.good
              ? PublicDemoRandomEventEffect(
                  rate: {c!: revisionCut},
                  text: '返事をしないまま、客先の案どおり単価が少し上がった（+1万円/月）',
                )
              : PublicDemoRandomEventEffect(
                  rate: {c!: -revisionCut},
                  relation: {c: -3},
                  text: '返事をしないまま、改定案で単価が下がった（−1万円/月）',
                ),
        PublicDemoRandomEventKind.sideJobRequest => PublicDemoRandomEventEffect(
          satisfaction: {t!: -4},
          text: '副業の相談に返事をしなかった',
        ),
        PublicDemoRandomEventKind.latePayment => PublicDemoRandomEventEffect(
          text: event.good
              ? '早めの入金を受け取った'
              : '支払いの遅れを受け入れた（30万円は翌月に入る）',
        ),
        PublicDemoRandomEventKind.hiringMarket => PublicDemoRandomEventEffect(
          satisfaction: each(-3),
          losesCandidate: true,
          text: '採用市場の変化に手を打たなかった。候補者は他社に決まった',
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
          text: '紹介料10万円で応募者に会うことにした',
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
              ? (targetWorking ? '資格に合格し、単価が2万円/月上がる' : '資格に合格した')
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
          text: success ? '交渉して単価を据え置けた' : '交渉は不調で単価が3万円/月下がる',
        );
      case (PublicDemoRandomEventKind.budgetCut, 'meetHalfway'):
        return PublicDemoRandomEventEffect(
          relation: {c!: 3},
          rate: {c: -10000},
          text: '単価を1万円/月だけ下げた',
        );
      case (PublicDemoRandomEventKind.staffRequest, 'send'):
        return PublicDemoRandomEventEffect(
          relation: success ? const {} : {c!: -1},
          startStaffContract: success,
          text: success
              ? '増員を受けた（${PublicDemoContractPeriod.range(event.month + 1, event.month + staffRequestTermMonths)}）'
              : '増員の提案は見送られた',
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
          text: success ? '出向いて契約を更新してもらえた' : '出向いたが、契約は今月末で終わる',
        );
      case (PublicDemoRandomEventKind.earlyEnd, 'discount'):
        return PublicDemoRandomEventEffect(
          relation: {c!: 3},
          extendContract: {c: -20000},
          text: '単価を2万円/月下げて更新してもらった',
        );
      case (PublicDemoRandomEventKind.taxAdvice, 'advisor'):
        return PublicDemoRandomEventEffect(
          cashAtClose: 120000,
          laterCash: success ? -taxRefund : -120000,
          laterCashMonth: PublicDemoCalendar.fiscalYearEndOf(event.month),
          text: success ? '税理士に頼んだ（3月に30万円戻る）' : '税理士に頼んだ（3月に12万円戻る）',
        );
      case (PublicDemoRandomEventKind.taxAdvice, 'diy'):
        return PublicDemoRandomEventEffect(
          laterCash: success ? -taxSmallRefund : 0,
          laterCashMonth: PublicDemoCalendar.fiscalYearEndOf(event.month),
          text: success ? '自分で手続きした（3月に15万円戻る）' : '自分で調べたが、戻りはなかった',
        );
      case (PublicDemoRandomEventKind.summerHeat, 'allowance'):
        return PublicDemoRandomEventEffect(
          cashAtClose: heatAllowancePerPerson * members.length,
          text: '暑さ対策の手当を出した',
        );
      case (PublicDemoRandomEventKind.summerHeat, 'consult'):
        return PublicDemoRandomEventEffect(
          satisfaction: success ? const {} : each(-3),
          text: success ? '時差出勤が認められた' : '時差出勤は一部だけ認められた',
        );
      case (PublicDemoRandomEventKind.yearEndParty, 'companyPaid'):
        return PublicDemoRandomEventEffect(
          satisfaction: each(5),
          cashAtClose: partyCostPerPerson * members.length,
          text: '会社持ちで忘年会を開いた',
        );
      case (PublicDemoRandomEventKind.yearEndParty, 'withClients'):
        return PublicDemoRandomEventEffect(
          satisfaction: each(3),
          relation: each(3),
          cashAtClose: partyCostPerPerson * members.length,
          text: '客先も招いて忘年会を開いた',
        );
      case (PublicDemoRandomEventKind.fiscalRush, 'sendWaiting'):
        return PublicDemoRandomEventEffect(
          satisfaction: {if (t != null) t: 2},
          cashAtClose: -rushWaitingPay,
          text: '待機の人が駆け込みの作業を受けた（+30万円）',
        );
      case (PublicDemoRandomEventKind.fiscalRush, 'overtime'):
        return PublicDemoRandomEventEffect(
          satisfaction: {if (c != null) c: -6},
          cashAtClose: -rushOvertimePay,
          text: '残業で駆け込みの作業を受けた（+15万円）',
        );
      case (PublicDemoRandomEventKind.clientReorg, 'greet'):
        return PublicDemoRandomEventEffect(
          relation: {c!: success ? 3 : -3},
          text: success ? '新しい担当者にあいさつできた' : '新しい担当者とは話がかみ合わなかった',
        );
      case (PublicDemoRandomEventKind.clientReorg, 'handover'):
        return PublicDemoRandomEventEffect(
          relation: {c!: -2},
          cashAtClose: reorgHandoverCost,
          text: '引き継ぎ資料と手土産を送った（3万円）',
        );
      case (PublicDemoRandomEventKind.lifeEvent, 'gift'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 6},
          reputation: 1,
          cashAtClose: lifeGift,
          text: 'お祝い金を出した（5万円）',
        );
      case (PublicDemoRandomEventKind.lifeEvent, 'leave'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 8},
          reputation: 2,
          relation: {if (c != null) c: -2},
          text: '休みを取りやすくした',
        );
      case (PublicDemoRandomEventKind.certPassed, 'raise'):
        return PublicDemoRandomEventEffect(
          rate: success && c != null ? {c: certRaise} : const {},
          text: success ? '合格を伝え、単価が2万円/月上がる' : '単価交渉は次の更新に持ち越し',
        );
      case (PublicDemoRandomEventKind.certPassed, 'bonus'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 5},
          reputation: 2,
          cashAtClose: certBonus,
          text: '合格祝いを出した（3万円）',
        );
      case (PublicDemoRandomEventKind.clientBankruptcy, 'insurance'):
        return PublicDemoRandomEventEffect(
          endContract: misfortune ? {c!} : const {},
          cashAtClose: bankruptcyInsurance,
          text: '取引の保険に入った（5万円）',
        );
      case (PublicDemoRandomEventKind.clientBankruptcy, 'prepay'):
        return PublicDemoRandomEventEffect(
          endContract: misfortune && !success ? {c!} : const {},
          lossAfterClose: misfortune && !success ? bankruptcyLoss : 0,
          text: success ? '支払いを前倒ししてもらった' : '支払いの前倒しは断られた',
        );
      case (PublicDemoRandomEventKind.poachDrive, 'talkAll'):
        return PublicDemoRandomEventEffect(
          satisfaction: each(2),
          text: '狙われた人みんなと短く面談した',
        );
      case (PublicDemoRandomEventKind.poachDrive, 'bonusAll'):
        return PublicDemoRandomEventEffect(
          satisfaction: each(1),
          cashAtClose: poachBonusPerPerson * members.length,
          text: '狙われた人みんなに寸志を出した',
        );
      case (PublicDemoRandomEventKind.extraLoan, 'borrow'):
        return const PublicDemoRandomEventEffect(
          cashAtClose: extraLoanFee,
          loan: extraLoanPrincipal,
          text: '銀行から200万円を追加で借りた',
        );
      case (PublicDemoRandomEventKind.rateRevision, 'accept'):
        return PublicDemoRandomEventEffect(
          extendContract: {
            c!: event.good ? revisionRaise : -revisionCut,
          },
          relation: {c: 3},
          text: event.good
              ? '好条件で更新した（単価+2万円/月）'
              : '改定案を受けて更新した（単価−1万円/月）',
        );
      case (PublicDemoRandomEventKind.rateRevision, 'negotiate'):
        if (success) {
          final raise = event.good ? revisionBigRaise : revisionRaise;
          return PublicDemoRandomEventEffect(
            extendContract: {c!: raise},
            text: '交渉がまとまった（単価+${raise ~/ 10000}万円/月で更新）',
          );
        }
        return event.good
            ? PublicDemoRandomEventEffect(
                extendContract: {c!: revisionCut},
                relation: {c: -3},
                text: '上積みはできず、単価+1万円/月で更新した',
              )
            : PublicDemoRandomEventEffect(
                rate: {c!: -revisionFailCut},
                relation: {c: -6},
                text: '交渉は決裂した（単価−2万円/月・関係が悪化）',
              );
      case (PublicDemoRandomEventKind.rateRevision, 'withdraw'):
        return PublicDemoRandomEventEffect(
          endContract: {c!},
          satisfaction: {c: 4},
          text: '客先から撤退した。今月末で契約終了、人は次の案件に出せる',
        );
      case (PublicDemoRandomEventKind.sideJobRequest, 'allow'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 8},
          rate: event.good && targetWorking ? {t: sideJobSkillRaise} : const {},
          reputation: event.good
              ? (targetWorking ? 0 : 2)
              : (targetWorking ? 0 : 1),
          relation: !event.good && targetWorking ? {t: -4} : const {},
          declaresSideJob: true,
          text: '副業を許可した',
        );
      case (PublicDemoRandomEventKind.sideJobRequest, 'conditional'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 5},
          rate: event.good && targetWorking ? {t: sideJobSmallRaise} : const {},
          declaresSideJob: true,
          text: '競合と時間の上限を決めて副業を認めた',
        );
      case (PublicDemoRandomEventKind.sideJobRequest, 'forbid'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: event.good ? -9 : -6},
          text: '副業は認めなかった',
        );
      case (PublicDemoRandomEventKind.sideJobRequest, 'allowance'):
        return PublicDemoRandomEventEffect(
          satisfaction: {t!: 3},
          cashAtClose: sideJobAllowance,
          declaresSideJob: true,
          text: '手当を出して、本業に専念してもらう',
        );
      case (PublicDemoRandomEventKind.latePayment, 'chase'):
        return success
            ? PublicDemoRandomEventEffect(
                cashAtClose: -latePaymentAmount,
                laterCash: latePaymentAmount,
                laterCashMonth: event.month + 1,
                relation: {c!: -3},
                text: '催促して、30万円が今月入ることになった',
              )
            : PublicDemoRandomEventEffect(
                relation: {c!: -6},
                text: '催促しても、支払いは翌月のままだった',
              );
      case (PublicDemoRandomEventKind.latePayment, 'installment'):
        return PublicDemoRandomEventEffect(
          cashAtClose: -latePaymentAmount ~/ 2,
          laterCash: latePaymentAmount ~/ 2,
          laterCashMonth: event.month + 1,
          relation: {c!: 5},
          text: '分割払いを受け入れた（今月15万円・来月15万円）',
        );
      case (PublicDemoRandomEventKind.latePayment, 'stop'):
        return PublicDemoRandomEventEffect(
          cashAtClose: -latePaymentAmount,
          laterCash: latePaymentAmount,
          laterCashMonth: event.month + 1,
          endContract: {c!},
          relation: {c: -20},
          text: '取引を停止した。30万円は今月回収し、今月末で契約終了',
        );
      case (PublicDemoRandomEventKind.latePayment, 'loan'):
        return PublicDemoRandomEventEffect(
          cashAtClose: -latePaymentAmount,
          laterCash: latePaymentAmount + shortLoanInterest,
          laterCashMonth: event.month + 1,
          text: '30万円の短期融資でつないだ（来月32万円を返済）',
        );
      case (PublicDemoRandomEventKind.latePayment, 'thank'):
        return PublicDemoRandomEventEffect(
          relation: {c!: 8},
          text: '早めの支払いにお礼を伝えた',
        );
      case (PublicDemoRandomEventKind.latePayment, 'askRaise'):
        return success
            ? PublicDemoRandomEventEffect(
                rate: {c!: followUpRaise},
                text: '単価の相談がまとまった（+1万円/月）',
              )
            : PublicDemoRandomEventEffect(
                relation: {c!: -3},
                text: '単価の相談は見送られた',
              );
      case (PublicDemoRandomEventKind.hiringMarket, 'now'):
        return const PublicDemoRandomEventEffect(
          cashAtClose: hiringAdCost,
          addsReferral: true,
          text: '値上がり前に候補者に声をかけた',
        );
      case (PublicDemoRandomEventKind.hiringMarket, 'wait'):
        return const PublicDemoRandomEventEffect(
          losesCandidate: true,
          text: '募集の準備をして、応募が増えるのを待つ',
        );
      case (PublicDemoRandomEventKind.hiringMarket, 'care'):
        return PublicDemoRandomEventEffect(
          satisfaction: each(3),
          cashAtClose: hiringPerkPerPerson * members.length,
          losesCandidate: true,
          text: '社員の待遇を整えた',
        );
      case (PublicDemoRandomEventKind.companyTrip, _):
        return _tripEffect(trip);
      default:
        return PublicDemoRandomEventEffect(text: '${kind.title}は見送った');
    }
  }

  /// 社員旅行の効果（[trip] は [PublicDemoCompanyTrip.resolve] の結果）.
  static PublicDemoRandomEventEffect _tripEffect(PublicDemoTripResult? trip) {
    if (trip == null) {
      return const PublicDemoRandomEventEffect(text: '社員旅行は見送った');
    }
    final destination = trip.destination;
    if (destination == null) {
      return PublicDemoRandomEventEffect(
        satisfaction: trip.satisfaction,
        text: trip.expecters.isEmpty
            ? '今年は社員旅行をやらなかった'
            : '今年は社員旅行をやらなかった。期待していた${trip.expecters.length}人が少しがっかりした',
      );
    }
    return PublicDemoRandomEventEffect(
      satisfaction: trip.satisfaction,
      relation: const {},
      cashAtClose: trip.cost,
      text:
          '社員旅行（${destination.label}）に${trip.attendees.length}人が行った'
          '${trip.blocked.isEmpty ? '' : '（客先との調整がつかず${trip.blocked.length}人は不参加）'}',
    );
  }

  /// 社員旅行の判断シート（近場・温泉・遠方。画面の「今年はやらない」は選ばない場合）.
  static List<PublicDemoRandomEventOption> _tripOptions({
    required PublicDemoRandomEventInstance event,
    required PublicDemoState state,
    required PublicDemoWorkflowState workflow,
    required PublicDemoTraitBand Function(String id) sociabilityOf,
  }) {
    final generous =
        PublicDemoWelfare.packageIn(state.management, event.month) ==
        PublicDemoWelfarePackage.generous;
    final options = <PublicDemoRandomEventOption>[];
    for (final destination in PublicDemoTripDestination.values) {
      final result = PublicDemoCompanyTrip.resolve(
        state: state,
        workflow: workflow,
        event: event,
        destination: destination,
        sociabilityOf: sociabilityOf,
      );
      final n = result.attendees.length;
      final missed = result.blocked.length;
      options.add(
        PublicDemoRandomEventOption(
          id: destination.optionId,
          label: destination.label,
          cost: result.cost,
          outcome: '参加$n人・満足度+${destination.satisfaction}',
          merit: '${destination.scene}・本音が聞ける',
          demerit:
              '${destination.costPerPerson ~/ 10000}万×$n人＝${result.cost ~/ 10000}万'
              '${missed == 0 ? '' : '・$missed人は調整がつかず不参加'}'
              '${generous ? '・補助${PublicDemoCompanyTrip.generousSubsidyPercent}％' : ''}',
          resultDetail: '旅先では、仕事の話より私生活の話がはずんだ',
        ),
      );
    }
    return options;
  }

  /// 取引先の倒産リスク: 月末に分かった結末の1行（判断していたとき）.
  static String bankruptcyCloseText({
    required String? optionId,
    required bool success,
    required bool misfortune,
  }) {
    if (!misfortune) return '取引先はなんとか持ちこたえた';
    if (optionId == 'prepay' && success) {
      return '取引先が倒産した。前倒しの話がついていたので、引き継ぎ先と契約が続く';
    }
    return optionId == 'insurance'
        ? '取引先が倒産した。保険でお金の損はないが、契約は今月末で終わる'
        : '取引先が倒産した。30万円が入らず、契約も今月末で終わる';
  }

  static String _man(int yen) => '${(yen / 10000).round()}万円';

  /// 製品版「破産まで」調整3: 2年目からイベントのお金の出入りを年ごとに
  /// 大きくする（2年目125%、3年目150%…）. ほかの遊び方と1年目は100%.
  static const int moneyScaleStepPercent = 25;

  static int moneyScalePercentFor(PublicDemoState state) =>
      state.playMode.isUntilBankruptcy && state.year >= 2
      ? 100 + moneyScaleStepPercent * (state.year - 1)
      : 100;

  /// 出来事ごとの倍率. 支払い遅延は実際の請求の一部（固定額）なので大きくしない.
  static int moneyScalePercentOf(
    PublicDemoRandomEventKind kind,
    PublicDemoState state,
  ) => kind == PublicDemoRandomEventKind.latePayment
      ? 100
      : moneyScalePercentFor(state);

  static int _scale(int yen, int percent) =>
      percent == 100 ? yen : (yen * percent / 100).round();

  /// [option] with its cost scaled for [percent].
  static PublicDemoRandomEventOption scaledOption(
    PublicDemoRandomEventOption option,
    int percent,
  ) => percent == 100 || option.cost == 0
      ? option
      : PublicDemoRandomEventOption(
          id: option.id,
          label: option.label,
          outcome: option.outcome,
          cost: _scale(option.cost, percent),
          usesTurn: option.usesTurn,
          chancePercent: option.chancePercent,
          chanceReason: option.chanceReason,
          failOutcome: option.failOutcome,
          disabledReason: option.disabledReason,
          merit: option.merit,
          demerit: option.demerit,
          resultDetail: option.resultDetail,
          failDetail: option.failDetail,
        );

  /// [effect] with its money scaled for [percent] (the loan principal stays).
  static PublicDemoRandomEventEffect scaledEffect(
    PublicDemoRandomEventEffect effect,
    int percent,
  ) =>
      percent == 100 ||
          (effect.cashAtClose == 0 &&
              effect.laterCash == 0 &&
              effect.lossAfterClose == 0)
      ? effect
      : PublicDemoRandomEventEffect(
          satisfaction: effect.satisfaction,
          reputation: effect.reputation,
          relation: effect.relation,
          rate: effect.rate,
          endContract: effect.endContract,
          extendContract: effect.extendContract,
          cashAtClose: _scale(effect.cashAtClose, percent),
          laterCash: _scale(effect.laterCash, percent),
          laterCashMonth: effect.laterCashMonth,
          loan: effect.loan,
          startStaffContract: effect.startStaffContract,
          addsReferral: effect.addsReferral,
          lossAfterClose: _scale(effect.lossAfterClose, percent),
          declaresSideJob: effect.declaresSideJob,
          losesCandidate: effect.losesCandidate,
          text: '${effect.text}（金額は$percent%）',
        );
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
