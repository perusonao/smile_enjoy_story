part of 'public_demo_aggregate.dart';

/// 組織編成に出てくる人（職種つき）.
class PublicDemoOrgPerson {
  const PublicDemoOrgPerson({
    required this.id,
    required this.name,
    required this.field,
    required this.isEngineer,
  });

  final String id;
  final String name;
  final PublicDemoOrgField field;

  /// 名簿のエンジニア（満足度・退職予兆の対象）. 営業担当・ひよりは false.
  final bool isEngineer;
}

/// リーダー適性の見え方（分かった分だけ）.
class PublicDemoOrgFitView {
  const PublicDemoOrgFitView({
    required this.known,
    required this.clear,
    required this.band,
  });

  /// 分かったパラメータの数（うっすらを含む. 0〜3）.
  final int known;

  /// はっきり分かったパラメータの数（0〜3）.
  final int clear;

  /// 分かった分からの見立て（何も分からなければ null）.
  final PublicDemoLeaderFit? band;

  bool get sure => clear >= 3;

  /// 「高」「中？」「？」.
  String get label =>
      band == null ? '？' : (sure ? band!.label : '${band!.label}？');
}

/// 組織編成（Owner決定 2026-12-20）の集約コマンド.
///
/// - 社員が [PublicDemoOrgRules.openHeadcount] 人になると開く. 開いたあとは
///   社員が減っても組織は残る.
/// - グループは職種ごと（開発・営業・総務）. リーダーは同じ職種の中から選ぶ.
/// - 編成・手当・昇進は行動を使わない. 降格の理由を1on1で伝えるときだけ
///   1on1の行動を使う.
extension PublicDemoOrganizationCommands on PublicDemoAggregate {
  PublicDemoOrganization get organization => management.journey.organization;

  /// [month] の組織に出てくる人（会社の社員）.
  List<PublicDemoOrgPerson> orgRosterFor(int month) {
    final m = management;
    final team = m.journey.salesTeam;
    final hiyori = m.journey.hiyori;
    return [
      for (final e in workflow.engineers)
        PublicDemoOrgPerson(
          id: e.id,
          name: e.name,
          field: m.isTransferredToSales(e.id)
              ? PublicDemoOrgField.sales
              : PublicDemoOrgField.dev,
          isEngineer: true,
        ),
      if (m.hiredSalesRepActiveIn(month))
        PublicDemoOrgPerson(
          id: PublicDemoSalesRep.personId,
          name: salesRepName,
          field: PublicDemoOrgField.sales,
          isEngineer: false,
        ),
      for (final member in team.activeIn(month))
        PublicDemoOrgPerson(
          id: member.id,
          name: member.name,
          field: PublicDemoOrgField.sales,
          isEngineer: false,
        ),
      PublicDemoOrgPerson(
        id: PublicDemoHiyori.personId,
        name: '佐倉 ひより',
        field: switch (hiyori.path) {
          PublicDemoHiyoriPath.sales => PublicDemoOrgField.sales,
          PublicDemoHiyoriPath.manager => PublicDemoOrgField.dev,
          _ => PublicDemoOrgField.admin,
        },
        isEngineer: false,
      ),
    ];
  }

  List<PublicDemoOrgPerson> get orgRoster => orgRosterFor(state.month);

  /// 会社の人数（組織編成が開く数え方）.
  int get orgHeadcount => orgRoster.length;

  /// 組織編成が開いているか（一度開いたら、人数が減っても残る）.
  bool get orgOpen =>
      orgHeadcount >= PublicDemoOrgRules.openHeadcount || !organization.isEmpty;

  PublicDemoOrgPerson? orgPersonOf(String id) =>
      orgRoster.where((p) => p.id == id).firstOrNull;

  /// 組織編成を触れない理由（触れるなら null）.
  String? get orgBlockReason {
    if (state.isCloseBlocked) return '年度が終わっています';
    if (!orgOpen) {
      return '社員が${PublicDemoOrgRules.openHeadcount}人になると組織編成が開きます';
    }
    return null;
  }

  /// どのグループにも入っていない [field] の人.
  List<PublicDemoOrgPerson> orgUnassigned(PublicDemoOrgField field) => [
    for (final p in orgRoster)
      if (p.field == field && organization.groupOf(p.id) == null) p,
  ];

  // ---- 適性 ----

  Map<PublicDemoTrait, PublicDemoTraitBand> _orgBandsOf(String id) {
    final team = management.journey.salesTeam;
    PublicDemoTraitBand pro(PublicDemoTraitBand b) => b;
    if (id == PublicDemoHiyori.personId) {
      final stage = management.journey.hiyori.effectiveStageIn(state.month);
      return {
        PublicDemoTrait.sociability: PublicDemoTraitBand.high,
        PublicDemoTrait.patience: stage >= 3
            ? PublicDemoTraitBand.high
            : PublicDemoTraitBand.medium,
        PublicDemoTrait.conduct: stage >= 2
            ? PublicDemoTraitBand.high
            : PublicDemoTraitBand.medium,
        PublicDemoTrait.negotiation: stage >= 3
            ? PublicDemoTraitBand.high
            : PublicDemoTraitBand.medium,
        PublicDemoTrait.proposal: PublicDemoTraitBand.medium,
      };
    }
    PublicDemoSalesProfile? profile;
    if (id == PublicDemoSalesRep.personId) {
      profile = team.rep1Profile;
    } else {
      profile = team.members.where((m) => m.id == id).firstOrNull?.profile;
    }
    if (profile != null) {
      return {
        PublicDemoTrait.negotiation: pro(profile.negotiation),
        PublicDemoTrait.sociability: profile.sociability,
        PublicDemoTrait.proposal: profile.proposal,
      };
    }
    return traitsOf(id).bands;
  }

  /// [personId] を [field] のリーダーにしたときの適性点（真の値. 0〜6）.
  int orgFitOf(String personId, PublicDemoOrgField field) {
    final bands = _orgBandsOf(personId);
    return PublicDemoOrgRules.fitOf([
      for (final t in field.leaderTraits)
        bands[t] ?? PublicDemoTraitBand.medium,
    ]);
  }

  /// 画面に出す適性（分かった分だけ）. 営業担当・ひよりは同僚として
  /// 分かっているので、すべて分かった扱い.
  PublicDemoOrgFitView orgFitViewOf(String personId, PublicDemoOrgField field) {
    final person = orgPersonOf(personId);
    if (person != null && !person.isEngineer) {
      return PublicDemoOrgFitView(
        known: 3,
        clear: 3,
        band: PublicDemoOrgRules.fitBandOf(orgFitOf(personId, field)),
      );
    }
    final knowledge = management.knowledgeOf(personId);
    final bands = _orgBandsOf(personId);
    var known = 0;
    var clear = 0;
    var points = 0;
    for (final t in field.leaderTraits) {
      final c = knowledge.clarityOf(t);
      if (c == null) continue;
      known++;
      if (c == PublicDemoTraitClarity.clear) clear++;
      points += switch (bands[t] ?? PublicDemoTraitBand.medium) {
        PublicDemoTraitBand.high => 2,
        PublicDemoTraitBand.medium => 1,
        PublicDemoTraitBand.low => 0,
      };
    }
    return PublicDemoOrgFitView(
      known: known,
      clear: clear,
      band: known == 0
          ? null
          : PublicDemoOrgRules.fitBandOf((points * 3 / known).round()),
    );
  }

  // ---- 様子 ----

  List<PublicDemoGroupStatus> get orgStatuses =>
      PublicDemoOrgEffects.statusesIn(state, state.month, workflow: workflow);

  PublicDemoGroupStatus? orgStatusOf(String groupId) =>
      orgStatuses.where((s) => s.group.id == groupId).firstOrNull;

  /// 組織の気になる点（画面の一言・おすすめ行動）.
  List<String> get orgAlerts {
    if (!orgOpen) return const [];
    final alerts = <String>[];
    final names = {for (final p in orgRoster) p.id: p.name};
    for (final s in orgStatuses) {
      final g = s.group;
      final leader = names[g.leaderId] ?? '';
      if (s.onLeave) {
        alerts.add('${g.name}：$leaderさんが休職中');
      } else if (s.load >= PublicDemoOrgRules.strainLoad) {
        alerts.add('${g.name}：$leaderさんの負荷が重い');
      }
      if (s.over > 0)
        alerts.add(
          '${g.name}：人数が多すぎる（目安${PublicDemoOrgRules.spanOf(g.rank)}人）',
        );
      if (s.unfair) alerts.add('${g.name}：手当が他のグループより少ない');
    }
    if (organization.groups.isEmpty) alerts.add('組織を作れます（リーダーを置くと満足度や成果に効く）');
    return alerts;
  }

  // ---- 編成 ----

  PublicDemoAggregate _withOrganization(
    PublicDemoOrganization next, {
    PublicDemoManagementState? base,
    String? event,
    String? personId,
  }) {
    var m = (base ?? management);
    m = m.copyWith(
      journey: m.journey.copyWith(organization: _orgRefreshFit(next)),
    );
    if (event != null) {
      m = m.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.organization,
          engineerId: personId,
          text: event,
        ),
      );
    }
    return _copyWith(state: state.withManagement(m));
  }

  /// リーダーの適性の控えを今のパラメータで更新する.
  PublicDemoOrganization _orgRefreshFit(PublicDemoOrganization org) =>
      PublicDemoOrganization(
        groups: [
          for (final g in org.groups)
            g.leaderId == null
                ? g.copyWith(clearFit: true)
                : g.copyWith(fit: orgFitOf(g.leaderId!, g.field)),
        ],
        serial: org.serial,
      );

  /// 本人（エンジニアなら満足度、それ以外はグループの気分）に [delta] を足す.
  PublicDemoManagementState _orgLeaderDelta(
    PublicDemoManagementState m,
    PublicDemoOrgGroup group,
    String personId,
    int delta,
  ) {
    if (delta == 0) return m;
    if (workflow.engineers.any((e) => e.id == personId)) {
      return m.copyWith(
        satisfactionDeltas: {
          ...m.satisfactionDeltas,
          personId: (m.satisfactionDeltas[personId] ?? 0) + delta,
        },
      );
    }
    final org = m.journey.organization;
    final current = org.groupById(group.id);
    if (current == null) return m;
    return m.copyWith(
      journey: m.journey.copyWith(
        organization: org.replace(current.copyWith(mood: current.mood + delta)),
      ),
    );
  }

  String _orgNameOf(String id) => orgPersonOf(id)?.name ?? _engineerName(id);

  /// グループを作る（[memberIds] は同じ職種で、どのグループにも入っていない人）.
  PublicDemoAggregate createOrgGroup(
    PublicDemoOrgField field, {
    List<String> memberIds = const [],
  }) {
    if (orgBlockReason != null) return this;
    if (organization.groups.length >= PublicDemoOrgRules.maxGroups) return this;
    final free = orgUnassigned(field).map((p) => p.id).toSet();
    final ids = [
      for (final id in memberIds)
        if (free.contains(id)) id,
    ];
    if (ids.isEmpty) return this;
    final group = PublicDemoOrgGroup(
      id: 'org-${organization.serial + 1}',
      field: field,
      createdMonth: state.month,
      memberIds: ids,
    );
    return _withOrganization(
      organization.withGroup(group),
      event: '${group.name}を作った（${ids.length}人）',
    );
  }

  /// [personId] を [groupId] に入れる（ほかのグループにいれば移す）.
  PublicDemoAggregate assignToOrgGroup(String groupId, String personId) {
    if (orgBlockReason != null) return this;
    final group = organization.groupById(groupId);
    final person = orgPersonOf(personId);
    if (group == null || person == null || person.field != group.field) {
      return this;
    }
    if (group.memberIds.contains(personId)) return this;
    var org = organization;
    final old = org.groupOf(personId);
    if (old != null) {
      org = org.replace(
        old.copyWith(
          memberIds: [...old.memberIds.where((id) => id != personId)],
          clearLeader: old.leaderId == personId,
        ),
      );
    }
    org = org.replace(
      group.copyWith(memberIds: [...group.memberIds, personId]),
    );
    return _withOrganization(
      org,
      event: '${person.name}を${group.name}に入れた',
      personId: personId,
    );
  }

  /// [personId] をグループから外す（リーダーなら役職も外れる）.
  PublicDemoAggregate removeFromOrgGroup(String personId) {
    if (orgBlockReason != null) return this;
    final old = organization.groupOf(personId);
    if (old == null) return this;
    final wasLeader = old.leaderId == personId;
    return _withOrganization(
      organization.replace(
        old.copyWith(
          memberIds: [...old.memberIds.where((id) => id != personId)],
          clearLeader: wasLeader,
        ),
      ),
      event: '${_orgNameOf(personId)}を${old.name}から外した',
      personId: personId,
    );
  }

  /// [personId] を [groupId] のリーダーにする（グループのメンバーから）.
  PublicDemoAggregate setOrgLeader(String groupId, String personId) {
    if (orgBlockReason != null) return this;
    final group = organization.groupById(groupId);
    if (group == null ||
        !group.memberIds.contains(personId) ||
        group.leaderId == personId) {
      return this;
    }
    var m = management;
    final previous = group.leaderId;
    if (previous != null) {
      // 前のリーダーは役を外されて、少し気を落とす.
      m = _orgLeaderDelta(m, group, previous, -4);
    }
    var org = m.journey.organization;
    org = org.replace(
      group.copyWith(leaderId: personId, clearLeave: true, strain: 0),
    );
    return _withOrganization(
      org,
      base: m,
      event:
          '${_orgNameOf(personId)}を${group.name}の${PublicDemoOrgRules.titleOf(group.rank)}にした',
      personId: personId,
    );
  }

  /// リーダー手当を変える（[amount] は [PublicDemoOrgRules.allowanceTiers]）.
  PublicDemoAggregate setOrgAllowance(String groupId, int amount) {
    if (orgBlockReason != null) return this;
    final group = organization.groupById(groupId);
    if (group == null ||
        group.allowance == amount ||
        !PublicDemoOrgRules.allowanceTiers.contains(amount)) {
      return this;
    }
    return _withOrganization(
      organization.replace(group.copyWith(allowance: amount)),
      event: amount == 0
          ? '${group.name}のリーダー手当をなくした'
          : '${group.name}のリーダー手当を月${amount ~/ 10000}万円にした',
    );
  }

  /// 昇進できない理由（できるなら null）.
  String? orgPromoteBlockReason(String groupId) {
    final group = organization.groupById(groupId);
    if (group == null || !group.hasLeader) return 'リーダーがいません';
    if (orgBlockReason != null) return orgBlockReason;
    if (group.rank >= PublicDemoOrgRules.maxRank) return 'これ以上の役職はありません';
    if (group.onLeaveIn(state.month)) return 'リーダーが休職中です';
    final next = group.rank + 1;
    if (!PublicDemoOrgRules.rankAllowed(
      next,
      company: orgHeadcount,
      groupSize: group.memberIds.length,
    )) {
      return PublicDemoOrgRules.rankConditionLabel(next);
    }
    return null;
  }

  /// リーダーを一つ上の役職に上げる（課長→部長など）.
  PublicDemoAggregate promoteOrgLeader(String groupId) {
    if (orgPromoteBlockReason(groupId) != null) return this;
    final group = organization.groupById(groupId)!;
    final next = group.copyWith(rank: group.rank + 1);
    final m = _orgLeaderDelta(
      management,
      group,
      group.leaderId!,
      PublicDemoOrgRules.promoteDelta,
    );
    return _withOrganization(
      m.journey.organization.replace(next),
      base: m,
      event:
          '${_orgNameOf(group.leaderId!)}を${PublicDemoOrgRules.titleOf(next.rank)}に昇進させた（${next.name}）',
      personId: group.leaderId,
    );
  }

  /// 降格できない理由（できるなら null）.
  String? orgDemoteBlockReason(String groupId) {
    final group = organization.groupById(groupId);
    if (group == null || !group.hasLeader) return 'リーダーがいません';
    return orgBlockReason;
  }

  /// 理由を1on1で伝えられない理由（伝えられるなら null）.
  String? orgExplainBlockReason(String groupId) {
    final group = organization.groupById(groupId);
    if (group == null || !group.hasLeader) return 'リーダーがいません';
    final id = group.leaderId!;
    if (workflow.engineers.any((e) => e.id == id)) {
      return oneOnOneBlockReason(id);
    }
    if (state.month < 5) return '1on1は5月から';
    if (state.salesRemaining <= 0) return '今月の行動が残っていません';
    return null;
  }

  /// リーダーを降格する. 役職が主任より上なら一つ下げ、主任ならリーダーを
  /// 外す. 本人の満足度が大きく下がる. [explain] で理由を1on1で伝えると
  /// 軽くなる（1on1の行動を1つ使う）.
  PublicDemoAggregate demoteOrgLeader(String groupId, {bool explain = false}) {
    if (orgDemoteBlockReason(groupId) != null) return this;
    var base = this;
    var explained = false;
    if (explain && orgExplainBlockReason(groupId) == null) {
      final id = organization.groupById(groupId)!.leaderId!;
      if (workflow.engineers.any((e) => e.id == id)) {
        final started = base._startOneOnOne(id);
        if (!identical(started, base)) {
          base = started;
          explained = true;
        }
      } else {
        base = base._copyWith(state: base.state.useSalesSlot());
        explained = true;
      }
    }
    final group = base.organization.groupById(groupId)!;
    final leaderId = group.leaderId!;
    final removed = group.rank == 0;
    final next = removed
        ? group.copyWith(clearLeader: true, clearLeave: true, strain: 0)
        : group.copyWith(rank: group.rank - 1);
    final delta = explained
        ? PublicDemoOrgRules.demoteExplainedDelta
        : PublicDemoOrgRules.demoteDelta;
    final m = base._orgLeaderDelta(base.management, group, leaderId, delta);
    final name = base._orgNameOf(leaderId);
    return base._withOrganization(
      m.journey.organization.replace(next),
      base: m,
      event: removed
          ? '$nameをリーダーから外した（${explained ? '理由を1on1で伝えた' : '理由は伝えていない'}）'
          : '$nameを${PublicDemoOrgRules.titleOf(next.rank)}に降格した（${explained ? '理由を1on1で伝えた' : '理由は伝えていない'}）',
      personId: leaderId,
    );
  }

  /// グループを解散する（メンバーはどのグループにも属さない状態に戻る）.
  PublicDemoAggregate dissolveOrgGroup(String groupId) {
    if (orgBlockReason != null) return this;
    final group = organization.groupById(groupId);
    if (group == null) return this;
    var m = management;
    if (group.leaderId != null) {
      m = _orgLeaderDelta(
        m,
        group,
        group.leaderId!,
        PublicDemoOrgRules.dissolveDelta,
      );
    }
    return _withOrganization(
      m.journey.organization.without(groupId),
      base: m,
      event: '${group.name}を解散した',
    );
  }

  // ---- 月末 ----

  /// 会社を去った人・職種が変わった人をグループから外す（締めの最後に）.
  PublicDemoAggregate _withOrgPrune(PublicDemoAggregate closed) {
    final org = closed.organization;
    if (org.groups.isEmpty) return closed;
    final roster = {
      for (final p in closed.orgRosterFor(closed.state.month + 1)) p.id: p,
    };
    var changed = false;
    final groups = <PublicDemoOrgGroup>[];
    final events = <String>[];
    for (final g in org.groups) {
      final keep = [
        for (final id in g.memberIds)
          if (roster[id]?.field == g.field) id,
      ];
      if (keep.length == g.memberIds.length) {
        groups.add(g);
        continue;
      }
      changed = true;
      final leaderGone = g.leaderId != null && !keep.contains(g.leaderId);
      if (leaderGone) events.add('${g.name}のリーダーがいなくなった');
      if (keep.isEmpty) {
        events.add('${g.name}は人がいなくなり解散した');
        continue;
      }
      groups.add(g.copyWith(memberIds: keep, clearLeader: leaderGone));
    }
    if (!changed) return closed;
    var m = closed.management.copyWith(
      journey: closed.management.journey.copyWith(
        organization: PublicDemoOrganization(
          groups: groups,
          serial: org.serial,
        ),
      ),
    );
    for (final text in events) {
      m = m.withEvent(
        PublicDemoManagementEvent(
          month: closed.state.month,
          kind: PublicDemoManagementEventKind.organization,
          text: text,
        ),
      );
    }
    return closed._copyWith(state: closed.state.withManagement(m));
  }

  /// 締めの組織の処理. 気分・負荷・休職・退職予兆・適性の判明・分野経験.
  /// `this` は締める前（今月の様子はここから読む）.
  ({
    PublicDemoManagementState m,
    Set<String> warnings,
    Map<String, Map<Industry, int>> gains,
  })
  _applyOrganizationClose(
    PublicDemoManagementState m0,
    Map<String, int> deltas,
    List<PublicDemoManagementEvent> events, {
    required bool Function(String id) stillHere,
  }) {
    final month = state.month;
    final warnings = <String>{};
    final gains = <String, Map<Industry, int>>{};
    var m = m0;
    final statuses = {for (final s in orgStatuses) s.group.id: s};
    final satisfaction = satisfactionByEngineerId;
    for (final status in statuses.values) {
      final group = m.journey.organization.groupById(status.group.id);
      if (group == null) continue;
      var g = group;
      final leaderId = g.leaderId;
      final isEngineer =
          leaderId != null && workflow.engineers.any((e) => e.id == leaderId);
      if (leaderId != null && !stillHere(leaderId)) continue;
      final name = leaderId == null ? '' : _orgNameOf(leaderId);
      if (leaderId != null) {
        // 休職の明け.
        if (g.leaveUntil != null && month + 1 >= g.leaveUntil!) {
          g = g.copyWith(clearLeave: true, strain: 0);
          events.add(
            PublicDemoManagementEvent(
              month: month,
              kind: PublicDemoManagementEventKind.organization,
              engineerId: leaderId,
              text: '$nameが${g.name}のリーダーに復帰する',
            ),
          );
        } else if (!status.onLeave) {
          if (!isEngineer) {
            g = g.copyWith(mood: g.mood + status.leaderDelta);
          }
          final mood = isEngineer ? (satisfaction[leaderId] ?? 50) : g.mood;
          final strained =
              status.load >= PublicDemoOrgRules.strainLoad ||
              (mood < 40 && status.load >= 3);
          final strain = strained ? g.strain + 1 : 0;
          if (strain >= 2) {
            g = g.copyWith(
              strain: 0,
              leaveUntil: month + 1 + PublicDemoOrgRules.leaveMonths,
            );
            if (isEngineer) {
              deltas[leaderId] =
                  (deltas[leaderId] ?? 0) + PublicDemoOrgRules.leaveDelta;
            } else {
              g = g.copyWith(mood: g.mood + PublicDemoOrgRules.leaveDelta);
            }
            events.add(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.organization,
                engineerId: leaderId,
                text: '$nameが負担で休職した（${g.name}はリーダー不在・2か月）',
              ),
            );
          } else {
            g = g.copyWith(strain: strain);
            if (strained && strain == 1) {
              events.add(
                PublicDemoManagementEvent(
                  month: month,
                  kind: PublicDemoManagementEventKind.organization,
                  engineerId: leaderId,
                  text: '$nameの負荷が重い（このままだと休職する）',
                ),
              );
            }
          }
          if (isEngineer && status.load >= PublicDemoOrgRules.warningLoad) {
            warnings.add(leaderId);
          }
          // リーダーとして参画するたびに、適性のパラメータが1つ分かる.
          g = g.copyWith(leadingMonths: g.leadingMonths + 1);
          if (isEngineer) {
            final known = m.knowledgeOf(leaderId);
            final next = g.field.leaderTraits
                .where((t) => !known.knowsClearly(t))
                .firstOrNull;
            if (next != null) {
              final band = traitsOf(leaderId).bandOf(next);
              m = m.withKnowledge(
                leaderId,
                (k) => k.reveal([next], PublicDemoTraitClarity.clear),
              );
              events.add(
                PublicDemoManagementEvent(
                  month: month,
                  kind: PublicDemoManagementEventKind.organization,
                  engineerId: leaderId,
                  text: '$nameのリーダー適性が分かった（${next.label}：${band.label}）',
                ),
              );
            }
          }
        }
      }
      // 開発部が好調なら、メンバー同士で分野の経験が共有される.
      if (g.field == PublicDemoOrgField.dev && status.sharesExperience) {
        final members = [
          for (final id in g.memberIds)
            if (workflow.engineers.any((e) => e.id == id) && stillHere(id)) id,
        ];
        for (final id in members) {
          final mine =
              state.runtimeForOrNull(id)?.industryExperience ?? const {};
          for (final other in members) {
            if (other == id) continue;
            final field = _returnDayFieldOf(other);
            if (field == null || (mine[field] ?? 0) > 0) continue;
            gains[id] = {field: PublicDemoOrgRules.sharedExperienceMonths};
            break;
          }
        }
      }
      final org = m.journey.organization;
      m = m.copyWith(journey: m.journey.copyWith(organization: org.replace(g)));
    }
    return (m: m, warnings: warnings, gains: gains);
  }
}
