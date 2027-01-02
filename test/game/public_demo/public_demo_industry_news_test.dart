// 業界ニュース（Owner決定 2026-12-20）: 月の始まりに1件・影響は数か月・
// 良い悪いが半々・悪いものは対応で軽減・セーブ互換.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_contract.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_industry_news.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _codec = PublicDemoSaveCodec();

/// 条件を満たす最初の月のはじめの盤面（標準ボットの進行から）.
PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  for (var seed = 0; seed < 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

bool _respondable(PublicDemoAggregate a) {
  final item = a.newsThisMonth;
  return item != null &&
      item.kind.canRespond &&
      a.newsResponseBlockReason(item) == null;
}

void main() {
  group('種類と並び', () {
    test('13種で、良い7・悪い6', () {
      expect(PublicDemoNewsKind.values.length, 13);
      expect(PublicDemoNewsKind.good.length, 7);
      expect(PublicDemoNewsKind.bad.length, 6);
    });

    test('見出しと一言（効きの説明）が入っていて、長文ではない', () {
      for (final kind in PublicDemoNewsKind.values) {
        expect(kind.title, isNotEmpty);
        expect(kind.title.length, lessThanOrEqualTo(20), reason: kind.name);
        expect(kind.effectLine, isNotEmpty, reason: kind.name);
        expect(kind.duration, inInclusiveRange(2, 4), reason: kind.name);
      }
    });

    test('悪いニュースは必ず対応で軽減できる効き（案件数か応募）がある', () {
      for (final kind in PublicDemoNewsKind.bad) {
        expect(kind.canRespond, isTrue, reason: kind.name);
      }
    });

    test('4月は出ない・5月から毎月1件・同じシードは何度でも同じ', () {
      for (var seed = 0; seed < 20; seed++) {
        expect(PublicDemoIndustryNews.startingIn(seed, 4), isNull);
        for (var month = 5; month <= 40; month++) {
          final a = PublicDemoIndustryNews.startingIn(seed, month);
          final b = PublicDemoIndustryNews.startingIn(seed, month);
          expect(a, isNotNull);
          expect(a!.kind, b!.kind);
          expect(a.startMonth, month);
        }
      }
    });

    test('2か月ごとに良い1・悪い1（1000シード）、1年（5〜14月）で5対5', () {
      for (var seed = 0; seed < 1000; seed++) {
        var good = 0;
        for (var block = 0; block < 5; block++) {
          final first = PublicDemoIndustryNews.startingIn(seed, 5 + block * 2)!;
          final second = PublicDemoIndustryNews.startingIn(
            seed,
            6 + block * 2,
          )!;
          expect(first.kind.isBad, isNot(second.kind.isBad));
          good += [first, second].where((i) => !i.kind.isBad).length;
        }
        expect(good, 5, reason: 'seed $seed');
      }
    });

    test('1000シードで、良い順・悪い順の両方と13種すべてが出る', () {
      final kinds = <PublicDemoNewsKind>{};
      var goodFirst = 0;
      for (var seed = 0; seed < 1000; seed++) {
        for (var month = 5; month <= 16; month++) {
          kinds.add(PublicDemoIndustryNews.startingIn(seed, month)!.kind);
        }
        if (!PublicDemoIndustryNews.startingIn(seed, 5)!.kind.isBad) {
          goodFirst++;
        }
      }
      expect(kinds.length, 13);
      expect(goodFirst, inInclusiveRange(400, 600));
    });

    test('同じ側のニュースは6件を一巡するまで同じ種類が出ない（正反対を避ける時を除く）', () {
      for (var seed = 0; seed < 100; seed++) {
        final good = <PublicDemoNewsKind>[];
        for (var month = 5; month < 5 + 12; month++) {
          final kind = PublicDemoIndustryNews.startingIn(seed, month)!.kind;
          if (kind.isBad) continue;
          if (good.contains(kind)) {
            // 繰り返すのは、まだ出ていない種類がすべて正反対のときだけ.
            final active = PublicDemoIndustryNews.activeIn(
              seed,
              month,
            ).where((i) => i.startMonth != month);
            for (final unused in PublicDemoNewsKind.good) {
              if (good.contains(unused)) continue;
              expect(
                active.any((i) => i.kind.contradicts(unused)),
                isTrue,
                reason: 'seed $seed month $month ${unused.name}',
              );
            }
          }
          good.add(kind);
        }
      }
    });

    test('正反対のニュースは同時に効かない（景気回復と景気後退など）', () {
      for (var seed = 0; seed < 1000; seed++) {
        for (var month = 5; month <= 40; month++) {
          final active = PublicDemoIndustryNews.activeIn(seed, month);
          for (final a in active) {
            for (final b in active) {
              expect(
                a.kind.contradicts(b.kind),
                isFalse,
                reason: 'seed $seed month $month ${a.kind.name} ${b.kind.name}',
              );
            }
          }
        }
      }
    });
  });

  group('影響が続く月数（終わりが見える）', () {
    test('出た月を含めて duration か月だけ効き、あと何か月が減っていく', () {
      const item = PublicDemoNewsItem(
        kind: PublicDemoNewsKind.recession,
        startMonth: 7,
      );
      expect(item.kind.duration, 4);
      expect(item.monthsLeftIn(6), 0);
      expect(item.monthsLeftIn(7), 4);
      expect(item.monthsLeftIn(8), 3);
      expect(item.monthsLeftIn(10), 1);
      expect(item.monthsLeftIn(11), 0);
      expect(item.lastMonth, 10);
      expect(item.remainingLabel(7), 'あと4か月（〜10月）');
      expect(item.remainingLabel(10), '今月まで');
    });

    test('今月に効くニュースは、出た月が今月から duration 未満の分だけ', () {
      for (var seed = 0; seed < 50; seed++) {
        for (var month = 5; month <= 20; month++) {
          for (final item in PublicDemoIndustryNews.activeIn(seed, month)) {
            expect(item.startMonth, lessThanOrEqualTo(month));
            expect(item.monthsLeftIn(month), greaterThan(0));
          }
          // 今月出たニュースは必ず含まれ、先頭にある.
          expect(
            PublicDemoIndustryNews.activeIn(seed, month).first.startMonth,
            month,
          );
        }
      }
    });
  });

  group('効き方', () {
    test('ニュースがない4月以前は単価・案件数・応募に影響しない', () {
      for (final field in Industry.values) {
        expect(
          PublicDemoIndustryNews.ratePercentFor(
            runSeed: 3,
            month: 4,
            field: field,
          ),
          0,
        );
        expect(
          PublicDemoIndustryNews.offerDeltaFor(
            runSeed: 3,
            month: 4,
            field: field,
          ),
          0,
        );
      }
      expect(PublicDemoIndustryNews.applicantRollFor(runSeed: 3, month: 4), 0);
    });

    test('合計は上限でそろえる（単価 -15〜+18%、案件 ±1、応募 ±35、面談 ±12）', () {
      for (var seed = 0; seed < 300; seed++) {
        for (var month = 5; month <= 30; month++) {
          for (final field in Industry.values) {
            final rate = PublicDemoIndustryNews.ratePercentFor(
              runSeed: seed,
              month: month,
              field: field,
            );
            expect(rate, inInclusiveRange(-15, 18));
            expect(
              PublicDemoIndustryNews.offerDeltaFor(
                runSeed: seed,
                month: month,
                field: field,
              ),
              inInclusiveRange(-1, 1),
            );
          }
          expect(
            PublicDemoIndustryNews.applicantRollFor(
              runSeed: seed,
              month: month,
            ).abs(),
            lessThanOrEqualTo(35),
          );
        }
      }
    });

    test('対応すると、悪いニュースの応募の落ち込みが半分になる（-30 → -15）', () {
      var found = 0;
      for (var seed = 0; seed < 200 && found < 20; seed++) {
        for (var month = 5; month <= 16; month++) {
          final item = PublicDemoIndustryNews.startingIn(seed, month)!;
          if (item.kind != PublicDemoNewsKind.bigHiring) continue;
          final plain = PublicDemoIndustryNews.applicantRollFor(
            runSeed: seed,
            month: month,
          );
          final eased = PublicDemoIndustryNews.applicantRollFor(
            runSeed: seed,
            month: month,
            log: PublicDemoNewsLog(responded: [month]),
          );
          // 重なった別のニュースがあっても、このニュース分だけが 15 点戻る
          // （上限でそろう場合を除く）.
          if (plain > -35 && plain < 35) expect(eased - plain, 15);
          found++;
        }
      }
      expect(found, greaterThan(0));
    });

    test('良いニュースは対応の記録があっても軽減されない（悪いものだけ）', () {
      for (var seed = 0; seed < 100; seed++) {
        final goodMonths = [
          for (var m = 5; m <= 24; m++)
            if (!PublicDemoIndustryNews.startingIn(seed, m)!.kind.isBad) m,
        ];
        final log = PublicDemoNewsLog(responded: goodMonths);
        for (var month = 5; month <= 20; month++) {
          expect(
            PublicDemoIndustryNews.applicantRollFor(
              runSeed: seed,
              month: month,
              log: log,
            ),
            PublicDemoIndustryNews.applicantRollFor(
              runSeed: seed,
              month: month,
            ),
          );
        }
      }
    });
  });

  group('分野の需要: 常に同じ分野が一番ではない（1000シード）', () {
    test('1年（5〜14月）で単価がいちばん上がる分野がシードごとに変わる', () {
      final best = <Industry, int>{};
      // 取引先の分野（その他は取引先にない）.
      const playable = [
        Industry.finance,
        Industry.manufacturing,
        Industry.logistics,
        Industry.publicSector,
        Industry.telecom,
        Industry.ecommerce,
        Industry.healthcare,
      ];
      for (var seed = 0; seed < 1000; seed++) {
        final byField = <Industry, int>{};
        for (final field in playable) {
          byField[field] = [
            for (var month = 5; month <= 14; month++)
              PublicDemoIndustryNews.ratePercentFor(
                runSeed: seed,
                month: month,
                field: field,
              ),
          ].fold(0, (a, b) => a + b);
        }
        final top = byField.values.reduce((a, b) => a > b ? a : b);
        for (final e in byField.entries) {
          if (e.value == top) best[e.key] = (best[e.key] ?? 0) + 1;
        }
      }
      // 7分野すべてが一番になることがあり、一番多い分野でも4割は超えない.
      expect(best.length, 7, reason: '$best');
      final most = best.values.reduce((a, b) => a > b ? a : b);
      expect(most, lessThan(400), reason: '$best');
    });
  });

  group('単価・案件の接続', () {
    test('単価は分野のニュースで動き、4月（ニュースなし）は従来のまま', () {
      const kind = PublicDemoOfferKind.firstEasy;
      int rate(int seed, int month, String id) => PublicDemoClientBook.rateFor(
        runSeed: seed,
        month: month,
        clientId: id,
        kind: kind,
      );
      var higher = 0;
      var lower = 0;
      for (var seed = 0; seed < 200; seed++) {
        for (var month = 5; month <= 14; month++) {
          final pct = PublicDemoIndustryNews.ratePercentFor(
            runSeed: seed,
            month: month,
            field: PublicDemoClientBook.specialtyFieldFor('client-axis-soft'),
          );
          final base = PublicDemoClientBook.rateFor(
            runSeed: seed,
            month: 4,
            clientId: 'client-axis-soft',
            kind: kind,
          );
          expect(base, greaterThan(0));
          final r = rate(seed, month, 'client-axis-soft');
          if (pct > 0) higher++;
          if (pct < 0) lower++;
          // 帯（PG 〜）の中にあり、1万円単位.
          expect(r % 10000, 0);
          expect(
            r,
            inInclusiveRange(kind.position.minRate, kind.position.maxRate),
          );
        }
      }
      expect(higher, greaterThan(0));
      expect(lower, greaterThan(0));
    });

    test('案件数が減る月も、一番通りやすい案件は残る（行き詰まらない）', () {
      for (var seed = 0; seed < 100; seed++) {
        final game = PublicDemoAggregate.initial(runSeed: seed);
        final book = game.management.clientBook;
        for (var month = 5; month <= 16; month++) {
          final ids = book.projectIdsFor(month, runSeed: seed);
          expect(ids, isNotEmpty);
          for (final clientId in book.clientIds) {
            final kinds = book.kindsWithNews(
              clientId,
              month,
              seed,
              PublicDemoNewsLog.empty,
            );
            expect(kinds, isNotEmpty);
            final easiest = book
                .kindsFor(clientId)
                .reduce((a, b) => b.baseChance > a.baseChance ? b : a);
            expect(kinds, contains(easiest));
          }
        }
      }
    });
  });

  group('対応のコマンド', () {
    test('対応すると5万円（今月の締め）だけを使い、行動は使わず、記録が残る', () {
      final game = _scene(_respondable);
      final item = game.newsThisMonth!;
      final before = game.state.salesRemaining;
      final cashDue = game.management.eventCashFor(game.state.month);
      final next = game.respondToNews(item.startMonth);
      expect(next.state.salesRemaining, before);
      expect(
        next.management.eventCashFor(game.state.month),
        cashDue + PublicDemoIndustryNews.responseCost,
      );
      expect(next.newsResponded(item), isTrue);
      expect(next.newsResponseBlockReason(item), '対応済み');
      // 二重には使えない.
      final again = next.respondToNews(item.startMonth);
      expect(again.state.salesRemaining, next.state.salesRemaining);
      expect(PublicDemoIndustryNews.responseCost, 50000);
      expect(
        again.management.eventCashFor(game.state.month),
        next.management.eventCashFor(game.state.month),
      );
      expect(
        next.management.events.last.kind,
        PublicDemoManagementEventKind.industryNews,
      );
    });

    test('良いニュースには対応できない', () {
      final game = _scene(
        (a) => a.newsThisMonth != null && !a.newsThisMonth!.kind.isBad,
      );
      final item = game.newsThisMonth!;
      expect(game.newsResponseBlockReason(item), '対応が要らないニュース');
      expect(
        identical(game.respondToNews(item.startMonth), game) ||
            game.respondToNews(item.startMonth).newsLog.isEmpty,
        isTrue,
      );
    });

    test('対応すると、その月の案件数の減りが外れる（案件が戻る）', () {
      int eased(PublicDemoAggregate a) => a.management.clientBook
          .projectIdsFor(
            a.state.month,
            runSeed: a.runSeed,
            log: PublicDemoNewsLog(responded: [a.newsThisMonth!.startMonth]),
          )
          .length;
      final game = _scene(
        (a) =>
            _respondable(a) &&
            a.newsThisMonth!.kind.offerDelta < 0 &&
            eased(a) > a.partnerProjectIds.length,
      );
      final before = game.partnerProjectIds.length;
      final after = game
          .respondToNews(game.newsThisMonth!.startMonth)
          .partnerProjectIds
          .length;
      expect(after, greaterThan(before));
    });
  });

  group('面談・更新の通りやすさ（分野の需要）', () {
    test('悪いニュースの面談・更新の通りにくさは、対応すると半分になる', () {
      var checked = 0;
      for (var seed = 0; seed < 100 && checked < 10; seed++) {
        for (var month = 5; month <= 14; month++) {
          final item = PublicDemoIndustryNews.startingIn(seed, month)!;
          if (!item.kind.isBad || item.kind.chancePoints == 0) continue;
          final field = item.kind.fields.isEmpty
              ? Industry.finance
              : item.kind.fields.first;
          final plain = PublicDemoIndustryNews.chanceBonusFor(
            runSeed: seed,
            month: month,
            field: field,
          );
          final eased = PublicDemoIndustryNews.chanceBonusFor(
            runSeed: seed,
            month: month,
            field: field,
            log: PublicDemoNewsLog(responded: [month]),
          );
          expect(plain, inInclusiveRange(-12, 12));
          if (plain < 0 && plain > -12) expect(eased, greaterThan(plain));
          checked++;
        }
      }
      expect(checked, greaterThan(0));
    });

    test('更新・単価交渉の見込みは、ニュースの点だけ動く', () {
      int chance(int points) => PublicDemoContract.negotiateChance(
        clientRelation: 60,
        satisfaction: 60,
        salesRepBonus: 0,
        newsPoints: points,
      );
      expect(chance(-8), lessThan(chance(0)));
      expect(chance(5), greaterThan(chance(0)));
      expect(chance(0) - chance(-8), 8);
    });

    test('契約の客先の分野のニュースが、更新の見込みの点になる', () {
      final game = _scene(
        (a) =>
            a.state.month >= 6 &&
            a.workflow.assignments.any((x) => x.hasContractTerm),
      );
      final assignment = game.workflow.assignments.firstWhere(
        (x) => x.hasContractTerm,
      );
      final points = game.renewalNewsPointsFor(assignment);
      expect(points, inInclusiveRange(-12, 12));
    });
  });

  group('セーブ互換', () {
    test('ニュースに対応していない盤面のセーブには industryNews が出ない', () {
      final game = _scene((a) => a.state.month >= 6);
      final text = _codec.encode(game);
      expect(text.contains('industryNews'), isFalse);
      // 読んで書き直してもバイト単位で同じ（以前のセーブは変わらない）.
      expect(_codec.encode(_codec.decode(text)!), text);
    });

    test('対応の記録は往復でき、読み直しても軽減が効いたまま', () {
      final game = _scene(_respondable);
      final item = game.newsThisMonth!;
      final responded = game.respondToNews(item.startMonth);
      final text = _codec.encode(responded);
      expect(text.contains('industryNews'), isTrue);
      final loaded = _codec.decode(text)!;
      expect(loaded.newsLog.responded, [item.startMonth]);
      expect(loaded.partnerProjectIds, responded.partnerProjectIds);
      expect(_codec.encode(loaded), text);
    });

    test('壊れた記録のセーブは読まない（安全に初期化）', () {
      final game = _scene(_respondable);
      final json = (jsonDecode(_codec.encode(game)) as Map)
          .cast<String, dynamic>();
      final state = ((json['aggregate'] as Map)['state'] as Map)
          .cast<String, dynamic>();
      final management = (state['management'] as Map? ?? {})
          .cast<String, dynamic>();
      management['industryNews'] = {
        'responded': ['x'],
      };
      state['management'] = management;
      (json['aggregate'] as Map)['state'] = state;
      expect(_codec.decode(jsonEncode(json)), isNull);
    });
  });
}
