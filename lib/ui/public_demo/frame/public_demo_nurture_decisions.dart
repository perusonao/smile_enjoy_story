import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_employee_traits.dart';
import '../../../game/public_demo/public_demo_nurture.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';

/// 育成とエピソード（Owner決定 2026-12-18）: 社員の物語の判断待ち・判断シートと、
/// 社員詳細の「育成」タブ（特訓・職種変更）の操作.
class PublicDemoNurtureDecisions {
  const PublicDemoNurtureDecisions._();

  /// トラブル（17）と社員の相談（18）のあと.
  static const int episodeImportance = 19;

  static const String _idPrefix = 'episode-';

  static String _nameOf(PublicDemoAggregate aggregate, String id) =>
      aggregate.workflow.engineers.where((e) => e.id == id).firstOrNull?.name ??
      id;

  static List<PublicDemoPendingDecision> pending(
    PublicDemoAggregate aggregate,
  ) {
    if (aggregate.state.isCloseBlocked) return const [];
    return [
      for (final e in aggregate.openEpisodes)
        PublicDemoPendingDecision(
          id: '$_idPrefix${e.engineerId}',
          kind: PublicDemoDecisionKind.episode,
          title: '${_nameOf(aggregate, e.engineerId)}の物語：${e.kind.label}',
          detail: '選ばなくても何も起きない（成長の機会を逃すだけ）',
          costLabel: 'なし〜行動1',
          importance: episodeImportance,
          engineerId: e.engineerId,
          personId: e.engineerId,
          buttonLabel: '話を聞く',
        ),
    ];
  }

  static String _costLabel(
    PublicDemoAggregate aggregate,
    PublicDemoEpisodeOption option,
  ) {
    final cost = aggregate.episodeCostOf(option);
    final parts = [
      if (option.usesAction) '行動1',
      if (cost > 0) publicDemoManYen(cost),
    ];
    return parts.isEmpty ? 'なし' : parts.join('・');
  }

  /// 選択肢の効果を1行で（成長・満足度）.
  static String _effects(
    PublicDemoAggregate aggregate,
    PublicDemoEpisode episode,
    PublicDemoEpisodeOption option,
  ) {
    String signed(int v) => v > 0 ? '+$v' : '$v';
    final parts = [
      if (option.specialty != 0)
        '専門の技術${signed(option.specialty)}',
      for (final entry in option.growth.entries)
        '${entry.key.label}${signed(entry.value)}',
      if (option.mentor && episode.targetTrait != null)
        '${episode.targetTrait!.label}が伸びる（相性しだい）',
      if (option.jobChange && episode.targetTrait != null)
        '専門が${episode.targetTrait!.label}に変わる',
      if (option.satisfaction != 0) '満足度${signed(option.satisfaction)}',
    ];
    return parts.isEmpty ? '何も変わらない' : parts.join('・');
  }

  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final episode = aggregate.episodeOf(id)!;
    final script = PublicDemoEpisodes.scriptOf(episode.kind);
    final name = _nameOf(aggregate, id);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameの「${episode.kind.label}」',
      situation: aggregate.episodeStoryOf(episode),
      hiyoriOpinion: script.hiyori,
      salesOpinion: '',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      ifNothing: '何も起きない。この機会は今月で流れる',
      ifNothingBad: false,
      options: [
        for (final option in script.options)
          PublicDemoDecisionOption(
            id: option.id,
            label: PublicDemoEpisodes.fill(
              option.label,
              name: name,
              partner: episode.partnerId == null
                  ? null
                  : _nameOf(aggregate, episode.partnerId!),
            ),
            cost: _costLabel(aggregate, option),
            payment: aggregate.episodeCostOf(option) > 0
                ? PublicDemoPaymentTiming.monthEnd
                : null,
            outcome: _effects(aggregate, episode, option),
            ifDeclined: '',
            disabledReason: aggregate.episodeBlockReason(id, option.id),
            pass: option.leave,
          ),
      ],
    );
  }

  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
    String optionId,
  ) {
    final id = decision.engineerId!;
    final next = aggregate.respondToEpisode(id, optionId);
    if (identical(next, aggregate)) return PublicDemoDecisionResult(aggregate);
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      _outcomeOf(next, id, '物語の結果'),
    );
  }

  /// 直前に記録した出来事の文から、結果の表示を作る（成長した段は強調）.
  static PublicDemoDecisionOutcome _outcomeOf(
    PublicDemoAggregate aggregate,
    String engineerId,
    String title,
  ) {
    final event = aggregate.management.events.last;
    final parts = event.text.split('。');
    final grew = event.text.contains('成長！');
    return PublicDemoDecisionOutcome(
      success: true,
      title: grew ? 'ランクアップ！' : title,
      line: parts.first,
      detail: parts.length > 1 ? parts.skip(1).join('\n') : null,
      personId: engineerId,
    );
  }

  /// 「育成」タブの操作:
  /// `nurture:train:<trait>:<mode>:<mentorId|->` / `nurture:job:<trait>`.
  static PublicDemoDecisionResult applyEmployeeAction(
    PublicDemoAggregate aggregate,
    String engineerId,
    String actionId,
  ) {
    final parts = actionId.split(':');
    PublicDemoAggregate next = aggregate;
    if (parts.length >= 5 && parts[1] == 'train') {
      final trait = PublicDemoTrait.fromName(parts[2]);
      final mode = PublicDemoTrainingMode.fromName(parts[3]);
      if (trait == null || mode == null) return PublicDemoDecisionResult(aggregate);
      next = aggregate.trainSpecial(
        engineerId,
        trait,
        mode,
        mentorId: parts[4] == '-' ? null : parts[4],
      );
    } else if (parts.length >= 3 && parts[1] == 'job') {
      final trait = PublicDemoTrait.fromName(parts[2]);
      if (trait == null) return PublicDemoDecisionResult(aggregate);
      next = aggregate.changeJob(engineerId, trait);
    }
    if (identical(next, aggregate)) return PublicDemoDecisionResult(aggregate);
    return PublicDemoDecisionResult(
      next,
      PublicDemoDecisionFollowUp.none,
      _outcomeOf(next, engineerId, '育成の結果'),
    );
  }
}
