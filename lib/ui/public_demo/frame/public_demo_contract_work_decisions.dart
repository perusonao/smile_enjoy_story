import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_client_catalog.dart';
import '../../../game/public_demo/public_demo_contract_work.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_satisfaction_text.dart';

/// 受託案件（Owner決定 2026-12-21）: オファーと、進捗が遅れたときの判断シート.
///
/// どちらも急がない判断（答えなくても月は進む。オファーはその月かぎり、
/// 遅れの判断は答えなければ「このまま進める」）。選ぶ前に、報酬・納期・人数・
/// 違約金と、各選択肢の費用と副作用を明記する。隠れた難度は出さない
/// （単価が高い案件ほど要求が重い傾向がある、とだけ伝える）.
class PublicDemoContractWorkDecisions {
  const PublicDemoContractWorkDecisions._();

  /// Pマーク（37）の次.
  static const int importance = 38;

  static const String offerId = 'contract-offer';
  static const String delayId = 'contract-delay';

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _man(int yen) => publicDemoManYen(yen);

  static String _clientName(String clientId) =>
      PublicDemoCompanyCatalog.nameOf(clientId);

  static String _nameOf(PublicDemoAggregate aggregate, String id) =>
      aggregate.workflow.engineers
          .where((e) => e.id == id)
          .firstOrNull
          ?.name ??
      id;

  /// 判断待ちに並べるもの（オファー・遅れの判断）.
  static List<PublicDemoPendingDecision> pending(
    PublicDemoAggregate aggregate,
  ) => [
    if (aggregate.contractOffer case final offer?)
      PublicDemoPendingDecision(
        id: offerId,
        kind: PublicDemoDecisionKind.contractOffer,
        title: '受託の依頼：${offer.title}',
        detail:
            '${_clientName(offer.clientId)}・${_man(offer.fee)}・'
            '${PublicDemoContractPeriod.range(offer.startMonth, offer.deadlineMonth)}・${offer.headcount}名',
        costLabel: 'なし',
        importance: importance,
        buttonLabel: '条件を見る',
      ),
    if (aggregate.contractDelayDue case final project?)
      PublicDemoPendingDecision(
        id: delayId,
        kind: PublicDemoDecisionKind.contractDelay,
        title: '受託が遅れています：${project.title}',
        detail:
            '進捗${project.progressPercent}％（予定${project.scheduledPercent}％）・'
            '見込み約${aggregate.contractProjectedPercent(project).clamp(0, 100)}％',
        costLabel: 'なし',
        // 納期が近いほど先に（ほかの急がない判断より前）.
        importance: importance - 1,
        buttonLabel: '対応を決める',
      ),
  ];

  /// 営業タブのカードから開く（今ある判断を返す）.
  static PublicDemoPendingDecision? decisionFor(PublicDemoAggregate aggregate) =>
      pending(aggregate).firstOrNull;

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => decision.kind == PublicDemoDecisionKind.contractDelay
      ? _delaySpec(aggregate, decision)
      : _offerSpec(aggregate, decision);

  // -------------------------------------------------------------------------
  // オファー
  // -------------------------------------------------------------------------

  /// 力の高い人から [count] 名.
  static List<String> strongTeam(PublicDemoAggregate aggregate, int count) => [
    for (final e in aggregate.contractEligibleByCapability.take(count)) e.id,
  ];

  /// 待機が長い人から [count] 名（SESで決まりにくい人を、受託で働かせる）.
  static List<String> idleTeam(PublicDemoAggregate aggregate, int count) => [
    for (final e in aggregate.contractEligibleByIdleness.take(count)) e.id,
  ];

  static String _teamLine(PublicDemoAggregate aggregate, List<String> ids) =>
      ids.map((id) => _nameOf(aggregate, id)).join('・');

  static PublicDemoDecisionSpec _offerSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final offer = aggregate.contractOffer;
    if (offer == null) {
      return PublicDemoDecisionSpec(
        id: offerId,
        title: '受託の依頼',
        situation: '依頼は見送りになりました',
        hiyoriOpinion: '',
        salesOpinion: '',
        options: [
          PublicDemoDecisionOption(
            id: _skip,
            label: '閉じる',
            cost: 'なし',
            ifDeclined: '',
            pass: true,
          ),
        ],
      );
    }
    final strong = strongTeam(aggregate, offer.headcount);
    final sparing = idleTeam(aggregate, offer.headcount);
    final blockers = aggregate.contractAcceptBlockers(offer, strong);
    final deadline = publicDemoMonthLabel(offer.deadlineMonth);
    final payout = publicDemoMonthLabel(offer.payoutMonth);
    final sameTeam = _teamLine(aggregate, strong) == _teamLine(aggregate, sparing);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '受託案件を受けるか',
      situation:
          '${_clientName(offer.clientId)}から「${offer.title}」の依頼。'
          '報酬${_man(offer.fee)}（人月${_man(offer.feePerPersonMonth)}）・'
          '${offer.headcount}名で${PublicDemoContractPeriod.range(offer.startMonth, offer.deadlineMonth)}（${offer.durationMonths}か月）・納期は$deadline。'
          '納品できれば$payoutに一括で入金。間に合わなければ違約金${_man(offer.penalty)}'
          'と、評判・信頼度が下がる',
      hiyoriOpinion:
          '担当の${offer.headcount}名は${PublicDemoContractPeriod.range(offer.startMonth, offer.deadlineMonth)}、SESの案件に出せません。'
          '遅れたら残業・増員・納期交渉で立て直す必要があります。'
          '単価が高い案件ほど要求が重い傾向があります。',
      salesOpinion: '納品できれば一括で大きな利益になり、取引先の信頼度も上がります。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: '見送りになる（来月以降にまた届くことがある）',
      ifNothingBad: false,
      options: [
        PublicDemoDecisionOption(
          id: 'accept:strong',
          label: '力のある人で受ける',
          cost: strong.isEmpty ? '担当なし' : _teamLine(aggregate, strong),
          outcome: '$deadlineまでに仕上げる・納品で${_man(offer.fee)}',
          merit: '進みが速く、間に合いやすい',
          demerit: '力のある人がSESに出せなくなる',
          ifDeclined: '',
          disabledReason: blockers.firstOrNull,
        ),
        if (!sameTeam)
          PublicDemoDecisionOption(
            id: 'accept:idle',
            label: '待機が長い人で受ける',
            cost: _teamLine(aggregate, sparing),
            outcome: '$deadlineまでに仕上げる・納品で${_man(offer.fee)}',
            merit: '決まりにくい人を働かせられ、力のある人はSESに残せる',
            demerit: '力が足りないと進みが遅く、間に合わないことがある',
            ifDeclined: '',
            disabledReason: aggregate
                .contractAcceptBlockers(offer, sparing)
                .firstOrNull,
          ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '断る',
          cost: 'なし',
          outcome: '今までどおりSESに専念する',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // 遅れの判断
  // -------------------------------------------------------------------------

  static PublicDemoDecisionSpec _delaySpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final project = aggregate.contractDelayDue;
    if (project == null) {
      return PublicDemoDecisionSpec(
        id: delayId,
        title: '受託の遅れ',
        situation: '今は判断することがありません',
        hiyoriOpinion: '',
        salesOpinion: '',
        options: [
          PublicDemoDecisionOption(
            id: _skip,
            label: '閉じる',
            cost: 'なし',
            ifDeclined: '',
            pass: true,
          ),
        ],
      );
    }
    final projected = aggregate.contractProjectedPercent(project).clamp(0, 100);
    final pay = aggregate.contractOvertimePay(project);
    final candidates = aggregate.contractAddCandidates;
    final addName = candidates.isEmpty ? null : candidates.first.name;
    final chance = aggregate.contractExtensionChance(project);
    final newFee =
        project.fee * PublicDemoContractRules.extensionFeePercent ~/ 100;
    final streak = project.overtimeStreakBefore(aggregate.state.month);
    final tired = PublicDemoContractRules.overtimeSatisfactionDelta(streak);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '受託の遅れにどう対応するか',
      situation:
          '「${project.title}」（${_clientName(project.clientId)}）は'
          '進捗${project.progressPercent}％で、予定の${project.scheduledPercent}％より遅れ。'
          'このままだと納期${publicDemoMonthLabel(project.deadlineMonth)}に'
          '約$projected％しか仕上がらない見込み。間に合わなければ違約金'
          '${_man(project.penalty)}',
      hiyoriOpinion:
          '残業は担当の満足度を下げます。続けるほど重くなり、退職にもつながります。',
      salesOpinion: '納期を守れば報酬${_man(project.fee)}。立て直す手はまだあります。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: 'このまま進める（間に合わなければ違約金）',
      options: [
        PublicDemoDecisionOption(
          id: 'delay:overtime',
          label: '残業で巻き返す',
          cost: _man(pay),
          payment: PublicDemoPaymentTiming.monthEnd,
          outcome: '今月の進みが${PublicDemoContractRules.overtimeOutputPercent - 100}％増える',
          merit: '今月の進みが増える',
          demerit: publicDemoActualSatisfactionText(
            aggregate,
            '担当の満足度$tired・残業代${_man(pay)}',
            {for (final id in project.memberIds) id: tired},
          ),
          ifDeclined: '',
          disabledReason: aggregate.contractDelayBlocker(
            PublicDemoContractDelayAction.overtime,
          ),
        ),
        PublicDemoDecisionOption(
          id: 'delay:add',
          label: '増員する',
          cost: addName ?? '待機中の人なし',
          outcome: '${addName ?? '待機中の人'}を加える',
          merit: '来月からは進みが増える',
          demerit: '今月は慣れるまで進みが半分・その人はSESに出せない',
          ifDeclined: '',
          disabledReason: aggregate.contractDelayBlocker(
            PublicDemoContractDelayAction.addMember,
          ),
        ),
        PublicDemoDecisionOption(
          id: 'delay:negotiate',
          label: '納期を交渉する',
          cost: 'なし',
          outcome: '通れば納期が1か月のびる（通る見込み$chance％）',
          chance: PublicDemoChance.ofPercent(chance),
          chanceNote: '$chance%',
          chanceReason: '取引先の信頼度が高いほど通りやすい',
          merit: '納期が1か月のびる',
          demerit: '通っても報酬が${_man(newFee)}に下がる。通らなければ信頼度が下がり、交渉は1回だけ',
          ifDeclined: '',
          disabledReason: aggregate.contractDelayBlocker(
            PublicDemoContractDelayAction.negotiate,
          ),
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: 'このまま進める',
          cost: 'なし',
          outcome: '何もしない',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
    String optionId,
  ) {
    if (decision.kind == PublicDemoDecisionKind.contractDelay) {
      return _applyDelay(aggregate, optionId);
    }
    return _applyOffer(aggregate, optionId);
  }

  static PublicDemoDecisionResult _applyOffer(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    final offer = aggregate.contractOffer;
    if (optionId == _skip) {
      return PublicDemoDecisionResult(aggregate.declineContractWork());
    }
    if (offer == null || !optionId.startsWith('accept:')) {
      return PublicDemoDecisionResult(aggregate);
    }
    final team = optionId == 'accept:idle'
        ? idleTeam(aggregate, offer.headcount)
        : strongTeam(aggregate, offer.headcount);
    final next = aggregate.acceptContractWork(team);
    if (identical(next, aggregate)) return PublicDemoDecisionResult(aggregate);
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: '受託案件を受けた',
        line:
            '「${offer.title}」を${_teamLine(aggregate, team)}で進める。'
            '納期は${publicDemoMonthLabel(offer.deadlineMonth)}',
        detail: '納品で${_man(offer.fee)}（${publicDemoMonthLabel(offer.payoutMonth)}入金）',
      ),
    );
  }

  static PublicDemoDecisionResult _applyDelay(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    final project = aggregate.contractDelayDue;
    final action = switch (optionId) {
      'delay:overtime' => PublicDemoContractDelayAction.overtime,
      'delay:add' => PublicDemoContractDelayAction.addMember,
      'delay:negotiate' => PublicDemoContractDelayAction.negotiate,
      _ => PublicDemoContractDelayAction.hold,
    };
    if (project == null) return PublicDemoDecisionResult(aggregate);
    final next = aggregate.answerContractDelay(action);
    if (identical(next, aggregate)) return PublicDemoDecisionResult(aggregate);
    final after = next.contractWork.active;
    final line = switch (action) {
      PublicDemoContractDelayAction.overtime => publicDemoActualSatisfactionText(
        aggregate,
        '残業で巻き返す（残業代${_man(aggregate.contractOvertimePay(project))}・'
        '担当の満足度${PublicDemoContractRules.overtimeSatisfactionDelta(project.overtimeStreakBefore(aggregate.state.month))}）',
        {
          for (final id in project.memberIds)
            id: PublicDemoContractRules.overtimeSatisfactionDelta(
              project.overtimeStreakBefore(aggregate.state.month),
            ),
        },
      ),
      PublicDemoContractDelayAction.addMember => '増員した（今月は慣れるまで進みが半分）',
      PublicDemoContractDelayAction.negotiate =>
        (after?.extended ?? false)
            ? '納期交渉が通り、納期が1か月のびた'
            : '納期交渉は断られた',
      PublicDemoContractDelayAction.hold => 'このまま進める',
    };
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: action != PublicDemoContractDelayAction.negotiate ||
            (after?.extended ?? false),
        title: '受託の遅れに対応した',
        line: line,
      ),
    );
  }
}
