import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_project_generator.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_decisions.dart';
import 'public_demo_sales_decisions.dart';

/// 序盤の強制イベント（Owner決定 2026-12-19）: 最初の2人の提案と面談.
///
/// 4月の開始直後に「佐藤健をどちらの案件へ提案しますか？」が出て、案件を
/// 選ぶとそのまま面談の判断（同席するかどうかだけ）へ進む。2人目の提案・
/// 面談も同じ扱いで、3人目以降は今までどおり任意（ホームや営業タブから）.
/// 序盤は「選ぶ→進む」の繰り返しになる.
///
/// 新しいセーブ項目は持たない。「その人が提案されたことがあるか」は既存の
/// 記録（段階・最後の面談の点・案件の提案・稼働の履歴）から導くので、
/// 既存のセーブもそのまま読め、途中の人は途中から続く。ドメイン・経済は
/// 変えず、既存の提案・面談のコマンドを同じ順で呼ぶだけ.
class PublicDemoForcedSales {
  const PublicDemoForcedSales._();

  /// 強制にする提案・面談の人数（初回扱いの人数）.
  static const int forcedCount = 2;

  /// 強制の提案で見せる案件の数（「どちらの案件へ」）.
  static const int projectChoices = 2;

  /// [engineer] が、これまでに案件へ提案されたことがあるか.
  static bool hasBeenProposed(
    PublicDemoAggregate aggregate,
    PublicDemoEngineerSales engineer,
  ) {
    switch (engineer.stage) {
      case PublicDemoSalesStage.waiting:
      case PublicDemoSalesStage.skillSheet:
      case PublicDemoSalesStage.selling:
        break;
      case PublicDemoSalesStage.introduced:
      case PublicDemoSalesStage.partnerInterviewFailed:
      case PublicDemoSalesStage.partnerInterviewPassed:
      case PublicDemoSalesStage.clientInterviewFailed:
      case PublicDemoSalesStage.clientInterviewPassed:
      case PublicDemoSalesStage.ordered:
        return true;
    }
    return engineer.lastInterviewScore != null ||
        engineer.hasGenuineInterviewRecord ||
        aggregate.matchingProposalFor(engineer.id) != null ||
        aggregate.workflow.assignments.any((a) => a.engineerId == engineer.id);
  }

  /// これまでに提案された人の数.
  static int proposedCount(PublicDemoAggregate aggregate) => aggregate
      .workflow
      .engineers
      .where((e) => hasBeenProposed(aggregate, e))
      .length;

  /// 強制の提案: 初めて提案される人と、その人が出せる案件（相性順に最大2件）.
  /// 今は強制の場面でなければ null.
  static ({String engineerId, List<PublicDemoProjectCandidate> projects})?
  nextProposal(PublicDemoAggregate aggregate) {
    if (aggregate.state.fiscalYearCompleted) return null;
    if (proposedCount(aggregate) >= forcedCount) return null;
    for (final engineer in PublicDemoSalesDecisions.idleEngineers(aggregate)) {
      if (hasBeenProposed(aggregate, engineer)) continue;
      if (!aggregate.canProposeEngineer(engineer.id)) continue;
      final projects = candidateProjects(aggregate, engineer.id);
      if (projects.isEmpty) continue;
      return (engineerId: engineer.id, projects: projects);
    }
    return null;
  }

  /// [engineerId] が今月出せる案件を、見込み×単価の高い順に最大2件.
  static List<PublicDemoProjectCandidate> candidateProjects(
    PublicDemoAggregate aggregate,
    String engineerId, {
    int limit = projectChoices,
  }) {
    final candidates = [
      for (final candidate in aggregate.projectCandidatesForMonth(
        aggregate.state.month,
      ))
        if (aggregate.proposalBlockReason(engineerId, candidate.id) == null)
          candidate,
    ];
    int value(PublicDemoProjectCandidate candidate) =>
        (aggregate.offerFitFor(engineerId, candidate.id)?.chance ?? 50) *
        candidate.monthlyRate;
    candidates.sort((a, b) => value(b).compareTo(value(a)));
    return candidates.take(limit).toList();
  }

  /// 強制の面談: 提案が決まって、上位会社面談を待っている初回扱いの人の判断.
  /// 今は強制の場面でなければ null.
  static PublicDemoPendingDecision? nextInterview(
    PublicDemoAggregate aggregate,
  ) {
    if (aggregate.state.fiscalYearCompleted) return null;
    for (final engineer in aggregate.workflow.engineers) {
      // 上位面談に合格したまま閉じた人は、結果連絡から再開する.
      if (engineer.stage != PublicDemoSalesStage.introduced &&
          engineer.stage != PublicDemoSalesStage.partnerInterviewPassed) {
        continue;
      }
      final others = aggregate.workflow.engineers.where(
        (e) => e.id != engineer.id && hasBeenInterviewed(e),
      );
      if (others.length >= forcedCount) continue;
      final decision = PublicDemoSalesDecisions.attendDecisionFor(
        aggregate,
        engineer.id,
      );
      if (decision != null) return decision;
    }
    return null;
  }

  /// 面談まで進んだ（結果が出た）ことがある人.
  static bool hasBeenInterviewed(PublicDemoEngineerSales engineer) =>
      engineer.lastInterviewScore != null ||
      engineer.hasGenuineInterviewRecord ||
      switch (engineer.stage) {
        PublicDemoSalesStage.partnerInterviewFailed ||
        PublicDemoSalesStage.partnerInterviewPassed ||
        PublicDemoSalesStage.clientInterviewFailed ||
        PublicDemoSalesStage.clientInterviewPassed ||
        PublicDemoSalesStage.ordered => true,
        _ => false,
      };

  /// 「佐藤健をどちらの案件へ提案しますか？」の判断シート.
  /// 選択肢は案件だけ（見送りはない）。選んだら、そのまま面談へ進む.
  static PublicDemoDecisionSpec proposalSpec(
    PublicDemoAggregate aggregate, {
    required String engineerId,
    required List<PublicDemoProjectCandidate> projects,
    String? situation,
  }) {
    // Owner指定の文言は「佐藤健をどちらの案件へ…」（姓名の間の空白なし）.
    final name = PublicDemoSalesDecisions.nameOf(
      aggregate,
      engineerId,
    ).replaceAll(RegExp(r'[ \u3000]'), '');
    final nth = proposedCount(aggregate) + 1;
    return PublicDemoDecisionSpec(
      id: 'forced-propose-$engineerId',
      tall: true,
      title: projects.length > 2
          ? '$nameをどの案件へ提案しますか？'
          : '$nameをどちらの案件へ提案しますか？',
      situation:
          situation ??
          (nth == 1
              ? '最初の提案です。案件を選ぶと、そのまま面談へ進みます'
              : '$nth人目の提案です。案件を選ぶと、そのまま面談へ進みます'),
      hiyoriOpinion: PublicDemoSalesDecisions.proposalProjectsOpinion([
        for (final p in projects) aggregate.offerFitFor(engineerId, p.id),
      ], whenReachable: '経験が条件に届く案件を選びましょう。'),
      salesOpinion: '単価の高い案件で勝負しましょう。',
      salesVoiceName: PublicDemoDecisions.salesVoiceNameFor(aggregate),
      options: [
        for (final project in projects)
          () {
            final fit = aggregate.offerFitFor(engineerId, project.id);
            return PublicDemoDecisionOption(
              id: 'propose:${project.id}',
              label: project.title,
              cost: '提案は無料',
              outcome: PublicDemoSalesDecisions.clientLine(aggregate, project),
              slotNote: PublicDemoSalesDecisions.seatNote(
                aggregate,
                project.id,
                excluding: engineerId,
              ),
              peopleLine: PublicDemoSalesDecisions.peopleLine(
                aggregate,
                project.id,
                name: PublicDemoSalesDecisions.nameOf(aggregate, engineerId),
                excluding: engineerId,
              ),
              chance: fit == null
                  ? null
                  : PublicDemoSalesDecisions.chanceOfOffer(fit),
              chanceNote: fit == null
                  ? null
                  : PublicDemoSalesDecisions.matchMargin(fit),
              chanceReason: fit?.proposalLine,
              ifDeclined: '',
              personId: engineerId,
              warning: PublicDemoSalesDecisions.deficitWarningFor(
                aggregate,
                engineerId,
                project.id,
              ),
            );
          }(),
      ],
    );
  }

  /// 強制の面談の判断シート: 同席するか、本人だけで受けるかだけを選ぶ
  /// （取り下げはない）.
  static PublicDemoDecisionSpec interviewSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final spec = PublicDemoSalesDecisions.specFor(aggregate, decision)!;
    return spec.withOptions([
      for (final option in spec.options)
        if (option.id == 'attend' || option.id == 'alone') option.forced(),
    ]);
  }
}
