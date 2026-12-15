import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/models/fit_result.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_client_persona.dart';
import '../../../game/public_demo/public_demo_matching_fit.dart';
import '../../../game/public_demo/public_demo_project_generator.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import '../../widgets/labels.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_home_view.dart' show PublicDemoClientColors;
import 'public_demo_sales_decisions.dart' show PublicDemoSalesDecisions;

/// 第3.5段階（見た目はモックv3）: 社員カード・候補者カード・案件カード・
/// 営業のパイプライン。顔と色が主役で、文字は1行まで。
class PublicDemoCardMetrics {
  const PublicDemoCardMetrics._();

  static const double employeeMaxHeight = 72;
  static const double employeeTileMaxHeight = 62;
  static const double candidateMaxHeight = 70;
  static const double projectMaxHeight = 90;
  static const double pipelineMaxHeight = 70;

  /// 社員タブに並べる候補者カードの上限（残りは「ほかN名」）.
  static const int candidateLimit = 2;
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
    required this.ring,
  });

  final String engineerId;
  final String name;
  final bool working;

  /// 単価（稼働中だけ）.
  final int? rate;
  final int laborCost;
  final int satisfaction;
  final PublicDemoMoodLevel mood;

  /// 「Java業務改修」/「待機中」/「受注・稼働待ち」.
  final String place;
  final PublicDemoFaceRing ring;

  int get grossProfit => (rate ?? 0) - laborCost;

  static List<PublicDemoEmployeeCardData> ofAll(PublicDemoAggregate aggregate) {
    final workflow = aggregate.workflow;
    final satisfaction = aggregate.satisfactionByEngineerId;
    final faces = {
      for (final f in PublicDemoFrameDisplay.facesOf(aggregate))
        f.engineerId: f,
    };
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
            final face = faces[engineer.id];
            final sat = satisfaction[engineer.id]!;
            final mood =
                face?.mood ??
                PublicDemoMoodLevel.of(
                  satisfaction: sat,
                  warned: aggregate.management.warningMonths.containsKey(
                    engineer.id,
                  ),
                );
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
              mood: mood,
              ring: face?.ring ?? PublicDemoFaceRing.waiting,
              place: working && assignment != null
                  ? assignment.projectName
                  : face?.state == PublicDemoFaceState.pending
                  ? '受注・稼働待ち'
                  : '待機中',
            );
          }(),
    ];
  }
}

Color _moodColor(PublicDemoMoodLevel mood) => switch (mood) {
  PublicDemoMoodLevel.stable => PublicDemoFacePalette.working,
  PublicDemoMoodLevel.watch => const Color(0xFFEF6C00),
  PublicDemoMoodLevel.danger => PublicDemoFacePalette.danger,
};

/// 社員1人のカード。[compact] は2列・3列で並べる小さいタイル.
class PublicDemoEmployeeCard extends StatelessWidget {
  const PublicDemoEmployeeCard({
    super.key,
    required this.data,
    this.onTap,
    this.compact = false,
  });

  final PublicDemoEmployeeCardData data;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final earning = data.working && data.rate != null;
    final money = earning ? data.grossProfit : -data.laborCost;
    final moneyColor = money >= 0
        ? PublicDemoFacePalette.working
        : PublicDemoFacePalette.danger;
    final moneyText = Text(
      publicDemoManYen(money, signed: true),
      key: earning
          ? Key('public-demo-employee-gross-${data.engineerId}')
          : Key('public-demo-employee-waiting-${data.engineerId}'),
      maxLines: 1,
      style: TextStyle(
        fontSize: compact ? 16 : 20,
        fontWeight: FontWeight.w800,
        color: moneyColor,
      ),
    );
    final moodLabel = Text(
      data.mood.label,
      key: Key(
        'public-demo-employee-mood-${data.engineerId}-${data.mood.name}',
      ),
      style: TextStyle(fontSize: 10, color: _moodColor(data.mood)),
    );
    final face = PublicDemoFace(
      personId: data.engineerId,
      mouth: data.mood.mouth,
      ring: data.ring,
      size: compact ? 40 : 50,
      showMoodBand: true,
      semanticLabel: '${data.name}（${data.mood.label}）',
    );
    final body = compact
        ? Row(
            children: [
              face,
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      data.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: moneyText,
                    ),
                  ],
                ),
              ),
            ],
          )
        : Row(
            children: [
              face,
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
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(child: moodLabel),
                      ],
                    ),
                    Text(
                      data.place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 96),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      moneyText,
                      Text(
                        earning ? '粗利/月' : '待機/月',
                        style: TextStyle(
                          fontSize: 10,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
    final danger = data.mood == PublicDemoMoodLevel.danger;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          compact
              ? PublicDemoCardMetrics.employeeTileMaxHeight
              : PublicDemoCardMetrics.employeeMaxHeight,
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
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 6 : 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: danger
                    ? PublicDemoFacePalette.danger
                    : scheme.outlineVariant,
                width: danger ? 2 : 1,
              ),
            ),
            child: compact
                ? Stack(
                    children: [
                      body,
                      Positioned(right: 0, top: 0, child: moodLabel),
                    ],
                  )
                : body,
          ),
        ),
      ),
    );
  }
}

/// プレイ検証の指摘6: 社員タブの下の空き（空白帯）に出す「今月の人件費」.
/// 大きな数字は人件費の合計、内訳は稼働中の粗利と待機中の人件費.
class PublicDemoPeopleCostPanel extends StatelessWidget {
  const PublicDemoPeopleCostPanel({super.key, required this.employees});

  final List<PublicDemoEmployeeCardData> employees;

  static const double minHeight = 70;

  @override
  Widget build(BuildContext context) => PublicDemoNoIntrinsicHeight(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
        // 見出しと3つの数字（文字の大きさ設定に合わせて見積もる）.
        final headerHeight = 104.0 * textScale;
        if (constraints.maxHeight < headerHeight || employees.isEmpty) {
          return const SizedBox.shrink();
        }
        final scheme = Theme.of(context).colorScheme;
        var labor = 0, waitingLabor = 0, gross = 0;
        for (final e in employees) {
          labor += e.laborCost;
          if (e.working && e.rate != null) {
            gross += e.grossProfit;
          } else {
            waitingLabor += e.laborCost;
          }
        }
        Widget figure(String label, String value, Color color, Key key) =>
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value,
                      key: key,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            );
        // 1人ずつの人件費の棒（緑＝稼働中、灰＝待機中）. 入る行数だけ出す.
        final rowHeight = math.max(26.0, 18.0 * textScale);
        final rows = ((constraints.maxHeight - headerHeight) / rowHeight)
            .floor()
            .clamp(0, employees.length);
        final sorted = [...employees]
          ..sort((a, b) => b.laborCost.compareTo(a.laborCost));
        final maxCost = sorted.isEmpty
            ? 1
            : math.max(1, sorted.first.laborCost);
        Widget personBar(PublicDemoEmployeeCardData e) => SizedBox(
          height: rowHeight,
          child: Row(
            key: Key('public-demo-people-cost-row-${e.engineerId}'),
            children: [
              PublicDemoFace(
                personId: e.engineerId,
                mouth: e.mood.mouth,
                ring: e.ring,
                size: 22,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, bar) => Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: bar.maxWidth * e.laborCost / maxCost,
                      height: 10,
                      decoration: BoxDecoration(
                        color: e.working
                            ? PublicDemoFacePalette.working
                            : PublicDemoFacePalette.waiting,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 52,
                child: Text(
                  publicDemoManYen(e.laborCost),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        );
        return Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 6),
            child: Container(
              key: const Key('public-demo-people-cost'),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '今月の人件費（月）',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      figure(
                        '合計',
                        publicDemoManYen(labor),
                        scheme.onSurface,
                        const Key('public-demo-people-cost-total'),
                      ),
                      figure(
                        '稼働の粗利',
                        publicDemoManYen(gross, signed: true),
                        gross >= 0
                            ? PublicDemoFacePalette.working
                            : PublicDemoFacePalette.danger,
                        const Key('public-demo-people-cost-gross'),
                      ),
                      figure(
                        '待機の人件費',
                        publicDemoManYen(-waitingLabor),
                        waitingLabor > 0
                            ? PublicDemoFacePalette.danger
                            : scheme.outline,
                        const Key('public-demo-people-cost-waiting'),
                      ),
                    ],
                  ),
                  if (rows > 0) ...[
                    const SizedBox(height: 4),
                    for (final e in sorted.take(rows)) personBar(e),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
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
    required this.stage,
  });

  final String applicantId;
  final String name;
  final int salary;
  final String rateBand;
  final PublicDemoApplicantStage stage;

  static const stages = {
    PublicDemoApplicantStage.applied,
    PublicDemoApplicantStage.resumeReviewed,
    PublicDemoApplicantStage.interviewed,
  };

  bool get interviewed => stage == PublicDemoApplicantStage.interviewed;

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
  ) {
    final hired = {for (final e in aggregate.workflow.engineers) e.id};
    return [
      for (final applicant in aggregate.workflow.applicants)
        if (stages.contains(applicant.stage) && !hired.contains(applicant.id))
          PublicDemoCandidateCardData(
            applicantId: applicant.id,
            name: applicant.name,
            salary: applicant.requestedMonthlySalary,
            rateBand: rateBandFor(applicant.experienceMonths),
            stage: applicant.stage,
          ),
    ];
  }
}

class PublicDemoCandidateCard extends StatelessWidget {
  const PublicDemoCandidateCard({
    super.key,
    required this.data,
    required this.onDecide,
  });

  final PublicDemoCandidateCardData data;

  /// 判断シート（面接する／採用する）を開く。null は行動切れ.
  final VoidCallback? onDecide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoCardMetrics.candidateMaxHeight,
        ),
      ),
      child: Container(
        key: Key('public-demo-candidate-card-${data.applicantId}'),
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: PublicDemoFacePalette.pending, width: 1.5),
        ),
        child: Row(
          children: [
            PublicDemoFace(
              personId: data.applicantId,
              ring: PublicDemoFaceRing.pending,
              size: 40,
              semanticLabel: '候補者 ${data.name}',
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    data.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '希望',
                          style: TextStyle(
                            fontSize: 10,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        TextSpan(
                          text: _man(data.salary),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 40,
              child: FilledButton(
                key: Key('public-demo-candidate-interview-${data.applicantId}'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: onDecide,
                child: Text(
                  data.interviewed ? '採用を決める' : '面接する',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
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
    required this.clientId,
    required this.title,
    required this.contact,
    required this.rateBand,
    required this.fitSymbol,
    required this.staffIds,
    required this.staffable,
    required this.gap,
    this.staffMouths = const {},
  });

  /// 出せる人の満足度（顔の口と色帯）.
  final Map<String, PublicDemoMouth> staffMouths;

  final String projectId;
  final String clientId;
  final String title;

  /// 客先担当（「藤原 沙織」）.
  final String contact;
  final String rateBand;

  /// ◎ / ○ / △（出せる人の中で一番合う人）.
  final String fitSymbol;

  /// 出せる人の id（顔で出す）.
  final List<String> staffIds;
  final bool staffable;

  /// 不足条件（出せない案件だけ）.
  final String? gap;

  Color get clientColor => PublicDemoClientColors.of(clientId);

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
          '${languageLabels[item.language] ?? item.language?.name ?? '言語'}経験',
        FitDimension.experience =>
          '経験${(c.requiredExperienceMonths / 12).ceil()}年',
        _ => '${_domainLabels[item.techDomain?.name] ?? '技術'}の力',
      };

  static List<PublicDemoProjectCardData> ofMonth(
    PublicDemoAggregate aggregate,
  ) {
    final state = aggregate.state;
    // 出せる人＝待機中で、まだどこにも提案していない人.
    final idle = {
      for (final e in PublicDemoSalesDecisions.idleEngineers(aggregate)) e.id,
    };
    final engineers = [
      for (final e in aggregate.availableEngineersForMatching)
        if (idle.contains(e.id)) e,
    ];
    final mouths = {
      for (final f in PublicDemoFrameDisplay.facesOf(aggregate))
        f.engineerId: f.mood.mouth,
    };
    return [
      for (final candidate in aggregate.projectCandidatesForMonth(state.month))
        () {
          final fits = <(String, PublicDemoEngineerProjectFit)>[
            for (final engineer in engineers)
              if (state.runtimeForOrNull(engineer.id) case final runtime?)
                (
                  engineer.id,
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
          return PublicDemoProjectCardData(
            projectId: candidate.id,
            clientId: candidate.client.id,
            title: candidate.title,
            contact: persona?.contactName ?? candidate.clientName,
            rateBand: rateBandFor(candidate.monthlyRate),
            fitSymbol: best == null ? '－' : _fitSymbol(best.$2.prospect),
            staffable: able.isNotEmpty,
            staffIds: [for (final fit in able.take(3)) fit.$1],
            staffMouths: {
              for (final fit in able.take(3))
                if (mouths[fit.$1] case final mouth?) fit.$1: mouth,
            },
            gap: able.isNotEmpty
                ? null
                : engineers.isEmpty
                ? '今出せる人なし'
                : gaps.isEmpty
                ? '経験と言語'
                : gaps.first,
          );
        }(),
    ];
  }
}

class PublicDemoProjectCard extends StatelessWidget {
  const PublicDemoProjectCard({
    super.key,
    required this.data,
    this.onTap,
    this.highlighted = false,
  });

  final PublicDemoProjectCardData data;
  final VoidCallback? onTap;

  /// ホームの「次にやること」から来た案件（橙の縁）.
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const orange = Color(0xFFEF6C00);
    final fitColor = switch (data.fitSymbol) {
      '◎' => PublicDemoFacePalette.working,
      '○' => orange,
      _ => PublicDemoFacePalette.danger,
    };
    Widget chip(String text, {Color? color, Key? key}) => Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: color ?? scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: color == null ? FontWeight.w400 : FontWeight.w700,
          color: color == null ? null : Colors.white,
        ),
      ),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoCardMetrics.projectMaxHeight,
        ),
      ),
      // 押すと判断シートが開くのでボタンとして読み上げる。ホームの
      // 「次にやること」から来た案件は「おすすめの案件」と先に読む.
      child: Semantics(
        button: true,
        label: highlighted ? 'おすすめの案件' : null,
        child: Material(
          color: highlighted ? const Color(0xFFFFF3E0) : scheme.surface,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('public-demo-project-card-${data.projectId}'),
            onTap: onTap,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: highlighted ? orange : scheme.outlineVariant,
                  width: highlighted ? 3 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    key: Key('public-demo-project-color-${data.projectId}'),
                    width: 8,
                    color: data.clientColor,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 5, 4, 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            data.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              data.rateBand,
                              key: Key(
                                'public-demo-project-rate-${data.projectId}',
                              ),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: data.clientColor,
                                height: 1.2,
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              if (data.staffable)
                                for (final id in data.staffIds)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 3),
                                    child: PublicDemoFace(
                                      key: Key(
                                        'public-demo-project-staff-${data.projectId}-$id',
                                      ),
                                      personId: id,
                                      ring: PublicDemoFaceRing.waiting,
                                      mouth:
                                          data.staffMouths[id] ??
                                          PublicDemoMouth.smile,
                                      // プレイ検証の指摘6: 顔を大きく、満足度の帯を付ける.
                                      size: 26,
                                      showMoodBand: true,
                                    ),
                                  )
                              else
                                chip(
                                  '不足あり',
                                  color: PublicDemoFacePalette.danger,
                                  key: Key(
                                    'public-demo-project-short-${data.projectId}',
                                  ),
                                ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: chip(
                                  data.staffable ? data.contact : data.gap!,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Center(
                      child: Text(
                        data.fitSymbol,
                        key: Key('public-demo-project-fit-${data.projectId}'),
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: fitColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 営業のパイプライン（提案中 › 面談 › 結果待ち）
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
        PublicDemoSalesStage.introduced => proposing,
        PublicDemoSalesStage.partnerInterviewPassed => interviewing,
        PublicDemoSalesStage.clientInterviewPassed ||
        PublicDemoSalesStage.ordered => awaiting,
        _ => null,
      };

  static PublicDemoSalesPhase? ofApplicant(PublicDemoApplicantStage stage) =>
      switch (stage) {
        PublicDemoApplicantStage.preEntryIntroduced => proposing,
        PublicDemoApplicantStage.preEntryPartnerPassed => interviewing,
        PublicDemoApplicantStage.preEntryClientPassed ||
        PublicDemoApplicantStage.juneOrdered => awaiting,
        _ => null,
      };

  /// People (id, name) in each phase this month.
  static Map<PublicDemoSalesPhase, List<(String, String)>> of(
    PublicDemoAggregate aggregate,
  ) {
    final result = {for (final phase in values) phase: <(String, String)>[]};
    for (final engineer in aggregate.workflow.engineers) {
      if (PublicDemoFrameDisplay.isWorking(aggregate, engineer.id)) continue;
      if (PublicDemoFrameDisplay.isReleased(aggregate, engineer.id)) continue;
      final phase = ofEngineer(engineer.stage);
      if (phase != null) result[phase]!.add((engineer.id, engineer.name));
    }
    final hiredIds = {for (final e in aggregate.workflow.engineers) e.id};
    for (final applicant in aggregate.workflow.applicants) {
      // 採用済みの人は社員側で数える（応募者側の段階は古いまま残る）。
      if (hiredIds.contains(applicant.id)) continue;
      final phase = ofApplicant(applicant.stage);
      if (phase != null) result[phase]!.add((applicant.id, applicant.name));
    }
    return result;
  }
}

class PublicDemoSalesPipeline extends StatelessWidget {
  const PublicDemoSalesPipeline({super.key, required this.phases});

  final Map<PublicDemoSalesPhase, List<(String, String)>> phases;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: publicDemoScaledMaxHeight(
        context,
        PublicDemoCardMetrics.pipelineMaxHeight,
      ),
      child: Row(
        key: const Key('public-demo-sales-pipeline'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final phase in PublicDemoSalesPhase.values) ...[
            if (phase != PublicDemoSalesPhase.values.first)
              Icon(Icons.chevron_right, size: 22, color: scheme.outline),
            Expanded(child: _box(context, phase)),
          ],
        ],
      ),
    );
  }

  Widget _box(BuildContext context, PublicDemoSalesPhase phase) {
    final scheme = Theme.of(context).colorScheme;
    final people = phases[phase]!;
    final shown = people.length > 3 ? people.take(2) : people;
    return Container(
      key: Key('public-demo-sales-phase-${phase.name}'),
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      decoration: BoxDecoration(
        color: people.isEmpty
            ? scheme.surfaceContainerLow
            : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phase.label,
            maxLines: 1,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: people.isEmpty
                ? Center(
                    child: Text('－', style: TextStyle(color: scheme.outline)),
                  )
                : Row(
                    children: [
                      for (final person in shown)
                        Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: PublicDemoFace(
                            key: Key(
                              'public-demo-sales-phase-${phase.name}-${person.$1}',
                            ),
                            personId: person.$1,
                            ring: PublicDemoFaceRing.pending,
                            size: 28,
                            semanticLabel: '${person.$2}（${phase.label}）',
                          ),
                        ),
                      if (people.length > 3)
                        Text(
                          '+${people.length - 2}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// 次アクションのオレンジの帯1本.
class PublicDemoNextActionBand extends StatelessWidget {
  const PublicDemoNextActionBand({
    super.key,
    required this.title,
    required this.onTap,
    this.personId,
  });

  final String title;
  final String? personId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFEF6C00),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      key: const Key('public-demo-sales-next-action'),
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            const SizedBox(width: 8),
            if (personId case final id?)
              PublicDemoFace(
                personId: id,
                ring: PublicDemoFaceRing.pending,
                size: 28,
              )
            else
              const Icon(Icons.bolt, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                key: const Key('public-demo-sales-next-action-title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.white),
            const SizedBox(width: 4),
          ],
        ),
      ),
    ),
  );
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
