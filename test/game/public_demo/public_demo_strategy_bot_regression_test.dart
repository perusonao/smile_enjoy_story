import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// Issue #223 (FIRST-FUN-YEAR Seeded Balance Fix): deterministic regression
/// coverage for [PublicDemoStrategyBot] — the Fresh Audit's four named
/// decision policies (Conservative/Balanced/Growth/Poor decisions) — across
/// the issue's own required guardrail seeds (0, 1, 42, 13, 666, 315,
/// 2147483000), mirroring the coverage shape
/// `public_demo_seeded_balance_regression_test.dart` already established for
/// the single-policy [PublicDemoSeededPlaythroughBot].
///
/// See `docs/reports/SES_FIRST-FUN-YEAR_Seeded-Balance-Fix_Result.md` for
/// the full Fresh Audit (broader seed sweep, authoritative economy table,
/// tuning rationale). This file locks only the required-seed exact outcomes
/// plus the qualitative design-target invariants Issue #223 itself demands:
/// Conservative/Balanced reliably complete, Growth/Poor decisions carry real
/// (but not total) risk, and Poor decisions is never better than a
/// disciplined Growth policy playing the same recruiting aggressiveness.
///
/// Economy redesign stage 1 (Owner decision 2026-12-15): revenue is the sum
/// of contract rates by price band and labor cost is salary x 1.15, so every
/// figure below was re-measured, and two policies were added — Standard
/// (one mid-career hire) and Growth + founding loan. Issue #223's design
/// targets for Balanced/Growth (Balanced completing 6 of 7 seeds) are
/// superseded by the redesign's own pass conditions, which are checked over
/// 1,000 seeds by `tool/simulate_public_demo_economy_redesign.dart` and
/// recorded in docs/reports/SES_ECONOMY-REDESIGN_Stage1_Result.md. The
/// invariants here are the required-seed slice of those conditions.
///
/// 再設計 第2段階「判断の密度」: contract terms and renewals, satisfaction and
/// departures, the lead/team projects, the sales rep and year-round hiring
/// change every figure again; the locks below were re-measured and the
/// 1,000-seed check is in docs/reports/SES_ECONOMY-REDESIGN_Stage2_Result.md.
void main() {
  const requiredSeeds = [0, 1, 42, 13, 666, 315, 2147483000];

  group('determinism: byte-identical on a second run, per policy', () {
    for (final policy in PublicDemoStrategyPolicy.redesign) {
      for (final seed in requiredSeeds) {
        test('${policy.kind.name} seed $seed', () {
          final first = PublicDemoStrategyBot.run(seed, policy);
          final second = PublicDemoStrategyBot.run(seed, policy);
          expect(
            second.finalAggregate.toJson().toString(),
            first.finalAggregate.toJson().toString(),
          );
          expect(second.cashByMonth, first.cashByMonth);
          expect(second.reachedMarch, first.reachedMarch);
          expect(second.terminalStatus, first.terminalStatus);
        });
      }
    }
  });

  group('Conservative: never recruits, always reaches March on every '
      'required seed — a viable strategy exists with zero hiring risk', () {
    for (final seed in requiredSeeds) {
      test('seed $seed', () {
        final r = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.conservative,
        );
        expect(r.reachedMarch, isTrue, reason: 'seed $seed');
        expect(r.totalHires, 0, reason: 'seed $seed');
        expect(r.finalAggregate.state.cash, greaterThan(0), reason: '$seed');
      });
    }
  });

  group('required-seed exact outcomes per policy (characterization lock)', () {
    const expected = {
      PublicDemoStrategyKind.conservative: {
        0: (reachedMarch: true, terminal: null, finalCash: 3760000),
        1: (reachedMarch: true, terminal: null, finalCash: 3410000),
        42: (reachedMarch: true, terminal: null, finalCash: 3050000),
        13: (reachedMarch: true, terminal: null, finalCash: 3510000),
        666: (reachedMarch: true, terminal: null, finalCash: 3640000),
        315: (reachedMarch: true, terminal: null, finalCash: 3070000),
        2147483000: (reachedMarch: true, terminal: null, finalCash: 2980000),
      },
      PublicDemoStrategyKind.standard: {
        0: (reachedMarch: true, terminal: null, finalCash: 5414000),
        1: (reachedMarch: true, terminal: null, finalCash: 4927500),
        42: (reachedMarch: true, terminal: null, finalCash: 2650000),
        13: (reachedMarch: true, terminal: null, finalCash: 5385000),
        666: (reachedMarch: true, terminal: null, finalCash: 5544500),
        315: (reachedMarch: true, terminal: null, finalCash: 3220000),
        2147483000: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -150000,
        ),
      },
      PublicDemoStrategyKind.growthWithLoan: {
        0: (reachedMarch: true, terminal: null, finalCash: 6034000),
        1: (reachedMarch: true, terminal: null, finalCash: 4845000),
        42: (reachedMarch: true, terminal: null, finalCash: 1913500),
        13: (reachedMarch: true, terminal: null, finalCash: 10578000),
        666: (reachedMarch: true, terminal: null, finalCash: 1649500),
        315: (reachedMarch: true, terminal: null, finalCash: 10710500),
        2147483000: (reachedMarch: true, terminal: null, finalCash: 7898500),
      },
      PublicDemoStrategyKind.poorDecisions: {
        0: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -866500,
        ),
        1: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -1809000,
        ),
        42: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -586500,
        ),
        13: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -1034000,
        ),
        666: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -2013000,
        ),
        315: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -937500,
        ),
        2147483000: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -969000,
        ),
      },
      PublicDemoStrategyKind.growth: {
        0: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -456500,
        ),
        1: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -1068000,
        ),
        42: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -766500,
        ),
        13: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -623500,
        ),
        666: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -1072500,
        ),
        315: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -1057500,
        ),
        2147483000: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -1149000,
        ),
      },
      PublicDemoStrategyKind.balanced: {
        0: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -89500,
        ),
        1: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -1249000,
        ),
        42: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -295000,
        ),
        13: (reachedMarch: true, terminal: null, finalCash: 2395000),
        666: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -131000,
        ),
        315: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.marchCashShortageFailure,
          finalCash: -20000,
        ),
        2147483000: (
          reachedMarch: false,
          terminal: PublicDemoFinancialStatus.bankruptcy,
          finalCash: -949000,
        ),
      },
    };

    for (final policy in PublicDemoStrategyPolicy.redesign) {
      for (final seed in requiredSeeds) {
        final e = expected[policy.kind]![seed]!;
        test('${policy.kind.name} seed $seed: reachedMarch=${e.reachedMarch} '
            'terminal=${e.terminal} finalCash=${e.finalCash}', () {
          final r = PublicDemoStrategyBot.run(seed, policy);
          expect(r.reachedMarch, e.reachedMarch, reason: 'seed $seed');
          expect(r.terminalStatus, e.terminal, reason: 'seed $seed');
          expect(
            r.finalAggregate.state.cash,
            e.finalCash,
            reason: 'seed $seed',
          );
        });
      }
    }
  });

  group('design-target invariants across the required seeds '
      '(economy redesign stage 1)', () {
    int valueOrZero(PublicDemoStrategyPlaythroughResult r) =>
        r.yearEndValue?.value ?? 0;

    // 再設計 第2段階: Growth + founding loan now completes every required
    // seed (76.8% over 1,000 seeds under the 手番 rules), so its risk is
    // checked on a wider fixed slice instead of the seven required seeds
    // alone.
    test('Growth + founding loan reaches March on the required seeds, yet '
        'still fails on some of seeds 0-39 — the aggressive route carries '
        'real risk, yet is not structurally impossible', () {
      final required = requiredSeeds
          .map(
            (seed) => PublicDemoStrategyBot.run(
              seed,
              PublicDemoStrategyPolicy.growthWithLoan,
            ).reachedMarch,
          )
          .toList();
      expect(required.any((reached) => reached), isTrue);
      final wider = [
        for (var seed = 0; seed < 40; seed++)
          PublicDemoStrategyBot.run(
            seed,
            PublicDemoStrategyPolicy.growthWithLoan,
          ).reachedMarch,
      ];
      expect(wider.any((reached) => !reached), isTrue);
      expect(wider.where((reached) => reached).length, greaterThan(20));
    });

    test('Conservative never earns the S title on any required seed', () {
      for (final seed in requiredSeeds) {
        final r = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.conservative,
        );
        expect(r.yearEndValue, isNotNull, reason: 'seed $seed');
        expect(
          r.yearEndValue!.title,
          isNot(PublicDemoCompanyTitle.s),
          reason: 'seed $seed',
        );
      }
    });

    test('Poor decisions never outperforms Growth + founding loan on any '
        'required seed in year-end enterprise value (a bankruptcy counts '
        'as 0), and strictly underperforms it in total — the same '
        'recruiting aggressiveness without training, cash discipline or '
        'the loan is a worse decision, not merely a different one', () {
      var poorTotal = 0;
      var growthTotal = 0;
      for (final seed in requiredSeeds) {
        final poor = valueOrZero(
          PublicDemoStrategyBot.run(
            seed,
            PublicDemoStrategyPolicy.poorDecisions,
          ),
        );
        final growth = valueOrZero(
          PublicDemoStrategyBot.run(
            seed,
            PublicDemoStrategyPolicy.growthWithLoan,
          ),
        );
        poorTotal += poor;
        growthTotal += growth;
        expect(poor, lessThanOrEqualTo(growth), reason: 'seed $seed');
      }
      expect(poorTotal, lessThan(growthTotal));
    });

    test('no strategy is the literal only way to survive: Conservative '
        'reaches March on every required seed via zero hires, Standard on '
        'most of them via a genuinely different decision (one mid-career '
        'hire) — and on the seeds Standard does not survive, Conservative '
        'still does, so the zero-hire fallback is never eliminated', () {
      for (final seed in requiredSeeds) {
        final conservative = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.conservative,
        );
        expect(conservative.reachedMarch, isTrue, reason: 'seed $seed');
      }
      final standardOutcomes = requiredSeeds
          .map(
            (seed) => PublicDemoStrategyBot.run(
              seed,
              PublicDemoStrategyPolicy.standard,
            ).reachedMarch,
          )
          .toList();
      expect(standardOutcomes.any((reached) => reached), isTrue);
      expect(standardOutcomes.any((reached) => !reached), isTrue);
    });
  });
}
