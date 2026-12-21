import 'package:flutter/material.dart';

import '../../app/game_scope.dart';
import '../../domain/domain.dart';
import '../../game/game.dart';
import '../../presentation/engineers/engineer_detail_display_data.dart';
import '../theme.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/labels.dart';
import '../widgets/fit_badge.dart';
import '../widgets/fit_reason_sheet.dart';
import '../widgets/selection_stepper.dart';
import '../widgets/skill_chip.dart';
import '../widgets/status_chip.dart';
import '../projects/client_interview_screen.dart';
import '../projects/project_comparison_screen.dart';

/// Tech-skill tags for the 技術スキル header (Playable 0.4C.3 §3) — the same
/// levels the row-list below already shows, just scannable at a glance.
List<Widget> _techSkillChips(TechSkillLevels skills) {
  final chips = <Widget>[];
  void add(
    String label,
    int level, {
    IconData? icon,
    Color color = Colors.teal,
  }) {
    if (level >= 2) {
      chips.add(SkillChip('$label Lv.$level', icon: icon, color: color));
    }
  }

  add('Frontend', skills.frontend);
  add('Backend', skills.backend);
  add('DB', skills.database);
  add('Network', skills.network);
  add('Infrastructure', skills.infrastructure);
  add(
    'Leader',
    skills.leader,
    icon: Icons.star_outline,
    color: Colors.deepPurple,
  );
  add(
    'Manager',
    skills.manager,
    icon: Icons.star_outline,
    color: Colors.deepPurple,
  );
  return chips;
}

/// 社員詳細 (§19): salary, status, skills, personality, current project,
/// waiting weeks + cost, and (if assigned) the project rate / monthly
/// profit estimate.
class EngineerDetailScreen extends StatelessWidget {
  const EngineerDetailScreen({super.key, required this.engineerId});

  final String engineerId;

  @override
  Widget build(BuildContext context) {
    final controller = context.game;
    final state = controller.state;
    final display = EngineerDetailDisplayFactory.create(state, engineerId);
    if (display == null) {
      return const Scaffold(body: Center(child: Text('社員が見つかりません。')));
    }
    final engineer = display.summary.engineer;
    if (!state.foundingProgress.has(FoundingMilestone.inspectEmployee)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!controller.state.foundingProgress.has(
          FoundingMilestone.inspectEmployee,
        )) {
          controller.recordMilestone(FoundingMilestone.inspectEmployee);
        }
      });
    }
    if (ProgressionEngine.currentStage(state) == FoundingStage.welfare &&
        !state.foundingProgress.has(FoundingMilestone.welfareIntroSeen)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!controller.state.foundingProgress.has(
          FoundingMilestone.welfareIntroSeen,
        )) {
          controller.recordMilestone(FoundingMilestone.welfareIntroSeen);
        }
      });
    }
    final profile = engineer.profile;
    final workflowState = display.currentStatus.state;
    final assignment = display.currentAssignment?.assignment;
    final applications = state
        .applicationsForEngineer(engineerId)
        .where(
          (application) =>
              application.status == ApplicationStatus.active ||
              application.status == ApplicationStatus.offered,
        )
        .toList();
    final pendingOffers = state.offers
        .where(
          (offer) =>
              offer.employeeId == engineerId &&
              offer.status == OfferStatus.pending,
        )
        .toList();
    final waitingWeeks = state.waitingStreakFor(engineerId);
    final skillSheet = display.skillSheet.sheet;
    final interviewOffers = state.interviewOffers
        .where(
          (o) =>
              o.employeeId == engineerId &&
              o.status == InterviewOfferStatus.pending,
        )
        .toList();
    final guided = ProgressionEngine.guidedAction(state);
    final isGuideTarget =
        guided != null &&
        guided.targetType == TaskTargetType.employeeDetail &&
        guided.targetId == engineerId;

    return Scaffold(
      appBar: AppBar(title: Text(profile.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          if (guided != null) ...[
            _GuideBanner(
              action: guided,
              highlighted: isGuideTarget,
              // Only wired for the two cases that are genuine navigation
              // shortcuts (opening a modal / a different screen) — every
              // other guided sub-case already has its matching button
              // inline on this same screen (SkillSheet/sales-start card,
              // the InterviewOffer/Offer cards), so duplicating that
              // wiring here would risk drifting out of sync with
              // [ProgressionEngine.guidedAction]'s own sub-case logic.
              onCta: !isGuideTarget
                  ? null
                  : switch (guided.stage) {
                      FoundingStage.skillSheet when skillSheet != null =>
                        () => _editSkillSheet(context, engineer, skillSheet),
                      FoundingStage.clientInterview
                          when state
                                  .proposalForEngineer(engineerId)
                                  ?.currentStep ==
                              SelectionStep.clientInterview =>
                        () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ClientInterviewScreen(
                              applicationId: state
                                  .proposalForEngineer(engineerId)!
                                  .id,
                            ),
                          ),
                        ),
                      _ => null,
                    },
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  profile.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              EngineerStatusChip(state: workflowState),
            ],
          ),
          const SizedBox(height: 10),
          // "現在の状況" first, above skills/personality/history — a
          // first-time player needs one glance to know what this employee
          // is doing right now, not a scroll (Playable 0.4C.3 §27-32).
          _CurrentStatusCard(
            display: display.currentStatus,
            engineer: engineer,
          ),
          const SizedBox(height: 12),
          if (workflowState == EmployeeWorkflowState.waiting)
            _WaitingWarningBanner(
              weeks: waitingWeeks,
              monthlySalary: engineer.salary,
            ),
          _ConditionCard(engineer: engineer, state: state),
          const SizedBox(height: 12),
          if (assignment != null &&
              assignment.remainingWeeks <= 4 &&
              assignment.contractDecision == ContractDecision.undecided) ...[
            _ContractPreferenceHint(
              engineer: engineer,
              assignment: assignment,
              currentWeek: state.week,
            ),
            const SizedBox(height: 12),
          ],
          _SkillSheetSalesCard(
            engineer: engineer,
            display: display.skillSheet,
            workflowState: workflowState,
            unlockedClientCount: display.currentStatus.unlockedClientCount,
            onEdit: skillSheet == null
                ? null
                : () => _editSkillSheet(context, engineer, skillSheet),
            onStartSales: skillSheet == null
                ? null
                : () => _confirmSalesStart(context, engineer, skillSheet),
          ),
          if (display.currentAssignment != null) ...[
            const SizedBox(height: 12),
            _CurrentAssignmentCard(display: display.currentAssignment!),
            const SizedBox(height: 12),
          ],
          if (interviewOffers.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionCard(
              title: '面談依頼',
              children: [
                // Null-safe lookup, not `firstWhere` (Playable Phase 3A UX
                // review, P1-2 hardening): a project can legitimately leave
                // `openProjects` while an offer referencing it is still
                // pending in rare timing windows (fixed at the source in
                // GameEngine.advanceWeek's survivingOpenProjects filter), and a
                // corrupted/legacy save could still hit this — skip that one
                // card instead of crashing the whole screen.
                for (final offer in interviewOffers)
                  if (state.openProjects
                          .where((e) => e.project.id == offer.projectId)
                          .firstOrNull
                      case final entry?)
                    _InterviewOfferCard(offer: offer, project: entry.project),
              ],
            ),
          ],
          if (assignment != null &&
              assignment.remainingWeeks <= 4 &&
              assignment.contractDecision == ContractDecision.undecided) ...[
            const SizedBox(height: 12),
            _SectionCard(
              title: '契約更新判断（終了4週前）',
              children: [
                Text(
                  '${assignment.project.title} / 残り${assignment.remainingWeeks}週',
                ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          context.game.decideContract(engineerId, extend: true);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${assignment.project.title}の契約延長を決めました',
                              ),
                            ),
                          );
                        },
                        child: const Text('延長する'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            _confirmWithdraw(context, engineerId, assignment),
                        child: const Text('撤退する'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
          _SectionCard(
            title: '基本情報',
            children: [
              _Row('月給', formatYen(engineer.salary)),
              _Row(
                '主言語',
                languageLabels[profile.mainLanguage] ??
                    profile.mainLanguage.name,
              ),
              if (profile.subLanguages.isNotEmpty)
                _Row(
                  '副言語',
                  profile.subLanguages
                      .map((l) => languageLabels[l] ?? l.name)
                      .join(' / '),
                ),
              _Row('IT経験', formatExperience(profile.totalItExperienceMonths)),
              _Row('日本語', 'Lv.${profile.japaneseLevel}'),
            ],
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: '技術スキル',
            children: [
              SkillChipRow(chips: _techSkillChips(profile.techSkills)),
              const SizedBox(height: 10),
              _Row('DB', 'Lv.${profile.techSkills.database}'),
              _Row('Network', 'Lv.${profile.techSkills.network}'),
              _Row('Infrastructure', 'Lv.${profile.techSkills.infrastructure}'),
              _Row('Frontend', 'Lv.${profile.techSkills.frontend}'),
              _Row('Backend', 'Lv.${profile.techSkills.backend}'),
              _Row('Leader', 'Lv.${profile.techSkills.leader}'),
              _Row('Manager', 'Lv.${profile.techSkills.manager}'),
            ],
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: '人物パラメータ',
            children: [
              _Row('ルックス', '★' * profile.personality.looks),
              _Row('清潔感', '★' * profile.personality.cleanliness),
              _Row('コミュ力', '★' * profile.personality.communication),
              _Row('アルコール耐性', '★' * profile.personality.alcoholTolerance),
              _Row('真面目度', '★' * profile.personality.seriousness),
            ],
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title:
                '営業状況  並行営業 ${applications.length} / $maxParallelProposalsPerEmployee',
            children: [
              if (applications.isEmpty) const Text('営業中の案件はありません。'),
              for (final application in applications) ...[
                _ApplicationRow(application: application),
                const Divider(height: 18),
              ],
              if (applications.isEmpty &&
                  engineer.salesStatus == SalesStatus.selling)
                Text(
                  '面談依頼待ち\n現在${state.unlockedClientCount}社へ公開中です。条件に合う案件が見つかると面談依頼が届きます。',
                ),
            ],
          ),
          if (pendingOffers.isNotEmpty) ...[
            const SizedBox(height: 12),
            _OffersComparisonSection(
              engineer: engineer,
              pendingOffers: pendingOffers,
              applicationFor: (applicationId) => state.proposals.firstWhere(
                (application) => application.id == applicationId,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _editSkillSheet(
    BuildContext context,
    Engineer engineer,
    SkillSheet original,
  ) async {
    context.game.recordMilestone(FoundingMilestone.inspectSkillSheet);
    var months =
        original.displayedLanguageExperience[engineer.profile.mainLanguage] ??
        0;
    var backend = original.displayedBackend;
    var leader = original.displayedLeader;
    await showDialog<void>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, setState) {
          final actualMonths = engineer.profile
              .skillFor(engineer.profile.mainLanguage)
              .actualExperienceMonths;
          final draft = original.copyWith(
            displayedLanguageExperience: {
              ...original.displayedLanguageExperience,
              engineer.profile.mainLanguage: months,
            },
            displayedBackend: backend,
            displayedLeader: leader,
          );
          final risk = SalesEngine.riskFor(engineer, draft);
          Widget adjust(
            String label,
            int actual,
            int value,
            void Function(int) change, {
            String suffix = '',
          }) => Row(
            children: [
              Expanded(
                child: Text('$label  実際 $actual$suffix / 記載 $value$suffix'),
              ),
              IconButton(
                onPressed: value > 0
                    ? () => setState(() => change(value - 1))
                    : null,
                icon: const Icon(Icons.remove),
              ),
              IconButton(
                onPressed: () => setState(() => change(value + 1)),
                icon: const Icon(Icons.add),
              ),
            ],
          );
          return AlertDialog(
            title: Text('${engineer.profile.name}\n営業用スキルシート'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('取引先へ公開する経歴です。強い記載は機会を増やしますが、実態との差にはリスクがあります。'),
                  const SizedBox(height: 10),
                  Text(
                    'スキルシート信頼性\n${SalesEngine.riskLabel(risk)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(SalesEngine.employeeReaction(risk)),
                  const Divider(),
                  adjust(
                    languageLabels[engineer.profile.mainLanguage] ??
                        engineer.profile.mainLanguage.name,
                    actualMonths ~/ 12,
                    months ~/ 12,
                    (v) => months = v * 12,
                    suffix: '年',
                  ),
                  adjust(
                    'Backend',
                    engineer.profile.techSkills.backend,
                    backend,
                    (v) => backend = v,
                  ),
                  adjust(
                    'Leader',
                    engineer.profile.techSkills.leader,
                    leader,
                    (v) => leader = v,
                  ),
                  const Divider(),
                  Text(
                    '営業機会: ${risk == SkillSheetRisk.honest
                        ? '→'
                        : risk == SkillSheetRisk.moderate
                        ? '↑'
                        : '↑↑'}',
                  ),
                  Text(
                    '社員信頼リスク: ${risk == SkillSheetRisk.honest
                        ? 'なし'
                        : risk == SkillSheetRisk.moderate
                        ? '小'
                        : risk == SkillSheetRisk.aggressive
                        ? '中'
                        : '大'}',
                  ),
                  Text(
                    '面談リスク: ${risk == SkillSheetRisk.honest
                        ? '低い'
                        : risk == SkillSheetRisk.moderate
                        ? 'やや上昇'
                        : '上昇'}',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('キャンセル'),
              ),
              FilledButton(
                onPressed: () async {
                  if (risk == SkillSheetRisk.aggressive ||
                      risk == SkillSheetRisk.extreme) {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('スキルシートを保存しますか？'),
                        content: Text(
                          '実態との差が大きい項目があります。\n\n・${SalesEngine.inflationDetails(engineer, draft).join('\n・')}\n\n社員からの信頼や面談結果へ影響する可能性があります。',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(c, false),
                            child: const Text('戻る'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(c, true),
                            child: const Text('この内容で保存'),
                          ),
                        ],
                      ),
                    );
                    if (ok != true) return;
                  }
                  if (context.mounted) {
                    context.game.editSkillSheet(draft);
                    Navigator.pop(dialog);
                  }
                },
                child: const Text('保存'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmSalesStart(
    BuildContext context,
    Engineer engineer,
    SkillSheet sheet,
  ) async {
    final state = context.game.state;
    final clients = sampleClients
        .where((c) => state.relationFor(c.id).unlocked)
        .map((c) => c.name)
        .join('\n');
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${engineer.profile.name}の営業を開始します'),
        content: Text(
          '公開先:\n$clients\n\n参画可能: ${engineer.availableFromWeek <= state.week ? '現在' : 'Week ${engineer.availableFromWeek}'}\nスキルシート: ${SalesEngine.riskLabel(SalesEngine.riskFor(engineer, sheet))}\n\n条件に合う案件があると、取引先から面談依頼が届きます。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('戻る'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('営業開始'),
          ),
        ],
      ),
    );
    if (accepted == true && context.mounted) {
      context.game.startSales(engineer.id);
    }
  }

  /// Contract withdrawal is a real dead end for this assignment (Playable
  /// 0.4C.4 §16) — the employee leaves the project outright, unlike
  /// "延長する" which is always revisitable next week.
  Future<void> _confirmWithdraw(
    BuildContext context,
    String engineerId,
    ActiveAssignment assignment,
  ) async {
    final confirmed = await confirmIrreversibleAction(
      context,
      title: '契約から撤退しますか？',
      message: '「${assignment.project.title}」の契約終了時に撤退します。この判断は取り消せません。',
      confirmLabel: '撤退する',
    );
    if (!confirmed || !context.mounted) return;
    context.game.decideContract(engineerId, extend: false);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${assignment.project.title}は満了で撤退します')),
      );
    }
  }
}

class _SkillSheetSalesCard extends StatelessWidget {
  const _SkillSheetSalesCard({
    required this.engineer,
    required this.display,
    required this.workflowState,
    required this.unlockedClientCount,
    required this.onEdit,
    required this.onStartSales,
  });
  final Engineer engineer;
  final EngineerSkillSheetDisplay display;
  final EmployeeWorkflowState workflowState;
  final int unlockedClientCount;
  final VoidCallback? onEdit;
  final VoidCallback? onStartSales;
  @override
  Widget build(BuildContext context) {
    final sheet = display.sheet;
    if (sheet == null) {
      return const _SectionCard(
        title: 'スキルシート / 営業',
        children: [Text('営業用スキルシートを確認できません。')],
      );
    }
    final p = engineer.profile.mainLanguage;
    return _SectionCard(
      title: 'スキルシート / 営業',
      children: [
        _Row(
          '会社信頼',
          display.companyTrust >= 70
              ? '高い'
              : display.companyTrust >= 45
              ? '普通'
              : '低下中',
        ),
        _Row(
          languageLabels[p] ?? p.name,
          '実際 ${formatExperience(display.actualPrimaryLanguageMonths)} / 記載 ${formatExperience(sheet.displayedLanguageExperience[p] ?? 0)}',
        ),
        _Row(
          'Backend',
          '実際 Lv.${display.actualBackend} / 記載 Lv.${sheet.displayedBackend}',
        ),
        _Row(
          'Leader',
          '実際 Lv.${display.actualLeader} / 記載 Lv.${sheet.displayedLeader}',
        ),
        _Row(
          '営業状態',
          display.salesStatus == SalesStatus.selling
              ? '営業中（公開先 $unlockedClientCount社）'
              : EmployeeWorkflowEngine.labels[workflowState]!,
        ),
        _Row('参画可能', 'Week ${display.availableFromWeek}〜'),
        const Text(
          '会社信頼が低い社員は、現場の増員情報を持ち帰りにくくなります。',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onEdit,
                child: const Text('営業用記載を編集'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: display.salesStatus == SalesStatus.selling
                    ? null
                    : onStartSales,
                child: const Text('営業を開始する'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CurrentAssignmentCard extends StatelessWidget {
  const _CurrentAssignmentCard({required this.display});
  final EngineerCurrentAssignmentDisplay display;
  @override
  Widget build(BuildContext context) {
    final a = display.assignment;
    return _SectionCard(
      title: '現在の案件',
      children: [
        _Row('案件', a.project.title),
        _Row('顧客', clientNameById(a.project.clientId)),
        _Row('契約期間', 'Week ${a.contractStartWeek} 〜 Week ${a.contractEndWeek}'),
        _Row('残り', '${a.remainingWeeks}週'),
        _Row('月単価', formatYen(a.project.monthlyRate)),
      ],
    );
  }
}

/// The single "what is this employee doing right now" block, driven by
/// [EmployeeWorkflowState] — the same derived state Home and the employee
/// list use (Playable 0.4C.3 §12-17, §27-32). Deliberately placed right
/// under the header so a first-time player never has to scroll to find it.
class _CurrentStatusCard extends StatelessWidget {
  const _CurrentStatusCard({required this.display, required this.engineer});

  final EngineerCurrentStatusDisplay display;
  final Engineer engineer;

  @override
  Widget build(BuildContext context) {
    final workflowState = display.state;
    final color = switch (workflowState) {
      EmployeeWorkflowState.assigned => Colors.blue,
      EmployeeWorkflowState.finalOfferPending => Colors.red,
      EmployeeWorkflowState.assignmentScheduled => Colors.purple,
      EmployeeWorkflowState.clientInterviewActionRequired => Colors.deepOrange,
      EmployeeWorkflowState.waitingSelectionResult => Colors.orange,
      EmployeeWorkflowState.interviewRequestPending => Colors.deepOrange,
      EmployeeWorkflowState.selling => Colors.teal,
      EmployeeWorkflowState.waiting => Colors.red,
    };

    String detail;
    Widget? action;
    switch (workflowState) {
      case EmployeeWorkflowState.assigned:
        final a = display.assignment;
        if (a == null) {
          detail = '現在の案件情報を確認できません。';
          break;
        }
        detail =
            '${a.project.title}\n'
            '残り${a.remainingWeeks}週 / 単価 ${formatYen(a.project.monthlyRate)}\n'
            '月間想定粗利 ${formatYen(MatchingEngine.monthlyProfit(engineer, a.project))}';
      case EmployeeWorkflowState.assignmentScheduled:
        final p = display.scheduledProposal;
        if (p == null) {
          detail = '参画予定の案件情報を確認できません。';
          break;
        }
        detail =
            '${p.project.title}\n'
            'Week ${p.assignWeek} から参画開始\n'
            '参画開始までは待機給与が発生します。';
      case EmployeeWorkflowState.finalOfferPending:
        final o = display.pendingOffer;
        if (o == null) {
          detail = '参画オファー情報を確認できません。';
          break;
        }
        detail =
            '${display.pendingOfferProposal?.project.title ?? '案件情報を確認できません'}\n'
            '月単価 ${formatYen(o.monthlyRate)}\n'
            '下記「参画オファー比較・回答」から回答してください。';
      case EmployeeWorkflowState.clientInterviewActionRequired:
        final id = display.clientInterviewApplicationId;
        detail =
            '${display.activeProposal?.project.title ?? '案件情報を確認できません'}\n今週中に面談をプレイするか、社員に任せてください。';
        if (id != null) {
          action = FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ClientInterviewScreen(applicationId: id),
              ),
            ),
            child: const Text('面談をプレイ'),
          );
        }
      case EmployeeWorkflowState.waitingSelectionResult:
        final p = display.activeProposal;
        detail =
            '${p?.project.title ?? '案件情報を確認できません'}\n'
            '現在: ${p == null ? '確認できません' : selectionStepLabels[p.currentStep]}\n'
            '次の週へ進めると選考が進みます。';
      case EmployeeWorkflowState.interviewRequestPending:
        detail = '下記「面談依頼」から回答してください。';
      case EmployeeWorkflowState.selling:
        detail = 'SkillSheet公開先 ${display.unlockedClientCount}社\n面談依頼待ちです。';
      case EmployeeWorkflowState.waiting:
        detail = '営業を開始すると、案件の面談依頼が届くようになります。';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            EmployeeWorkflowEngine.labels[workflowState]!,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: color.withValues(alpha: 0.95),
            ),
          ),
          const SizedBox(height: 6),
          Text(detail, style: const TextStyle(fontSize: 12.5, height: 1.4)),
          if (action != null) ...[
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: action),
          ],
        ],
      ),
    );
  }
}

/// 社員コンディション (Playable 0.4C §6, §11-15, §38): Morale/Trust labels,
/// preference, turnover-risk warning, current PC + upgrade action, and the
/// last few morale/trust change reasons.
class _ConditionCard extends StatelessWidget {
  const _ConditionCard({required this.engineer, required this.state});

  final Engineer engineer;
  final GameState state;

  @override
  Widget build(BuildContext context) {
    final risk = MoraleEngine.turnoverRisk(engineer);
    final pcTier =
        state.equipmentFor(engineer.id)?.pcTier ?? PcTier.standardLaptop;
    final recent = engineer.relationshipHistory.reversed
        .take(maxRelationshipHistory)
        .toList();
    return _SectionCard(
      title: '社員コンディション',
      children: [
        _Row(
          'モチベーション',
          '${MoraleEngine.moraleEmoji(engineer.morale)} ${MoraleEngine.moraleLabel(engineer.morale)}',
        ),
        _Row(
          '会社への信頼',
          '${MoraleEngine.trustSymbol(engineer.companyTrust)} ${MoraleEngine.trustLabel(engineer.companyTrust)}',
        ),
        _Row('重視すること', engineer.preference.label),
        if (risk != TurnoverRisk.low)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '⚠ 退職リスク: ${MoraleEngine.turnoverRiskLabel(risk)}',
              style: TextStyle(
                color: risk == TurnoverRisk.high
                    ? Colors.red.shade700
                    : Colors.orange.shade800,
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
          ),
        const Divider(height: 18),
        Row(
          children: [
            Expanded(child: _Row('貸与PC', pcTierConfigs[pcTier]!.label)),
            OutlinedButton(
              onPressed: () => _showPcUpgradeDialog(context, engineer, pcTier),
              child: const Text('アップグレード'),
            ),
          ],
        ),
        if (recent.isNotEmpty) ...[
          const Divider(height: 18),
          const Text(
            '最近の変化',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
          ),
          const SizedBox(height: 4),
          for (final event in recent) _RelationshipHistoryRow(event: event),
        ],
      ],
    );
  }
}

class _RelationshipHistoryRow extends StatelessWidget {
  const _RelationshipHistoryRow({required this.event});

  final EmployeeRelationshipEvent event;

  @override
  Widget build(BuildContext context) {
    String signed(int delta) =>
        delta == 0 ? '' : (delta > 0 ? '+$delta' : '$delta');
    final parts = <String>[
      if (event.moraleDelta != 0) 'モチベ${signed(event.moraleDelta)}',
      if (event.trustDelta != 0) '信頼${signed(event.trustDelta)}',
    ];
    final positive = event.moraleDelta + event.trustDelta >= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        'W${event.week}  ${parts.join(' / ')}  ${event.reason}',
        style: TextStyle(
          fontSize: 12,
          color: positive ? Colors.green.shade700 : Colors.red.shade700,
        ),
      ),
    );
  }
}

Future<void> _showPcUpgradeDialog(
  BuildContext context,
  Engineer engineer,
  PcTier current,
) async {
  final chosen = await showDialog<PcTier>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('${engineer.profile.name}さんのPCをアップグレード'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final tier in PcTier.values)
            ListTile(
              leading: Icon(
                tier == current
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
              ),
              title: Text(pcTierConfigs[tier]!.label),
              subtitle: Text(
                '${formatYen(pcTierConfigs[tier]!.cost)}${tier == current ? ' (現在)' : ''}',
              ),
              onTap: tier == current ? null : () => Navigator.pop(dialog, tier),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('閉じる'),
        ),
      ],
    ),
  );
  if (chosen != null && chosen != current && context.mounted) {
    context.game.upgradePc(engineer.id, chosen);
  }
}

class _ContractPreferenceHint extends StatelessWidget {
  const _ContractPreferenceHint({
    required this.engineer,
    required this.assignment,
    required this.currentWeek,
  });

  final Engineer engineer;
  final ActiveAssignment assignment;
  final int currentWeek;

  @override
  Widget build(BuildContext context) {
    final preference = MoraleEngine.contractPreference(
      engineer,
      assignment,
      currentWeek,
    );
    if (preference == ContractPreference.neutral) {
      return const SizedBox.shrink();
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade50,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '本人の希望: ${MoraleEngine.contractPreferenceLabel(preference)}',
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _InterviewOfferCard extends StatelessWidget {
  const _InterviewOfferCard({required this.offer, required this.project});
  final InterviewOffer offer;
  final Project project;
  @override
  Widget build(BuildContext context) {
    // `Project.paymentTermDays` is never populated by ProjectGenerator (it
    // just sits at the class default of 30) — `paymentTermDaysById` looks up
    // the real, canonical value from the client instead. Reading the dead
    // field here was why this card could show "30日" while Selection/Offer
    // screens correctly showed the client's actual (possibly 60-day) term
    // for the very same project (Playable 0.4C.3 §22-26).
    final paymentTermDays = paymentTermDaysById(project.clientId);
    final good = <String>[
      if (offer.skillSheetMatch >= 70) 'スキルシートとの相性が高い',
      if (paymentTermDays == 30) '30日サイト',
    ];
    final cautions = <String>[
      if (project.competitionLevel >= 4) '競争度が高い',
      if (project.difficulty >= 4) '要求水準が高い',
    ];
    // Both mutations remove `offer` from the pending list this card is built
    // from, unmounting the card itself — capture the messenger first (same
    // stale-context class of bug as `_OfferRow._accept`/`_decline`).
    void decline() {
      final messenger = ScaffoldMessenger.of(context);
      context.game.declineInterviewOffer(offer.id);
      messenger.showSnackBar(
        SnackBar(content: Text('${project.title}の面談依頼を断りました')),
      );
    }

    void accept() {
      final messenger = ScaffoldMessenger.of(context);
      context.game.acceptInterviewOffer(offer.id);
      messenger.showSnackBar(
        SnackBar(content: Text('${project.title}の選考に進みます')),
      );
    }

    return Card(
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '面談依頼！',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            Text(
              '${clientNameById(project.clientId)}  ${project.title}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              '単価 ${formatYen(project.monthlyRate)} / ${project.location.name} / ${project.industry.name}',
            ),
            Text('契約 ${project.contractTermMonths}か月 / 支払 $paymentTermDays日'),
            if (good.isNotEmpty) Text('良い点\n・${good.take(2).join('\n・')}'),
            if (cautions.isNotEmpty)
              Text('注意点\n・${cautions.take(2).join('\n・')}'),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: decline,
                    child: const Text('断る'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: accept,
                    child: const Text('面談へ進む'),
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

class _ApplicationRow extends StatelessWidget {
  const _ApplicationRow({required this.application});

  final ProjectApplication application;

  @override
  Widget build(BuildContext context) {
    final engineer = context.game.state.engineerById(application.engineerId);
    final profit = MatchingEngine.monthlyProfit(engineer, application.project);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          application.project.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 3),
        Text(
          '現在: ${selectionStepLabels[application.currentStep]}',
          style: const TextStyle(
            color: SesTheme.primaryBlue,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          application.status == ApplicationStatus.active
              ? (application.currentStep == SelectionStep.clientInterview
                    // Client interviews resolve immediately when played/auto
                    // -resolved, not on next week's tick — saying "次週に判定
                    // されます" here directly contradicted the action buttons
                    // shown below for the same card (Playable 0.4C.3 §17-20).
                    ? '操作が必要・客先面談を進めてください'
                    : '結果待ち・次週に判定されます')
              : application.status == ApplicationStatus.offered
              ? 'Offer獲得・今週中に回答してください'
              : '選考終了',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: application.status != ApplicationStatus.active
                ? Colors.black54
                : application.currentStep == SelectionStep.clientInterview
                ? Colors.deepOrange
                : Colors.orange.shade800,
          ),
        ),
        if (application.status == ApplicationStatus.active &&
            application.currentStepIndex + 1 <
                application.project.selectionFlow.steps.length)
          Text(
            '次: ${selectionStepLabels[application.project.selectionFlow.steps[application.currentStepIndex + 1]]}',
            style: const TextStyle(fontSize: 12.5),
          ),
        const SizedBox(height: 6),
        SelectionStepper(
          steps: application.project.selectionFlow.steps,
          currentStepIndex: application.currentStepIndex,
          compact: true,
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 10,
          runSpacing: 5,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '${formatYen(application.project.monthlyRate)} / 月',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            FitBadge(fit: PlayerVisibleFit.fromScore(application.fitScore)),
            _FitReasonLink(engineer: engineer, project: application.project),
            Text(
              '${paymentTermDaysById(application.project.clientId)}日サイト',
              style: const TextStyle(fontSize: 12.5),
            ),
            Text(
              '粗利 ${profit >= 0 ? '+' : ''}${formatYen(profit)}',
              style: const TextStyle(fontSize: 12.5, color: Colors.black54),
            ),
            Text(
              '競争度 ${'★' * application.project.competitionLevel}',
              style: const TextStyle(fontSize: 12.5, color: Colors.black54),
            ),
          ],
        ),
        if (application.stepHistory.isNotEmpty)
          Text(
            application.stepHistory
                .map(
                  (history) =>
                      'Week ${history.week} ${selectionStepLabels[history.step]} ${history.result == SelectionStepResult.passed ? '通過' : '終了'}',
                )
                .join('\n'),
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        if (application.status == ApplicationStatus.active &&
            application.currentStep == SelectionStep.clientInterview) ...[
          const SizedBox(height: 8),
          const Text(
            '操作: 面談をプレイできます',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.deepOrange,
            ),
          ),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ClientInterviewScreen(applicationId: application.id),
                    ),
                  ),
                  child: const Text('面談をプレイ'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () =>
                      context.game.autoResolveClientInterview(application.id),
                  child: const Text('社員に任せる'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// "Fitの理由を見る" (Phase 3B-1 §3.3): opens [showFitReasonSheet] for the
/// same engineer/project pair the sibling [FitBadge] already summarizes —
/// a "簡易表示 → 詳細" role split, not a second Fit display. Wrapped in a
/// `Padding` (not a bare `InkWell`) so its tap target stays comfortably
/// above the `FitBadge`/text it sits next to in a `Wrap`, even though the
/// visible label is short.
class _FitReasonLink extends StatelessWidget {
  const _FitReasonLink({required this.engineer, required this.project});

  final Engineer engineer;
  final Project project;

  @override
  Widget build(BuildContext context) {
    // Explicit `Semantics(button: true, ...)` (Playable 0.5A E2E follow-up):
    // a bare `InkWell` only carries a tap *action*, not the `isButton` flag
    // real `Button` widgets set — Flutter's semantics compiler keeps any
    // node with its own flag as a boundary, but merges a flagless
    // actionable node into the nearest boundary ancestor once real,
    // flagged buttons exist as siblings in the same merge scope (exactly
    // what `面談をプレイ`/`社員に任せる` are, right below this link in both
    // `_ApplicationRow` and `_OfferRow`). Without this, "Fitの理由を見る"
    // has no independent accessibility node at all — indistinguishable
    // from the surrounding card text to a screen reader, and unreachable
    // by role for the same reason. `container: true` additionally stops
    // that merge from also carrying this node's own flag/label *upward*
    // into the surrounding card once it's set — `button: true` alone still
    // let this bubble into the card's own merged node instead of standing
    // apart (confirmed against the real ariaSnapshot() output before
    // adding this). `excludeSemantics: true` drops the (redundant)
    // descendant Icon/Text semantics so this single node's own `label` is
    // the only thing announced — but that also discards the `InkWell`'s
    // *own* tap action along with them, so this node needs its own `onTap`
    // (the exact same callback) or the button reports as clickable while
    // silently doing nothing — pure a11y annotation otherwise, changes no
    // visual, no FitReasonSheet content.
    void openSheet() =>
        showFitReasonSheet(context, engineer: engineer, project: project);
    return Semantics(
      container: true,
      button: true,
      label: 'Fitの理由を見る',
      excludeSemantics: true,
      onTap: openSheet,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: openSheet,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.info_outline, size: 14, color: SesTheme.primaryBlue),
              SizedBox(width: 3),
              Text(
                'Fitの理由を見る',
                style: TextStyle(
                  fontSize: 12,
                  color: SesTheme.primaryBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "参画オファー比較・回答" (Phase 3B-1 §3.3 "案件を選ぶ"): the real, already-
/// reachable decision point where a player actually chooses among 2-3
/// candidate projects for one engineer — the only screen in the app where
/// accepting/declining a project is an available action at all (applications
/// still mid-selection have no such choice). A "比較する" toggle here lets
/// the player check 2 or more of these offers and jump into the full
/// [ProjectComparisonScreen] before deciding which one to accept — the
/// "「比較する」→2件以上選択→「選択した案件を比較」" flow (S.E.S. Development
/// Plan §3.3 UI note). Never shown at all when there's only one pending
/// offer — nothing to compare yet.
class _OffersComparisonSection extends StatefulWidget {
  const _OffersComparisonSection({
    required this.engineer,
    required this.pendingOffers,
    required this.applicationFor,
  });

  final Engineer engineer;
  final List<Offer> pendingOffers;
  final ProjectApplication Function(String applicationId) applicationFor;

  @override
  State<_OffersComparisonSection> createState() =>
      _OffersComparisonSectionState();
}

class _OffersComparisonSectionState extends State<_OffersComparisonSection> {
  bool _comparing = false;
  final Set<String> _selectedOfferIds = {};

  @override
  void didUpdateWidget(covariant _OffersComparisonSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Drop any selection that no longer refers to a still-pending offer
    // (accepted/declined/expired elsewhere while this section stayed
    // mounted) so the "選択した案件を比較" count never counts a stale id.
    final stillPending = widget.pendingOffers.map((offer) => offer.id).toSet();
    _selectedOfferIds.removeWhere((id) => !stillPending.contains(id));
    // If comparing an offer directly out of this list (accept/decline on
    // an _OfferRow below, not through the comparison flow) drops the
    // pending count under 2, "比較する" itself disappears next build — exit
    // comparison mode too, or the player would be stuck looking at a lone
    // checkbox with no toggle left to turn it off.
    if (widget.pendingOffers.length < 2) _comparing = false;
  }

  void _openComparison(BuildContext context) {
    final projects = [
      for (final offer in widget.pendingOffers)
        if (_selectedOfferIds.contains(offer.id))
          widget.applicationFor(offer.applicationId).project,
    ];
    showProjectComparisonScreen(
      context,
      engineer: widget.engineer,
      projects: projects,
      totalCandidates: widget.pendingOffers.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canCompare = widget.pendingOffers.length >= 2;
    return _SectionCard(
      title: '参画オファー比較・回答',
      children: [
        if (canCompare)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _comparing = !_comparing;
                if (!_comparing) _selectedOfferIds.clear();
              }),
              icon: Icon(
                _comparing ? Icons.close : Icons.compare_arrows,
                size: 18,
              ),
              label: Text(_comparing ? '比較をやめる' : '比較する'),
            ),
          ),
        for (final offer in widget.pendingOffers)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_comparing)
                Checkbox(
                  value: _selectedOfferIds.contains(offer.id),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      _selectedOfferIds.add(offer.id);
                    } else {
                      _selectedOfferIds.remove(offer.id);
                    }
                  }),
                ),
              Expanded(
                child: _OfferRow(
                  offer: offer,
                  application: widget.applicationFor(offer.applicationId),
                ),
              ),
            ],
          ),
        if (_comparing) ...[
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _selectedOfferIds.length >= 2
                  ? () => _openComparison(context)
                  : null,
              child: Text('選択した案件を比較（${_selectedOfferIds.length}件選択中）'),
            ),
          ),
        ],
      ],
    );
  }
}

class _OfferRow extends StatelessWidget {
  const _OfferRow({required this.offer, required this.application});

  final Offer offer;
  final ProjectApplication application;

  Future<void> _accept(BuildContext context) async {
    final controller = context.game;
    // Capture a context that survives the coming rebuild — accepting
    // removes `offer` from `pendingOffers`, which unmounts this whole
    // "参画オファー比較・回答" section (and this widget's own `context`
    // with it) the instant `acceptOffer` calls notifyListeners. Same class
    // of bug as the recruitment-interview stale-context fix in 0.4C.1/§54.
    final stableContext = Navigator.of(context).context;
    controller.acceptOffer(offer.id);
    if (!stableContext.mounted) return;
    final engineer = controller.state.engineerById(offer.employeeId);
    // The whole point: the player must never wonder "did that work? when do
    // they start?" after accepting — say so immediately, explicitly
    // (Playable 0.4C.3 §5, §54).
    await showDialog<void>(
      context: stableContext,
      builder: (dialogContext) => AlertDialog(
        title: const Text('参画オファーを受諾しました'),
        content: Text(
          '${engineer.profile.name}\n\n'
          '${application.project.title}\n\n'
          '月単価: ${formatYen(offer.monthlyRate)}\n'
          '参画開始: Week ${offer.startWeek}\n\n'
          '現在: 参画開始待ち',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _decline(BuildContext context) async {
    // A confirmation dialog before the irreversible decline (Playable
    // 0.4C.4 §16) — capture the messenger *before* awaiting it, same
    // stale-context reasoning as `_accept`, since the confirm dialog itself
    // is an extra async gap this row's context has to survive.
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await confirmIrreversibleAction(
      context,
      title: '参画オファーを辞退しますか？',
      message: '「${application.project.title}」への参画オファーを辞退します。この判断は取り消せません。',
      confirmLabel: '辞退する',
    );
    if (!confirmed || !context.mounted) return;
    context.game.declineOffer(offer.id);
    messenger.showSnackBar(
      SnackBar(content: Text('${application.project.title} の参画オファーを辞退しました')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deadline = offer.responseDeadlineWeek == context.game.state.week
        ? '今週中'
        : 'Week ${offer.responseDeadlineWeek}';
    final engineer = context.game.state.engineerById(offer.employeeId);
    return Card(
      color: Colors.orange.shade50,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              application.project.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('月単価 ${formatYen(offer.monthlyRate)}'),
                FitBadge(fit: PlayerVisibleFit.fromScore(application.fitScore)),
                _FitReasonLink(
                  engineer: engineer,
                  project: application.project,
                ),
              ],
            ),
            Text(
              '支払 ${paymentTermDaysById(application.project.clientId)}日 / 回答期限 $deadline',
              style: TextStyle(
                color: Colors.red.shade700,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => _accept(context),
                    child: const Text('受諾'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _decline(context),
                    child: const Text('辞退'),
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

/// 創業ガイド banner (Playable 0.4C.2 §18, §38): a small "STEP n/total"
/// badge on every screen while the tutorial is active, plus — only on the
/// screen the current [GuidedAction] actually targets — the action itself,
/// so it never gets buried at the bottom of a long SkillSheet/営業 card.
class _GuideBanner extends StatelessWidget {
  const _GuideBanner({
    required this.action,
    required this.highlighted,
    required this.onCta,
  });

  final GuidedAction action;
  final bool highlighted;
  final VoidCallback? onCta;

  @override
  Widget build(BuildContext context) {
    if (!highlighted) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.indigo.shade50,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            '創業ガイド STEP ${action.stepNumber} / ${action.totalSteps}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.indigo.shade700,
            ),
          ),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.indigo.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '創業ガイド STEP ${action.stepNumber} / ${action.totalSteps}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: Colors.indigo.shade700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            action.title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5),
          ),
          const SizedBox(height: 3),
          Text(
            action.description,
            style: const TextStyle(fontSize: 12.5, height: 1.4),
          ),
          if (onCta != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onCta,
                child: Text(action.ctaLabel ?? '確認する'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WaitingWarningBanner extends StatelessWidget {
  const _WaitingWarningBanner({
    required this.weeks,
    required this.monthlySalary,
  });

  final int weeks;
  final int monthlySalary;

  @override
  Widget build(BuildContext context) {
    final critical = weeks >= 3;
    final color = critical
        ? Colors.red
        : (weeks >= 2 ? Colors.orange : Colors.blueGrey);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(Icons.hourglass_bottom, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '待機$weeks週目です。案件が決まらなくても月給 ${formatYen(monthlySalary)} は月末に満額発生します。',
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: SesTheme.primaryBlue,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
