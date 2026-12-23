import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_life_events.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 社員の私生活エピソード（Owner決定 2026-12-20）の判断待ち＋判断シート.
class PublicDemoLifeDecisions {
  const PublicDemoLifeDecisions._();

  /// 育成の物語（19）の次.
  static const int lifeImportance = 20;

  static const String _idPrefix = 'life-';

  static String _nameOf(PublicDemoAggregate aggregate, String id) =>
      aggregate.workflow.engineers.where((e) => e.id == id).firstOrNull?.name ??
      id;

  static List<PublicDemoPendingDecision> pending(
    PublicDemoAggregate aggregate,
  ) {
    if (aggregate.state.isCloseBlocked) return const [];
    return [
      for (final e in aggregate.openLifeEpisodes)
        PublicDemoPendingDecision(
          id: '$_idPrefix${e.engineerId}',
          kind: PublicDemoDecisionKind.life,
          title: '${_nameOf(aggregate, e.engineerId)}の${e.kind.label}',
          detail: e.kind.good ? '祝うかどうか。今月中に決める' : '困りごと。対応しないと満足度が下がる',
          costLabel: '行動1・お金・なし',
          importance: lifeImportance,
          engineerId: e.engineerId,
          personId: e.engineerId,
          buttonLabel: '対応を決める',
        ),
    ];
  }

  static String _costLabel(
    PublicDemoAggregate aggregate,
    PublicDemoLifeResponse r,
  ) {
    final cash = aggregate.lifeCostOf(r);
    return [
      if (r.usesAction) '行動1',
      if (cash > 0) publicDemoManYen(cash),
      if (!r.usesAction && cash <= 0) 'なし',
    ].join('・');
  }

  static String _effects(PublicDemoLifeResponse r) {
    String signed(int v) => v > 0 ? '+$v' : '$v';
    final parts = [
      if (r.satisfaction != 0) '満足度${signed(r.satisfaction)}',
      if (r.forcesWarning) '退職の予兆が出る',
      if (r.attendanceIssue) '本業に響き、来月の面談に影響する',
    ];
    return parts.isEmpty ? '大きな影響はない' : parts.join('・');
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final episode = aggregate.lifeEpisodeOf(id)!;
    final kind = episode.kind;
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameの${kind.label}にどう対応するか',
      situation: '$name：${kind.story}',
      hiyoriOpinion: kind.good
          ? 'うれしい知らせです。気持ちを形にすると、きっと伝わります。'
          : '仕事だけでなく、暮らしのことも見てあげましょう。放っておくと辞めたくなるかもしれません。',
      salesOpinion: '',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: '何もしないことになる：${_effects(kind.unanswered)}',
      ifNothingBad: !kind.good,
      options: [
        for (final r in kind.responses)
          PublicDemoDecisionOption(
            id: r.id,
            label: r.label,
            cost: _costLabel(aggregate, r),
            payment: aggregate.lifeCostOf(r) > 0
                ? PublicDemoPaymentTiming.monthEnd
                : null,
            outcome: _effects(r),
            ifDeclined: '',
            disabledReason: aggregate.lifeBlockReason(id, r.id),
            pass: r.isNone,
          ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
    String optionId,
  ) {
    if (optionId == PublicDemoLifeKind.noneId) {
      return PublicDemoDecisionResult(aggregate);
    }
    return PublicDemoDecisionResult(
      aggregate.respondToLife(decision.engineerId!, optionId),
    );
  }
}
