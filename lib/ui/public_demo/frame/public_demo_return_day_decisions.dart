import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 帰社日の毎月の判断（Owner決定 2026-12-20）: 強制イベント.
///
/// 帰社日がある月は、決め方（強制／任意／オンライン併用／廃止）を最初の
/// 1回だけ判断として出し、選ぶまで月を進められない。決めたあとは前回の設定
/// （決め方・やること）が自動で続き、判断は出ない（Owner決定 2026-12-21・
/// 2026-12-22 やることも同じ）。変えたい時だけ、ホームの帰社日の札から帰社日
/// シートを開く。新入社員・退職者のいる月だけ、やることを変えられる任意の
/// 判断（見送り可）が出る。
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
  /// 決め方を選んだあと（廃止以外）は、やることは前回のものが自動で続く
  /// （新入社員・退職者のいる月だけ、変えたい時に選べる任意の判断が出る）.
  static PublicDemoPendingDecision? pending(PublicDemoAggregate aggregate) {
    if (!aggregate.returnDayActive) return null;
    if (aggregate.returnDayBlockReason != null) return null;
    final previous = aggregate.returnDayPolicy;
    // 2026-12-21: 前回の方針があれば自動で続け、判断は出さない（変えたい時
    // だけ、ホームの「帰社日」の札から帰社日シートを開く）.
    if (previous != null ||
        aggregate.management.returnDayChosenIn(aggregate.state.month)) {
      return _activityPending(aggregate);
    }
    return PublicDemoPendingDecision(
      id: decisionId,
      kind: PublicDemoDecisionKind.returnDay,
      title: '今月の帰社日を決める',
      detail: '強制・任意・オンライン併用・廃止から選ぶ（決めたあとは毎月自動で続く。変えたい時だけ帰社日の札から）',
      costLabel: '行動なし',
      importance: importance,
      buttonLabel: '帰社日を決める',
    );
  }

  /// 帰社日シートを開いたときに出す、やることの選び直し（前回のやることが
  /// 続いているときも選べる。廃止の月は出ない）.
  static PublicDemoPendingDecision? activityChangeDecision(
    PublicDemoAggregate aggregate,
  ) {
    final policy = aggregate.returnDayPolicy;
    if (aggregate.returnDayBlockReason != null ||
        policy == null ||
        policy == PublicDemoReturnDayPolicy.abolished) {
      return null;
    }
    return PublicDemoPendingDecision(
      id: activityDecisionId,
      kind: PublicDemoDecisionKind.returnDayActivity,
      title: '帰社日にやることを決める',
      detail: '前回のやることが続く。変えたい時だけ選ぶ',
      costLabel: '行動なし',
      importance: importance + 1,
      buttonLabel: '帰社日を決める',
    );
  }

  /// 前回のやること（なければ「とくにやらない」）が自動で続く。新入社員・
  /// 退職者のいる月だけ、変えたい時に選べる任意の判断（見送り可）を出す。
  /// 必須ではなく、見送れば前回のやることのまま（2026-12-22）.
  static PublicDemoPendingDecision? _activityPending(
    PublicDemoAggregate aggregate,
  ) {
    final policy = aggregate.returnDayPolicy;
    if (policy == null || policy == PublicDemoReturnDayPolicy.abolished) {
      return null;
    }
    if (!aggregate.returnDayActivityNeedsReview) return null;
    if (aggregate.management.returnDayActivityChosenIn(
      aggregate.state.month,
    )) {
      return null;
    }
    final newcomers = aggregate.returnDayNewcomers.isNotEmpty;
    final leavers = aggregate.returnDayLeavers.isNotEmpty;
    return PublicDemoPendingDecision(
      id: activityDecisionId,
      kind: PublicDemoDecisionKind.returnDayActivity,
      title: '帰社日のやることを変える？',
      detail:
          '前回のやることが続く。${newcomers ? '新入社員がいるので紹介' : ''}${newcomers && leavers ? '・' : ''}${leavers ? '退職者がいるので挨拶' : ''}に変えたい時だけ',
      costLabel: '行動なし',
      importance: importance + 40,
      buttonLabel: '変える',
    );
  }

  /// やることの1行（効果と費用）.
  static String activityLine(
    PublicDemoAggregate aggregate,
    PublicDemoReturnDayActivity activity,
  ) {
    // 費用は選択肢の札（cost）に出るので、1行には効果だけを短く書く
    // （7択が 360×800 でスクロールなしに収まるように）.
    return switch (activity) {
      PublicDemoReturnDayActivity.introduction =>
        '新人の満足度+${PublicDemoReturnDayActivity.introductionDelta}（定着する）',
      PublicDemoReturnDayActivity.fieldShare =>
        '客先担当者との関係+${PublicDemoReturnDayActivity.fieldShareRelationGain}・分野を学ぶ',
      PublicDemoReturnDayActivity.meeting =>
        '不満をためた人の満足度+${PublicDemoReturnDayActivity.meetingDelta}',
      PublicDemoReturnDayActivity.presentation => '発表者の能力が1つ分かり、分野の経験がつく',
      PublicDemoReturnDayActivity.party =>
        '来た人の満足度+${PublicDemoReturnDayActivity.partyDelta}',
      PublicDemoReturnDayActivity.farewell =>
        '残る人の満足度+${PublicDemoReturnDayActivity.farewellDelta}・退職理由が分かる',
    };
  }

  static PublicDemoDecisionSpec _activitySpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => PublicDemoDecisionSpec(
    id: decision.id,
    title: '帰社日にやること',
    situation: '決め方は「${aggregate.returnDayPolicy?.label}」。前回のやることが続くので、変えたい時だけ選ぶ',
    hiyoriOpinion: '新人・退職者の月は、その人のために。',
    salesOpinion: '',
    options: [
      for (final activity in PublicDemoReturnDayActivity.values)
        PublicDemoDecisionOption(
          id: '$_activityPrefix${activity.name}',
          label: activity.label,
          cost: activity == PublicDemoReturnDayActivity.party
              ? '今月${publicDemoManYen(PublicDemoReturnDayActivity.partyCostPerAttendee * aggregate.returnDayPreview().where((p) => p.attends).length)}'
              : 'なし',
          payment: activity == PublicDemoReturnDayActivity.party
              ? PublicDemoPaymentTiming.monthEnd
              : null,
          outcome: activityLine(aggregate, activity),
          ifDeclined: '',
          disabledReason: aggregate.returnDayActivityBlockReason(activity),
        ),
      const PublicDemoDecisionOption(
        id: '${_activityPrefix}none',
        label: 'とくにやらない',
        cost: 'なし',
        outcome: '集まるだけ（退職者は挨拶なし）',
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
        payment: cost == 0 ? null : PublicDemoPaymentTiming.monthEnd,
        outcome: effectLine(aggregate, policy),
        ifDeclined: '',
        // 廃止は取り返しにくい（来やすさ・関係が戻りにくい）ので、赤い別ボタンで
        // 出して確認を1回挟む（2026-12-21 誤って廃止にした事故への対応）.
        destructive: policy == PublicDemoReturnDayPolicy.abolished,
      );
    }

    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '今月の帰社日',
      situation: previous == null
          ? '社員が会社に集まる日の決め方を選びます。一度決めれば毎月自動で続き、変えたい時だけ帰社日の札から開き直せます'
          : '前回は「${previous.label}」でした。同じでよければ「前回と同じ」を1タップ',
      hiyoriOpinion: '強制は社員のことがよく分かりますが、嫌がる人もいます。',
      salesOpinion: '顔を合わせると、客先の担当者にも報告しやすくなります。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      // 並びはいつも 強制・任意・オンライン併用・廃止（前回の選択で並びが入れ替わると、
      // 同じ位置のボタンの意味が月ごとに変わり、廃止を誤って押す）. 前回と同じ
      // 方針は、その位置のまま「（前回と同じ）」と付ける.
      options: [
        for (final policy in PublicDemoReturnDayPolicy.values)
          option(
            policy,
            id: policy == previous
                ? sameOptionId
                : '$_samePrefix${policy.name}',
            label: policy == previous ? '${policy.label}（前回と同じ）' : policy.label,
          ),
      ],
    );
  }

  /// 廃止の確認（取り返しにくいので、選んだあとに1回挟む. 2026-12-21）.
  static const String abolishOptionId = 'return:abolished';

  /// 「廃止」を選んだあとの確認シート. 「廃止する」を選ぶと [abolishOptionId]
  /// （そのまま廃止）、「やめる」なら null 相当（決め直す）.
  static PublicDemoDecisionSpec abolishConfirmSpec(
    PublicDemoAggregate aggregate,
  ) => PublicDemoDecisionSpec(
    id: 'return-day-abolish-confirm',
    title: '帰社日を廃止しますか？',
    situation: '今月から集まらなくなり、待機中の人の満足度が下がります。戻すには、来月以降に決め直します',
    hiyoriOpinion: '廃止は、顔を合わせる機会がなくなります。よく考えて決めましょう。',
    salesOpinion: '客先の担当者への報告も減ります。',
    salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
    options: const [
      PublicDemoDecisionOption(
        id: abolishOptionId,
        label: '廃止する',
        destructive: true,
        cost: 'なし',
        ifDeclined: '',
      ),
      PublicDemoDecisionOption(
        id: 'cancel',
        label: 'やめる（決め直す）',
        cost: 'なし',
        outcome: '決め方の選択に戻る',
        ifDeclined: '',
        pass: true,
      ),
    ],
  );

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
