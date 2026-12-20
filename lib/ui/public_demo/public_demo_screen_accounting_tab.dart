part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: 会計タブ。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SAccountingTab on _S {
  /// 会計 (index 3) — finance detail this Issue moves off HOME: the latest
  /// monthly cash-flow card, the payroll/fixed-cost summary, the summer
  /// bonus decision, and the monthly/fiscal-year-close narrative. No
  /// finance figure is recomputed here — every value is read from the same
  /// authoritative [s]/[_financeSummary] this screen has always held.
  ///
  /// SES ACCOUNTING-UI-PHASE-1: re-organized into five information-
  /// hierarchy sections, read top-to-bottom the way a player actually needs
  /// them — 1) 現在の資金状態 ([_accountingFundStatusSection], new — a
  /// read-only snapshot of [PublicDemoState.cash]/[financialStatus], both
  /// already-authoritative fields this screen reads elsewhere, e.g.
  /// [PublicDemoCashShortageCard] on HOME), 2) 今月の収支
  /// ([_accountingMonthlyBalanceSection] — [_monthlyCashFlowSection] plus
  /// [PublicDemoFinanceSummarySection], moved verbatim), 3)
  /// 将来の資金予測・リスク ([_accountingForecastSection], new — the existing
  /// [PublicDemoCashForecast]/[PublicDemoCashStatusPresentation] pure models
  /// HOME's own Navigator cash advice, [_cashForecastAdvice], already reuses
  /// for its own guidance, read here directly as a short table instead of
  /// only surfacing indirectly once a shortage has already hit), 4)
  /// 今月必要な経営判断 ([_accountingDecisionSection] — the July summer-bonus
  /// decision card, moved verbatim), 5) 月次結果 / Year-End
  /// ([_accountingMonthlyResultSection] — the August start-result narrative
  /// and [PublicDemoYearEndResultCard], moved verbatim). Every card, key,
  /// month gate, and figure below is moved from the prior single flat
  /// `Column` — no new domain rule, save field, or Finance/Balance/Month
  /// transition/Year-End authority is introduced.
  ///
  /// The one presentation fix this phase makes (Fresh Audit): the finance
  /// summary's title now truthfully distinguishes a pre-close baseline from
  /// a settled actual instead of always claiming a same-month forecast —
  /// see [PublicDemoFinanceSummaryModel.isSettled]'s own doc. No
  /// payroll/fixedCosts figure changes.
  Widget _buildAccountingTab(BuildContext c) => !_tabDetails
      // プレイ検証の指摘6: the chart takes the spare height (no blank band).
      ? PublicDemoFillViewport(
          storageKey: const PageStorageKey('public-demo-accounting-tab'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          fill: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _accountingTopSection()),
              _tabDetailsOpener('詳しい内訳（月次の結果・決算・賞与）'),
            ],
          ),
        )
      : ListView(
          key: const PageStorageKey('public-demo-accounting-tab'),
          addSemanticIndexes: false,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!_tabDetails) ...[
                  _accountingTopSection(),
                  _tabDetailsOpener('詳しい内訳（月次の結果・決算・賞与）'),
                ] else ...[
                  _tabDetailsCloser(),
                  _accountingFundStatusSection(),
                  _accountingMonthlyBalanceSection(),
                  _accountingForecastSection(),
                  _accountingLoanAndValueSection(),
                  _accountingDecisionSection(),
                  _accountingMonthlyResultSection(c),
                ],
              ],
            ),
          ],
        );

  /// Section 1 — 現在の資金状態: the tab's Visual Hero. A lightweight,
  /// always-rendered, read-only snapshot of
  /// [PublicDemoState.cash]/[financialStatus] — the same two authoritative
  /// fields [PublicDemoCashShortageCard] and the bankruptcy terminal card
  /// (both HOME-only) already read, given the large-cash-figure + status
  /// badge treatment the Canonical Visual Reference's own サマリー screen
  /// gives 現在の現金 (SES ACCOUNTING VISUAL COMPLETE). No new fact,
  /// threshold, or aggregate; [_financialStatusLabel]/[_financialStatusTone]
  /// only name/color the four states [PublicDemoFinancialStatus] already
  /// recognizes, and the hero keeps rendering the exact
  /// `'現在の現預金 ${formatYen(s.cash)}'` label the pre-existing regression
  /// suite (`public_demo_accounting_ui_phase1_test.dart`) already matches
  /// with `find.textContaining('現在の現預金')` — split across a caption
  /// `Text` and the large value `Text` rather than one line, but still a
  /// single `Text` carrying that exact substring.
  ///
  /// 前回決算の収支 (SES HUMAN-REPLAY PRE-FIX P1): only shown once a real
  /// monthly close exists ([PublicDemoState.latestMonthlyCashFlow]
  /// non-null) — before the first close (April) there is no prior close to
  /// show, so the line is omitted entirely rather than showing a fabricated
  /// "no change". [PublicDemoMonthlyCashFlow.netCashMovement] is an
  /// existing getter (`closingCash - openingCash`, FINANCE-UX-1) — no new
  /// calculation is introduced here.
  ///
  /// Wording: this value is the *previous settled month's own* net cash
  /// movement (that month's closingCash minus its openingCash) — it is not
  /// a comparison between two different months' totals. The prior label
  /// ("前月比", "vs. previous month") read as a month-over-month comparison
  /// and was misleading; "前回決算の収支" (the previous settlement's net
  /// cash flow) states the same authoritative figure without implying a
  /// comparison that was never computed. This matches the existing
  /// "最終決算月" ([latestMonthlyCashFlow]'s own month label, used
  /// elsewhere on this screen) terminology already established for this
  /// same record.
  ///
  /// 今月の売上 / 今月の支出 tiles (P0 goal 4): the same [flow.revenue] /
  /// [flow.totalOutflow] facts [PublicDemoMonthlyCashFlowCard] (Section 2)
  /// already displays, surfaced again here as an at-a-glance pair — matching
  /// the Reference's サマリー screen, which shows the same two figures
  /// prominently above its own 収支詳細 breakdown. Hidden before the first
  /// close for the same reason the delta line is.
  Widget _accountingFundStatusSection() {
    final flow = s.latestMonthlyCashFlow;
    final tone = _financialStatusTone(s.financialStatus);
    String? deltaText;
    bool? deltaPositive;
    if (flow != null) {
      final delta = flow.netCashMovement;
      deltaPositive = delta >= 0;
      deltaText = '前回決算の収支 ${delta >= 0 ? '+' : '-'}${formatYen(delta.abs())}';
    }
    return Padding(
      key: const Key('public-demo-accounting-fund-status-section'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(
            '現在の資金状態',
            icon: Icons.account_balance_wallet_outlined,
          ),
          PublicDemoAccountingCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PublicDemoAccountingCashHero(
                  label: '現在の現預金',
                  cashText: formatYen(s.cash),
                  deltaText: deltaText,
                  deltaPositive: deltaPositive,
                ),
                const SizedBox(height: 10),
                PublicDemoAccountingStatusBadge(
                  label: _financialStatusLabel(s.financialStatus),
                  tone: tone,
                ),
                if (flow != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: PublicDemoAccountingStatTile(
                          icon: Icons.arrow_upward,
                          iconColor: const Color(0xFF1B7A3B),
                          label: '今月の売上',
                          primaryText: formatYen(flow.revenue),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: PublicDemoAccountingStatTile(
                          icon: Icons.arrow_downward,
                          iconColor: const Color(0xFFB3261E),
                          label: '今月の支出',
                          primaryText: formatYen(flow.totalOutflow),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _financialStatusLabel(PublicDemoFinancialStatus status) =>
      switch (status) {
        PublicDemoFinancialStatus.normal => '健全',
        PublicDemoFinancialStatus.cashShortage => '資金不足（猶予期間中）',
        PublicDemoFinancialStatus.bankruptcy => '倒産（第1期終了）',
        PublicDemoFinancialStatus.marchCashShortageFailure => '年度末資金不足（第1期終了）',
      };

  PublicDemoAccountingTone _financialStatusTone(
    PublicDemoFinancialStatus status,
  ) => switch (status) {
    PublicDemoFinancialStatus.normal => PublicDemoAccountingTone.positive,
    PublicDemoFinancialStatus.cashShortage => PublicDemoAccountingTone.caution,
    PublicDemoFinancialStatus.bankruptcy => PublicDemoAccountingTone.negative,
    PublicDemoFinancialStatus.marchCashShortageFailure =>
      PublicDemoAccountingTone.negative,
  };

  /// Section 2 — 今月の収支: [_monthlyCashFlowSection] (the latest closed
  /// month's full cash-flow breakdown) and [PublicDemoFinanceSummarySection]
  /// (the payroll/fixed-cost at-a-glance figures), moved verbatim from the
  /// prior flat body — same widgets, same keys, same [_financeSummary]
  /// read. Always non-empty: [PublicDemoFinanceSummarySection] itself never
  /// shrinks to nothing (unlike [_monthlyCashFlowSection], which shows
  /// nothing before the first close), so this section's own header never
  /// needs a "no empty heading" guard.
  Widget _accountingMonthlyBalanceSection() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('今月の収支', icon: Icons.receipt_long_outlined),
        _monthlyCashFlowSection(),
        PublicDemoFinanceSummarySection(summary: _financeSummary),
      ],
    ),
  );

  /// 再設計 第1段階: 借入と企業価値の見込み. In May, the one-time founding
  /// loan choice ([PublicDemoAggregate.takeFoundingLoan]); once taken, the
  /// balance and repayment schedule; always, the running enterprise-value
  /// projection ([PublicDemoEnterpriseValue]) and the title it would earn
  /// — labelled 見込み until the March close makes it the year-end result.
  Widget _accountingLoanAndValueSection() {
    final value = PublicDemoEnterpriseValue.evaluate(
      state: s,
      workflow: workflow,
      departureCount: _game.management.departuresInYearOf(_game.state.month),
    );
    final isFinal = s.fiscalYearCompleted;
    return Padding(
      key: const Key('public-demo-accounting-loan-value-section'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('借入と企業価値', icon: Icons.trending_up_outlined),
          if (s.canTakeFoundingLoan)
            PublicDemoAccountingCard(
              key: const Key('public-demo-founding-loan-offer'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('創業融資（5月だけ・1回だけ）'),
                  Text(
                    '${formatYen(PublicDemoFoundingLoan.principal)}を利息なしで借りられます。'
                    '11月から毎月${formatYen(PublicDemoFoundingLoan.monthlyRepayment)}ずつ返済します。'
                    '年度末の企業価値では借入残を差し引きます。',
                  ),
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    key: const Key('public-demo-take-founding-loan'),
                    onPressed: () => _commitAggregate(_game.takeFoundingLoan()),
                    child: Text(
                      '${formatYen(PublicDemoFoundingLoan.principal)}を借りる',
                    ),
                  ),
                ],
              ),
            ),
          if (s.foundingLoanTaken)
            PublicDemoAccountingCard(
              key: const Key('public-demo-founding-loan-status'),
              child: Text(
                '借入残 ${formatYen(s.foundingLoanBalance)}'
                '（11月から毎月${formatYen(PublicDemoFoundingLoan.monthlyRepayment)}返済）',
              ),
            ),
          PublicDemoAccountingCard(
            key: const Key('public-demo-enterprise-value-projection'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isFinal
                      ? '年度末の企業価値 ${formatYen(value.value)}'
                      : '企業価値の見込み ${formatYen(value.value)}',
                ),
                Text(
                  isFinal
                      ? '称号 ${value.title.label}'
                      : '今のペースなら 称号 ${value.title.label}',
                ),
                Text(
                  '純資金 ${formatYen(value.netCash)}'
                  '${value.officeDeposit > 0 ? '（うち敷金 ${formatYen(value.officeDeposit)}）' : ''}'
                  ' ＋ 稼ぐ力（6か月分）${formatYen(value.earningPower)}'
                  ' − 待機コスト（6か月分）${formatYen(value.waitingCost)}'
                  '${value.departureCount > 0 ? ' − 退職 ${formatYen(value.departureLoss)}' : ''}'
                  '（稼ぐ力には、社員の満足度の平均で決まる定着係数 ${value.retentionCoefficient} を掛けています）',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Section 3 — 将来の資金予測・リスク: [PublicDemoCashForecast.forecast], the
  /// exact same pure, confirmed-information-only projection
  /// [_cashForecastAdvice] (HOME's own Navigator cash guidance) already
  /// reads, rendered here directly as a short table so a player can see the
  /// company's near-term cash risk without a shortage having actually hit
  /// yet — [PublicDemoCashShortageCard] (HOME only) still owns the reactive
  /// warning once [PublicDemoState.financialStatus] actually becomes
  /// [PublicDemoFinancialStatus.cashShortage]; this section never restates
  /// that card's own headline/evidence text. [PublicDemoCashStatusPresentation
  /// .fromForecast] supplies the same three-state safe/shortage/unavailable
  /// verdict [_cashForecastAdvice] already derives — no new threshold,
  /// forecast horizon, or recomputation of its own.
  ///
  /// Hidden entirely once the forecast window is empty
  /// ([PublicDemoCashForecastResult.months] — close-blocked: fiscal year
  /// completed or an already-terminal financial status): there is no
  /// further close ahead to project, matching this tab's existing
  /// "no empty heading" precedent (POST-HOME-FREEZE Small-UX-Fix).
  ///
  /// SES ACCOUNTING VISUAL COMPLETE (P1): the plain month-by-month text list
  /// gains a truthful simple bar visualization
  /// ([PublicDemoAccountingForecastBar]) alongside — never instead of — the
  /// exact existing headline/per-month `Text` a pre-existing regression
  /// suite (`public_demo_accounting_ui_phase1_test.dart`) already matches
  /// verbatim with `find.textContaining`. Each bar's fraction is a pure
  /// rendering-scale choice (`closingCash / scaleMax`, [_forecastScaleMax])
  /// derived only from the same [PublicDemoCashForecastMonth.closingCash]
  /// figures already shown as text — it introduces no new financial
  /// calculation or threshold. The headline is also wrapped in
  /// [PublicDemoAccountingAlertCard] (アラート・アドバイス, Reference goal 5) —
  /// same tone semantics as [_financialStatusTone] (caution for a forecasted
  /// shortage, positive when safe) — and 入金予定 ([PublicDemoState
  /// .pendingRevenue], the exact same authoritative field/label HOME's own
  /// compact KPI already shows) is surfaced once as a concise fact tile,
  /// since it directly explains next month's [PublicDemoCashForecastMonth
  /// .cashReceived].
  Widget _accountingForecastSection() {
    final forecast = PublicDemoCashForecast.forecast(
      state: s,
      workflow: workflow,
    );
    if (forecast.months.isEmpty) return const SizedBox.shrink();
    final status = PublicDemoCashStatusPresentation.fromForecast(forecast);
    final isShortage = status.status == PublicDemoCashStatus.shortage;
    final scaleMax = _forecastScaleMax(forecast);
    return Padding(
      key: const Key('public-demo-accounting-forecast-section'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('将来の資金予測・リスク', icon: Icons.query_stats_outlined),
          PublicDemoAccountingCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PublicDemoAccountingAlertCard(
                  tone: isShortage
                      ? PublicDemoAccountingTone.caution
                      : PublicDemoAccountingTone.positive,
                  icon: isShortage
                      ? Icons.warning_amber_outlined
                      : Icons.check_circle_outline,
                  child: Text(
                    isShortage
                        ? '${publicDemoMonthLabel(status.shortageMonth!)}に資金がマイナスになる見込みです。'
                        : '今後${forecast.months.length}回の決算見込みでは資金不足はありません。',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                PublicDemoAccountingStatTile(
                  icon: Icons.schedule_outlined,
                  label: '入金予定',
                  primaryText: formatYen(s.pendingRevenue),
                ),
                const SizedBox(height: 10),
                for (final month in forecast.months)
                  Padding(
                    key: Key(
                      'public-demo-accounting-forecast-month-${month.month}',
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${publicDemoMonthLabel(month.month)}末 現預金見込み '
                          '${formatYen(month.closingCash)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: month.isNegative
                                ? Colors.red.shade700
                                : null,
                            fontWeight: month.isNegative
                                ? FontWeight.w600
                                : null,
                          ),
                        ),
                        const SizedBox(height: 3),
                        PublicDemoAccountingForecastBar(
                          fraction: month.isNegative
                              ? 0
                              : month.closingCash / scaleMax,
                          isNegative: month.isNegative,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Pure rendering-scale helper for [_accountingForecastSection]'s bars: the
  /// largest non-negative cash figure across the current balance and every
  /// projected closing cash, so every bar's fraction stays comparable and
  /// within 0..1. Never less than 1 (avoids a division by zero when every
  /// figure in view happens to be zero or negative) — this is a display
  /// scale only, never a financial threshold.
  int _forecastScaleMax(PublicDemoCashForecastResult forecast) {
    var maxValue = s.cash > 0 ? s.cash : 0;
    for (final month in forecast.months) {
      if (month.closingCash > maxValue) maxValue = month.closingCash;
    }
    return maxValue > 0 ? maxValue : 1;
  }

  /// Section 4 — 今月必要な経営判断: the July summer-bonus decision card,
  /// moved verbatim (same `s.month == 7` gate, same
  /// [_summerBonusDecisionRequired] check, same [decideSummerBonus] handler,
  /// same [Key]) from the prior flat body. Suppressed outside July —
  /// matching this tab's existing "no empty heading" precedent — since no
  /// other month currently has an active finance decision of its own.
  Widget _accountingDecisionSection() {
    if (s.month != 7) return const SizedBox.shrink();
    return Padding(
      key: const Key('public-demo-accounting-decision-section'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('今月必要な経営判断', icon: Icons.fact_check_outlined),
          PublicDemoAccountingCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: const [
                    Icon(
                      Icons.card_giftcard_outlined,
                      size: 16,
                      color: Color(0xFF8A5A00),
                    ),
                    SizedBox(width: 6),
                    Text('夏季賞与', style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _summerBonusDecisionRequired
                      ? '7月終了前に支給内容を選びましょう。'
                      : '選択済み：${switch (s.summerBonusSelection) {
                          PublicDemoSummerBonusPlan.none => 'なし',
                          PublicDemoSummerBonusPlan.half => '0.5か月',
                          PublicDemoSummerBonusPlan.one => '1か月',
                        }}',
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: const Key('public-demo-summer-bonus-decision'),
                  onPressed: decideSummerBonus,
                  child: Text(
                    _summerBonusDecisionRequired ? '夏季賞与を決める' : '夏季賞与を変更',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Section 5 — 月次結果 / Year-End: the August start-result narrative
  /// (SES POST-HOME-FREEZE Small-UX-Fix; only August in this range has a
  /// body — see that fix's own note, carried verbatim) and, once the fiscal
  /// year completes, [PublicDemoYearEndResultCard] (SES YEAR-END-PHASE-1,
  /// carried verbatim including its own `public-demo-fiscal-year-complete`
  /// key and restart wiring — [_confirmRestartFromApril] ->
  /// [_restartGame], the same canonical restart the dev-menu and bankruptcy
  /// terminal cards already use). Suppressed entirely when neither applies,
  /// matching this tab's existing "no empty heading" precedent — the
  /// pre-existing regression
  /// (public_demo_01_accounting_tab_empty_heading_test.dart) keeps
  /// asserting `findsNothing` on months this section also has nothing to
  /// show for.
  Widget _accountingMonthlyResultSection(BuildContext c) {
    final hasAugustResult = s.month == 8;
    if (!hasAugustResult && !s.fiscalYearCompleted) {
      return const SizedBox.shrink();
    }
    return Padding(
      key: const Key('public-demo-accounting-monthly-result-section'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('月次結果 / Year-End', icon: Icons.flag_outlined),
          if (hasAugustResult)
            PublicDemoAccountingCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${publicDemoMonthLabel(s.month)}開始結果',
                    style: Theme.of(c).textTheme.titleLarge,
                  ),
                  const Text('7月分の給与を反映しました'),
                  Text(
                    s.summerBonusPaidAmount == 0
                        ? '夏季賞与 なし'
                        : '夏季賞与 ¥${s.summerBonusPaidAmount}',
                  ),
                ],
              ),
            ),
          if (s.fiscalYearCompleted)
            PublicDemoYearEndResultCard(
              data: PublicDemoYearEndDisplayData.fromPublicDemoState(s),
              enterpriseValue: PublicDemoEnterpriseValue.evaluate(
                state: s,
                workflow: workflow,
                departureCount: _game.management.departuresInYearOf(
                  _game.state.month,
                ),
              ),
              isReplaying: _isRestarting,
              onReplay: _confirmRestartFromApril,
              onOpenResult: () => unawaited(_showYearEndResult()),
              onContinue: _game.canContinueToNextYear
                  ? _continueToNextYear
                  : null,
              onNextTerm: _game.canContinueToNextYear
                  ? null
                  : _confirmStartNextTerm,
              nextTermLabel: s.playMode.label,
              replayLabel: _modeSelectEnabled ? '遊び方を選び直す' : '4月からもう一度',
              termNumber: s.year,
            ),
        ],
      ),
    );
  }
}
