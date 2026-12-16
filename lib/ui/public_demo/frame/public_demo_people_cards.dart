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
import 'public_demo_sales_decisions.dart'
    show PublicDemoProjectBands, PublicDemoSalesDecisions;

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

/// Owner決定 2026-12-16: 社員カードの「入社何年目・エンジニア歴何年目」、
/// 候補者カードの「エンジニア歴」.
class PublicDemoExperienceLabel {
  const PublicDemoExperienceLabel._();

  /// 公開版は会社の1年目（4月〜3月）だけを遊ぶので、社員はみな入社1年目.
  /// 入社した月から数えて12か月ごとに1年増える.
  static int joinYear({required int joinedMonthIndex, required int monthIndex}) {
    final months = monthIndex - joinedMonthIndex;
    return (months < 0 ? 0 : months) ~/ 12 + 1;
  }

  /// 「エンジニア歴3年目」。経験0か月は「エンジニア歴なし（未経験）」.
  static String engineerYears(int experienceMonths) => experienceMonths <= 0
      ? 'エンジニア歴なし（未経験）'
      : 'エンジニア歴${experienceMonths ~/ 12 + 1}年目';

  /// 「入社1年目・エンジニア歴3年目」.
  static String employee({required int joinYear, required int experienceMonths}) =>
      '入社$joinYear年目・${engineerYears(experienceMonths)}';
}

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
    this.experience = '',
  });

  final String engineerId;
  final String name;
  final bool working;

  /// 単価（稼働中だけ）.
  final int? rate;
  final int laborCost;
  final int satisfaction;
  final PublicDemoMoodLevel mood;

  /// 「Java業務改修」/「待機中」/「参画決定・来月から稼働」.
  final String place;
  final PublicDemoFaceRing ring;

  /// 「入社1年目・エンジニア歴3年目」.
  final String experience;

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
            final runtime = aggregate.state.runtimeForOrNull(engineer.id);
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
              experience: PublicDemoExperienceLabel.employee(
                // 公開版は会社の1年目だけを遊ぶので、入社はみな1年目.
                joinYear: 1,
                experienceMonths: runtime?.totalItExperienceMonths ?? 0,
              ),
              place: working && assignment != null
                  ? assignment.projectName
                  : face?.state == PublicDemoFaceState.pending
                  ? '参画決定・来月から稼働'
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
              // 経験の行を足しても小さいタイルの高さに収める（はみ出す分だけ
              // 名前・金額・経験の3行をまとめて縮める）.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: constraints.maxWidth,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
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
                          if (data.experience.isNotEmpty)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                data.experience,
                                key: Key(
                                  'public-demo-employee-experience-${data.engineerId}',
                                ),
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 9,
                                  height: 1.1,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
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
                    if (data.experience.isNotEmpty)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          data.experience,
                          key: Key(
                            'public-demo-employee-experience-${data.engineerId}',
                          ),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.1,
                            color: scheme.onSurfaceVariant,
                          ),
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
              child: Padding(
                // 隣の数字とくっつかないように右に少し空ける.
                padding: const EdgeInsets.only(right: 6),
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
    this.experience = '',
  });

  final String applicantId;
  final String name;
  final int salary;
  final String rateBand;

  /// 「エンジニア歴3年目」（Owner決定 2026-12-16）.
  final String experience;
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
            experience: PublicDemoExperienceLabel.engineerYears(
              applicant.experienceMonths,
            ),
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
                      if (data.experience.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              data.experience,
                              key: Key(
                                'public-demo-candidate-experience-${data.applicantId}',
                              ),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  // 「希望37万円」の円まで必ず見せる（はみ出すときは縮める）.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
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
                            text: '${_man(data.salary)}円',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                    ),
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
    this.clientName = '',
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

  /// 客先の会社名（同じ案件名が並ぶときの見分け）.
  final String clientName;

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
        _ => '${_domainLabels[item.techDomain?.name] ?? '技術'}の技術力',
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
            clientName: candidate.clientName,
            contact: persona?.contactName ?? candidate.clientName,
            rateBand: PublicDemoProjectBands.bandFor(candidate),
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

/// 公開版4〜9月検証: 案件カードの「相性」の記号の凡例（営業タブの見出しの右）.
/// 相性は客先面談の通りやすさ（いま出せる人のうち一番合う人で見る）.
class PublicDemoFitLegend extends StatelessWidget {
  const PublicDemoFitLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    TextSpan mark(String symbol, String word, Color color) => TextSpan(
      children: [
        TextSpan(
          text: symbol,
          style: TextStyle(fontWeight: FontWeight.w800, color: color),
        ),
        TextSpan(text: '$word '),
      ],
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: '相性＝面談の通りやすさ '),
            mark('◎', '高', PublicDemoFacePalette.working),
            mark('○', '中', const Color(0xFFEF6C00)),
            mark('△', '低', PublicDemoFacePalette.danger),
          ],
        ),
        key: const Key('public-demo-fit-legend'),
        maxLines: 1,
        style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
      ),
    );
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
                          // Owner実プレイ指摘: 同じ案件名が並んでも客先で見分ける.
                          // 客先名を省略しない（長いときは縮めて1行に収める）.
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text.rich(
                              TextSpan(
                                text: data.title,
                                children: [
                                  if (data.clientName.isNotEmpty)
                                    TextSpan(
                                      text: '  客先 ${data.clientName}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w400,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                              key: Key(
                                'public-demo-project-title-${data.projectId}',
                              ),
                              maxLines: 1,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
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
                                // 不足ありと条件を1つの赤いバッジにまとめる.
                                Flexible(
                                  child: chip(
                                    '不足：${data.gap ?? '条件'}',
                                    color: PublicDemoFacePalette.danger,
                                    key: Key(
                                      'public-demo-project-short-${data.projectId}',
                                    ),
                                  ),
                                ),
                              if (data.staffable) ...[
                                const SizedBox(width: 4),
                                Flexible(
                                  child: chip(
                                    '担当：${data.contact}',
                                    key: Key(
                                      'public-demo-project-contact-${data.projectId}',
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '相性',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          data.fitSymbol,
                          key: Key('public-demo-project-fit-${data.projectId}'),
                          style: TextStyle(
                            fontSize: 28,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            color: fitColor,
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
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 進行中の営業（人ごとの行: 提案中 › 客先面談 › 参画決定）
// ---------------------------------------------------------------------------

/// Owner実プレイ指摘: 上位会社面談と客先面談を分けて出し、受注が決まった人は
/// 「結果待ち」ではなく「参画決定」に進める.
enum PublicDemoSalesPhase {
  proposing('提案中', '次：上位会社面談'),
  clientInterview('客先面談', '上位会社面談は合格'),
  joined('参画決定', '来月から稼働'),

  /// プレイ検証の指摘10: 案件で働いている人も営業タブで参画中と分かるように
  /// 並べる（進行中が空の箱だけにならない）.
  working('参画中', '案件で稼働中');

  bool get isSelling => this != working;

  const PublicDemoSalesPhase(this.label, this.note);
  final String label;
  final String note;

  /// Internal stage → displayed phase (null: not in the pipeline).
  static PublicDemoSalesPhase? ofEngineer(PublicDemoSalesStage stage) =>
      switch (stage) {
        PublicDemoSalesStage.introduced => proposing,
        PublicDemoSalesStage.partnerInterviewPassed => clientInterview,
        PublicDemoSalesStage.clientInterviewPassed ||
        PublicDemoSalesStage.ordered => joined,
        _ => null,
      };

  static PublicDemoSalesPhase? ofApplicant(PublicDemoApplicantStage stage) =>
      switch (stage) {
        PublicDemoApplicantStage.preEntryIntroduced => proposing,
        PublicDemoApplicantStage.preEntryPartnerPassed => clientInterview,
        PublicDemoApplicantStage.preEntryClientPassed ||
        PublicDemoApplicantStage.juneOrdered => joined,
        _ => null,
      };

  /// 進行中の人ごとの行（同じ人・複数人の並行を1行ずつ）.
  static List<PublicDemoSalesRow> of(PublicDemoAggregate aggregate) {
    final rows = <PublicDemoSalesRow>[];
    final workingRows = <PublicDemoSalesRow>[];
    for (final engineer in aggregate.workflow.engineers) {
      if (PublicDemoFrameDisplay.isWorking(aggregate, engineer.id)) {
        final assignment = aggregate.workflow.assignments
            .where((a) => a.engineerId == engineer.id)
            .firstOrNull;
        workingRows.add(
          PublicDemoSalesRow(
            personId: engineer.id,
            name: engineer.name,
            phase: working,
            projectTitle: assignment?.projectName,
          ),
        );
        continue;
      }
      if (PublicDemoFrameDisplay.isReleased(aggregate, engineer.id)) continue;
      final phase = ofEngineer(engineer.stage);
      if (phase == null) continue;
      final proposal = aggregate.matchingProposalFor(engineer.id);
      final project = proposal == null
          ? null
          : PublicDemoSalesDecisions.projectById(aggregate, proposal.projectId);
      final assignment = aggregate.workflow.assignments
          .where((a) => a.engineerId == engineer.id)
          .firstOrNull;
      rows.add(
        PublicDemoSalesRow(
          personId: engineer.id,
          name: engineer.name,
          phase: phase,
          projectTitle: project?.title ?? assignment?.projectName,
          clientName: project?.clientName,
        ),
      );
    }
    final hiredIds = {for (final e in aggregate.workflow.engineers) e.id};
    for (final applicant in aggregate.workflow.applicants) {
      // 採用済みの人は社員側で数える（応募者側の段階は古いまま残る）。
      if (hiredIds.contains(applicant.id)) continue;
      final phase = ofApplicant(applicant.stage);
      if (phase == null) continue;
      rows.add(
        PublicDemoSalesRow(
          personId: applicant.id,
          name: applicant.name,
          phase: phase,
          projectTitle: '入社前の営業',
        ),
      );
    }
    // 営業中の人を先に、参画中の人をあとに並べる.
    return [...rows, ...workingRows];
  }
}

class PublicDemoSalesRow {
  const PublicDemoSalesRow({
    required this.personId,
    required this.name,
    required this.phase,
    this.projectTitle,
    this.clientName,
  });

  final String personId;
  final String name;
  final PublicDemoSalesPhase phase;
  final String? projectTitle;
  final String? clientName;
}

class PublicDemoSalesPipeline extends StatelessWidget {
  const PublicDemoSalesPipeline({super.key, required this.rows});

  final List<PublicDemoSalesRow> rows;

  static const double rowHeight = 30;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxHeight = publicDemoScaledMaxHeight(
      context,
      PublicDemoCardMetrics.pipelineMaxHeight,
    );
    final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
    final perRow = rowHeight * textScale;
    final capacity = math.max(1, ((maxHeight - 8) / perRow).floor());
    // 参画中の人は1行にまとめる（営業中の行を押し出さない）.
    final selling = [
      for (final r in rows)
        if (r.phase.isSelling) r,
    ];
    final working = [
      for (final r in rows)
        if (!r.phase.isSelling) r,
    ];
    final sellingCapacity = math.max(
      1,
      capacity - (working.isEmpty || selling.isEmpty ? 0 : 1),
    );
    final shown = selling.take(sellingCapacity).toList();
    // 入りきらない営業は、最後の行の右に「ほかN件」と添える.
    final hidden = selling.length - shown.length;
    return Container(
      key: const Key('public-demo-sales-pipeline'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: rows.isEmpty
            ? scheme.surfaceContainerLow
            : const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: rows.isEmpty
          ? SizedBox(
              height: perRow,
              child: Center(
                child: Text(
                  '進行中の営業はありません。待機中の人を案件に提案すると並びます',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: scheme.outline),
                ),
              ),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (index, row) in shown.indexed)
                  _row(
                    context,
                    row,
                    perRow,
                    more: index == shown.length - 1 ? hidden : 0,
                  ),
                if (working.isNotEmpty) _workingRow(context, working, perRow),
              ],
            ),
    );
  }

  /// 参画中の人を1行にまとめる: 「参画中」チップ＋顔＋名前（多いときは人数）.
  Widget _workingRow(
    BuildContext context,
    List<PublicDemoSalesRow> working,
    double height,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final faces = working.take(4).toList();
    final names = working.length == 1
        ? '${working.single.name}　${working.single.projectTitle ?? PublicDemoSalesPhase.working.note}'
        : '${working.map((r) => r.name.split(RegExp(r'\s')).first).join('・')}　${working.length}人';
    return SizedBox(
      key: const Key('public-demo-sales-phase-working'),
      height: height,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: PublicDemoFacePalette.working,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '参画中',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 6),
          for (final row in faces)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: PublicDemoFace(
                key: Key('public-demo-sales-phase-working-${row.personId}'),
                personId: row.personId,
                ring: PublicDemoFaceRing.working,
                size: 22,
                semanticLabel: '${row.name}（参画中）',
              ),
            ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              names,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: scheme.onSurface),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    PublicDemoSalesRow row,
    double height, {
    int more = 0,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final color = switch (row.phase) {
      PublicDemoSalesPhase.proposing => const Color(0xFFEF6C00),
      PublicDemoSalesPhase.clientInterview => const Color(0xFF1565C0),
      PublicDemoSalesPhase.joined => const Color(0xFF00897B),
      PublicDemoSalesPhase.working => PublicDemoFacePalette.working,
    };
    final project = [
      if (row.projectTitle case final title?) title,
      if (row.clientName case final client?) '客先 $client',
    ].join('・');
    return SizedBox(
      key: Key('public-demo-sales-phase-${row.phase.name}-${row.personId}'),
      height: height,
      child: Row(
        children: [
          PublicDemoFace(
            personId: row.personId,
            ring: switch (row.phase) {
              PublicDemoSalesPhase.joined => PublicDemoFaceRing.pending,
              PublicDemoSalesPhase.working => PublicDemoFaceRing.working,
              _ => PublicDemoFaceRing.waiting,
            },
            size: 24,
            semanticLabel: '${row.name}（${row.phase.label}）',
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              row.phase.label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            // 客先名は省略しない. 入りきらないときは案件名を外し、それでも
            // 長ければ縮めて1行に収める.
            child: LayoutBuilder(
              builder: (context, constraints) {
                final style = TextStyle(fontSize: 12, color: scheme.onSurface);
                final short = [
                  row.name,
                  if (row.clientName case final client?)
                    '客先 $client'
                  else if (project.isEmpty)
                    row.phase.note
                  else
                    project,
                ].join('　');
                final full =
                    '${row.name}　${project.isEmpty ? row.phase.note : project}';
                final painter = TextPainter(
                  text: TextSpan(text: full, style: style),
                  maxLines: 1,
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout();
                final fits = painter.width <= constraints.maxWidth;
                painter.dispose();
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    fits ? full : short,
                    key: Key('public-demo-sales-row-text-${row.personId}'),
                    maxLines: 1,
                    style: style,
                  ),
                );
              },
            ),
          ),
          if (more > 0)
            Text(
              'ほか$more件',
              key: const Key('public-demo-sales-pipeline-more'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

/// Owner実プレイ指摘: 営業タブの次アクション. ホームの「次にやること」と同じ
/// 形（橙の縁・見出し・顔・ボタン）で、タブの一番上に固定する.
class PublicDemoNextActionBand extends StatelessWidget {
  const PublicDemoNextActionBand({
    super.key,
    required this.title,
    required this.onTap,
    this.personId,
    this.buttonLabel = '決める',
  });

  final String title;
  final String? personId;
  final String buttonLabel;
  final VoidCallback onTap;

  static const Color orange = Color(0xFFEF6C00);

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: orange, width: 2),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: const Key('public-demo-sales-next-action'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
        child: Row(
          children: [
            if (personId case final id?)
              PublicDemoFace(
                personId: id,
                ring: PublicDemoFaceRing.pending,
                size: 36,
              )
            else
              const Icon(Icons.bolt, color: orange, size: 32),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '次にやること',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: orange,
                    ),
                  ),
                  Text(
                    title,
                    key: const Key('public-demo-sales-next-action-title'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: orange,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  buttonLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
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
