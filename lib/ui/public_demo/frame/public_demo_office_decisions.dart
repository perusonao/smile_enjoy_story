import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_office.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// オフィス4段階（Owner決定 2026-12-16）: 移転の判断（判断待ち＋判断シート）.
///
/// オフィスがいっぱいになると「判断待ち」に並ぶ。ホームのオフィスの絵の
/// 段階の札からは、いつでも同じシートを開ける。移転した月は行動を1回使う.
class PublicDemoOfficeDecisions {
  const PublicDemoOfficeDecisions._();

  /// 契約更新（30）の後、チーム案件（40）の前.
  static const int importance = 35;

  static const String decisionId = 'office-move';

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _man(int yen) => publicDemoManYen(yen);

  /// 「ワンルーム 4/5人」.
  static String capacityLabel(PublicDemoAggregate aggregate) =>
      '${aggregate.officeStage.label} ${aggregate.officeHeadcount}/${aggregate.officeStage.capacity}人';

  /// 「社員2・ひより1・入社予定1・営業1」のような共通の内訳表記.
  static String breakdownLabel(PublicDemoAggregate aggregate) =>
      aggregate.officeBreakdown.summary;

  /// 採用前・採用提示画面で共通に使うオフィス満員の警告文.
  static String fullWarning(PublicDemoAggregate aggregate) {
    final nextNote = aggregate.officeStage.next != null
        ? '先に移転が必要'
        : 'これ以上は採用できない';
    return 'オフィスが満員（${aggregate.officeHeadcount}/${aggregate.officeStage.capacity}人：'
        '${breakdownLabel(aggregate)}）。$nextNote';
  }

  /// 移転先の候補（今より広い段階のうち、近い2つまで）.
  static List<PublicDemoOfficeStage> destinations(
    PublicDemoAggregate aggregate,
  ) => aggregate.officeStage.higher
      .take(PublicDemoDecisionSpec.maxOptions - 1)
      .toList();

  /// オフィスがいっぱいで、まだ移転できる段階があるとき、判断待ちに並べる.
  static PublicDemoPendingDecision? pending(PublicDemoAggregate aggregate) {
    if (!aggregate.officeIsFull) return null;
    if (PublicDemoOffice.movedIn(aggregate.management, aggregate.state.month)) {
      return null;
    }
    return decisionFor(aggregate);
  }

  /// 段階の札から開く判断（もう一番広いオフィスなら null）.
  static PublicDemoPendingDecision? decisionFor(PublicDemoAggregate aggregate) {
    final next = aggregate.officeStage.next;
    if (next == null) return null;
    final full = aggregate.officeIsFull;
    return PublicDemoPendingDecision(
      id: decisionId,
      kind: PublicDemoDecisionKind.officeMove,
      title: full ? 'オフィスがいっぱい（${capacityLabel(aggregate)}）' : 'オフィスを移転するか',
      detail: full
          ? 'これ以上は採用できない（${breakdownLabel(aggregate)}）。${next.label}なら最大${next.capacity}人・家賃${_man(next.monthlyRent)}'
          : '${next.label}なら最大${next.capacity}人・家賃${_man(next.monthlyRent)}',
      costLabel: '行動1・${_man(aggregate.officeMoveCostTo(next))}',
      importance: importance,
      buttonLabel: '移転先を選ぶ',
    );
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final current = aggregate.officeStage;
    final headcount = aggregate.officeHeadcount;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: 'オフィスを移転するか',
      situation:
          '今は${current.label}（$headcount/${current.capacity}人：${breakdownLabel(aggregate)}・家賃${_man(current.monthlyRent)}）。'
          '移転費用は月末の締めで払う',
      hiyoriOpinion: current.deposit > 0
          ? '今の敷金${_man(current.deposit)}は移転の締めで戻ります。'
          : '敷金は戻るお金なので、年度末評価で資産に数えます。',
      salesOpinion: '広いと応募が増えて、客先の信頼も上がります。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: aggregate.officeIsFull
          ? '${current.capacity}人より多くは採用できない'
          : '今のオフィスのまま',
      ifNothingBad: aggregate.officeIsFull,
      options: [
        for (final stage in destinations(aggregate))
          PublicDemoDecisionOption(
            id: 'move:${stage.level}',
            label: '${stage.label}に移る（最大${stage.capacity}人）',
            cost: '行動1・移転費用${_man(aggregate.officeMoveCostTo(stage))}',
            payment: aggregate.officeMoveCostTo(stage) > 0
                ? PublicDemoPaymentTiming.monthEnd
                : null,
            outcome: () {
              final pay = PublicDemoOffice.moveMonthPayment(current, stage);
              return '家賃 月${_man(current.monthlyRent)}→${_man(stage.monthlyRent)}'
                  '。今月末は${_man(pay.total)}'
                  '（家賃${_man(pay.rent)}+移転${_man(pay.move)}）。'
                  '敷金${_man(stage.deposit)}は資産に数える';
            }(),
            ifDeclined: '',
            disabledReason: aggregate.officeMoveBlockers(stage).firstOrNull,
          ),
        PublicDemoDecisionOption(
          id: _skip,
          label: '今は移転しない',
          cost: 'なし',
          outcome: aggregate.officeIsFull
              ? '家賃は今のまま。${current.capacity}人より多くは採用できない'
              : '家賃は今のまま',
          ifDeclined: '',
          pass: true,
        ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    String optionId,
  ) {
    if (!optionId.startsWith('move:')) {
      return PublicDemoDecisionResult(aggregate);
    }
    final stage = PublicDemoOfficeStage.fromLevel(
      int.tryParse(optionId.substring('move:'.length)),
    );
    if (stage == null) return PublicDemoDecisionResult(aggregate);
    return PublicDemoDecisionResult(aggregate.moveOffice(stage));
  }
}
