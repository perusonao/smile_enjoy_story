// Dev-only reporting script — NOT part of the shipped app.
//
// 紹介手当（2026-12-27）のシード検証. 4つの方針を、紹介手当なし／10万円／
// 30万円で通年プレイさせ、完走率・3月末の現金・紹介と入社の数・払った手当を
// 出す。あわせて次を毎回確かめる（破れたら終了コード1）:
// - 手当の支払い月があるのは、紹介された人が入社した（または入社後に退職した）記録だけ
// - 最後の状態が保存して読み直せる
//
// Run with: dart run tool/report_public_demo_referral.dart [seedCount]
import 'dart:io';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_referral.dart';

import '../test/game/public_demo/test_support/public_demo_strategy_bot.dart';

void main(List<String> args) {
  final seeds = args.isEmpty ? 1000 : int.parse(args.first);
  const codec = PublicDemoSaveCodec();
  var violations = 0;
  stdout.writeln(
    '| 方針 | 手当 | 完走率% | 平均現金(万) | 平均企業価値(万) '
    '| 紹介/回 | 入社/回 | 支払(万)/回 |',
  );
  stdout.writeln('|---|---|---|---|---|---|---|---|');
  for (final policy in PublicDemoStrategyPolicy.redesign.take(4)) {
    for (final style in PublicDemoReferralAllowance.values) {
      PublicDemoStrategyBot.referralStyle = style;
      var completed = 0;
      var cash = 0;
      var value = 0;
      var referrals = 0;
      var joined = 0;
      var paid = 0;
      for (var seed = 0; seed < seeds; seed++) {
        late PublicDemoAggregate last;
        final result = PublicDemoStrategyBot.run(
          seed,
          policy,
          onStep: (a) => last = a,
          onMonthStart: (a) => last = a,
        );
        if (result.reachedMarch) completed++;
        cash += result.cashByMonth.values.last;
        if (result.reachedMarch) {
          value += last.enterpriseValue.value;
        }
        referrals += last.management.referrals.length;
        // 入社してから辞めた人は応募者の一覧に残らないので、退職の記録も見る.
        final joinedIds = {
          ...last.workflow.joinedApplicantIds,
          for (final d in last.management.departures) d.engineerId,
        };
        for (final r in last.management.referrals) {
          if (r.payMonth == null) continue;
          joined++;
          if (!joinedIds.contains(r.applicantId)) violations++;
          if (r.payMonth! <= last.state.month) paid += r.allowance;
        }
        if (codec.decode(codec.encode(last)) == null) violations++;
      }
      String per(num v) => (v / seeds).toStringAsFixed(2);
      stdout.writeln(
        '| ${policy.name} | ${style.label} '
        '| ${(completed * 100 / seeds).toStringAsFixed(1)} '
        '| ${per(cash / 10000)} | ${per(value / 10000)} '
        '| ${per(referrals)} | ${per(joined)} | ${per(paid / 10000)} |',
      );
    }
  }
  stdout.writeln('invariant violations: $violations');
  if (violations != 0) exitCode = 1;
}
