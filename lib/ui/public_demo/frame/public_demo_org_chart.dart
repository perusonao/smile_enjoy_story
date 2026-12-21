import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_organization.dart';
import 'public_demo_face.dart';

/// 組織図（Owner決定 2026-12-20）.
///
/// 1画面（スクロールなし）で、グループごとに顔・役職・状態（好調／普通／
/// 不調）を色で見せる。グループを押すと詳細（メンバー・リーダー・手当・
/// 昇進・降格・解散）が開く。表示のたびに集約から読み直す.
class PublicDemoOrgColors {
  const PublicDemoOrgColors._();

  static const Color good = Color(0xFF2E7D32);
  static const Color normal = Color(0xFF546E7A);
  static const Color bad = Color(0xFFD84315);

  static Color of(PublicDemoOrgState state) => switch (state) {
    PublicDemoOrgState.good => good,
    PublicDemoOrgState.normal => normal,
    PublicDemoOrgState.bad => bad,
  };

  static PublicDemoMouth mouthOf(PublicDemoOrgState state) => switch (state) {
    PublicDemoOrgState.good => PublicDemoMouth.smile,
    PublicDemoOrgState.normal => PublicDemoMouth.flat,
    PublicDemoOrgState.bad => PublicDemoMouth.frown,
  };
}

Future<void> showPublicDemoOrgChart(
  BuildContext context, {
  required PublicDemoAggregate Function() read,
  required void Function(PublicDemoAggregate next) commit,
}) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    constraints: BoxConstraints(
      maxHeight: height > 0 ? height * 0.96 : double.infinity,
    ),
    builder: (_) => PublicDemoOrgChartSheet(read: read, commit: commit),
  );
}

class PublicDemoOrgChartSheet extends StatefulWidget {
  const PublicDemoOrgChartSheet({
    super.key,
    required this.read,
    required this.commit,
  });

  final PublicDemoAggregate Function() read;
  final void Function(PublicDemoAggregate next) commit;

  @override
  State<PublicDemoOrgChartSheet> createState() =>
      _PublicDemoOrgChartSheetState();
}

class _PublicDemoOrgChartSheetState extends State<PublicDemoOrgChartSheet> {
  PublicDemoAggregate get _a => widget.read();

  void _do(PublicDemoAggregate next) {
    if (!identical(next, _a)) widget.commit(next);
    setState(() {});
  }

  Future<void> _openGroup(String groupId) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.94,
      ),
      builder: (_) => PublicDemoOrgGroupSheet(
        groupId: groupId,
        read: widget.read,
        commit: widget.commit,
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _assign(PublicDemoOrgPerson person) async {
    final a = _a;
    final groups = a.organization.ofField(person.field).toList();
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('${person.name}の配属先', style: const TextStyle(fontSize: 15)),
        children: [
          for (final g in groups)
            SimpleDialogOption(
              key: Key('org-assign-${g.id}'),
              onPressed: () => Navigator.pop(ctx, g.id),
              child: Text('${g.name}に入れる（${g.memberIds.length}人）'),
            ),
          if (a.organization.groups.length < PublicDemoOrgRules.maxGroups)
            SimpleDialogOption(
              key: const Key('org-assign-new'),
              onPressed: () => Navigator.pop(ctx, 'new'),
              child: Text('新しい${person.field.label}のグループを作る'),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    _do(
      choice == 'new'
          ? a.createOrgGroup(person.field, memberIds: [person.id])
          : a.assignToOrgGroup(choice, person.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    final scheme = Theme.of(context).colorScheme;
    final block = a.orgBlockReason;
    final statuses = a.orgStatuses;
    final names = {for (final p in a.orgRoster) p.id: p};
    final alerts = a.orgAlerts;
    final unassigned = [
      for (final p in a.orgRoster)
        if (a.organization.groupOf(p.id) == null) p,
    ];
    return SafeArea(
      child: Padding(
        key: const Key('public-demo-org-chart-sheet'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.account_tree, size: 22),
                const SizedBox(width: 6),
                const Text(
                  '組織図',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 8),
                Text(
                  '社員${a.orgHeadcount}人・グループ${a.organization.groups.length}/${PublicDemoOrgRules.maxGroups}',
                  style: const TextStyle(fontSize: 12),
                ),
                const Spacer(),
                IconButton(
                  key: const Key('org-chart-close'),
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            if (block != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  block,
                  style: TextStyle(fontSize: 12, color: scheme.error),
                ),
              ),
            if (alerts.isNotEmpty)
              Container(
                key: const Key('org-chart-alerts'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  alerts.take(2).join('\n'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (statuses.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        'まだグループがありません。下の「未配属」の顔を押して、職種ごとにグループを作りましょう。\n'
                        'リーダーを置くと、開発は満足度・定着、営業は開拓・関係構築、総務は制度の効きが変わります。',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  for (final s in statuses)
                    _GroupCard(
                      status: s,
                      people: names,
                      onTap: () => _openGroup(s.group.id),
                    ),
                ],
              ),
            ),
            if (unassigned.isNotEmpty) ...[
              const Text(
                '未配属（顔を押して配属）',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final p in unassigned)
                    InkWell(
                      key: Key('org-unassigned-${p.id}'),
                      onTap: block != null ? null : () => _assign(p),
                      child: SizedBox(
                        width: 46,
                        child: Column(
                          children: [
                            PublicDemoFace(
                              personId: p.id,
                              size: 30,
                              ringColor: scheme.outline,
                            ),
                            Text(
                              '${p.field.label}・${p.name.split(RegExp(r'[ 　]+')).first}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 9.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.status,
    required this.people,
    required this.onTap,
  });

  final PublicDemoGroupStatus status;
  final Map<String, PublicDemoOrgPerson> people;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = status.group;
    final color = PublicDemoOrgColors.of(status.state);
    final leader = people[g.leaderId];
    final members = [
      for (final id in g.memberIds)
        if (people[id] != null) people[id]!,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: color.withValues(alpha: 0.10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color, width: 1.4),
        ),
        child: InkWell(
          key: Key('org-group-${g.id}'),
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        status.onLeave ? '休職中' : status.state.label,
                        key: Key('org-state-${g.id}'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      g.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      leader == null || g.title == null
                          ? 'リーダーなし'
                          : '${g.title}・${leader.name.split(RegExp(r'[ 　]+')).first}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    for (final p in members.take(8))
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            PublicDemoFace(
                              personId: p.id,
                              size: 30,
                              mouth: PublicDemoOrgColors.mouthOf(status.state),
                              ringColor: p.id == g.leaderId
                                  ? const Color(0xFFF9A825)
                                  : color,
                            ),
                            if (p.id == g.leaderId)
                              const Positioned(
                                right: -3,
                                top: -5,
                                child: Icon(
                                  Icons.workspace_premium,
                                  size: 14,
                                  color: Color(0xFFF9A825),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (members.length > 8)
                      Text(
                        '+${members.length - 8}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    const Spacer(),
                    Text(
                      '${members.length}/${PublicDemoOrgRules.spanOf(g.rank)}人'
                      '${g.allowance > 0 ? '・手当${g.allowance ~/ 10000}万' : ''}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// グループの詳細（メンバー・リーダー・手当・昇進・降格・解散）.
class PublicDemoOrgGroupSheet extends StatefulWidget {
  const PublicDemoOrgGroupSheet({
    super.key,
    required this.groupId,
    required this.read,
    required this.commit,
  });

  final String groupId;
  final PublicDemoAggregate Function() read;
  final void Function(PublicDemoAggregate next) commit;

  @override
  State<PublicDemoOrgGroupSheet> createState() =>
      _PublicDemoOrgGroupSheetState();
}

class _PublicDemoOrgGroupSheetState extends State<PublicDemoOrgGroupSheet> {
  PublicDemoAggregate get _a => widget.read();

  void _do(PublicDemoAggregate next) {
    if (!identical(next, _a)) widget.commit(next);
    setState(() {});
  }

  Future<void> _confirmDemote(PublicDemoOrgGroup g) async {
    final a = _a;
    final explainBlock = a.orgExplainBlockReason(g.id);
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('降格します', style: TextStyle(fontSize: 15)),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              '本人の満足度が大きく下がります。理由を1on1で伝えると軽くなります（行動を1つ使います）。',
              style: TextStyle(fontSize: 12.5),
            ),
          ),
          SimpleDialogOption(
            key: const Key('org-demote-explain'),
            onPressed: explainBlock != null
                ? null
                : () => Navigator.pop(ctx, 'explain'),
            child: Text(
              explainBlock == null
                  ? '理由を1on1で伝えて降格する'
                  : '理由を伝える（$explainBlock）',
            ),
          ),
          SimpleDialogOption(
            key: const Key('org-demote-plain'),
            onPressed: () => Navigator.pop(ctx, 'plain'),
            child: const Text('伝えずに降格する'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('やめる'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    _do(_a.demoteOrgLeader(g.id, explain: choice == 'explain'));
  }

  Future<void> _confirmDissolve(PublicDemoOrgGroup g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${g.name}を解散しますか', style: const TextStyle(fontSize: 15)),
        content: const Text(
          'メンバーは未配属に戻ります。リーダーの満足度が下がります。',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('やめる'),
          ),
          TextButton(
            key: const Key('org-dissolve-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('解散する'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    _do(_a.dissolveOrgGroup(g.id));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    final g = a.organization.groupById(widget.groupId);
    if (g == null) {
      return const SafeArea(
        child: Padding(padding: EdgeInsets.all(24), child: Text('グループがありません')),
      );
    }
    final status = a.orgStatusOf(g.id)!;
    final color = PublicDemoOrgColors.of(status.state);
    final people = {for (final p in a.orgRoster) p.id: p};
    final scheme = Theme.of(context).colorScheme;
    final blocked = a.orgBlockReason != null;
    final promoteBlock = a.orgPromoteBlockReason(g.id);
    final free = a.orgUnassigned(g.field);
    return SafeArea(
      child: Padding(
        key: Key('public-demo-org-group-sheet-${g.id}'),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.onLeave ? '休職中' : status.state.label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  g.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Text(_effectLine(g.field), style: const TextStyle(fontSize: 11.5)),
            const SizedBox(height: 4),
            Text(
              '人数 ${g.memberIds.length}（目安${PublicDemoOrgRules.spanOf(g.rank)}人）'
              '・リーダーの負荷 ${'●' * status.load.clamp(0, 8)}${'○' * (8 - status.load.clamp(0, 8))}'
              '${status.unfair ? '・手当が少なく不満' : ''}',
              key: const Key('org-group-load'),
              style: TextStyle(
                fontSize: 11.5,
                color: status.load >= PublicDemoOrgRules.strainLoad
                    ? PublicDemoOrgColors.bad
                    : null,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (final id in g.memberIds)
                    if (people[id] != null)
                      _memberRow(a, g, people[id]!, blocked),
                  if (free.isNotEmpty && !blocked) ...[
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        '未配属から入れる',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final p in free)
                          ActionChip(
                            key: Key('org-add-${p.id}'),
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              p.name,
                              style: const TextStyle(fontSize: 11),
                            ),
                            onPressed: () =>
                                _do(a.assignToOrgGroup(g.id, p.id)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 10),
            const Text(
              'リーダー手当（月・1人）',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final tier in PublicDemoOrgRules.allowanceTiers)
                  ChoiceChip(
                    key: Key('org-allowance-$tier'),
                    visualDensity: VisualDensity.compact,
                    selected: g.allowance == tier,
                    label: Text(
                      tier == 0 ? 'なし' : '${tier ~/ 10000}万円',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onSelected: blocked
                        ? null
                        : (_) => _do(a.setOrgAllowance(g.id, tier)),
                  ),
              ],
            ),
            Text(
              g.allowance == 0
                  ? '払わないとリーダーの不満がたまります。'
                  : '人件費が月${(g.allowance * 115 ~/ 100) ~/ 10000}万円ほど増えます。',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonal(
                    key: const Key('org-promote'),
                    onPressed: promoteBlock != null
                        ? null
                        : () => _do(a.promoteOrgLeader(g.id)),
                    child: Text(
                      promoteBlock == null
                          ? '昇進（${PublicDemoOrgRules.titleOf(g.rank + 1)}へ）'
                          : '昇進',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('org-demote'),
                    onPressed: a.orgDemoteBlockReason(g.id) != null
                        ? null
                        : () => _confirmDemote(g),
                    child: const Text('降格', style: TextStyle(fontSize: 12.5)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('org-dissolve'),
                    onPressed: blocked ? null : () => _confirmDissolve(g),
                    child: const Text('解散', style: TextStyle(fontSize: 12.5)),
                  ),
                ),
              ],
            ),
            if (promoteBlock != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '昇進できない: $promoteBlock',
                  key: const Key('org-promote-block'),
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _memberRow(
    PublicDemoAggregate a,
    PublicDemoOrgGroup g,
    PublicDemoOrgPerson p,
    bool blocked,
  ) {
    final isLeader = g.leaderId == p.id;
    final fit = a.orgFitViewOf(p.id, g.field);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          PublicDemoFace(
            personId: p.id,
            size: 28,
            ringColor: isLeader ? const Color(0xFFF9A825) : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isLeader ? '${g.title}・${p.name}' : p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isLeader ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
                Text(
                  'リーダー適性 ${fit.label}（分かった${fit.known}/3）',
                  key: Key('org-fit-${p.id}'),
                  style: const TextStyle(fontSize: 10.5),
                ),
              ],
            ),
          ),
          if (!isLeader)
            TextButton(
              key: Key('org-leader-${p.id}'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              onPressed: blocked ? null : () => _do(a.setOrgLeader(g.id, p.id)),
              child: const Text('リーダーに', style: TextStyle(fontSize: 12)),
            ),
          IconButton(
            key: Key('org-remove-${p.id}'),
            visualDensity: VisualDensity.compact,
            tooltip: '外す',
            icon: const Icon(Icons.person_remove_outlined, size: 18),
            onPressed: blocked ? null : () => _do(a.removeFromOrgGroup(p.id)),
          ),
        ],
      ),
    );
  }

  static String _effectLine(PublicDemoOrgField field) => switch (field) {
    PublicDemoOrgField.dev =>
      '開発部のリーダー: 満足度・定着・面談通過・分野経験の共有に効く（適性＝交渉力・社交性・忍耐力）',
    PublicDemoOrgField.sales => '営業部のリーダー: 営業成績と開拓・関係構築に効く（適性＝交渉力・社交性・提案力）',
    PublicDemoOrgField.admin =>
      '総務部のリーダー: 制度・福利厚生・帰社日の効果と満足度の下支えに効く（適性＝社交性・忍耐力・素行）',
  };
}
