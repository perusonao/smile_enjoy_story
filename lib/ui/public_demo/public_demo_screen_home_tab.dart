part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: ホームタブ。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SHomeTab on _S {
  // The app-wide FilledButton theme (lib/ui/theme.dart) sets only
  // `vertical: 14` padding, which zeroes out the horizontal padding
  // (EdgeInsets.symmetric defaults an omitted side to 0) instead of leaving
  // Material 3's own default (24) in place. Every stage-action button in
  // Public Demo (SkillSheet確認, 営業開始, 上位会社面談, 客先面談（0枠）, ...)
  // is a FilledButton/FilledButton.tonal that shrink-wraps its content, so
  // that theme bug reads as cramped, edge-to-edge label text rather than an
  // actual clip — worst on the longer Japanese labels. Fixed locally here
  // (rather than in the shared theme) to keep this change scoped to Public
  // Demo, as requested, instead of restyling every button in the app.
  // Vertical padding (and with it the >=48dp tap target) is left untouched.
  ButtonStyle? _publicDemoFilledButtonStyle(BuildContext c) =>
      Theme.of(c).filledButtonTheme.style?.copyWith(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      );

  /// HOME-COMPACT-1B.4 FIX1: whether this is the one state the fix targets
  /// — an actual, already-realized cash shortage, not the preventive
  /// caution window ([_cashForecastAdvice] covers that, and is unaffected
  /// by this flag: it already returns `null` once [PublicDemoState
  /// .financialStatus] leaves `normal`, i.e. exactly when this is `true`).
  /// Read straight from the same authoritative field
  /// [PublicDemoCashShortageCard] itself gates on — never a second,
  /// independently-derived notion of "shortage".
  bool get _isActualCashShortage =>
      s.financialStatus == PublicDemoFinancialStatus.cashShortage;

  /// The Navigator card's advice, compacted for [_isActualCashShortage]
  /// only. [PublicDemoCashShortageCard] — rendered immediately above the
  /// Navigator whenever this is true — already states the full reason
  /// (the same evidence figures, the recovery rule, what stays usable and
  /// what is restricted); the "ひよりからのアドバイス" bubble's generic
  /// "確認してから進めましょう" explanation would only restate that a second
  /// time while costing real height the acceptance criteria need back for
  /// 社員概要. Every other field (title/headline/message/semantic/CTA/
  /// secondary — the actual guidance and its dispatch) is passed through
  /// unchanged; only [HomeNavigatorAdvice.explanation] is dropped, and only
  /// for this one state.
  HomeNavigatorAdvice? _compactedForShortage(HomeNavigatorAdvice? advice) {
    if (!_isActualCashShortage || advice == null) return advice;
    return HomeNavigatorAdvice(
      title: advice.title,
      headline: advice.headline,
      message: advice.message,
      semantic: advice.semantic,
      ctaLabel: advice.ctaLabel,
      onCtaPressed: advice.onCtaPressed,
      secondaryLabel: advice.secondaryLabel,
      onSecondaryPressed: advice.onSecondaryPressed,
    );
  }

  /// HOME (index 0) — summary/decision surface only. PUBLIC-DEMO-HOME-UI-3B:
  /// this used to be the single screen everything lived on; the full
  /// employee roster/training list and the full finance detail that used to
  /// render below these sections are gone from here — they are real content
  /// on the 社員 and 会計 tabs now (see [_buildEmployeesTab] /
  /// [_buildAccountingTab]), not merely scrolled past. Every widget below
  /// is unchanged from PUBLIC-DEMO-HOME-UI-3A/HOME-COMPACT-1B — only the
  /// legacy detail sections that used to follow them in the same ListView
  /// are gone from this method.
  Widget _buildHomeTab(BuildContext c, HomeNavigatorAdvice? navigatorAdvice) =>
      ListView(
        key: const PageStorageKey('public-demo-home-tab'),
        controller: _scrollController,
        // SES HOME One-Screen Final Fit: top/bottom trimmed again, from
        // 4/16 — the initial 360x800/390x844 April view must fit with no
        // scroll at all (see the result report's before/after overflow
        // measurement), and this outer padding is real slack, never text
        // or touch-target room. Left/right stay 16 so every card keeps its
        // existing horizontal margin.
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // HOME-RUNTIME-2A: the FINANCE-FAILURE-1C shortage
              // explanation is hoisted above everything else. Its
              // authority is unchanged and still lives entirely in the
              // card itself — it renders only when
              // `state.financialStatus == cashShortage` and never infers
              // that from the sign of cash.
              PublicDemoCashShortageCard(
                state: s,
                nextClose: _nextCloseForecastEntry,
              ),
              // PLAYTEST-BLOCKER-1A: when a terminal financial state is
              // reached (bankruptcy or March cash-shortage failure),
              // show a prominent card that communicates the game-over
              // reason, the final cash, and a safe restart action.
              if (s.isFinanciallyTerminal) _bankruptcyTerminalCard(),
              // HOME-RUNTIME-READ-1: the HOME read-only display. It
              // receives only the projection — no aggregate, no state, no
              // commands, no callbacks beyond the bound handlers below.
              //
              // SES HOME Final Polish: the former "他の行動を確認する"
              // secondary route is gone — every other action is now reached
              // from "今月の重要タスク" or Bottom Navigation only (see
              // PublicDemoHomeDashboardSection's own doc).
              PublicDemoHomeDashboardSection(
                data: _homeDashboardData,
                recommendedAction: _recommendedActionSlot,
                navigatorAdvice: navigatorAdvice,
                cashAdvice: _cashForecastAdvice,
              ),
              // HOME-COMPACT-1B.3: the monthly progression CTA sits
              // directly under the Navigator card, visible in the initial
              // 390px-wide view with no scroll. Bound exactly once on
              // this screen (see `_monthlyPrimaryAction`'s own site).
              if (_monthlyPrimaryAction case final monthlyAction?) ...[
                // SES HOME One-Screen Final Fit: trimmed from 6 — this and
                // the two gaps below are real inter-section slack, not
                // text/touch-target room, and are the phase's primary
                // lever for closing the remaining 360x800 overflow (see
                // the result report's before/after gap measurements).
                const SizedBox(height: 3),
                PublicDemoMonthlyPrimaryCtaSection(action: monthlyAction),
              ],
              const SizedBox(height: 2),
              // Section 5: employee summary/office card only — the full
              // employee roster/detail lives on the 社員 tab (see
              // [_buildEmployeesTab]), not here. Bottom nav "社員" now
              // switches to that tab instead of scrolling to this same
              // summary.
              HomeOfficeStageSection(display: _officeStageDisplay),
              // SES HOME One-Screen Final Fit: trimmed again, from 6 — see
              // the gap above this block for why.
              //
              // SES HOME Final Visual Match (structural pass): trimmed once
              // more, from 3, to buy back safety margin for the enlarged
              // employee cards this pass adds — real inter-section slack,
              // not a touch target.
              const SizedBox(height: 2),
              // Section 6: "今月の重要タスク" — up to three truthful
              // tasks built only from existing authoritative facts
              // (see _importantTasks's own doc). This is now the sole
              // in-page entry point to the other tabs; Bottom Navigation
              // is the other (§H/§I of the Final Polish brief).
              PublicDemoImportantTasksSection(items: _importantTasks),
            ],
          ),
        ],
      );
}
