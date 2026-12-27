import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_referral.dart';

import 'public_demo_strategy_bot.dart';

/// 実際のコマンドだけで進めた、紹介が来て入社し手当を払う月までの局面.
class PublicDemoReferralScenario {
  const PublicDemoReferralScenario({
    required this.seed,
    required this.introduced,
    required this.payMonth,
  });

  final int seed;

  /// 最初の紹介が来た月の始まり.
  final PublicDemoAggregate introduced;

  /// その手当を払う月の始まり.
  final PublicDemoAggregate payMonth;

  static PublicDemoReferralScenario find() {
    PublicDemoStrategyBot.referralStyle = PublicDemoReferralAllowance.high;
    try {
      for (var seed = 0; seed < 200; seed++) {
        PublicDemoAggregate? introduced;
        PublicDemoAggregate? payMonth;
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.redesign.first,
          onMonthStart: (game) {
            final first = game.management.referrals.firstOrNull;
            if (first == null || game.state.isCloseBlocked) return;
            if (game.state.month == first.month) introduced ??= game;
            if (game.state.month == first.payMonth) payMonth ??= game;
          },
        );
        if (introduced != null && payMonth != null) {
          return PublicDemoReferralScenario(
            seed: seed,
            introduced: introduced!,
            payMonth: payMonth!,
          );
        }
      }
      throw StateError('紹介で入社する局面が見つからない');
    } finally {
      PublicDemoStrategyBot.referralStyle = PublicDemoReferralAllowance.none;
    }
  }
}
