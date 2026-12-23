import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../../game/public_demo/public_demo_troubles.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// トラブルイベント（Owner決定 2026-12-18）: 社員のトラブルの対応と、
/// セキュリティ研修の判断待ち＋判断シート.
class PublicDemoTroubleDecisions {
  const PublicDemoTroubleDecisions._();

  /// 空いた現場（16）と社員の相談（18）のあいだ.
  static const int troubleImportance = 17;

  /// 福利厚生の見直し（36）の次.
  static const int trainingImportance = 37;

  static const String trainingId = 'security-training';
  static const String _train = 'train';
  static const String _skip = PublicDemoStoryEvent.skipOptionId;
  static const String _idPrefix = 'trouble-';

  static String _nameOf(PublicDemoAggregate aggregate, String id) =>
      aggregate.workflow.engineers.where((e) => e.id == id).firstOrNull?.name ??
      id;

  static String _man(int yen) => publicDemoManYen(yen);

  static List<PublicDemoPendingDecision> pending(
    PublicDemoAggregate aggregate,
  ) {
    if (aggregate.state.isCloseBlocked) return const [];
    return [
      for (final t in aggregate.openTroubles)
        PublicDemoPendingDecision(
          id: '$_idPrefix${t.engineerId}',
          kind: PublicDemoDecisionKind.trouble,
          title: '${_nameOf(aggregate, t.engineerId)}の${t.kind.label}',
          detail: '今月中に対応を決めないと「放置」になり、悪い結果が出る',
          costLabel: _costLabel(
            t.kind.responses.first,
            aggregate.troubleCostOf(t, t.kind.responses.first),
          ),
          importance: troubleImportance,
          engineerId: t.engineerId,
          personId: t.engineerId,
          buttonLabel: '対応を決める',
        ),
      if (aggregate.canOfferSecurityTraining)
        PublicDemoPendingDecision(
          id: trainingId,
          kind: PublicDemoDecisionKind.securityTraining,
          title: 'セキュリティ研修',
          detail: '情報漏洩・端末紛失が起きにくく、被害も小さくなる（1年）',
          costLabel: _man(aggregate.securityTrainingCost),
          importance: trainingImportance,
          buttonLabel: '研修を決める',
        ),
    ];
  }

  static String _costLabel(PublicDemoTroubleResponse r, int cash) => [
    if (r.usesAction) '行動1',
    if (cash > 0) _man(cash),
    if (!r.usesAction && cash <= 0) 'なし',
  ].join('・');

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => decision.kind == PublicDemoDecisionKind.securityTraining
      ? _trainingSpec(aggregate, decision)
      : _troubleSpec(aggregate, decision);

  /// 対応の結果を1行で（満足度・評判・客先との関係・取引先の信頼度）.
  static String _effects(
    PublicDemoAggregate aggregate,
    PublicDemoTrouble trouble,
    PublicDemoTroubleResponse response,
  ) {
    final site = aggregate.troubleSiteOf(trouble.engineerId);
    final clientId = aggregate.troubleClientOf(trouble.engineerId);
    final answered = PublicDemoTrouble(
      engineerId: trouble.engineerId,
      kind: trouble.kind,
      month: trouble.month,
      responseId: response.isLeave ? null : response.id,
    );
    final outcome = PublicDemoTroubles.outcomeOf(
      answered,
      trained: aggregate.securityTrained,
      onSite: site != null,
    );
    String signed(int v) => v > 0 ? '+$v' : '$v';
    final trust = clientId == null
        ? null
        : aggregate.management.clientBook.trustOf(clientId);
    final drop = clientId == null ? 0 : outcome.trustDrop;
    final parts = [
      if (outcome.satisfaction != 0) '満足度${signed(outcome.satisfaction)}',
      if (outcome.reputation != 0) '評判${signed(outcome.reputation)}',
      if (outcome.relation != 0) '客先との関係${signed(outcome.relation)}',
      if (drop > 0 && trust != null)
        drop >= 2 && trust.index < 2
            ? '取引先の信頼が底を割り、全員の契約が終わる'
            : '取引先の信頼が$drop段下がる',
      if (drop == 0 && clientId != null && trouble.kind.touchesClient)
        '取引先の信頼は下がらない',
      if (response.restrains) 'この人の酒のトラブルが起きにくくなる',
      if (response.warns) 'この人の勤怠の問題が起きにくくなる',
      if (response.declares) '同じ副業の問題は起きない',
      if (response.debtRisk) '借金が膨らみ、差し押さえになりやすくなる',
      if (response.attendanceIssue) '来月の面談に響く',
      if (response.forcesWarning) '退職の予兆が出る',
      if (response.repaidNextMonth > 0)
        '来月の締めで${_man(response.repaidNextMonth)}戻る',
    ];
    return parts.isEmpty ? '大きな影響はない' : parts.join('・');
  }

  static PublicDemoDecisionSpec _troubleSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final trouble = aggregate.troubleOf(id)!;
    final kind = trouble.kind;
    final site = aggregate.troubleSiteOf(id);
    final clientId = aggregate.troubleClientOf(id);
    final trust = clientId == null
        ? null
        : aggregate.management.clientBook.trustOf(clientId);
    final siteLine = site == null
        ? ''
        : '。現場は${aggregate.assignmentTitleOf(site)}'
              '${trust == null ? '' : '（取引先の信頼：${trust.label}）'}';
    final unanswered = _effects(aggregate, trouble, kind.unanswered);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameの${kind.label}にどう対応するか',
      situation: '$name：${kind.story}$siteLine',
      hiyoriOpinion: switch (kind.category) {
        PublicDemoTroubleCategory.security =>
          '情報の事故は、動きが遅いほど取引先の信頼を失います。すぐに動きましょう。',
        PublicDemoTroubleCategory.alcohol =>
          'お酒の席のことでも、取引先は見ています。一度きちんと伝えましょう。',
        PublicDemoTroubleCategory.money =>
          'お金のことは放っておくと膨らみます。本人の事情も聞いてあげてください。',
        PublicDemoTroubleCategory.attendance => '遅刻や欠勤は、続くと現場の信頼に響きます。',
        PublicDemoTroubleCategory.client => '現場の人とのもめごとは、早めに謝るのがいちばんです。',
        PublicDemoTroubleCategory.sideJob => '副業の扱いは、はっきり決めておかないとまた起きます。',
        PublicDemoTroubleCategory.sns => '炎上は時間が経つほど広がります。早い対応が大事です。',
      },
      salesOpinion: '',
      ifNothing: '放置になる：$unanswered',
      options: [
        for (final r in kind.responses)
          PublicDemoDecisionOption(
            id: r.id,
            label: r.label,
            cost: _costLabel(r, aggregate.troubleCostOf(trouble, r)),
            payment: aggregate.troubleCostOf(trouble, r) > 0
                ? PublicDemoPaymentTiming.monthEnd
                : null,
            outcome: _effects(aggregate, trouble, r),
            ifDeclined: '',
            disabledReason: aggregate.troubleBlockReason(id, r.id),
            pass: r.isLeave,
          ),
      ],
    );
  }

  static PublicDemoDecisionSpec _trainingSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final cost = aggregate.securityTrainingCost;
    // 受ける前に分かる数字: 元の確率（1人・1か月あたり）と研修後.
    final security = [
      for (final k in PublicDemoTroubleKind.values)
        if (k.isSecurity) k,
    ];
    String percent(int bpTotal) {
      final v = bpTotal / 100;
      return v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
    }

    final lowBp = security.fold<int>(0, (a, k) => a + k.bp[0]);
    final midBp = security.fold<int>(0, (a, k) => a + k.bp[1]);
    final after = PublicDemoTroubles.trainedChancePercent;
    final chanceLine = security.isEmpty
        ? null
        : '起きる確率（1人・1か月）：素行の低い人 ${percent(lowBp)}% → ${percent(lowBp * after ~/ 100)}%、'
              'ふつうの人 ${percent(midBp)}% → ${percent(midBp * after ~/ 100)}%';
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: 'セキュリティ研修を受けさせるか',
      situation:
          '全員に情報管理と端末の扱いを教える。費用は${_man(cost)}（今月の締めで払う）。'
          '来月から1年のあいだ、効く'
          '${chanceLine == null ? '' : '\n$chanceLine'}',
      hiyoriOpinion: '素行に不安のある人がいるなら、受けておくと安心です。',
      salesOpinion: '',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: '今のまま。情報漏洩・端末紛失は、起きたら取引先の信頼に響く',
      ifNothingBad: false,
      options: [
        PublicDemoDecisionOption(
          id: _train,
          label: '研修を受けさせる',
          cost: _man(cost),
          payment: PublicDemoPaymentTiming.monthEnd,
          outcome:
              '情報漏洩・端末紛失が起きる確率が${PublicDemoTroubles.trainedChancePercent}%に。'
              '起きても、取引先の信頼の下がりが1段小さく、費用と評判の下がりは半分',
          ifDeclined: '',
          disabledReason: aggregate.securityTrainingBlockReason,
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '今はしない',
          cost: 'なし',
          outcome: '費用はかからない',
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
    if (decision.kind == PublicDemoDecisionKind.securityTraining) {
      return PublicDemoDecisionResult(
        optionId == _train ? aggregate.trainSecurity() : aggregate,
      );
    }
    final id = decision.engineerId!;
    if (optionId == PublicDemoTroubleResponse.leaveId) {
      return PublicDemoDecisionResult(aggregate);
    }
    return PublicDemoDecisionResult(aggregate.respondToTrouble(id, optionId));
  }
}
