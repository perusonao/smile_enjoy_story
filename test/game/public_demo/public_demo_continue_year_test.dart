import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
  // 体験版を年度末以降も続けるテストプレイ版（SES_TRIAL_UNLIMITED_YEARS=true）の
  // 動きを確かめる. 既定（リリース）は体験版1年.
  setUp(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = true);
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  PublicDemoAggregate finished(int seed, {int continueYears = 1}) =>
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.standard,
        continueYears: continueYears,
      ).finalAggregate;

  test('体験版の年度末から2年目へ進める（現金・社員・参画を引き継ぐ）', () {
    final done = finished(3);
    expect(done.state.fiscalYearCompleted, isTrue);
    expect(done.canContinueToNextYear, isTrue);
    final next = done.continueToNextYear();
    expect(next.state.month, 16);
    expect(next.state.year, 2);
    expect(next.state.fiscalYearCompleted, isFalse);
    expect(next.state.cash, done.state.cash);
    expect(next.state.engineerCount, done.state.engineerCount);
    expect(next.workflow.engineers.length, done.workflow.engineers.length);
    expect(next.state.playMode.kind, PublicDemoPlayModeKind.fixedYears);
    expect(next.state.playMode.years, 2);
    expect(next.state.playMode.yearValues, [done.enterpriseValue.value]);
    expect(next.state.playMode.startCashOf(2), done.state.cash);
    expect(next.canContinueToNextYear, isFalse);
  });

  test('途中や終わったプレイでは進めない', () {
    expect(
      PublicDemoAggregate.initial(runSeed: 1).canContinueToNextYear,
      isFalse,
    );
    final done = finished(3);
    expect(done.continueToNextYear().continueToNextYear().state.month, 16);
  });

  test('2年目を最後まで遊べて、年数別の称号で評価される', () {
    final done = finished(3, continueYears: 2);
    expect(done.state.year, 2);
    expect(
      done.state.fiscalYearCompleted || done.state.isFinanciallyTerminal,
      isTrue,
    );
    if (done.state.fiscalYearCompleted) {
      final title = PublicDemoCompanyTitle.forYearValue(
        done.enterpriseValue.value,
        year: 2,
      );
      expect(title, isNotNull);
      expect(PublicDemoCompanyTitle.sThresholdForYear(2), 32000000);
    }
  });

  test('テスト版では3年上限を超えて5年・10年まで続けられる（セーブ互換あり）', () {
    final done3 = finished(3, continueYears: 3);
    if (done3.state.fiscalYearCompleted) {
      expect(done3.state.year, 3);
      expect(done3.canContinueToNextYear, isTrue);
      final year4 = done3.continueToNextYear();
      expect(year4.state.year, 4);
      expect(year4.state.month, 40);
      expect(year4.state.playMode.years, 4);
    }
    // 5年・10年の fixedYears もクランプされず保存・復元できる.
    final five = PublicDemoPlayMode.fixedYears(5);
    final ten = PublicDemoPlayMode.fixedYears(10);
    expect(five.years, 5);
    expect(five.runEndMonth, PublicDemoCalendar.lastMonthOfYear(5));
    expect(ten.years, 10);
    expect(ten.runEndMonth, PublicDemoCalendar.lastMonthOfYear(10));
    expect(PublicDemoPlayMode.fromJson(five.toJson()), five);
    expect(PublicDemoPlayMode.fromJson(ten.toJson()), ten);
  });

  test('リリース切り替えフラグ（trialUnlimitedYearsForTesting=false）で体験版は1年終了になる', () {
    addTearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);
    PublicDemoPlayMode.trialUnlimitedYearsForTesting = false;
    final done = finished(3);
    expect(done.state.playMode.isTrial, isTrue);
    expect(done.state.fiscalYearCompleted, isTrue);
    expect(done.canContinueToNextYear, isFalse);
    expect(identical(done.continueToNextYear(), done), isTrue);
    // 製品版の fixedYears(1) は引き続き次期へ進める.
    expect(PublicDemoPlayMode.fixedYears(1).canContinueAfterYearEnd, isTrue);
    expect(PublicDemoPlayMode.fixedYears(3).canContinueAfterYearEnd, isFalse);
  });

  test('続きのセーブも読める（古いセーブは年ごとの記録なしで読める）', () {
    const codec = PublicDemoSaveCodec();
    final next = finished(3).continueToNextYear();
    final restored = codec.decode(codec.encode(next))!;
    expect(restored.state.playMode, next.state.playMode);
    expect(restored.state.month, 16);
    final old = PublicDemoPlayMode.fromJson(
      jsonDecode(
            jsonEncode({'kind': 'fixedYears', 'years': 2, 'runEndMonth': 27}),
          )
          as Map,
    );
    expect(old.startCashOf(2), isNull);
  });
}
