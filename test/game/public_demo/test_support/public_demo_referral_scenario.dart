import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_referral.dart';

import 'public_demo_strategy_bot.dart';

/// 実際のコマンドだけで進めた、紹介が来て入社し、手当の2回を払う月までの局面.
class PublicDemoReferralScenario {
  const PublicDemoReferralScenario({
    required this.seed,
    required this.introduced,
    required this.awaitingJoin,
    required this.referral,
    required this.monthStarts,
  });

  final int seed;

  /// 最初の紹介が来た月の始まり.
  final PublicDemoAggregate introduced;

  /// 紹介された人がオファーを受けて、まだ入社していない局面.
  final PublicDemoAggregate awaitingJoin;

  /// 最初の紹介（入社して払う月が決まったもの）.
  final PublicDemoReferral referral;

  /// 月の始まりの局面（内部の月ごと）.
  final Map<int, PublicDemoAggregate> monthStarts;

  /// 1回目を払う月の始まり.
  PublicDemoAggregate get payMonth => monthStarts[referral.payMonth]!;

  /// 2回目を払う月の始まり.
  PublicDemoAggregate get secondMonth =>
      monthStarts[referral.payMonth! +
          PublicDemoReferralCost.secondAfterMonths]!;

  /// 紹介が来て、2回目を払う月まで紹介された人も紹介者も在籍する局面を探す.
  /// [crossesYear] なら、2回目が次の年度になる局面（2年目まで進める）.
  static PublicDemoReferralScenario find({bool crossesYear = false}) {
    PublicDemoStrategyBot.referralStyle = PublicDemoReferralAllowance.high;
    try {
      for (var seed = 0; seed < 400; seed++) {
        PublicDemoAggregate? introduced;
        PublicDemoAggregate? awaitingJoin;
        final starts = <int, PublicDemoAggregate>{};
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.redesign.first,
          continueYears: crossesYear ? 2 : 1,
          onStep: (game) {
            if (awaitingJoin == null &&
                game.management.referrals.length == 1 &&
                game.management.referrals.single.payMonth == null &&
                PublicDemoReferralCost.of(
                      game.management,
                      game.workflow,
                      game.state.month + 1,
                      currentMonth: game.state.month,
                    ) >
                    0) {
              awaitingJoin = game;
            }
          },
          onMonthStart: (game) {
            if (game.state.isCloseBlocked) return;
            starts[game.state.month] = game;
            if (game.management.referrals.firstOrNull?.month ==
                game.state.month) {
              introduced ??= game;
            }
          },
        );
        if (introduced == null || awaitingJoin == null) continue;
        final r = starts.values
            .expand((g) => g.management.referrals.take(1))
            .where((r) => r.payMonth != null)
            .firstOrNull;
        if (r == null) continue;
        final second = r.payMonth! + PublicDemoReferralCost.secondAfterMonths;
        final last = starts[second];
        if (last == null) continue;
        if (crossesYear != (r.payMonth! <= 15 && second > 15)) continue;
        if (last.referralCostFor(second) < r.allowance * 2 ~/ 3) continue;
        return PublicDemoReferralScenario(
          seed: seed,
          introduced: introduced!,
          awaitingJoin: awaitingJoin!,
          referral: r,
          monthStarts: starts,
        );
      }
      throw StateError('紹介手当の2回目まで進む局面が見つからない');
    } finally {
      PublicDemoStrategyBot.referralStyle = PublicDemoReferralAllowance.none;
    }
  }
}
