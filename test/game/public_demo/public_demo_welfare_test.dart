// 福利厚生パッケージ3段階（Owner決定 2026-12-18）: 段階・変えられる月・
// 費用・満足度の下限・下げたときの一時的な低下・応募・希望給与・退職予兆・
// セーブ.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_cash_forecast.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_office.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_season.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_welfare.dart';

import 'test_support/public_demo_strategy_bot.dart';

const _codec = PublicDemoSaveCodec();

/// main（9a0c2c8）で作った2年プレイのセーブ（2年目の4月の始まり）.
PublicDemoAggregate _mainYear2April() {
  final raw = File(
    'test/game/public_demo/fixtures/save_main_9a0c2c8_2y_month16.json',
  ).readAsStringSync();
  final loaded = _codec.decode(raw);
  expect(loaded, isNotNull);
  return loaded!;
}

/// 2年プレイの [month] の始まり（ボットが standard で遊んだ盤面）.
PublicDemoAggregate _year2Start(int seed, int month) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.standard,
    playMode: PublicDemoPlayMode.fixedYears(2),
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) found ??= aggregate;
    },
  );
  return found!;
}

/// [game] の福利厚生の変更を [changes] にしたもの（セーブを書き換える）.
PublicDemoAggregate _withWelfareChanges(
  PublicDemoAggregate game,
  Map<String, int> changes,
) {
  final json = (jsonDecode(_codec.encode(game)) as Map).cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  final management = (state['management'] as Map? ?? {})
      .cast<String, dynamic>();
  management['welfareChanges'] = changes;
  state['management'] = management;
  (json['aggregate'] as Map)['state'] = state;
  return _codec.decode(jsonEncode(json))!;
}

PublicDemoManagementState _withChanges(Map<String, int> changes) =>
    const PublicDemoManagementState().copyWith(welfareChanges: changes);

/// [game] を締めたときの「福利厚生」の内訳（見込み・実績）と記録.
({int outlook, int result, int recorded, int cash}) _closedWelfare(
  PublicDemoAggregate game,
) {
  int welfareOf(Iterable<PublicDemoMoneyItem> items) => items
      .where((i) => i.kind == PublicDemoMoneyItemKind.welfare)
      .fold(0, (sum, i) => sum + i.amount);
  final month = game.state.month;
  final closed = game.closeMonthAsPlayed();
  expect(closed.state.month, isNot(month), reason: '締められる盤面');
  return (
    outlook: welfareOf(game.moneyOutlook!.month.otherItems),
    result: welfareOf(closed.latestMoneyResult!.actual.otherItems),
    recorded: closed.management.welfareCostPaidIn(month),
    cash: closed.state.cash,
  );
}

/// [game] の締めの見込み（会計の資金予測）の今月の費用.
int _forecastExpenses(PublicDemoAggregate game) =>
    PublicDemoCashForecast.forecast(
      state: game.state,
      workflow: game.workflow,
      monthsAhead: 1,
    ).months.single.monthlyExpenses;

void main() {
  group('段階', () {
    test('基本・充実・手厚いの費用と効果', () {
      const basic = PublicDemoWelfarePackage.basic;
      const fulfilling = PublicDemoWelfarePackage.fulfilling;
      const generous = PublicDemoWelfarePackage.generous;
      expect(basic.monthlyCostPerPerson, 0);
      expect(basic.satisfactionFloorBonus, 0);
      expect(basic.extraApplicants, 0);
      expect(basic.requestedSalaryCutPercent, 0);
      expect(basic.halvesDepartureWarnings, isFalse);
      expect(fulfilling.monthlyCostPerPerson, 15000);
      expect(fulfilling.satisfactionFloorBonus, 10);
      expect(fulfilling.extraApplicants, 1);
      expect(fulfilling.requestedSalaryCutPercent, 0);
      expect(fulfilling.halvesDepartureWarnings, isFalse);
      expect(generous.monthlyCostPerPerson, 40000);
      expect(generous.satisfactionFloorBonus, 20);
      expect(generous.extraApplicants, 2);
      expect(generous.requestedSalaryCutPercent, 5);
      expect(generous.halvesDepartureWarnings, isTrue);
    });

    test('変えたことがなければ基本', () {
      const m = PublicDemoManagementState();
      for (final month in [4, 15, 16, 40]) {
        expect(
          PublicDemoWelfare.packageIn(m, month),
          PublicDemoWelfarePackage.basic,
        );
      }
    });

    test('変えた月から新しい段階', () {
      final m = _withChanges({'16': 3, '22': 2});
      expect(PublicDemoWelfare.packageIn(m, 15).label, '基本');
      expect(PublicDemoWelfare.packageIn(m, 16).label, '手厚い');
      expect(PublicDemoWelfare.packageIn(m, 21).label, '手厚い');
      expect(PublicDemoWelfare.packageIn(m, 22).label, '充実');
      expect(PublicDemoWelfare.packageIn(m, 30).label, '充実');
    });
  });

  group('変えられる月', () {
    test('2年目以降の4月と10月だけ', () {
      for (var month = 4; month <= 15; month++) {
        expect(
          PublicDemoWelfare.isChangeMonth(month),
          isFalse,
          reason: '$month',
        );
      }
      final allowed = [
        for (var month = 16; month <= 39; month++)
          if (PublicDemoWelfare.isChangeMonth(month)) month,
      ];
      expect(allowed, [16, 22, 28, 34]);
      expect(PublicDemoWelfare.nextChangeMonthFrom(17), 22);
      expect(PublicDemoWelfare.nextChangeMonthFrom(5), 16);
    });

    test('1年目は基本で固定（変えられない）', () {
      final start = PublicDemoAggregate.initial(runSeed: 3);
      expect(start.canReviewWelfare, isFalse);
      expect(
        start.welfareChangeBlockers(PublicDemoWelfarePackage.generous),
        contains('1年目は基本のままです'),
      );
      expect(
        identical(
          start.changeWelfare(PublicDemoWelfarePackage.generous),
          start,
        ),
        isTrue,
      );
    });

    test('2年目の4月に変えられ、5月は変えられない', () {
      final april = _mainYear2April();
      expect(april.state.month, 16);
      expect(april.canReviewWelfare, isTrue);
      final changed = april.changeWelfare(PublicDemoWelfarePackage.generous);
      expect(changed.welfarePackage, PublicDemoWelfarePackage.generous);
      expect(changed.management.welfareChanges, {'16': 3});
      // 行動は使わない.
      expect(changed.state.salesRemaining, april.state.salesRemaining);
      expect(
        changed.management.events.last.kind,
        PublicDemoManagementEventKind.welfareChange,
      );
      final may = changed.closeMonthAsPlayed();
      expect(may.state.month, 17);
      expect(may.canReviewWelfare, isFalse);
      expect(may.welfarePackage, PublicDemoWelfarePackage.generous);
      expect(
        may.welfareChangeBlockers(PublicDemoWelfarePackage.basic),
        contains('変えられるのは4月と10月だけです'),
      );
    });

    test('同じ月のうちに元へ戻したら、変えなかったことになる', () {
      final april = _mainYear2April();
      final back = april
          .changeWelfare(PublicDemoWelfarePackage.generous)
          .changeWelfare(PublicDemoWelfarePackage.basic);
      expect(back.management.welfareChanges, isEmpty);
      expect(PublicDemoWelfare.cutDipIn(back.management, 16), 0);
    });
  });

  group('費用', () {
    test('締めでエンジニア1人ごとに払い、内訳に「福利厚生」が出る', () {
      final april = _mainYear2April();
      final engineers = april.workflow.engineers.length;
      expect(engineers, greaterThan(0));
      final basicClosed = april.closeMonthAsPlayed();
      final generous = april.changeWelfare(PublicDemoWelfarePackage.generous);
      expect(generous.welfareCostFor(16), 40000 * engineers);
      expect(generous.moneyOutlook, isNotNull);
      final outlookItem = generous.moneyOutlook!.month.otherItems
          .where((i) => i.kind == PublicDemoMoneyItemKind.welfare)
          .single;
      expect(outlookItem.amount, 40000 * engineers);
      final closed = generous.closeMonthAsPlayed();
      expect(closed.management.welfareCostPaidIn(16), 40000 * engineers);
      expect(basicClosed.state.cash - closed.state.cash, 40000 * engineers);
      final result = closed.latestMoneyResult!.actual;
      expect(
        result.otherItems
            .where((i) => i.kind == PublicDemoMoneyItemKind.welfare)
            .single
            .amount,
        40000 * engineers,
      );
      // 基本の月は何も残さない.
      expect(basicClosed.management.welfareCosts, isEmpty);
    });

    test('充実は1人1.5万円', () {
      final april = _mainYear2April();
      final changed = april.changeWelfare(PublicDemoWelfarePackage.fulfilling);
      expect(
        changed.welfareCostFor(16),
        15000 * april.workflow.engineers.length,
      );
    });
  });

  group('満足度', () {
    test('下限はオフィスの下限に福利厚生の分を重ねる', () {
      final april = _mainYear2April();
      final office = PublicDemoOffice.stageIn(
        april.management,
        16,
      ).satisfactionFloor;
      final generous = april.changeWelfare(PublicDemoWelfarePackage.generous);
      for (final value in generous.satisfactionByEngineerId.values) {
        expect(value, greaterThanOrEqualTo(office + 20));
      }
      final fulfilling = april.changeWelfare(
        PublicDemoWelfarePackage.fulfilling,
      );
      for (final value in fulfilling.satisfactionByEngineerId.values) {
        expect(value, greaterThanOrEqualTo(office + 10));
      }
    });

    test('下げると満足度が一時的に下がる（2か月→半分→元どおり）', () {
      final m = _withChanges({'16': 3, '22': 1});
      expect(PublicDemoWelfare.cutDipIn(m, 21), 0);
      expect(PublicDemoWelfare.cutDipIn(m, 22), 16);
      expect(PublicDemoWelfare.cutDipIn(m, 23), 16);
      expect(PublicDemoWelfare.cutDipIn(m, 24), 8);
      expect(PublicDemoWelfare.cutDipIn(m, 25), 0);
      // 上げたときは下がらない.
      expect(PublicDemoWelfare.cutDipIn(m, 16), 0);
      final one = _withChanges({'16': 2, '22': 1});
      expect(PublicDemoWelfare.cutDipIn(one, 22), 8);
    });

    test('下げた月は、下げる前より満足度が低い', () {
      // 2年目の10月（22）に、手厚いから基本へ下げる.
      final october = _year2Start(3, 22);
      final generousSince = _withWelfareChanges(october, {'16': 3});
      final cut = generousSince.changeWelfare(PublicDemoWelfarePackage.basic);
      final before = generousSince.satisfactionByEngineerId;
      final after = cut.satisfactionByEngineerId;
      expect(after.keys, before.keys);
      for (final id in before.keys) {
        expect(after[id]!, lessThan(before[id]!), reason: id);
      }
    });
  });

  group('応募と希望給与', () {
    test('充実は応募+1、手厚いは応募+2', () {
      for (var seed = 0; seed < 20; seed++) {
        final base = PublicDemoRecruitmentSeason.seededApplicantCountFor(
          runSeed: seed,
          medium: PublicDemoRecruitmentMedium.engineer,
          month: 17,
        );
        for (final package in PublicDemoWelfarePackage.values) {
          expect(
            PublicDemoRecruitmentSeason.seededApplicantCountFor(
              runSeed: seed,
              medium: PublicDemoRecruitmentMedium.engineer,
              month: 17,
              extraApplicants: package.extraApplicants,
            ),
            base + package.extraApplicants,
          );
        }
      }
    });

    test('手厚いと希望給与が5％下がる（1万円単位）', () {
      const generous = PublicDemoWelfarePackage.generous;
      expect(PublicDemoWelfare.requestedSalaryCut(400000, generous), 20000);
      expect(PublicDemoWelfare.requestedSalaryCut(300000, generous), 20000);
      expect(PublicDemoWelfare.requestedSalaryCut(240000, generous), 10000);
      expect(
        PublicDemoWelfare.requestedSalaryCut(
          400000,
          PublicDemoWelfarePackage.fulfilling,
        ),
        0,
      );
    });

    test('求人を出すと、段階に応じて応募が増え、手厚いと希望給与が下がる', () {
      final april = _mainYear2April();
      final basic = april.recruit(PublicDemoRecruitmentMedium.engineer);
      final generousAgg = april.changeWelfare(
        PublicDemoWelfarePackage.generous,
      );
      final generous = generousAgg.recruit(
        PublicDemoRecruitmentMedium.engineer,
      );
      expect(basic.aggregate, isNotNull);
      expect(generous.aggregate, isNotNull);
      final basicApplicants = basic.generatedApplicants;
      final generousApplicants = generous.generatedApplicants;
      expect(
        generousApplicants.length,
        greaterThanOrEqualTo(basicApplicants.length + 1),
      );
      final basicById = {for (final a in basicApplicants) a.id: a};
      var compared = 0;
      for (final applicant in generousApplicants) {
        final same = basicById[applicant.id];
        if (same == null) continue;
        compared++;
        expect(
          applicant.requestedMonthlySalary,
          same.requestedMonthlySalary -
              PublicDemoWelfare.requestedSalaryCut(
                same.requestedMonthlySalary,
                PublicDemoWelfarePackage.generous,
              ),
        );
      }
      expect(compared, greaterThan(0));
      // 下げた分はセーブに残り、読み直しても同じ.
      final saved = generous.aggregate!;
      final restored = _codec.decode(_codec.encode(saved));
      expect(_codec.encode(restored!), _codec.encode(saved));
    });
  });

  group('退職予兆', () {
    test('手厚いときは、予兆が出るのはおよそ半分', () {
      var raised = 0;
      const tries = 2000;
      for (var i = 0; i < tries; i++) {
        if (PublicDemoWelfare.warningRaisedUnderGenerous(
          runSeed: i,
          month: 20 + i % 7,
          engineerId: 'eng-0${i % 3}',
        )) {
          raised++;
        }
      }
      expect(raised / tries, closeTo(0.5, 0.05));
    });
  });

  group('セーブ', () {
    test('段階と払った費用がセーブで残る', () {
      final april = _mainYear2April();
      final closed = april
          .changeWelfare(PublicDemoWelfarePackage.fulfilling)
          .closeMonthAsPlayed();
      final raw = _codec.encode(closed);
      final restored = _codec.decode(raw);
      expect(restored, isNotNull);
      expect(restored!.management.welfareChanges, {'16': 2});
      expect(restored.welfarePackage, PublicDemoWelfarePackage.fulfilling);
      expect(restored.management.welfareCosts.keys, ['16']);
      expect(_codec.encode(restored), raw);
    });

    test('福利厚生を変えていないセーブには何も書かない', () {
      final april = _mainYear2April();
      final json = april.closeMonthAsPlayed().management.toJson();
      expect(json.containsKey('welfareChanges'), isFalse);
      expect(json.containsKey('welfareCosts'), isFalse);
    });

    test('mainのセーブ（1年目・2年目）がそのまま読めて、続けて遊べる', () {
      for (final name in [
        'save_main_9a0c2c8_2y_month9.json',
        'save_main_9a0c2c8_2y_month16.json',
      ]) {
        final raw = File(
          'test/game/public_demo/fixtures/$name',
        ).readAsStringSync();
        final loaded = _codec.decode(raw);
        expect(loaded, isNotNull, reason: name);
        expect(_codec.encode(loaded!), raw, reason: name);
        expect(loaded.welfarePackage, PublicDemoWelfarePackage.basic);
        final next = loaded.closeMonthAsPlayed();
        expect(next.state.month, loaded.state.month + 1, reason: name);
      }
    });

    test('段階の形がおかしいセーブは読まない', () {
      final json = _withChanges({'16': 3}).toJson();
      expect(
        () => PublicDemoManagementState.fromJson({
          ...json,
          'welfareChanges': {'16': 4},
        }),
        throwsFormatException,
      );
      expect(
        () => PublicDemoManagementState.fromJson({
          ...json,
          'welfareChanges': {'x': 2},
        }),
        throwsFormatException,
      );
    });
  });

  group('1年目は何も変わらない', () {
    test('体験版の1年は、どの方針でも福利厚生の費用・記録がない', () {
      for (final policy in PublicDemoStrategyPolicy.redesign.take(4)) {
        final r = PublicDemoStrategyBot.run(
          5,
          policy.withWelfare(PublicDemoWelfarePackage.generous),
        );
        final m = r.finalAggregate.management;
        expect(m.welfareChanges, isEmpty, reason: policy.name);
        expect(m.welfareCosts, isEmpty, reason: policy.name);
      }
    });
  });

  group('4月の締め（PR #294 レビュー指摘）', () {
    test('2年目の4月：充実・手厚いは現金と記録の両方に1か月分が入る', () {
      final april = _mainYear2April();
      final engineers = april.workflow.engineers.length;
      expect(engineers, greaterThan(0));
      final basic = _closedWelfare(april);
      for (final package in [
        PublicDemoWelfarePackage.fulfilling,
        PublicDemoWelfarePackage.generous,
      ]) {
        final changed = april.changeWelfare(package);
        final cost = package.monthlyCostPerPerson * engineers;
        final got = _closedWelfare(changed);
        expect(basic.cash - got.cash, cost, reason: package.label);
        expect(got.recorded, cost, reason: package.label);
        expect(got.result, cost, reason: package.label);
        // お金の見込み（月末の見込み・資金予測）とも同じ額.
        expect(got.outlook, cost, reason: package.label);
        expect(
          _forecastExpenses(changed) - _forecastExpenses(april),
          cost,
          reason: package.label,
        );
      }
    });

    test('基本の4月は費用0・記録なしで、これまでどおり', () {
      final april = _mainYear2April();
      final basic = _closedWelfare(april);
      expect(basic.recorded, 0);
      expect(basic.result, 0);
      expect(basic.outlook, 0);
      final closed = april.closeMonthAsPlayed();
      expect(closed.management.welfareCosts, isEmpty);
      expect(closed.management.toJson().containsKey('welfareCosts'), isFalse);

      // 1年目の4月（最初の締め）も、基本なので何も残さない.
      final first = PublicDemoAggregate.initial(runSeed: 7);
      expect(first.state.month, 4);
      final firstClosed = _closedWelfare(first);
      expect(firstClosed.recorded, 0);
      expect(firstClosed.result, 0);
      expect(firstClosed.outlook, 0);
      expect(first.closeMonthAsPlayed().management.welfareCosts, isEmpty);
    });

    test('最初の4月の締めも、その月に有効な段階の費用を払って残す', () {
      // 1年目は基本で固定なので、ふつうに遊ぶと起きない。4月の締めだけ
      // 福利厚生の費用を飛ばしていた道を、書き換えたセーブで確かめる.
      final first = PublicDemoAggregate.initial(runSeed: 7);
      final engineers = first.workflow.engineers.length;
      expect(engineers, greaterThan(0));
      final basic = _closedWelfare(first);
      // 最初の盤面のセーブは書き換えると読めないので、盤面から直接作る.
      final json =
          (jsonDecode(_codec.encode(first)) as Map)['aggregate'] as Map;
      final state = (json['state'] as Map).cast<String, dynamic>();
      state['management'] = {
        ...((state['management'] as Map?) ?? const {}),
        'welfareChanges': {'4': 3},
      };
      json['state'] = state;
      final generous = PublicDemoAggregate.fromJson(
        json.cast<String, dynamic>(),
      );
      expect(generous.welfarePackage, PublicDemoWelfarePackage.generous);
      final cost = 40000 * engineers;
      final got = _closedWelfare(generous);
      expect(basic.cash - got.cash, cost);
      expect(got.recorded, cost);
      expect(got.result, cost);
      expect(got.outlook, cost);
      expect(_forecastExpenses(generous) - _forecastExpenses(first), cost);
    });

    test('4月・10月に変えた直後の月も、二重にも抜けにもならない', () {
      final april = _mainYear2April();
      final engineers = april.workflow.engineers.length;
      final changed = april.changeWelfare(PublicDemoWelfarePackage.generous);
      final may = changed.closeMonthAsPlayed();
      final june = may.closeMonthAsPlayed();
      expect(may.state.month, 17);
      expect(june.state.month, 18);
      expect(june.management.welfareCosts, {
        '16': 40000 * engineers,
        '17': 40000 * may.workflow.engineers.length,
      });

      // 10月に手厚いから充実へ下げる：10月は下げた後の費用を1回だけ.
      final october = _withWelfareChanges(_year2Start(3, 22), {'16': 3});
      final people = october.workflow.engineers.length;
      expect(people, greaterThan(0));
      final kept = _closedWelfare(october);
      final lowered = october.changeWelfare(
        PublicDemoWelfarePackage.fulfilling,
      );
      final got = _closedWelfare(lowered);
      expect(kept.recorded, 40000 * people);
      expect(got.recorded, 15000 * people);
      expect(got.result, 15000 * people);
      expect(got.outlook, 15000 * people);
      expect(got.cash - kept.cash, (40000 - 15000) * people);
      expect(lowered.closeMonthAsPlayed().management.welfareCosts.keys, ['22']);
    });

    test('4月に払ったあとのセーブを読んでも、続く締めで重ならない', () {
      final april = _mainYear2April();
      final closed = april
          .changeWelfare(PublicDemoWelfarePackage.fulfilling)
          .closeMonthAsPlayed();
      final restored = _codec.decode(_codec.encode(closed))!;
      expect(restored.management.welfareCosts, closed.management.welfareCosts);
      final next = restored.closeMonthAsPlayed();
      expect(next.management.welfareCosts.keys, ['16', '17']);
      expect(
        next.management.welfareCostPaidIn(16),
        closed.management.welfareCostPaidIn(16),
      );
    });
  });
}
