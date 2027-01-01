import 'package:flutter/material.dart';
import '../../game/public_demo/public_demo_sales_review.dart';

import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_annual_income.dart';
import '../../game/public_demo/public_demo_hiyori.dart';
import '../../game/public_demo/public_demo_candidate_archetype.dart';
import '../../game/public_demo/public_demo_contract.dart';
import '../../game/public_demo/public_demo_management_state.dart';
import '../../game/public_demo/public_demo_month_label.dart';
import '../../game/public_demo/public_demo_recruitment_season.dart';
import '../../game/public_demo/public_demo_sales_rep.dart';
import '../../game/public_demo/public_demo_satisfaction.dart';
import '../../game/public_demo/public_demo_team_project.dart';
import '../theme.dart';
import 'frame/public_demo_frame_display.dart';
import 'frame/public_demo_one_on_one_view.dart';

/// 再設計 第2段階「判断の密度」: a compact panel for the month's management
/// decisions — renewals of contracts that end this month, satisfaction and
/// departure warnings (1on1), the lead/team projects, the sales rep and the
/// named candidates. It only calls the aggregate's own commands; the
/// resident frame UI and the dramatic presentation are stage 3.
class PublicDemoManagementPanel extends StatelessWidget {
  const PublicDemoManagementPanel({
    super.key,
    required this.aggregate,
    required this.onCommit,
  });

  final PublicDemoAggregate aggregate;

  /// Receives the aggregate a command returned (only when it changed).
  final ValueChanged<PublicDemoAggregate> onCommit;

  void _apply(PublicDemoAggregate next) {
    if (!identical(next, aggregate)) onCommit(next);
  }

  String _nameOf(String engineerId) =>
      aggregate.workflow.engineers
          .where((engineer) => engineer.id == engineerId)
          .firstOrNull
          ?.name ??
      engineerId;

  @override
  Widget build(BuildContext context) {
    final state = aggregate.state;
    final management = aggregate.management;
    final month = state.month;
    final events = [
      for (final event in management.events)
        if (event.month >= month - 1) event,
    ];
    final archetypes = [
      for (final applicant in aggregate.workflow.applicants)
        if (!applicant.hasJoined)
          ?PublicDemoCandidateArchetype.forApplicantId(applicant.id),
    ];
    return Column(
      key: const Key('public-demo-management-panel'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '今月の行動 ${state.salesRemaining} / ${state.salesCapacity}'
          '　${PublicDemoRecruitmentSeason.isOpen(month) ? PublicDemoRecruitmentSeason.labelFor(month) : '求人は2月まで'}',
          style: const TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 8),
        _renewals(context),
        _satisfaction(context),
        _teamProjects(),
        _salesRep(),
        if (archetypes.isNotEmpty) _archetypes(archetypes),
        if (events.isNotEmpty) _events(events),
      ],
    );
  }

  Widget _block(String title, List<Widget> children, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        ...children,
      ],
    ),
  );

  Widget _renewals(BuildContext context) {
    final ending = aggregate.contractsEndingThisMonth;
    if (ending.isEmpty) {
      return _block('契約の更新', const [
        Text('今月で終わる契約はありません。', style: TextStyle(fontSize: 12)),
      ]);
    }
    final satisfaction = aggregate.satisfactionByEngineerId;
    return _block('契約の更新（今月末で期限。+5万円交渉は行動1）', [
      for (final assignment in ending)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${assignment.engineerName}｜${aggregate.assignmentTitleOf(assignment)}'
                '｜今の契約${aggregate.contractPeriodLabelOf(assignment)}'
                '${aggregate.joinedNoteOf(assignment)}'
                '｜単価${formatYen(assignment.monthlyRate ?? 0)}'
                '｜更新後${aggregate.renewalPeriodRangeOf(assignment)}・${PublicDemoContract.rateLine(assignment.monthlyRate ?? 0, aggregate.renewalRatePreviewOf(assignment).sameAfter)}'
                '｜客先との関係${assignment.clientRelation ?? 50}/100'
                '｜満足度${satisfaction[assignment.engineerId] ?? 50}/100',
                style: const TextStyle(fontSize: 12),
              ),
              Wrap(
                spacing: 6,
                children: [
                  for (final choice in PublicDemoRenewalChoice.values)
                    ChoiceChip(
                      key: Key(
                        'public-demo-renewal-${assignment.engineerId}-${choice.name}',
                      ),
                      label: Text(choice.label),
                      selected:
                          aggregate.renewalChoiceFor(assignment.engineerId) ==
                          choice,
                      // The negotiation spends a 手番; without one left it
                      // cannot be picked (switching away gives it back).
                      onSelected:
                          choice == PublicDemoRenewalChoice.negotiateRaise &&
                              aggregate.renewalChoiceFor(
                                    assignment.engineerId,
                                  ) !=
                                  choice &&
                              aggregate.state.salesRemaining <= 0
                          ? null
                          : (_) => _apply(
                              aggregate.setRenewalChoice(
                                assignment.engineerId,
                                choice,
                              ),
                            ),
                    ),
                ],
              ),
              if (aggregate.renewalChoiceFor(assignment.engineerId) ==
                  PublicDemoRenewalChoice.negotiateRaise)
                Text(
                  '交渉が通らなくても同条件の更新を申し込みます'
                  '（終了しやすさは同条件で更新と同じ）。通らないと客先との関係が下がります'
                  '（会社の信頼度・担当者との関係は下がりません）。',
                  key: Key(
                    'public-demo-renewal-fallback-${assignment.engineerId}',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ),
    ]);
  }

  Widget _satisfaction(BuildContext context) {
    final satisfaction = aggregate.satisfactionByEngineerId;
    final warnings = aggregate.management.warningMonths;
    return _block('社員の満足度（1on1は行動1回、1人につき月1回）', [
      for (final engineer in aggregate.workflow.engineers)
        Row(
          children: [
            Expanded(
              child: Text(
                '${engineer.name}　${satisfaction[engineer.id] ?? 50}'
                '（${PublicDemoSatisfaction.labelFor(satisfaction[engineer.id] ?? 50)}）'
                '${warnings.containsKey(engineer.id) ? '　退職の予兆：${publicDemoMonthLabel(warnings[engineer.id]! + PublicDemoSatisfaction.graceMonths)}末までに35以上へ' : ''}',
                style: const TextStyle(fontSize: 12),
              ),
            ),
            TextButton(
              key: Key('public-demo-one-on-one-${engineer.id}'),
              // 1on1ミニゲーム（2026-12-19）: 3問で聞き方を選ぶ画面を開く.
              onPressed: aggregate.canPlayOneOnOne(engineer.id)
                  ? () => showPublicDemoOneOnOne(
                      context,
                      engineerId: engineer.id,
                      currentGame: () => aggregate,
                      commit: onCommit,
                    )
                  : null,
              child: Text(
                aggregate.oneOnOnePending(engineer.id) ? '1on1の続き' : '1on1',
              ),
            ),
          ],
        ),
    ]);
  }

  Widget _teamProjects() {
    final state = aggregate.state;
    return _block('リード案件・チーム案件', [
      for (final kind in PublicDemoTeamProjectKind.values)
        () {
          final members = PublicDemoTeamProject.suggestedMembers(
            state: state,
            workflow: aggregate.workflow,
            kind: kind,
          );
          final blockers = aggregate.teamProjectBlockers(
            kind,
            members ?? const [],
          );
          final tier = PublicDemoTeamProject.tierFor(kind);
          final won = aggregate.management.hasWon(kind);
          final status = won
              ? '受注済み'
              : members == null
              ? '${tier.headcount}名（Lv${tier.requiredLevel}のリーダーを含む）がそろっていない'
              : blockers.isEmpty
              ? '${members.map(_nameOf).join('・')}で提案できる'
                    '（受注見込み${PublicDemoTeamProject.chanceFor(state: state, kind: kind, memberIds: members)}%）'
              : blockers.join('、');
          return Row(
            children: [
              Expanded(
                child: Text(
                  '${kind.label}（${publicDemoMonthLabel(tier.availableFromMonth)}から・'
                  '${tier.short}／${publicDemoManYen(tier.minRate)}〜/人）：$status',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              TextButton(
                key: Key('public-demo-propose-${kind.name}'),
                onPressed: members != null && blockers.isEmpty
                    ? () => _apply(aggregate.proposeTeamProject(kind, members))
                    : null,
                child: const Text('提案'),
              ),
            ],
          );
        }(),
    ]);
  }

  Widget _salesRep() {
    final hiredMonth = aggregate.management.salesRepHiredMonth;
    final transferName = aggregate.transferredSalesName;
    final transferMonth = transferName == null
        ? null
        : aggregate.management.salesTransfers.entries
              .where(
                (entry) => !aggregate.management.departures.any(
                  (d) => d.engineerId == entry.key,
                ),
              )
              .first
              .value;
    final text = transferMonth != null && hiredMonth == null
        ? '${publicDemoMonthLabel(transferMonth)}に$transferNameを営業へ配置転換済み'
        : hiredMonth == null
        ? '3名まで。月給18〜40万円（能力しだい）、'
              '入社した翌月から毎月の行動回数+1〜3、'
              '新規契約の単価・更新交渉・担当者との関係が有利になる（2人目以降は効きが小さい）。'
              '募集が開いた後、営業職の求人を出すと応募が来ることがある'
              '（面接で能力が分かる。${publicDemoMonthLabel(PublicDemoSalesRep.lastHireMonth)}まで）'
        : [
            '${publicDemoMonthLabel(hiredMonth)}に${aggregate.salesRepName}を採用済み',
            for (final member in aggregate.salesTeam.members)
              '${publicDemoMonthLabel(member.hiredMonth)}に${member.name}を採用済み',
          ].join('\n');
    // 営業の成績と評価（Owner決定 2026-12-20）.
    final prospect = aggregate.clientBook.prospect;
    final people = PublicDemoSalesReview.peopleIn(
      aggregate.management,
      aggregate.state.month,
    );
    return _block('営業担当', [
      Text(text, style: const TextStyle(fontSize: 12)),
      for (final person in people)
        if (person.id == PublicDemoHiyori.personId &&
            aggregate.hiyori.path != PublicDemoHiyoriPath.sales)
          Padding(
            key: Key('public-demo-sales-record-${person.id}'),
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${person.name}（${aggregate.hiyoriTitle}・月給${formatYen(person.salary)}）\n'
              '評価の目安：${aggregate.salesGradeOf(person.id).label}'
              '（${aggregate.salesRecordLineOf(person.id, (_) => '')}・2月に給与を見直す）',
              style: const TextStyle(fontSize: 12),
            ),
          )
        else
          Padding(
            key: Key('public-demo-sales-record-${person.id}'),
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${person.name}（月給${formatYen(person.salary)}・'
              '${person.profile.summary}）\n'
              '成績　①新規開拓 ${aggregate.salesRecordOf(person.id)[0]}社'
              '${prospect == null ? '' : '（開拓中：${aggregate.state.month - prospect.startedMonth + 1}か月目）'}'
              '　②信頼関係 +${aggregate.salesRecordOf(person.id)[1]}'
              '　③案件に提案する 通過${aggregate.salesRecordOf(person.id)[2]}・参画${aggregate.salesRecordOf(person.id)[3]}\n'
              '評価の目安：${aggregate.salesGradeOf(person.id).label}'
              '（${PublicDemoSalesReview.pointsOf(aggregate.salesRecordOf(person.id))}点・2月に給与を見直す）'
              '${aggregate.salesIsUnhappy(person.id) ? '\n成績がよいのに据え置かれ、不満がたまっている（退職の予兆）' : ''}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
    ]);
  }

  Widget _archetypes(
    List<PublicDemoCandidateArchetype> archetypes,
  ) => _block('応募者のスキルシートと面談メモ', [
    for (final archetype in archetypes)
      // The sales card paints its own surface colour, so the tile needs
      // a Material of its own for its ink to show. The PageStorageKey keeps
      // the tile's open/closed memory apart from the sales tab's own scroll
      // offset, which would otherwise share its storage slot.
      Material(
        key: PageStorageKey('public-demo-archetype-tile-${archetype.key}'),
        type: MaterialType.transparency,
        child: ExpansionTile(
          key: Key('public-demo-archetype-${archetype.key}'),
          tilePadding: EdgeInsets.zero,
          title: Text(
            '${archetype.name}（${archetype.age}歳・${archetype.label}）',
            style: const TextStyle(fontSize: 13),
          ),
          subtitle: Text(
            '${archetype.resumeSummary}　${PublicDemoAnnualIncome.requestedLabel(archetype.requestedMonthlySalary)}',
            style: const TextStyle(fontSize: 12),
          ),
          children: [
            for (final line in archetype.skillSheet) _bullet(line),
            const SizedBox(height: 4),
            for (final line in archetype.interviewNotes) _bullet('面談：$line'),
          ],
        ),
      ),
  ]);

  Widget _bullet(String text) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text('・$text', style: const TextStyle(fontSize: 12)),
    ),
  );

  Widget _events(List<PublicDemoManagementEvent> events) => _block('最近の出来事', [
    for (final event in events.reversed.take(8))
      _bullet('${publicDemoMonthLabel(event.month)}：${event.text}'),
  ]);
}
