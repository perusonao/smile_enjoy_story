import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_event_arc.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_random_event.dart';
import '../../../game/public_demo/public_demo_reputation.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_satisfaction_text.dart';

/// 再設計 第4段階: ランダムイベントの判断（ホームの山場カード＋判断シート）.
///
/// 7・8・9・11・12・2月に1件まで起きる出来事を、山場と同じ形で見せる。
/// 選択肢は最大3つ（出来事の選択肢＋「何もしない」）。成否のある選択肢だけに
/// 成功率 高／中／低と理由を出し、どの選択肢にも「選ばない場合」を添える.
class PublicDemoRandomEventDecisions {
  const PublicDemoRandomEventDecisions._();

  /// 山場（10）のすぐ後ろ。山場とランダムイベントは同じ月に重ならない.
  static const int importance = 12;

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _name(PublicDemoAggregate aggregate, String? id) =>
      PublicDemoRandomEvent.nameOf(aggregate.workflow, id);

  /// 客先名と、入っている実際の案件名（Owner決定 2026-12-21: 出来事の文に
  /// 案件名を入れる）. 入っている案件が分からないときは「客先」「案件」.
  static ({String client, String title}) _place(
    PublicDemoAggregate aggregate,
    String? id,
  ) => aggregate.assignmentPlaceOf(id) ?? (client: '客先', title: '案件');

  static int _rateOf(PublicDemoAggregate aggregate, String? id) =>
      aggregate.workflow.assignments
          .where((a) => a.engineerId == id)
          .firstOrNull
          ?.monthlyRate ??
      0;

  /// 今月まだ決めていないランダムイベント（なければ null）.
  static PublicDemoPendingDecision? pending(PublicDemoAggregate aggregate) {
    final event = aggregate.currentRandomEvent;
    if (event == null || !aggregate.randomEventIsOpen) return null;
    return PublicDemoPendingDecision(
      id: 'event-${event.kind.name}',
      kind: PublicDemoDecisionKind.randomEvent,
      title: event.kind.title,
      detail: situationOf(aggregate, event),
      costLabel: headlineOf(event),
      importance: importance,
      personId: event.targetId ?? event.clientEngineerId,
      engineerId: event.targetId ?? event.clientEngineerId,
      buttonLabel: '対応を決める',
    );
  }

  /// 兆候のある出来事の、今月の兆し（備えたあと・出せないときは null）.
  static PublicDemoPendingDecision? pendingSign(PublicDemoAggregate aggregate) {
    final sign = aggregate.currentEventSign;
    if (sign == null || sign.prepared) return null;
    return PublicDemoPendingDecision(
      id: 'sign-${sign.kind.name}',
      kind: PublicDemoDecisionKind.eventSign,
      title: '兆し：${sign.kind.title}',
      detail: aggregate.eventSignText(sign),
      costLabel: '備えは行動1',
      importance: importance + 1,
      personId: sign.targetId ?? sign.clientEngineerId,
      engineerId: sign.targetId ?? sign.clientEngineerId,
      buttonLabel: '備えを考える',
    );
  }

  static const String prepareId = 'prepare';

  static ({String label, String merit, String hiyori, String sales}) _prep(
    PublicDemoRandomEventKind kind,
  ) => switch (kind) {
    PublicDemoRandomEventKind.rateRevision => (
      label: '実績をまとめておく',
      merit: '交渉が通りやすくなり（+20％）、好条件も出やすくなる',
      hiyori: '噂のうちに実績をまとめておけば、慌てずに話せます。',
      sales: '行動は営業に使う手もあります。本当に来てから考えましょう。',
    ),
    PublicDemoRandomEventKind.sideJobRequest => (
      label: '先に1on1で様子を聞く',
      merit: '本人の考えが分かり、本業に活きる形になりやすい',
      hiyori: '相談される前に聞いておくと、本人も話しやすいはずです。',
      sales: '本人から言ってくるのを待ってもいいと思います。',
    ),
    PublicDemoRandomEventKind.latePayment => (
      label: '支払条件を確認しておく',
      merit: '催促が通りやすくなり（+20％）、早めの支払いも出やすくなる',
      hiyori: '請求と支払日を確認しておけば、遅れても話を進めやすいです。',
      sales: '細かい確認で客先の機嫌を損ねないか心配です。',
    ),
    _ => (
      label: '知り合いに声をかけておく',
      merit: '優秀な人の流れをつかみやすくなる',
      hiyori: '市場が動く前に声をかけておくと、いい人に先に会えます。',
      sales: '今は案件が先です。募集は動き出してからでも。',
    ),
  };

  static PublicDemoDecisionSpec signSpecFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final sign = aggregate.currentEventSign!;
    final prep = _prep(sign.kind);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '気になる兆し：${sign.kind.title}',
      situation: '${aggregate.eventSignText(sign)}。来月、本題になりそうだ',
      hiyoriOpinion: prep.hiyori,
      salesOpinion: prep.sales,
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: '備えがないまま来月を迎える（好転しにくい）',
      ifNothingBad: false,
      options: [
        PublicDemoDecisionOption(
          id: prepareId,
          label: prep.label,
          cost: '行動1',
          outcome: prep.merit,
          ifDeclined: '',
          disabledReason: aggregate.state.salesRemaining > 0
              ? null
              : '今月の行動は使い切り（来月回復）',
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '今は様子を見る',
          cost: 'なし',
          outcome: '行動を営業に回す',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  static PublicDemoDecisionResult applySign(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    final sign = aggregate.currentEventSign;
    final next = optionId == prepareId
        ? aggregate.prepareForEventSign()
        : aggregate;
    if (sign == null || identical(next, aggregate)) {
      return PublicDemoDecisionResult(aggregate);
    }
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: true,
        title: '${sign.kind.title}に備えた',
        line: _prep(sign.kind).merit,
        personId: sign.targetId ?? sign.clientEngineerId,
      ),
    );
  }

  /// 大きく出す1つの数字（悪い出来事は放っておいたときの痛手、良い出来事は
  /// 取れたときの得）.
  static String headlineOf(PublicDemoRandomEventInstance event) =>
      switch (event.kind) {
        PublicDemoRandomEventKind.poachRumor => '満足度−10',
        PublicDemoRandomEventKind.referral => '応募者+1人',
        PublicDemoRandomEventKind.illness => '満足度−12',
        PublicDemoRandomEventKind.certification => '評判+3',
        PublicDemoRandomEventKind.budgetCut => '単価−3万円/月',
        PublicDemoRandomEventKind.staffRequest => '稼働+1人',
        PublicDemoRandomEventKind.fireSupport => '+20万円',
        PublicDemoRandomEventKind.earlyEnd => '契約終了',
        PublicDemoRandomEventKind.taxAdvice => '+30万円',
        PublicDemoRandomEventKind.extraLoan => '+200万円',
        PublicDemoRandomEventKind.summerHeat => '満足度−6',
        PublicDemoRandomEventKind.yearEndParty => '全員の満足度+5',
        PublicDemoRandomEventKind.fiscalRush => '+30万円',
        PublicDemoRandomEventKind.clientReorg => '客先との関係−8',
        PublicDemoRandomEventKind.lifeEvent => '満足度+8',
        PublicDemoRandomEventKind.certPassed => '単価+2万円/月',
        PublicDemoRandomEventKind.clientBankruptcy => '−30万円',
        PublicDemoRandomEventKind.poachDrive => '満足度−6',
        PublicDemoRandomEventKind.companyTrip => '年1回の社員旅行',
        PublicDemoRandomEventKind.rateRevision =>
          event.good ? '単価+2万円/月' : '単価−1万円/月',
        PublicDemoRandomEventKind.sideJobRequest =>
          event.good ? '経験が本業に' : '満足度−4',
        PublicDemoRandomEventKind.latePayment =>
          event.good ? '30万円が前倒し' : '30万円が来月に',
        PublicDemoRandomEventKind.hiringMarket =>
          event.good ? '有望な人が流入' : '応募増・年収上昇',
      };

  /// 状況の1行.
  static String situationOf(
    PublicDemoAggregate aggregate,
    PublicDemoRandomEventInstance event,
  ) {
    final name = _name(aggregate, event.targetId);
    final place = _place(aggregate, event.clientEngineerId);
    final client = place.client;
    final title = place.title;
    final sat = aggregate.satisfactionByEngineerId[event.targetId] ?? 50;
    return switch (event.kind) {
      PublicDemoRandomEventKind.poachRumor =>
        '$nameに他社から声がかかっているらしい。満足度$sat/100',
      PublicDemoRandomEventKind.referral => '知り合いから「会ってほしい人がいる」と紹介があった',
      PublicDemoRandomEventKind.illness => '$nameが体調を崩している。満足度$sat/100',
      PublicDemoRandomEventKind.certification => '$nameが資格試験を受けたいと言っている',
      PublicDemoRandomEventKind.budgetCut =>
        '$clientが「$title」の予算を削りたいと言ってきた。今の単価${publicDemoManYen(_rateOf(aggregate, event.clientEngineerId))}',
      PublicDemoRandomEventKind.staffRequest => _staffRequestSituation(
        aggregate,
        event,
        '$clientの「$title」',
      ),
      PublicDemoRandomEventKind.fireSupport =>
        '$clientの「$title」の別チームが炎上し、今月だけ応援を頼まれた',
      PublicDemoRandomEventKind.earlyEnd =>
        '$clientが「$title」を「今月末で終えたい（もとの期限は来月末）」と言ってきた。${_name(aggregate, event.clientEngineerId)}は来月から待機になる',
      PublicDemoRandomEventKind.taxAdvice => '税理士が決算の節税を手伝うと言ってきた',
      PublicDemoRandomEventKind.extraLoan => '銀行が200万円の追加融資を案内してきた',
      PublicDemoRandomEventKind.summerHeat =>
        '猛暑が続き、出社の案件に通う${_people(aggregate, event)}がばてている',
      PublicDemoRandomEventKind.companyTrip =>
        '紅葉の季節。${event.memberIds.length}人で社員旅行（年1回）に行こうという声が出ている',
      PublicDemoRandomEventKind.yearEndParty =>
        '年の瀬。${event.memberIds.length}人で忘年会を開こうという声が出ている',
      PublicDemoRandomEventKind.fiscalRush =>
        event.targetId == null
            ? '年度末で、取引先が「今月中に片付けたい仕事がある」と言ってきた'
            : '年度末で、取引先が「今月中に片付けたい仕事がある」と言ってきた。待機の$nameを出せる',
      PublicDemoRandomEventKind.clientReorg =>
        '$clientで組織変更があり、「$title」の担当者が替わった。${_name(aggregate, event.clientEngineerId)}の評価を知らない人だ',
      PublicDemoRandomEventKind.lifeEvent =>
        '$nameから「${event.month.isEven ? '結婚します' : '子どもが生まれます'}」と報告があった',
      PublicDemoRandomEventKind.certPassed => '$nameが自分で勉強した資格試験に合格した',
      PublicDemoRandomEventKind.clientBankruptcy =>
        '$clientの資金繰りが危ないという噂。「$title」に${_name(aggregate, event.clientEngineerId)}が入っている',
      PublicDemoRandomEventKind.poachDrive =>
        '競合が人集めを強めている。${_people(aggregate, event)}に声がかかっている',
      PublicDemoRandomEventKind.rateRevision =>
        event.good
            ? '噂の予算見直しは増額だった。$clientが「$title」の単価を上げて更新したいと提示してきた（今${publicDemoManYen(_rateOf(aggregate, event.clientEngineerId))}）'
            : '噂の予算見直しで、$clientが「$title」の単価を1万円下げて更新したいと言ってきた（今${publicDemoManYen(_rateOf(aggregate, event.clientEngineerId))}）',
      PublicDemoRandomEventKind.sideJobRequest =>
        event.good
            ? '勉強会の話だった。$nameから「本業にも役立つ開発の副業をしたい」と相談があった'
            : '様子が変わっていた$nameから「副業を始めてもいいですか」と相談があった',
      PublicDemoRandomEventKind.latePayment =>
        event.good
            ? '心配していた$clientは資金の手当てがつき、「$title」の来月分30万円を今月まとめて払うと言ってきた'
            : '心配していたとおり、$clientから30万円の支払いが来月になると連絡があった',
      PublicDemoRandomEventKind.hiringMarket =>
        event.good
            ? '予告どおり市場が動き出した。力のある人も出てきている。来月から3か月は応募が増え、希望年収は月+2万円'
            : '予告どおり市場が動き出した。来月から3か月は応募が増え、希望年収は月+2万円になる',
    };
  }

  /// 増員の要請の1行. 決めたあとや、相手の状況が変わったあとに「待機の○○を
  /// 出せる」が残らないようにする.
  static String _staffRequestSituation(
    PublicDemoAggregate aggregate,
    PublicDemoRandomEventInstance event,
    String site,
  ) {
    final id = event.targetId!;
    final name = _name(aggregate, id);
    switch (aggregate.management.randomEventChoiceFor(event.month)) {
      case 'send':
        return '$siteの増員に$nameが出る。来月から参画';
      case 'send:fail':
        return '$siteに$nameを提案したが、見送られた';
      case 'decline':
        return '$siteの増員の要請は断った';
    }
    final reason = aggregate.staffRequestUnavailableReason(id);
    return '$siteで「もう1人ほしい」と言っている。'
        '${reason == null ? '待機の$nameを出せる' : '$nameは$reason'}';
  }

  /// 「佐藤さんたち3人」のように、出来事に関わる人を短く.
  static String _people(
    PublicDemoAggregate aggregate,
    PublicDemoRandomEventInstance event,
  ) {
    final ids = event.memberIds;
    if (ids.isEmpty) return '人';
    final first = _name(aggregate, ids.first);
    return ids.length == 1 ? first : '$firstたち${ids.length}人';
  }

  static (String hiyori, String sales) _opinions(
    PublicDemoAggregate aggregate,
    PublicDemoRandomEventInstance event,
  ) {
    final name = _name(aggregate, event.targetId);
    return switch (event.kind) {
      PublicDemoRandomEventKind.poachRumor => (
        '$nameさん、迷っているようです。今のうちに話を聞きましょう。',
        '行動は営業に使いたいです。手当で済ませて、案件を取りに行きましょう。',
      ),
      PublicDemoRandomEventKind.referral => (
        '紹介料はかかりますが、知り合いの紹介なら外れが少ないです。',
        '会うだけならすぐです。良ければ採用の候補が1人増えます。',
      ),
      PublicDemoRandomEventKind.illness => (
        '無理をさせると辞めてしまいます。休ませてあげてください。',
        '休ませると客先が困ります。業務量の相談で乗り切りましょう。',
      ),
      PublicDemoRandomEventKind.certification => (
        '資格は本人の満足度につながります。応援しましょう。',
        '受かれば単価交渉の材料になります。受験費くらいは安いものです。',
      ),
      PublicDemoRandomEventKind.budgetCut => (
        '少し下げて関係を守る方が、次の更新が楽になります。',
        '一度下げると戻りません。据え置きで押し返しましょう。',
      ),
      PublicDemoRandomEventKind.staffRequest => (
        '$nameさんにはまだ早いかもしれません。断っても関係は少し下がるだけです。',
        '待機の人を出せる好機です。'
            '単価${publicDemoManYen(PublicDemoRandomEvent.staffRequestRate(runSeed: aggregate.state.runSeed, startMonth: event.month + 1, engineerId: event.targetId!))}/月でも給与分は稼げます。',
      ),
      PublicDemoRandomEventKind.fireSupport => (
        '残業させると満足度が下がります。待機の人がいるならそちらを。',
        '応援代が入り、客先にも恩を売れます。受けましょう。',
      ),
      PublicDemoRandomEventKind.earlyEnd => (
        '少し下げてでも続けてもらえば、待機を出さずに済みます。',
        '足を運べば単価を下げずに続けてもらえるはずです。',
      ),
      PublicDemoRandomEventKind.taxAdvice => (
        '顧問料はかかりますが、確実に戻ってくる方が安心です。',
        '自分で調べれば顧問料が浮きます。行動1回で済みます。',
      ),
      PublicDemoRandomEventKind.extraLoan => (
        '借りると返済が続きます。現金が足りているなら見送りましょう。',
        '手元の現金があれば採用を続けられます。借りておきましょう。',
      ),
      PublicDemoRandomEventKind.summerHeat => (
        '夏バテは放っておくと満足度に響きます。手当で守りましょう。',
        '客先に相談すれば、お金をかけずに済みます。',
      ),
      PublicDemoRandomEventKind.yearEndParty => (
        'みんなをねぎらう良い機会です。社員だけで楽しみましょう。',
        '客先も呼べば来年の更新に効きます。行動1回の価値はあります。',
      ),
      PublicDemoRandomEventKind.fiscalRush => (
        '待機の人がいるなら、残業より待機の人に頼みましょう。',
        '年度末の作業代は確実に入ります。受けない手はありません。',
      ),
      PublicDemoRandomEventKind.clientReorg => (
        '何もしないと、次の更新で苦労します。早めに手を打ちましょう。',
        '顔を出せば、前よりいい関係になれるかもしれません。',
      ),
      PublicDemoRandomEventKind.lifeEvent => (
        '$nameさん、おめでとうございます！休みの相談に乗ってあげたいです。',
        'お祝い金なら行動を使いません。営業は続けられます。',
      ),
      PublicDemoRandomEventKind.certPassed => (
        'まずはお祝いしましょう。本人の満足度が上がります。',
        '資格は単価交渉の材料です。今のうちに客先に伝えましょう。',
      ),
      PublicDemoRandomEventKind.clientBankruptcy => (
        '倒れる見込みは4割です。保険に入っておけばお金は守れます。',
        '前倒しを頼めば、倒れても契約を引き継いでもらえます。頼んでみましょう。',
      ),
      PublicDemoRandomEventKind.poachDrive => (
        'みんなの話を聞きましょう。声をかけるだけで違います。',
        '行動は営業に使いたいです。寸志で済ませましょう。',
      ),
      PublicDemoRandomEventKind.companyTrip => (
        '行った人は辞めにくくなります。やらないと期待していた人ががっかりします。',
        '現場の人は客先との調整が要ります。費用は行った人数ぶんです。',
      ),
      PublicDemoRandomEventKind.rateRevision => (
        event.good
            ? '好条件のうちに受けて、関係を固めましょう。'
            : '関係がよくないなら、受けて契約を固めるのが安全です。',
        '条件を出せば上振れできます。合わない客先なら撤退も手です。',
      ),
      PublicDemoRandomEventKind.sideJobRequest => (
        '$nameさんは正直に相談してくれました。上限を決めて応えたいです。',
        '本業に響くと困ります。手当か、認めないかで済ませましょう。',
      ),
      PublicDemoRandomEventKind.latePayment => (
        event.good
            ? 'せっかくなので、お礼を伝えて関係を深めましょう。'
            : '現金が足りないなら、分割か融資で確実にしのぎましょう。',
        event.good
            ? '払いがいいうちに、単価の相談をしてみませんか。'
            : '催促すれば今月入るかもしれません。続くようなら取引停止も。',
      ),
      PublicDemoRandomEventKind.hiringMarket => (
        '待てば選べますが、希望年収は上がります。今の社員の不安も心配です。',
        '値上がり前の今が好機です。席があるなら採りに行きましょう。',
      ),
    };
  }

  static PublicDemoChance _chanceOf(PublicDemoEventChance chance) =>
      switch (chance) {
        PublicDemoEventChance.high => PublicDemoChance.high,
        PublicDemoEventChance.medium => PublicDemoChance.medium,
        PublicDemoEventChance.low => PublicDemoChance.low,
      };

  /// 選択肢の文の満足度を、実際に動く値にする（予告・結果で同じ計算）.
  static String? _actual(
    PublicDemoAggregate aggregate,
    String optionId,
    String? text, {
    bool success = true,
    bool alreadyApplied = false,
  }) {
    if (text == null) return null;
    // 社員旅行は行った人ごとに変わるので、文はそのまま.
    if (aggregate.currentRandomEvent?.kind ==
        PublicDemoRandomEventKind.companyTrip) {
      return text;
    }
    final effect = aggregate.randomEventEffectOf(optionId, success: success);
    if (effect == null) return text;
    return publicDemoActualSatisfactionText(
      aggregate,
      text,
      effect.satisfaction,
      alreadyApplied: alreadyApplied,
    );
  }

  static String _costLabel(PublicDemoRandomEventOption option) {
    final parts = [
      if (option.cost > 0) publicDemoManYen(option.cost),
      if (option.usesTurn) '行動1',
    ];
    return parts.isEmpty ? 'なし' : parts.join('+');
  }

  /// 判断シート.
  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final event = aggregate.currentRandomEvent!;
    final declined = PublicDemoRandomEvent.ifDeclinedFor(
      event.kind,
      good: event.good,
    );
    // 兆候のある4件は選択肢が最大4つ＋「何もしない」（高さを広げる）.
    final arc = PublicDemoEventArc.kinds.contains(event.kind);
    final noTurn = aggregate.state.salesRemaining > 0
        ? null
        : '今月の行動は使い切り（来月回復）';
    final (hiyori, sales) = _opinions(aggregate, event);
    final options = aggregate.randomEventOptions;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: event.kind.title,
      situation: situationOf(aggregate, event),
      hiyoriOpinion: hiyori,
      salesOpinion: sales,
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: event.kind == PublicDemoRandomEventKind.clientBankruptcy
          ? _bankruptcyIfNothing(aggregate, event)
          : switch (PublicDemoRandomEvent.ifDeclinedMeaningFor(event.kind)) {
              final meaning? when declined == '何も起きない' => meaning,
              final meaning? => '月末に$meaning（$declined）',
              null when declined == '何も起きない' => 'この話は流れる（損はない）',
              null => '月末に$declined',
            },
      ifNothingBad: declined != '何も起きない' && !event.good,
      tall: arc,
      options: [
        // 社員旅行（2026-12-20）だけは、行き先3つ＋「今年はやらない」の4つ.
        for (final option in options.take(
          arc
              ? PublicDemoDecisionSpec.absoluteMaxOptions - 1
              : event.kind == PublicDemoRandomEventKind.companyTrip
              ? PublicDemoDecisionSpec.maxOptions
              : PublicDemoDecisionSpec.maxOptions - 1,
        ))
          PublicDemoDecisionOption(
            id: option.id,
            label: option.label,
            cost: _costLabel(option),
            payment: option.cost <= 0
                ? null
                // 短期融資の利息は、返すとき（来月）に払う.
                : option.id == 'loan'
                ? PublicDemoPaymentTiming.nextMonth
                : PublicDemoPaymentTiming.monthEnd,
            // 兆候のある4件は選択肢が多いので、起きることを＋の行に出して
            // 1行減らす（360×800 で収める）.
            outcome: arc
                ? null
                : option.failOutcome == null || option.demerit != null
                ? _actual(aggregate, option.id, option.outcome)
                : '${_actual(aggregate, option.id, option.outcome)}。だめなら'
                      '${_actual(aggregate, option.id, option.failOutcome, success: false)}',
            merit: _actual(
              aggregate,
              option.id,
              arc ? option.outcome : option.merit,
            ),
            // 成否のある選択肢の損は、だめだったときの値.
            demerit: _named(
              aggregate,
              event,
              _actual(
                aggregate,
                option.id,
                option.demerit,
                success: option.chancePercent == null,
              ),
            ),
            chance: option.chance == null ? null : _chanceOf(option.chance!),
            chanceNote: option.chancePercent == null
                ? null
                : '${option.chancePercent}%',
            chanceReason: option.chanceReason,
            // 選ばない場合はシートの上に1行でまとめて出す.
            ifDeclined: '',
            disabledReason:
                option.disabledReason ?? (option.usesTurn ? noTurn : null),
          ),
        PublicDemoDecisionOption(
          id: _skip,
          label: event.kind == PublicDemoRandomEventKind.companyTrip
              ? '今年はやらない'
              : '何もしない',
          cost: 'なし',
          outcome: event.isBad
              ? '月末に$declined'
              : declined == '何も起きない'
              ? 'この話は見送る'
              : '月末に$declined',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  /// 倒産リスクを放っておいた場合を、同じ会社の全員分で1か所に出す（契約が
  /// 終わりうるのは対象の1人だけ）.
  static String _bankruptcyIfNothing(
    PublicDemoAggregate aggregate,
    PublicDemoRandomEventInstance event,
  ) {
    final people = aggregate.clientBankruptcyPeople(event);
    final others = people.others.join('・');
    return '月末に4割で倒産：30万円が入らず${people.target}は待機に'
        '${others.isEmpty ? '' : '。$othersの契約は続く'}';
  }

  /// 倒産リスクの「担当の人」を、実際の名前にする.
  static String? _named(
    PublicDemoAggregate aggregate,
    PublicDemoRandomEventInstance event,
    String? text,
  ) => event.kind == PublicDemoRandomEventKind.clientBankruptcy
      ? text?.replaceAll('担当の人', aggregate.clientBankruptcyPeople(event).target)
      : text;

  /// 選んだ選択肢を当てる.
  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    final event = aggregate.currentRandomEvent;
    if (event == null || optionId == _skip) {
      return PublicDemoDecisionResult(aggregate);
    }
    final option = aggregate.randomEventOptions
        .where((o) => o.id == optionId)
        .firstOrNull;
    final next = aggregate.chooseRandomEventOption(optionId);
    if (option == null || identical(next, aggregate)) {
      return PublicDemoDecisionResult(aggregate);
    }
    final choice =
        next.management.randomEventChoiceFor(aggregate.state.month) ?? '';
    final failed = choice.endsWith(PublicDemoRandomEvent.failSuffix);
    // 決める前の盤面から計算する（判断シートの予告と同じ値）.
    final line = _actual(
      aggregate,
      optionId,
      failed ? option.failOutcome ?? option.outcome : option.outcome,
      success: !failed,
    )!;
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      PublicDemoDecisionOutcome(
        success: !failed,
        title: failed
            ? '${event.kind.title}：うまくいかなかった'
            : option.chancePercent == null
            ? '${event.kind.title}：${option.label}'
            : '${event.kind.title}：うまくいった',
        line: line,
        personId: event.targetId,
        detail: failed ? option.failDetail : option.resultDetail,
      ),
    );
  }

  /// ホームの山場カードの1行（決めたあと）.
  static String? resolvedLineOf(PublicDemoAggregate aggregate) {
    final event = aggregate.currentRandomEvent;
    if (event == null) return null;
    final choice = aggregate.management.randomEventChoiceFor(
      aggregate.state.month,
    );
    if (choice == null) return null;
    final failed = choice.endsWith(PublicDemoRandomEvent.failSuffix);
    final id = failed
        ? choice.substring(
            0,
            choice.length - PublicDemoRandomEvent.failSuffix.length,
          )
        : choice;
    final option = aggregate.randomEventOptions
        .where((o) => o.id == id)
        .firstOrNull;
    if (option == null) return '決めました';
    return _actual(
      aggregate,
      id,
      failed ? option.failOutcome ?? option.outcome : option.outcome,
      success: !failed,
      alreadyApplied: true,
    );
  }

  /// 次のランダムイベントが起きうる月（予告に使う）.
  static int? nextEventMonth(PublicDemoAggregate aggregate) {
    if (!PublicDemoRandomEvent.enabled) return null;
    final month = aggregate.state.month;
    final months = PublicDemoRandomEvent.eventMonths.toList()..sort();
    return months.where((m) => m > month).firstOrNull;
  }

  /// 評判の短い表示（「評判 ふつう 50」）. 無効なときは null.
  static String? reputationLabel(PublicDemoAggregate aggregate) {
    if (!PublicDemoReputation.enabled) return null;
    final value = aggregate.management.reputation;
    return '評判 ${PublicDemoReputation.labelFor(value)} $value';
  }

  /// 「○月の出来事」.
  static String eyebrowOf(PublicDemoAggregate aggregate) =>
      '${publicDemoMonthLabel(aggregate.state.month)}の出来事';
}
