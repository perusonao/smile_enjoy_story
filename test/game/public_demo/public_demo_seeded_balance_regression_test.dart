import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_engineer_runtime.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_matching_fit.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_project_generator.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_finance.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';

import 'test_support/public_demo_seeded_playthrough_bot.dart';

/// CORE-GAMEPLAY Phase 8 (Seeded Balance Verification, Issue #217):
/// deterministic regression coverage for the fixed guardrail seeds the
/// issue names — `0, 1, 42, 13, 666, 315, 2147483000` — plus the
/// seed-independent static facts (initial capabilities, zero-revenue cash
/// runway) the issue's guardrails describe.
///
/// See `docs/reports/SES_CORE-GAMEPLAY_Phase8_Seeded-Balance-Verification_Result.md`
/// for the full analysis (including a broader, non-CI seed sweep via
/// `tool/simulate_public_demo_seeded_balance.dart`) and for which findings
/// here are confirmed VIOLATIONS of the issue's own guardrails (kept as
/// explicit regression locks — not silently "fixed" by rewriting the
/// assertion — rather than balance-formula changes this Issue's own scope
/// ("最小変更に限定する", generator/Matching formulas excluded) does not
/// authorize without a follow-up decision).
void main() {
  group('static guardrail facts (seed-independent, unchanged by this Issue)', () {
    // 序盤の選択肢を絞る（Owner決定 2026-12-16）: 初期社員は2人とも提案
    // できる。営業に出す条件（能力60）はなくなり、通りやすさは経験・技術と
    // 案件条件の差で決まる。能力の初期値そのものは変わらない.
    test('Sato (eng-01) starts at capability 78, Suzuki (eng-02) at 52 — '
        'and both can be sold from the start (no capability bar)', () {
      final sato = publicDemoInitialEngineerRuntimes.firstWhere(
        (r) => r.engineerId == 'eng-01',
      );
      final suzuki = publicDemoInitialEngineerRuntimes.firstWhere(
        (r) => r.engineerId == 'eng-02',
      );
      expect(sato.actualCapability, 78);
      expect(suzuki.actualCapability, 52);
      expect(PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement, 0);
      expect(
        sato.actualCapability,
        greaterThanOrEqualTo(
          PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement,
        ),
      );
      expect(
        suzuki.actualCapability,
        greaterThanOrEqualTo(
          PublicDemoEngineerRuntime.fieldSalesCapabilityRequirement,
        ),
      );
    });

    // Economy redesign stage 1 (Owner decision 2026-12-15): labor cost is
    // salary x 1.15, so the zero-revenue baseline burn is 942,500/month after office rent
    // (was 800,000) and the runway shortens by one month. This is the
    // intended cost of the new economy, not a regression; the founding
    // loan (May, 3,000,000) is the new lever that extends it.
    test('a company with nobody ever assigned (zero revenue every month) '
        'survives on baseline cash through July (4 closes) before '
        'entering cashShortage at the August close and, declining the '
        'emergency loan, bankruptcy', () {
      var aggregate = PublicDemoAggregate.initial();
      final expenses = PublicDemoSalary.baselineMonthlyExpenses;

      aggregate = aggregate.closeApril(monthlyExpenses: expenses); // month 5
      aggregate = aggregate.closeMay(week: 9, monthlyExpenses: expenses); // 6
      aggregate = aggregate.closeJune(
        assignedInJuly: 0,
        monthlyExpenses: expenses,
      ); // 7
      aggregate = aggregate.closeJuly(monthlyExpenses: expenses); // 8
      // オフィス家賃8万円（月3万円増）で4回の締め分だけ少ない.
      expect(aggregate.state.cash, 230000);
      expect(aggregate.state.financialStatus, PublicDemoFinancialStatus.normal);

      aggregate = aggregate.closeOrdinaryMonth(
        monthlyExpenses: expenses,
      ); // August, month 9
      expect(aggregate.state.cash, lessThan(0));
      expect(
        aggregate.state.financialStatus,
        PublicDemoFinancialStatus.cashShortage,
      );

      // 月末の資金ショート（Owner決定 2026-12-20）: 受けずに終えると倒産.
      // （受けた場合は融資後の次のマイナスで倒産になる）
      aggregate = aggregate.declineEmergencyLoan();
      expect(
        aggregate.state.financialStatus,
        PublicDemoFinancialStatus.bankruptcy,
      );
      expect(aggregate.state.isCloseBlocked, isTrue);
    });
  });

  group(
    'April Matching-fit guardrail per required seed (CONFIRMED FINDING)',
    () {
      // "April は初期の実用可能な佐藤に適合する案件が最低1件存在すること" —
      // checked here against the real Phase 5 Matching-fit computation
      // (PublicDemoEngineerProjectFit / PublicDemoSeededProjectGenerator),
      // independent of the generic (pre-Matching) interview path this file's
      // playthrough bot uses — see this file's own class doc and the result
      // report for why both are checked separately.
      //
      // seed 1 is a CONFIRMED VIOLATION: all 4 of its April project
      // candidates rate PublicDemoMatchingProspect.low for Sato — zero
      // "viable" (medium/high) options. This is a real, reproducible,
      // seed-driven (Controlled Randomness) finding — see the result report.
      // Kept here as an exact regression lock (not silently loosened) so a
      // future project-generator change is forced to re-examine this seed
      // rather than pass unnoticed.
      const expectedViableCount = {
        0: 1,
        1: 0, // CONFIRMED VIOLATION of the "at least 1" guardrail.
        42: 3,
        13: 3,
        666: 3,
        315: 1,
        2147483000: 2,
      };

      for (final entry in expectedViableCount.entries) {
        test('seed ${entry.key}: ${entry.value} of April\'s 4 candidates are '
            'non-low prospect for Sato', () {
          final sato = publicDemoInitialEngineerRuntimes.firstWhere(
            (r) => r.engineerId == 'eng-01',
          );
          final candidates = PublicDemoSeededProjectGenerator.forMonth(
            runSeed: entry.key,
            month: 4,
          );
          expect(candidates, hasLength(4));
          final viable = candidates
              .map(
                (c) => PublicDemoEngineerProjectFit.compute(
                  runtime: sato,
                  project: c.project,
                ),
              )
              .where((fit) => fit.prospect != PublicDemoMatchingProspect.low)
              .length;
          expect(viable, entry.value);
        });
      }
    },
  );

  group('post-May recruitment structural dead end (Issue #221 FIX)', () {
    test('an applicant recruited AFTER May, walked through the entire '
        'hire/pre-entry/order pipeline, now genuinely joins as an engineer '
        'and is staffed at the next month-end close — previously CONFIRMED '
        'as a structural dead end (recruit() after May spent real '
        'cash/sales-slot budget for zero possible return, since '
        'joinAndKeepOnly/assignOrderedForMay only ever ran inside closeMay); '
        'fixed by generalizing the join step to every month-end close (see '
        'PublicDemoAggregate._joinAcceptedApplicants and '
        'PublicDemoWorkflowState.joinAcceptedForFiscalClose)', () {
      var aggregate = PublicDemoAggregate.initial(runSeed: 46)
          .closeApril(monthlyExpenses: 10000)
          .closeMay(week: 9, monthlyExpenses: 10000)
          .closeJune(assignedInJuly: 0, monthlyExpenses: 10000)
          .closeJuly(monthlyExpenses: 10000); // month 8 (August)
      final engineersBefore = aggregate.workflow.engineers.length;

      final recruitResult = aggregate.recruit(
        PublicDemoRecruitmentMedium.engineer,
      );
      expect(recruitResult.isSuccess, isTrue);
      aggregate = recruitResult.aggregate!;
      final applicantId = aggregate.workflow.applicants.first.id;

      final interview = aggregate.completeInterview(applicantId);
      expect(interview.isCompleted, isTrue);
      aggregate = interview.aggregate;
      final applicant = aggregate.workflow.applicants.firstWhere(
        (candidate) => candidate.id == applicantId,
      );
      aggregate = aggregate.acceptOffer(
        applicantId: applicantId,
        offer: PublicDemoSalaryOfferEvaluator.evaluate(
          applicant: applicant,
          offeredMonthlySalary: applicant.requestedMonthlySalary,
        ),
        fiscalCloseId: PublicDemoFiscalCloseId.forMonth(aggregate.state.month),
      );
      aggregate = aggregate
          .beginPreEntrySkillSheet(applicantId)
          .beginPreEntrySelling(applicantId)
          .introducePreEntryProject(applicantId)
          .recordPreEntryPartnerInterviewResult(applicantId)
          .recordPreEntryClientInterviewResult(applicantId)
          .recordJuneOrder(applicantId);
      final beforeClose = aggregate.workflow.applicants.firstWhere(
        (candidate) => candidate.id == applicantId,
      );
      expect(beforeClose.stage, PublicDemoApplicantStage.juneOrdered);
      // The "order" is genuinely won — every real pipeline precondition
      // passed — but joining itself only happens at the next month-end
      // close, exactly like May's own cohort.
      expect(beforeClose.hasJoined, isFalse);
      expect(aggregate.state.joinedApplicantIds, isNot(contains(applicantId)));

      aggregate = aggregate.closeOrdinaryMonth(monthlyExpenses: 10000);
      final joinedApplicant = aggregate.workflow.applicants.firstWhere(
        (candidate) => candidate.id == applicantId,
      );
      expect(joinedApplicant.hasJoined, isTrue);
      expect(aggregate.workflow.engineers, hasLength(engineersBefore + 1));
      expect(
        aggregate.workflow.engineers.any((e) => e.id == applicantId),
        isTrue,
      );
      expect(aggregate.state.joinedApplicantIds, contains(applicantId));
      expect(aggregate.state.engineerCount, engineersBefore + 1);

      // PR #222 review finding: the already-won juneOrdered pre-entry
      // order must survive into a real assignment — not be silently
      // downgraded to a plain waiting engineer who has to redo
      // Sales/Matching/interviews for an order they already earned.
      expect(
        aggregate.workflow.assignments.any((a) => a.engineerId == applicantId),
        isTrue,
      );
      expect(aggregate.state.engineersAssigned, greaterThanOrEqualTo(1));

      // Closing the next ordinary month again re-processes this same
      // already-joined applicant (idempotent — no double-join, no
      // duplicate engineer, no double-counted headcount, no duplicate
      // assignment).
      final retried = aggregate.closeOrdinaryMonth(monthlyExpenses: 10000);
      expect(
        retried.workflow.engineers.where((e) => e.id == applicantId).length,
        1,
      );
      expect(
        retried.state.joinedApplicantIds
            .where((id) => id == applicantId)
            .length,
        1,
      );
      expect(
        retried.workflow.assignments
            .where((a) => a.engineerId == applicantId)
            .length,
        1,
      );
    });
  });

  group('monthlyExpenses recomputation regression (Codex P1 fix, PR #218)', () {
    // The bot's first version computed `monthlyExpenses` once, in May,
    // from a PRE-close snapshot of applicants who were still
    // `hasJoined == false` at that moment — `PublicDemoSalary
    // .currentMonthlySalaryFor` requires `hasJoined`, so that snapshot
    // silently contributed ¥0 per hire, and the stale value was then reused
    // unchanged for every month June-March, so no May hire's salary was
    // ever actually deducted. These tests exercise the fix directly
    // against real production `PublicDemoAggregate`/`PublicDemoSalaryFinance`
    // — the exact same formula the bot's own `_monthlyExpensesFor` helper
    // calls, never a bot-authored substitute — independent of the bot's
    // own emergent month-by-month play.
    test('no May hire: the recomputed June expenses equal exactly the '
        'baseline — no phantom hire is ever charged', () {
      final aggregate = PublicDemoAggregate.initial()
          .closeApril(monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses)
          .closeMay(
            week: 9,
            monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
          );
      expect(aggregate.workflow.joinedApplicants, isEmpty);
      final juneExpenses = PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        hires: aggregate.workflow.joinedApplicants,
        month: aggregate.state.month,
      );
      expect(juneExpenses, PublicDemoSalary.baselineMonthlyExpenses);
    });

    test('one May hire: joins by closeMay, and the recomputed June expenses '
        'increase by exactly that hire\'s own accepted salary — May\'s own '
        'close itself is unaffected (the hire is not on payroll for the '
        'month they joined)', () {
      // Mirrors the recorded `public_demo_balance_regression_test.dart`
      // runSeed-46 fixture ordering exactly: recruit() in April, THEN
      // closeApril, THEN the interview/offer (now at month 5 — the SAME
      // month closeMay itself will run at). Accepting the offer before
      // closeApril would mint a May applicant against an April
      // PublicDemoFiscalCloseId — stale by the time closeMay checks it,
      // silently failing the join (PublicDemoJoinTransaction.join's own
      // "stale fiscal close" guard) — a real ordering bug this test itself
      // caught in an earlier draft.
      var aggregate = PublicDemoAggregate.initial(runSeed: 46)
          .recruit(PublicDemoRecruitmentMedium.engineer)
          .aggregate!
          .closeApril(
            monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
          );
      final applicantId = aggregate.workflow.applicants.first.id;
      final interview = aggregate.completeInterview(applicantId);
      expect(interview.isCompleted, isTrue);
      aggregate = interview.aggregate;
      final applicant = aggregate.workflow.applicants.firstWhere(
        (candidate) => candidate.id == applicantId,
      );
      aggregate = aggregate.acceptOffer(
        applicantId: applicantId,
        offer: PublicDemoSalaryOfferEvaluator.evaluate(
          applicant: applicant,
          offeredMonthlySalary: applicant.requestedMonthlySalary,
        ),
        fiscalCloseId: PublicDemoFiscalCloseId.forMonth(aggregate.state.month),
      );
      aggregate = aggregate.closeMay(
        week: 9,
        monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
      );
      final hire = aggregate.workflow.joinedApplicants.single;
      expect(hire.id, applicantId);
      final juneExpenses = PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        hires: aggregate.workflow.joinedApplicants,
        month: aggregate.state.month,
      );
      expect(
        juneExpenses,
        PublicDemoSalary.baselineMonthlyExpenses +
            PublicDemoSalary.laborCostFor(hire.acceptedMonthlySalary!),
      );
      // Matches the already-locked runSeed-46 fixture value in
      // public_demo_balance_regression_test.dart — same hire, same salary
      // (labor cost = salary x 1.15, redesign stage 1).
      expect(juneExpenses, 1310500);
    });

    test('two May hires: both are included in the recomputed expenses', () {
      // See the previous test's own comment: recruit() in April, THEN
      // closeApril, THEN interview/offer at month 5 — never accept an
      // offer before closeApril, or its PublicDemoFiscalCloseId goes stale
      // by the time closeMay checks it.
      var aggregate = PublicDemoAggregate.initial(runSeed: 46)
          .recruit(PublicDemoRecruitmentMedium.engineer)
          .aggregate!
          .closeApril(
            monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
          );
      for (final applicantId
          in aggregate.workflow.applicants
              .map((candidate) => candidate.id)
              .toList()) {
        final interview = aggregate.completeInterview(applicantId);
        expect(interview.isCompleted, isTrue);
        aggregate = interview.aggregate;
        final applicant = aggregate.workflow.applicants.firstWhere(
          (candidate) => candidate.id == applicantId,
        );
        final offer = PublicDemoSalaryOfferEvaluator.evaluate(
          applicant: applicant,
          offeredMonthlySalary: applicant.requestedMonthlySalary,
        );
        expect(offer.accepted, isTrue, reason: applicantId);
        aggregate = aggregate.acceptOffer(
          applicantId: applicantId,
          offer: offer,
          fiscalCloseId: PublicDemoFiscalCloseId.forMonth(
            aggregate.state.month,
          ),
        );
      }
      aggregate = aggregate.closeMay(
        week: 9,
        monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
      );
      expect(aggregate.workflow.joinedApplicants, hasLength(2));
      final juneExpenses = PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        hires: aggregate.workflow.joinedApplicants,
        month: aggregate.state.month,
      );
      final expectedTotal =
          PublicDemoSalary.baselineMonthlyExpenses +
          aggregate.workflow.joinedApplicants.fold<int>(
            0,
            (sum, a) =>
                sum + PublicDemoSalary.laborCostFor(a.acceptedMonthlySalary!),
          );
      expect(juneExpenses, expectedTotal);
      // 942,500 baseline (office rent 80,000) + two May hires x 1.15.
      // 外国籍の仕組み（2026-12-20）: 外国籍の応募者は希望給与が約8%低いため、
      // 旧値1,782,000から1,736,000に変わった（人件費の合計が減っただけ）.
      expect(juneExpenses, 1736000);
    });

    test('an applicant whose offer is never accepted contributes nothing '
        'to the recomputed expenses (never joins)', () {
      final aggregate = PublicDemoAggregate.initial(runSeed: 46)
          .recruit(PublicDemoRecruitmentMedium.engineer)
          .aggregate!
          .closeApril(monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses)
          .closeMay(
            week: 9,
            monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
          );
      expect(aggregate.workflow.joinedApplicants, isEmpty);
      final juneExpenses = PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        hires: aggregate.workflow.joinedApplicants,
        month: aggregate.state.month,
      );
      expect(juneExpenses, PublicDemoSalary.baselineMonthlyExpenses);
    });
  });

  group('required-seed playthrough (deterministic bot, reproducibility)', () {
    const requiredSeeds = [0, 1, 42, 13, 666, 315, 2147483000];

    for (final seed in requiredSeeds) {
      test('seed $seed: the seeded bot playthrough is byte-identical on a '
          'second run', () {
        final first = PublicDemoSeededPlaythroughBot.run(seed);
        final second = PublicDemoSeededPlaythroughBot.run(seed);
        expect(
          second.finalAggregate.toJson().toString(),
          first.finalAggregate.toJson().toString(),
        );
        expect(second.cashByMonth, first.cashByMonth);
        expect(second.reachedMarch, first.reachedMarch);
        expect(second.terminalStatus, first.terminalStatus);
      });
    }

    // Exact per-seed outcomes, locked as a characterization/regression
    // test (CORE-GAMEPLAY Phase 7A/7B/Recovery/Growth/Finance formulas are
    // all unchanged by this Issue — see the result report). Re-measured
    // after the Codex P1 fix (PR #218: monthlyExpenses now recomputed every
    // month from the real, authoritative joinedApplicants roster) — every
    // figure here changed from the pre-fix version of this file, because
    // the pre-fix numbers never actually deducted a May hire's salary.
    //
    // Re-measured again for Issue #223 (FIRST-FUN-YEAR Seeded Balance Fix):
    // PublicDemoRevenue.ratePerAssignedEngineer (500,000 -> 600,000) and
    // PublicDemoGrowthEngine's internal-training rate (1.2 -> 2.0) both
    // change every figure below — 6 of the 7 required seeds now reach March
    // with this bot's own single ("always recruit once in May, train any
    // under-threshold waiting engineer, accept every generic-path order")
    // policy, up from 1 of 7 before this Issue's tuning. See
    // docs/reports/SES_FIRST-FUN-YEAR_Seeded-Balance-Fix_Result.md for the
    // full before/after rationale and the additional Balanced/Growth/Poor-
    // decisions strategy comparison this Issue's new
    // `PublicDemoStrategyBot` harness provides. A future balance change to
    // Phase 7A/7B/Recovery/Growth/Finance is expected to change these
    // numbers again; when it does, re-run
    // `tool/simulate_public_demo_seeded_balance.dart` and this file
    // together and update both intentionally, never one without
    // re-examining the other.
    //
    // Re-measured for the economy redesign stage 1 (Owner decision
    // 2026-12-15): revenue is the sum of contract rates (entry band 45-55万
    // for Lv1, standard 60-75万 for Lv2+, ...) instead of a flat 60万, and
    // labor cost is salary x 1.15. This bot's "always hire in May" policy
    // hires whoever applies, so a Lv1 hire bills the entry band against a
    // 1.15x labor cost and now reaches March on 2 of the 7 seeds. The
    // redesign's own strategy comparison (standard / growth+loan /
    // conservative / poor decisions, 1,000 seeds) lives in
    // public_demo_strategy_bot_regression_test.dart and
    // docs/reports/SES_ECONOMY-REDESIGN_Stage1_Result.md.
    //
    // Re-measured for 再設計 第2段階「判断の密度」: contracts now end and are
    // renewed (3/6-month terms), satisfaction moves and can end in a
    // departure, and the base 手番 is 3. This bot hires whoever applies in
    // May, so it now reaches March on 1 of the 7 seeds. See
    // docs/reports/SES_ECONOMY-REDESIGN_Stage2_Result.md.
    //
    // Re-measured for 再設計 第4段階: this bot leaves every random event
    // alone (「選ばない場合」), and the company's reputation moves. Seeds 1
    // and 13 changed. See docs/reports/SES_ECONOMY-REDESIGN_Stage4_Result.md.
    //
    // Re-measured for 序盤の選択肢を絞る（Owner決定 2026-12-16）: this bot
    // still walks the old generic pipeline and never picks one of the
    // month's client offers, so under the new rules it orders less than a
    // real player does (seed 13 now goes bankrupt too). The economy check
    // for the new rules is the strategy bot (4 pass conditions, 1000
    // seeds); see docs/reports/SES_EARLY-CHOICES_Result.md.
    // 年齢でエンジニア歴を打ち切らない（Owner指示 2026-12-27）: 生成される応募者の
    // 経験・給与（と求人媒体で選ばれる人）が変わり、測り直した.
    // seed 0 は5月に入る人が変わり、資金ショートせず3月に届く.
    // 取引先の倒産（2026-12-31）: 古い「取引先の倒産リスク」を抽選から外し、
    // seed 0 と 13 の現金を測り直した（完走・破綻はどのシードも変わらない）.
    const bankrupt = PublicDemoFinancialStatus.bankruptcy;
    // オフィス4段階: 家賃8万円（月3万円増）で再計測.
    // ランダムイベント残り8件（2026-12-17）: 抽選の顔ぶれが変わり、
    // 放置したときの効果（夏の暑さ・取引先の倒産など）で再計測した.
    // 精算幅（Owner指示 2026-12-27）: 超過・控除で現金が変わり、測り直した。
    // どのシードも破綻のまま。シード13だけ鈴木の受注なしが8→9か月.
    // #376（年齢の影響をなくす）と精算幅・紹介手当を合わせた状態で、現金を
    // 測り直した。完走・破綻は #376 の結果のまま。上の「8→9か月」は年齢の変更
    // 前の値で、合わせた状態のシード13は8か月.
    // 追加の出来事4件（2027-01-01）: 月1件の抽選の顔ぶれが変わり測り直した
    // （docs/reports/SES_MONTHLY-EVENTS-4_Result.md）.
    const expected = {
      0: (
        reachedMarch: true,
        terminal: null,
        joinedInMay: 1,
        finalCash: 1535001,
      ),
      1: (
        reachedMarch: false,
        terminal: bankrupt,
        joinedInMay: 2,
        finalCash: -833500,
      ),
      42: (
        reachedMarch: false,
        terminal: bankrupt,
        joinedInMay: 2,
        finalCash: -558167,
      ),
      13: (
        reachedMarch: false,
        terminal: bankrupt,
        joinedInMay: 2,
        finalCash: -10500,
      ),
      666: (
        reachedMarch: false,
        terminal: bankrupt,
        joinedInMay: 1,
        finalCash: -1169334,
      ),
      315: (
        reachedMarch: false,
        terminal: bankrupt,
        joinedInMay: 2,
        finalCash: -665000,
      ),
      2147483000: (
        reachedMarch: false,
        terminal: bankrupt,
        joinedInMay: 2,
        finalCash: -927167,
      ),
    };

    for (final entry in expected.entries) {
      final seed = entry.key;
      final e = entry.value;
      test('seed $seed: reachedMarch=${e.reachedMarch} '
          'terminal=${e.terminal} joinedInMay=${e.joinedInMay} '
          'finalCash=${e.finalCash}', () {
        final result = PublicDemoSeededPlaythroughBot.run(seed);
        expect(result.reachedMarch, e.reachedMarch);
        expect(result.terminalStatus, e.terminal);
        expect(result.engineersJoinedInMay, e.joinedInMay);
        expect(result.finalAggregate.state.cash, e.finalCash);
      });
    }

    test('April and May cash are identical across every required seed — '
        'the seeded bot policy never lets a founding engineer\'s April/May '
        'order outcome depend on runSeed (the generic interview path scores '
        'purely from the engineer\'s own fixed profile/capability, never '
        'project data) — see the result report\'s scope note on this', () {
      for (final seed in requiredSeeds) {
        final result = PublicDemoSeededPlaythroughBot.run(seed);
        // Labor cost x 1.15 (redesign stage 1) lowers both checkpoints.
        // 序盤の選択肢を絞る（2026-12-16）: 4月の研修は出さないため、
        // 4月末の現金は研修費の分だけ多い.
        expect(result.cashByMonth[4], 3057500, reason: 'seed $seed month 4');
        expect(result.cashByMonth[5], 2015000, reason: 'seed $seed month 5');
      }
    });

    // seed 0 の3月（内部15月）の受注なしは、取引先の倒産の追加（2026-12-31）で
    // 抽選が変わり、なくなった.
    test('Sato (eng-01) is ordered in April in every required seed — the '
        'generic-path partner+client interview always passes immediately '
        'given the fixed founding profile; no seed has a no-order month', () {
      for (final seed in requiredSeeds) {
        final result = PublicDemoSeededPlaythroughBot.run(seed);
        final byMonth = result.engagementByEngineerMonth['eng-01']!;
        expect(byMonth[4], isTrue, reason: 'seed $seed');
        expect(
          [
            for (final e in byMonth.entries)
              if (!e.value) e.key,
          ],
          isEmpty,
          reason: 'seed $seed',
        );
      }
    });

    // 序盤の選択肢を絞る（Owner決定 2026-12-16）: 鈴木は佐藤の参画後に
    // 提案できるようになり、研修は面談で落ちた時か待機が続いた時にだけ
    // 開く。このボットは取引先の案件を選ばない古い流れのままなので、
    // 鈴木の受注なしの月は5〜7か月に延びる（下の値は記録として固定）。
    // 実際のプレイに近い戦略ボットでは、鈴木は5〜8月のうちに参画する
    // （public_demo_client_book_test.dart で確かめる）.
    test('Suzuki (eng-02) no-order streak per required seed under this '
        'legacy-path bot (recorded, see the comment above)', () {
      // 月末の資金ショート（Owner決定 2026-12-20）: ボットは融資を受けて
      // 続けるため、倒産で打ち切られていた分だけ記録が延びた.
      const expectedStreak = {
        0: 9,
        1: 7,
        42: 7,
        13: 8,
        666: 8,
        315: 7,
        2147483000: 7,
      };
      final actual = {
        for (final seed in requiredSeeds)
          seed: PublicDemoSeededPlaythroughBot.run(
            seed,
          ).longestNoOrderStreak('eng-02'),
      };
      expect(actual, expectedStreak);
    });
  });
}
