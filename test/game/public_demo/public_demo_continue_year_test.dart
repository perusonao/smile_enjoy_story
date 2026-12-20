import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';

import 'test_support/public_demo_strategy_bot.dart';

void main() {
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
      expect(PublicDemoCompanyTitle.sThresholdForYear(2), 35000000);
    }
  });

  test('3年目まで続けられ、そのあとは進めない', () {
    final done = finished(3, continueYears: 3);
    if (done.state.fiscalYearCompleted) {
      expect(done.state.year, 3);
      expect(done.canContinueToNextYear, isFalse);
    }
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
