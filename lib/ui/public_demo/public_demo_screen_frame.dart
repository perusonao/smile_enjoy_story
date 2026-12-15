part of 'public_demo_01_placeholder_screen.dart';

/// 再設計 第3段階「見た目と物語」: 常駐フレーム（上部バー・稼ぐ力帯・
/// ひより1行・下部4タブ）と、新しいホーム（山場カード＋判断待ち最大3件＋
/// 月を進める）、判断シートの入口。
extension _SFrame on _S {
  PublicDemoFrameDisplay get _frameDisplay => PublicDemoFrameDisplay.of(_game);

  /// "見送る／様子を見る" で閉じた判断の id（月ごと）.
  Set<String> get _dismissedThisMonth => {
    for (final key in _dismissedDecisionKeys)
      if (key.startsWith('${s.month}:')) key.substring('${s.month}:'.length),
  };

  List<PublicDemoPendingDecision> get _pendingDecisions =>
      PublicDemoDecisions.of(_game, dismissed: _dismissedThisMonth);

  List<String> get _hiyoriLines =>
      PublicDemoHiyoriLines.of(_game, _pendingDecisions);

  void _toggleHiyori() => _setState(() => _hiyoriExpanded = !_hiyoriExpanded);

  void _openSettings() {
    _setState(() {
      _hiyoriExpanded = false;
      _selectedTabIndex = _selectedTabIndex == _S._menuTabIndex
          ? _S._homeTabIndex
          : _S._menuTabIndex;
    });
  }

  /// Opens the 判断シート of [decision] and applies the choice.
  Future<void> _openDecision(PublicDemoPendingDecision decision) async {
    final spec = PublicDemoDecisions.specFor(_game, decision);
    final choice = await showPublicDemoDecisionSheet(context, spec);
    if (!mounted || choice == null) return;
    final before = _game;
    final result = PublicDemoDecisions.apply(_game, decision, choice);
    if (PublicDemoDecisions.dismisses(decision, choice) &&
        identical(result.aggregate, before)) {
      _setState(() => _dismissedDecisionKeys.add('${s.month}:${decision.id}'));
    }
    _commitAggregate(result.aggregate);
    switch (result.followUp) {
      case PublicDemoDecisionFollowUp.openPeople:
        _switchTab(_S._employeesTabIndex);
      case PublicDemoDecisionFollowUp.openSales:
        _switchTab(_S._salesTabIndex);
      case PublicDemoDecisionFollowUp.none:
        break;
    }
    if (!identical(result.aggregate, before) && mounted) {
      final option = spec.options.where((o) => o.id == choice).firstOrNull;
      if (option != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('「${option.label}」に決めました。')));
      }
    }
  }

  Widget _buildNewHomeTab(BuildContext c) {
    final pending = _pendingDecisions;
    final highlight = PublicDemoHighlight.of(_game, pending);
    final rows = [
      for (final decision in pending)
        if (decision.id != highlight.decision?.id) decision,
    ].take(PublicDemoDecisions.homeLimit).toList();
    final monthly = _monthlyPrimaryAction;
    return PublicDemoHomeView(
      highlight: highlight,
      decisions: rows,
      pendingCount: pending.length,
      onOpenDecision: (decision) => unawaited(_openDecision(decision)),
      monthLabel: monthly?.label,
      scrollController: _scrollController,
      onAdvanceMonth: monthly == null || !monthly.enabled
          ? null
          : monthly.onPressed,
      alerts: [
        if (s.financialStatus == PublicDemoFinancialStatus.cashShortage)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PublicDemoCashShortageCard(
              state: s,
              nextClose: _nextCloseForecastEntry,
              onConfirm: () => unawaited(_showCashShortageExplanation()),
            ),
          ),
        if (s.isFinanciallyTerminal)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _bankruptcyTerminalCard(),
          ),
      ],
    );
  }

  /// 上部バー＋稼ぐ力帯＋（タブ本文とひよりの展開）＋ひより1行.
  Widget _buildFrameBody(BuildContext c, Widget tabBody) {
    final display = _frameDisplay;
    final lines = _hiyoriLines;
    final caution =
        (display.nextMonthEndCash ?? display.cash) < 0 ||
        display.faces.any((f) => f.state == PublicDemoFaceState.danger);
    return Column(
      children: [
        // 旧 AppBar の題名「S.E.S. Public Demo 0.1」は画面から消えたが、
        // 読み上げ（とブラウザの E2E）ではこのデモだと分かるように残す。
        Semantics(
          container: true,
          label: 'S.E.S. Public Demo 0.1',
          child: PublicDemoTopBar(
            display: display,
            onSettings: _openSettings,
            settingsOpen: _selectedTabIndex == _S._menuTabIndex,
          ),
        ),
        PublicDemoEarningBand(
          display: display,
          onTap: () => _switchTab(_S._employeesTabIndex),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(child: tabBody),
              if (_hiyoriExpanded)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: PublicDemoHiyoriExpanded(
                    lines: lines,
                    onClose: _toggleHiyori,
                  ),
                ),
            ],
          ),
        ),
        PublicDemoHiyoriLine(
          message: lines.first,
          expanded: _hiyoriExpanded,
          onToggle: _toggleHiyori,
          caution: caution,
        ),
      ],
    );
  }
}

/// 再設計 第3段階: 人・営業・会計タブの上段（新しいカード）。下段には第2段階
/// までの詳しい操作（スキルシート・研修・案件マッチング・決算など）が続く。
extension _SFrameTabs on _S {
  Widget _stage3SectionTitle(
    String title, {
    String? trailing,
    Key? key,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.only(top: 2, bottom: 4),
    child: Row(
      children: [
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              trailing,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: PublicDemoFrameMetrics.bodyFont),
            ),
          ),
        ],
      ],
    ),
  );

  void _candidateInterview(PublicDemoCandidateCardData data) {
    final index = workflow.applicants.indexWhere(
      (a) => a.id == data.applicantId,
    );
    if (index < 0) return;
    final applicant = workflow.applicants[index];
    if (applicant.stage == PublicDemoApplicantStage.applied) {
      unawaited(_reviewResumeAndOpenSkillSheet(applicant));
      return;
    }
    recruit(index);
  }

  void _candidateDecline(PublicDemoCandidateCardData data) {
    final applicant = workflow.applicants
        .where((a) => a.id == data.applicantId)
        .firstOrNull;
    if (applicant == null) return;
    if (applicant.stage == PublicDemoApplicantStage.applied) {
      _commitAggregate(
        _game.reviewResume(applicant.id).rejectApplicant(applicant.id),
      );
      return;
    }
    _rejectApplicant(applicant.id);
  }

  /// 人タブの上段: 社員カード（粗利横棒・待機は赤字・満足度3段）と候補者カード.
  Widget _peopleTopSection() {
    final employees = PublicDemoEmployeeCardData.ofAll(_game);
    final candidates = PublicDemoCandidateCardData.ofAll(_game);
    final warned = {
      for (final d in _pendingDecisions)
        if (d.kind == PublicDemoDecisionKind.departureWarning) d.engineerId: d,
    };
    return Column(
      key: const Key('public-demo-people-top'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stage3SectionTitle('社員', trailing: '${employees.length}名'),
        for (final data in employees) ...[
          PublicDemoEmployeeCard(
            data: data,
            onTap: warned[data.engineerId] == null
                ? null
                : () => unawaited(_openDecision(warned[data.engineerId]!)),
          ),
          const SizedBox(height: 6),
        ],
        if (candidates.isNotEmpty) ...[
          _stage3SectionTitle('候補者', trailing: '${candidates.length}名・面接は手番1'),
          for (final data in candidates) ...[
            PublicDemoCandidateCard(
              data: data,
              onInterview:
                  data.stage == PublicDemoApplicantStage.resumeReviewed &&
                      s.salesRemaining <= 0
                  ? null
                  : () => _candidateInterview(data),
              onDecline: () => _candidateDecline(data),
            ),
            const SizedBox(height: 6),
          ],
        ],
      ],
    );
  }

  /// 営業タブの上段: 進行中の3段（提案中/面談/結果待ち）と今月の案件カード4枚.
  Widget _salesTopSection() {
    final phases = PublicDemoSalesPhase.of(_game);
    final projects = PublicDemoProjectCardData.ofMonth(_game);
    return Column(
      key: const Key('public-demo-sales-top'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stage3SectionTitle('進行中の営業'),
        PublicDemoSalesPipeline(phases: phases),
        const SizedBox(height: 4),
        _stage3SectionTitle('今月の案件', trailing: '${projects.length}件・タップで提案へ'),
        for (final data in projects) ...[
          PublicDemoProjectCard(data: data, onTap: _openProjectMatching),
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  /// 会計タブの上段: 現金推移・収支3行・企業価値内訳（常時表示）.
  Widget _accountingTopSection() => Column(
    key: const Key('public-demo-accounting-top'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PublicDemoAccountingSummary(
        display: PublicDemoAccountingDisplay.of(_game),
      ),
    ],
  );

  /// 人・営業・会計タブは、標準では第3段階のカードだけを出し（スクロールを
  /// 減らす）、第2段階までの詳しい操作・内訳は「詳しく見る」で切り替える。
  Widget _tabDetailsOpener(String label) => Align(
    alignment: Alignment.centerRight,
    child: TextButton.icon(
      key: const Key('public-demo-tab-details-open'),
      onPressed: () => _setState(() => _tabDetails = true),
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        minimumSize: const Size(0, 36),
      ),
      iconAlignment: IconAlignment.end,
      icon: const Icon(Icons.chevron_right, size: 18),
      label: Text(label, style: const TextStyle(fontSize: 13)),
    ),
  );

  Widget _tabDetailsCloser() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      key: const Key('public-demo-tab-details-close'),
      onPressed: () => _setState(() => _tabDetails = false),
      icon: const Icon(Icons.chevron_left, size: 18),
      label: const Text('カード表示に戻る', style: TextStyle(fontSize: 13)),
    ),
  );
}
