import 'package:flutter/material.dart';

import '../../../game/models/fit_result.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_candidate_archetype.dart';
import '../../../game/public_demo/public_demo_client_persona.dart';
import '../../../game/public_demo/public_demo_matching_fit.dart';
import '../../../game/public_demo/public_demo_project_generator.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import '../../widgets/labels.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';

/// 再設計 第3段階: 社員カード・候補者カード・案件カード・営業の3段.
class PublicDemoCardMetrics {
  const PublicDemoCardMetrics._();

  static const double employeeMaxHeight = 84;
  static const double candidateMaxHeight = 110;
  static const double projectMaxHeight = 104;
  static const double pipelineRowMaxHeight = 48;
}

String _man(int yen) => '${(yen / 10000).round()}万';

// ---------------------------------------------------------------------------
// 社員カード
// ---------------------------------------------------------------------------

class PublicDemoEmployeeCardData {
  const PublicDemoEmployeeCardData({
    required this.engineerId,
    required this.name,
    required this.working,
    required this.rate,
    required this.laborCost,
    required this.satisfaction,
    required this.mood,
    required this.place,
  });

  final String engineerId;
  final String name;
  final bool working;

  /// 単価（稼働中だけ）.
  final int? rate;
  final int laborCost;
  final int satisfaction;
  final PublicDemoMoodLevel mood;

  /// 「Axis Soft・Java業務改修」/「待機中」.
  final String place;

  int get grossProfit => (rate ?? 0) - laborCost;

  static List<PublicDemoEmployeeCardData> ofAll(PublicDemoAggregate aggregate) {
    final workflow = aggregate.workflow;
    final satisfaction = aggregate.satisfactionByEngineerId;
    final warnings = aggregate.management.warningMonths;
    return [
      for (final engineer in workflow.engineers)
        if (satisfaction.containsKey(engineer.id))
          () {
            final assignment = workflow.assignments
                .where((a) => a.engineerId == engineer.id)
                .firstOrNull;
            final working = PublicDemoFrameDisplay.isWorking(
              aggregate,
              engineer.id,
            );
            final sat = satisfaction[engineer.id]!;
            return PublicDemoEmployeeCardData(
              engineerId: engineer.id,
              name: engineer.name,
              working: working,
              rate: working ? assignment?.monthlyRate : null,
              laborCost: PublicDemoFrameDisplay.laborCostOf(
                aggregate,
                engineer.id,
              ),
              satisfaction: sat,
              mood: PublicDemoMoodLevel.of(
                satisfaction: sat,
                warned: warnings.containsKey(engineer.id),
              ),
              place: working && assignment != null
                  ? assignment.projectName
                  : '待機中',
            );
          }(),
    ];
  }
}

Color _moodColor(PublicDemoMoodLevel mood) => switch (mood) {
  PublicDemoMoodLevel.stable => PublicDemoFrameColors.positive,
  PublicDemoMoodLevel.watch => const Color(0xFFEF6C00),
  PublicDemoMoodLevel.danger => PublicDemoFrameColors.danger,
};

class PublicDemoEmployeeCard extends StatelessWidget {
  const PublicDemoEmployeeCard({super.key, required this.data, this.onTap});

  final PublicDemoEmployeeCardData data;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final faceColor = !data.working
        ? PublicDemoFrameColors.waiting
        : data.mood == PublicDemoMoodLevel.danger
        ? PublicDemoFrameColors.danger
        : PublicDemoFrameColors.working;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoCardMetrics.employeeMaxHeight,
        ),
      ),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('public-demo-employee-card-${data.engineerId}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              children: [
                PublicDemoFaceFrame(
                  initial: data.name.substring(0, 1),
                  color: faceColor,
                  size: 40,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              data.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              data.place,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: PublicDemoFrameMetrics.bodyFont,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          _MoodChip(
                            key: Key(
                              'public-demo-employee-mood-${data.engineerId}-${data.mood.name}',
                            ),
                            mood: data.mood,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (data.working && data.rate != null)
                        _GrossBar(data: data)
                      else
                        Text(
                          '待機 ${publicDemoManYen(-data.laborCost)}/月（売上なし）',
                          key: Key(
                            'public-demo-employee-waiting-${data.engineerId}',
                          ),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: PublicDemoFrameMetrics.numberFont,
                            fontWeight: FontWeight.w700,
                            color: PublicDemoFrameColors.danger,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({super.key, required this.mood});

  final PublicDemoMoodLevel mood;

  @override
  Widget build(BuildContext context) {
    final color = _moodColor(mood);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        mood.label,
        style: TextStyle(
          fontSize: PublicDemoFrameMetrics.bodyFont,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// 粗利横棒: 単価−人件費＝粗利.
class _GrossBar extends StatelessWidget {
  const _GrossBar({required this.data});

  final PublicDemoEmployeeCardData data;

  @override
  Widget build(BuildContext context) {
    final rate = data.rate!;
    final gross = data.grossProfit;
    final laborShare = rate <= 0
        ? 1.0
        : (data.laborCost / rate).clamp(0.0, 1.0);
    final grossColor = gross >= 0
        ? PublicDemoFrameColors.positive
        : PublicDemoFrameColors.danger;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 6,
            child: Row(
              children: [
                Expanded(
                  flex: (laborShare * 1000).round().clamp(1, 1000),
                  child: const ColoredBox(color: Color(0xFFB0BEC5)),
                ),
                Expanded(
                  flex: ((1 - laborShare) * 1000).round().clamp(1, 1000),
                  child: ColoredBox(color: grossColor),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text.rich(
          key: Key('public-demo-employee-gross-${data.engineerId}'),
          TextSpan(
            style: const TextStyle(fontSize: PublicDemoFrameMetrics.bodyFont),
            children: [
              TextSpan(text: '単価${_man(rate)}−人件費${_man(data.laborCost)}＝粗利'),
              TextSpan(
                text: publicDemoManYen(gross, signed: true),
                style: TextStyle(
                  fontSize: PublicDemoFrameMetrics.numberFont,
                  fontWeight: FontWeight.w700,
                  color: grossColor,
                ),
              ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 候補者カード
// ---------------------------------------------------------------------------

class PublicDemoCandidateCardData {
  const PublicDemoCandidateCardData({
    required this.applicantId,
    required this.name,
    required this.salary,
    required this.rateBand,
    required this.memo,
    required this.stage,
  });

  final String applicantId;
  final String name;
  final int salary;
  final String rateBand;
  final String memo;
  final PublicDemoApplicantStage stage;

  static const stages = {
    PublicDemoApplicantStage.applied,
    PublicDemoApplicantStage.resumeReviewed,
  };

  /// 経験から見た単価帯（見込み）。年齢・性別・学歴は使わない.
  static String rateBandFor(int experienceMonths) {
    if (experienceMonths < 12) return '40〜50万円';
    if (experienceMonths < 36) return '50〜65万円';
    if (experienceMonths < 72) return '60〜75万円';
    if (experienceMonths < 120) return '70〜85万円';
    return '80〜95万円';
  }

  static List<PublicDemoCandidateCardData> ofAll(
    PublicDemoAggregate aggregate,
  ) => [
    for (final applicant in aggregate.workflow.applicants)
      if (stages.contains(applicant.stage))
        PublicDemoCandidateCardData(
          applicantId: applicant.id,
          name: applicant.name,
          salary: applicant.requestedMonthlySalary,
          rateBand: rateBandFor(applicant.experienceMonths),
          memo: _memoFor(applicant),
          stage: applicant.stage,
        ),
  ];

  static String _memoFor(PublicDemoApplicant applicant) {
    final archetype = PublicDemoCandidateArchetype.forApplicantId(applicant.id);
    if (archetype != null) {
      return archetype.skillSheet.length > 1
          ? archetype.skillSheet[1]
          : archetype.resumeSummary;
    }
    return applicant.resumeSummary;
  }
}

class PublicDemoCandidateCard extends StatelessWidget {
  const PublicDemoCandidateCard({
    super.key,
    required this.data,
    required this.onInterview,
    required this.onDecline,
  });

  final PublicDemoCandidateCardData data;

  /// null when no 手番 is left (面接は手番1).
  final VoidCallback? onInterview;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reviewed = data.stage == PublicDemoApplicantStage.resumeReviewed;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoCardMetrics.candidateMaxHeight,
        ),
      ),
      child: Container(
        key: Key('public-demo-candidate-card-${data.applicantId}'),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                PublicDemoFaceFrame(
                  initial: data.name.substring(0, 1),
                  color: PublicDemoFrameColors.waiting,
                  size: 32,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    data.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '希望${_man(data.salary)}円',
                  style: const TextStyle(
                    fontSize: PublicDemoFrameMetrics.numberFont,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '単価帯 ${data.rateBand}',
                  style: TextStyle(
                    fontSize: PublicDemoFrameMetrics.bodyFont,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${reviewed ? 'メモ' : 'シート'}：${data.memo}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: PublicDemoFrameMetrics.bodyFont),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 34,
                    child: FilledButton(
                      key: Key(
                        'public-demo-candidate-interview-${data.applicantId}',
                      ),
                      style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                      onPressed: onInterview,
                      child: Text(
                        reviewed ? '採用面接（手番1）' : 'シートを見て採用面接へ',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 34,
                  child: OutlinedButton(
                    key: Key(
                      'public-demo-candidate-decline-${data.applicantId}',
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: onDecline,
                    child: const Text('見送る', style: TextStyle(fontSize: 13)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 案件カード
// ---------------------------------------------------------------------------

class PublicDemoProjectCardData {
  const PublicDemoProjectCardData({
    required this.projectId,
    required this.title,
    required this.clientLine,
    required this.rateBand,
    required this.headcount,
    required this.skills,
    required this.fitSymbol,
    required this.staffLine,
    required this.staffable,
  });

  final String projectId;
  final String title;

  /// 「Axis Soft（2次・藤原 沙織）」.
  final String clientLine;
  final String rateBand;
  final int headcount;

  /// 必須スキル（最大3）.
  final List<String> skills;

  /// ◎ / ○ / △（出せる人の中で一番合う人）.
  final String fitSymbol;

  /// 「出せる人：佐藤 健◎・鈴木 葵○」/「不足：Java経験」.
  final String staffLine;
  final bool staffable;

  static String rateBandFor(int rate) {
    final low = (rate ~/ 50000) * 5;
    return '$low〜${low + 5}万円';
  }

  static String _fitSymbol(PublicDemoMatchingProspect prospect) =>
      switch (prospect) {
        PublicDemoMatchingProspect.high => '◎',
        PublicDemoMatchingProspect.medium => '○',
        PublicDemoMatchingProspect.low => '△',
      };

  static String _gapLabel(FitDetailItem item, PublicDemoProjectCandidate c) =>
      switch (item.dimension) {
        FitDimension.language =>
          '${languageLabels[item.language] ?? item.language?.name ?? '言語'}の経験',
        FitDimension.experience =>
          '経験${(c.requiredExperienceMonths / 12).ceil()}年以上',
        _ => '${_domainLabels[item.techDomain?.name] ?? '技術'}の力',
      };

  static List<PublicDemoProjectCardData> ofMonth(
    PublicDemoAggregate aggregate,
  ) {
    final state = aggregate.state;
    final engineers = aggregate.availableEngineersForMatching;
    return [
      for (final candidate in aggregate.projectCandidatesForMonth(state.month))
        () {
          final fits = <(String, PublicDemoEngineerProjectFit)>[
            for (final engineer in engineers)
              if (state.runtimeForOrNull(engineer.id) case final runtime?)
                (
                  engineer.name,
                  PublicDemoEngineerProjectFit.compute(
                    runtime: runtime,
                    project: candidate.project,
                  ),
                ),
          ]..sort((a, b) => a.$2.prospect.index.compareTo(b.$2.prospect.index));
          final able = [
            for (final fit in fits)
              if (fit.$2.prospect != PublicDemoMatchingProspect.low) fit,
          ];
          final best = fits.firstOrNull;
          final gaps = <String>{
            if (best != null)
              for (final item in best.$2.visibleDetails)
                if (item.rating == PlayerVisibleFit.poor ||
                    item.rating == PlayerVisibleFit.fair)
                  _gapLabel(item, candidate),
          };
          final persona = PublicDemoClientPersona.forClientId(
            candidate.client.id,
          );
          final skills = <String>[
            for (final language in candidate.requiredLanguages)
              languageLabels[language] ?? language.name,
            '経験${(candidate.requiredExperienceMonths / 12).ceil()}年',
          ].take(3).toList();
          return PublicDemoProjectCardData(
            projectId: candidate.id,
            title: candidate.title,
            clientLine: persona == null
                ? candidate.clientName
                : '${candidate.clientName}（${persona.tierLabel}・${persona.contactName}）',
            rateBand: rateBandFor(candidate.monthlyRate),
            headcount: 1,
            skills: skills,
            fitSymbol: best == null ? '－' : _fitSymbol(best.$2.prospect),
            staffable: able.isNotEmpty,
            staffLine: able.isNotEmpty
                ? '出せる人：${able.take(2).map((f) => '${f.$1}${_fitSymbol(f.$2.prospect)}').join('・')}'
                : engineers.isEmpty
                ? '出せる人：待機中の社員がいない'
                : '不足：${gaps.isEmpty ? '経験と言語が合う人' : gaps.take(2).join('・')}',
          );
        }(),
    ];
  }
}

class PublicDemoProjectCard extends StatelessWidget {
  const PublicDemoProjectCard({super.key, required this.data, this.onTap});

  final PublicDemoProjectCardData data;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoCardMetrics.projectMaxHeight,
        ),
      ),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('public-demo-project-card-${data.projectId}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        data.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      data.rateBand,
                      style: const TextStyle(
                        fontSize: PublicDemoFrameMetrics.numberFont,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${data.clientLine}・${data.headcount}名',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: PublicDemoFrameMetrics.bodyFont,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      // 必須スキルは1行。収まらない分は切って高さを守る。
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const NeverScrollableScrollPhysics(),
                        child: Row(
                          children: [
                            for (final skill in data.skills) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.secondaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  skill,
                                  style: const TextStyle(
                                    fontSize: PublicDemoFrameMetrics.bodyFont,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),

                    Text(
                      '相性 ${data.fitSymbol}',
                      key: Key('public-demo-project-fit-${data.projectId}'),
                      style: const TextStyle(
                        fontSize: PublicDemoFrameMetrics.numberFont,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  data.staffLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: PublicDemoFrameMetrics.bodyFont,
                    color: data.staffable
                        ? PublicDemoFrameColors.positive
                        : PublicDemoFrameColors.danger,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 営業の3段（内部9段階はそのまま）
// ---------------------------------------------------------------------------

enum PublicDemoSalesPhase {
  proposing('提案中'),
  interviewing('面談'),
  awaiting('結果待ち');

  const PublicDemoSalesPhase(this.label);
  final String label;

  /// Internal stage → displayed phase (null: not in the pipeline).
  static PublicDemoSalesPhase? ofEngineer(PublicDemoSalesStage stage) =>
      switch (stage) {
        PublicDemoSalesStage.skillSheet ||
        PublicDemoSalesStage.selling ||
        PublicDemoSalesStage.partnerInterviewFailed ||
        PublicDemoSalesStage.clientInterviewFailed => proposing,
        PublicDemoSalesStage.introduced ||
        PublicDemoSalesStage.partnerInterviewPassed => interviewing,
        PublicDemoSalesStage.clientInterviewPassed => awaiting,
        PublicDemoSalesStage.waiting || PublicDemoSalesStage.ordered => null,
      };

  static PublicDemoSalesPhase? ofApplicant(PublicDemoApplicantStage stage) =>
      switch (stage) {
        PublicDemoApplicantStage.preEntrySkillSheet ||
        PublicDemoApplicantStage.preEntrySelling ||
        PublicDemoApplicantStage.preEntryPartnerFailed ||
        PublicDemoApplicantStage.preEntryClientFailed => proposing,
        PublicDemoApplicantStage.preEntryIntroduced ||
        PublicDemoApplicantStage.preEntryPartnerPassed => interviewing,
        PublicDemoApplicantStage.preEntryClientPassed => awaiting,
        _ => null,
      };

  /// Names in each phase this month.
  static Map<PublicDemoSalesPhase, List<String>> of(
    PublicDemoAggregate aggregate,
  ) {
    final result = {for (final phase in values) phase: <String>[]};
    for (final engineer in aggregate.workflow.engineers) {
      if (PublicDemoFrameDisplay.isWorking(aggregate, engineer.id)) continue;
      final phase = ofEngineer(engineer.stage);
      if (phase != null) result[phase]!.add(engineer.name);
    }
    final hiredIds = {for (final e in aggregate.workflow.engineers) e.id};
    for (final applicant in aggregate.workflow.applicants) {
      // 採用済みの人は社員側で数える（応募者側の段階は古いまま残る）。
      if (hiredIds.contains(applicant.id)) continue;
      final phase = ofApplicant(applicant.stage);
      if (phase != null) result[phase]!.add(applicant.name);
    }
    return result;
  }
}

class PublicDemoSalesPipeline extends StatelessWidget {
  const PublicDemoSalesPipeline({super.key, required this.phases});

  final Map<PublicDemoSalesPhase, List<String>> phases;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // 3段（提案中／面談／結果待ち）を横に並べる。縦に3行並べると、案件
    // カード4枚と合わせて中央580pxに収まらないため。
    return Row(
      key: const Key('public-demo-sales-pipeline'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final phase in PublicDemoSalesPhase.values) ...[
          if (phase != PublicDemoSalesPhase.values.first)
            const SizedBox(width: 6),
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: publicDemoScaledMaxHeight(
                  context,
                  PublicDemoCardMetrics.pipelineRowMaxHeight,
                ),
              ),
              child: Container(
                key: Key('public-demo-sales-phase-${phase.name}'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            phase.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${phases[phase]!.length}',
                          style: const TextStyle(
                            fontSize: PublicDemoFrameMetrics.numberFont,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      phases[phase]!.isEmpty ? '－' : phases[phase]!.join('・'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

const Map<String, String> _domainLabels = {
  'database': 'DB',
  'network': 'ネットワーク',
  'infrastructure': 'インフラ',
  'frontend': 'フロントエンド',
  'backend': 'バックエンド',
  'leader': 'リーダー',
  'manager': 'マネジメント',
};
