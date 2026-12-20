import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 帰社日の毎月の判断（Owner決定 2026-12-20）: 強制イベント.
///
/// 帰社日がある月は、決め方（強制／任意／オンライン併用／廃止）を1件の判断
/// として出し、選ぶまで月を進められない。毎月同じことを繰り返すだけにならない
/// よう、前回の選択を一番上に「前回と同じ」として置き、1タップで決められる。
/// 効果（満足度・客先担当者との関係・来やすさ）は選択肢ごとに1行で示す.
class PublicDemoReturnDayDecisions {
  const PublicDemoReturnDayDecisions._();

  static const String decisionId = 'return-day-monthly';
  static const int importance = 8;

  static const String _samePrefix = 'return:';
  static const String sameOptionId = '${_samePrefix}same';

  static const String activityDecisionId = 'return-day-activity-monthly';
  static const String _activityPrefix = 'activity:';

  /// 今月まだ決めていないとき、必須の判断として並べる.
  /// 決め方を選んだあと（廃止以外）は、やることの判断が続く.
  static PublicDemoPendingDecision? pending(PublicDemoAggregate aggregate) {
    if (!aggregate.returnDayActive) return null;
    if (aggregate.returnDayBlockReason != null) return null;
    if (aggregate.management.returnDayChosenIn(aggregate.state.month)) {
      return _activityPending(aggregate);
    }
    final previous = aggregate.returnDayPolicy;
    return PublicDemoPendingDecision(
      id: decisionId,
      kind: PublicDemoDecisionKind.returnDay,
      title: '今月の帰社日を決める',
      detail: previous == null
          ? '強制・任意・オンライン併用・廃止から選ぶ'
          : '前回は「${previous.label}」。同じなら1タップで決められる',
      costLabel: '行動なし',
      importance: importance,
      buttonLabel: '帰社日を決める',
    );
  }

  static PublicDemoPendingDecision? _activityPending(
    PublicDemoAggregate aggregate,
  ) {
    final policy = aggregate.returnDayPolicy;
    if (policy == null || policy == PublicDemoReturnDayPolicy.abolished) {
      return null;
    }
    if (aggregate.returnDayActivityChosen) return null;
    return PublicDemoPendingDecision(
      id: activityDecisionId,
      kind: PublicDemoDecisionKind.returnDay,
      title: '帰社日にやることを決める',
      detail: '紹介・共有・会議・発表・親睦会・退職者挨拶から1つ（効果と費用はそれぞれ違う）',
      costLabel: '行動なし',
      importance: importance + 1,
      buttonLabel: 'やることを決める',
    );
  }

  /// やることの1行（効果と費用）.
  static String activityLine(
    PublicDemoAggregate aggregate,
    PublicDemoReturnDayActivity activity,
  ) {
    final policy = aggregate.returnDayPolicy;
    final attendees = policy == null
        ? 0
        : aggregate.returnDayPreview(policy).where((p) => p.attends).length;
    return switch (activity) {
      PublicDemoReturnDayActivity.introduction =>
        '効果：新人の満足度+${PublicDemoReturnDayActivity.introductionDelta}（定着）／費用：なし',
      PublicDemoReturnDayActivity.fieldShare =>
        '効果：客先担当者との関係+${PublicDemoReturnDayActivity.fieldShareRelationGain}・来た人が別の現場の分野を学ぶ／費用：なし',
      PublicDemoReturnDayActivity.meeting =>
        '効果：不満をためている人の満足度+${PublicDemoReturnDayActivity.meetingDelta}（制度への不満が解ける）／費用：なし',
      PublicDemoReturnDayActivity.presentation =>
        '効果：発表者のパラメータが1つ分かり、分野の経験がつく／費用：なし',
      PublicDemoReturnDayActivity.party =>
        '効果：来た人の満足度+${PublicDemoReturnDayActivity.partyDelta}／費用：${publicDemoManYen(PublicDemoReturnDayActivity.partyCostPerAttendee * attendees)}',
      PublicDemoReturnDayActivity.farewell =>
        '効果：残る人の満足度+${PublicDemoReturnDayActivity.farewellDelta}・退職理由が分かる（選ばないと逆に-${PublicDemoReturnDayActivity.farewellDelta}）／費用：なし',
    };
  }

  static PublicDemoDecisionSpec _activitySpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => PublicDemoDecisionSpec(
    id: decision.id,
    title: '帰社日にやること',
    situation: '決め方は「${aggregate.returnDayPolicy?.label}」。この日にやることを1つ選びます',
    hiyoriOpinion: '毎月同じでなくて大丈夫です。新人や退職者がいる月は、その人たちのための時間を取りましょう。',
    salesOpinion: '現場の話を持ち寄ると、客先への提案の材料になります。',
    salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
    options: [
      for (final activity in PublicDemoReturnDayActivity.values)
        PublicDemoDecisionOption(
          id: '$_activityPrefix${activity.name}',
          label: activity.label,
          cost: activity == PublicDemoReturnDayActivity.party
              ? '今月${publicDemoManYen(PublicDemoReturnDayActivity.partyCostPerAttendee * aggregate.returnDayPreview().where((p) => p.attends).length)}'
              : 'なし',
          outcome: activityLine(aggregate, activity),
          ifDeclined: '',
          disabledReason: aggregate.returnDayActivityBlockReason(activity),
        ),
      const PublicDemoDecisionOption(
        id: '${_activityPrefix}none',
        label: 'とくにやらない',
        cost: 'なし',
        outcome: '集まるだけ（退職する人がいると、挨拶なしで去る）',
        ifDeclined: '',
        pass: true,
      ),
    ],
  );

  /// 選択肢の1行（満足度・客先担当者との関係・来やすさ）.
  static String effectLine(
    PublicDemoAggregate aggregate,
    PublicDemoReturnDayPolicy policy,
  ) {
    final preview = aggregate.returnDayPreview(policy);
    final down = preview.where((p) => p.satisfactionDelta < 0).length;
    final up = preview.where((p) => p.satisfactionDelta > 0).length;
    final came = preview.where((p) => p.attends).length;
    final total = preview.length;
    return switch (policy) {
      PublicDemoReturnDayPolicy.forced =>
        '満足度：$down人が下がる（リモートの人ほど）／関係：来た現場の担当者との関係が上がる／来やすさ：全員が来る',
      PublicDemoReturnDayPolicy.voluntary =>
        '満足度：来た$up人が少し上がる／関係：来た現場の担当者との関係が上がる／来やすさ：$came/$total人が来る（リモートは来にくい）',
      PublicDemoReturnDayPolicy.onlineHybrid =>
        '満足度：下がり方は強制の半分／関係：つないだ現場の担当者との関係が上がる／来やすさ：全員がつなげる',
      PublicDemoReturnDayPolicy.abolished => '満足度：待機中の人が下がる／関係：動かない／来やすさ：誰も来ない',
    };
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    if (decision.id == activityDecisionId) {
      return _activitySpec(aggregate, decision);
    }
    final previous = aggregate.returnDayPolicy;
    PublicDemoDecisionOption option(
      PublicDemoReturnDayPolicy policy, {
      required String id,
      required String label,
    }) {
      final cost = aggregate.returnDayCostOf(policy);
      return PublicDemoDecisionOption(
        id: id,
        label: label,
        cost: cost == 0 ? 'なし' : '今月${publicDemoManYen(cost)}',
        outcome: effectLine(aggregate, policy),
        ifDeclined: '',
      );
    }

    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '今月の帰社日',
      situation: previous == null
          ? '社員が会社に集まる日の決め方を選びます。月を進める前に、毎月1回決めます'
          : '前回は「${previous.label}」でした。同じでよければ、一番上を1タップ',
      hiyoriOpinion: '強制は社員のことがよく分かりますが、嫌がる人もいます。',
      salesOpinion: '顔を合わせると、客先の担当者にも報告しやすくなります。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      options: [
        if (previous != null)
          option(previous, id: sameOptionId, label: '前回と同じ（${previous.label}）'),
        for (final policy in PublicDemoReturnDayPolicy.values)
          if (policy != previous)
            option(
              policy,
              id: '$_samePrefix${policy.name}',
              label: policy.label,
            ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    if (optionId.startsWith(_activityPrefix)) {
      final name = optionId.substring(_activityPrefix.length);
      final activity = PublicDemoReturnDayActivity.fromName(name);
      final next = aggregate.chooseReturnDayActivity(activity);
      if (identical(next, aggregate)) {
        return PublicDemoDecisionResult(aggregate);
      }
      return PublicDemoDecisionResult(
        next,
        PublicDemoDecisionFollowUp.none,
        PublicDemoDecisionOutcome(
          success: true,
          title: activity == null ? '帰社日はとくに何もしない' : '帰社日は「${activity.label}」',
          line: activity == null ? '集まるだけにした' : activityLine(next, activity),
        ),
      );
    }
    if (!optionId.startsWith(_samePrefix)) {
      return PublicDemoDecisionResult(aggregate);
    }
    final name = optionId.substring(_samePrefix.length);
    final policy = name == 'same'
        ? aggregate.returnDayPolicy
        : PublicDemoReturnDayPolicy.fromName(name);
    if (policy == null) return PublicDemoDecisionResult(aggregate);
    // 同じ方針でも、今月決めた印を残す（決めるまで月を進められない）.
    final next = _recordChoice(aggregate, policy);
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: '帰社日を「${policy.label}」にした',
        line: effectLine(next, policy),
      ),
    );
  }

  static PublicDemoAggregate _recordChoice(
    PublicDemoAggregate aggregate,
    PublicDemoReturnDayPolicy policy,
  ) => aggregate.chooseReturnDay(policy, markChosen: true);
}
