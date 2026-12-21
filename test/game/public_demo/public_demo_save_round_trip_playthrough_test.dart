import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// セーブ読み込み不具合（単価以外の別原因）の修正。
///
/// 戦略ボットの通しプレイで、月初セーブの約2割・操作ごとのセーブの約3割が
/// 読めなかった。どれも読み込みの検査が、ゲーム自身の作る状態を「壊れた
/// セーブ」と判定していたため:
///
/// 1. リード/チーム契約・増員の要請で決まった人（面談記録なしで受注）
/// 2. 受注直後でまだ契約の行がない人（7月入社の内定者、後半の受注）
/// 3. 7月以降に受注付きで入社した人の行が、配属数に数えられている
/// 4. 銀行の追加融資を受けた月の収支記録に、その入金の行がない
void main() {
  const codec = PublicDemoSaveCodec();

  PublicDemoStrategyPolicy policyNamed(String name) =>
      PublicDemoStrategyPolicy.redesign.firstWhere((p) => p.name == name);

  /// The first month-start aggregate of [policy] over seeds 0–299 that
  /// [matches].
  PublicDemoAggregate firstMonthStartInSeeds(
    String policy,
    bool Function(PublicDemoAggregate aggregate) matches,
  ) {
    for (var seed = 0; seed < 300; seed++) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        policyNamed(policy),
        onMonthStart: (aggregate) {
          if (found == null && matches(aggregate)) found = aggregate;
        },
      );
      if (found != null) return found!;
    }
    fail('$policy: no seed in 0–299');
  }

  void expectRoundTrip(PublicDemoAggregate aggregate, String reason) {
    final raw = codec.encode(aggregate);
    final restored = codec.decode(raw);
    expect(restored, isNotNull, reason: reason);
    expect(codec.encode(restored!), raw, reason: reason);
  }

  Map<String, dynamic> mutableJson(PublicDemoAggregate aggregate) =>
      (jsonDecode(codec.encode(aggregate)) as Map).cast<String, dynamic>();

  Map<String, dynamic> stateOf(Map<String, dynamic> json) =>
      ((json['aggregate'] as Map)['state'] as Map).cast<String, dynamic>();

  List<Map<String, dynamic>> engineersOf(Map<String, dynamic> json) => [
    for (final e
        in ((json['aggregate'] as Map)['workflow'] as Map)['engineers'] as List)
      (e as Map).cast<String, dynamic>(),
  ];

  bool orderedByTeamContract(PublicDemoAggregate aggregate) =>
      aggregate.workflow.engineers.any(
        (e) =>
            e.stage == PublicDemoSalesStage.ordered &&
            e.interviewRecord == null &&
            aggregate.workflow.assignments.any((a) => a.engineerId == e.id),
      );

  bool orderedWithoutRow(PublicDemoAggregate aggregate) =>
      aggregate.workflow.engineers.any(
        (e) =>
            e.stage == PublicDemoSalesStage.ordered &&
            e.hasGenuineInterviewRecord &&
            !aggregate.workflow.assignments.any((a) => a.engineerId == e.id),
      );

  /// 7月以降に、入社前受注つきで入社した人の行がある盤面. 入社前受注は入社月から
  /// 稼働に数える（2026-12-21）ので、その行は accepted / ordered を持つ.
  bool hasPreEntryJoinRow(PublicDemoAggregate aggregate) =>
      aggregate.state.month >= 7 &&
      aggregate.workflow.assignments.any(
        (row) => aggregate.workflow.applicants.any(
          (a) =>
              a.id == row.engineerId &&
              a.hasJoined &&
              a.stage == PublicDemoApplicantStage.juneOrdered,
        ),
      );

  /// 2026-12-21 より前のセーブの形: 入社前受注の行が「契約が続く／次が決まった」を
  /// 持たず、配属数にだけ入っている.
  Map<String, dynamic> legacyPreEntryJson(PublicDemoAggregate aggregate) {
    final json = mutableJson(aggregate);
    final rows = ((json['aggregate'] as Map)['workflow'] as Map)['assignments']
        as List;
    for (final raw in rows) {
      final row = (raw as Map).cast<String, dynamic>();
      final applicant = aggregate.workflow.applicants.where(
        (a) => a.id == row['engineerId'],
      );
      if (applicant.isNotEmpty &&
          applicant.first.hasJoined &&
          applicant.first.stage == PublicDemoApplicantStage.juneOrdered) {
        raw['nextOrderStatus'] = 'undecided';
        raw['replacementStage'] = 'none';
      }
    }
    return json;
  }

  bool afterExtraLoanMonth(PublicDemoAggregate aggregate) {
    final flow = aggregate.state.latestMonthlyCashFlow;
    if (flow == null) return false;
    final json = stateOf(mutableJson(aggregate));
    final choices = (json['management'] as Map?)?['randomEventChoices'];
    return choices is Map && choices['${flow.month}'] == 'borrow';
  }

  group('ゲーム自身が作る状態のセーブが読める', () {
    test('リード/チーム契約で面談記録なしに受注した人', () {
      expectRoundTrip(
        // 序盤の選択肢を絞る（2026-12-16）で戦略ボットの動きが変わったため、
        // この状態が出る方針とシードを選び直した.
        firstMonthStartInSeeds('standard', orderedByTeamContract),
        'team contract',
      );
    });

    test('受注したがまだ契約の行がない人（7月入社の内定者）', () {
      expectRoundTrip(
        // 佐藤が全案件で見送られても鈴木が出せるようになり（2026-12-20）、
        // ボットの動きが変わったため、シードを探す.
        firstMonthStartInSeeds(
          'standard',
          (a) => a.state.month == 7 && orderedWithoutRow(a),
        ),
        'ordered without row',
      );
    });

    test('7月以降に受注付きで入社した人の行が配属数に入っている', () {
      expectRoundTrip(
        firstMonthStartInSeeds('standard', hasPreEntryJoinRow),
        'pre-entry join row',
      );
    });

    test('以前のセーブ（入社前受注の行が稼働に数えられていない形）も読める', () {
      final aggregate = firstMonthStartInSeeds('standard', hasPreEntryJoinRow);
      expect(codec.fromJson(legacyPreEntryJson(aggregate)), isNotNull);
    });

    test('銀行の追加融資を受けた翌月（収支記録に融資の行がない）', () {
      expectRoundTrip(
        // オフィス4段階で戦略ボットの動きが変わったため、シードを探す.
        firstMonthStartInSeeds('growthWithLoan', afterExtraLoanMonth),
        'extra loan month',
      );
    });

    test('every save of 6 policies × 20 seeds, after every bot command, '
        'loads and re-encodes byte-identically', () {
      var checked = 0;
      for (final policy in PublicDemoStrategyPolicy.redesign) {
        for (var seed = 0; seed < 20; seed++) {
          void check(PublicDemoAggregate aggregate) {
            checked++;
            expectRoundTrip(
              aggregate,
              '${policy.name} seed $seed month ${aggregate.state.month}',
            );
          }

          PublicDemoStrategyBot.run(
            seed,
            policy,
            onMonthStart: check,
            onStep: check,
          );
        }
      }
      expect(checked, greaterThan(10000));
    });
  });

  group('出どころのない状態は今までどおり読まない', () {
    test('ordered with neither an interview record nor a contract row', () {
      final aggregate = firstMonthStartInSeeds(
        'growth',
        (a) =>
            a.state.month >= 7 &&
            // 2026-12-17: 面談しなかった提案は月末に取り下げるため、
            // 月の初めに「提案中」の人はいない。営業中の人で確かめる.
            a.workflow.engineers.any(
              (e) =>
                  e.stage == PublicDemoSalesStage.selling &&
                  !a.workflow.assignments.any((r) => r.engineerId == e.id),
            ),
      );
      final json = mutableJson(aggregate);
      final idle = engineersOf(json).firstWhere(
        (e) =>
            e['stage'] == 'selling' &&
            !aggregate.workflow.assignments.any((r) => r.engineerId == e['id']),
      );
      idle['stage'] = 'ordered';
      expect(codec.fromJson(json), isNull);
    });

    test('clientInterviewPassed still needs its own interview record, '
        'even with a team-contract row', () {
      final aggregate = firstMonthStartInSeeds(
        'standard',
        orderedByTeamContract,
      );
      final json = mutableJson(aggregate);
      final member = engineersOf(json).firstWhere(
        (e) =>
            e['stage'] == 'ordered' && e['interviewRecordEngineerId'] == null,
      );
      member['stage'] = 'clientInterviewPassed';
      expect(codec.fromJson(json), isNull);
    });

    test('the assigned count may not exceed the pre-entry join rows', () {
      final aggregate = firstMonthStartInSeeds('standard', hasPreEntryJoinRow);
      final json = legacyPreEntryJson(aggregate);
      final state = stateOf(json);
      state['engineersAssigned'] = (state['engineersAssigned'] as int) + 1;
      state['engineersWaiting'] = (state['engineersWaiting'] as int) - 1;
      expect(codec.fromJson(json), isNull);
    });

    test('the cash-flow record only counts an extra loan that was taken', () {
      final aggregate = firstMonthStartInSeeds(
        'growthWithLoan',
        afterExtraLoanMonth,
      );
      final json = mutableJson(aggregate);
      final state = stateOf(json);
      final flowMonth = (state['latestMonthlyCashFlow'] as Map)['month'];
      ((state['management'] as Map)['randomEventChoices']
              as Map)['$flowMonth'] =
          'decline';
      expect(codec.fromJson(json), isNull);
    });
  });

  test('pre-entry join rows belong to joined, June-ordered applicants', () {
    // 入社前受注の行は、入社した June-ordered の本人のもので、入社月から
    // 稼働（accepted / ordered）に数える.
    final aggregate = firstMonthStartInSeeds('standard', hasPreEntryJoinRow);
    final assigned = aggregate.workflow.assignedEngineerIds(
      month: aggregate.state.month,
    );
    final rows = aggregate.workflow.assignments.where(
      (row) => aggregate.workflow.applicants.any(
        (a) =>
            a.id == row.engineerId &&
            a.hasJoined &&
            a.stage == PublicDemoApplicantStage.juneOrdered,
      ),
    );
    expect(rows, isNotEmpty);
    for (final row in rows) {
      expect(assigned, contains(row.engineerId));
    }
  });
}
