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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('「${option.label}」に決めました。')),
        );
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
      monthLabel: monthly == null ? null : '月を進める（${monthly.label}）',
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
        PublicDemoTopBar(
          display: display,
          onSettings: _openSettings,
          settingsOpen: _selectedTabIndex == _S._menuTabIndex,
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
