// TEMPORARY diagnostics for PR #286 (removed before it leaves draft).
// Compares interview tunings over 1000 seeds per strategy and reports through
// a deliberate failure, so the numbers show in the CI log.
import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';

import 'test_support/public_demo_strategy_bot.dart';

typedef _Variant = ({
  String name,
  bool traitsOn,
  int tech,
  double socHighCap,
  double socHighNoGap,
  double socLowAlone,
  double socLowAttend,
  int sat,
  int att,
  int teamHigh,
  int teamLow,
});

// ignore: unused_element
const _current = (
  name: 'current',
  traitsOn: true,
  tech: 4,
  socHighCap: 5.0,
  socHighNoGap: 2.0,
  socLowAlone: 5.0,
  socLowAttend: 2.0,
  sat: 10,
  att: 10,
  teamHigh: 6,
  teamLow: 4,
);

_Variant _v(
  String name, {
  bool traitsOn = true,
  int tech = 4,
  double socHighCap = 5.0,
  double socHighNoGap = 2.0,
  double socLowAlone = 5.0,
  double socLowAttend = 2.0,
  int sat = 10,
  int att = 10,
  int teamHigh = 6,
  int teamLow = 4,
}) => (
  name: name,
  traitsOn: traitsOn,
  tech: tech,
  socHighCap: socHighCap,
  socHighNoGap: socHighNoGap,
  socLowAlone: socLowAlone,
  socLowAttend: socLowAttend,
  sat: sat,
  att: att,
  teamHigh: teamHigh,
  teamLow: teamLow,
);

void _apply(_Variant v) {
  PublicDemoInterviewTuning.traitsOn = v.traitsOn;
  PublicDemoInterviewTuning.tech = v.tech;
  PublicDemoInterviewTuning.socHighCap = v.socHighCap;
  PublicDemoInterviewTuning.socHighNoGap = v.socHighNoGap;
  PublicDemoInterviewTuning.socLowAlone = v.socLowAlone;
  PublicDemoInterviewTuning.socLowAttend = v.socLowAttend;
  PublicDemoInterviewTuning.sat = v.sat;
  PublicDemoInterviewTuning.att = v.att;
  PublicDemoInterviewTuning.teamHigh = v.teamHigh;
  PublicDemoInterviewTuning.teamLow = v.teamLow;
}

const _seeds = 1000;
const _required = [0, 1, 42, 13, 666, 315, 2147483000];

String _summary(_Variant v, int policyIndex) {
  _apply(v);
  final policy = PublicDemoStrategyPolicy.redesign[policyIndex];
  var completed = 0, valueSum = 0, s = 0;
  var pa = 0, pp = 0, ca = 0, cp = 0;
  for (var seed = 0; seed < _seeds; seed++) {
    final r = PublicDemoStrategyBot.run(seed, policy);
    pa += r.interviewTally.partnerAttempts;
    pp += r.interviewTally.partnerPasses;
    ca += r.interviewTally.clientAttempts;
    cp += r.interviewTally.clientPasses;
    final ev = r.yearEndValue;
    if (ev == null) continue;
    completed++;
    valueSum += ev.value;
    if (PublicDemoCompanyTitle.forValue(ev.value, sThreshold: 15000000) ==
        PublicDemoCompanyTitle.s) {
      s++;
    }
  }
  final req = [
    for (final seed in _required)
      () {
        final r = PublicDemoStrategyBot.run(seed, policy);
        return '$seed:${r.reachedMarch ? 'M' : 'x'}'
            '${r.finalAggregate.state.cash}/${r.yearEndValue?.value ?? 0}';
      }(),
  ].join(' ');
  String pct(int a, int b) =>
      b == 0 ? '-' : (a / b * 100).toStringAsFixed(1);
  return '[${v.name}] ${policy.name}: 完走${pct(completed, _seeds)}% '
      'EV${(valueSum / _seeds / 10000).round()}万 S${pct(s, _seeds)}% '
      '上位${pct(pp, pa)}% 客先${pct(cp, ca)}% | $req';
}

String _rep(_Variant v) {
  _apply(v);
  var without = 0, withRep = 0;
  final repPolicy = PublicDemoStrategyPolicy.growthWithLoan.withSalesRep(8);
  for (var seed = 0; seed < 40; seed++) {
    without +=
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.growthWithLoan,
        ).yearEndValue?.value ??
        0;
    withRep +=
        PublicDemoStrategyBot.run(seed, repPolicy).yearEndValue?.value ?? 0;
  }
  return '[${v.name}] rep40: with=$withRep without=$without '
      '${withRep > without ? 'OK' : 'NG'}';
}

// ignore: unused_element
String _detail(_Variant v) {
  _apply(v);
  final r = PublicDemoStrategyBot.run(
    315,
    PublicDemoStrategyPolicy.growthWithLoan,
  );
  final ev = r.yearEndValue;
  final a = r.finalAggregate;
  final b = StringBuffer('[${v.name}] 315 detail: ');
  if (ev != null) {
    b.write('cash ${ev.cash} ar ${ev.pendingRevenue} loan ${ev.loanBalance} '
        'dep ${ev.officeDeposit} gp ${ev.monthlyGrossProfit} '
        'wait ${ev.monthlyWaitingCost} sat ${ev.averageSatisfaction} '
        'coef ${ev.retentionCoefficient} departures ${ev.departureCount}');
  }
  b.write('\n  cashByMonth ${r.cashByMonth} hires ${r.hiresByMonth}');
  b.write('\n  engineers ${[for (final e in a.workflow.engineers) '${e.id}:${e.stage.name}']}');
  b.write('\n  assignments ${[for (final x in a.workflow.assignments) '${x.engineerId}@${x.projectId}:${x.monthlyRate}']}');
  for (final e in a.state.management.events) {
    b.write('\n  m${e.month} ${e.kind.name} ${e.engineerId ?? ''} ${e.text}');
  }
  return b.toString();
}

void main() {
  test('TEMP interview tuning diagnostics', () async {
    final variants = <_Variant>[
      _v('t2p5s0', tech: 2, socHighCap: 4.0, socHighNoGap: 1.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t2p5s1', tech: 2, socHighCap: 5.0, socHighNoGap: 2.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t2p5s2', tech: 2, socHighCap: 3.0, socHighNoGap: 1.0, socLowAlone: 2.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t2p8s0', tech: 2, socHighCap: 4.0, socHighNoGap: 1.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t2p8s1', tech: 2, socHighCap: 5.0, socHighNoGap: 2.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t2p8s2', tech: 2, socHighCap: 3.0, socHighNoGap: 1.0, socLowAlone: 2.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t3p5s0', tech: 3, socHighCap: 4.0, socHighNoGap: 1.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t3p5s1', tech: 3, socHighCap: 5.0, socHighNoGap: 2.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t3p5s2', tech: 3, socHighCap: 3.0, socHighNoGap: 1.0, socLowAlone: 2.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t3p8s0', tech: 3, socHighCap: 4.0, socHighNoGap: 1.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t3p8s1', tech: 3, socHighCap: 5.0, socHighNoGap: 2.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t3p8s2', tech: 3, socHighCap: 3.0, socHighNoGap: 1.0, socLowAlone: 2.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t4p5s0', tech: 4, socHighCap: 4.0, socHighNoGap: 1.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t4p5s1', tech: 4, socHighCap: 5.0, socHighNoGap: 2.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t4p5s2', tech: 4, socHighCap: 3.0, socHighNoGap: 1.0, socLowAlone: 2.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t4p8s0', tech: 4, socHighCap: 4.0, socHighNoGap: 1.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t4p8s1', tech: 4, socHighCap: 5.0, socHighNoGap: 2.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t4p8s2', tech: 4, socHighCap: 3.0, socHighNoGap: 1.0, socLowAlone: 2.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t6p5s0', tech: 6, socHighCap: 4.0, socHighNoGap: 1.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t6p5s1', tech: 6, socHighCap: 5.0, socHighNoGap: 2.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t6p5s2', tech: 6, socHighCap: 3.0, socHighNoGap: 1.0, socLowAlone: 2.0, socLowAttend: 1.0, sat: 5, att: 5),
      _v('t6p8s0', tech: 6, socHighCap: 4.0, socHighNoGap: 1.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t6p8s1', tech: 6, socHighCap: 5.0, socHighNoGap: 2.0, socLowAlone: 3.0, socLowAttend: 1.0, sat: 8, att: 8),
      _v('t6p8s2', tech: 6, socHighCap: 3.0, socHighNoGap: 1.0, socLowAlone: 2.0, socLowAttend: 1.0, sat: 8, att: 8),
    ];
    final jobs = <Future<String>>[
      for (final v in variants) ...[
        for (var i = 0; i < 4; i++)
          Isolate.run(() => _summary(v, i)),
        Isolate.run(() => _rep(v)),
      ],
    ];
    final lines = await Future.wait(jobs);
    fail('\n${lines.join('\n')}');
  }, timeout: Timeout.none);
}
