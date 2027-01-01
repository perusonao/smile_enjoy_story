part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: 社員・応募者・参画の進行カード。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SPipelineCards on _S {
  // Internal training is deliberately not emitted — see
  // HomeRecommendedActionKind's "deliberate absences".

  Widget assignmentCard(int i) {
    final a = workflow.assignments[i];
    return PublicDemoSalesCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PublicDemoSalesAvatar(
                assetPath: homeOfficeStagePortraitFor(a.engineerId),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PublicDemoPersonName(
                  a.engineerName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: PublicDemoSalesStatusBadge(
                  label: a.nextOrderStatus == PublicDemoNextOrderStatus.accepted
                      ? '継続予定'
                      : '参画中',
                  tone: PublicDemoSalesStatusTone.positive,
                ),
              ),
              // CORE-GAMEPLAY Phase 4.5: reuses the exact same
              // [_viewEmployeeSkillSheet]/[PublicDemoSkillSheetSheet] the
              // 社員 tab's roster row uses — proving the SkillSheet display
              // is genuinely reusable from 営業's own案件 view, the concrete
              // hook point a future Phase 5 (Matching) surface can follow.
              if (_engineerById(a.engineerId) case final engineer?)
                IconButton(
                  key: Key(
                    'public-demo-sales-assignment-skill-sheet-${a.engineerId}',
                  ),
                  tooltip: 'スキルシートを見る',
                  icon: const Icon(Icons.description_outlined, size: 20),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: () => unawaited(_viewEmployeeSkillSheet(engineer)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.business_center_outlined,
                size: 14,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  _realProjectNameFor(a),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (a.nextOrderStatus == PublicDemoNextOrderStatus.undecided)
            FilledButton.tonal(
              onPressed: () => decideOrder(i),
              child: const Text('7月分の発注を確認'),
            ),
          if (a.nextOrderStatus == PublicDemoNextOrderStatus.offered) ...[
            const Text('7月分発注あり'),
            FilledButton(
              onPressed: () => acceptOrder(i),
              child: const Text('受注する'),
            ),
          ],
          if (a.nextOrderStatus == PublicDemoNextOrderStatus.accepted)
            const Text('7月：現案件継続予定'),
          if (a.nextOrderStatus == PublicDemoNextOrderStatus.notOffered) ...[
            const Text('7月分発注なし'),
            // CORE-GAMEPLAY Phase 7A (Assignment Lifecycle): the real
            // end-of-contract path, alongside the existing 別案件探し
            // (replacementStage) mini-cycle below — once a replacement is
            // actually secured (`ordered`) this button no longer appears,
            // matching [PublicDemoWorkflowState.endAssignment]'s own
            // precondition exactly. Also gated on the engineer's own stage
            // still being `ordered`: before month 7,
            // [PublicDemoWorkflowState.endAssignment] deliberately leaves
            // this row in place (to protect this month's Finance
            // projection — see its own doc) after already releasing the
            // engineer, so without this check the button would keep
            // rendering, now a silent no-op, after a press already
            // succeeded.
            if (a.replacementStage != PublicDemoReplacementStage.ordered &&
                _engineerById(a.engineerId)?.stage ==
                    PublicDemoSalesStage.ordered)
              OutlinedButton(
                key: Key('public-demo-assignment-end-${a.engineerId}'),
                onPressed: () => endAssignment(i),
                child: const Text('契約終了して営業へ戻す'),
              ),
            if (a.replacementStage == PublicDemoReplacementStage.none)
              FilledButton(
                onPressed: () => ars(i, PublicDemoReplacementStage.selling),
                child: const Text('次案件の営業開始'),
              ),
            if (a.replacementStage == PublicDemoReplacementStage.selling)
              FilledButton.tonal(
                onPressed: () => ars(i, PublicDemoReplacementStage.introduced),
                child: const Text('案件紹介'),
              ),
            if (a.replacementStage == PublicDemoReplacementStage.introduced)
              FilledButton(
                onPressed: s.salesRemaining > 0
                    ? () => replacementPartner(i)
                    : null,
                child: const Text('上位会社面談（1枠）'),
              ),
            if (a.replacementStage == PublicDemoReplacementStage.partnerPassed)
              FilledButton.tonal(
                onPressed: () => replacementClient(i),
                child: const Text('客先面談（0枠）'),
              ),
            if (a.replacementStage ==
                    PublicDemoReplacementStage.partnerFailed ||
                a.replacementStage == PublicDemoReplacementStage.clientFailed)
              FilledButton.tonal(
                onPressed: () => ars(i, PublicDemoReplacementStage.selling),
                child: const Text('別案件へ'),
              ),
            if (a.replacementStage == PublicDemoReplacementStage.clientPassed)
              FilledButton(
                onPressed: () => ars(i, PublicDemoReplacementStage.ordered),
                child: const Text('7月分を受注'),
              ),
            if (a.replacementStage == PublicDemoReplacementStage.ordered)
              const Text('7月：新案件参画予定'),
          ],
        ],
      ),
    );
  }

  Widget ec(int i, {bool showTrainingCard = true}) {
    final e = workflow.engineers[i];
    final committed = _game.isNextPlacementCommitted(e.id);
    final capability = capabilityFor(e.id);
    final fieldSalesRequirement =
        PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement;
    // Issue #168 Finding B (Codex P2, PR #177): the lock banner's
    // month-agnostic "reaching the threshold reopens sales from around
    // that point on" line is only truthful while a later month can still
    // render this same waiting/skillSheet card at all.
    // `PublicDemoRecoveryEligibility.lastEligibleMonth` (February, 14) is
    // the existing, authoritative last month `_buildEmployeesTab`'s
    // `s.month >= 7 && s.month <= 14` loop ever renders it — training
    // selected in February applies its growth at month-end, entering
    // March (15), which that loop never covers and this fix does not
    // extend into. From February on, the forward-looking line would
    // promise a route this build cannot actually offer, so it is replaced
    // with the truthful, equally month-agnostic fact instead: this is the
    // fiscal year's last chance.
    final isLastEligibleMonth =
        s.month >= PublicDemoRecoveryEligibility.lastEligibleMonth;
    return Card(
      key: Key('public-demo-employee-action-card-${e.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // SES EMPLOYEE-UI-PHASE-1: the name-plus-status badge header
            // moved to Section 1 (`_employeeRosterSection`), which now
            // shows every employee's truthful current status in one place
            // — this card kept its own copy of the same badge would be the
            // exact "重複情報" the phase's own scope calls out to reduce.
            // This card (Section 2, 今やるべき社員アクション) states the
            // employee's name once and focuses on the action itself; the
            // sales-stage step is still visible via
            // [PublicDemoSalesProgress] below.
            //
            // SES HUMAN-REPLAY PRE-FIX P1-1/P1-3: this same name is also
            // shown, at full weight, in Section 1's roster row directly
            // above this section — a second full-size bold repeat here
            // was exactly the "重複" the audit flagged. Kept (never
            // removed — with 2+ employees, Section 2's cards no longer sit
            // next to a single unambiguous roster row) but demoted to a
            // small, muted caption so the action below it, not the name,
            // reads as this card's primary content.
            Text(
              e.name,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              PublicDemoAge.summaryAt(e.summary, _game.ageOfEngineer(e.id)),
            ),
            PublicDemoSalesProgress(currentStep: engineerStep(e)),
            // SES FIRST-FUN-YEAR P1 (Project/Order/Assignment Continuous
            // Visibility): states which real project this stepper's stage
            // is actually for — before this, an engineer at 案件紹介済/各面談
            // showed only the raw pipeline step, with no way to see which
            // of this month's real Phase 4 projects (`_introduceProject`'s
            // own auto-pick fallback, or the player's own "案件を見る"
            // choice) they were actually proposed for/interviewing for
            // until an order/assignment appeared, months later. `null` for
            // `waiting`/`skillSheet`/`selling` (nothing introduced yet) and
            // for `partnerInterviewFailed`/`clientInterviewFailed` (PR #240
            // Codex Broad Review P1 fix: that interview already concluded in
            // failure, so labeling it 提案中の案件 — "currently proposing" —
            // would misstate an already-decided outcome as still in
            // progress; see [PublicDemoProjectContextResolver.projectIdFor]'s
            // own doc). The raw stepper above still shows the failed step,
            // and 再営業 remains the one existing recovery action.
            if (_projectContextFor(e) case final projectContext?)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 2),
                child: Text(
                  '${projectContext.label}：${projectContext.title}'
                  '（${projectContext.clientName}・月額'
                  '${projectContext.monthlyRate ~/ 10000}万円）',
                  key: Key('public-demo-employee-project-context-${e.id}'),
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            // Issue #245 Finding #4, Phase 1c: "候補が複数ある技術者について
            // 明確なCTAを表示" — only once a genuinely second candidate
            // exists does this become "候補案件を比較"; a single-candidate
            // (or zero-candidate but already mid-pipeline) engineer instead
            // gets the lighter "他の案件も提案する" entry into the same
            // screen, per this task's own "既存の受注導線がある場合は、
            // 無理に比較操作を増やさない" guardrail — the existing single-
            // project buttons below are completely unchanged either way.
            if (_game.offerCandidatesForEngineer(e.id).length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: FilledButton.tonalIcon(
                  key: Key('public-demo-offer-comparison-open-${e.id}'),
                  onPressed: () => _openOfferComparison(e),
                  icon: const Icon(Icons.compare_arrows),
                  label: const Text('候補案件を比較'),
                ),
              )
            else if (_game.canProposeAdditionalOfferCandidate(e.id))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: OutlinedButton(
                  key: Key('public-demo-offer-comparison-open-${e.id}'),
                  onPressed: () => _openOfferComparison(e),
                  child: const Text('他の案件も提案する'),
                ),
              ),
            const SizedBox(height: 6),
            if (!readyForFieldSales(e.id) &&
                (e.stage == PublicDemoSalesStage.waiting ||
                    e.stage == PublicDemoSalesStage.skillSheet))
              Container(
                key: Key('public-demo-field-sales-lock-${e.id}'),
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '営業開始には実力 $fieldSalesRequirement 以上が必要です（現在 $capability）。',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text('まだ営業を始められません。', style: TextStyle(fontSize: 12)),
                    const SizedBox(height: 2),
                    // Issue #168 Finding B: P1 (PR #115 review) had this line
                    // say nothing at all after "まだ営業を始められません。",
                    // because — at the time — no later month actually
                    // reopened this card for a founding engineer once April
                    // closed without meeting fieldSalesCapabilityRequirement.
                    // That gap is what Finding B fixes: `_buildEmployeesTab`'s
                    // own July-February `ec(i, showTrainingCard: false)` loop
                    // (RECOVERY-LOOP-1) already re-renders every still-
                    // `waiting`/`skillSheet`, unassigned engineer's card —
                    // `readyForFieldSales` included — so an engineer who
                    // reaches the threshold through repeated training does
                    // get 営業準備（SkillSheet確認） back, just not necessarily in
                    // the same month training last ran. This line states
                    // that causal fact without naming a specific month, which
                    // this build cannot promise (it depends on how many
                    // months of training the player chooses to buy).
                    //
                    // Codex P2 (PR #177): that promise stops being true at
                    // [isLastEligibleMonth] — training selected there only
                    // takes effect entering March, which no later `ec(...)`
                    // render ever covers — so this branches to a second,
                    // equally month-agnostic truthful line instead of
                    // dangling a route this build cannot offer.
                    if (isLastEligibleMonth)
                      const Text(
                        '実力が基準に達しても、今年度中の営業再開はもう見込めません。',
                        style: TextStyle(fontSize: 12),
                      )
                    else
                      const Text(
                        '実力が基準に達すれば、その月以降に営業を再開できます。',
                        style: TextStyle(fontSize: 12),
                      ),
                  ],
                ),
              ),
            if (e.stage == PublicDemoSalesStage.waiting &&
                _game.isInHouseDeveloper(e.id))
              const Text(
                '自社開発中（終わるまで参画に出せません）',
                style: TextStyle(fontSize: 12),
              )
            else if (committed && e.stage != PublicDemoSalesStage.ordered)
              const Text(
                PublicDemoEmployeeCardData.pendingPlace,
                style: TextStyle(fontSize: 12),
              )
            else if (e.stage == PublicDemoSalesStage.waiting &&
                readyForFieldSales(e.id)) ...[
              const Text('営業準備完了', style: TextStyle(fontSize: 12)),
              FilledButton(
                onPressed: () => unawaited(_openSkillSheetReview(e)),
                // Deliberately not "スキルシートを確認" (HOME's own
                // `employeeSkillSheetReview` recommended-action CTA label) —
                // `home_recommended_action_test.dart`'s "no CTA label is
                // byte-identical to a legacy Public Demo control" rule
                // requires the HOME shortcut and the screen control it
                // triggers to read as visibly distinct text.
                child: const Text('スキルシート確認'),
              ),
            ],
            if (e.stage == PublicDemoSalesStage.skillSheet &&
                !committed &&
                readyForFieldSales(e.id))
              FilledButton(
                onPressed: () => _beginSelling(e.id),
                child: const Text('営業開始'),
              ),
            // SES First Fun Quarter Mission Phase 3 (SkillSheet Editing):
            // available from the moment SkillSheet confirmation has
            // happened once (mirrors Mission 1's own `stage != waiting`
            // completion rule) through every later sales stage — editing
            // the sales-facing profile is never itself gated on capability
            // or pipeline stage, unlike starting sales.
            if (e.stage != PublicDemoSalesStage.waiting)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: OutlinedButton.icon(
                  key: Key('public-demo-skill-sheet-edit-open-${e.id}'),
                  onPressed: () => unawaited(_openSkillSheetEdit(e)),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('スキルシートを編集'),
                ),
              ),
            if (e.stage == PublicDemoSalesStage.selling && !committed)
              FilledButton(
                onPressed: () => _introduceProject(e.id),
                child: const Text('案件紹介'),
              ),
            if (e.stage == PublicDemoSalesStage.introduced)
              FilledButton(
                onPressed: s.salesRemaining > 0
                    ? () => unawaited(_startPartnerInterview(i))
                    : null,
                child: const Text('上位会社面談'),
              ),
            if (e.stage == PublicDemoSalesStage.partnerInterviewPassed)
              FilledButton(
                onPressed: () => unawaited(_startClientInterview(i)),
                child: const Text('客先面談'),
              ),
            if (e.stage == PublicDemoSalesStage.clientInterviewPassed)
              FilledButton(
                onPressed: () => _recordEngineerOrder(e),
                child: const Text('受注'),
              ),
            // RECOVERY-LOOP-1: the same `ordered` stage
            // `assignOrderedForMay` already harvests every May — from July
            // (internal month 7) through February (14), this is instead
            // the only entry point that turns it into an actual
            // assignment, since no month past June re-runs
            // `assignOrderedForMay`'s wholesale roster rebuild. The button
            // itself only ever renders when
            // `PublicDemoRecoveryEligibility.isEligible` already holds
            // (economically waiting, training-unselected, runtime-ready,
            // non-terminal, within the Recovery month window); the
            // eligibility check is still re-run by
            // `PublicDemoAggregate.recoverAssignment` before it does
            // anything.
            if (e.stage == PublicDemoSalesStage.ordered &&
                PublicDemoRecoveryEligibility.isEligible(
                  state: s,
                  workflow: workflow,
                  engineerId: e.id,
                ))
              FilledButton(
                key: Key('public-demo-recovery-assignment-${e.id}'),
                onPressed: () => _recoverAssignment(e.id),
                child: const Text('案件へ復帰'),
              ),
            if (!committed &&
                _game.canResumeSelling(e.id) &&
                PublicDemoSalesDecisions.bestProjectFor(_game, e.id) != null)
              FilledButton(
                onPressed: () => _beginSelling(e.id),
                child: const Text('再営業'),
              ),
            // HOME-RUNTIME-2A: internal training is this employee's
            // *secondary* action, so it now sits after their sales action
            // instead of between their identity and it. Same command, same
            // eligibility, same keys — only the position and the row height
            // changed, and the point of both is that the sales action can no
            // longer be pushed below the fold by a card that outranks it on
            // screen without outranking it in importance.
            // RECOVERY-LOOP-1: from month 7 on, internal training already
            // has its own unconditional, dedicated card for every engineer
            // runtime (`_employeeGrowthSection`'s `s.month >= 5` block
            // further down in build()) — rendering this embedded one too
            // would duplicate the same `public-demo-internal-training-<id>`
            // key on screen at once. Only April (month 4, before that
            // unconditional block's own `>= 5` window starts) is unaffected:
            // [showTrainingCard] stays true there, exactly as before this
            // parameter existed. Issue #243 FIRST-FUN-YEAR P1 (Fresh Audit
            // Finding 1) widened May/June's own `ec(i)` render site to the
            // same `>= 5` window, so they now pass `false` here too, for the
            // same reason RECOVERY-LOOP-1 already does.
            if (showTrainingCard)
              internalTrainingCard(
                engineerId: e.id,
                engineerName: e.name,
                showEngineerName: false,
              ),
          ],
        ),
      ),
    );
  }

  Widget ac(int i) {
    final a = workflow.applicants[i];
    return PublicDemoSalesCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PublicDemoSalesAvatar(
                assetPath: homeOfficeStagePortraitFor(a.id),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: PublicDemoPersonName(
                  a.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: PublicDemoSalesStatusBadge(
                  label: applicantStatus(a),
                  tone: _applicantStatusTone(a),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            PublicDemoAge.summaryAt(a.resumeSummary, _game.ageOfApplicant(a)),
          ),
          // 外国籍の仕組み（2026-12-20）: 履歴書の国籍と日本語・英語.
          if (a.languageLine != null)
            Text(
              a.languageLine!,
              key: ValueKey('applicant-language-${a.id}'),
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 4),
          // Issue #248 FIRST-FUN-YEAR: experience and salary are both
          // résumé-level, non-hidden facts (see
          // docs/reports/SES_CORE-GAMEPLAY_Phase2_Random-Recruitment_Result.md
          // "Visible vs. interview-hidden fields" — only interviewScore/
          // acceptanceScore/salesSkillFit require the interview step).
          // Shown from the very first card render, not only once
          // interviewed, so the player can compare candidates on experience
          // and salary before spending an interview action on any of them.
          Text(
            '経験 ${formatExperience(a.experienceMonths)} ｜ '
            '${a.acceptedMonthlySalary != null ? '確定月給${publicDemoExactManYen(a.acceptedMonthlySalary!)}' : PublicDemoAnnualIncome.requestedLabel(a.requestedMonthlySalary)}',
            key: Key('public-demo-applicant-card-compensation-${a.id}'),
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (accepted(a))
            PublicDemoSalesProgress(
              currentStep: applicantStep(a),
              preEntry: true,
            ),
          const SizedBox(height: 8),
          if (a.stage == PublicDemoApplicantStage.applied)
            FilledButton(
              onPressed: () => unawaited(_reviewResumeAndOpenSkillSheet(a)),
              // Deliberately not "スキルシートを確認" — see the employee-tab
              // gating button's own comment above (`ec(i)`) for why this
              // stays visibly distinct from HOME's `employeeSkillSheetReview`
              // CTA label.
              child: const Text('スキルシート確認'),
            ),
          if (a.stage == PublicDemoApplicantStage.resumeReviewed) ...[
            FilledButton(
              onPressed: s.salesRemaining > 0 ? () => recruit(i) : null,
              child: const Text('採用面接'),
            ),
            // SES First Fun Quarter Mission Phase 4 (Document Screening):
            // "面接前のreject" — a genuine domain action
            // (PublicDemoAggregate.rejectApplicant), not a UI-only hide.
            // Deliberately no sales-slot gating (unlike 採用面談 above):
            // declining a candidate never consumes an interview slot.
            const SizedBox(height: 6),
            OutlinedButton(
              key: Key('public-demo-applicant-reject-${a.id}'),
              onPressed: () => _rejectApplicant(a.id),
              child: const Text('見送る'),
            ),
          ],
          if (a.stage == PublicDemoApplicantStage.interviewed) ...[
            // AI Replay Audit #3 P1 fix: the "評価" only renders once the
            // player has actually decided "採用候補として進める" in the
            // interactive interview (i.e. [_interviewDecidedHired]) — never
            // before, and never from [a.interviewScore] alone. Showing it
            // as soon as this card reaches `interviewed` (this branch's own
            // entry condition, reachable before the Q&A dialog is even
            // opened) used to reveal the pass/fail read before the
            // interview started; now the evaluation itself doesn't exist
            // yet at that point ([_finalInterviewEvaluation] is `null`
            // until the session is `completed`), so there is nothing to
            // leak.
            if (_interviewDecidedHired(a.id)) ...[
              Text(
                publicDemoApplicantEvaluationLabel(
                  _finalInterviewEvaluation(a) ?? a.interviewScore,
                ),
              ),
              const Text(
                'コミュニケーションや仕事への取り組み姿勢など、面談で確認できた内容をもとにした評価です。',
                style: TextStyle(fontSize: 11.5, color: Colors.black54),
              ),
              // Issue #248 FIRST-FUN-YEAR: the "経験 ｜ 希望給与" row above
              // (shown from the very first card render) already carries
              // this exact fact — no longer duplicated here.
              FilledButton(
                onPressed: (_finalInterviewEvaluation(a) ?? 0) >= 60
                    ? () => offer(i)
                    : null,
                child: const Text('合格・給与提示'),
              ),
            ] else if (_game.hasHiringInterview(a.id))
              // 採用面談ミニゲーム（2026-12-18）: 判断待ちの「採用面談」から
              // 続ける・採否を決める（従来の面談ダイアログは使わない）.
              const Text(
                '面接の続き・採否は、ホームの判断待ちから',
                style: TextStyle(fontSize: 11.5, color: Colors.black54),
              )
            else
              FilledButton(
                key: ValueKey('public-demo-interview-open-${a.id}'),
                onPressed: () => _openInterview(a.id),
                child: Text(
                  _activeInterviewSession(a.id) == null ? '面接を行う' : '面接を続ける',
                ),
              ),
          ],
          if (_preEntryChoiceLines(a) case final lines?) ...[
            Text(
              lines.summary,
              key: ValueKey('public-demo-pre-entry-choice-${a.id}'),
              style: const TextStyle(fontSize: 12),
            ),
            if (lines.warning case final warning?)
              PublicDemoDeficitBanner(warning),
            const SizedBox(height: 8),
          ],
          if (a.stage == PublicDemoApplicantStage.offerAccepted &&
              a.canEnterPreJoinSales)
            FilledButton(
              onPressed: () => unawaited(_beginPreEntrySkillSheetAndOpen(a)),
              child: const Text('入社前スキルシートを確認'),
            ),
          if (a.stage == PublicDemoApplicantStage.offerAccepted &&
              !a.canEnterPreJoinSales)
            const Text('入社後、研修で育成します'),
          if (a.stage == PublicDemoApplicantStage.preEntrySkillSheet)
            FilledButton(
              onPressed: () => _beginPreEntrySelling(a.id),
              child: const Text('入社前営業'),
            ),
          if (a.stage == PublicDemoApplicantStage.preEntrySelling)
            FilledButton(
              onPressed: () => unawaited(_introducePreEntryProject(a.id)),
              child: const Text('案件紹介'),
            ),
          if (a.stage == PublicDemoApplicantStage.preEntryIntroduced)
            FilledButton(
              onPressed: s.salesRemaining > 0
                  ? () => unawaited(_confirmThenPartnerInterview(i))
                  : null,
              child: const Text('上位会社の書類選考'),
            ),
          if (a.stage == PublicDemoApplicantStage.preEntryPartnerPassed)
            FilledButton(
              onPressed: () => ci(i),
              child: const Text('客先の書類選考'),
            ),
          if (a.stage == PublicDemoApplicantStage.preEntryClientPassed)
            FilledButton(
              onPressed: () => _recordApplicantJuneOrder(a),
              child: const Text('6月受注'),
            ),
        ],
      ),
    );
  }

  /// 入社前の提案で選んだ案件の1行と赤字警告（選んでいない・見送られたら null）.
  ({String summary, String? warning})? _preEntryChoiceLines(
    PublicDemoApplicant a,
  ) {
    final projectId = a.preEntryProjectId;
    if (projectId == null ||
        a.hasJoined ||
        !PublicDemoWorkflowState.preEntryChoosableStages
            .followedBy(const [PublicDemoApplicantStage.juneOrdered])
            .contains(a.stage)) {
      return null;
    }
    final offer = _game.preEntryOfferFor(a.id, projectId);
    if (offer == null) return null;
    final title =
        PublicDemoSalesDecisions.projectById(_game, projectId)?.title ?? '案件';
    return (
      summary:
          '入社前の案件：$title\n'
          '${PublicDemoSalesDecisions.preEntryMoneyLine(offer)}',
      warning: publicDemoDeficitWarning(
        monthlyRate: offer.monthlyRate,
        laborCost: offer.laborCost,
      ),
    );
  }

  /// 上位会社の書類選考は行動を1回使う。確認なしに実行しない（2026-12-25）。
  /// 入社前の提案は面談なし・書類選考のみ（Owner指示 2027-01-01）.
  Future<void> _confirmThenPartnerInterview(int i) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('上位会社の書類選考に出しますか？'),
        content: const Text(
          '入社前は面談がなく、書類選考のみです。行動を1回使います。結果はすぐ出ます。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: const Key('public-demo-pre-entry-partner-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('行動を使って出す'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await pi(i);
  }
}
