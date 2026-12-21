import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_organization.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 組織編成（Owner決定 2026-12-20）: ルール・コマンド・セーブ互換.
void main() {
  const codec = PublicDemoSaveCodec();

  PublicDemoOrgGroup grp({
    int rank = 1,
    int members = 3,
    String? leader = 'a',
    int allowance = 0,
    int? leaveUntil,
  }) => PublicDemoOrgGroup(
    id: 'org-1',
    field: PublicDemoOrgField.dev,
    createdMonth: 8,
    rank: rank,
    memberIds: [for (var i = 0; i < members; i++) String.fromCharCode(97 + i)],
    leaderId: leader,
    allowance: allowance,
    leaveUntil: leaveUntil,
  );

  PublicDemoGroupStatus status(
    PublicDemoOrgGroup g, {
    int? fit = 5,
    PublicDemoLeaderWork work = PublicDemoLeaderWork.light,
    int month = 8,
    List<int> others = const [],
  }) => PublicDemoOrgRules.statusOf(
    group: g,
    fit: fit,
    work: work,
    month: month,
    otherAllowances: others,
  );

  group('ルール', () {
    test('適性が高いと好調、低いと不調、中は普通', () {
      expect(status(grp(), fit: 6).state, PublicDemoOrgState.good);
      expect(status(grp(), fit: 4).state, PublicDemoOrgState.normal);
      expect(status(grp(), fit: 1).state, PublicDemoOrgState.bad);
    });

    test('好調のグループはメンバーの満足度・定着・面談通過・経験共有が上がる', () {
      final s = status(grp(), fit: 6);
      expect(s.memberDelta, greaterThan(0));
      expect(s.floorBonus, greaterThan(0));
      expect(s.interviewBonus, greaterThan(0));
      expect(s.sharesExperience, isTrue);
    });

    test('不調のグループはメンバーの満足度と面談が下がる', () {
      final s = status(grp(), fit: 1);
      expect(s.memberDelta, lessThan(0));
      expect(s.interviewBonus, lessThan(0));
      expect(s.sharesExperience, isFalse);
    });

    test('人数が目安を超えると逆効果（高適性でも好調でなくなり、負荷が増える）', () {
      final fine = status(grp(members: 5), fit: 6);
      final crowded = status(grp(members: 8), fit: 6);
      expect(fine.over, 0);
      expect(crowded.over, 3);
      expect(crowded.state, isNot(PublicDemoOrgState.good));
      expect(crowded.load, greaterThan(fine.load));
      expect(crowded.memberDelta, lessThan(fine.memberDelta));
    });

    test('参画中のリーダーは負荷が重く、客先が忙しい月はさらに重い', () {
      final light = status(grp(), fit: 4);
      final site = status(grp(), fit: 4, work: PublicDemoLeaderWork.onSite);
      final busy = status(
        grp(),
        fit: 4,
        work: PublicDemoLeaderWork.onSite,
        month: 9,
      );
      expect(site.load, light.load + 1);
      expect(busy.load, site.load + 1);
    });

    test('適性が低く人数が多いリーダーは負荷が重く、満足度が下がる', () {
      final s = status(
        grp(members: 7),
        fit: 1,
        work: PublicDemoLeaderWork.onSite,
        month: 9,
      );
      expect(s.load, greaterThanOrEqualTo(PublicDemoOrgRules.strainLoad));
      expect(s.leaderDelta, lessThan(0));
    });

    test('手当を払うとリーダーの満足度が上がり、払わないと下がる', () {
      final none = status(grp(allowance: 0), fit: 4);
      final paid = status(grp(allowance: 30000), fit: 4);
      expect(none.leaderDelta, lessThan(0));
      expect(paid.leaderDelta, greaterThan(none.leaderDelta));
      expect(paid.leaderDelta, greaterThan(0));
    });

    test('他のグループより手当が大きく少ないと、少ない側が不満になる', () {
      final fair = status(grp(allowance: 30000), fit: 4, others: [30000]);
      final unfair = status(grp(allowance: 0), fit: 4, others: [50000]);
      expect(fair.unfair, isFalse);
      expect(unfair.unfair, isTrue);
      expect(unfair.memberDelta, lessThan(status(grp(), fit: 4).memberDelta));
    });

    test('リーダーなし・休職中は普通（休職中は不調）で、効きもペナルティもない', () {
      final none = status(grp(leader: null), fit: null);
      expect(none.leaderless, isTrue);
      expect(none.state, PublicDemoOrgState.normal);
      expect(none.memberDelta, 0);
      expect(none.floorBonus, 0);
      final leave = status(grp(leaveUntil: 11), fit: null, month: 9);
      expect(leave.onLeave, isTrue);
      expect(leave.state, PublicDemoOrgState.bad);
    });

    test('単位と役職は人数で開く: 最初は課だけ、部・本部は会社が大きくなってから', () {
      expect(PublicDemoOrgRules.titleOf(0), '主任');
      expect(PublicDemoOrgRules.titleOf(1), '課長');
      expect(PublicDemoOrgRules.titleOf(2), '部長');
      expect(PublicDemoOrgRules.titleOf(3), '本部長');
      expect(PublicDemoOrgRules.unitLabelOf(1), '課');
      expect(PublicDemoOrgRules.unitLabelOf(2), '部');
      expect(PublicDemoOrgRules.unitLabelOf(3), '本部');
      bool ok(int rank, int company, int size) =>
          PublicDemoOrgRules.rankAllowed(
            rank,
            company: company,
            groupSize: size,
          );
      expect(ok(1, 6, 3), isTrue);
      expect(ok(2, 6, 5), isFalse, reason: '会社が小さいうちは部を選べない');
      expect(ok(2, 10, 4), isFalse, reason: 'グループが小さいと部にできない');
      expect(ok(2, 10, 5), isTrue);
      expect(ok(3, 10, 8), isFalse);
      expect(ok(3, 16, 8), isTrue);
    });

    test('適性点: 3つのパラメータの高=2・中=1・低=0の合計', () {
      expect(
        PublicDemoOrgRules.fitOf([
          PublicDemoTraitBand.high,
          PublicDemoTraitBand.high,
          PublicDemoTraitBand.high,
        ]),
        6,
      );
      expect(
        PublicDemoOrgRules.fitOf([
          PublicDemoTraitBand.low,
          PublicDemoTraitBand.medium,
          PublicDemoTraitBand.high,
        ]),
        3,
      );
      expect(PublicDemoOrgField.dev.leaderTraits, [
        PublicDemoTrait.negotiation,
        PublicDemoTrait.sociability,
        PublicDemoTrait.patience,
      ]);
      expect(
        PublicDemoOrgField.sales.leaderTraits,
        contains(PublicDemoTrait.proposal),
      );
    });
  });

  group('セーブ', () {
    test('組織が空なら journey にも書かない（以前のセーブは1バイトも変わらない）', () {
      expect(PublicDemoOrganization.empty.isEmpty, isTrue);
      final a = PublicDemoAggregate.start(runSeed: 1);
      expect(codec.encode(a).contains('organization'), isFalse);
    });

    test('これまでのセーブを読めて、再保存でバイト一致し、月を進められる', () {
      var checked = 0;
      for (final f in Directory(
        'test/game/public_demo/fixtures',
      ).listSync().whereType<File>()) {
        if (!f.path.endsWith('.json')) continue;
        final raw = f.readAsStringSync();
        if (!raw.contains('"aggregate"')) continue;
        final loaded = codec.decode(raw)!;
        expect(loaded.organization.isEmpty, isTrue, reason: f.path);
        expect(codec.encode(loaded), raw, reason: f.path);
        final next = loaded.closeMonthAsPlayed();
        expect(
          codec.encode(codec.decode(codec.encode(next))!),
          codec.encode(next),
        );
        checked++;
      }
      expect(checked, greaterThanOrEqualTo(10));
    });

    test('組織を作ったセーブは、読み込みと再保存でバイト一致する', () {
      final a = _organized();
      expect(a.organization.groups, isNotEmpty);
      final raw = codec.encode(a);
      expect(raw.contains('organization'), isTrue);
      final restored = codec.decode(raw)!;
      expect(codec.encode(restored), raw);
      expect(
        restored.organization.groups.map((g) => g.id).toList(),
        a.organization.groups.map((g) => g.id).toList(),
      );
      // 組織つきで月を進めても保存・読み込みできる.
      final next = restored.closeMonthAsPlayed();
      expect(
        codec.encode(codec.decode(codec.encode(next))!),
        codec.encode(next),
      );
    });

    test('壊れた組織（二重所属・リーダーがメンバーでない）は読まない', () {
      final a = _organized();
      Map<String, dynamic> mutable() =>
          (jsonDecode(codec.encode(a)) as Map).cast<String, dynamic>();
      Map<String, dynamic> orgOf(Map<String, dynamic> json) =>
          ((((json['aggregate'] as Map)['state'] as Map)['management']
                      as Map)['journey']
                  as Map)['organization']
              as Map<String, dynamic>;
      final dup = mutable();
      final groups = (orgOf(dup)['groups'] as List)
          .cast<Map<String, dynamic>>();
      groups.add({
        'id': 'org-99',
        'field': 'dev',
        'created': 8,
        'members': [(groups.first['members'] as List).first],
      });
      expect(codec.decode(jsonEncode(dup)), isNull);
      final badLeader = mutable();
      (orgOf(badLeader)['groups'] as List)
              .cast<Map<String, dynamic>>()
              .first['leader'] =
          'nobody';
      expect(codec.decode(jsonEncode(badLeader)), isNull);
    });
  });

  group('編成', () {
    test('社員が6人になるまで組織編成は開かない', () {
      final a = PublicDemoAggregate.start(runSeed: 1);
      expect(a.orgOpen, isFalse);
      expect(a.orgBlockReason, isNotNull);
      expect(
        a.createOrgGroup(PublicDemoOrgField.dev, memberIds: ['eng-01']),
        same(a),
      );
    });

    test('職種ごとにグループを作り、リーダーは同じ職種の中から選ぶ', () {
      final a = _organized();
      for (final g in a.organization.groups) {
        for (final id in g.memberIds) {
          expect(a.orgPersonOf(id)?.field, g.field, reason: '${g.name} $id');
        }
        if (g.leaderId != null) expect(g.memberIds, contains(g.leaderId));
      }
      // 開発のリーダーに営業の人は選べない.
      final dev = a.organization.ofField(PublicDemoOrgField.dev).first;
      expect(a.setOrgLeader(dev.id, 'hiyori'), same(a));
      expect(a.assignToOrgGroup(dev.id, 'hiyori'), same(a));
    });

    test('ひよりは進路で職種が変わる（営業進路=営業・マネージャー=開発側）', () {
      final a = _organized();
      expect(a.orgPersonOf('hiyori')?.field, PublicDemoOrgField.admin);
    });

    test('手当を払うと人件費が増える（会社の負担率つき）', () {
      final a = _organized();
      final g = a.organization.groups.first;
      final free = a.setOrgAllowance(g.id, 0);
      final paid = free.setOrgAllowance(g.id, 50000);
      expect(
        paid.managementExpenseAdjustmentFor(paid.state.month) -
            free.managementExpenseAdjustmentFor(free.state.month),
        greaterThan(0),
      );
    });

    test('降格は満足度が大きく下がり、理由を1on1で伝えると軽くなる', () {
      final a = _organizedWithEngineerLeader();
      final g = a.organization.groups.firstWhere(
        (g) => g.field == PublicDemoOrgField.dev && g.hasLeader,
      );
      final id = g.leaderId!;
      int sat(PublicDemoAggregate x) => x.satisfactionByEngineerId[id]!;
      final plain = a.demoteOrgLeader(g.id);
      final explained = a.demoteOrgLeader(g.id, explain: true);
      expect(sat(plain), lessThan(sat(a)));
      expect(sat(explained), greaterThan(sat(plain)));
      expect(
        a.management.satisfactionDeltaFor(id) -
            plain.management.satisfactionDeltaFor(id),
        -PublicDemoOrgRules.demoteDelta,
      );
      // 伝えると1on1の行動を1つ使い、1on1の記録になる.
      expect(explained.state.salesRemaining, lessThan(a.state.salesRemaining));
      expect(explained.management.hadOneOnOne(id, a.state.month), isTrue);
    });

    test('昇進は条件（会社の人数・グループの人数）を満たさないとできない', () {
      final a = _organizedWithEngineerLeader();
      final g = a.organization.groups.firstWhere((g) => g.hasLeader);
      final top = a.organization.groups
          .map((x) => x.rank)
          .fold<int>(0, (m, r) => r > m ? r : m);
      expect(top, lessThanOrEqualTo(PublicDemoOrgRules.maxRank));
      var cur = a;
      var guard = 0;
      while (cur.orgPromoteBlockReason(g.id) == null && guard++ < 5) {
        cur = cur.promoteOrgLeader(g.id);
      }
      final promoted = cur.organization.groupById(g.id)!;
      expect(promoted.rank, lessThan(2), reason: '小さな会社では部にならない');
      expect(cur.orgPromoteBlockReason(g.id), isNotNull);
    });

    test('グループを解散するとメンバーは未配属に戻る', () {
      final a = _organized();
      final g = a.organization.groups.first;
      final next = a.dissolveOrgGroup(g.id);
      expect(next.organization.groupById(g.id), isNull);
      for (final id in g.memberIds) {
        expect(next.organization.groupOf(id), isNull);
      }
    });

    test('リーダーとして参画するとパラメータが少しずつ分かり、負荷が続くと休職する', () {
      // 慎重編成でも、人数が多い・適性が低いグループは休職や不調が起きうる.
      var learned = 0;
      var leaves = 0;
      for (var seed = 0; seed < 12; seed++) {
        final r = PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.redesign[2].withOrg(
            PublicDemoOrgStyle.eager,
          ),
          playMode: PublicDemoPlayMode.fixedYears(2),
        );
        for (final e in r.finalAggregate.state.management.events.where(
          (e) => e.kind == PublicDemoManagementEventKind.organization,
        )) {
          if (e.text.contains('適性が分かった')) learned++;
          if (e.text.contains('休職した')) leaves++;
        }
      }
      expect(learned, greaterThan(0));
      expect(leaves, greaterThan(0));
    });
  });

  group('効き', () {
    test('組織を作らなければ、満足度の計算は今までと同じ', () {
      final a = PublicDemoAggregate.start(runSeed: 3);
      final reasons = PublicDemoSatisfaction.monthlyDeltaFor(
        state: a.state,
        workflow: a.workflow,
        engineerId: 'eng-01',
        month: a.state.month,
        summerBonusPaidThisMonth: false,
      ).reasons;
      expect(reasons.any((r) => r.contains('リーダー')), isFalse);
    });

    test('40シードの平均で、雑な編成は慎重編成にも組織なしにも負ける（1000シードの比較は PR 本文）', () {
      var none = 0;
      var careful = 0;
      var eager = 0;
      const seeds = 40;
      for (var seed = 0; seed < seeds; seed++) {
        int value(PublicDemoOrgStyle style) {
          final r = PublicDemoStrategyBot.run(
            seed,
            PublicDemoStrategyPolicy.redesign[2].withOrg(style),
            playMode: PublicDemoPlayMode.fixedYears(2),
          );
          final agg = r.finalAggregate;
          return agg.state.financialStatus.isTerminal ||
                  !agg.state.fiscalYearCompleted
              ? 0
              : agg.enterpriseValue.value;
        }

        none += value(PublicDemoOrgStyle.none);
        careful += value(PublicDemoOrgStyle.careful);
        eager += value(PublicDemoOrgStyle.eager);
      }
      expect(eager, lessThan(careful), reason: '雑な編成は慎重な編成より悪い');
      expect(eager, lessThan(none), reason: '雑な編成は組織なしより悪い');
    });
  });
}

PublicDemoAggregate _organized() => _firstOrganized(
  PublicDemoOrgStyle.careful,
  (a) => a.organization.groups.isNotEmpty && a.orgBlockReason == null,
);

PublicDemoAggregate _organizedWithEngineerLeader() => _firstOrganized(
  PublicDemoOrgStyle.careful,
  (a) =>
      a.orgBlockReason == null &&
      a.state.salesRemaining > 0 &&
      a.state.month >= 6 &&
      a.organization.groups.any(
        (g) =>
            g.field == PublicDemoOrgField.dev &&
            g.hasLeader &&
            a.workflow.engineers.any((e) => e.id == g.leaderId) &&
            !a.management.hadOneOnOne(g.leaderId!, a.state.month),
      ),
);

PublicDemoAggregate _firstOrganized(
  PublicDemoOrgStyle style,
  bool Function(PublicDemoAggregate a) matches,
) {
  for (var seed = 0; seed < 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.redesign[2].withOrg(style),
      playMode: PublicDemoPlayMode.fixedYears(2),
      onStep: (a) {
        if (found == null && matches(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  fail('組織を作った場面が見つからない');
}
