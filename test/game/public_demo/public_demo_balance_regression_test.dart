import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_finance.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';

void main() {
  group('PLAYTEST-BALANCE-1B: Public Demo 0.1 starting cash', () {
    test('PublicDemoAggregate.initial starts April with ¥4,000,000 cash', () {
      final aggregate = PublicDemoAggregate.initial();

      expect(aggregate.state.cash, 4000000);
      expect(aggregate.state.month, 4);
    });

    test('Public Demo April opening cash is ¥4,000,000', () {
      final state = PublicDemoAggregate.initial().state;

      expect(state.monthOpeningCash, 4000000);
      expect(state.monthOpeningCash, state.cash);
    });

    test('normal one-hire route with no management decisions now runs '
        'short of cash at the January close', () {
      // This is the reasonable PLAYTEST-BALANCE-1A route, not a
      // survival-optimized scenario: one founder wins an initial order,
      // one May applicant is hired at the requested salary and also wins an
      // order, and both assignments continue through March. It deliberately
      // includes no extra hires, training, recruitment spend, or bonus.
      // CORE-GAMEPLAY Phase 4.5: PublicDemoAggregate.initial() no longer
      // pre-seeds any applicant — recruit via the same real `recruit`
      // command production code uses. runSeed 46's first `engineer`-medium
      // candidate (month 4) has requestedMonthlySalary 320,000 — the same
      // figure this fixture's own exact monthly-expense/cash-checkpoint
      // assertions below were already built around — and clears the offer-
      // acceptance (acceptanceScore >= 60) and pre-entry interview
      // (salesSkillFit >= 60/65) thresholds this chain needs, so no
      // downstream balance figure changes.
      var aggregate = PublicDemoAggregate.initial(runSeed: 46)
          .recruit(PublicDemoRecruitmentMedium.engineer)
          .aggregate!
          .startSkillSheetReview('eng-01')
          .beginSelling('eng-01')
          .introduceProject('eng-01')
          .recordEngineerInterviewResult(
            engineerId: 'eng-01',
            type: PublicDemoInterviewType.partner,
          )
          .recordEngineerInterviewResult(
            engineerId: 'eng-01',
            type: PublicDemoInterviewType.client,
          )
          .recordOrder('eng-01')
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
      aggregate = aggregate
          .acceptOffer(
            applicantId: applicantId,
            offer: PublicDemoSalaryOfferEvaluator.evaluate(
              applicant: applicant,
              offeredMonthlySalary: applicant.requestedMonthlySalary,
            ),
            fiscalCloseId: PublicDemoFiscalCloseId.forMonth(
              aggregate.state.month,
            ),
          )
          .beginPreEntrySkillSheet(applicantId)
          .beginPreEntrySelling(applicantId);
      // 入社前の案件はプレイヤーが選ぶ（2026-12-28）: 受かる案件のうち単価の
      // いちばん高いもの（未経験の単価の高い案件は受からない）.
      final offers = [
        for (final c in aggregate.preEntryProjectsFor(applicantId))
          if (aggregate.preEntryOfferFor(applicantId, c.id) case final o?)
            if (o.passes) o,
      ]..sort((x, y) => y.monthlyRate.compareTo(x.monthlyRate));
      aggregate = aggregate
          .selectPreEntryProject(applicantId, offers.first.projectId)
          .introducePreEntryProject(applicantId)
          .recordPreEntryPartnerInterviewResult(applicantId)
          .recordPreEntryClientInterviewResult(applicantId)
          .recordJuneOrder(applicantId)
          .closeMay(
            week: 9,
            monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
          );

      final hire = aggregate.workflow.joinedApplicants.single;
      final monthlyExpenses = PublicDemoSalaryFinance.monthlyExpenses(
        baselineExpenses: PublicDemoSalary.baselineMonthlyExpenses,
        hires: [hire],
      );
      // Redesign stage 1: labor cost is salary x 1.15 (942,500 baseline
      // with the 80,000 one-room rent + the hire's 320,000 x 1.15).
      expect(monthlyExpenses, 1310500);

      // CORE-GAMEPLAY Phase 4.5: recruiting the May hire above now costs the
      // real engineer-medium fee (¥100,000, `PublicDemoRecruitmentMedium
      // .engineer.cost`) — before this fix, the pre-seeded May applicant
      // pool was free. Every cash checkpoint below is offset by that exact,
      // one-time ¥100,000 relative to this fixture's own pre-Phase-4.5
      // figures; no Finance formula changed.
      final monthlyCashCheckpoints = <String, int>{
        'April': 3100000,
        'May': aggregate.state.cash,
      };
      aggregate = aggregate.closeJune(
        assignedInJuly: 2,
        monthlyExpenses: monthlyExpenses,
      );
      monthlyCashCheckpoints['June'] = aggregate.state.cash;
      aggregate = aggregate.closeJuly(monthlyExpenses: monthlyExpenses);
      monthlyCashCheckpoints['July'] = aggregate.state.cash;
      for (final month in const [
        'August',
        'September',
        'October',
        'November',
        'December',
        'January',
        'February',
        'March',
      ]) {
        aggregate = aggregate.closeOrdinaryMonth(
          monthlyExpenses: monthlyExpenses,
        );
        monthlyCashCheckpoints[month] = aggregate.state.cash;
      }

      // Issue #223 (FIRST-FUN-YEAR Seeded Balance Fix) Fresh Audit tuning:
      // PublicDemoRevenue.ratePerAssignedEngineer 500,000 -> 600,000 raises
      // every checkpoint from June onward (both eng-01 and the May hire are
      // assigned starting June) by +100,000/assigned-engineer/month relative
      // to the pre-tuning figures this fixture used to lock — see
      // docs/reports/SES_FIRST-FUN-YEAR_Seeded-Balance-Fix_Result.md for the
      // full before/after rationale.
      //
      // Economy redesign stage 1 (Owner decision 2026-12-15): revenue is the
      // sum of contract rates instead of a flat 600,000 per engineer, and
      // labor cost is salary x 1.15. Both engineers here price into the
      // standard band (670,000 and 640,000 = 1,310,000/month) against
      // 1,310,500/month of expenses, so the route keeps only a thin buffer.
      //
      // 再設計 第2段階「判断の密度」: this route makes no management decision
      // at all — no 1on1, no renewal choice. 鈴木 waits all year, gets a
      // departure warning in October (満足度28) and leaves at the December
      // close; the shock and the untended satisfaction then let both
      // contracts lapse at their January renewal. The year still completes
      // with a positive buffer, but the neglect costs about ¥2.2M against
      // stage 1 — exactly what stage 2 is for.
      expect(aggregate.billingRates, isEmpty);
      expect(aggregate.state.management.departures.map((d) => d.engineerId), [
        'recruitment-4-engineer-1',
      ]);
      //
      // オフィス4段階（Owner決定 2026-12-16）: 固定費5万円がワンルームの家賃
      // 8万円に置き換わり、月3万円（年36万円）重くなった. 経営判断を何も
      // しないこの道筋は、3月末に4.5万円足りず年度の資金不足で終わる.
      // 契約更新や1on1をする戦略ボットの完走は1000シード検証で確かめる.
      //
      // 入社前提案の受注を案件に紐づけた（Owner決定 2026-12-27）: この人の
      // 単価は、案件一覧にない抽選の73万円ではなく、受注した案件の64万円に
      // なる。月9万円の差で、3月末の不足は4.5万円から67.5万円に広がる.
      // 精算幅（Owner指示 2026-12-27）: 稼働時間が下限を割った月は控除される
      // （9月・12月）。3月末の不足は67.5万円から75.65万円になる.
      // 追加の出来事4件（2027-01-01）: 抽選の顔ぶれが変わり、この道筋では
      // 採用市場の変化（8月）と副業相談（9月）を放置することになる。5月に
      // 入った人が11月に辞め、資金ショートは3月末から1月末に早まる（判断
      // 待ちで止まるので2月・3月は同じ額）.
      // 未経験の単価の高い案件は書類選考で受からない（2027-01-02）: この人は
      // 単価の低い案件になり、7月以降の現金は以前より少ない.
      expect(monthlyCashCheckpoints, {
        'April': 3100000,
        'May': 2015000,
        'June': 1374500,
        'July': 1234000,
        'August': 1093500,
        'September': 953000,
        'October': 812500,
        'November': 672000,
        'December': 130000,
        'January': -1180500,
        'February': -1180500,
        'March': -1180500,
      });
      expect(aggregate.state.cash, -1180500);
      // 月末の資金ショート（Owner決定 2026-12-20）: まず緊急融資かゲーム
      // オーバーかの判断を待つ. 1月の締めなので、受けなければ破産、受ければ
      // 続きを遊べる（行き止まりにならない）.
      expect(
        aggregate.state.financialStatus,
        PublicDemoFinancialStatus.cashShortage,
      );
      expect(aggregate.state.isRescuePending, isTrue);
      expect(aggregate.state.fiscalYearCompleted, isFalse);
      expect(
        aggregate.declineEmergencyLoan().state.financialStatus,
        PublicDemoFinancialStatus.bankruptcy,
      );
      final rescued = aggregate.takeEmergencyLoan();
      expect(rescued.state.financialStatus.isTerminal, isFalse);
      expect(rescued.state.cash, greaterThan(0));
    });
  });
}
