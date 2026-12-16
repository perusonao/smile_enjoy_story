import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_random_event.dart';
import '../../../game/public_demo/public_demo_reputation.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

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

  static String _client(PublicDemoAggregate aggregate, String? id) =>
      PublicDemoRandomEvent.clientNameOf(aggregate.workflow, id);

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

  /// 大きく出す1つの数字（悪い出来事は放っておいたときの痛手、良い出来事は
  /// 取れたときの得）.
  static String headlineOf(PublicDemoRandomEventInstance event) =>
      switch (event.kind) {
        PublicDemoRandomEventKind.poachRumor => '満足度−10',
        PublicDemoRandomEventKind.referral => '候補者+1人',
        PublicDemoRandomEventKind.illness => '満足度−12',
        PublicDemoRandomEventKind.certification => '評判+3',
        PublicDemoRandomEventKind.budgetCut => '単価−3万円',
        PublicDemoRandomEventKind.staffRequest => '稼働+1人',
        PublicDemoRandomEventKind.fireSupport => '+20万円',
        PublicDemoRandomEventKind.earlyEnd => '契約終了',
        PublicDemoRandomEventKind.taxAdvice => '+30万円',
        PublicDemoRandomEventKind.extraLoan => '+200万円',
      };

  /// 状況の1行.
  static String situationOf(
    PublicDemoAggregate aggregate,
    PublicDemoRandomEventInstance event,
  ) {
    final name = _name(aggregate, event.targetId);
    final client = _client(aggregate, event.clientEngineerId);
    final sat = aggregate.satisfactionByEngineerId[event.targetId] ?? 50;
    return switch (event.kind) {
      PublicDemoRandomEventKind.poachRumor => '$nameに他社から声がかかっているらしい。満足度$sat',
      PublicDemoRandomEventKind.referral => '知り合いから「会ってほしい人がいる」と紹介があった',
      PublicDemoRandomEventKind.illness => '$nameが体調を崩している。満足度$sat',
      PublicDemoRandomEventKind.certification => '$nameが資格試験を受けたいと言っている',
      PublicDemoRandomEventKind.budgetCut =>
        '$clientが予算を削りたいと言ってきた。今の単価${publicDemoManYen(_rateOf(aggregate, event.clientEngineerId))}',
      PublicDemoRandomEventKind.staffRequest =>
        '$clientが「もう1人ほしい」と言っている。待機の$nameを出せる',
      PublicDemoRandomEventKind.fireSupport => '$clientの別チームが炎上し、今月だけ応援を頼まれた',
      PublicDemoRandomEventKind.earlyEnd =>
        '$clientが「来月の期限で終えたい」と言ってきた。${_name(aggregate, event.clientEngineerId)}が待機になる',
      PublicDemoRandomEventKind.taxAdvice => '税理士が決算の節税を手伝うと言ってきた',
      PublicDemoRandomEventKind.extraLoan => '銀行が200万円の追加融資を案内してきた',
    };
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
        '資格は本人のやる気につながります。応援しましょう。',
        '受かれば単価交渉の材料になります。受験費くらいは安いものです。',
      ),
      PublicDemoRandomEventKind.budgetCut => (
        '少し下げて関係を守る方が、次の更新が楽になります。',
        '一度下げると戻りません。据え置きで押し返しましょう。',
      ),
      PublicDemoRandomEventKind.staffRequest => (
        '$nameさんにはまだ早いかもしれません。断っても関係は少し下がるだけです。',
        '待機の人を出せる好機です。入門の単価でも給与分は稼げます。',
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
        '自分で調べれば顧問料が浮きます。行動1で済みます。',
      ),
      PublicDemoRandomEventKind.extraLoan => (
        '借りると返済が続きます。現金が足りているなら見送りましょう。',
        '手元の現金があれば採用を続けられます。借りておきましょう。',
      ),
    };
  }

  static PublicDemoChance _chanceOf(PublicDemoEventChance chance) =>
      switch (chance) {
        PublicDemoEventChance.high => PublicDemoChance.high,
        PublicDemoEventChance.medium => PublicDemoChance.medium,
        PublicDemoEventChance.low => PublicDemoChance.low,
      };

  static String _costLabel(PublicDemoRandomEventOption option) {
    final parts = [
      if (option.cost > 0) publicDemoManYen(option.cost),
      if (option.usesTurn) '行動1',
    ];
    return parts.isEmpty ? 'なし' : parts.join('＋');
  }

  /// 判断シート.
  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final event = aggregate.currentRandomEvent!;
    final declined = PublicDemoRandomEvent.ifDeclinedFor(event.kind);
    final noTurn = aggregate.state.salesRemaining > 0
        ? null
        : '今月の行動が残っていません';
    final (hiyori, sales) = _opinions(aggregate, event);
    final options = aggregate.randomEventOptions;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: event.kind.title,
      situation: situationOf(aggregate, event),
      hiyoriOpinion: hiyori,
      salesOpinion: sales,
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: declined == '何も起きない' ? 'この話は流れる（損はない）' : '月末に$declined',
      ifNothingBad: declined != '何も起きない',
      options: [
        for (final option in options.take(
          PublicDemoDecisionSpec.maxOptions - 1,
        ))
          PublicDemoDecisionOption(
            id: option.id,
            label: option.label,
            cost: _costLabel(option),
            outcome: option.failOutcome == null
                ? option.outcome
                : '${option.outcome}。だめなら${option.failOutcome}',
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
          label: '何もしない',
          cost: 'なし',
          outcome: event.kind.isBad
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
    final line = failed ? option.failOutcome ?? option.outcome : option.outcome;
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
    return failed ? option.failOutcome ?? option.outcome : option.outcome;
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
