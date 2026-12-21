part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: 営業タブ。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SSalesTab on _S {
  /// 営業 (index 2) — the existing sales/project/recruiting pipeline: the
  /// recruitment-media flow and applicant funnel, and the assignment
  /// (project continuation/replacement) pipeline with its July results
  /// narrative. Reuses every existing widget/method/key verbatim — no new
  /// project/sales authority is invented here.
  ///
  /// SES SALES-UI-PHASE-1: the flat "one card list, else empty state" body
  /// is re-organized into the same information-hierarchy pattern Employee UI
  /// Phase 1 established for 社員 — four sections read top-to-bottom: 1)
  /// 現在の営業・採用状況 ([_salesOverviewSection], new — a read-only snapshot
  /// built only from fields this screen already reads elsewhere:
  /// [PublicDemoState.salesRemaining]/`salesCapacity`, the in-pipeline
  /// applicant count (`workflow.applicants` not yet [PublicDemoApplicant.
  /// hasJoined]), and the assignment/case count with how many still await a
  /// decision this month), 2) 今やるべき営業の行動
  /// ([_salesNextActionCards] — the recruitment-media card, May's own
  /// company-level lever to start the funnel), 3) 採用・候補者進捗
  /// ([_salesApplicantProgressCards] — the applicant funnel, `ac(i)`), and
  /// 4) 案件・参画/継続状況 ([_salesProjectStatusCards] — June's assignment
  /// decision cards and July's closing narrative). Every card, key, and
  /// eligibility check below is moved verbatim from the prior single flat
  /// list — only which section groups it changed (and, per the CORE-
  /// GAMEPLAY Phase 4.5 merge-blocker fix, the recruitment-media/applicant-
  /// funnel gates themselves — see their own doc comments). No domain rule,
  /// save field, or command changes.
  ///
  /// PUBLIC-DEMO-HOME-UI-3C: before any recruitment media exists (April —
  /// see `_recruitmentMediaCardVisible`'s own doc for why April stays
  /// excluded even though the domain's recruiting window starts there) and
  /// once there is neither an unused recruiting window nor anything left in
  /// the funnel/assignment cards above to show (any further per-employee
  /// sales progress renders on 社員, not here), this tab used to render a
  /// fully blank body with no explanation.
  /// [_salesTabEmptyState] replaces that with a truthful, non-interactive
  /// (beyond real navigation) empty state — unchanged by Phase 1 — built
  /// only when all three section card lists below are genuinely empty
  /// (the same condition the prior flat [_salesTabItems] used), never a
  /// fabricated sales/recruiting action. [_salesOverviewSection] still
  /// renders above it even on a no-action month, since it is itself never
  /// empty — see the goal's "4月〜3月を通して意味のある画面構造にする".
  Widget _buildSalesTab(BuildContext c) {
    final actionCards = _salesNextActionCards();
    final applicantCards = _salesApplicantProgressCards();
    final projectCards = _salesProjectStatusCards(c);
    final hasAnyContent =
        actionCards.isNotEmpty ||
        applicantCards.isNotEmpty ||
        projectCards.isNotEmpty;
    return ListView(
      key: const PageStorageKey('public-demo-sales-tab'),
      addSemanticIndexes: false,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_tabDetails) ...[
              _salesTopSection(),
              _tabDetailsOpener('詳しい操作（求人・提案・面談・契約）'),
            ] else ...[
              _tabDetailsCloser(),
              _salesOverviewSection(),
              if (!hasAnyContent) _salesTabEmptyState(),
              if (actionCards.isNotEmpty)
                _salesSection(
                  key: 'public-demo-sales-next-actions-section',
                  title: '今やるべき営業の行動',
                  icon: Icons.campaign_outlined,
                  cards: actionCards,
                ),
              if (applicantCards.isNotEmpty)
                _salesSection(
                  key: 'public-demo-sales-applicant-progress-section',
                  title: '採用・応募者進捗',
                  icon: Icons.groups_outlined,
                  cards: applicantCards,
                ),
              if (projectCards.isNotEmpty)
                _salesSection(
                  key: 'public-demo-sales-project-status-section',
                  title: '案件・参画/継続状況',
                  icon: Icons.handshake_outlined,
                  cards: projectCards,
                ),
              _salesSection(
                key: 'public-demo-sales-matching-section',
                title: '案件への提案',
                icon: Icons.travel_explore_outlined,
                cards: [_matchingEntryCard()],
              ),
              // 再設計 第2段階: the month's management decisions (renewals,
              // satisfaction / 1on1, lead and team projects, sales rep). Placed
              // after 案件マッチング so the existing sections keep their place.
              _salesSection(
                key: 'public-demo-sales-management-section',
                title: '経営判断',
                icon: Icons.fact_check_outlined,
                cards: [
                  PublicDemoSalesCard(
                    child: PublicDemoManagementPanel(
                      aggregate: _game,
                      onCommit: _commitAggregate,
                    ),
                  ),
                ],
              ),
              // 自社開発（Owner決定 2026-12-21）: 待機の人を開発に回す入口.
              if (PublicDemoInHouseCard.visible(_game))
                _salesSection(
                  key: 'public-demo-sales-in-house-section',
                  title: '自社開発',
                  icon: Icons.rocket_launch_outlined,
                  cards: [
                    PublicDemoSalesCard(
                      child: PublicDemoInHouseCard(
                        aggregate: _game,
                        onOpen: _openInHouse,
                      ),
                    ),
                  ],
                ),
              // 受託案件（Owner決定 2026-12-21）: オファー・進捗・遅れの判断の入口.
              if (PublicDemoContractWorkCard.visible(_game))
                _salesSection(
                  key: 'public-demo-sales-contract-work-section',
                  title: '受託案件',
                  icon: Icons.assignment_turned_in_outlined,
                  cards: [
                    PublicDemoSalesCard(
                      child: PublicDemoContractWorkCard(
                        aggregate: _game,
                        onOpen: _openContractWork,
                      ),
                    ),
                  ],
                ),
              // Pマーク／ISMSの取得（Owner決定 2026-12-20）: いつでも申請できる入口.
              if (PublicDemoPrivacyCard.visible(_game))
                _salesSection(
                  key: 'public-demo-sales-privacy-section',
                  title: 'セキュリティ認証（Pマーク・ISMS）',
                  icon: Icons.verified_user_outlined,
                  cards: [
                    PublicDemoSalesCard(
                      child: PublicDemoPrivacyCard(
                        aggregate: _game,
                        onOpen: _openPrivacyCert,
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ],
    );
  }

  /// CORE-GAMEPLAY Phase 5 (Matching Decision Gameplay): always-available
  /// entry point into [_openProjectMatching] — unlike the sections above,
  /// deliberately not month-gated, since Phase 4's seeded project pool
  /// ([PublicDemoAggregate.projectCandidatesForMonth]) exists for every
  /// month from April onward.
  Widget _matchingEntryCard() => PublicDemoSalesCard(
    key: const Key('public-demo-open-project-matching-card'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '実在する案件を見て、社員との相性を確認できます。',
          style: TextStyle(fontSize: 12.5, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        FilledButton.tonal(
          key: const Key('public-demo-open-project-matching'),
          onPressed: _openProjectMatching,
          child: const Text('案件を見る'),
        ),
      ],
    ),
  );

  /// Section 1 — 現在の営業・採用状況: a lightweight, always-rendered,
  /// read-only snapshot — mirrors [_employeeRosterSection]'s role on 社員.
  /// [PublicDemoState.salesRemaining]/`salesCapacity` are the same fields
  /// HOME's own recommended-action fact ("営業残: N回") already reads; the
  /// in-pipeline applicant count filters out anyone with
  /// [PublicDemoApplicant.hasJoined] true so a candidate who joined months
  /// ago is never miscounted as still "applying"; the assignment/case count
  /// and its "うち検討中" qualifier read only [PublicDemoAssignment.
  /// nextOrderStatus] — no new aggregate field is computed or persisted.
  /// Deliberately omits the 待機/参画中 employee headcount HOME's KPI and
  /// [_employeeRosterSection] already show verbatim, to avoid the exact
  /// "不要なカード重複" the phase's own scope calls out to reduce.
  ///
  /// The candidate count reads `workflow.applicants` directly — the same
  /// authoritative list [_salesApplicantProgressCards]'s own funnel counts
  /// — rather than a month gate. CORE-GAMEPLAY Phase 4.5:
  /// [PublicDemoWorkflowState.initial] no longer pre-seeds any applicant, so
  /// this is genuinely 0 before the player's first
  /// [PublicDemoAggregate.recruit] call; the merge-blocker follow-up that
  /// widened recruiting to the domain's real months 4-8 window (see
  /// [_salesNextActionCards]) means that first call is no longer
  /// necessarily in May, so a month-based gate here would under-count.
  Widget _salesOverviewSection() {
    final pipelineApplicantCount = workflow.applicants
        .where((a) => !a.hasJoined)
        .length;
    final joinedApplicantCount = workflow.applicants
        .where((a) => a.hasJoined)
        .length;
    final pendingAssignmentCount = workflow.assignments
        .where(
          (a) =>
              a.nextOrderStatus == PublicDemoNextOrderStatus.undecided ||
              a.nextOrderStatus == PublicDemoNextOrderStatus.offered,
        )
        .length;
    // SES SALES Visual Complete: the same 3 facts as before (営業残/上限,
    // 候補者, 案件+検討中) — now rendered as a row of compact stat tiles
    // (`PublicDemoSalesStatTile`) instead of two lines of plain text, so
    // "the current state you can recognize at a glance" (Reference's
    // "ひと目でわかる、次の一手" design principle) reads as an actual
    // information-dense header row instead of prose, per the Visual SSOT's
    // "current state → next action → detail" hierarchy. Every tile's
    // `primaryText`/`secondaryText` keeps the exact wording (down to the
    // full-width unit characters) the prior two `Text` lines rendered, so
    // `public_demo_sales_ui_phase1_test.dart`'s existing
    // `find.textContaining('営業残 N回')`/`'候補者 N名'`/`'うち検討中 N件'`
    // assertions keep matching byte-for-byte — only the layout (icon + tile
    // shape) changed, not one character of that text. Issue #245 Finding
    // #11 relabeled the third tile from ambiguous "案件 N件" to explicit
    // "受注案件 N件" (see below) — the same test file's `textContaining
    // ('案件 N件')` checks still match unchanged, since that text remains a
    // literal substring of the new label.
    return Padding(
      key: const Key('public-demo-sales-overview-section'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('現在の営業・採用状況', icon: Icons.insights_outlined),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PublicDemoSalesStatTile(
                  icon: Icons.event_available_outlined,
                  primaryText: '営業残 ${s.salesRemaining}回',
                  secondaryText: '上限${s.salesCapacity}回',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PublicDemoSalesStatTile(
                  icon: Icons.person_search_outlined,
                  primaryText: '応募者 $pipelineApplicantCount名',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PublicDemoSalesStatTile(
                  icon: Icons.business_center_outlined,
                  // Issue #245 Finding #11: this counts
                  // `workflow.assignments` — records that only ever exist
                  // after a genuine order (see [PublicDemoAssignment]'s own
                  // doc) — never 紹介された案件/候補案件. The old bare
                  // "案件 N件" label read as ambiguous ("紹介された案件数?
                  // 候補案件数?"); "受注案件" states plainly that every
                  // number here is already-ordered, same data, no new count.
                  primaryText: '受注案件 ${workflow.assignments.length}件',
                  secondaryText: pendingAssignmentCount > 0
                      ? 'うち検討中 $pendingAssignmentCount件'
                      : null,
                  emphasize: pendingAssignmentCount > 0,
                ),
              ),
            ],
          ),
          // Issue #245 Finding #12 (採用応募者 lifecycle / 所在の可視化):
          // once an applicant joins, [_salesApplicantProgressCards] rightly
          // stops rendering their funnel card here (Issue #241 — their story
          // continues on 社員, never a stale pre-join badge) — but before
          // this line, that meant simply vanishing from 営業 with no
          // acknowledgement at all, so a player scanning 営業 alone had no
          // way to tell "採用面談後、この人はどうなったか" from a genuine bug.
          // This states the one fact truthfully answering that, without
          // repeating a joined applicant's name here (which the funnel
          // section is explicitly required never to do again — see Issue
          // #241's own regression test) and without duplicating anything the
          // 社員 tab roster already shows in full.
          if (joinedApplicantCount > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '入社済み $joinedApplicantCount名（社員タブで活動中）',
                key: const Key('public-demo-sales-joined-summary'),
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Section 2 — 今やるべき営業の行動: the recruitment-media card (same
  /// widget, same key, same [_openRecruitmentMedia] handler as the prior
  /// flat [_salesTabItems]). CORE-GAMEPLAY Phase 4.5 (merge-blocker fix):
  /// this used to be fixed to `s.month == 5`, which dead-ended recruiting
  /// for the rest of the run the moment May's single seeded candidate
  /// turned out unhireable (no fallback, no retry) — even though the
  /// domain's own recruiting window, [PublicDemoState
  /// .isRecruitmentMediaWindowMonth], already spans months 4-8. The gate
  /// now reads [_recruitmentMediaCardVisible] (see its own doc for exactly
  /// how that relates to, and deliberately narrows, the domain's window;
  /// notably it does NOT reuse [PublicDemoState.canUseRecruitmentMediaInMonth]
  /// directly: that predicate also folds in this month's own usage, and
  /// gating *visibility* on it made the whole card — including its
  /// always-informational 現預金 line — disappear the instant the player
  /// recruited, instead of staying visible with its button disabled
  /// ["今月は利用済み"] the way the old `month == 5` gate displayed it for
  /// the rest of May regardless of use; caught by the merge-blocker
  /// follow-up's own review pass), so the card is available May-August
  /// (never April — see [_recruitmentMediaCardVisible]), with no new
  /// recruiting authority, cost, or generator behavior invented here.
  List<Widget> _salesNextActionCards() => [
    if (_recruitmentMediaCardVisible)
      _RecruitmentMediaCard(state: s, onPressed: _openRecruitmentMedia),
  ];

  /// Section 3 — 採用・候補者進捗: the applicant funnel (same `ac(i)`
  /// widget/key/eligibility as the prior flat [_salesTabItems]).
  /// CORE-GAMEPLAY Phase 4.5 (merge-blocker fix): previously fixed to
  /// `s.month == 5`, so a candidate recruited in any later month (now
  /// reachable via [_salesNextActionCards]'s widened gate above) would
  /// never have a funnel to act through. Gated on the same authoritative
  /// fact the funnel itself is about — whether there is an applicant to
  /// show — rather than on which month it is.
  ///
  /// Issue #241 FIRST-FUN-YEAR Recruitment Flow / Next Action Clarity
  /// (Fresh Audit finding): [PublicDemoApplicant.stage] never advances (or
  /// resets) once an applicant actually joins — [PublicDemoApplicant.join]
  /// only mints a [PublicDemoApplicant.hasJoined]-backing record, exactly
  /// as [PublicDemoMonthlyReportSnapshot.confirmedNextMonthJoinApplicantIds]'s
  /// own doc already explains for the identical `stage == juneOrdered`
  /// case (Issue #232/#234). Without this filter, a joined applicant kept
  /// rendering here forever with a stale pre-join badge (e.g. "入社・参画予定"
  /// or "内定承諾") even after they were already an active employee on the
  /// 社員 tab — misleading the player into thinking a real hire was still
  /// only "入社待ち" (mixing up 入社待ち/入社済み, which Issue #241 explicitly
  /// requires stay distinct). [_salesOverviewSection]'s own `候補者` count
  /// already excludes [PublicDemoApplicant.hasJoined] applicants for the
  /// same reason (see its own doc); this reuses the exact same predicate
  /// so the funnel list and its own headline count never disagree. No new
  /// authority: once joined, the applicant's story continues via the
  /// existing `workflow.engineers`-based 社員/SkillSheet/営業 tabs, exactly
  /// as [_salesOverviewSection] already documents.
  ///
  /// Issue #245 Finding #13 (採用応募者 lifecycle / 所在の可視化): before this
  /// change, every not-yet-joined applicant rendered as one undifferentiated
  /// flat list — a candidate still needing player action (応募/面談中) sat
  /// visually indistinguishable from one whose *employment* outcome is
  /// already final and unsuccessful (不採用/内定辞退, or a completed,
  /// below-threshold `interviewed` decision with no legal action anywhere
  /// on screen — PR #252 Codex review P2, second finding; see
  /// [_applicantLifecycleBucket]'s own doc — which render no button at all)
  /// and from one simply waiting for the month-end join boundary (内定承諾
  /// 済みで研修待ち, 入社・参画予定, or a pre-entry営業面談に失敗したが binding
  /// offer は失効せず月末に入社する候補者 — PR #252 Codex review P2, first
  /// finding: 各面談不合格 does NOT belong in the "employment outcome final
  /// and unsuccessful" group). [_applicantLifecycleBucket] groups the exact
  /// same `ac(i)` cards (same widgets/keys/eligibility, same order within
  /// each bucket) under three read-only headers so the player can tell "誰
  /// に対応が必要か" from "入社は確定しているが結果はもう出ている候補者" from
  /// "本当に不採用/辞退や採用基準未達で終わった候補者" at a glance, without
  /// inventing a new stage or hiding/removing any existing card.
  List<Widget> _salesApplicantProgressCards() {
    final active = <int>[];
    final awaitingJoin = <int>[];
    final closed = <int>[];
    for (var i = 0; i < workflow.applicants.length; i++) {
      final a = workflow.applicants[i];
      if (a.hasJoined) continue;
      switch (_applicantLifecycleBucket(a)) {
        case _ApplicantLifecycleBucket.active:
          active.add(i);
        case _ApplicantLifecycleBucket.awaitingJoin:
          awaitingJoin.add(i);
        case _ApplicantLifecycleBucket.closed:
          closed.add(i);
      }
    }
    return [
      ..._applicantLifecycleGroup('対応が必要な応募者', active),
      ..._applicantLifecycleGroup('結果待ち・入社予定', awaitingJoin),
      ..._applicantLifecycleGroup('結果確定（不採用・辞退）', closed),
    ];
  }

  List<Widget> _applicantLifecycleGroup(String title, List<int> indices) {
    if (indices.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Text(
          '$title（${indices.length}名）',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      for (final i in indices) ac(i),
    ];
  }

  /// Section 4 — 案件・参画/継続状況: June's assignment decision cards and
  /// July's closing narrative, moved verbatim (same `assignmentCard(i)`/
  /// [julyResult] widgets/keys/eligibility, same `s.month == 6`/`== 7`
  /// gates) from the prior flat [_salesTabItems].
  List<Widget> _salesProjectStatusCards(BuildContext c) => [
    if (s.month == 6)
      for (var i = 0; i < workflow.assignments.length; i++) assignmentCard(i),
    if (s.month == 7) ...[
      Text('7月開始結果', style: Theme.of(c).textTheme.titleLarge),
      const SizedBox(height: 4),
      // SES-FIRST-FUN-YEAR-UI-PHASE-1: the 参画/待機 headcount line
      // that used to render here is removed — it duplicated the
      // always-visible compact KPI's 参画/待機 tiles verbatim.
      // SES SALES Visual Complete: the plain ListTile row is now the same
      // card shape/avatar every other 営業タブ pipeline row uses, with
      // [julyResult]'s own verbatim outcome string colored by
      // [_julyResultTone] — no new fact beyond the two already shown.
      for (final a in workflow.assignments)
        PublicDemoSalesCard(
          child: Row(
            children: [
              PublicDemoSalesAvatar(
                assetPath: homeOfficeStagePortraitFor(a.engineerId),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  a.engineerName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: PublicDemoSalesStatusBadge(
                  label: julyResult(a),
                  tone: _julyResultTone(a),
                ),
              ),
            ],
          ),
        ),
    ],
  ];

  /// Shared section wrapper for Sections 2-4 above — same suppressed-header-
  /// when-empty precedent [_employeeNextActionsSection] etc. already
  /// established (POST-HOME-FREEZE Small-UX-Fix); callers only invoke this
  /// once their own card list is already known non-empty.
  Widget _salesSection({
    required String key,
    required String title,
    required List<Widget> cards,
    IconData? icon,
  }) => Padding(
    key: Key(key),
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(title, icon: icon),
        ...cards,
      ],
    ),
  );

  /// PUBLIC-DEMO-HOME-UI-3C: the truthful non-action empty state for 営業
  /// when [_buildSalesTab]'s three section card lists built nothing —
  /// structurally correct (there is genuinely no recruiting/assignment card
  /// to show yet, or any longer),
  /// but previously a large unexplained blank body, most visibly on a
  /// fresh April playthrough (Issue #173). States only two already-true
  /// facts (no eligible request card exists yet/any more here; a real
  /// employee-facing action, when one exists, is on 社員) and offers a
  /// real navigation shortcut to that tab — never a new sales/recruiting
  /// action, deadline, or count.
  ///
  /// PR #174 Codex review (P2): the "starts after SkillSheet確認" copy used
  /// to key off `s.month < 5` alone, so it kept claiming SkillSheet確認 was
  /// the still-outstanding blocker even after the player had already
  /// completed it for every engineer (April, but the real next step —
  /// 営業開始 — is already sitting on 社員). This now reads the same
  /// authoritative [workflow] stage `ec(i)`/[engineerStatus] already read
  /// elsewhere on this screen: [PublicDemoSalesStage.waiting] is the one
  /// stage SkillSheet確認 has not yet cleared, so only *that* fact decides
  /// which copy renders — never the month alone, and never a new gameplay
  /// signal invented for this card.
  Widget _salesTabEmptyState() {
    final anyEngineerAwaitingSkillSheet = workflow.engineers.any(
      (engineer) => engineer.stage == PublicDemoSalesStage.waiting,
    );
    return Card(
      key: const Key('public-demo-sales-empty-state'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.storefront_outlined,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                // PR #174 Codex review (P2): a non-flexible Text here
                // overflowed horizontally at 360px width once TextScaler
                // 1.3/2.0 grew this heading past one line's intrinsic
                // width. Expanded gives it the Row's remaining width to
                // wrap into instead — no font-size reduction, and the
                // heading still reads as one bold line at the default
                // scale (see the new regression test's own scaled-size
                // coverage).
                const Expanded(
                  child: Text(
                    '営業・採用の行動は現在ありません',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              anyEngineerAwaitingSkillSheet
                  ? '案件情報の収集や採用の募集は、社員のスキルシート確認が完了してから始まります。'
                  : '案件の募集・採用の対応は現在ありません。社員ごとの営業状況は「社員」タブで確認できます。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                key: const Key('public-demo-sales-empty-state-cta'),
                onPressed: () => _switchTab(_S._employeesTabIndex),
                child: const Text('社員の状況を見る'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
