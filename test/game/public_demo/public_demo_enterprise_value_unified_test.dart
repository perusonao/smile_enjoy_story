// 企業価値が画面ごとに違う（Duet 定期テストプレイ 2026-12-23）:
// 12月に「1000万円に届いた」、1月の忘年会で602万円、年度結果は1,219万円.
// 企業価値は1か所の計算で、内訳の足し引きそのものにし、節目演出も
// 締め終えた盤面の値にそろえる.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_milestones.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_value_breakdown.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _policies = [
  PublicDemoStrategyPolicy.conservative,
  PublicDemoStrategyPolicy.balanced,
  PublicDemoStrategyPolicy.growth,
  PublicDemoStrategyPolicy.poorDecisions,
  PublicDemoStrategyPolicy.growthWithLoan,
];

String _man(int yen) => '${(yen / 10000).round()}万円';

void main() {
  test('企業価値は内訳の足し引きそのもの。純資金は借入残を引き、称号は同じ値で決まる', () {
    var checked = 0;
    var withLoan = 0;
    var withCredit = 0;
    for (final policy in _policies) {
      for (var seed = 1; seed <= 6; seed++) {
        void check(PublicDemoAggregate a) {
          final v = a.enterpriseValue;
          // 純資金 ＝ 現金 + 売掛金 − 借入残 + 敷金.
          // 項目ごとに万円へ丸めてから足し引きする（2026-12-23）.
          expect(
            v.netCash,
            PublicDemoEnterpriseValue.roundToMan(v.cash) +
                PublicDemoEnterpriseValue.roundToMan(v.pendingRevenue) -
                PublicDemoEnterpriseValue.roundToMan(a.state.totalLoanBalance) +
                PublicDemoEnterpriseValue.roundToMan(v.officeDeposit),
          );
          expect(v.loanBalance, a.state.totalLoanBalance);
          // 企業価値 ＝ 純資金 + 稼ぐ力 − 待機 − 退職 − 資金ショート歴.
          expect(
            v.value,
            v.netCash +
                v.earningPower -
                v.unprovenDiscount -
                v.retentionDiscount -
                v.partnerShortfall +
                v.inHouseValue -
                v.waitingCost -
                v.fixedCost -
                v.bonusReserve -
                v.departureLoss -
                v.creditPenalty,
            reason: '$policy seed $seed month ${a.state.month}',
          );
          // 称号は、表示する値で決まる.
          expect(
            v.title,
            PublicDemoCompanyTitle.forYearValue(v.value, year: v.year),
          );
          if (v.loanBalance > 0) {
            withLoan++;
            // 借入があれば、純資金は「現金＋売掛金＋敷金」より小さい.
            expect(
              v.netCash,
              lessThan(v.cash + v.pendingRevenue + v.officeDeposit),
            );
          }
          if (v.creditPenalty > 0) withCredit++;
          // 内訳の文に、引いた借入・資金ショート歴が読める.
          final text = PublicDemoValueBreakdownText.line(v, _man);
          expect(text, contains('純資金 ${_man(v.netCash)}'));
          if (v.loanBalance > 0) expect(text, contains('−借入残'));
          if (v.creditPenalty > 0) expect(text, contains('資金ショート歴'));
          checked++;
        }

        PublicDemoStrategyBot.run(seed, policy, onMonthStart: check);
      }
    }
    expect(checked, greaterThan(300));
    expect(withLoan, greaterThan(0));
    expect(withCredit, greaterThan(0));
  });

  test('節目演出（企業価値の節目・忘年会）の数字は、締め終えた盤面の企業価値と同じ', () {
    var parties = 0;
    var steps = 0;
    for (final policy in _policies) {
      for (var seed = 1; seed <= 12; seed++) {
        final seen = <String>{};
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (a) {
            // 締めた直後（新しい月の最初）に、はじめて出た演出だけ見る.
            for (final scene in a.milestones.pending) {
              if (!seen.add(scene.key)) continue;
              final value = a.enterpriseValue.value;
              if (scene.kind == PublicDemoMilestoneKind.yearEndParty) {
                expect(
                  scene.figure,
                  value,
                  reason: '$policy seed $seed 忘年会 ${a.state.month}',
                );
                parties++;
              }
              if (scene.kind == PublicDemoMilestoneKind.valueReached) {
                // 節目（5百万・1千万…）に届いている.
                expect(
                  value,
                  greaterThanOrEqualTo(scene.figure),
                  reason: '$policy seed $seed 節目 ${scene.figure}',
                );
                steps++;
              }
            }
          },
        );
      }
    }
    expect(parties, greaterThan(5));
    expect(steps, greaterThan(5));
  });

  test('年度結果の企業価値は、締めたときに残した値と同じ（称号の判定に使う値と表示値が一致）', () {
    var checked = 0;
    for (final policy in _policies) {
      for (var seed = 1; seed <= 6; seed++) {
        final done = PublicDemoStrategyBot.run(
          seed,
          policy,
          playMode: PublicDemoPlayMode.fixedYears(2),
          continueYears: 2,
        ).finalAggregate;
        if (!done.state.fiscalYearCompleted ||
            done.state.isFinanciallyTerminal) {
          continue;
        }
        final shown = done.enterpriseValue;
        final recorded = done.state.playMode.yearValues.last;
        expect(shown.value, recorded, reason: '$policy seed $seed');
        expect(
          shown.title,
          PublicDemoCompanyTitle.forYearValue(recorded, year: shown.year),
        );
        checked++;
      }
    }
    expect(checked, greaterThan(3));
  });
}
