// Dev-only reporting script — NOT part of the shipped app.
//
// 再設計 第1段階（経済構造の判定）のシード検証. Drives
// `PublicDemoStrategyBot` through the real `PublicDemoAggregate` commands for
// each strategy in `PublicDemoStrategyPolicy.redesign`, and prints, per
// strategy: completion rate, average enterprise value (non-completers count
// as 0) and the completers-only average, the title distribution under both
// S thresholds (1,500万 / 1,700万), and the partner/client interview pass
// rates the real game produced — so the result can be checked against the
// Owner's pass conditions.
//
// 再設計 第2段階 also prints where non-completers ended (終了月), and with
// `rep` runs the 営業あり variants.
//
// Run with:
//   dart run tool/simulate_public_demo_economy_redesign.dart [seedCount] [seedOffset] [rep|no1on1|stage4|pad|attend|return|bp|welfare|privacy|modes|rate|hiyori|foreign|org|news|offer]
//
// 帰社日（2026-12-17）: `return` runs the four main strategies with each
// 帰社日 policy fixed for the year and with the situational choice, and
// prints, per strategy, which fixed policy gave the highest enterprise
// value seed by seed (帰社日が常に最適にならないかを見る).
//
// 再設計 第4段階: `stage4` runs every strategy (and its 1on1なし variant)
// twice — with the random events and reputation, and without them — and
// prints the random-event and reputation tallies.
//
// 製品版3モード（2026-12-18）: `modes` runs the four main strategies through
// each product mode (2年・3年・目的達成3種・破産まで) and prints, per mode and
// strategy, how many finished, the average final enterprise value, the
// final titles, and the year the run ended in.
//
// BP人材（2026-12-18）: `bp` runs the four main strategies with partner
// staff used with spare actions and always first, and prints, per strategy,
// which BP style gave the highest enterprise value seed by seed, in the
// 1-year run and in the 2-year mode (where BP unlocks in year 2)
// (BPを常に出すのが最適にならないかを見る).
//
// 福利厚生パッケージ（2026-12-18）: `welfare` runs the four main strategies
// with each welfare package held from year 2 (基本・充実・手厚い) in the
// 2-year and 3-year modes, and prints, per strategy and mode, which package
// gave the highest final enterprise value seed by seed, the average value,
// how many runs went bankrupt, and the departures
// (手厚いが常に得にも損にもならないかを見る).
//
// Pマーク／ISMS（2026-12-20）: `privacy` runs the four main strategies with each
// 認証の方針（なし・Pマーク・Pマーク早め・余裕あれば・Pマーク＋ISMS）in the
// 1-year trial and the 2-year / 3-year modes, and prints, per strategy and
// mode, which style gave the highest final enterprise value seed by seed,
// the average value, how many runs went bankrupt (取る／取らないの
// どちらも成り立ち、常に取るのが最適にならないかを見る).
//
// 社員旅行（2026-12-20）: `trip` runs the four main strategies with each
// 旅行の方針（やらない・いつも近場・いつも温泉・いつも遠方・状況を見て）in the
// 1-year trial and the 2-year / 3-year modes, and prints, per strategy and
// mode, which style gave the highest final enterprise value seed by seed, the
// average value, how many runs went bankrupt and the departures
// (常にやる／やらないのどちらかが最適にならないかを見る).
//
// ひよりの成長（2026-12-20）: `hiyori` runs the four main strategies with each
// 進路 (選ばない・総務・営業・マネージャー) in the 1-year trial and the 2-year /
// 3-year modes, and prints which 進路 gave the highest final enterprise value
// seed by seed (どの進路も常に最適にならないかを見る).
//
// 組織編成（2026-12-20）: `org` runs the four main strategies with each
// 組織の作り方（組織なし・慎重編成・雑な編成・手厚い編成）in the 1-year trial and
// the 2-year / 3-year modes, and prints which style gave the highest final
// enterprise value seed by seed (組織を作る／作らないのどちらかが常に最適に
// ならないかを見る).
//
// 業界ニュース（2026-12-20）: `news` runs the four main strategies (1-year trial and
// the 2-year mode) with each way of answering the bad news (状況を見て・いつも・
// しない) and with each 分野の狙い (市況を見る・金融・製造・物流・通信・EC・医療),
// and prints, per strategy and mode, which one gave the highest final
// enterprise value seed by seed (いつも同じ対応・同じ分野が最適にならないかを見る).
// The default (no argument) run is the Owner's pass-conditions check: the news
// is part of the game, so it is always on there.
//
// 外国籍エンジニア（2026-12-20）: `foreign` runs the four main strategies with each
// 採用方針（国籍を見ない・外国籍は採らない・外国籍だけ採る・国籍を見ない＋
// 日本語研修）in the 1-year trial and the 2-year / 3-year modes, and prints
// which style gave the highest final enterprise value seed by seed
// (「常に外国籍を採る」「常に採らない」のどちらも最適にならないかを見る).
//
// 評判の回復手段（2026-12-21）: `reputation` runs the four main strategies with
// each way of recovering the reputation (回復なし・福利厚生「手厚い」だけ・
// 賞与を常に増額だけ・認証（Pマーク＋ISMS）だけ・常に全部) in the 2-year and
// 5-year runs, and prints, per strategy and mode, which one gave the highest
// final enterprise value seed by seed, the average value, how many runs went
// bankrupt, and the final reputation (常に回復行動を取るのが最適にならないかを見る).
//
// 単価交渉（2026-12-18）: `rate` runs the four main strategies with the
// new-contract negotiation style (提示単価で受ける・いつも交渉・状況を見て
// 交渉) and with every renewal negotiated too, and prints, per strategy,
// which style gave the highest enterprise value seed by seed, in the 1-year
// run and in the 2-year mode (交渉常時が最適にならないかを見る).
// ignore_for_file: avoid_print
import 'dart:isolate';

import 'package:smile_enjoy_story/domain/domain.dart' show Industry;
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_catalog.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_industry_news.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_emergency_loan.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_referral.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiyori.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_in_house.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_office.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_organization.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode_result.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_stage4_rules.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_welfare.dart';

import '../test/game/public_demo/test_support/public_demo_strategy_bot.dart';

const sThresholds = [15000000, 17000000];

Future<void> main(List<String> args) async {
  final seedCount = args.isNotEmpty ? int.parse(args[0]) : 1000;
  final seedOffset = args.length > 1 ? int.parse(args[1]) : 0;
  print('seeds $seedOffset..${seedOffset + seedCount - 1} (n=$seedCount)');
  if (args.length > 2 && args[2] == 'referral') {
    final lines = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
        PublicDemoPlayMode.fixedYears(3),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _referralReport(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print(
      '=== 紹介手当 入社${PublicDemoReferralAllowance.onJoin ~/ 10000}万'
      '／6か月後${PublicDemoReferralAllowance.afterSixMonths ~/ 10000}万 ===',
    );
    for (final line in lines) {
      print(line);
    }
    return;
  }
  if (args.length > 2 && args[2] == 'modes') {
    _reportModes(seedCount, seedOffset);
    return;
  }
  // 私生活エピソード（2026-12-20）: `life` で、主な4方針を答え方ごとに回す.
  if (args.length > 2 && args[2] == 'life') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _lifeBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 私生活エピソード: シードごとに一番よかった答え方（企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 客先担当者（2026-12-20）: `contact` で、主な4方針を接待の仕方ごとに回す.
  if (args.length > 2 && args[2] == 'contact') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _contactBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 客先担当者: シードごとに一番よかった接待の仕方（企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 営業の複数採用（2026-12-20）: `sales` で、主な4方針を営業の採り方ごとに回す.
  if (args.length > 2 && args[2] == 'sales') {
    // 4つ目の引数で年数を選べる（既定は体験版の1年と2年）.
    final modes = args.length > 3
        ? [PublicDemoPlayMode.fixedYears(int.parse(args[3]))]
        : [PublicDemoPlayMode.trial, PublicDemoPlayMode.fixedYears(2)];
    final shares = await Future.wait([
      for (final playMode in modes)
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _salesBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 営業の複数採用: シードごとに一番よかった採り方（企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 入社時の年収スライダー（2026-12-21）: `offer` で、主な4方針を提示年収の
  // 方針（希望どおり・常に最安=7割・常に高め=12割）ごとに回す.
  if (args.length > 2 && args[2] == 'offer') {
    final modes = args.length > 3
        ? [PublicDemoPlayMode.fixedYears(int.parse(args[3]))]
        : [PublicDemoPlayMode.trial, PublicDemoPlayMode.fixedYears(2)];
    final shares = await Future.wait([
      for (final playMode in modes)
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _offerBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 入社時の提示年収: シードごとに一番よかった方針（最後の企業価値、破産・未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 組織編成（2026-12-20）: `org` で、主な4方針を組織の作り方ごとに回す.
  if (args.length > 2 && args[2] == 'org') {
    final modes = args.length > 3
        ? [PublicDemoPlayMode.fixedYears(int.parse(args[3]))]
        : [
            PublicDemoPlayMode.trial,
            PublicDemoPlayMode.fixedYears(2),
            PublicDemoPlayMode.fixedYears(3),
          ];
    final shares = await Future.wait([
      for (final playMode in modes)
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _orgBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 組織編成: シードごとに一番よかった作り方（最後の企業価値、破産・未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 賞与の査定（2026-12-21）: `bonus` で、主な4方針を賞与の付け方ごとに回す.
  if (args.length > 2 && args[2] == 'bonus') {
    final modes = args.length > 3
        ? [PublicDemoPlayMode.fixedYears(int.parse(args[3]))]
        : [PublicDemoPlayMode.trial, PublicDemoPlayMode.fixedYears(2)];
    final shares = await Future.wait([
      for (final playMode in modes)
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _bonusBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 賞与の査定: シードごとに一番よかった付け方（最後の企業価値、破産・未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 自社開発（2026-12-21）: `inhouse` で、主な4方針を自社開発の方針ごとに回す.
  if (args.length > 2 && args[2] == 'inhouse') {
    final modes = args.length > 3
        ? [PublicDemoPlayMode.fixedYears(int.parse(args[3]))]
        : [PublicDemoPlayMode.fixedYears(2), PublicDemoPlayMode.fixedYears(3)];
    final shares = await Future.wait([
      for (final playMode in modes)
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _inHouseBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 自社開発: シードごとに一番よかった方針（最後の企業価値、破産・未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // ひよりの成長（2026-12-20）: `hiyori` で、主な4方針を進路ごとに回す.
  if (args.length > 2 && args[2] == 'hiyori') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
        PublicDemoPlayMode.fixedYears(3),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _hiyoriBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== ひよりの進路: シードごとに一番よかった進路（最後の企業価値、破産・未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 外国籍エンジニア（2026-12-20）: `foreign` は1年・2年・3年を回す.
  if (args.length > 2 && args[2] == 'foreign') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
        PublicDemoPlayMode.fixedYears(3),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _foreignBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 外国籍エンジニア: シードごとに一番よかった方針（最後の企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 福利厚生パッケージ（2026-12-18）: `welfare` は製品版の2年・3年だけを回す.
  if (args.length > 2 && args[2] == 'welfare') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.fixedYears(2),
        PublicDemoPlayMode.fixedYears(3),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _welfareBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 福利厚生: シードごとに一番よかった段階（最後の企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 市場の常駐化（2026-12-24）: `workstyle` で、主な4方針を勤務形態の選び方
  // （見込みと単価で選ぶ・常駐中心・リモート中心・希望に合わせる）ごとに回す.
  if (args.length > 2 && args[2] == 'workstyle') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _workStyleBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 勤務形態: シードごとに一番よかった選び方（最後の企業価値、破産・未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 業界ニュース（2026-12-20）: `news` は1年・2年を回す.
  if (args.length > 2 && args[2] == 'news') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4)) ...[
          if (args.length < 4 || args[3] == 'style')
            Isolate.run(
              () => _newsStyleBestShare(base, seedCount, seedOffset, playMode),
            ),
          if (args.length < 4 || args[3] == 'field')
            Isolate.run(
              () => _fieldBestShare(base, seedCount, seedOffset, playMode),
            ),
        ],
    ]);
    print('');
    print('=== 業界ニュース: シードごとに一番よかった対応・分野（最後の企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 受託案件（2026-12-21）: `contract` は1年・2年・3年を回す.
  if (args.length > 2 && args[2] == 'contract') {
    final reports = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
        PublicDemoPlayMode.fixedYears(3),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _contractBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 受託案件: シードごとに一番よかった方針（最後の企業価値、破産=0） ===');
    for (final line in reports) {
      print(line);
    }
    return;
  }
  // 評判の回復手段（2026-12-21）: `reputation` は2年・5年を回す.
  if (args.length > 2 && args[2] == 'reputation') {
    final years = args.length > 3
        ? [for (final y in args[3].split(',')) int.parse(y)]
        : [2, 5];
    final shares = await Future.wait([
      for (final year in years)
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _reputationBestShare(
              base,
              seedCount,
              seedOffset,
              PublicDemoPlayMode.fixedYears(year),
            ),
          ),
    ]);
    print('');
    print('=== 評判の回復手段: シードごとに一番よかった方針（最後の企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // Pマーク／ISMS（2026-12-20）: `privacy` は1年・2年・3年を回す.
  if (args.length > 2 && args[2] == 'privacy') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
        PublicDemoPlayMode.fixedYears(3),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _privacyBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== Pマーク／ISMS: シードごとに一番よかった方針（最後の企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 社員旅行（2026-12-20）: `trip` は1年・2年・3年を回す.
  if (args.length > 2 && args[2] == 'trip') {
    final shares = await Future.wait([
      for (final playMode in [
        PublicDemoPlayMode.trial,
        PublicDemoPlayMode.fixedYears(2),
        PublicDemoPlayMode.fixedYears(3),
      ])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _tripBestShare(base, seedCount, seedOffset, playMode),
          ),
    ]);
    print('');
    print('=== 社員旅行: シードごとに一番よかった方針（最後の企業価値、破産=0） ===');
    for (final line in shares) {
      print(line);
    }
    return;
  }
  // 再設計 第2段階: with `rep` as the third argument, also run every
  // strategy with the sales rep hired (営業あり) in each candidate month.
  // 月末の資金ショート（2026-12-20）: `rescue` で、主な4方針を「緊急融資を
  // 受ける」「断ってゲームオーバー」の2通りで回し、融資が常にお得にならない
  // かを見る.
  if (args.length > 2 && args[2] == 'rescue') {
    final lines = await Future.wait([
      for (final base in PublicDemoStrategyPolicy.redesign.take(4))
        Isolate.run(() => _rescueCompare(base, seedCount, seedOffset)),
    ]);
    print('');
    print('=== 月末の資金ショート: 緊急融資を受ける／断る（企業価値、未完走=0） ===');
    for (final line in lines) {
      print(line);
    }
    return;
  }
  final withRep = args.length > 2 && args[2] == 'rep';
  // 再設計 第3段階: with `no1on1`, also run every strategy without 1on1s
  // (退職の損失計上で「1on1をしない方が得」が消えたかを見る).
  final stage4 = args.length > 2 && args[2] == 'stage4';
  final withoutOneOnOne = args.length > 2 && (args[2] == 'no1on1' || stage4);
  // スキルシートの「盛り」（2026-12-17）: `pad` で、主な4方針を「いつも
  // 盛る」「足りないときだけ盛る」でも回す（盛りっぱなしが得でないかを見る）.
  final withPadding = args.length > 2 && args[2] == 'pad';
  // 面談ミニゲーム（2026-12-17）: `attend` で、主な4方針を同席の仕方を
  // 変えて回す（いつも同席が一番得にならないかを見る）.
  final withAttend = args.length > 2 && args[2] == 'attend';
  // 帰社日（2026-12-17）: `return` で、主な4方針を帰社日の方針ごとに回す.
  final withReturnDay = args.length > 2 && args[2] == 'return';
  // BP人材（2026-12-18）: `bp` で、主な4方針をBPの出し方ごとに回す.
  final withPartner = args.length > 2 && args[2] == 'bp';
  // 単価交渉（2026-12-18）: `rate` で、主な4方針を単価交渉の仕方ごとに回す.
  final withRate = args.length > 2 && args[2] == 'rate';
  final policies = [
    ...PublicDemoStrategyPolicy.redesign,
    if (withPadding)
      for (final base in PublicDemoStrategyPolicy.redesign.take(4))
        for (final style in [
          PublicDemoPaddingStyle.always,
          PublicDemoPaddingStyle.whenShort,
        ])
          base.withPadding(style),
    if (withAttend)
      for (final base in PublicDemoStrategyPolicy.redesign.take(4))
        for (final style in [
          PublicDemoAttendStyle.smart,
          PublicDemoAttendStyle.never,
          PublicDemoAttendStyle.overSupport,
        ])
          base.withAttendStyle(style),
    if (withReturnDay)
      for (final base in PublicDemoStrategyPolicy.redesign.take(4))
        for (final style in PublicDemoReturnDayStyle.values.skip(1))
          base.withReturnDay(style),
    if (withPartner)
      for (final base in PublicDemoStrategyPolicy.redesign.take(4))
        for (final style in PublicDemoPartnerStyle.values.skip(1))
          base.withPartner(style),
    if (withRate)
      for (final base in PublicDemoStrategyPolicy.redesign.take(4))
        for (final variant in _rateVariants.skip(1))
          base.withNegotiation(rate: variant.rate, renewal: variant.renewal),
    if (withoutOneOnOne)
      for (final base in PublicDemoStrategyPolicy.redesign)
        if (base.useOneOnOne) base.withOneOnOne(false),
    if (withRep)
      for (final base in PublicDemoStrategyPolicy.redesign.take(4))
        for (final month in PublicDemoStrategyPolicy.salesRepHireMonths)
          base.withSalesRep(month),
  ];
  final rules = [
    (events: true, reputation: true),
    if (stage4) (events: false, reputation: false),
  ];
  final summaries = await Future.wait([
    for (final rule in rules)
      for (final policy in policies)
        Isolate.run(
          () => PublicDemoStage4Rules.withRules(
            events: rule.events,
            reputation: rule.reputation,
            body: () => _summarize(
              policy,
              seedCount,
              seedOffset,
              suffix: rule.events ? '' : '［イベント・評判なし］',
            ),
          ),
        ),
  ]);
  for (final line in summaries) {
    print(line);
  }
  if (withPartner) {
    final shares = await Future.wait([
      for (final playMode in [null, PublicDemoPlayMode.fixedYears(2)])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () => _partnerBestShare(
              base,
              seedCount,
              seedOffset,
              playMode: playMode,
            ),
          ),
    ]);
    print('');
    print('=== BP人材: シードごとに一番よかった出し方（企業価値、未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
  }
  if (withRate) {
    final shares = await Future.wait([
      for (final playMode in [null, PublicDemoPlayMode.fixedYears(2)])
        for (final base in PublicDemoStrategyPolicy.redesign.take(4))
          Isolate.run(
            () =>
                _rateBestShare(base, seedCount, seedOffset, playMode: playMode),
          ),
    ]);
    print('');
    print('=== 単価交渉: シードごとに一番よかった交渉の仕方（企業価値、未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
  }
  if (withReturnDay) {
    final shares = await Future.wait([
      for (final base in PublicDemoStrategyPolicy.redesign.take(4))
        Isolate.run(() => _returnDayBestShare(base, seedCount, seedOffset)),
    ]);
    print('');
    print('=== 帰社日: シードごとに一番よかった方針（企業価値、未完走=0） ===');
    for (final line in shares) {
      print(line);
    }
  }
}

/// 社員紹介の紹介手当（2026-12-27）: [base] を回し、紹介・入社・支払い・
/// 不支給の回数と、支払額、最後の企業価値（未完走=0）を数える.
String _referralReport(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  var runsMet = 0;
  var runsHired = 0;
  var met = 0;
  var hired = 0;
  var first = 0;
  var second = 0;
  var forfeited = 0;
  var paid = 0;
  var finished = 0;
  var values = 0;
  for (var i = 0; i < count; i++) {
    final a = PublicDemoStrategyBot.run(
      offset + i,
      base,
      playMode: playMode,
    ).finalAggregate;
    final m = a.state.management;
    final terminal = a.state.financialStatus.isTerminal;
    if (!terminal) finished++;
    values += terminal ? 0 : a.enterpriseValue.value;
    paid += m.referralCosts.values.fold(0, (sum, v) => sum + v);
    if (m.referrals.isNotEmpty) runsMet++;
    met += m.referrals.length;
    var any = false;
    for (final r in m.referrals) {
      final joined = m.joinMonths[r.applicantId];
      if (joined == null) continue;
      any = true;
      hired++;
      bool paidIn(int month, String tail) => m.events.any(
        (e) =>
            e.kind == PublicDemoManagementEventKind.referralAllowance &&
            e.month == month &&
            e.text.endsWith(tail),
      );
      final name = a.workflow.engineers
          .where((x) => x.id == r.applicantId)
          .firstOrNull
          ?.name;
      final due = joined + PublicDemoReferralAllowance.secondPaymentAfterMonths;
      if (paidIn(joined, 'の入社）')) first++;
      if (paidIn(due, '入社6か月）')) {
        second++;
      } else if (due <= a.state.month &&
          !terminal &&
          (name == null ||
              !a.workflow.engineers.any((x) => x.id == r.referrerId))) {
        forfeited++;
      }
    }
    if (any) runsHired++;
  }
  String pct(int n) => '${(n / count * 100).toStringAsFixed(1)}%';
  return '${base.name}［${playMode.label}］: '
      '紹介で会う ${pct(runsMet)}（計$met人） / 入社 ${pct(runsHired)}（計$hired人） / '
      '1回目 $first / 2回目 $second / 2回目なし(退職) $forfeited / '
      '手当の平均 ${(paid / count / 10000).toStringAsFixed(1)}万/回 / '
      '完走 ${pct(finished)} / 平均企業価値 ${(values / count / 10000).round()}万';
}

/// 私生活エピソード（2026-12-20）: [base] を答え方それぞれで回し、シードごとに
/// 最後の企業価値（未完走=0）が一番高かった答え方を数える（同じ値は「同点」）.
String _lifeBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final wins = <String, int>{};
  final sums = <PublicDemoLifeStyle, int>{};
  final departures = <PublicDemoLifeStyle, int>{};
  var episodes = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoLifeStyle, int>{};
    for (final style in PublicDemoLifeStyle.values) {
      final r = PublicDemoLifeStyle.using(
        style,
        () => PublicDemoStrategyBot.run(offset + i, base, playMode: playMode),
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      values[style] = terminal ? 0 : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      final m = aggregate.state.management;
      departures[style] = (departures[style] ?? 0) + m.departures.length;
      if (style == PublicDemoLifeStyle.smart) {
        episodes += m.events
            .where((e) => e.kind == PublicDemoManagementEventKind.journey)
            .length;
      }
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}［${playMode.label}］: '
      '${[for (final s in PublicDemoLifeStyle.values) '${s.label} ${pct(wins[s.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}\n'
      '  平均企業価値: ${[for (final s in PublicDemoLifeStyle.values) '${s.label} ${((sums[s] ?? 0) / count / 10000).round()}万'].join(' / ')}'
      ' ／ 退職/回: ${[for (final s in PublicDemoLifeStyle.values) '${s.label} ${((departures[s] ?? 0) / count).toStringAsFixed(2)}'].join(' / ')}'
      ' ／ 出来事記録/回(状況を見て): ${(episodes / count).toStringAsFixed(1)}';
}

/// 営業の複数採用（2026-12-20）: [base] に営業を5月から採る方針を足し、採り方
/// （誰でも1人／見極めて1人／見極めて2人／誰でも3人／採らない）ごとに回して、
/// シードごとに最後の企業価値（破産=0）が一番高かった採り方を数える.
String _salesBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final wins = <String, int>{};
  final sums = <PublicDemoSalesStyle, int>{};
  final staff = <PublicDemoSalesStyle, int>{};
  final policy = base.withSalesRep(5);
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoSalesStyle, int>{};
    for (final style in PublicDemoSalesStyle.values) {
      final r = PublicDemoSalesStyle.using(
        style,
        () => PublicDemoStrategyBot.run(offset + i, policy, playMode: playMode),
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      values[style] = terminal ? 0 : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      staff[style] =
          (staff[style] ?? 0) + aggregate.state.management.salesStaffCount;
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}［${playMode.label}］: '
      '${[for (final s in PublicDemoSalesStyle.values) '${s.label} ${pct(wins[s.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}\n'
      '  平均企業価値: ${[for (final s in PublicDemoSalesStyle.values) '${s.label} ${((sums[s] ?? 0) / count / 10000).round()}万'].join(' / ')}'
      ' ／ 営業の人数: ${[for (final s in PublicDemoSalesStyle.values) '${s.label} ${((staff[s] ?? 0) / count).toStringAsFixed(2)}'].join(' / ')}';
}

/// 客先担当者（2026-12-20）: [base] を接待の仕方それぞれで回し、シードごとに
/// 最後の企業価値（破産=0）が一番高かった仕方を数える（同じ値は「同点」）.
String _contactBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final wins = <String, int>{};
  final sums = <PublicDemoContactStyle, int>{};
  var transfers = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoContactStyle, int>{};
    for (final style in PublicDemoContactStyle.values) {
      final r = PublicDemoContactStyle.using(
        style,
        () => PublicDemoStrategyBot.run(offset + i, base, playMode: playMode),
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      values[style] = terminal ? 0 : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (style == PublicDemoContactStyle.smart) {
        transfers += aggregate.state.management.events
            .where((e) => e.text.contains('が異動'))
            .length;
      }
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}［${playMode.label}］: '
      '${[for (final s in PublicDemoContactStyle.values) '${s.label} ${pct(wins[s.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}\n'
      '  平均企業価値: ${[for (final s in PublicDemoContactStyle.values) '${s.label} ${((sums[s] ?? 0) / count / 10000).round()}万'].join(' / ')}'
      ' ／ 担当者の異動/回: ${(transfers / count).toStringAsFixed(2)}';
}

/// 福利厚生パッケージ（2026-12-18）: [base] を2年目からの段階それぞれで
/// 回し、シードごとに最後の企業価値（破産=0）が一番高かった段階を数える
/// （同じ値は「同点」）.
String _welfareBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final wins = <String, int>{};
  final sums = <PublicDemoWelfarePackage, int>{};
  final bankrupt = <PublicDemoWelfarePackage, int>{};
  final departures = <PublicDemoWelfarePackage, int>{};
  final warnings = <PublicDemoWelfarePackage, int>{};
  final hires = <PublicDemoWelfarePackage, int>{};
  var generousBeatsBasic = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoWelfarePackage, int>{};
    for (final package in PublicDemoWelfarePackage.values) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withWelfare(package),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      values[package] = terminal ? 0 : aggregate.enterpriseValue.value;
      sums[package] = (sums[package] ?? 0) + values[package]!;
      if (terminal) bankrupt[package] = (bankrupt[package] ?? 0) + 1;
      final m = aggregate.state.management;
      departures[package] = (departures[package] ?? 0) + m.departures.length;
      warnings[package] =
          (warnings[package] ?? 0) +
          m.events
              .where(
                (e) => e.kind == PublicDemoManagementEventKind.departureWarning,
              )
              .length;
      hires[package] =
          (hires[package] ?? 0) +
          aggregate.workflow.applicants.where((a) => a.hasJoined).length;
    }
    if (values[PublicDemoWelfarePackage.generous]! >
        values[PublicDemoWelfarePackage.basic]!) {
      generousBeatsBasic++;
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  String avg(int a) => (a / count).toStringAsFixed(2);
  const all = PublicDemoWelfarePackage.values;
  return '${base.name}［${playMode.label}］: '
      '${[for (final p in all) '${p.label} ${pct(wins[p.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}'
      '（手厚い＞基本 ${pct(generousBeatsBasic)}）\n'
      '  平均企業価値: ${[for (final p in all) '${p.label} ${((sums[p] ?? 0) / count / 10000).round()}万'].join(' / ')}\n'
      '  破産: ${[for (final p in all) '${p.label} ${pct(bankrupt[p] ?? 0)}'].join(' / ')}'
      ' ／ 退職予兆/回: ${[for (final p in all) '${p.label} ${avg(warnings[p] ?? 0)}'].join(' / ')}'
      ' ／ 退職/回: ${[for (final p in all) '${p.label} ${avg(departures[p] ?? 0)}'].join(' / ')}'
      ' ／ 入社/回: ${[for (final p in all) '${p.label} ${avg(hires[p] ?? 0)}'].join(' / ')}';
}

/// 評判の回復手段（2026-12-21）: [base] を回復の仕方それぞれ（回復なし・福利厚生
/// 「手厚い」だけ・賞与を常に増額だけ・認証だけ・常に全部）で回し、シードごとに
/// 最後の企業価値（破産=0）が一番高かった仕方を数える（同じ値は「同点」）.
String _reputationBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final styles = <String, PublicDemoStrategyPolicy>{
    '回復なし': base
        .withWelfare(PublicDemoWelfarePackage.basic)
        .withPrivacy(PublicDemoPrivacyStyle.none)
        .withBonus(PublicDemoBonusStyle.skip),
    '福利厚生だけ': base
        .withWelfare(PublicDemoWelfarePackage.generous)
        .withPrivacy(PublicDemoPrivacyStyle.none)
        .withBonus(PublicDemoBonusStyle.skip),
    '賞与増額だけ': base
        .withWelfare(PublicDemoWelfarePackage.basic)
        .withPrivacy(PublicDemoPrivacyStyle.none)
        .withBonus(PublicDemoBonusStyle.allRaise),
    '認証だけ': base
        .withWelfare(PublicDemoWelfarePackage.basic)
        .withPrivacy(PublicDemoPrivacyStyle.withIsms)
        .withBonus(PublicDemoBonusStyle.skip),
    '常に全部': base
        .withWelfare(PublicDemoWelfarePackage.generous)
        .withPrivacy(PublicDemoPrivacyStyle.withIsms)
        .withBonus(PublicDemoBonusStyle.allRaise),
  };
  final wins = <String, int>{};
  final sums = <String, int>{};
  final bankrupt = <String, int>{};
  final repSum = <String, int>{};
  final repLow = <String, int>{};
  var allBeatsNone = 0;
  var allBest = 0;
  for (var i = 0; i < count; i++) {
    final values = <String, int>{};
    for (final entry in styles.entries) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        entry.value,
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      values[entry.key] = terminal ? 0 : aggregate.enterpriseValue.value;
      sums[entry.key] = (sums[entry.key] ?? 0) + values[entry.key]!;
      if (terminal) bankrupt[entry.key] = (bankrupt[entry.key] ?? 0) + 1;
      final rep = aggregate.management.reputation;
      repSum[entry.key] = (repSum[entry.key] ?? 0) + rep;
      if (rep <= 20) repLow[entry.key] = (repLow[entry.key] ?? 0) + 1;
    }
    if (values['常に全部']! > values['回復なし']!) allBeatsNone++;
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    if (best.length == 1 && best.single == '常に全部') allBest++;
    final key = best.length == 1 ? best.single : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  final names = styles.keys.toList();
  return '${base.name}［${playMode.label}］: '
      '${[for (final n in names) '$n ${pct(wins[n] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}'
      '（常に全部＞回復なし ${pct(allBeatsNone)}／常に全部が単独最良 ${pct(allBest)}）\n'
      '  平均企業価値: ${[for (final n in names) '$n ${((sums[n] ?? 0) / count / 10000).round()}万'].join(' / ')}\n'
      '  破産: ${[for (final n in names) '$n ${pct(bankrupt[n] ?? 0)}'].join(' / ')}'
      ' ／ 最後の評判の平均: ${[for (final n in names) '$n ${((repSum[n] ?? 0) / count).toStringAsFixed(1)}'].join(' / ')}'
      ' ／ 最後の評判が20以下: ${[for (final n in names) '$n ${pct(repLow[n] ?? 0)}'].join(' / ')}';
}

/// 組織編成（2026-12-20）: [base] を組織の作り方それぞれ（組織なし・慎重・
/// 雑・手厚い）で回し、シードごとに最後の企業価値（破産・未完走=0）が
/// 一番高かった作り方を数える（同じ値は「同点」）.
String _orgBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  const styles = PublicDemoOrgStyle.values;
  final wins = <String, int>{};
  final sums = <PublicDemoOrgStyle, int>{};
  final bankrupt = <PublicDemoOrgStyle, int>{};
  final done = <PublicDemoOrgStyle, int>{};
  final departures = <PublicDemoOrgStyle, int>{};
  final warnings = <PublicDemoOrgStyle, int>{};
  final leaves = <PublicDemoOrgStyle, int>{};
  final opened = <PublicDemoOrgStyle, int>{};
  final good = <PublicDemoOrgStyle, int>{};
  final bad = <PublicDemoOrgStyle, int>{};
  final avgSat = <PublicDemoOrgStyle, double>{};
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoOrgStyle, int>{};
    for (final style in styles) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withOrg(style),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final completed = aggregate.state.fiscalYearCompleted;
      values[style] = terminal || !completed
          ? 0
          : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (terminal) bankrupt[style] = (bankrupt[style] ?? 0) + 1;
      if (completed && !terminal) done[style] = (done[style] ?? 0) + 1;
      final m = aggregate.state.management;
      departures[style] = (departures[style] ?? 0) + m.departures.length;
      warnings[style] =
          (warnings[style] ?? 0) +
          m.events
              .where(
                (e) => e.kind == PublicDemoManagementEventKind.departureWarning,
              )
              .length;
      leaves[style] =
          (leaves[style] ?? 0) +
          m.events
              .where(
                (e) =>
                    e.kind == PublicDemoManagementEventKind.organization &&
                    e.text.contains('休職した'),
              )
              .length;
      if (m.journey.organization.groups.isNotEmpty) {
        opened[style] = (opened[style] ?? 0) + 1;
      }
      for (final s in aggregate.orgStatuses) {
        if (s.state == PublicDemoOrgState.good) {
          good[style] = (good[style] ?? 0) + 1;
        }
        if (s.state == PublicDemoOrgState.bad) {
          bad[style] = (bad[style] ?? 0) + 1;
        }
      }
      avgSat[style] =
          (avgSat[style] ?? 0) +
          PublicDemoSatisfaction.averageOf(aggregate.satisfactionByEngineerId);
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  String avg(num a) => (a / count).toStringAsFixed(2);
  String row(String Function(PublicDemoOrgStyle) f) =>
      [for (final p in styles) '${p.label} ${f(p)}'].join(' / ');
  return '${base.name}［${playMode.label}］: '
      '${row((p) => pct(wins[p.label] ?? 0))} / 同点 ${pct(wins['同点'] ?? 0)}\n'
      '  平均企業価値: ${row((p) => '${((sums[p] ?? 0) / count / 10000).round()}万')}\n'
      '  完走: ${row((p) => pct(done[p] ?? 0))} ／ 破産: ${row((p) => pct(bankrupt[p] ?? 0))}\n'
      '  組織を作った: ${row((p) => pct(opened[p] ?? 0))} ／ 終了時 好調/回: ${row((p) => avg(good[p] ?? 0))} 不調/回: ${row((p) => avg(bad[p] ?? 0))}\n'
      '  退職予兆/回: ${row((p) => avg(warnings[p] ?? 0))} ／ 退職/回: ${row((p) => avg(departures[p] ?? 0))} ／ 休職/回: ${row((p) => avg(leaves[p] ?? 0))} ／ 平均満足度: ${row((p) => ((avgSat[p] ?? 0) / count).toStringAsFixed(1))}';
}

/// 入社時の年収スライダー（2026-12-21）: [base] を提示年収の方針それぞれ
/// （希望どおり・常に最安・常に高め）で回し、シードごとに最後の企業価値
/// （破産・未完走=0）が一番高かった方針を数える（同じ値は「同点」）.
String _offerBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  const styles = PublicDemoOfferStyle.values;
  final wins = <String, int>{};
  final sums = <PublicDemoOfferStyle, int>{};
  final bankrupt = <PublicDemoOfferStyle, int>{};
  final done = <PublicDemoOfferStyle, int>{};
  final departures = <PublicDemoOfferStyle, int>{};
  final warnings = <PublicDemoOfferStyle, int>{};
  final hires = <PublicDemoOfferStyle, int>{};
  final avgSat = <PublicDemoOfferStyle, double>{};
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoOfferStyle, int>{};
    for (final style in styles) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withOffer(style),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final completed = aggregate.state.fiscalYearCompleted;
      values[style] = terminal || !completed
          ? 0
          : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (terminal) bankrupt[style] = (bankrupt[style] ?? 0) + 1;
      if (completed && !terminal) done[style] = (done[style] ?? 0) + 1;
      final m = aggregate.state.management;
      departures[style] = (departures[style] ?? 0) + m.departures.length;
      warnings[style] =
          (warnings[style] ?? 0) +
          m.events
              .where(
                (e) => e.kind == PublicDemoManagementEventKind.departureWarning,
              )
              .length;
      hires[style] =
          (hires[style] ?? 0) + aggregate.workflow.joinedApplicants.length;
      avgSat[style] =
          (avgSat[style] ?? 0) +
          PublicDemoSatisfaction.averageOf(aggregate.satisfactionByEngineerId);
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  String avg(num a) => (a / count).toStringAsFixed(2);
  String row(String Function(PublicDemoOfferStyle) f) =>
      [for (final p in styles) '${p.label} ${f(p)}'].join(' / ');
  return '${base.name}［${playMode.label}］: '
      '${row((p) => pct(wins[p.label] ?? 0))} / 同点 ${pct(wins['同点'] ?? 0)}\n'
      '  平均企業価値: ${row((p) => '${((sums[p] ?? 0) / count / 10000).round()}万')}\n'
      '  完走: ${row((p) => pct(done[p] ?? 0))} ／ 破産: ${row((p) => pct(bankrupt[p] ?? 0))}\n'
      '  入社人数/回: ${row((p) => avg(hires[p] ?? 0))} ／ 退職予兆/回: ${row((p) => avg(warnings[p] ?? 0))} ／ 退職/回: ${row((p) => avg(departures[p] ?? 0))} ／ 平均満足度: ${row((p) => ((avgSat[p] ?? 0) / count).toStringAsFixed(1))}';
}

/// 賞与の査定（2026-12-21）: [base] を賞与の付け方それぞれ（常に増額・常に
/// 標準・常に不支給・活躍した人だけ増額）で回し、シードごとに最後の企業価値
/// （破産・未完走=0）が一番高かった付け方を数える（同じ値は「同点」）.
String _bonusBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final styles = [
    for (final style in PublicDemoBonusStyle.values)
      if (style != PublicDemoBonusStyle.skip) style,
  ];
  final wins = <String, int>{};
  final sums = <PublicDemoBonusStyle, int>{};
  final bankrupt = <PublicDemoBonusStyle, int>{};
  final done = <PublicDemoBonusStyle, int>{};
  final departures = <PublicDemoBonusStyle, int>{};
  final warnings = <PublicDemoBonusStyle, int>{};
  final reputation = <PublicDemoBonusStyle, int>{};
  final avgSat = <PublicDemoBonusStyle, double>{};
  var meritBeatsStandard = 0;
  var meritBeatsRaise = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoBonusStyle, int>{};
    for (final style in styles) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withBonus(style),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final completed = aggregate.state.fiscalYearCompleted;
      values[style] = terminal || !completed
          ? 0
          : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (terminal) bankrupt[style] = (bankrupt[style] ?? 0) + 1;
      if (completed && !terminal) done[style] = (done[style] ?? 0) + 1;
      final m = aggregate.state.management;
      departures[style] = (departures[style] ?? 0) + m.departures.length;
      warnings[style] =
          (warnings[style] ?? 0) +
          m.events
              .where(
                (e) => e.kind == PublicDemoManagementEventKind.departureWarning,
              )
              .length;
      reputation[style] = (reputation[style] ?? 0) + m.reputation;
      avgSat[style] =
          (avgSat[style] ?? 0) +
          PublicDemoSatisfaction.averageOf(aggregate.satisfactionByEngineerId);
    }
    if (values[PublicDemoBonusStyle.merit]! >
        values[PublicDemoBonusStyle.allStandard]!) {
      meritBeatsStandard++;
    }
    if (values[PublicDemoBonusStyle.merit]! >
        values[PublicDemoBonusStyle.allRaise]!) {
      meritBeatsRaise++;
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  String avg(num a) => (a / count).toStringAsFixed(2);
  String row(String Function(PublicDemoBonusStyle) f) =>
      [for (final p in styles) '${p.label} ${f(p)}'].join(' / ');
  return '${base.name}［${playMode.label}］: '
      '${row((p) => pct(wins[p.label] ?? 0))} / 同点 ${pct(wins['同点'] ?? 0)}'
      '（査定＞全員標準 ${pct(meritBeatsStandard)}・査定＞全員増額 ${pct(meritBeatsRaise)}）\n'
      '  平均企業価値: ${row((p) => '${((sums[p] ?? 0) / count / 10000).round()}万')}\n'
      '  完走: ${row((p) => pct(done[p] ?? 0))} ／ 破産: ${row((p) => pct(bankrupt[p] ?? 0))}\n'
      '  退職予兆/回: ${row((p) => avg(warnings[p] ?? 0))} ／ 退職/回: ${row((p) => avg(departures[p] ?? 0))} ／ 平均満足度: ${row((p) => ((avgSat[p] ?? 0) / count).toStringAsFixed(1))} ／ 評判: ${row((p) => ((reputation[p] ?? 0) / count).toStringAsFixed(1))}';
}

/// 自社開発（2026-12-21）: [base] を自社開発の方針それぞれ（やらない・いつも
/// 業務ツール・いつもスマホアプリ・いつもAI・見極める）で回し、シードごとに最後の
/// 企業価値（破産・未完走=0）が一番高かった方針を数える（同じ値は「同点」）.
String _inHouseBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final styles = PublicDemoInHouseStyle.values;
  final wins = <String, int>{};
  final sums = <PublicDemoInHouseStyle, int>{};
  final bankrupt = <PublicDemoInHouseStyle, int>{};
  final done = <PublicDemoInHouseStyle, int>{};
  final started = <PublicDemoInHouseStyle, int>{};
  final hits = <PublicDemoInHouseStyle, int>{};
  final modests = <PublicDemoInHouseStyle, int>{};
  final flops = <PublicDemoInHouseStyle, int>{};
  final withdrawn = <PublicDemoInHouseStyle, int>{};
  final departures = <PublicDemoInHouseStyle, int>{};
  var judgedBeatsSkip = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoInHouseStyle, int>{};
    for (final style in styles) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withInHouse(style),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final completed = aggregate.state.fiscalYearCompleted;
      values[style] = terminal || !completed
          ? 0
          : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (terminal) bankrupt[style] = (bankrupt[style] ?? 0) + 1;
      if (completed && !terminal) done[style] = (done[style] ?? 0) + 1;
      final m = aggregate.state.management;
      departures[style] = (departures[style] ?? 0) + m.departures.length;
      for (final p in m.inHouse.projects) {
        started[style] = (started[style] ?? 0) + 1;
        if (p.isWithdrawn) {
          withdrawn[style] = (withdrawn[style] ?? 0) + 1;
        } else if (p.outcome == PublicDemoInHouseOutcome.hit) {
          hits[style] = (hits[style] ?? 0) + 1;
        } else if (p.outcome == PublicDemoInHouseOutcome.modest) {
          modests[style] = (modests[style] ?? 0) + 1;
        } else {
          flops[style] = (flops[style] ?? 0) + 1;
        }
      }
    }
    if (values[PublicDemoInHouseStyle.judged]! >
        values[PublicDemoInHouseStyle.skip]!) {
      judgedBeatsSkip++;
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  String avg(num a) => (a / count).toStringAsFixed(2);
  String row(String Function(PublicDemoInHouseStyle) f) =>
      [for (final p in styles) '${p.label} ${f(p)}'].join(' / ');
  return '${base.name}［${playMode.label}］: '
      '${row((p) => pct(wins[p.label] ?? 0))} / 同点 ${pct(wins['同点'] ?? 0)}'
      '（見極める＞やらない ${pct(judgedBeatsSkip)}）\n'
      '  平均企業価値: ${row((p) => '${((sums[p] ?? 0) / count / 10000).round()}万')}\n'
      '  完走: ${row((p) => pct(done[p] ?? 0))} ／ 破産: ${row((p) => pct(bankrupt[p] ?? 0))}\n'
      '  開発/回: ${row((p) => avg(started[p] ?? 0))} ／ 大ヒット/回: ${row((p) => avg(hits[p] ?? 0))} ／ そこそこ/回: ${row((p) => avg(modests[p] ?? 0))} ／ 不発/回: ${row((p) => avg(flops[p] ?? 0))} ／ 撤退/回: ${row((p) => avg(withdrawn[p] ?? 0))} ／ 退職/回: ${row((p) => avg(departures[p] ?? 0))}';
}

/// ひよりの成長（2026-12-20）: [base] を進路それぞれ（選ばない・総務・営業・
/// マネージャー）で回し、シードごとに最後の企業価値（破産・未完走=0）が
/// 一番高かった進路を数える（同じ値は「同点」）.
String _hiyoriBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final paths = <PublicDemoHiyoriPath?>[null, ...PublicDemoHiyoriPath.values];
  String labelOf(PublicDemoHiyoriPath? p) => p?.shortLabel ?? '選ばない';
  final wins = <String, int>{};
  final sums = <PublicDemoHiyoriPath?, int>{};
  final bankrupt = <PublicDemoHiyoriPath?, int>{};
  final done = <PublicDemoHiyoriPath?, int>{};
  final departures = <PublicDemoHiyoriPath?, int>{};
  final warnings = <PublicDemoHiyoriPath?, int>{};
  final stages = <PublicDemoHiyoriPath?, int>{};
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoHiyoriPath?, int>{};
    for (final path in paths) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withHiyori(path),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final completed = aggregate.state.fiscalYearCompleted;
      values[path] = terminal || !completed
          ? 0
          : aggregate.enterpriseValue.value;
      sums[path] = (sums[path] ?? 0) + values[path]!;
      if (terminal) bankrupt[path] = (bankrupt[path] ?? 0) + 1;
      if (completed && !terminal) done[path] = (done[path] ?? 0) + 1;
      final m = aggregate.state.management;
      departures[path] = (departures[path] ?? 0) + m.departures.length;
      warnings[path] =
          (warnings[path] ?? 0) +
          m.events
              .where(
                (e) => e.kind == PublicDemoManagementEventKind.departureWarning,
              )
              .length;
      stages[path] =
          (stages[path] ?? 0) +
          aggregate.hiyori.stageIn(aggregate.state.month + 1);
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? labelOf(best.single) : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  String avg(int a) => (a / count).toStringAsFixed(2);
  String row(String Function(PublicDemoHiyoriPath?) f) =>
      [for (final p in paths) '${labelOf(p)} ${f(p)}'].join(' / ');
  return '${base.name}［${playMode.label}］: '
      '${row((p) => pct(wins[labelOf(p)] ?? 0))} / 同点 ${pct(wins['同点'] ?? 0)}\n'
      '  平均企業価値: ${row((p) => '${((sums[p] ?? 0) / count / 10000).round()}万')}\n'
      '  完走: ${row((p) => pct(done[p] ?? 0))} ／ 破産: ${row((p) => pct(bankrupt[p] ?? 0))}\n'
      '  退職予兆/回: ${row((p) => avg(warnings[p] ?? 0))} ／ 退職/回: ${row((p) => avg(departures[p] ?? 0))}'
      ' ／ 終了時の段階: ${row((p) => avg(stages[p] ?? 0))}';
}

/// 業界ニュース（2026-12-20）: [base] を悪いニュースへの対応の仕方それぞれで回し、
/// シードごとに最後の企業価値（破産・未完走=0）が一番高かった仕方を数える
/// （同じ値は「同点」）.
String _newsStyleBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final wins = <String, int>{};
  final sums = <PublicDemoNewsStyle, int>{};
  final bankrupt = <PublicDemoNewsStyle, int>{};
  final responses = <PublicDemoNewsStyle, int>{};
  var badNews = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoNewsStyle, int>{};
    for (final style in PublicDemoNewsStyle.values) {
      final r = PublicDemoNewsStyle.using(
        style,
        () => PublicDemoStrategyBot.run(offset + i, base, playMode: playMode),
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final done = aggregate.state.fiscalYearCompleted || terminal;
      values[style] = terminal || !done ? 0 : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (terminal) bankrupt[style] = (bankrupt[style] ?? 0) + 1;
      responses[style] =
          (responses[style] ?? 0) +
          aggregate.state.management.industryNews.responded.length;
      if (style == PublicDemoNewsStyle.never) {
        final last = aggregate.state.month;
        badNews += [
          for (var m = PublicDemoIndustryNews.firstMonth; m <= last; m++)
            if (PublicDemoIndustryNews.startingIn(offset + i, m)!.kind.isBad) m,
        ].length;
      }
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  final styles = PublicDemoNewsStyle.values;
  return '${base.name}［${playMode.label}］対応の仕方: '
      '${[for (final s in styles) '${s.label} ${pct(wins[s.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}\n'
      '  平均企業価値: ${[for (final s in styles) '${s.label} ${((sums[s] ?? 0) / count / 10000).round()}万'].join(' / ')}\n'
      '  破産: ${[for (final s in styles) '${s.label} ${pct(bankrupt[s] ?? 0)}'].join(' / ')}'
      ' ／ 対応回数/回: ${[for (final s in styles) '${s.label} ${((responses[s] ?? 0) / count).toStringAsFixed(2)}'].join(' / ')}'
      ' ／ 悪いニュース/回: ${(badNews / count).toStringAsFixed(1)}';
}

/// 業界ニュース（2026-12-20）: [base] を分野の狙いそれぞれで回し（null＝市況を
/// 見る）、シードごとに最後の企業価値（破産・未完走=0）が一番高かった狙いを数える.
String _fieldBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  const foci = <Industry?>[
    null,
    Industry.finance,
    Industry.manufacturing,
    Industry.logistics,
    Industry.telecom,
    Industry.ecommerce,
    Industry.healthcare,
  ];
  String label(Industry? f) =>
      f == null ? '市況を見る' : PublicDemoCompanyCatalog.fieldLabel(f);
  final wins = <String, int>{};
  final sums = <Industry?, int>{};
  for (var i = 0; i < count; i++) {
    final values = <Industry?, int>{};
    for (final focus in foci) {
      final r = PublicDemoFieldFocus.using(
        focus,
        () => PublicDemoStrategyBot.run(offset + i, base, playMode: playMode),
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final done = aggregate.state.fiscalYearCompleted || terminal;
      values[focus] = terminal || !done ? 0 : aggregate.enterpriseValue.value;
      sums[focus] = (sums[focus] ?? 0) + values[focus]!;
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? label(best.single) : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}［${playMode.label}］分野の狙い: '
      '${[for (final f in foci) '${label(f)} ${pct(wins[label(f)] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}\n'
      '  平均企業価値: ${[for (final f in foci) '${label(f)} ${((sums[f] ?? 0) / count / 10000).round()}万'].join(' / ')}';
}

/// 市場の常駐化（2026-12-24）: [base] を勤務形態の選び方それぞれで回し、
/// シードごとに最後の企業価値（破産・未完走=0）が一番高かった選び方を数える.
String _workStyleBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  const choices = <PublicDemoWorkStyleChoice?>[
    null,
    ...PublicDemoWorkStyleChoice.values,
  ];
  String label(PublicDemoWorkStyleChoice? c) => c?.label ?? '見込み×単価';
  final wins = <String, int>{};
  final sums = <String, int>{};
  final bankrupt = <String, int>{};
  final departures = <String, int>{};
  var onsiteBeatsRemote = 0;
  var remoteBeatsOnsite = 0;
  for (var i = 0; i < count; i++) {
    final values = <String, int>{};
    for (final choice in choices) {
      final r = PublicDemoWorkStyleFocus.using(
        choice,
        () => PublicDemoStrategyBot.run(offset + i, base, playMode: playMode),
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final done = aggregate.state.fiscalYearCompleted || terminal;
      final key = label(choice);
      values[key] = terminal || !done ? 0 : aggregate.enterpriseValue.value;
      sums[key] = (sums[key] ?? 0) + values[key]!;
      if (terminal) bankrupt[key] = (bankrupt[key] ?? 0) + 1;
      departures[key] =
          (departures[key] ?? 0) + aggregate.state.management.departures.length;
    }
    final onsite = values[PublicDemoWorkStyleChoice.onsite.label]!;
    final remote = values[PublicDemoWorkStyleChoice.remote.label]!;
    if (onsite > remote) onsiteBeatsRemote++;
    if (remote > onsite) remoteBeatsOnsite++;
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  final keys = [for (final c in choices) label(c)];
  return '${base.name}［${playMode.label}］一番よかった: '
      '${[for (final k in keys) '$k ${pct(wins[k] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}\n'
      '  平均企業価値: ${[for (final k in keys) '$k ${((sums[k] ?? 0) / count / 10000).round()}万'].join(' / ')}\n'
      '  破産: ${[for (final k in keys) '$k ${bankrupt[k] ?? 0}'].join(' / ')}'
      ' ｜ 退職(1回あたり): ${[for (final k in keys) '$k ${((departures[k] ?? 0) / count).toStringAsFixed(2)}'].join(' / ')}\n'
      '  常駐中心＞リモート中心 ${pct(onsiteBeatsRemote)} / リモート中心＞常駐中心 ${pct(remoteBeatsOnsite)}';
}

/// 社員旅行（2026-12-20）: [base] を旅行の方針それぞれで回し、シードごとに最後の
/// 企業価値（破産・未完走=0）が一番高かった方針を数える（同じ値は「同点」）.
String _tripBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  const styles = PublicDemoTripStyle.values;
  final wins = <String, int>{};
  final sums = <PublicDemoTripStyle, int>{};
  final bankrupt = <PublicDemoTripStyle, int>{};
  final departures = <PublicDemoTripStyle, int>{};
  final held = <PublicDemoTripStyle, int>{};
  var skipBeatsAlways = 0;
  var alwaysBeatsSkip = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoTripStyle, int>{};
    for (final style in styles) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withTrip(style),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final done = aggregate.state.fiscalYearCompleted || terminal;
      values[style] = terminal || !done ? 0 : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (terminal) bankrupt[style] = (bankrupt[style] ?? 0) + 1;
      departures[style] =
          (departures[style] ?? 0) +
          aggregate.state.management.departures.length;
      final m = aggregate.state.management;
      held[style] =
          (held[style] ?? 0) +
          [
            for (final e in m.randomEvents.values)
              if (e.kind == PublicDemoRandomEventKind.companyTrip &&
                  m.randomEventChoiceFor(e.month) != null &&
                  m.randomEventChoiceFor(e.month) != 'skip')
                e,
          ].length;
    }
    final skip = values[PublicDemoTripStyle.skip]!;
    final bestAlways = [
      values[PublicDemoTripStyle.near]!,
      values[PublicDemoTripStyle.onsen]!,
      values[PublicDemoTripStyle.far]!,
    ].reduce((a, b) => a > b ? a : b);
    if (skip > bestAlways) skipBeatsAlways++;
    if (bestAlways > skip) alwaysBeatsSkip++;
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}［${playMode.label}］: '
      '${[for (final s in styles) '${s.label} ${pct(wins[s.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}'
      '（旅行なし＞どれかの常時 ${pct(skipBeatsAlways)}・常時のどれか＞なし ${pct(alwaysBeatsSkip)}）\n'
      '  平均企業価値: ${[for (final s in styles) '${s.label} ${((sums[s] ?? 0) / count / 10000).round()}万'].join(' / ')}\n'
      '  破産: ${[for (final s in styles) '${s.label} ${pct(bankrupt[s] ?? 0)}'].join(' / ')}'
      ' ／ 退職の件数: ${[for (final s in styles) '${s.label} ${departures[s] ?? 0}'].join(' / ')}'
      ' ／ 旅行をやった回数: ${[for (final s in styles) '${s.label} ${held[s] ?? 0}'].join(' / ')}';
}

/// 外国籍エンジニア（2026-12-20）: [base] を採用方針それぞれで回し、シードごとに
/// 最後の企業価値（破産・未完走=0）が一番高かった方針を数える（同じ値は
/// 「同点」）。外国籍エンジニアの人数、帰国の退職、在留切れも数える.
String _foreignBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final styles = PublicDemoForeignStyle.values;
  final wins = <String, int>{};
  final sums = <PublicDemoForeignStyle, int>{};
  final bankrupt = <PublicDemoForeignStyle, int>{};
  final foreignHeads = <PublicDemoForeignStyle, int>{};
  final homeReturns = <PublicDemoForeignStyle, int>{};
  final lapses = <PublicDemoForeignStyle, int>{};
  var avoidBeatsOnly = 0;
  var onlyBeatsAvoid = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoForeignStyle, int>{};
    for (final style in styles) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withForeign(style),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final done = aggregate.state.fiscalYearCompleted || terminal;
      values[style] = terminal || !done ? 0 : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (terminal) bankrupt[style] = (bankrupt[style] ?? 0) + 1;
      foreignHeads[style] =
          (foreignHeads[style] ?? 0) +
          aggregate.state.engineerRuntimes
              .where((e) => e.language?.isForeign ?? false)
              .length;
      final m = aggregate.state.management;
      homeReturns[style] =
          (homeReturns[style] ?? 0) +
          m.events.where((e) => e.text.contains('母国へ帰国した')).length;
      lapses[style] =
          (lapses[style] ?? 0) +
          m.events.where((e) => e.text.contains('参画が止まった')).length;
    }
    final avoid = values[PublicDemoForeignStyle.avoid]!;
    final only = values[PublicDemoForeignStyle.only]!;
    if (avoid > only) avoidBeatsOnly++;
    if (only > avoid) onlyBeatsAvoid++;
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  String avg(int a) => (a / count).toStringAsFixed(2);
  String row(String Function(PublicDemoForeignStyle) f) =>
      [for (final s in styles) '${s.label} ${f(s)}'].join(' / ');
  return '${base.name}［${playMode.label}］: '
      '${row((s) => pct(wins[s.label] ?? 0))} / 同点 ${pct(wins['同点'] ?? 0)}'
      '（採らない＞だけ採る ${pct(avoidBeatsOnly)}・だけ採る＞採らない ${pct(onlyBeatsAvoid)}）\n'
      '  平均企業価値: ${row((s) => '${((sums[s] ?? 0) / count / 10000).round()}万')}\n'
      '  破産: ${row((s) => pct(bankrupt[s] ?? 0))} ／ 外国籍の人数/回: ${row((s) => avg(foreignHeads[s] ?? 0))}'
      ' ／ 帰国/回: ${row((s) => avg(homeReturns[s] ?? 0))} ／ 在留切れ/回: ${row((s) => avg(lapses[s] ?? 0))}';
}

/// 受託案件（2026-12-21）: [base] を受託の方針それぞれで回し、シードごとに
/// 最後の企業価値（破産・未完走=0）が一番高かった方針を数える（同じ値は
/// 「同点」）。受託なしを基準に、いつも受ける／選んで受ける／遅れへの対応を比べ、
/// 常に受ける・常に断るのどちらも最適にならないかを見る.
String _contractBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  const variants = <(String, PublicDemoContractStyle, PublicDemoContractDelayStyle)>[
    ('断る', PublicDemoContractStyle.none, PublicDemoContractDelayStyle.smart),
    ('いつも受ける・そのまま', PublicDemoContractStyle.always, PublicDemoContractDelayStyle.hold),
    ('いつも受ける・残業', PublicDemoContractStyle.always, PublicDemoContractDelayStyle.overtime),
    ('いつも受ける・状況', PublicDemoContractStyle.always, PublicDemoContractDelayStyle.smart),
    ('選んで受ける・状況', PublicDemoContractStyle.selective, PublicDemoContractDelayStyle.smart),
    ('選んで受ける・そのまま', PublicDemoContractStyle.selective, PublicDemoContractDelayStyle.hold),
  ];
  final wins = <String, int>{};
  final sums = <String, int>{};
  final bankrupt = <String, int>{};
  final accepted = <String, int>{};
  final delivered = <String, int>{};
  final failed = <String, int>{};
  var alwaysBeatsNone = 0;
  var noneBeatsAlways = 0;
  var selectiveBeatsNone = 0;
  var noneBeatsSelective = 0;
  for (var i = 0; i < count; i++) {
    final values = <String, int>{};
    for (final v in variants) {
      PublicDemoStrategyBot.contractStyle = v.$2;
      PublicDemoStrategyBot.contractDelayStyle = v.$3;
      final r = PublicDemoStrategyBot.run(offset + i, base, playMode: playMode);
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final done = aggregate.state.fiscalYearCompleted || terminal;
      values[v.$1] = terminal || !done ? 0 : aggregate.enterpriseValue.value;
      sums[v.$1] = (sums[v.$1] ?? 0) + values[v.$1]!;
      if (terminal) bankrupt[v.$1] = (bankrupt[v.$1] ?? 0) + 1;
      final work = aggregate.state.management.contractWork;
      accepted[v.$1] = (accepted[v.$1] ?? 0) + work.acceptedCount;
      delivered[v.$1] = (delivered[v.$1] ?? 0) + work.deliveredCount;
      failed[v.$1] = (failed[v.$1] ?? 0) + work.failedCount;
    }
    PublicDemoStrategyBot.contractStyle = PublicDemoContractStyle.none;
    PublicDemoStrategyBot.contractDelayStyle = PublicDemoContractDelayStyle.smart;
    final none = values['断る']!;
    final always = values['いつも受ける・状況']!;
    final selective = values['選んで受ける・状況']!;
    if (always > none) alwaysBeatsNone++;
    if (none > always) noneBeatsAlways++;
    if (selective > none) selectiveBeatsNone++;
    if (none > selective) noneBeatsSelective++;
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    // 全方針が同じ値（オファーが届かない・受けられない）は「差なし」.
    final allEqual = values.values.every((v) => v == values.values.first);
    final key = allEqual ? '差なし' : (best.length == 1 ? best.single : '同点');
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  final names = [for (final v in variants) v.$1];
  return '${base.name}［${playMode.label}］: '
      '${[for (final n in names) '$n ${pct(wins[n] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}', '差なし ${pct(wins['差なし'] ?? 0)}'].join(' / ')}\n'
      '  受ける(状況)＞断る ${pct(alwaysBeatsNone)}・断る＞受ける ${pct(noneBeatsAlways)}'
      ' ／ 選ぶ＞断る ${pct(selectiveBeatsNone)}・断る＞選ぶ ${pct(noneBeatsSelective)}\n'
      '  平均企業価値: ${[for (final n in names) '$n ${((sums[n] ?? 0) / count / 10000).round()}万'].join(' / ')}\n'
      '  破産: ${[for (final n in names) '$n ${pct(bankrupt[n] ?? 0)}'].join(' / ')}\n'
      '  受注/納品/失敗(1回あたり): ${[for (final n in names) '$n ${((accepted[n] ?? 0) / count).toStringAsFixed(2)}/${((delivered[n] ?? 0) / count).toStringAsFixed(2)}/${((failed[n] ?? 0) / count).toStringAsFixed(2)}'].join(' / ')}';
}

/// Pマーク／ISMS（2026-12-20）: [base] を認証の方針それぞれで回し、シードごとに
/// 最後の企業価値（破産・未完走=0）が一番高かった方針を数える（同じ値は
/// 「同点」）。1年の体験版ではISMSは申請できない（2年目から）.
String _privacyBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
  PublicDemoPlayMode playMode,
) {
  final styles = [
    for (final style in PublicDemoPrivacyStyle.values)
      if (playMode.isProduct || style != PublicDemoPrivacyStyle.withIsms) style,
  ];
  final wins = <String, int>{};
  final sums = <PublicDemoPrivacyStyle, int>{};
  final bankrupt = <PublicDemoPrivacyStyle, int>{};
  final taken = <PublicDemoPrivacyStyle, int>{};
  var pmarkBeatsNone = 0;
  var noneBeatsPmark = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoPrivacyStyle, int>{};
    for (final style in styles) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withPrivacy(style),
        playMode: playMode,
      );
      final aggregate = r.finalAggregate;
      final terminal = aggregate.state.financialStatus.isTerminal;
      final done = aggregate.state.fiscalYearCompleted || terminal;
      values[style] = terminal || !done ? 0 : aggregate.enterpriseValue.value;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (terminal) bankrupt[style] = (bankrupt[style] ?? 0) + 1;
      if (aggregate.state.management.privacy.applied.isNotEmpty) {
        taken[style] = (taken[style] ?? 0) + 1;
      }
    }
    final none = values[PublicDemoPrivacyStyle.none]!;
    final pmark = values[PublicDemoPrivacyStyle.whenOffered]!;
    if (pmark > none) pmarkBeatsNone++;
    if (none > pmark) noneBeatsPmark++;
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}［${playMode.label}］: '
      '${[for (final s in styles) '${s.label} ${pct(wins[s.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}'
      '（Pマーク＞なし ${pct(pmarkBeatsNone)}・なし＞Pマーク ${pct(noneBeatsPmark)}）\n'
      '  平均企業価値: ${[for (final s in styles) '${s.label} ${((sums[s] ?? 0) / count / 10000).round()}万'].join(' / ')}\n'
      '  破産: ${[for (final s in styles) '${s.label} ${pct(bankrupt[s] ?? 0)}'].join(' / ')}'
      ' ／ 取得した率: ${[for (final s in styles) '${s.label} ${pct(taken[s] ?? 0)}'].join(' / ')}';
}

/// BP人材（2026-12-18）: [base] をBPの出し方それぞれで回し、シードごとに
/// 企業価値（未完走=0）が一番高かった出し方を数える（同じ値は「同点」）.
/// [playMode] を渡すと製品版のモードで回す.
String _partnerBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset, {
  PublicDemoPlayMode? playMode,
}) {
  final wins = <String, int>{};
  final sums = <PublicDemoPartnerStyle, int>{};
  var bpUsed = 0;
  for (var i = 0; i < count; i++) {
    final values = <PublicDemoPartnerStyle, int>{};
    for (final style in PublicDemoPartnerStyle.values) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withPartner(style),
        playMode: playMode ?? PublicDemoPlayMode.trial,
      );
      final aggregate = r.finalAggregate;
      final finished = playMode == null
          ? r.yearEndValue != null
          : !aggregate.state.financialStatus.isTerminal;
      values[style] = finished
          ? (playMode == null
                ? r.yearEndValue!.value
                : aggregate.enterpriseValue.value)
          : 0;
      sums[style] = (sums[style] ?? 0) + values[style]!;
      if (style == PublicDemoPartnerStyle.always &&
          aggregate.state.management.partnerContracts.isNotEmpty) {
        bpUsed++;
      }
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}${playMode == null ? '' : '［${playMode.label}］'}: '
      '${[for (final style in PublicDemoPartnerStyle.values) '${style.label} ${pct(wins[style.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}'
      '（いつもBP優先でBPが決まった回 ${pct(bpUsed)}）\n'
      '  平均企業価値: ${[for (final style in PublicDemoPartnerStyle.values) '${style.label} ${((sums[style] ?? 0) / count / 10000).round()}万'].join(' / ')}';
}

/// 単価交渉（2026-12-18）: 比べる交渉の仕方（最初がこれまでどおり）.
const _rateVariants =
    <
      ({
        String label,
        PublicDemoRateStyle rate,
        PublicDemoRenewalStyle? renewal,
      })
    >[
      (label: '提示単価で受ける', rate: PublicDemoRateStyle.accept, renewal: null),
      (label: '状況を見て交渉', rate: PublicDemoRateStyle.smart, renewal: null),
      (label: '面談後いつも交渉', rate: PublicDemoRateStyle.always, renewal: null),
      (
        label: '面談後も更新もいつも交渉',
        rate: PublicDemoRateStyle.always,
        renewal: PublicDemoRenewalStyle.always,
      ),
    ];

/// 単価交渉（2026-12-18）: [base] を交渉の仕方それぞれで回し、シードごとに
/// 企業価値（未完走=0）が一番高かった仕方を数える（同じ値は「同点」）.
/// [playMode] を渡すと製品版のモードで回す.
String _rateBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset, {
  PublicDemoPlayMode? playMode,
}) {
  final wins = <String, int>{};
  final sums = <String, int>{};
  var alwaysBeatsAccept = 0;
  for (var i = 0; i < count; i++) {
    final values = <String, int>{};
    for (final variant in _rateVariants) {
      final r = PublicDemoStrategyBot.run(
        offset + i,
        base.withNegotiation(rate: variant.rate, renewal: variant.renewal),
        playMode: playMode ?? PublicDemoPlayMode.trial,
      );
      final aggregate = r.finalAggregate;
      final finished = playMode == null
          ? r.yearEndValue != null
          : !aggregate.state.financialStatus.isTerminal;
      final value = finished
          ? (playMode == null
                ? r.yearEndValue!.value
                : aggregate.enterpriseValue.value)
          : 0;
      values[variant.label] = value;
      sums[variant.label] = (sums[variant.label] ?? 0) + value;
    }
    if (values[_rateVariants[2].label]! > values[_rateVariants[0].label]!) {
      alwaysBeatsAccept++;
    }
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}${playMode == null ? '' : '［${playMode.label}］'}: '
      '${[for (final v in _rateVariants) '${v.label} ${pct(wins[v.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}'
      '（面談後いつも交渉＞提示単価 ${pct(alwaysBeatsAccept)}）\n'
      '  平均企業価値: ${[for (final v in _rateVariants) '${v.label} ${((sums[v.label] ?? 0) / count / 10000).round()}万'].join(' / ')}';
}

/// 帰社日（2026-12-17）: [base] を4つの方針それぞれで回し、シードごとに
/// 企業価値（未完走=0）が一番高かった方針を数える（同じ値は「同点」）.
String _returnDayBestShare(
  PublicDemoStrategyPolicy base,
  int count,
  int offset,
) {
  const fixed = [
    PublicDemoReturnDayStyle.forced,
    PublicDemoReturnDayStyle.voluntary,
    PublicDemoReturnDayStyle.onlineHybrid,
    PublicDemoReturnDayStyle.abolished,
  ];
  final wins = <String, int>{};
  for (var i = 0; i < count; i++) {
    final values = {
      for (final style in fixed)
        style:
            PublicDemoStrategyBot.run(
              offset + i,
              base.withReturnDay(style),
            ).yearEndValue?.value ??
            0,
    };
    final top = values.values.reduce((a, b) => a > b ? a : b);
    final best = [
      for (final entry in values.entries)
        if (entry.value == top) entry.key,
    ];
    final key = best.length == 1 ? best.single.label : '同点';
    wins[key] = (wins[key] ?? 0) + 1;
  }
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${base.name}: ${[for (final style in fixed) '${style.label} ${pct(wins[style.label] ?? 0)}', '同点 ${pct(wins['同点'] ?? 0)}'].join(' / ')}';
}

String _summarize(
  PublicDemoStrategyPolicy policy,
  int count,
  int offset, {
  String suffix = '',
}) {
  final eventCounts = <PublicDemoRandomEventKind, int>{};
  final eventLeft = <PublicDemoRandomEventKind, int>{};
  var reputationSum = 0;
  var eventCashSum = 0;
  var completed = 0;
  var valueSum = 0;
  var partnerAttempts = 0, partnerPasses = 0;
  var clientAttempts = 0, clientPasses = 0;
  var netCashSum = 0, earningSum = 0, waitingSum = 0;
  var hires = 0;
  final terminalMonths = <int, int>{};
  var warnings = 0, departures = 0, founderDepartures = 0, oneOnOnes = 0;
  var renewals = 0, teamWins = 0, leadWins = 0;
  var paddingExposed = 0;
  // 撤退・契約終了・相談（2026-12-18）: 相談・即日退職・空いた現場.
  var consultations = 0, suddenQuits = 0, vacancies = 0, bottomOuts = 0;
  // トラブルイベント（2026-12-18）: 起きた件数・種類・放置・信頼が底を割った回数.
  var troubleCount = 0, troubleLeft = 0, troubleBottomOuts = 0;
  final troubleKinds = <String, int>{};
  // BP人材: 決まった契約の数と、締めた粗利の合計.
  var partnerWins = 0;
  // オフィス4段階: 移転の回数と年度末の段階.
  var officeMoves = 0;
  final finalStages = <PublicDemoOfficeStage, int>{};
  final titles = {for (final t in sThresholds) t: <String, int>{}};
  // 月末の資金ショート（2026-12-20）: 緊急融資を受けた回の数・その後の結果.
  var rescued = 0, rescuedCompleted = 0, rescuedValueSum = 0;
  var plainCompleted = 0, plainValueSum = 0;
  var rescuePrincipalSum = 0, rescueInterestSum = 0;
  final rescueMonths = <int, int>{};
  for (var i = 0; i < count; i++) {
    final r = PublicDemoStrategyBot.run(offset + i, policy);
    if (r.tookEmergencyLoan) {
      rescued++;
      rescueMonths[r.rescueMonth!] = (rescueMonths[r.rescueMonth!] ?? 0) + 1;
      final principal = r.finalAggregate.state.emergencyLoanPrincipal;
      rescuePrincipalSum += principal;
      rescueInterestSum += PublicDemoEmergencyLoan.totalInterestFor(principal);
      final done = r.yearEndValue;
      if (done != null) {
        rescuedCompleted++;
        rescuedValueSum += done.value;
      }
    } else if (r.yearEndValue != null) {
      plainCompleted++;
      plainValueSum += r.yearEndValue!.value;
    }
    partnerAttempts += r.interviewTally.partnerAttempts;
    partnerPasses += r.interviewTally.partnerPasses;
    clientAttempts += r.interviewTally.clientAttempts;
    clientPasses += r.interviewTally.clientPasses;
    hires += r.totalHires;
    final management = r.finalAggregate.state.management;
    for (final e in management.events) {
      switch (e.kind) {
        case PublicDemoManagementEventKind.departureWarning:
          warnings++;
        case PublicDemoManagementEventKind.oneOnOne:
          oneOnOnes++;
        case PublicDemoManagementEventKind.renewal:
          renewals++;
        case PublicDemoManagementEventKind.paddingExposed:
          paddingExposed++;
        case PublicDemoManagementEventKind.consultation
            when e.text.contains('相談があった'):
          consultations++;
        case PublicDemoManagementEventKind.suddenQuit:
          suddenQuits++;
        case PublicDemoManagementEventKind.trouble
            when e.text.contains('（来月中に対応を決める）'):
          troubleCount++;
          final kind = e.text.split('」').first.split('「').last;
          troubleKinds[kind] = (troubleKinds[kind] ?? 0) + 1;
        case PublicDemoManagementEventKind.trouble
            when e.text.contains('対応を決めないまま'):
          troubleLeft++;
        case PublicDemoManagementEventKind.trouble
            when e.text.contains('底を割った'):
          troubleBottomOuts++;
        case PublicDemoManagementEventKind.vacancy
            when e.text.contains('穴が空いた'):
          vacancies++;
        case PublicDemoManagementEventKind.vacancy
            when e.text.contains('底を割った'):
          bottomOuts++;
        default:
          break;
      }
    }
    for (final entry in management.randomEvents.entries) {
      final kind = entry.value.kind;
      eventCounts[kind] = (eventCounts[kind] ?? 0) + 1;
      if (management.randomEventChoices[entry.key] == null) {
        eventLeft[kind] = (eventLeft[kind] ?? 0) + 1;
      }
    }
    reputationSum += management.reputation;
    partnerWins += management.partnerContracts.length;
    officeMoves += management.officeMoves.length;
    final stage = PublicDemoOffice.stageIn(
      management,
      r.finalAggregate.state.month,
    );
    finalStages[stage] = (finalStages[stage] ?? 0) + 1;
    for (final v in management.eventCash.values) {
      eventCashSum += v;
    }
    departures += management.departures.length;
    founderDepartures += management.departures
        .where((d) => d.wasFounder)
        .length;
    if (management.wonTeamProjects.contains(PublicDemoTeamProjectKind.team)) {
      teamWins++;
    }
    if (management.wonTeamProjects.contains(PublicDemoTeamProjectKind.lead)) {
      leadWins++;
    }
    if (!r.reachedMarch && r.terminalMonth != null) {
      terminalMonths[r.terminalMonth!] =
          (terminalMonths[r.terminalMonth!] ?? 0) + 1;
    }
    final ev = r.yearEndValue;
    for (final t in sThresholds) {
      final label = ev == null
          ? '未完走'
          : PublicDemoCompanyTitle.forValue(ev.value, sThreshold: t).label;
      titles[t]![label] = (titles[t]![label] ?? 0) + 1;
    }
    if (ev == null) continue;
    completed += 1;
    valueSum += ev.value;
    netCashSum += ev.netCash;
    earningSum +=
        ev.earningPower -
        ev.retentionDiscount -
        ev.partnerShortfall +
        ev.inHouseValue;
    waitingSum += ev.waitingCost;
  }
  String man(num yen) => '${(yen / 10000).round()}万';
  String pct(int a, int b) =>
      b == 0 ? 'n/a' : '${(a / b * 100).toStringAsFixed(1)}%';
  String dist(Map<String, int> d) => [
    for (final k in ['S', 'A', 'B', 'C', 'D', '未完走'])
      '$k ${pct(d[k] ?? 0, count)}',
  ].join(' / ');
  final b = StringBuffer()
    ..writeln('')
    ..writeln('=== ${policy.name}$suffix ===')
    ..writeln('完走率 ${pct(completed, count)} ($completed/$count)')
    ..writeln(
      '平均企業価値（未完走=0） ${man(valueSum / count)} '
      '| 完走時平均 ${completed == 0 ? "n/a" : man(valueSum / completed)}',
    )
    ..writeln(
      '完走時内訳平均: 純資金 ${completed == 0 ? "-" : man(netCashSum / completed)} '
      '+ 稼ぐ力 ${completed == 0 ? "-" : man(earningSum / completed)} '
      '- 待機 ${completed == 0 ? "-" : man(waitingSum / completed)}',
    )
    ..writeln('平均採用数 ${(hires / count).toStringAsFixed(2)}')
    ..writeln(
      '面談成功率: 上位会社 ${pct(partnerPasses, partnerAttempts)} '
      '($partnerPasses/$partnerAttempts) | 客先 ${pct(clientPasses, clientAttempts)} '
      '($clientPasses/$clientAttempts)',
    );
  String per(int n) => (n / count).toStringAsFixed(2);
  b.writeln(
    '経営判断（1回あたり）: 退職予兆 ${per(warnings)} / 退職 ${per(departures)}'
    '（うち創業メンバー ${per(founderDepartures)}） / 1on1 ${per(oneOnOnes)}'
    ' / 契約更新判定 ${per(renewals)} / リード受注 ${pct(leadWins, count)}'
    ' / チーム受注 ${pct(teamWins, count)}'
    '${paddingExposed == 0 ? '' : ' / 盛りがばれた ${per(paddingExposed)}'}',
  );
  b.writeln(
    '相談 ${per(consultations)} / 即日退職 ${per(suddenQuits)}'
    ' / 空いた現場 ${per(vacancies)} / 信頼が底を割った ${per(bottomOuts)}',
  );
  b.writeln(
    'トラブル ${per(troubleCount)}（放置 ${per(troubleLeft)} / 信頼が底を割った '
    '${per(troubleBottomOuts)}）'
    '${troubleKinds.isEmpty ? '' : '：${[for (final e in troubleKinds.entries) '${e.key} ${per(e.value)}'].join(' / ')}'}',
  );
  if (partnerWins > 0) {
    b.writeln('BPの受注 1回あたり ${per(partnerWins)}件');
  }
  b.writeln(
    'オフィス移転 1回あたり ${per(officeMoves)} / 年度末の段階: '
    '${[for (final st in PublicDemoOfficeStage.values) '${st.label} ${pct(finalStages[st] ?? 0, count)}'].join(' / ')}',
  );
  if (eventCounts.isNotEmpty) {
    final total = eventCounts.values.fold<int>(0, (a, b) => a + b);
    b.writeln(
      'ランダムイベント（1回あたり ${per(total)}件、締めの精算 平均${man(eventCashSum / count)}、'
      '年度末の評判 平均${(reputationSum / count).toStringAsFixed(1)}）: '
      '${[for (final k in PublicDemoRandomEventKind.values)
        if (eventCounts[k] != null) '${k.title} ${per(eventCounts[k]!)}（放置${per(eventLeft[k] ?? 0)}）'].join(' / ')}',
    );
  } else {
    b.writeln('年度末の評判 平均${(reputationSum / count).toStringAsFixed(1)}');
  }
  final months = terminalMonths.keys.toList()..sort();
  b.writeln(
    '未完走の終了月: ${months.isEmpty ? "なし" : months.map((m) => "${m > 12 ? m - 12 : m}月 ${terminalMonths[m]}").join(" / ")}',
  );
  if (rescued > 0) {
    final rescueMonthKeys = rescueMonths.keys.toList()..sort();
    b.writeln(
      '緊急融資: 受けた ${pct(rescued, count)} ($rescued/$count)'
      '（月: ${rescueMonthKeys.map((m) => "${m > 12 ? m - 12 : m}月 ${rescueMonths[m]}").join(" / ")}）'
      ' | 受けた会社の完走 ${pct(rescuedCompleted, rescued)}'
      ' | 平均借入 ${man(rescuePrincipalSum / rescued)}'
      '（利息 ${man(rescueInterestSum / rescued)} + 信用減点 ${man(PublicDemoEmergencyLoan.creditPenalty)}）'
      ' | 完走時の企業価値 受けた ${rescuedCompleted == 0 ? "n/a" : man(rescuedValueSum / rescuedCompleted)}'
      ' / 受けなかった ${plainCompleted == 0 ? "n/a" : man(plainValueSum / plainCompleted)}',
    );
  } else {
    b.writeln('緊急融資: 受けた 0.0% (0/$count)');
  }
  for (final t in sThresholds) {
    b.writeln('称号（S≥${man(t)}）: ${dist(titles[t]!)}');
  }
  return b.toString();
}

/// 月末の資金ショート: [policy] を、緊急融資を受ける／断る の2通りで回す.
String _rescueCompare(PublicDemoStrategyPolicy policy, int count, int offset) {
  ({int done, int valueSum, int rescued}) run(bool decline) {
    PublicDemoStrategyBot.declineEmergencyLoan = decline;
    var done = 0, valueSum = 0, rescued = 0;
    for (var i = 0; i < count; i++) {
      final r = PublicDemoStrategyBot.run(offset + i, policy);
      if (r.tookEmergencyLoan) rescued++;
      final v = r.yearEndValue;
      if (v != null) {
        done++;
        valueSum += v.value;
      }
    }
    return (done: done, valueSum: valueSum, rescued: rescued);
  }

  final borrow = run(false);
  final decline = run(true);
  PublicDemoStrategyBot.declineEmergencyLoan = false;
  String man(num yen) => '${(yen / 10000).round()}万';
  String pct(int a) => '${(a / count * 100).toStringAsFixed(1)}%';
  return '${policy.name}: 受ける 完走 ${pct(borrow.done)} 平均 ${man(borrow.valueSum / count)}'
      '（融資を受けた回 ${pct(borrow.rescued)}）'
      ' | 断る 完走 ${pct(decline.done)} 平均 ${man(decline.valueSum / count)}';
}

/// 製品版3モード: 遊び方ごとの結果（`modes`）.
void _reportModes(int seedCount, int seedOffset) {
  final modes = [
    PublicDemoPlayMode.fixedYears(2),
    PublicDemoPlayMode.fixedYears(3),
    for (final goal in PublicDemoGoalLevel.values)
      PublicDemoPlayMode.goal(goal),
    PublicDemoPlayMode.untilBankruptcy(),
  ];
  const policies = [
    PublicDemoStrategyPolicy.conservative,
    PublicDemoStrategyPolicy.standard,
    PublicDemoStrategyPolicy.growthWithLoan,
    PublicDemoStrategyPolicy.poorDecisions,
  ];
  for (final mode in modes) {
    print('');
    print('== ${mode.label} ==');
    for (final policy in policies) {
      var finished = 0;
      var valueSum = 0;
      var yearSum = 0;
      final titles = <String, int>{};
      for (var seed = seedOffset; seed < seedOffset + seedCount; seed++) {
        final result = PublicDemoStrategyBot.run(seed, policy, playMode: mode);
        final aggregate = result.finalAggregate;
        final state = aggregate.state;
        final value = aggregate.enterpriseValue.value;
        if (!state.financialStatus.isTerminal) {
          finished++;
          valueSum += value;
        }
        yearSum += state.year;
        final title = PublicDemoPlayModeResult.finalTitle(state, value).label;
        titles[title] = (titles[title] ?? 0) + 1;
      }
      String pct(int n) => '${(n * 100 / seedCount).toStringAsFixed(1)}%';
      final order = ['S', 'A', 'B', 'C', 'D'];
      final titleLine = [
        for (final t in order) '$t ${pct(titles[t] ?? 0)}',
      ].join(' ');
      print(
        '${policy.name.padRight(16)} 完走 ${pct(finished)}  '
        '完走平均 ${finished == 0 ? 0 : valueSum ~/ finished ~/ 10000}万  '
        '平均終了年 ${(yearSum / seedCount).toStringAsFixed(2)}  $titleLine',
      );
    }
  }
}
