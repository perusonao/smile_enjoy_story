part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: 社員タブ。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SEmployeesTab on _S {
  /// 社員 (index 1) — the full employee roster/detail this Issue moves off
  /// HOME: identity, current sales-preparation stage, SkillSheet, the
  /// existing training action, and employee condition. Every card below is
  /// the exact same widget/method/key PUBLIC-DEMO-HOME-UI-3A rendered in
  /// the single shared list — only which tab constructs them changed; no
  /// employee authority or state is duplicated (each renders from exactly
  /// the same [workflow]/[s] read this screen has always held).
  /// SES EMPLOYEE-UI-PHASE-1: the 社員タブ is re-organized into four
  /// information-hierarchy sections (roster/current-state → next actions →
  /// active projects → growth/SkillSheet/training) instead of one flat
  /// stack of cards. Every card, key, month gate, and eligibility check
  /// below is moved verbatim from the prior single-`Column` build — see
  /// each section method's own doc for exactly which prior block it
  /// carries. No domain rule, save field, or command changes; this is a
  /// pure layout/grouping pass plus one new read-only overview
  /// (`_employeeRosterSection`) built from the same authoritative fields
  /// HOME's own KPI already reads.
  Widget _buildEmployeesTab(BuildContext c) => !_tabDetails
      // プレイ検証の指摘6: 下の空きを人件費のまとめで埋める（空白帯をなくす）.
      ? PublicDemoFillViewport(
          storageKey: const PageStorageKey('public-demo-employees-tab'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          top: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _peopleTopSection(),
              _tabDetailsOpener('詳しい操作（スキルシート・研修・営業）'),
            ],
          ),
          fill: PublicDemoPeopleCostPanel(
            employees: PublicDemoEmployeeCardData.ofAll(_game),
            accountingLabor: _game.moneyOutlook?.labor,
            accountingLaborParts:
                _game.moneyOutlook?.month.laborParts ?? const [],
          ),
        )
      : ListView(
          key: const PageStorageKey('public-demo-employees-tab'),
          // 1件だけの一覧なので位置番号の読み上げ情報は付けない（Flutter の不具合回避）。
          addSemanticIndexes: false,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_tabDetails) ...[
                  _peopleTopSection(),
                  _tabDetailsOpener('詳しい操作（スキルシート・研修・営業）'),
                ] else ...[
                  _tabDetailsCloser(),
                  _employeeRosterSection(),
                  _pendingJoinRosterSection(),
                  _departedEntry(),
                  _employeeNextActionsSection(),
                  _employeeActiveProjectsSection(),
                  _employeeGrowthSection(),
                ],
              ],
            ),
          ],
        );

  /// Section 1 — 社員一覧 / 現在状態: a lightweight, read-only overview of
  /// every current employee (`workflow.engineers` — founding engineers
  /// plus every joined applicant, the same roster [_officeStageDisplay]'s
  /// own doc already establishes as "the company's employees") and their
  /// truthful current status ([_employeeStatusDisplayFor]), plus the
  /// same 待機/参画中 counts HOME's KPI already shows
  /// ([PublicDemoState.engineersWaiting]/[engineersAssigned]) — no new
  /// aggregate is computed. This did not exist before Phase 1: previously
  /// the only place to see "who works here and what are they doing right
  /// now" was to scan every conditionally-rendered action card below.
  /// Deliberately not a `Card` (unlike the action/status cards below it)
  /// to keep this overview visually light rather than one more large box.
  Widget _employeeRosterSection() {
    final engineers = workflow.engineers;
    if (engineers.isEmpty) return const SizedBox.shrink();
    final visibleEngineers = engineers.where(_matchesEmployeeStatusFilter);
    return Padding(
      key: const Key('public-demo-employee-roster-section'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('社員一覧・現在状態', icon: Icons.groups_outlined),
          _employeeStatusFilterChips(engineers.length),
          const SizedBox(height: 6),
          Text(
            '技術者：待機 ${s.engineersWaiting}・参画中 ${s.engineersAssigned}'
            '・合計 ${engineers.length}',
            style: const TextStyle(fontSize: 12),
          ),
          // SES First Fun Quarter P1-1 (Issue #122 follow-up): HOME's 社員
          // KPI (`HomeDashboardDisplayData.totalEmployeeCount`) is
          // `engineerCount + adminCount` — this roster only ever lists
          // `workflow.engineers` (technicians), so a first-time player
          // comparing HOME's "社員 ${engineers.length + s.adminCount}名" to
          // this tab's own technician-only total above would see two
          // different numbers under what looks like the same word. This
          // line states the same reconciliation `_officeStageDisplay`'s own
          // doc already establishes, reusing `s.adminCount` and
          // [HomeNavigatorIdentity.name] verbatim — no new employee/admin
          // record is added anywhere, and 総務 is deliberately never given
          // its own roster card below (so 技術者 and 総務 are never mixed
          // into one status list).
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'ホームの「社員 ${engineers.length + s.adminCount}名」には、上の技術者'
              '${engineers.length}名に加えて総務の${HomeNavigatorIdentity.name}'
              '（${s.adminCount}名）が含まれます。総務はこの一覧には表示されません。',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          // SES First Fun Quarter P1-1: a short, always-visible readiness
          // summary — counted from the exact same
          // [_employeeStatusDisplayFor] label every roster card badge below
          // already renders, so this can never disagree with what the
          // player sees per-card. No new eligibility rule or persisted
          // aggregate: `営業可能`/`研修が必要` are two of the six existing
          // [PublicDemoEmployeeStatusResolver] labels.
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '営業可能 ${engineers.where((e) => _employeeStatusDisplayFor(e).label == '営業可能').length}名'
              ' ／ 研修が必要 ${engineers.where((e) => _employeeStatusDisplayFor(e).label == '研修が必要').length}名',
              key: const Key('public-demo-employee-roster-readiness-summary'),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 6),
          for (final e in visibleEngineers) _employeeRosterCard(e),
        ],
      ),
    );
  }

  /// Whether [e] belongs in the currently selected [_employeeStatusFilter]
  /// bucket — reads the same `_currentlyAssignedEngineerIds` membership the
  /// roster's own 待機/参画中 summary counts already partition every
  /// engineer by.
  bool _matchesEmployeeStatusFilter(PublicDemoEngineerSales e) =>
      switch (_employeeStatusFilter) {
        _EmployeeStatusFilter.all => true,
        _EmployeeStatusFilter.assigned =>
          _currentlyAssignedEngineerIds.contains(e.id),
        _EmployeeStatusFilter.waiting =>
          !_currentlyAssignedEngineerIds.contains(e.id),
      };

  /// Section 1.5 — 入社予定: SES First Fun Quarter P1-2 (Issue #122 Fresh
  /// Audit — "採用面談→条件提示→承諾後、翌月入社まで人物が消えないようにする").
  ///
  /// Reads the exact same `workflow.applicants` /
  /// [_applicantLifecycleBucket] the 採用 tab's own "結果待ち・入社予定" group
  /// (`_salesApplicantProgressCards`) already uses to decide who is
  /// genuinely done moving but not yet an employee — this is a second,
  /// read-only rendering of that identical bucket in the Employee tab, not a
  /// new candidate/employee record or a second authority for "who is about
  /// to join". [PublicDemoApplicant] stays the sole source of truth for a
  /// pre-join hire; [PublicDemoWorkflowState.joinAcceptedForFiscalClose]
  /// (called from every monthly close) is still the only place a pre-join
  /// applicant ever becomes a `workflow.engineers` entry, so this section
  /// never disagrees with the roster above it — an applicant simply moves
  /// from this section to [_employeeRosterSection] the month after they
  /// join, and disappears from neither in between.
  Widget _pendingJoinRosterSection() {
    final pending = [
      for (final a in workflow.applicants)
        if (!a.hasJoined &&
            _applicantLifecycleBucket(a) ==
                _ApplicantLifecycleBucket.awaitingJoin)
          a,
    ];
    if (pending.isEmpty) return const SizedBox.shrink();
    // Public Demo 0.1's fiscal year only defines internal months 4-15
    // (`PublicDemoFiscalCloseId.forMonth`); a pre-join applicant this late
    // in the year falls back to the month-agnostic label below rather than
    // naming a month outside that range.
    final nextMonth = s.month + 1;
    final joinMonthLabel = nextMonth <= 15
        ? publicDemoMonthLabel(nextMonth)
        : null;
    return Padding(
      key: const Key('public-demo-employee-pending-join-section'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('入社予定', icon: Icons.person_add_alt_1_outlined),
          Text(
            joinMonthLabel == null
                ? '内定を承諾済みで、来月の月次処理で入社します。'
                : '内定を承諾済みで、$joinMonthLabelに入社します。',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 6),
          for (final a in pending) _pendingJoinCard(a, joinMonthLabel),
        ],
      ),
    );
  }

  Widget _pendingJoinCard(PublicDemoApplicant a, String? joinMonthLabel) =>
      Container(
        key: Key('public-demo-employee-pending-join-row-${a.id}'),
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            PublicDemoEmployeeAvatar(
              assetPath: homeOfficeStagePortraitFor(a.id),
              radius: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    PublicDemoAge.summaryAt(
                      a.resumeSummary,
                      _game.ageOfApplicant(a),
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PublicDemoEmployeeStatusBadge(
              label: joinMonthLabel == null ? '入社予定' : '$joinMonthLabel入社予定',
              tone: PublicDemoEmployeeStatusTone.waiting,
            ),
          ],
        ),
      );

  /// The 全員/待機中/参画中 filter chip row (Canonical Visual Reference
  /// `01_Employee_LayoutDraft.png`). Purely a client-side display filter on
  /// [_employeeRosterSection]'s own row list — it does not touch Section
  /// 2/3/4, any command, or any eligibility check below it.
  ///
  /// SES HUMAN-REPLAY PRE-FIX P1: the prior compact pill (12/6 padding
  /// only) measured under 48dp tall — a widget test now pins the real
  /// `InkWell` hit-test box at >=48dp on both axes via the
  /// [BoxConstraints.minHeight]/[BoxConstraints.minWidth] below (the
  /// standard Material "practical tap target" fix); the tap handler, key,
  /// and filter logic are unchanged.
  Widget _employeeStatusFilterChips(int total) {
    final chips = <(_EmployeeStatusFilter, String, int)>[
      (_EmployeeStatusFilter.all, '全員', total),
      (_EmployeeStatusFilter.waiting, '待機中', s.engineersWaiting),
      (_EmployeeStatusFilter.assigned, '参画中', s.engineersAssigned),
    ];
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      key: const Key('public-demo-employee-status-filter'),
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final (filter, label, count) in chips)
          Material(
            key: Key('public-demo-employee-status-filter-${filter.name}'),
            color: _employeeStatusFilter == filter
                ? scheme.primary
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _setState(() => _employeeStatusFilter = filter),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                // `widthFactor`/`heightFactor: 1` keep this shrink-wrapped
                // to the padded text's own size (then clamped up to the
                // 48dp minimum above) — a bare `Center`/`Align` here would
                // instead size to the *biggest* size these loose `Wrap`
                // constraints allow, stretching every chip to the full row
                // width.
                child: Align(
                  alignment: Alignment.center,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Text(
                      '$label $count',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _employeeStatusFilter == filter
                            ? scheme.onPrimary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// One Reference-style employee card: portrait, name, a real-status badge
  /// ([_employeeStatusDisplayFor] — the text is still the exact label every
  /// existing roster test already asserts), and — when a runtime exists —
  /// a capability progress bar for the employee's confirmed primary skill,
  /// plus a compensation line (経験年数・月給・単金).
  ///
  /// SES ISSUE-235 PHASE B-1: adds the 経験年数/月給/単金 line below the
  /// existing skill bar so the card compares "人材価値・コスト・現在状態" at a
  /// glance, per the Fresh Audit
  /// (`docs/reports/SES_FIRST-FUN-YEAR_Employee-Roster-Management-Data_Fresh-Audit.md`).
  /// Every value here is read verbatim from existing authority — nothing is
  /// computed or invented:
  ///  * 経験年数 — [PublicDemoEngineerRuntime.totalItExperienceMonths] via the
  ///    same [_primarySkillDisplayFor] runtime lookup the skill bar already
  ///    uses, formatted with the app's existing [formatExperience].
  ///  * 月給 — [PublicDemoSalary.currentMonthlySalaryFor], the same accessor
  ///    the payroll total is built from; `null` (should not occur for any
  ///    engineer already in [PublicDemoWorkflowState.engineers], but never
  ///    assumed) renders as '—' rather than a fabricated amount.
  ///  * 単金 (current-assignment unit price) — PR #236 Codex Broad Review P2
  ///    fix: a genuinely currently-assigned engineer's real project unit
  ///    price, resolved by [_currentUnitPriceDisplayFor] from
  ///    [PublicDemoAssignment.projectId] through
  ///    [PublicDemoSeededProjectGenerator.regenerate] — the exact same
  ///    `(runSeed, projectId)` resolution
  ///    [PublicDemoAggregate]'s own `_industryByEngineerId`/`endAssignment`
  ///    already use for this same assignment→project lookup, never a
  ///    second, independently-derived one. A waiting employee, a
  ///    legacy/generic assignment with no `projectId`, or an id that
  ///    (should not happen, but never assumed) fails to resolve all render
  ///    `—` — never [PublicDemoRevenue.ratePerAssignedEngineer]'s flat
  ///    company-wide constant, never a fabricated/derived number.
  Widget _employeeRosterCard(PublicDemoEngineerSales e) {
    final skill = _primarySkillDisplayFor(e.id);
    final experienceMonths = s.runtimeForOrNull(e.id)?.totalItExperienceMonths;
    final baseSalary = PublicDemoSalary.currentMonthlySalaryFor(
      e.id,
      applicants: workflow.applicants,
      month: s.month,
    );
    // 定年・再雇用: 再雇用中は再雇用の月給を出す.
    final monthlySalary = baseSalary == null
        ? null
        : _game.management.salaryAfterRetirement(e.id, baseSalary, s.month);
    final unitPriceDisplay = _currentUnitPriceDisplayFor(e.id);
    final statusDisplay = _employeeStatusDisplayFor(e);
    return Container(
      key: Key('public-demo-employee-roster-row-${e.id}'),
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          PublicDemoEmployeeAvatar(
            assetPath: homeOfficeStagePortraitFor(e.id),
            radius: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    PublicDemoEmployeeStatusBadge(
                      label: statusDisplay.label,
                      tone: statusDisplay.tone,
                    ),
                  ],
                ),
                // SES First Fun Quarter P1-1: identifies the two founding
                // engineers (Issue #122 Fresh Audit — "佐藤・鈴木が何者なのか
                // 分かるようにする") the moment they appear in the roster,
                // reusing `publicDemoInitialEngineers`'s own ids (the exact
                // authoritative seed list `PublicDemoState.initial` starts
                // every game from) rather than inventing a new
                // "founder"/role field on [PublicDemoEngineerSales].
                if (publicDemoInitialEngineers.any((f) => f.id == e.id))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '創業社員・技術者',
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (skill != null) ...[
                  const SizedBox(height: 4),
                  PublicDemoEmployeeSkillBar(
                    languageLabel: skill.languageLabel,
                    capability: skill.capability,
                    beforeCapability: skill.beforeCapability,
                  ),
                ],
                // Issue #231 FIRST-FUN-YEAR P1 Fresh Audit: states the same
                // reason [ec]'s own field-sales lock banner already gives
                // (`実力 $threshold 以上が必要です（現在 $capability）`) right in
                // the roster row, so "why does this employee need training"
                // is visible without scrolling to Section 2 — reads only
                // the same existing authority
                // (`PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement`
                // / [capabilityFor]), never a new or duplicated threshold.
                if (e.stage == PublicDemoSalesStage.waiting &&
                    !readyForFieldSales(e.id))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '営業には実力'
                      '${PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement}'
                      '以上が必要（現在${capabilityFor(e.id)}）',
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  [
                    if (experienceMonths != null)
                      '経験 ${formatExperience(experienceMonths)}',
                    '月給 ${monthlySalary == null ? '—' : publicDemoExactManYen(monthlySalary)}',
                    '単価 ${unitPriceDisplay ?? '—'}',
                    if (_orderedProjectRosterSegment(e, unitPriceDisplay)
                        case final segment?)
                      segment,
                  ].join(' ｜ '),
                  key: Key('public-demo-employee-roster-compensation-${e.id}'),
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // CORE-GAMEPLAY Phase 4.5: every roster row gets this regardless
          // of [e.stage] — unlike the `waiting`-stage-gated
          // "スキルシートを確認" button elsewhere on this tab (`ec(i)`), this
          // never commits [_startSkillSheetReview] and is always present, so
          // an already-selling/assigned employee's SkillSheet stays
          // reachable for the whole game, not only during the one-time
          // pre-selling review step.
          IconButton(
            key: Key('public-demo-employee-roster-skill-sheet-${e.id}'),
            tooltip: 'スキルシートを見る',
            icon: const Icon(Icons.description_outlined, size: 20),
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => unawaited(_viewEmployeeSkillSheet(e)),
          ),
        ],
      ),
    );
  }

  /// PR #236 Codex Broad Review P2 fix: the real per-project 単金 for
  /// [engineerId]'s *current* assignment, or `null` (rendered as `—`,
  /// never a guessed number) when none can be safely resolved.
  ///
  /// Deliberately gated on [_currentlyAssignedEngineerIds] first — not on
  /// [_assignmentForOrNull] alone — because
  /// [PublicDemoWorkflowState.endAssignment]'s own doc records that an
  /// ended assignment row is sometimes deliberately LEFT IN PLACE rather
  /// than removed (never revenue-affecting, but still visible to a plain
  /// `workflow.assignments` scan); without this gate, a no-longer-assigned
  /// engineer could show a stale project's rate as if they were still
  /// earning it. Once genuinely currently assigned, resolves
  /// [PublicDemoAssignment.projectId] through
  /// [PublicDemoSeededProjectGenerator.regenerate] — the exact same
  /// `(runSeed, projectId)` derivation
  /// [PublicDemoAggregate._industryByEngineerId] and `.endAssignment`'s own
  /// [CareerHistoryEntry] already use for this identical lookup, so this
  /// never becomes a second, independently-derived resolution that could
  /// drift from theirs. `projectId == null` (the legacy/generic,
  /// project-agnostic assignment path) and a `regenerate` miss (should not
  /// happen for a real projectId, but never assumed) both fall through to
  /// `null` — never [PublicDemoRevenue.ratePerAssignedEngineer]'s flat
  /// company-wide constant, and never a recomputed/derived substitute.
  String? _currentUnitPriceDisplayFor(String engineerId) {
    if (!_currentlyAssignedEngineerIds.contains(engineerId)) return null;
    final projectId = _assignmentForOrNull(engineerId)?.projectId;
    if (projectId == null) return null;
    final candidate = PublicDemoSeededProjectGenerator.regenerate(
      runSeed: s.runSeed,
      projectId: projectId,
    );
    if (candidate == null) return null;
    return '${candidate.monthlyRate ~/ 10000}万円'
        '${PublicDemoSettlement.suffix(candidate.project.settlementRange)}';
  }

  /// SES FIRST-FUN-YEAR P1 (Project/Order/Assignment Continuous Visibility):
  /// the resolved real-project context for [engineer] right now, via
  /// [PublicDemoProjectContextResolver] — the single place every card on
  /// this screen (Sales-pipeline card, roster row, active-project card)
  /// reads which real project an engineer is proposed for / interviewing
  /// for / has ordered / is participating in, so none of them can disagree.
  /// `null` for `waiting`/`skillSheet`/`selling` (nothing has been
  /// introduced yet), for `partnerInterviewFailed`/`clientInterviewFailed`
  /// (PR #240 Codex Broad Review P1 fix: that interview already concluded —
  /// see [PublicDemoProjectContextResolver.projectIdFor]'s own doc), and for
  /// any stage where none of the resolver's three project-id sources
  /// resolves — never a fabricated project reference.
  PublicDemoProjectContext? _projectContextFor(
    PublicDemoEngineerSales engineer,
  ) {
    final assignment = _assignmentForOrNull(engineer.id);
    return PublicDemoProjectContextResolver.resolve(
      stage: engineer.stage,
      isCurrentlyAssigned: _currentlyAssignedEngineerIds.contains(engineer.id),
      assignmentProjectId: assignment == null
          ? null
          : _authoritativeProjectIdFor(assignment),
      genuineInterviewProjectId:
          engineer.genuineInterviewProjectId ??
          _game.orderedOfferCandidateProjectIdFor(engineer.id),
      matchingProposalProjectId: workflow
          .matchingProposalFor(engineer.id)
          ?.projectId,
      resolveCandidate: (projectId) =>
          PublicDemoSeededProjectGenerator.regenerate(
            runSeed: s.runSeed,
            projectId: projectId,
          ),
    );
  }

  /// The roster row's own minimal "案件名" addition for an `ordered`
  /// engineer (Issue #239: 参画予定/参画中 truthful project context) — `null`
  /// for every other stage, so the roster row is unchanged for anyone still
  /// mid-pipeline (that detail already lives on the Sales-pipeline card via
  /// [_projectContextFor] directly). Shows only the title when
  /// [unitPriceDisplay] already carries this same project's real rate
  /// (参画中) — repeating the same number twice on one line would not add
  /// information — and adds the rate itself only when [unitPriceDisplay] is
  /// `null` (参画予定, not yet earning — see [_currentUnitPriceDisplayFor]'s
  /// own doc for why that field deliberately stays a dash until
  /// participation actually starts), since that is the one `ordered` case
  /// with no rate shown anywhere else on this row.
  String? _orderedProjectRosterSegment(
    PublicDemoEngineerSales engineer,
    String? unitPriceDisplay,
  ) {
    if (engineer.stage != PublicDemoSalesStage.ordered) return null;
    final context = _projectContextFor(engineer);
    if (context == null) return null;
    return unitPriceDisplay == null
        ? '案件 ${context.title}（月額${context.monthlyRate ~/ 10000}万円）'
        : '案件 ${context.title}';
  }

  /// PR #240 Codex Broad Review P2 fix: [PublicDemoAssignment.projectId] is
  /// identity fixed at creation (see that field's own doc) — it never
  /// changes, even after the July+ replacement mini-cycle
  /// (`replacementStage`) secures a nominally different client for the SAME
  /// assignment slot, because that mini-cycle has no real Phase 4/5/6
  /// [Project] identity of its own to mint (see the Fresh Audit/Result
  /// Report's own "July+ replacement mini-cycle" Known Limitation — this
  /// mini-cycle is a separate, generic state machine, not a Matching/
  /// Interview-backed one). Once [PublicDemoAssignment.replacementStage] is
  /// [PublicDemoReplacementStage.ordered] — the exact point `7月：新案件参画予定`
  /// already declares a new project for next month — [assignment.projectId]
  /// therefore identifies only the ENDING project, never the new one, and is
  /// no longer a truthful "current project" fact: resolving it as if it
  /// were would show the old project's real title directly beside/above
  /// text that already says a different, new project was won. This returns
  /// `null` in exactly that one case so every caller's own generic fallback
  /// renders instead — never fabricating a name for a project with no real
  /// identity to resolve. Every other `replacementStage` (including `none`,
  /// the normal — non-replacement — case, and every earlier in-progress
  /// replacement search stage, where the engineer is still genuinely
  /// working the ORIGINAL project while searching) is unaffected: the
  /// assignment's own identity is still genuinely authoritative there.
  String? _authoritativeProjectIdFor(PublicDemoAssignment assignment) =>
      assignment.replacementStage == PublicDemoReplacementStage.ordered
      ? null
      : assignment.projectId;

  /// The real [Project.title] for [assignment] when it carries a genuine
  /// Phase 6 project-bound, still-authoritative `projectId`
  /// ([_authoritativeProjectIdFor]), else its own already-persisted
  /// [PublicDemoAssignment.projectName] (the generic placeholder, e.g.
  /// '新規開発支援') — the exact same `project?.title ?? assignment
  /// .projectName` convention [PublicDemoAggregate._careerHistoryEntryFor]
  /// already established for the identical lookup, reused here rather than
  /// a second, independently-derived resolution. Never a guessed/invented
  /// name: a `projectId` that fails to resolve (should not happen, but
  /// never assumed) also falls back to [assignment]'s own generic name.
  String _realProjectNameFor(PublicDemoAssignment assignment) {
    final projectId = _authoritativeProjectIdFor(assignment);
    if (projectId == null) return assignment.projectName;
    final candidate = PublicDemoSeededProjectGenerator.regenerate(
      runSeed: s.runSeed,
      projectId: projectId,
    );
    return candidate?.title ?? assignment.projectName;
  }

  /// The confirmed primary-skill display for [engineerId], or `null` when
  /// there is no runtime to read (should not happen post-join, but never
  /// assumed). [beforeCapability] is populated only when
  /// [PublicDemoState.latestGrowthResults] genuinely carries a growth event
  /// for this engineer this month — never a fabricated "no change" delta.
  ({String languageLabel, int capability, int? beforeCapability})?
  _primarySkillDisplayFor(String engineerId) {
    final runtime = s.runtimeForOrNull(engineerId);
    if (runtime == null) return null;
    final languageLabel =
        languageLabels[runtime.primaryLanguage] ?? runtime.primaryLanguage.name;
    PublicDemoMonthlyGrowth? growth;
    for (final result in s.latestGrowthResults) {
      if (result.engineerId == engineerId) {
        growth = result;
        break;
      }
    }
    return (
      languageLabel: languageLabel,
      capability: growth?.capabilityAfter ?? runtime.actualCapability,
      beforeCapability: growth?.capabilityBefore,
    );
  }

  /// Section 2 — 今やるべき社員の行動: every card that carries (or may
  /// carry, depending on state) a next action for the player — `ec(i)`'s
  /// three prior render sites (April, June's still-selling joined
  /// applicants, and RECOVERY-LOOP-1's July-February window),
  /// `employeeConditionCard` (June onward, the raise flow), and
  /// `founderFollowUpCard` (Issue #167's August-February window) — moved
  /// verbatim, in the same order, under the same predicates as the prior
  /// single `Column`. The header itself is suppressed when no card is
  /// eligible this month, matching the existing "no empty heading"
  /// precedent (POST-HOME-FREEZE Small-UX-Fix).
  Widget _employeeNextActionsSection() {
    final cards = <Widget>[
      if (s.month == 4)
        for (var i = 0; i < workflow.engineers.length; i++) ec(i),
      if (s.month == 6)
        for (final a in workflow.applicants.where(
          (a) => s.joinedApplicantIds.contains(a.id) && a.hasJoined,
        ))
          employeeConditionCard(a),
      // Issue #243 FIRST-FUN-YEAR P1 (Fresh Audit Finding 1): a founding
      // engineer who does not reach `ordered` inside April previously had
      // no `ec(i)` render site at all in May, and June only rendered it
      // for a later-joined hire (`s.joinedApplicantIds`) — leaving every
      // founding engineer stuck mid-pipeline with zero interactive control
      // for two full months, resurfacing only once RECOVERY-LOOP-1's July
      // window opened. Widened from "June, joined-applicant only" to "May
      // and June, any engineer not yet ordered and not currently assigned"
      // — the same filter shape the July-February loop below already uses
      // — covering both populations (founding and joined-applicant) under
      // one condition instead of two near-duplicate loops.
      // `showTrainingCard: false` for the same reason RECOVERY-LOOP-1's own
      // loop below already sets it: `_employeeGrowthSection`'s `s.month >=
      // 5` block already renders this same engineer runtime's training
      // card unconditionally, and May/June are both `>= 5` — embedding a
      // second one here would duplicate that card's own key.
      if (s.month == 5 || s.month == 6)
        for (var i = 0; i < workflow.engineers.length; i++)
          if (workflow.engineers[i].stage != PublicDemoSalesStage.ordered &&
              !workflow.assignments.any(
                (assignment) =>
                    assignment.engineerId == workflow.engineers[i].id,
              ))
            ec(i, showTrainingCard: false),
      // RECOVERY-LOOP-1: from July (7) through February (14) — the same
      // window `PublicDemoRecoveryEligibility` enforces — every
      // economically-waiting engineer's card is rendered here, mirroring
      // month 6's own filter (`!assignedEngineerIds.contains(...)`) so the
      // existing sales-flow buttons (`ec(i)`'s own `waiting` → `ordered`
      // branches, plus the Recovery button once `ordered`) are reachable
      // at all past June. `showTrainingCard: false` because
      // `_employeeGrowthSection`'s `s.month >= 5` block already renders
      // every engineer runtime's training card unconditionally —
      // rendering it a second time here would duplicate that same card's
      // key.
      if (s.month >= 7 && s.month < s.runEndMonth)
        for (var i = 0; i < workflow.engineers.length; i++)
          if (!workflow
              .assignedEngineerIds(month: s.month)
              .contains(workflow.engineers[i].id))
            ec(i, showTrainingCard: false),
      if (s.month >= 7)
        for (final a in workflow.applicants.where(
          (a) => s.joinedApplicantIds.contains(a.id) && a.hasJoined,
        ))
          employeeConditionCard(a),
      // Issue #167 FIRST-FUN-YEAR-LATE-GAME-1 Phase 1: the only card a
      // currently-assigned founding engineer gets during August-February —
      // the RECOVERY-LOOP-1 loop above only renders `ec(i)` for
      // economically-waiting engineers in this window, so a still-assigned
      // founding engineer would otherwise have no card at all here (HOME's
      // recommended-action slot binds this exact same `founderFollowUp(e)`
      // handler; see `_addFounderFollowUpCandidate` — no candidate is ever
      // emitted for a button that is not also rendered here).
      if (s.month >= publicDemoFounderFollowUpWindowStart &&
          s.month <= publicDemoFounderFollowUpWindowEnd)
        for (final e in workflow.engineers)
          if (PublicDemoFounderFollowUp.isEligible(
            engineer: e,
            month: s.month,
            assignedEngineerIds: workflow.assignedEngineerIds(month: s.month),
          ))
            founderFollowUpCard(e),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('今やるべき社員の行動', icon: Icons.checklist_outlined),
          ...cards,
        ],
      ),
    );
  }

  /// Section 3 — 参画中案件: SES ACTIVE-PROJECT-VISIBILITY Phase 1's own
  /// render loop, moved verbatim (same filter, same card, same key) — read-
  /// only project status for every currently-assigned engineer
  /// (`assignedEngineerIds` already differs by month; see that getter's
  /// own doc for why). Unconditional on month so an engineer who is still
  /// assigned in August-March keeps a card here even in the window where
  /// Section 2's RECOVERY-LOOP-1 loop stops rendering `ec(i)` for them.
  Widget _employeeActiveProjectsSection() {
    final cards = <Widget>[
      for (final a in workflow.assignments)
        if (workflow.assignedEngineerIds(month: s.month).contains(a.engineerId))
          activeProjectStatusCard(a),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('参画中案件', icon: Icons.work_outline),
          ...cards,
        ],
      ),
    );
  }

  /// Section 4 — 成長・SkillSheet・研修: `_growthResultsSection` (先月の成長結果,
  /// its own internal sub-heading unchanged) and the internal-training
  /// loop, moved verbatim. Issue #168 Finding B: May used to be the one gap
  /// in the training loop — April's `ec(i)` embeds its own training card
  /// (`showTrainingCard` defaults true) and this unconditional block
  /// covered June onward, but nothing rendered a training card in May at
  /// all. That silently cost every founding engineer one month of
  /// `PublicDemoGrowthEngine`'s `internalTraining` growth on the way to
  /// `fieldSalesCapabilityRequirement`, with no rule change needed to fix
  /// it — `PublicDemoInternalTrainingTransaction` was never month-gated to
  /// begin with (see its own doc). Starting the unconditional block in May
  /// instead of June closes that gap. SkillSheet has no standalone card in
  /// this tab — its existing entry point (SkillSheet確認 inside `ec(i)`) is
  /// already reachable from Section 2, unchanged.
  ///
  /// `hasVisibleTrainingCard` mirrors `internalTrainingCard`'s own
  /// `assigned` guard so the header is suppressed on a month where every
  /// runtime would render as `SizedBox.shrink()` (currently assigned) —
  /// matching the existing "no empty heading" precedent (POST-HOME-FREEZE
  /// Small-UX-Fix) rather than introducing a new rule about who gets a
  /// training card.
  Widget _employeeGrowthSection() {
    final hasGrowth = s.latestGrowthResults.isNotEmpty;
    final hasVisibleTrainingCard =
        s.month >= 5 &&
        s.engineerRuntimes.any(
          (r) => !_currentlyAssignedEngineerIds.contains(r.engineerId),
        );
    if (!hasGrowth && !hasVisibleTrainingCard) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('成長・スキルシート・研修', icon: Icons.trending_up),
          if (hasGrowth) _growthResultsSection(),
          if (s.month >= 5)
            for (final runtime in s.engineerRuntimes)
              internalTrainingCard(
                engineerId: runtime.engineerId,
                engineerName: _engineerName(runtime.engineerId),
              ),
        ],
      ),
    );
  }

  /// [icon] is purely decorative and optional — every existing call site
  /// (Sales/Accounting/Year-End) omits it and renders exactly as before;
  /// only the 社員タブ's own 4 section headers pass one, matching the
  /// Canonical Visual Reference's iconography.
  Widget _sectionHeader(String title, {IconData? icon}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
      ],
    ),
  );
}
