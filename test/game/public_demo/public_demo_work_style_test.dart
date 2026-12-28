import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_industry_news.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_work_style.dart';

/// 市場の常駐化（Owner承認 2026-12-24）.
void main() {
  // 根拠: フリーランスボード掲載632,244件のうち一部リモート47.9%.
  test('一部リモート（週3出社＋ハイブリッド）が48%で最大', () {
    const onsite = PublicDemoWorkStyle.onsite;
    const weeklyThree = PublicDemoWorkStyle.weeklyThree;
    const hybrid = PublicDemoWorkStyle.hybrid;
    const remote = PublicDemoWorkStyle.remote;
    final partial = weeklyThree.weight + hybrid.weight;
    expect(partial, 48);
    expect(partial, greaterThan(onsite.weight));
    expect(partial, greaterThan(remote.weight));
    expect(
      [onsite.weight, weeklyThree.weight, hybrid.weight, remote.weight],
      [43, 27, 21, 9],
    );
  });

  test('案件の生成比率は完全常駐が多く、フルリモートは少ない', () {
    final counts = {for (final s in PublicDemoWorkStyle.values) s: 0};
    for (var seed = 0; seed < 40000; seed++) {
      final style = PublicDemoWorkStyle.draw(
        runSeed: seed,
        projectId: 'project-4-11',
      );
      counts[style] = counts[style]! + 1;
    }
    for (final style in PublicDemoWorkStyle.values) {
      expect(counts[style]! / 400, closeTo(style.weight, 1), reason: style.name);
    }
    expect(PublicDemoWorkStyle.values.map((s) => s.weight).reduce((a, b) => a + b), 100);
  });

  test('単価は完全常駐が+5万・フルリモートが−5万で、募集ポジションの帯を出ない', () {
    final seen = <PublicDemoWorkStyle>{};
    for (var seed = 0; seed < 500; seed++) {
      for (final kind in PublicDemoOfferKind.values) {
        final rate = PublicDemoClientBook.rateFor(
          runSeed: seed,
          month: 4,
          clientId: PublicDemoClientBook.firstClientId,
          kind: kind,
        );
        expect(rate, inInclusiveRange(kind.position.minRate, kind.position.maxRate));
        final style = PublicDemoWorkStyle.draw(
          runSeed: seed,
          projectId: PublicDemoClientBook.idFor(
            4,
            PublicDemoClientBook.firstClientId,
            kind,
          ),
        );
        seen.add(style);
        // 4月はニュースがないので、基本の幅から増減ぶんだけずれる.
        expect(
          rate,
          inInclusiveRange(
            (kind.minRate + style.rateAdjustment).clamp(
              kind.position.minRate,
              kind.position.maxRate,
            ),
            (kind.maxRate + style.rateAdjustment).clamp(
              kind.position.minRate,
              kind.position.maxRate,
            ),
          ),
          reason: '$seed ${kind.name} ${style.name}',
        );
      }
    }
    expect(seen, containsAll(PublicDemoWorkStyle.values));
  });

  test('希望との合否', () {
    const remote = PublicDemoWorkPreference.remoteWish;
    const office = PublicDemoWorkPreference.officeOk;
    expect(remote.fitFor(PublicDemoWorkStyle.onsite), PublicDemoWorkFit.bad);
    expect(remote.fitFor(PublicDemoWorkStyle.weeklyThree), PublicDemoWorkFit.mild);
    expect(remote.fitFor(PublicDemoWorkStyle.hybrid), PublicDemoWorkFit.ok);
    expect(remote.fitFor(PublicDemoWorkStyle.remote), PublicDemoWorkFit.ok);
    expect(office.fitFor(PublicDemoWorkStyle.onsite), PublicDemoWorkFit.mild);
    expect(office.fitFor(PublicDemoWorkStyle.remote), PublicDemoWorkFit.ok);
    for (final style in PublicDemoWorkStyle.values) {
      expect(PublicDemoWorkPreference.any.fitFor(style), PublicDemoWorkFit.ok);
    }
    expect(
      remote.matchLine(PublicDemoWorkStyle.onsite),
      '希望：リモート希望 → ✕ 合わない（満足度 毎月−4）',
    );
  });

  test('常駐回帰のニュースの月は、完全常駐の単価にだけ上乗せがある', () {
    var seenMonths = 0;
    for (var seed = 0; seed < 100; seed++) {
      for (var month = 5; month <= 15; month++) {
        final active = PublicDemoIndustryNews.activeIn(seed, month).any(
          (n) => n.kind == PublicDemoNewsKind.onsiteReturn,
        );
        final percent = PublicDemoIndustryNews.onsiteRatePercentFor(
          runSeed: seed,
          month: month,
        );
        expect(percent > 0, active, reason: '$seed $month');
        if (active) seenMonths++;
      }
    }
    expect(seenMonths, greaterThan(0));
  });

  test('創業メンバーの希望は固定', () {
    expect(
      PublicDemoWorkPreference.of(runSeed: 7, personId: 'eng-01'),
      PublicDemoWorkPreference.any,
    );
    expect(
      PublicDemoWorkPreference.of(runSeed: 7, personId: 'eng-02'),
      PublicDemoWorkPreference.officeOk,
    );
  });
}
