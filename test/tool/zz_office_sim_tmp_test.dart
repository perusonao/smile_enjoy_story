// TEMPORARY (オフィス4段階の検証用、PR #285 で消す): CI 上で固定値の実測と
// 1000 シードの経済検証を流してログに出す. 合否はログを見て判断する.
// ignore_for_file: avoid_print
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_office.dart';

import '../../tool/simulate_public_demo_economy_redesign.dart' as sim;
import '../game/public_demo/test_support/public_demo_seeded_playthrough_bot.dart';
import '../game/public_demo/test_support/public_demo_strategy_bot.dart';

const requiredSeeds = [0, 1, 42, 13, 666, 315, 2147483000];

void main() {
  test('office stages: pinned values (log only)', () {
    final b = StringBuffer('OFFICE-PIN-BEGIN\n');
    for (final policy in PublicDemoStrategyPolicy.redesign) {
      b.writeln('PublicDemoStrategyKind.${policy.kind.name}: {');
      for (final seed in requiredSeeds) {
        final r = PublicDemoStrategyBot.run(seed, policy);
        final t = r.terminalStatus == null
            ? 'null'
            : 'PublicDemoFinancialStatus.${r.terminalStatus!.name}';
        final moves = r.finalAggregate.state.management.officeMoves;
        b.writeln('  $seed: (reachedMarch: ${r.reachedMarch}, terminal: $t, '
            'finalCash: ${r.finalAggregate.state.cash}), // moves $moves '
            'value ${r.yearEndValue?.value} title ${r.yearEndValue?.title}');
      }
      b.writeln('},');
    }
    for (final seed in requiredSeeds) {
      final r = PublicDemoSeededPlaythroughBot.run(seed);
      b.writeln('seeded $seed: (reachedMarch: ${r.reachedMarch}, terminal: '
          '${r.terminalStatus?.name}, joinedInMay: ${r.engineersJoinedInMay}, '
          'finalCash: ${r.finalAggregate.state.cash}) cash4 ${r.cashByMonth[4]} '
          'cash5 ${r.cashByMonth[5]} streak1 ${r.longestNoOrderStreak('eng-01')} '
          'streak2 ${r.longestNoOrderStreak('eng-02')}');
    }
    final s1 = PublicDemoStrategyBot.run(1, PublicDemoStrategyPolicy.growthWithLoan);
    b.writeln('G+L seed1 reached ${s1.reachedMarch} terminal ${s1.terminalStatus} '
        'month ${s1.terminalMonth} cash ${s1.cashByMonth} moves '
        '${s1.finalAggregate.state.management.officeMoves}');
    var gl = 0;
    final glFails = <int>[];
    for (var seed = 0; seed < 40; seed++) {
      final r = PublicDemoStrategyBot.run(seed, PublicDemoStrategyPolicy.growthWithLoan);
      if (r.reachedMarch) {
        gl++;
      } else {
        glFails.add(seed);
      }
    }
    b.writeln('G+L seeds 0-39 reached $gl, failed $glFails');
    var without = 0, withRep = 0, repMoves = 0;
    final repPolicy = PublicDemoStrategyPolicy.growthWithLoan.withSalesRep(8);
    for (var seed = 0; seed < 40; seed++) {
      without += PublicDemoStrategyBot.run(seed, PublicDemoStrategyPolicy.growthWithLoan).yearEndValue?.value ?? 0;
      final r = PublicDemoStrategyBot.run(seed, repPolicy);
      withRep += r.yearEndValue?.value ?? 0;
      repMoves += r.finalAggregate.state.management.officeMoves.length;
    }
    b.writeln('rep test: without $without withRep $withRep repMoves $repMoves');
    for (final seed in [17, 75]) {
      final r = PublicDemoStrategyBot.run(seed, PublicDemoStrategyPolicy.growthWithLoan);
      b.writeln('G+L seed $seed reached ${r.reachedMarch} month ${r.terminalMonth} '
          'stage ${PublicDemoOffice.stageIn(r.finalAggregate.state.management, r.finalAggregate.state.month).label}');
    }
    b.writeln('OFFICE-PIN-END');
    print(b);
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('office stages: 1000-seed economy simulation (log only)', () async {
    print('OFFICE-SIM-BEGIN');
    await sim.main(const ['1000', '0']);
    print('OFFICE-SIM-END');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
