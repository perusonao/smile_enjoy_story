// 定年・再雇用（Owner承認）: 60歳で判断が出る／再雇用は給与70%で65歳まで／
// 断ると退職金を払って退職／画面の数字と実際の支払いが同じ／セーブ互換.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_retirement.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_retirement_decisions.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 佐藤 健（27歳）が60歳、鈴木 葵（25歳）が58歳になる上乗せ.
const _shift = 33;

PublicDemoAggregate _start() => PublicDemoAggregate.start(runSeed: 1);

int _baseline() => PublicDemoSalary.baselineMonthlyExpenses;

PublicDemoAggregate _closeApril(PublicDemoAggregate a) =>
    a.closeApril(monthlyExpenses: _baseline());

PublicDemoAggregate _closeMay(PublicDemoAggregate a) =>
    a.closeMay(week: 9, monthlyExpenses: _baseline());

int _salaryPaid(PublicDemoAggregate closed) =>
    closed.state.latestMonthlyCashFlow!.salaryPaid;

void main() {
  // 体験版を年度末以降も続けるテストプレイ版（SES_TRIAL_UNLIMITED_YEARS=true）の
  // 動きを確かめる. 既定（リリース）は体験版1年.
  setUp(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = true);
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  setUp(() => PublicDemoRetirementRules.ageShiftForTesting = _shift);
  tearDown(() => PublicDemoRetirementRules.ageShiftForTesting = 0);

  test('60歳になった人だけに定年の判断が出る（59歳以下には出ない）', () {
    expect(_start().retirementDueIds, ['eng-01']);
    PublicDemoRetirementRules.ageShiftForTesting = _shift - 1;
    expect(_start().retirementDueIds, isEmpty);
    PublicDemoRetirementRules.ageShiftForTesting = 0;
    expect(_start().retirementDueIds, isEmpty);
  });

  test('判断の画面に、比較できる金額が出る（実際の処理と同じ値）', () {
    final a = _start();
    final t = a.retirementTermsOf('eng-01')!;
    expect(t.salaryBefore, 300000);
    expect(t.salaryAfter, 210000, reason: '70%');
    // 4月は勤続1か月 → 退職金は最低の月給1か月分.
    expect(t.severance, 300000);
    expect(t.reemploymentMonths, 60, reason: '1年目4月〜5年目3月');
    expect(t.reemploymentSalaryTotal, 210000 * 60);
    expect(t.reemploymentLaborTotal, 241500 * 60);
    expect(t.reemploymentCostTotal, 241500 * 60 + 300000);
    expect(t.declineCostTotal, 300000 + 345000);

    final decision = PublicDemoRetirementDecisions.pending(a).single;
    expect(decision.mustDecide, isTrue);
    expect(PublicDemoDecisions.forcedOf(a).map((d) => d.id), [
      'retirement-eng-01',
    ]);
    final spec = PublicDemoRetirementDecisions.specFor(a, decision);
    final text = [
      spec.title,
      spec.situation,
      ...spec.facts,
      for (final o in spec.options) ...[
        o.label,
        o.cost,
        o.outcome,
        o.merit,
        o.demerit,
      ],
    ].join('\n');
    expect(text, contains('30万円→21万円')); // 月給
    expect(text, contains('1260万円')); // 給与総額
    expect(text, contains('1449万円')); // 会社負担
    expect(text, contains('1479万円')); // 再雇用の支出合計
    expect(text, contains('退職金30万円'));
    expect(text, contains('退職の支出65万円')); // 30万+引き継ぎ35万
  });

  test('退職金は月給×勤続年数（1年未満は1か月分、万円に四捨五入）', () {
    int f(int salary, int months) => PublicDemoRetirementRules.severanceFor(
      monthlySalary: salary,
      tenureMonths: months,
    );
    expect(f(300000, 1), 300000);
    expect(f(300000, 12), 300000);
    expect(f(300000, 18), 450000);
    expect(f(300000, 34 * 12), 10200000);
    expect(PublicDemoRetirementRules.reducedSalaryOf(250000), 180000);
  });

  test('再雇用: 給与は70%になり、締めの支出がその分減る。評判も満足度も下げない', () {
    final decided = _start().decideRetirement('eng-01', reemploy: true);
    expect(decided.retirementDueIds, isEmpty);
    expect(decided.management.retirements['eng-01']!.salaryAfter, 210000);
    expect(
      PublicDemoSatisfaction.salaryWithRaiseOf(
        state: decided.state,
        workflow: decided.workflow,
        engineerId: 'eng-01',
        month: 4,
      ),
      210000,
    );
    // 相場より低くなっても不満の理由にしない.
    expect(
      PublicDemoSatisfaction.monthlyDeltaFor(
        state: decided.state,
        workflow: decided.workflow,
        engineerId: 'eng-01',
        month: 4,
        summerBonusPaidThisMonth: false,
      ).reasons,
      isNot(contains(PublicDemoSatisfaction.reasonBelowMarket)),
    );

    final plain = _closeApril(_start());
    final closed = _closeApril(decided);
    final saving =
        PublicDemoSalary.laborCostFor(300000) -
        PublicDemoSalary.laborCostFor(210000);
    expect(_salaryPaid(closed), _salaryPaid(plain) - saving);
    expect(closed.state.cash, plain.state.cash + saving);
    expect(closed.workflow.engineers.map((e) => e.id), contains('eng-01'));
    final flow = closed.state.latestMonthlyCashFlow!;
    expect(flow.netCashMovement, closed.state.cash - decided.state.cash);
  });

  test('断る: 今月末で退職し、その締めで退職金を払う。不満の退職には数えない', () {
    final decided = _start().decideRetirement('eng-01', reemploy: false);
    expect(decided.retirementDueIds, isEmpty);
    // 今月は在籍している.
    expect(decided.workflow.engineers.map((e) => e.id), contains('eng-01'));

    final plain = _closeApril(_start());
    final closed = _closeApril(decided);
    expect(_salaryPaid(closed), _salaryPaid(plain) + 300000);
    expect(closed.state.cash, plain.state.cash - 300000);
    expect(
      closed.workflow.engineers.map((e) => e.id),
      isNot(contains('eng-01')),
    );
    final departure = closed.management.departures.single;
    expect(departure.reason, PublicDemoDepartureReason.retirement);
    expect(departure.isRetirement, isTrue);
    expect(closed.management.departuresInYearOf(closed.state.month), 0);
    expect(closed.management.reputation, plain.management.reputation);
    expect(closed.enterpriseValue.departureCount, 0);
    expect(
      PublicDemoSatisfaction.departureCapReached(
        state: closed.state,
        departures: closed.management.departures,
        month: closed.state.month,
      ),
      isFalse,
    );
    expect(
      closed.management.satisfactionDeltaFor('eng-02'),
      plain.management.satisfactionDeltaFor('eng-02'),
    );

    // 翌月は引き継ぎの1か月分、翌々月からは人件費がなくなる.
    final may = _closeMay(closed);
    final plainMay = _closeMay(plain);
    expect(_salaryPaid(may), _salaryPaid(plainMay));
    final june = may.closeJune(assignedInJuly: 0, monthlyExpenses: _baseline());
    final plainJune = plainMay.closeJune(
      assignedInJuly: 0,
      monthlyExpenses: _baseline(),
    );
    expect(
      _salaryPaid(june),
      _salaryPaid(plainJune) - PublicDemoSalary.laborCostFor(300000),
    );
  });

  test('再雇用は65歳になる前の年度末で満了し、そのとき退職金を払う', () {
    PublicDemoRetirementRules.ageShiftForTesting = 37; // 佐藤は64歳.
    final at = _start();
    expect(at.retirementTermsOf('eng-01')!.endMonth, 15);
    final run = PublicDemoStrategyBot.run(
      3,
      PublicDemoStrategyPolicy.balanced,
      continueYears: 2,
    ).finalAggregate;
    final record = run.management.retirements['eng-01']!;
    expect(record.reemployed, isTrue);
    expect(record.endMonth, 15);
    expect(record.payMonth, 15);
    expect(
      run.management.departures
          .where((d) => d.engineerId == 'eng-01')
          .map((d) => (d.month, d.reason)),
      [(15, PublicDemoDepartureReason.reemploymentEnd)],
    );
    expect(run.workflow.engineers.map((e) => e.id), isNot(contains('eng-01')));
  });

  test('65歳以上は再雇用を選べない（定年退職だけ）', () {
    PublicDemoRetirementRules.ageShiftForTesting = 38; // 佐藤は65歳.
    final a = _start();
    expect(a.retirementTermsOf('eng-01')!.canReemploy, isFalse);
    expect(identical(a.decideRetirement('eng-01', reemploy: true), a), isTrue);
    final decision = PublicDemoRetirementDecisions.pending(a).first;
    expect(
      PublicDemoRetirementDecisions.specFor(a, decision).options.single.id,
      PublicDemoRetirementDecisions.retireOption,
    );
  });

  test('判断は1回だけで、対象でない人は変えない', () {
    final a = _start().decideRetirement('eng-01', reemploy: true);
    expect(identical(a.decideRetirement('eng-01', reemploy: false), a), isTrue);
    expect(identical(a.decideRetirement('eng-02', reemploy: false), a), isTrue);
  });

  test('再雇用の途中で辞めたら、退職金は次の締めで払う', () {
    var a = _closeApril(_start().decideRetirement('eng-01', reemploy: true));
    // 満足度が下がりきり、予兆が出たままの状態にする.
    final json = a.toJson();
    final management =
        (json['state'] as Map<String, dynamic>)['management']
            as Map<String, dynamic>;
    management['satisfactionDeltas'] = {'eng-01': -200};
    management['warningMonths'] = {'eng-01': 2};
    a = PublicDemoAggregate.fromJson(json);
    final may = _closeMay(a);
    expect(may.management.departures.single.engineerId, 'eng-01');
    expect(may.management.retirements['eng-01']!.payMonth, 6);
    final june = may.closeJune(assignedInJuly: 0, monthlyExpenses: _baseline());
    final noRecord = may.toJson();
    ((noRecord['state'] as Map)['management'] as Map).remove('retirements');
    final without = PublicDemoAggregate.fromJson(
      noRecord,
    ).closeJune(assignedInJuly: 0, monthlyExpenses: _baseline());
    expect(_salaryPaid(june), _salaryPaid(without) + 300000);
  });

  test('賞与の積立は、支払う月より前に定年退職する人を数えない', () {
    final before = _start();
    final after = before.decideRetirement('eng-01', reemploy: false);
    expect(
      before.bonusReserve(cashAtMonthEnd: 0)!.expected -
          after.bonusReserve(cashAtMonthEnd: 0)!.expected,
      300000,
    );
  });

  group('セーブ互換', () {
    const codec = PublicDemoSaveCodec();

    test('定年・再雇用を使っていないセーブに新しい項目は書かない', () {
      final json = jsonDecode(codec.encode(_start())) as Map<String, dynamic>;
      expect(jsonEncode(json), isNot(contains('retirements')));
    });

    test('判断の記録と退職の理由がセーブに残り、読み戻せる', () {
      for (final reemploy in [true, false]) {
        final decided = _start().decideRetirement('eng-01', reemploy: reemploy);
        for (final a in [decided, _closeApril(decided)]) {
          final restored = codec.decode(codec.encode(a));
          expect(restored, isNotNull, reason: 'reemploy=$reemploy');
          expect(restored!.toJson(), a.toJson());
          expect(restored.retirementDueIds, a.retirementDueIds);
        }
      }
    });

    test('以前の版のセーブはそのまま読め、判断の記録は空', () {
      PublicDemoRetirementRules.ageShiftForTesting = 0;
      final files = Directory('test/game/public_demo/fixtures')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList();
      expect(files, isNotEmpty);
      var loaded = 0;
      for (final file in files) {
        final restored = codec.decode(file.readAsStringSync());
        if (restored == null) continue;
        loaded++;
        expect(restored.management.retirements, isEmpty, reason: file.path);
        expect(restored.retirementDueIds, isEmpty, reason: file.path);
      }
      expect(loaded, greaterThan(0));
    });

    test('以前のセーブに60歳以上の人がいれば、読み込んで判断が出る', () {
      PublicDemoRetirementRules.ageShiftForTesting = 0;
      final old = codec.encode(_start());
      PublicDemoRetirementRules.ageShiftForTesting = _shift;
      expect(codec.decode(old)!.retirementDueIds, ['eng-01']);
    });

    test('壊れた記録はセーブ全体を読まない', () {
      final json =
          jsonDecode(
                codec.encode(
                  _start().decideRetirement('eng-01', reemploy: true),
                ),
              )
              as Map<String, dynamic>;
      final management =
          ((json['aggregate'] as Map)['state'] as Map)['management'] as Map;
      (management['retirements'] as Map)['eng-01'] = {'engineerId': 'eng-01'};
      expect(codec.fromJson(json), isNull);
    });
  });
}
