// 自社開発（Owner決定 2026-12-21）: 開く条件・成功率・開発の6か月・撤退・
// リリースの結果・収益・セーブ.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_in_house.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _codec = PublicDemoSaveCodec();

/// ボットが2年モードで遊んだ盤面のうち、[test] を満たす最初の月のはじめ.
PublicDemoAggregate _scene(
  bool Function(PublicDemoAggregate a) test, {
  PublicDemoPlayMode? playMode,
}) {
  final mode = playMode ?? PublicDemoPlayMode.fixedYears(2);
  for (var seed = 0; seed < 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      playMode: mode,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

PublicDemoInHouseMember _member(
  String id, {
  PublicDemoTraitBand dev = PublicDemoTraitBand.medium,
  PublicDemoTraitBand infra = PublicDemoTraitBand.medium,
  PublicDemoTraitBand ops = PublicDemoTraitBand.medium,
  PublicDemoTraitBand proposal = PublicDemoTraitBand.medium,
  PublicDemoTraitBand ambition = PublicDemoTraitBand.medium,
  Set<PublicDemoTrait> known = const {},
}) => PublicDemoInHouseMember(
  id: id,
  name: id,
  bands: {
    PublicDemoTrait.techDev: dev,
    PublicDemoTrait.techInfra: infra,
    PublicDemoTrait.techOps: ops,
    PublicDemoTrait.proposal: proposal,
    PublicDemoTrait.ambition: ambition,
  },
  known: known,
);

const _allKnown = {
  PublicDemoTrait.techDev,
  PublicDemoTrait.techInfra,
  PublicDemoTrait.techOps,
  PublicDemoTrait.proposal,
  PublicDemoTrait.ambition,
};

PublicDemoInHouseProject _project({
  PublicDemoInHouseTheme theme = PublicDemoInHouseTheme.aiService,
  int teamSize = 1,
  int start = 18,
  int hit = 30,
  int modest = 30,
  int roll = 0,
  int key = 7,
  int? withdrawn,
}) => PublicDemoInHouseProject(
  theme: theme,
  engineerIds: [for (var i = 0; i < teamSize; i++) 'eng-0${i + 1}'],
  startMonth: start,
  hitPercent: hit,
  modestPercent: modest,
  roll: roll,
  key: key,
  withdrawnMonth: withdrawn,
);

void main() {
  group('開く条件', () {
    test('2年目から、または1年目でもエンジニア8名以上で開く', () {
      expect(
        PublicDemoInHouse.unlockReason(year: 1, engineerCount: 7),
        isNotNull,
      );
      expect(PublicDemoInHouse.unlockReason(year: 1, engineerCount: 8), isNull);
      expect(PublicDemoInHouse.unlockReason(year: 2, engineerCount: 2), isNull);
      expect(
        PublicDemoInHouse.unlockReason(year: 1, engineerCount: 3),
        '2年目から、またはエンジニア8名以上で使える',
      );
    });

    test('開発は6か月、担当は1〜3名', () {
      expect(PublicDemoInHouse.devMonths, 6);
      expect(PublicDemoInHouse.minTeam, 1);
      expect(PublicDemoInHouse.maxTeam, 3);
    });
  });

  group('成功率（高／中／低＋理由）', () {
    final strong = _member(
      'a',
      dev: PublicDemoTraitBand.high,
      infra: PublicDemoTraitBand.high,
      ambition: PublicDemoTraitBand.high,
      proposal: PublicDemoTraitBand.high,
      ops: PublicDemoTraitBand.high,
      known: _allKnown,
    );
    final weak = _member(
      'b',
      dev: PublicDemoTraitBand.low,
      infra: PublicDemoTraitBand.low,
      ambition: PublicDemoTraitBand.low,
      proposal: PublicDemoTraitBand.low,
      ops: PublicDemoTraitBand.low,
      known: _allKnown,
    );

    test('技術と向上心が高い担当は「高」、低い担当は「低」', () {
      for (final theme in PublicDemoInHouseTheme.values) {
        expect(
          PublicDemoInHouse.outlookFor(theme, [strong]).odds,
          PublicDemoInHouseOdds.high,
        );
        expect(
          PublicDemoInHouse.outlookFor(theme, [weak]).odds,
          PublicDemoInHouseOdds.low,
        );
      }
    });

    test('テーマとの相性で変わる（開発力はあるがインフラは弱い人）', () {
      final dev = _member(
        'c',
        dev: PublicDemoTraitBand.high,
        infra: PublicDemoTraitBand.low,
        ambition: PublicDemoTraitBand.medium,
        proposal: PublicDemoTraitBand.low,
        ops: PublicDemoTraitBand.high,
        known: _allKnown,
      );
      final tool = PublicDemoInHouse.teamFit(
        PublicDemoInHouseTheme.businessTool,
        [dev],
      );
      final app = PublicDemoInHouse.teamFit(PublicDemoInHouseTheme.mobileApp, [
        dev,
      ]);
      final ai = PublicDemoInHouse.teamFit(PublicDemoInHouseTheme.aiService, [
        dev,
      ]);
      expect(tool, greaterThan(app));
      expect(app, greaterThan(ai));
    });

    test('大ヒットの確率は相性で上がり、ハイリスクのテーマほど傾きが大きい', () {
      final low = PublicDemoInHouse.chancesForFit(
        PublicDemoInHouseTheme.aiService,
        0.0,
      );
      final high = PublicDemoInHouse.chancesForFit(
        PublicDemoInHouseTheme.aiService,
        1.0,
      );
      expect(high.hit, greaterThan(low.hit));
      expect(low.hit + low.modest, lessThanOrEqualTo(100));
      expect(high.hit + high.modest, lessThanOrEqualTo(100));
      final toolSpread =
          PublicDemoInHouse.chancesForFit(
            PublicDemoInHouseTheme.businessTool,
            1.0,
          ).hit -
          PublicDemoInHouse.chancesForFit(
            PublicDemoInHouseTheme.businessTool,
            0.0,
          ).hit;
      expect(high.hit - low.hit, greaterThan(toolSpread));
    });

    test('分かっていない値は「中」として見積もり、理由にそう書く', () {
      final hidden = _member(
        'd',
        dev: PublicDemoTraitBand.high,
        infra: PublicDemoTraitBand.high,
        ambition: PublicDemoTraitBand.high,
      );
      final outlook = PublicDemoInHouse.outlookFor(
        PublicDemoInHouseTheme.aiService,
        [hidden],
      );
      // 何も分かっていない人の見込みは、本当は高くても「中」.
      expect(outlook.odds, PublicDemoInHouseOdds.medium);
      expect(outlook.reason, contains('分から'));
      // 結果の確率は、本当の値で決まる.
      final truth = PublicDemoInHouse.chancesFor(
        PublicDemoInHouseTheme.aiService,
        [hidden],
      );
      final shown = PublicDemoInHouse.chancesForFit(
        PublicDemoInHouseTheme.aiService,
        PublicDemoInHouse.teamFit(PublicDemoInHouseTheme.aiService, [
          hidden,
        ], knownOnly: true),
      );
      expect(truth.hit, greaterThan(shown.hit));
    });

    test('理由は1行で、強みと弱みを言う', () {
      final lopsided = _member(
        'e',
        dev: PublicDemoTraitBand.high,
        ambition: PublicDemoTraitBand.low,
        proposal: PublicDemoTraitBand.medium,
        known: _allKnown,
      );
      final reason = PublicDemoInHouse.outlookFor(
        PublicDemoInHouseTheme.mobileApp,
        [lopsided],
      ).reason;
      expect(reason, isNot(contains('\n')));
      expect(reason, contains('開発力'));
      expect(reason, contains('向上心'));
    });

    test('人数が増えると少し上がる', () {
      final one = PublicDemoInHouse.teamFit(PublicDemoInHouseTheme.mobileApp, [
        strong,
      ]);
      final three = PublicDemoInHouse.teamFit(
        PublicDemoInHouseTheme.mobileApp,
        [strong, strong, strong],
      );
      expect(three, greaterThan(one));
    });
  });

  group('開発の6か月・結果・収益', () {
    test('開始月から6回の締めで開発費がかかり、7回目の月から収益', () {
      final p = _project(start: 18, roll: 0);
      expect(p.lastDevMonth, 23);
      expect(p.firstRevenueMonth, 24);
      for (var m = 18; m <= 23; m++) {
        expect(p.developingIn(m), isTrue);
        expect(
          p.feeIn(m),
          PublicDemoInHouseTheme.aiService.monthlyFeePerPerson,
        );
        expect(p.revenueIn(m), 0);
      }
      expect(p.developingIn(24), isFalse);
      expect(p.feeIn(24), 0);
      expect(p.revenueIn(24), greaterThan(0));
      expect(
        p.totalFee,
        6 * PublicDemoInHouseTheme.aiService.monthlyFeePerPerson,
      );
    });

    test('結果は乱数で3段階に分かれ、収益は 大ヒット＞そこそこ＞不発(0)', () {
      final hit = _project(roll: 0, hit: 30, modest: 30);
      final modest = _project(roll: 30, hit: 30, modest: 30);
      final flop = _project(roll: 60, hit: 30, modest: 30);
      expect(hit.outcome, PublicDemoInHouseOutcome.hit);
      expect(modest.outcome, PublicDemoInHouseOutcome.modest);
      expect(flop.outcome, PublicDemoInHouseOutcome.flop);
      expect(hit.monthlyRevenue, greaterThan(modest.monthlyRevenue));
      expect(modest.monthlyRevenue, greaterThan(0));
      expect(flop.monthlyRevenue, 0);
    });

    test('担当が増えると費用は人数ぶん、収益は人数に比例はしない', () {
      final one = _project(roll: 0, teamSize: 1);
      final three = _project(roll: 0, teamSize: 3);
      expect(three.feeIn(18), one.feeIn(18) * 3);
      expect(three.monthlyRevenue, greaterThan(one.monthlyRevenue));
      expect(three.monthlyRevenue, lessThan(one.monthlyRevenue * 3));
    });

    test('撤退すると、その月から開発費がかからず、収益もない', () {
      final p = _project(start: 18, roll: 0, withdrawn: 21);
      expect(p.developingIn(20), isTrue);
      expect(p.developingIn(21), isFalse);
      expect(p.feeIn(21), 0);
      expect(p.outcome, isNull);
      expect(p.monthlyRevenue, 0);
      expect(p.revenueIn(30), 0);
      expect(p.feelsThrough(30).length, 3);
    });

    test('手応えは結果に引っ張られる（大ヒットは不発より平均して良い）', () {
      int score(PublicDemoInHouseFeel f) => 3 - f.index;
      double avg(int roll) {
        var total = 0;
        var n = 0;
        for (var key = 0; key < 200; key++) {
          final p = _project(roll: roll, key: key);
          for (var i = 1; i <= 6; i++) {
            total += score(p.feelAt(i));
            n++;
          }
        }
        return total / n;
      }

      expect(avg(0), greaterThan(avg(50)));
      expect(avg(50), greaterThan(avg(90)));
      // ゆらぐので、不発でも「手応えあり」の月が混じる.
      final flopFeels = [
        for (var key = 0; key < 200; key++)
          ..._project(roll: 90, key: key).feelsThrough(23),
      ];
      expect(flopFeels.any((f) => f.index <= 1), isTrue);
      expect(flopFeels.any((f) => f.index >= 2), isTrue);
    });

    test('記録は同じに読み戻せる', () {
      final log = PublicDemoInHouseLog(
        projects: [_project(teamSize: 2), _project(start: 30, withdrawn: 32)],
      );
      final back = PublicDemoInHouseLog.fromJson(log.toJson());
      expect(back.toJson(), log.toJson());
      expect(back.projects.last.withdrawnMonth, 32);
      expect(
        () => PublicDemoInHouseLog.fromJson({
          'projects': [
            {'theme': 'x'},
          ],
        }),
        throwsFormatException,
      );
    });

    test('企業価値には、リリース後の大ヒットを長く、そこそこを短く数える', () {
      final log = PublicDemoInHouseLog(
        projects: [_project(start: 18, roll: 0, teamSize: 1)],
      );
      expect(log.valueIn(23, monthClosed: false), 0);
      expect(log.valueIn(23, monthClosed: true), greaterThan(0));
      // リリース直後は3か月分、1か月たつごとに1か月ずつ増え、上限は9か月分.
      final rev = PublicDemoInHouseTheme.aiService.hitRevenue;
      expect(log.valueIn(24, monthClosed: false), rev * 4);
      expect(log.valueIn(30, monthClosed: false), rev * 9);
      expect(
        log.valueIn(40, monthClosed: false),
        rev * PublicDemoInHouse.hitValueMonths,
      );
      final flop = PublicDemoInHouseLog(
        projects: [_project(start: 18, roll: 90)],
      );
      expect(flop.valueIn(30, monthClosed: true), 0);
    });
  });

  group('ゲームの中で', () {
    late PublicDemoAggregate game;
    late List<String> pick;

    setUpAll(() {
      game = _scene(
        (a) =>
            a.state.month == 18 &&
            a.inHouseUnlocked &&
            a.inHouseCandidateIds.isNotEmpty &&
            a.state.cash > 3000000,
      );
      pick = [game.inHouseCandidateIds.first];
    });

    test('1年目の少人数では開かない', () {
      final first = PublicDemoAggregate.start(
        runSeed: 1,
        playMode: PublicDemoPlayMode.fixedYears(2),
      );
      expect(first.inHouseUnlocked, isFalse);
      expect(
        first.inHouseStartBlockers(PublicDemoInHouseTheme.businessTool, [
          'eng-01',
        ]),
        contains('2年目から、またはエンジニア8名以上で使える'),
      );
    });

    test('始めると担当は参画に出せず、営業も提案もできない', () {
      final started = game.startInHouse(
        PublicDemoInHouseTheme.businessTool,
        pick,
      );
      expect(started.inHouseCurrent, isNotNull);
      expect(started.isInHouseDeveloper(pick.first), isTrue);
      expect(started.inHouseCandidateIds, isNot(contains(pick.first)));
      expect(started.hasSecuredPlacement(pick.first), isTrue);
      expect(started.canProposeEngineer(pick.first), isFalse);
      // 営業を始められない（段階が変わらない）.
      final tried = started.startSkillSheetReview(pick.first);
      expect(
        tried.workflow.engineers.firstWhere((e) => e.id == pick.first).stage,
        PublicDemoSalesStage.waiting,
      );
      // 開発中は、2つ目は始められない.
      expect(
        started.inHouseStartBlockers(
          PublicDemoInHouseTheme.mobileApp,
          game.inHouseCandidateIds.skip(1).take(1).toList(),
        ),
        contains('すでに開発中です'),
      );
    });

    test('毎月の締めで開発費を払い、手応えが記録される', () {
      final started = game.startInHouse(
        PublicDemoInHouseTheme.businessTool,
        pick,
      );
      final before = started.state.cash;
      final closed = started.closeMonthAsPlayed();
      expect(
        closed.management.events.where(
          (e) => e.kind == PublicDemoManagementEventKind.inHouse,
        ),
        isNotEmpty,
      );
      final flow = closed.state.latestMonthlyCashFlow!;
      expect(flow.month, 18);
      // 開発費のぶん、開始しなかった場合より現金が減る.
      final baseline = game.closeMonthAsPlayed();
      expect(
        baseline.state.cash - closed.state.cash,
        PublicDemoInHouseTheme.businessTool.monthlyFeePerPerson,
      );
      expect(before, greaterThan(0));
    });

    test('撤退は始めた月はできず、翌月からできる。担当はすぐ待機に戻る', () {
      final started = game.startInHouse(
        PublicDemoInHouseTheme.businessTool,
        pick,
      );
      expect(started.inHouseWithdrawBlocker, isNotNull);
      expect(started.withdrawInHouse().inHouseCurrent, isNotNull);
      final next = started.closeMonthAsPlayed();
      if (next.state.isCloseBlocked) return;
      expect(next.inHouseWithdrawBlocker, isNull);
      final out = next.withdrawInHouse();
      expect(out.inHouseCurrent, isNull);
      expect(out.isInHouseDeveloper(pick.first), isFalse);
      expect(out.inHouseLatest!.isWithdrawn, isTrue);
    });

    test('セーブを読み戻しても、開発の記録は同じ', () {
      final started = game.startInHouse(PublicDemoInHouseTheme.mobileApp, pick);
      final back = _codec.decode(_codec.encode(started))!;
      expect(
        back.management.inHouse.toJson(),
        started.management.inHouse.toJson(),
      );
      expect(back.isInHouseDeveloper(pick.first), isTrue);
      // 空のときは、セーブに書かない.
      expect(_codec.encode(game), isNot(contains('"inHouse"')));
    });
  });
}
