import '../../../game/public_demo/public_demo_numbers.dart';
import '../../../game/public_demo/public_demo_exact_man.dart';
import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_age.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_employee_traits.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_nurture.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import 'public_demo_frame_display.dart';

/// 育成ボード（Owner決定 2026-12-18、第2弾）: 会社として決める育成まわり.
///
/// - 教育（ゲーム発展国++）: 毎月かける教育方針.
/// - スカウト（Football Manager）: 応募者を面接の前に見に行く.
/// - BP試用（Football Manager）: 協力会社の人を試した結果と、また頼む会社.
/// - 契約と給与（Software Inc.／Football Manager）: 契約の質・専門適性・
///   契約延長の時期・給与構造.
Future<void> showPublicDemoNurtureBoard(
  BuildContext context, {
  required PublicDemoAggregate Function() read,
  required void Function(PublicDemoAggregate next) commit,
}) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxHeight: height > 0 ? height * 0.9 : double.infinity,
    ),
    builder: (_) => PublicDemoNurtureBoard(read: read, commit: commit),
  );
}

enum _BoardTab { education, scout, bp, contract }

class PublicDemoNurtureBoard extends StatefulWidget {
  const PublicDemoNurtureBoard({
    super.key,
    required this.read,
    required this.commit,
  });

  final PublicDemoAggregate Function() read;
  final void Function(PublicDemoAggregate next) commit;

  @override
  State<PublicDemoNurtureBoard> createState() => _PublicDemoNurtureBoardState();
}

class _PublicDemoNurtureBoardState extends State<PublicDemoNurtureBoard> {
  _BoardTab _tab = _BoardTab.education;

  PublicDemoAggregate get _a => widget.read();

  void _do(PublicDemoAggregate next) {
    if (!identical(next, _a)) {
      widget.commit(next);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget tab(_BoardTab value, String label) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: ChoiceChip(
          key: Key('public-demo-board-tab-${value.name}'),
          label: SizedBox(
            width: double.infinity,
            // 幅に入らない文字は縮める（右端を欠けさせない）.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: const TextStyle(fontSize: 12),
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
          labelPadding: EdgeInsets.zero,
          selected: _tab == value,
          // 印を出すと、360幅で「契約と給与」が欠ける（選択は色で分かる）.
          showCheckmark: false,
          onSelected: (_) => setState(() => _tab = value),
        ),
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('public-demo-nurture-board'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '育成ボード',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                tab(_BoardTab.education, '教育'),
                tab(_BoardTab.scout, 'スカウト'),
                tab(_BoardTab.bp, 'BP試用'),
                tab(_BoardTab.contract, '契約と給与'),
              ],
            ),
            const SizedBox(height: 8),
            switch (_tab) {
              _BoardTab.education => _education(),
              _BoardTab.scout => _scout(),
              _BoardTab.bp => _bp(),
              _BoardTab.contract => _contract(),
            },
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('public-demo-nurture-board-close'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('閉じる'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _note(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12, color: Colors.black54),
    ),
  );

  // ---- 教育 ----

  Widget _education() {
    final a = _a;
    Widget card(PublicDemoEducationPolicy? policy) {
      final selected = a.nurture.education == policy;
      final reason = a.educationBlockReason(policy);
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: OutlinedButton(
          key: Key('public-demo-education-${policy?.name ?? 'none'}'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            alignment: Alignment.centerLeft,
            backgroundColor: selected ? const Color(0xFFE3F2FD) : null,
          ),
          onPressed: selected || reason != null
              ? null
              : () => _do(a.setEducation(policy)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                policy == null
                    ? '教育なし${selected ? '（今の方針）' : ''}'
                    : '${policy.label}（毎月${publicDemoManYen(a.educationMonthlyCost)}・月末に支払い）'
                          '${selected ? '（今の方針）' : ''}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                policy == null
                    ? '費用はかからない。成長は特訓と出来事だけ'
                    : policy.effect,
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _note('毎月の締めで費用を払い、全員の成長ポイントがじわじわ貯まる。素質のある人ほど速い。'),
        card(null),
        card(PublicDemoEducationPolicy.tech),
        card(PublicDemoEducationPolicy.people),
      ],
    );
  }

  // ---- スカウト ----

  Widget _scout() {
    final a = _a;
    final applicants = [
      for (final p in a.workflow.applicants)
        if (p.stage == PublicDemoApplicantStage.applied ||
            p.stage == PublicDemoApplicantStage.resumeReviewed)
          p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _note(
          '面接の前に、行動1回と${publicDemoManYen(a.scoutCostYen)}（月末に支払い）'
          'で人を見に行く。得意な技術・向上心・素行がうっすら分かり、素質が見える。',
        ),
        if (applicants.isEmpty) _note('いまスカウトできる応募者はいない。'),
        for (final p in applicants)
          _scoutRow(
            a,
            p.id,
            p.name,
            PublicDemoAge.summaryAt(p.resumeSummary, a.ageOfApplicant(p)),
          ),
      ],
    );
  }

  Widget _scoutRow(
    PublicDemoAggregate a,
    String id,
    String name,
    String summary,
  ) {
    final reason = a.scoutBlockReason(id);
    final scouted = a.nurture.scouted.contains(id);
    final known = a.traitKnowledgeOf(id);
    final traits = a.traitsOf(id);
    final seen = [
      for (final trait in PublicDemoTrait.displayOrder)
        if (known.clarityOf(trait) != null)
          '${trait.label}${traits.bandOf(trait).label}そう',
    ];
    return Container(
      key: Key('public-demo-scout-$id'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FA),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name　$summary',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (scouted)
                  Text(
                    [
                      ...seen,
                      if (a.nurture.knowsHidden(id, PublicDemoHiddenStat.talent))
                        PublicDemoHidden.phrase(
                          PublicDemoHiddenStat.talent,
                          a.hiddenLevelOf(id, PublicDemoHiddenStat.talent),
                        ),
                    ].join('・'),
                    key: Key('public-demo-scout-report-$id'),
                    style: const TextStyle(fontSize: 11),
                  )
                else if (reason != null)
                  Text(
                    reason,
                    style: const TextStyle(fontSize: 11, color: Colors.black45),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          FilledButton(
            key: Key('public-demo-scout-button-$id'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: reason != null ? null : () => _do(a.scoutApplicant(id)),
            child: Text(scouted ? 'スカウト済み' : 'スカウト'),
          ),
        ],
      ),
    );
  }

  // ---- BP試用 ----

  /// 始まる前・終わった契約は期間、続いている契約は残り（ほかの画面と同じ）.
  static String _bpTerm(int month, int start, int end) {
    if (start > month) {
      return '${publicDemoMonthLabel(start)}から・'
          '${PublicDemoContractPeriod.endLabel(end)}';
    }
    return end < month
        ? PublicDemoContractPeriod.endLabel(end)
        : PublicDemoContractPeriod.remainingLabel(month, end);
  }

  Widget _bp() {
    final a = _a;
    final trials = a.bpTrials;
    final month = a.state.month;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _note(
          '協力会社（BP）の人を案件に提案してみた結果。気に入った会社は「また頼む」にすると、'
          '次からその会社の人の面談の見込みが+${PublicDemoBpTrial.favoriteBonus}%。',
        ),
        if (trials.isEmpty) _note('まだ試したBPはいない（BPの人を案件に提案すると、ここに出る）。'),
        for (final t in trials)
          Container(
            key: Key('public-demo-bp-trial-${t.contract.companyName}'),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7FA),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${t.contract.companyName}（${t.contract.name}）',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '契約の質 ${t.grade.label}・${t.contract.projectName}・'
                        '${_bpTerm(month, t.contract.startMonth, t.contract.endMonth)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                FilledButton(
                  key: Key('public-demo-bp-favorite-${t.contract.companyName}'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: t.favorite ? Colors.black54 : null,
                  ),
                  onPressed: () => _do(
                    a.setBpFavorite(t.contract.companyName, on: !t.favorite),
                  ),
                  child: Text(t.favorite ? '外す' : 'また頼む'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ---- 契約と給与 ----

  Widget _contract() {
    final a = _a;
    final month = a.state.month;
    final rows = <(int, Widget)>[];
    var salaryTotal = 0;
    var revenueTotal = 0;
    for (final e in a.workflow.engineers) {
      final quality = a.contractQualityOf(e.id);
      final salary = PublicDemoSatisfaction.salaryWithRaiseOf(
        state: a.state,
        workflow: a.workflow,
        engineerId: e.id,
        month: month,
      );
      // 1人ずつの表示を足した値と合うように、丸めてから足す.
      if (salary != null) {
        salaryTotal += PublicDemoNumbers.sumYen([(salary * 1.15).round()]);
      }
      if (quality != null) revenueTotal += quality.rate;
      final left = quality?.monthsLeft;
      rows.add((
        left ?? 99,
        Container(
          key: Key('public-demo-contract-row-${e.id}'),
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${e.name}　待遇要求：${a.payDemandOf(e.id).label}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (quality != null) ...[
                Text(
                  '契約の質 ${quality.grade.label}・${quality.projectName}・'
                  '専門適性 ${quality.category.trait.label}'
                  '${PublicDemoContractGrade.fitMark(quality.fit)}',
                  style: const TextStyle(fontSize: 11),
                ),
                Text(
                  '契約更新：${PublicDemoExtensionTiming.label(quality.monthsLeft ?? 99, month: a.state.month)}',
                  key: Key('public-demo-extension-${e.id}'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                        (quality.monthsLeft ?? 99) <=
                            PublicDemoExtensionTiming.talkWindowMonths
                        ? FontWeight.w700
                        : null,
                    color:
                        (quality.monthsLeft ?? 99) <=
                            PublicDemoExtensionTiming.talkWindowMonths
                        ? const Color(0xFFEF6C00)
                        : null,
                  ),
                ),
              ] else
                const Text('待機中・参画決定（契約の質はまだない）', style: TextStyle(fontSize: 11)),
              if (salary != null)
                Text(
                  '給与${publicDemoExactManYen(salary)}→会社の負担${publicDemoManYen((salary * 1.15).round())}'
                  '${quality == null ? '' : '／売上${publicDemoManYen(quality.rate)}'}',
                  style: const TextStyle(fontSize: 11),
                ),
            ],
          ),
        ),
      ));
    }
    rows.sort((x, y) => x.$1.compareTo(y.$1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _note(
          '契約が終わる月の${PublicDemoExtensionTiming.talkWindowMonths}か月前から「延長の話し合いの時期」。'
          '契約の質は、専門適性・単価・取引先との関係・本人の気持ちで決まる。',
        ),
        Container(
          key: const Key('public-demo-salary-structure'),
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F5E9),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '今月の給与構造：社員の負担 ${publicDemoManYen(salaryTotal)}'
            '（給与+社会保険など15%）／参画中の売上 ${publicDemoManYen(revenueTotal)}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        for (final row in rows) row.$2,
      ],
    );
  }
}
