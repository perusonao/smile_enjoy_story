import '../../../game/public_demo/public_demo_exact_man.dart';
import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_employee_traits.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_nurture.dart';
import '../../../game/public_demo/public_demo_salary.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import 'public_demo_ability_rank.dart';
import 'public_demo_frame_display.dart';
import '../../../game/public_demo/public_demo_numbers.dart';

/// 育成とエピソード（Owner決定 2026-12-18、パワプロ・ファイプロ風の第2弾）:
/// 社員詳細シートの「育成」タブ.
///
/// - 能力が伸びる過程: 分かっているパラメータごとに、ランクとゲージ（次の段まで）。
///   分かっていない値は出さない（2026-12-16の決定どおり）.
/// - 特訓・自習支援（行動1／なし）、指導役と相性、職種変更.
/// - 専門適性・隠れステータス・社員の物語・待遇要求・契約の質・給与構造.

/// 育成の操作の id（判断シートの選択肢 id と同じ形で返す）.
abstract final class PublicDemoNurtureActions {
  static const String prefix = 'nurture:';

  static String train(
    PublicDemoTrait trait,
    PublicDemoTrainingMode mode, [
    String? mentorId,
  ]) => '${prefix}train:${trait.name}:${mode.name}:${mentorId ?? '-'}';

  static String job(PublicDemoTrait trait) => '${prefix}job:${trait.name}';
}

/// ゲージ1行分.
class PublicDemoNurtureRow {
  const PublicDemoNurtureRow({
    required this.trait,
    required this.known,
    required this.faint,
    required this.band,
    required this.progress,
    required this.maxed,
    required this.steps,
    required this.trainable,
  });

  final PublicDemoTrait trait;

  /// 値が分かっている（うっすらを含む）.
  final bool known;
  final bool faint;
  final PublicDemoTraitBand band;

  /// 次の段までの進み（0〜99）.
  final int progress;
  final bool maxed;

  /// 元の帯からの成長（段数）.
  final int steps;
  final bool trainable;
}

/// 専門適性の1項目.
class PublicDemoFitMark {
  const PublicDemoFitMark(this.label, this.mark, this.band, this.known);

  final String label;
  final String mark;
  final PublicDemoTraitBand band;
  final bool known;
}

/// 「育成」タブに出す内容（表示専用）.
class PublicDemoNurtureCard {
  const PublicDemoNurtureCard({
    required this.engineerId,
    required this.name,
    required this.rows,
    required this.specialty,
    required this.fits,
    required this.hidden,
    required this.story,
    required this.jobTargets,
    required this.payDemand,
    required this.salaryLines,
    required this.contractLines,
    required this.trainedThisMonth,
    required this.openEpisodeLabel,
    required this.growthSteps,
  });

  final String engineerId;
  final String name;
  final List<PublicDemoNurtureRow> rows;
  final String specialty;
  final List<PublicDemoFitMark> fits;

  /// 隠れステータス: （名前, 分かった内容 or null）.
  final List<(String, String?)> hidden;
  final List<String> story;
  final List<(PublicDemoTrait, String?)> jobTargets;
  final PublicDemoPayDemand payDemand;
  final List<String> salaryLines;
  final List<String> contractLines;
  final bool trainedThisMonth;
  final String? openEpisodeLabel;
  final int growthSteps;

  static PublicDemoNurtureCard of(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final known = aggregate.traitKnowledgeOf(engineerId);
    final base = aggregate.baseTraitsOf(engineerId);
    final rows = <PublicDemoNurtureRow>[];
    for (final trait in PublicDemoTrait.displayOrder) {
      final clarity = known.clarityOf(trait);
      final view = aggregate.growthViewOf(engineerId, trait);
      rows.add(
        PublicDemoNurtureRow(
          trait: trait,
          known: clarity != null,
          faint: clarity == PublicDemoTraitClarity.faint,
          band: clarity == null ? base.bandOf(trait) : view.band,
          progress: view.progress,
          maxed: view.maxed,
          steps: view.steps,
          trainable: PublicDemoNurtureCommands.trainableTraits.contains(trait),
        ),
      );
    }
    final traits = aggregate.traitsOf(engineerId);
    final specialty = aggregate.specialtyOf(engineerId);
    final fits = [
      for (final category in PublicDemoProjectCategory.values)
        PublicDemoFitMark(
          category.trait.label,
          PublicDemoContractGrade.fitMark(traits.bandOf(category.trait)),
          traits.bandOf(category.trait),
          known.clarityOf(category.trait) != null,
        ),
    ];
    final nurture = aggregate.nurture;
    final hidden = [
      for (final stat in PublicDemoHiddenStat.values)
        (
          stat.label,
          nurture.knowsHidden(engineerId, stat)
              ? PublicDemoHidden.phrase(
                  stat,
                  aggregate.hiddenLevelOf(engineerId, stat),
                )
              : null,
        ),
    ];
    final story = [
      for (final e in nurture.storyOf(engineerId).reversed.take(3))
        '${publicDemoMonthLabel(e.month)}　${e.kind.label}：'
            '${PublicDemoEpisodes.optionOf(e.kind, e.optionId!)?.label ?? ''}',
    ];
    final jobTargets = [
      for (final trait in const [
        PublicDemoTrait.techDev,
        PublicDemoTrait.techInfra,
        PublicDemoTrait.techOps,
      ])
        if (trait != specialty)
          (trait, aggregate.jobChangeBlockReason(engineerId, trait)),
    ];
    final quality = aggregate.contractQualityOf(engineerId);
    final salary = PublicDemoSatisfaction.salaryWithRaiseOf(
      state: aggregate.state,
      workflow: aggregate.workflow,
      engineerId: engineerId,
      month: aggregate.state.month,
    );
    final salaryLines = <String>[
      if (salary != null) ...[
        '給与（固定）：${publicDemoExactManYen(salary)}/月',
        '会社の負担：${publicDemoManYen(PublicDemoSalary.laborCostFor(salary))}/月（社会保険など+15%）',
        if (quality != null)
          '売上：${publicDemoManYen(quality.rate)}/月'
              '（粗利 ${publicDemoManYen(PublicDemoNumbers.grossYen(quality.rate, PublicDemoSalary.laborCostFor(salary)))}/月）'
        else
          '売上：なし（待機中）',
      ] else
        '給与：この人は役員報酬なので、ここには出さない',
    ];
    final contractLines = <String>[
      if (quality != null) ...[
        '契約の質：${quality.grade.label}（${quality.projectName}）',
        '専門適性：${quality.category.trait.label}'
            '${PublicDemoContractGrade.fitMark(quality.fit)}',
        if (quality.monthsLeft != null)
          '契約更新：${aggregate.contractPeriodRangeOf(aggregate.workingContractOf(engineerId)!)}・${PublicDemoExtensionTiming.label(quality.monthsLeft!, month: aggregate.state.month)}',
      ] else
        '参画中ではないので、契約の質はない',
    ];
    final open = aggregate.episodeOf(engineerId);
    return PublicDemoNurtureCard(
      engineerId: engineerId,
      name:
          aggregate.workflow.engineers
              .where((e) => e.id == engineerId)
              .firstOrNull
              ?.name ??
          engineerId,
      rows: rows,
      specialty: specialty.label,
      fits: fits,
      hidden: hidden,
      story: story,
      jobTargets: jobTargets,
      payDemand: aggregate.payDemandOf(engineerId),
      salaryLines: salaryLines,
      contractLines: contractLines,
      trainedThisMonth: aggregate.trainedThisMonth(engineerId),
      openEpisodeLabel: open?.kind.label,
      growthSteps: aggregate.growthStepsOf(engineerId),
    );
  }
}

/// 「育成」タブ. 360×800 に収めるため「成長」と「プロフィール」の2面に分ける.
class PublicDemoNurturePanel extends StatefulWidget {
  const PublicDemoNurturePanel({
    super.key,
    required this.card,
    required this.aggregate,
    required this.onAction,
  });

  final PublicDemoNurtureCard card;
  final PublicDemoAggregate aggregate;
  final ValueChanged<String> onAction;

  @override
  State<PublicDemoNurturePanel> createState() => _PublicDemoNurturePanelState();
}

class _PublicDemoNurturePanelState extends State<PublicDemoNurturePanel> {
  bool _growth = true;

  PublicDemoNurtureCard get card => widget.card;
  PublicDemoAggregate get aggregate => widget.aggregate;
  ValueChanged<String> get onAction => widget.onAction;

  Widget _switch() => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        for (final (label, growth) in const [('成長', true), ('プロフィール', false)])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: ChoiceChip(
                key: Key(
                  'public-demo-nurture-face-${growth ? 'growth' : 'profile'}',
                ),
                label: SizedBox(
                  width: double.infinity,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                labelPadding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                selected: _growth == growth,
                onSelected: (_) => setState(() => _growth = growth),
              ),
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('public-demo-nurture-panel'),
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F7FA),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _switch(),
        if (_growth) ..._growthFace() else ..._profileFace(context),
      ],
    ),
  );

  List<Widget> _growthFace() => [
    _head(),
    const SizedBox(height: 6),
    for (final row in card.rows)
      _GaugeRow(
        row: row,
        enabled: !card.trainedThisMonth,
        onTap: row.known && row.trainable
            ? () => _openTrainMenu(context, row)
            : null,
      ),
    if (card.trainedThisMonth)
      const Padding(
        padding: EdgeInsets.only(top: 2),
        child: Text(
          '今月はもう育成した（育成は1人月1回）',
          key: Key('public-demo-nurture-trained'),
          style: TextStyle(fontSize: 11, color: Colors.black54),
        ),
      )
    else
      const Padding(
        padding: EdgeInsets.only(top: 2),
        child: Text(
          'ランクの行を押すと、特訓・自習支援を選べる',
          style: TextStyle(fontSize: 11, color: Colors.black54),
        ),
      ),
  ];

  List<Widget> _profileFace(BuildContext context) => [
    _section('隠れた特徴'),
    for (final (label, phrase) in card.hidden)
      _line(
        '$label：${phrase ?? '？？？（育てる・出来事で分かってくる）'}',
        key: Key('public-demo-nurture-hidden-$label'),
      ),
    const Divider(height: 14),
    _section('専門と適性'),
    _line('専門：${card.specialty}'),
    Wrap(
      spacing: 8,
      children: [
        for (final fit in card.fits)
          Text(
            '${fit.label}${fit.known ? fit.mark : '？'}',
            key: Key('public-demo-nurture-fit-${fit.label}'),
            style: const TextStyle(fontSize: 12),
          ),
      ],
    ),
    _jobRow(context),
    if (card.story.isNotEmpty) ...[
      const Divider(height: 14),
      _section('この人の物語'),
      for (final line in card.story) _line(line),
    ],
    const Divider(height: 14),
    _section('待遇と契約'),
    _line(
      '待遇要求：${card.payDemand.label}',
      key: const Key('public-demo-nurture-pay-demand'),
    ),
    for (final line in card.salaryLines) _line(line),
    for (final line in card.contractLines) _line(line),
  ];

  Widget _head() => Row(
    children: [
      Expanded(
        child: Text(
          card.growthSteps == 0
              ? '${card.name}：まだ成長はない'
              : '${card.name}：成長 +${card.growthSteps}段',
          key: const Key('public-demo-nurture-head'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ),
      if (card.openEpisodeLabel != null)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3E0),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '物語：${card.openEpisodeLabel}',
            style: const TextStyle(fontSize: 11, color: Color(0xFFEF6C00)),
          ),
        ),
    ],
  );

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );

  Widget _line(String text, {Key? key}) => Padding(
    padding: const EdgeInsets.only(bottom: 1),
    child: Text(text, key: key, style: const TextStyle(fontSize: 12)),
  );

  Widget _jobRow(BuildContext context) {
    final cost = aggregate.state.month >= 0
        ? publicDemoManYen(PublicDemoNurtureCommands.jobChangeCost)
        : '';
    return Wrap(
      spacing: 6,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text('職種変更：', style: TextStyle(fontSize: 12)),
        for (final (trait, reason) in card.jobTargets)
          Tooltip(
            message: reason ?? '${trait.label}へ（行動1・$cost・月末に支払い）',
            child: OutlinedButton(
              key: Key('public-demo-nurture-job-${trait.name}'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: reason != null
                  ? null
                  : () => onAction(PublicDemoNurtureActions.job(trait)),
              child: Text(
                '${trait.label}へ',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        const Text(
          '（行動1回・10万円、半年に1回、参画中は不可）',
          style: TextStyle(fontSize: 10, color: Colors.black45),
        ),
      ],
    );
  }

  Future<void> _openTrainMenu(
    BuildContext context,
    PublicDemoNurtureRow row,
  ) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => PublicDemoTrainMenu(
        aggregate: aggregate,
        engineerId: card.engineerId,
        name: card.name,
        trait: row.trait,
      ),
    );
    if (choice != null) onAction(choice);
  }
}

class _GaugeRow extends StatelessWidget {
  const _GaugeRow({required this.row, required this.enabled, this.onTap});

  final PublicDemoNurtureRow row;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final unknown = !row.known;
    final tone = unknown
        ? PublicDemoEffectTone.unknown
        : PublicDemoEffectTone.ofBand(row.band);
    final value = unknown ? 0.0 : (row.maxed ? 1.0 : row.progress / 100);
    return InkWell(
      key: Key('public-demo-nurture-row-${row.trait.name}'),
      onTap: onTap == null || !enabled ? null : onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: Text(
                row.trait.label,
                style: const TextStyle(fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Container(
              width: 28,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 1),
              decoration: BoxDecoration(
                color: tone.background,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                unknown
                    ? '？'
                    : '${PublicDemoRankScale.letter(row.band)}${row.faint ? '？' : ''}',
                key: Key('public-demo-nurture-rank-${row.trait.name}'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: tone.color,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  key: Key('public-demo-nurture-gauge-${row.trait.name}'),
                  value: value,
                  minHeight: 8,
                  backgroundColor: const Color(0xFFE0E0E0),
                  color: tone.color,
                ),
              ),
            ),
            SizedBox(
              width: 74,
              child: Text(
                unknown
                    ? '分かると見える'
                    : row.faint
                    ? 'うっすら'
                    : row.maxed
                    ? 'MAX'
                    : 'あと${100 - row.progress}'
                          '${row.steps > 0
                              ? '　▲${row.steps}'
                              : row.steps < 0
                              ? '　▼${-row.steps}'
                              : ''}',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 10,
                  color: row.steps > 0 ? tone.color : Colors.black54,
                  fontWeight: row.steps > 0 ? FontWeight.w700 : null,
                ),
              ),
            ),
            if (row.known && row.trainable)
              Icon(
                Icons.chevron_right,
                size: 16,
                color: enabled ? Colors.black45 : Colors.black12,
              ),
          ],
        ),
      ),
    );
  }
}

/// 育成メニュー（特訓・自習支援・指導役）.
class PublicDemoTrainMenu extends StatefulWidget {
  const PublicDemoTrainMenu({
    super.key,
    required this.aggregate,
    required this.engineerId,
    required this.name,
    required this.trait,
  });

  final PublicDemoAggregate aggregate;
  final String engineerId;
  final String name;
  final PublicDemoTrait trait;

  @override
  State<PublicDemoTrainMenu> createState() => _PublicDemoTrainMenuState();
}

class _PublicDemoTrainMenuState extends State<PublicDemoTrainMenu> {
  String? _mentor;

  @override
  Widget build(BuildContext context) {
    final a = widget.aggregate;
    final mentors = a.mentorCandidatesFor(widget.engineerId, widget.trait);
    String mentorName(String id) =>
        a.workflow.engineers.where((e) => e.id == id).firstOrNull?.name ?? id;
    final intensiveReason = a.trainingBlockReason(
      widget.engineerId,
      widget.trait,
      PublicDemoTrainingMode.intensive,
      mentorId: _mentor,
    );
    final studyReason = a.trainingBlockReason(
      widget.engineerId,
      widget.trait,
      PublicDemoTrainingMode.study,
    );
    Widget modeButton(
      PublicDemoTrainingMode mode,
      String? reason,
      String? mentorId,
    ) {
      final estimate = a.trainingEstimateOf(
        widget.engineerId,
        widget.trait,
        mode,
        mentorId: mentorId,
      );
      return FilledButton(
        key: Key('public-demo-nurture-mode-${mode.name}'),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          alignment: Alignment.centerLeft,
        ),
        onPressed: reason != null
            ? null
            : () => Navigator.of(context).pop(
                PublicDemoNurtureActions.train(widget.trait, mode, mentorId),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${mode.label}（${mode.usesAction ? '行動1' : '行動なし'}・'
              '${publicDemoManYen(a.trainingCostOf(mode))}'
              '${a.trainingCostOf(mode) > 0 ? '・月末に支払い' : ''}）',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            Text(
              reason ?? '${widget.trait.label}が約+$estimate伸びる見込み',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('public-demo-nurture-menu'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${widget.name}の${widget.trait.label}を育てる',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              '成長ポイントが100たまると1段上がる。素質は見えないので、伸びは見込みから前後する',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            if (mentors.isNotEmpty) ...[
              const Text(
                '指導役（特訓のとき・相性で伸びが変わる）',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 6,
                children: [
                  ChoiceChip(
                    key: const Key('public-demo-nurture-mentor-none'),
                    label: const Text('なし'),
                    selected: _mentor == null,
                    onSelected: (_) => setState(() => _mentor = null),
                  ),
                  for (final id in mentors.take(4))
                    ChoiceChip(
                      key: Key('public-demo-nurture-mentor-$id'),
                      label: Text(
                        '${mentorName(id)}・'
                        '${a.compatIsKnown(widget.engineerId, id) ? a.compatOf(widget.engineerId, id).label : '相性？'}',
                      ),
                      selected: _mentor == id,
                      onSelected: (_) => setState(() => _mentor = id),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            modeButton(
              PublicDemoTrainingMode.intensive,
              intensiveReason,
              _mentor,
            ),
            const SizedBox(height: 8),
            modeButton(PublicDemoTrainingMode.study, studyReason, null),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('public-demo-nurture-menu-close'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('やめる'),
            ),
          ],
        ),
      ),
    );
  }
}
