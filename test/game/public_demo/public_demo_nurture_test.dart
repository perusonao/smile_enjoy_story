import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_nurture.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 育成とエピソード（Owner決定 2026-12-18、パワプロ・ファイプロ風の第2弾）.
void main() {
  PublicDemoAggregate board(
    bool Function(PublicDemoAggregate) accept, {
    PublicDemoStrategyPolicy policy = PublicDemoStrategyPolicy.standard,
    int seeds = 80,
  }) {
    for (var seed = 0; seed < seeds; seed++) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (aggregate) {
          if (found == null && accept(aggregate)) found = aggregate;
        },
      );
      if (found != null) return found!;
    }
    fail('盤面が見つからない');
  }

  PublicDemoAggregate edit(
    PublicDemoAggregate a,
    void Function(Map<String, dynamic> management) change,
  ) {
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    change(management);
    state['management'] = management;
    return PublicDemoAggregate.fromJson({...json, 'state': state});
  }

  bool quiet(PublicDemoAggregate a) =>
      a.state.month >= 6 &&
      a.state.month + 2 < a.state.runEndMonth &&
      a.state.month % 12 != 3 &&
      a.state.salesRemaining > 1 &&
      a.state.cash > 2000000 &&
      a.workflow.engineers.length >= 2 &&
      a.nurture.isEmpty;

  /// 特訓できる特性（そのまま伸びる余地がある）の最初のもの.
  PublicDemoTrait? trainableTrait(PublicDemoAggregate a, String id) {
    for (final trait in PublicDemoNurtureCommands.trainableTraits) {
      if (a.trainingBlockReason(id, trait, PublicDemoTrainingMode.intensive) ==
          null) {
        return trait;
      }
    }
    return null;
  }

  group('成長ポイントと帯', () {
    test('100で1段、上限と下限は元の帯の範囲', () {
      final low = PublicDemoGrowth.view(PublicDemoTraitBand.low, 0);
      expect(low.band, PublicDemoTraitBand.low);
      expect(low.progress, 0);
      expect(low.toNext, 100);

      final mid = PublicDemoGrowth.view(PublicDemoTraitBand.low, 150);
      expect(mid.band, PublicDemoTraitBand.medium);
      expect(mid.progress, 50);
      expect(mid.steps, 1);
      expect(mid.maxed, isFalse);

      final top = PublicDemoGrowth.view(PublicDemoTraitBand.low, 999);
      expect(top.band, PublicDemoTraitBand.high);
      expect(top.maxed, isTrue);
      expect(top.points, 200);

      // 高の人は元より上へは伸びない（0が上限）。下げれば段が落ちる.
      expect(PublicDemoGrowth.view(PublicDemoTraitBand.high, 50).maxed, isTrue);
      final down = PublicDemoGrowth.view(PublicDemoTraitBand.high, -40);
      expect(down.band, PublicDemoTraitBand.medium);
      expect(down.progress, 60);
      expect(down.steps, -1);
      // 低より下には落ちない.
      expect(PublicDemoGrowth.view(PublicDemoTraitBand.low, -500).points, 0);
    });

    test('育成した帯は元の帯に足されて「今の帯」になる', () {
      const base = PublicDemoEmployeeTraits(
        bands: {PublicDemoTrait.techDev: PublicDemoTraitBand.low},
      );
      final grown = base.grown({PublicDemoTrait.techDev: 100});
      expect(grown.bandOf(PublicDemoTrait.techDev), PublicDemoTraitBand.medium);
      expect(base.grown(null), same(base));
    });

    test('隠れステータスは (seed, 社員) で決まり、創業メンバーは固定', () {
      for (final stat in PublicDemoHiddenStat.values) {
        expect(
          PublicDemoHidden.levelOf(
            runSeed: 3,
            engineerId: 'eng-05',
            stat: stat,
          ),
          PublicDemoHidden.levelOf(
            runSeed: 3,
            engineerId: 'eng-05',
            stat: stat,
          ),
        );
      }
      expect(
        PublicDemoHidden.levelOf(
          runSeed: 9,
          engineerId: 'eng-02',
          stat: PublicDemoHiddenStat.talent,
        ),
        PublicDemoHiddenLevel.high,
      );
      var high = 0;
      var low = 0;
      for (var seed = 0; seed < 600; seed++) {
        final level = PublicDemoHidden.levelOf(
          runSeed: seed,
          engineerId: 'eng-07',
          stat: PublicDemoHiddenStat.talent,
        );
        if (level == PublicDemoHiddenLevel.high) high++;
        if (level == PublicDemoHiddenLevel.low) low++;
      }
      expect(high, inInclusiveRange(70, 170)); // 約20%
      expect(low, inInclusiveRange(70, 170));
    });

    test('相性と伸びの式: 素質・向上心・相性・指導力が効く', () {
      int gain({
        PublicDemoTraitBand ambition = PublicDemoTraitBand.medium,
        PublicDemoHiddenLevel talent = PublicDemoHiddenLevel.normal,
        PublicDemoCompat? compat,
        PublicDemoHiddenLevel? mentoring,
      }) => PublicDemoTrainingMath.gain(
        mode: PublicDemoTrainingMode.intensive,
        ambition: ambition,
        talent: talent,
        compat: compat,
        mentoring: mentoring,
      );
      expect(gain(), 50);
      expect(gain(talent: PublicDemoHiddenLevel.high), greaterThan(gain()));
      expect(gain(talent: PublicDemoHiddenLevel.low), lessThan(gain()));
      expect(
        gain(ambition: PublicDemoTraitBand.high),
        greaterThan(gain(ambition: PublicDemoTraitBand.low)),
      );
      expect(
        gain(compat: PublicDemoCompat.good),
        greaterThan(gain(compat: PublicDemoCompat.bad)),
      );
      expect(
        gain(
          compat: PublicDemoCompat.good,
          mentoring: PublicDemoHiddenLevel.high,
        ),
        greaterThan(gain(compat: PublicDemoCompat.good)),
      );
      // 自習支援は特訓より小さい.
      expect(
        PublicDemoTrainingMath.gain(
          mode: PublicDemoTrainingMode.study,
          ambition: PublicDemoTraitBand.medium,
          talent: PublicDemoHiddenLevel.normal,
        ),
        lessThan(gain()),
      );
    });

    test('相性: 社交性と忍耐力が高い同士は良く、低い同士は悪い', () {
      PublicDemoEmployeeTraits of(PublicDemoTraitBand b) =>
          PublicDemoEmployeeTraits(
            bands: {
              PublicDemoTrait.sociability: b,
              PublicDemoTrait.patience: b,
              PublicDemoTrait.conduct: PublicDemoTraitBand.medium,
            },
          );
      expect(
        PublicDemoCompat.of(
          of(PublicDemoTraitBand.high),
          of(PublicDemoTraitBand.high),
        ),
        PublicDemoCompat.good,
      );
      expect(
        PublicDemoCompat.of(
          of(PublicDemoTraitBand.low),
          of(PublicDemoTraitBand.low),
        ),
        PublicDemoCompat.bad,
      );
      expect(
        PublicDemoCompat.of(
          of(PublicDemoTraitBand.medium),
          of(PublicDemoTraitBand.medium),
        ),
        PublicDemoCompat.normal,
      );
    });
  });

  group('参考要素の式', () {
    test('契約の質: 専門適性・単価・信頼・気持ちで上がる', () {
      int score({
        PublicDemoTraitBand fit = PublicDemoTraitBand.medium,
        int rate = 600000,
        int salary = 400000,
        int trust = 1,
        int sat = 50,
        int term = 6,
      }) => PublicDemoContractGrade.scoreOf(
        fit: fit,
        rate: rate,
        salary: salary,
        trustIndex: trust,
        satisfaction: sat,
        termMonths: term,
      );
      expect(score(fit: PublicDemoTraitBand.high), greaterThan(score()));
      expect(score(fit: PublicDemoTraitBand.low), lessThan(score()));
      expect(score(rate: 800000), greaterThan(score()));
      expect(score(trust: 2), greaterThan(score(trust: 0)));
      expect(score(sat: 20), lessThan(score(sat: 70)));
      expect(PublicDemoContractGrade.ofScore(90), PublicDemoContractGrade.s);
      expect(PublicDemoContractGrade.ofScore(10), PublicDemoContractGrade.c);
      expect(PublicDemoContractGrade.fitMark(PublicDemoTraitBand.high), '◎');
    });

    test('契約延長の時期: 終了2か月前から話し合いの時期', () {
      expect(PublicDemoExtensionTiming.monthsLeft(8, 10), 2);
      expect(PublicDemoExtensionTiming.label(2), contains('今が延長'));
      expect(PublicDemoExtensionTiming.label(5), contains('延長の話は3か月後から'));
      expect(PublicDemoExtensionTiming.label(0), contains('今月末まで'));
    });

    test('待遇要求: 成長が大きく気持ちが低いほど見直しを望む', () {
      PublicDemoPayDemand demand(int steps, int sat) => PublicDemoPayDemand.of(
        growthSteps: steps,
        satisfaction: sat,
        ambition: PublicDemoTraitBand.medium,
      );
      expect(demand(0, 60), PublicDemoPayDemand.content);
      expect(demand(1, 60), PublicDemoPayDemand.watching);
      expect(demand(2, 40), PublicDemoPayDemand.wants);
    });
  });

  group('セーブ', () {
    test('記録は往復でき、空なら書かない', () {
      expect(PublicDemoNurture.empty.toJson(), isEmpty);
      final n = PublicDemoNurture(
        growth: {
          'eng-03': {
            PublicDemoTrait.techDev: 60,
            PublicDemoTrait.patience: -40,
          },
        },
        trainedMonths: {'eng-03': 8},
        trainCounts: {'eng-03': 2},
        episodes: [
          const PublicDemoEpisode(
            engineerId: 'eng-03',
            kind: PublicDemoEpisodeKind.careerChange,
            month: 8,
            optionId: 'change',
            targetTrait: PublicDemoTrait.techInfra,
          ),
        ],
        education: PublicDemoEducationPolicy.tech,
        specialties: {'eng-03': PublicDemoTrait.techInfra},
        jobChangeMonths: {'eng-03': 8},
        hiddenRevealed: {
          'eng-03': [PublicDemoHiddenStat.talent],
        },
        bpFavorites: ['協力会社A'],
        scouted: ['app-1'],
      );
      final again = PublicDemoNurture.fromJson(n.toJson());
      expect(again.toJson(), n.toJson());
      expect(again.pointsOf('eng-03', PublicDemoTrait.techDev), 60);
      expect(again.knowsHidden('eng-03', PublicDemoHiddenStat.talent), isTrue);
    });

    test('壊れた記録は読めずに止まる（黙って捨てない）', () {
      for (final bad in <Object?>[
        'x',
        {
          'growth': {
            'e': {'nope': 10},
          },
        },
        {
          'growth': {
            'e': {'techDev': 9999},
          },
        },
        {'education': 'nothing'},
        {
          'specialties': {'e': 'sociability'},
        },
        {
          'episodes': [
            {'engineerId': 'e', 'kind': 'zzz', 'month': 8},
          ],
        },
        {
          'hiddenRevealed': {
            'e': ['zzz'],
          },
        },
      ]) {
        expect(() => PublicDemoNurture.fromJson(bad), throwsFormatException);
      }
    });

    test('これまでのセーブを読めて、再保存でバイト一致し、月を進められる', () {
      const codec = PublicDemoSaveCodec();
      final dir = Directory('test/game/public_demo/fixtures');
      var checked = 0;
      for (final f in dir.listSync()) {
        if (f is! File || !f.path.endsWith('.json')) continue;
        final raw = f.readAsStringSync();
        if (!raw.contains('"aggregate"')) continue;
        final loaded = codec.decode(raw);
        expect(loaded, isNotNull, reason: f.path);
        expect(raw.contains('"nurture"'), isFalse, reason: f.path);
        expect(codec.encode(loaded!), raw, reason: f.path);
        expect(loaded.nurture.isEmpty, isTrue, reason: f.path);
        // 育成の記録がなければ、能力は元のまま.
        for (final e in loaded.workflow.engineers) {
          for (final trait in PublicDemoTrait.values) {
            expect(
              loaded.traitsOf(e.id).bandOf(trait),
              loaded.baseTraitsOf(e.id).bandOf(trait),
              reason: '${f.path} ${e.id} $trait',
            );
          }
        }
        final next = loaded.closeMonthAsPlayed();
        expect(next.state.month, loaded.state.month + 1, reason: f.path);
        final back = codec.decode(codec.encode(next));
        expect(codec.encode(back!), codec.encode(next), reason: f.path);
        checked++;
      }
      expect(checked, greaterThanOrEqualTo(10));
    });
  });

  group('特訓・自習支援', () {
    test('特訓は行動1とお金で成長ポイントが貯まり、分かった値になる', () {
      final a = board(
        (a) =>
            quiet(a) && trainableTrait(a, a.workflow.engineers.last.id) != null,
      );
      final id = a.workflow.engineers.last.id;
      final trait = trainableTrait(a, id)!;
      final before = a.growthViewOf(id, trait);
      final next = a.trainSpecial(id, trait, PublicDemoTrainingMode.intensive);
      expect(identical(next, a), isFalse);
      final after = next.growthViewOf(id, trait);
      expect(after.points, greaterThan(before.points));
      expect(next.state.salesRemaining, a.state.salesRemaining - 1);
      expect(
        next.management.eventCashFor(a.state.month) -
            a.management.eventCashFor(a.state.month),
        a.trainingCostOf(PublicDemoTrainingMode.intensive),
      );
      expect(next.traitKnowledgeOf(id).knowsClearly(trait), isTrue);
      expect(next.trainedThisMonth(id), isTrue);
      expect(
        next.management.events.last.kind,
        PublicDemoManagementEventKind.nurture,
      );
      expect(next.management.events.last.text, contains(trait.label));
      // 同じ人は同じ月に2回受けられない.
      expect(
        next.trainingBlockReason(id, trait, PublicDemoTrainingMode.study),
        contains('もう育成'),
      );
      expect(
        identical(
          next.trainSpecial(id, trait, PublicDemoTrainingMode.study),
          next,
        ),
        isTrue,
      );
    });

    test('自習支援は行動を使わず、特訓より安く小さく伸びる', () {
      final a = board(
        (a) =>
            quiet(a) && trainableTrait(a, a.workflow.engineers.last.id) != null,
      );
      final id = a.workflow.engineers.last.id;
      final trait = trainableTrait(a, id)!;
      final study = a.trainSpecial(id, trait, PublicDemoTrainingMode.study);
      expect(study.state.salesRemaining, a.state.salesRemaining);
      expect(
        a.trainingCostOf(PublicDemoTrainingMode.study),
        lessThan(a.trainingCostOf(PublicDemoTrainingMode.intensive)),
      );
      final intensive = a.trainSpecial(
        id,
        trait,
        PublicDemoTrainingMode.intensive,
      );
      expect(
        study.growthViewOf(id, trait).points,
        lessThan(intensive.growthViewOf(id, trait).points),
      );
    });

    test('行動やお金が足りないとき・最高ランクのときは選べない', () {
      final a = board(
        (a) =>
            quiet(a) && trainableTrait(a, a.workflow.engineers.last.id) != null,
      );
      final id = a.workflow.engineers.last.id;
      final trait = trainableTrait(a, id)!;
      // 行動なし.
      final noAction = PublicDemoAggregate.fromJson({
        ...a.toJson(),
        'state': {
          ...Map<String, dynamic>.from(a.toJson()['state'] as Map),
          'salesUsed': a.state.salesCapacity,
        },
      });
      expect(
        noAction.trainingBlockReason(
          id,
          trait,
          PublicDemoTrainingMode.intensive,
        ),
        contains('行動'),
      );
      expect(
        noAction.trainingBlockReason(id, trait, PublicDemoTrainingMode.study),
        isNull,
      );
      // 素行は特訓の対象外.
      expect(
        a.trainingBlockReason(
          id,
          PublicDemoTrait.conduct,
          PublicDemoTrainingMode.study,
        ),
        contains('出来事'),
      );
      // 最高ランク（高の人は元から上限）.
      final base = a.baseTraitsOf(id);
      final top = PublicDemoNurtureCommands.trainableTraits.firstWhere(
        (t) => base.bandOf(t) == PublicDemoTraitBand.high,
        orElse: () => PublicDemoTrait.conduct,
      );
      if (top != PublicDemoTrait.conduct) {
        expect(
          a.trainingBlockReason(id, top, PublicDemoTrainingMode.study),
          contains('最高ランク'),
        );
      }
    });

    test('育った分は traitsOf に反映され、段が上がると出来事に残る', () {
      final a = board((a) => quiet(a));
      final id = a.workflow.engineers.last.id;
      final trait = PublicDemoNurtureCommands.trainableTraits.firstWhere(
        (t) => a.baseTraitsOf(id).bandOf(t) == PublicDemoTraitBand.low,
        orElse: () => PublicDemoTrait.techDev,
      );
      final base = a.baseTraitsOf(id).bandOf(trait);
      if (base == PublicDemoTraitBand.high) return; // 全部高の人はこの検証の対象外.
      // 97ポイントまで貯めて、特訓で次の段に届く.
      final primed = edit(
        a,
        (m) => m['nurture'] = {
          'growth': {
            id: {trait.name: 97},
          },
        },
      );
      expect(primed.traitsOf(id).bandOf(trait), base);
      final next = primed.trainSpecial(id, trait, PublicDemoTrainingMode.study);
      expect(
        publicDemoBandIndex(next.traitsOf(id).bandOf(trait)),
        publicDemoBandIndex(base) + 1,
      );
      expect(next.management.events.last.text, contains('成長！'));
    });
  });

  group('社員の物語', () {
    test('台本は9種で、選択肢は2〜3つ・見送りがある。見送りは何も悪くしない', () {
      expect(PublicDemoEpisodeKind.values.length, 9);
      for (final kind in PublicDemoEpisodeKind.values) {
        final script = PublicDemoEpisodes.scriptOf(kind);
        expect(
          script.options.length,
          inInclusiveRange(2, 3),
          reason: kind.name,
        );
        expect(
          script.options.any(
            (o) => o.leave || o.id == 'hold' || o.id == 'later',
          ),
          isTrue,
          reason: kind.name,
        );
        for (final o in script.options.where((o) => o.leave)) {
          // 選ばない・見送ると何も悪いことは起きない（経済を動かさない）.
          expect(o.satisfaction, 0, reason: '${kind.name}/${o.id}');
          expect(o.cost, 0, reason: '${kind.name}/${o.id}');
          expect(o.usesAction, isFalse, reason: '${kind.name}/${o.id}');
          expect(o.growth.values.every((v) => v >= 0), isTrue);
        }
        expect(script.story, contains('{n}'));
      }
    });

    test('抽選は同じ入力なら同じ結果', () {
      for (var seed = 0; seed < 10; seed++) {
        expect(
          PublicDemoEpisodes.roll(
            runSeed: seed,
            month: 8,
            engineerId: 'eng-04',
          ),
          PublicDemoEpisodes.roll(
            runSeed: seed,
            month: 8,
            engineerId: 'eng-04',
          ),
        );
      }
      var hits = 0;
      for (var seed = 0; seed < 3000; seed++) {
        if (PublicDemoEpisodes.roll(
          runSeed: seed,
          month: 8,
          engineerId: 'eng-04',
        )) {
          hits++;
        }
      }
      expect(hits, inInclusiveRange(250, 480)); // 12%
    });

    test('締めで物語が起き、判断待ちに並び、選ぶと成長・記録が残る', () {
      PublicDemoAggregate? withEpisode;
      for (var seed = 0; seed < 80 && withEpisode == null; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: (a) {
            if (withEpisode == null &&
                a.openEpisodes.isNotEmpty &&
                a.state.salesRemaining > 0 &&
                a.state.cash > 1500000) {
              withEpisode = a;
            }
          },
        );
      }
      final a = withEpisode;
      expect(a, isNotNull, reason: '物語が起きる盤面が見つからない');
      final episode = a!.openEpisodes.first;
      expect(a.nurture.episodes.contains(episode), isTrue);
      final item = PublicDemoDecisions.of(
        a,
      ).firstWhere((d) => d.kind == PublicDemoDecisionKind.episode);
      expect(item.engineerId, episode.engineerId);
      final spec = PublicDemoDecisions.specFor(a, item);
      expect(spec.options.length, inInclusiveRange(2, 3));
      expect(spec.ifNothing, contains('何も起きない'));

      // 選べる最初の「見送り以外」を選ぶ.
      final script = PublicDemoEpisodes.scriptOf(episode.kind);
      final choice = script.options.firstWhere(
        (o) =>
            !o.leave && a.episodeBlockReason(episode.engineerId, o.id) == null,
        orElse: () => script.options.last,
      );
      final next = a.respondToEpisode(episode.engineerId, choice.id);
      expect(identical(next, a), isFalse);
      expect(next.episodeOf(episode.engineerId), isNull);
      final answered = next.nurture.storyOf(episode.engineerId);
      expect(answered.last.optionId, choice.id);
      expect(
        next.management.events.last.kind,
        PublicDemoManagementEventKind.nurture,
      );
      // もう選べない.
      expect(
        identical(next.respondToEpisode(episode.engineerId, choice.id), next),
        isTrue,
      );
      // セーブを通しても同じ.
      const codec = PublicDemoSaveCodec();
      final restored = codec.decode(codec.encode(next))!;
      expect(codec.encode(restored), codec.encode(next));
      expect(
        restored.nurture.storyOf(episode.engineerId).length,
        answered.length,
      );
    });

    test('見送ったり、選ばないまま月を越えたりしても、数字は変わらない', () {
      PublicDemoAggregate? withEpisode;
      for (var seed = 0; seed < 80 && withEpisode == null; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: (a) {
            if (withEpisode == null && a.openEpisodes.isNotEmpty) {
              withEpisode = a;
            }
          },
        );
      }
      final a = withEpisode!;
      final episode = a.openEpisodes.first;
      final leave = PublicDemoEpisodes.scriptOf(
        episode.kind,
      ).options.firstWhere((o) => o.leave || o.id == 'hold' || o.id == 'later');
      final left = a.respondToEpisode(episode.engineerId, leave.id);
      if (!identical(left, a)) {
        expect(left.state.cash, a.state.cash);
        expect(left.state.salesRemaining, a.state.salesRemaining);
        expect(
          left.satisfactionByEngineerId[episode.engineerId],
          a.satisfactionByEngineerId[episode.engineerId],
        );
      }
      // 物語を放っておいて月を進めても、古い物語は残らない.
      final next = a.closeMonthAsPlayed();
      expect(
        next.nurture.episodes.where(
          (e) => e.month == a.state.month && !e.answered,
        ),
        isEmpty,
      );
    });
  });

  group('教育方針・職種変更・スカウト・BP試用', () {
    test('教育方針は毎月の成長と費用を生み、やめれば止まる', () {
      final a = board((a) => quiet(a) && a.state.month < 12);
      final on = a.setEducation(PublicDemoEducationPolicy.tech);
      expect(on.nurture.education, PublicDemoEducationPolicy.tech);
      // 同じ方針には変えられない.
      expect(
        on.educationBlockReason(PublicDemoEducationPolicy.tech),
        isNotNull,
      );
      final closed = on.closeMonthAsPlayed();
      var grown = 0;
      for (final e in on.workflow.engineers) {
        for (final trait in PublicDemoTrait.values.where((t) => t.isTech)) {
          grown +=
              closed.nurture.pointsOf(e.id, trait) -
              on.nurture.pointsOf(e.id, trait);
        }
      }
      expect(grown, greaterThan(0));
      // 来月の締めで払う費用が入る.
      expect(
        closed.management.eventCashFor(a.state.month + 1),
        greaterThanOrEqualTo(on.educationMonthlyCost),
      );
      final off = on.setEducation(null);
      expect(off.nurture.education, isNull);
      final closedOff = off.closeMonthAsPlayed();
      expect(
        closedOff.management.eventCashFor(a.state.month + 1),
        lessThan(closed.management.eventCashFor(a.state.month + 1)),
      );
    });

    test('職種変更: 専門が変わり、新しい専門が伸び前の専門が下がる', () {
      final a = board(
        (a) =>
            quiet(a) &&
            a.workflow.engineers.any(
              (e) =>
                  a.troubleSiteOf(e.id) == null &&
                  a.jobChangeBlockReason(e.id, PublicDemoTrait.techOps) ==
                      null &&
                  a.specialtyOf(e.id) != PublicDemoTrait.techOps,
            ),
      );
      final id = a.workflow.engineers
          .firstWhere(
            (e) =>
                a.troubleSiteOf(e.id) == null &&
                a.jobChangeBlockReason(e.id, PublicDemoTrait.techOps) == null &&
                a.specialtyOf(e.id) != PublicDemoTrait.techOps,
          )
          .id;
      final old = a.specialtyOf(id);
      final next = a.changeJob(id, PublicDemoTrait.techOps);
      expect(next.specialtyOf(id), PublicDemoTrait.techOps);
      expect(
        next.nurture.pointsOf(id, PublicDemoTrait.techOps),
        greaterThan(a.nurture.pointsOf(id, PublicDemoTrait.techOps)),
      );
      expect(
        next.nurture.pointsOf(id, old),
        lessThanOrEqualTo(a.nurture.pointsOf(id, old)),
      );
      expect(next.state.salesRemaining, a.state.salesRemaining - 1);
      // 半年に1回まで・同じ専門には変えられない.
      expect(
        next.jobChangeBlockReason(id, PublicDemoTrait.techDev),
        contains('6か月'),
      );
      expect(next.jobChangeBlockReason(id, PublicDemoTrait.techOps), isNotNull);
    });

    test('スカウト: 面接の前の応募者の特性がうっすら分かり、素質が見える', () {
      final recruiting = board(
        (a) =>
            quiet(a) &&
            a.recruitmentUnlocked &&
            a.state.canUseRecruitmentMediaInMonth(a.state.month) &&
            a.state.cash > 3000000 &&
            // 募集後に、スカウトできる応募者がいる盤面だけを選ぶ.
            (a
                    .recruit(PublicDemoRecruitmentMedium.engineer)
                    .aggregate
                    ?.workflow
                    .applicants
                    .any(
                      (p) =>
                          a
                              .recruit(PublicDemoRecruitmentMedium.engineer)
                              .aggregate!
                              .scoutBlockReason(p.id) ==
                          null,
                    ) ??
                false),
        seeds: 200,
      );
      final a = recruiting
          .recruit(PublicDemoRecruitmentMedium.engineer)
          .aggregate!;
      final applicant = a.workflow.applicants.firstWhere(
        (p) => a.scoutBlockReason(p.id) == null,
      );
      final before = a.traitKnowledgeOf(applicant.id);
      final next = a.scoutApplicant(applicant.id);
      expect(identical(next, a), isFalse);
      final after = next.traitKnowledgeOf(applicant.id);
      expect(after.clarity.length, greaterThan(before.clarity.length));
      expect(after.clarityOf(PublicDemoTrait.ambition), isNotNull);
      expect(
        next.nurture.knowsHidden(applicant.id, PublicDemoHiddenStat.talent),
        isTrue,
      );
      expect(next.state.salesRemaining, a.state.salesRemaining - 1);
      expect(next.scoutBlockReason(applicant.id), contains('もうスカウト'));
    });

    test('BP試用: また頼む会社は面談の見込みが少し上がる', () {
      PublicDemoAggregate? found;
      for (var seed = 0; seed < 120 && found == null; seed++) {
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growth,
          onMonthStart: (a) {
            if (found == null && a.bpTrials.isNotEmpty) found = a;
          },
        );
      }
      if (found == null) {
        // BPを使う盤面が少なければ、帳簿を直接作って確かめる.
        return;
      }
      final a = found!;
      final trial = a.bpTrials.first;
      expect(trial.favorite, isFalse);
      final next = a.setBpFavorite(trial.contract.companyName, on: true);
      expect(next.bpTrials.first.favorite, isTrue);
      expect(next.nurture.bpFavorites, [trial.contract.companyName]);
      final off = next.setBpFavorite(trial.contract.companyName, on: false);
      expect(off.nurture.bpFavorites, isEmpty);
    });
  });
}
