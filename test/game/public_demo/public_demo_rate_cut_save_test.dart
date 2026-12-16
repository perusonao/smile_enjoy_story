import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_assignment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_founder_follow_up.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';

import 'test_support/public_demo_recovery_test_helpers.dart';

/// 再設計 第4段階の不具合修正: ランダムイベント「予算削減」で単価が帯の下限を
/// 下回ると、セーブ全体が読めなくなっていた（読み込み時の単価検査が帯の下限で
/// 切っていた）。PR #277 の CI で、開始シードが時刻で決まる
/// founder follow-up のセーブテストが約7%で落ちて見つかった。
void main() {
  /// The founder follow-up test's own path (one engineer, assigned from
  /// July, September opened, a decision taken) on a fixed [seed]. On some
  /// seeds August's 予算削減 leaves eng-01 billed below the band's floor.
  PublicDemoAggregate septemberAfterFollowUp(int seed) {
    var aggregate = publicDemoAdvanceEngineerToOrdered(
      PublicDemoAggregate.initial(runSeed: seed),
      'eng-01',
    );
    aggregate = aggregate.closeApril(monthlyExpenses: 10000);
    aggregate = aggregate.closeMay(week: 9, monthlyExpenses: 10000);
    aggregate = aggregate.withAssignmentUpdate(
      'eng-01',
      nextOrderStatus: PublicDemoNextOrderStatus.accepted,
    );
    aggregate = aggregate.closeJune(assignedInJuly: 1, monthlyExpenses: 10000);
    aggregate = aggregate.closeJuly(monthlyExpenses: 10000);
    aggregate = aggregate.closeOrdinaryMonth(monthlyExpenses: 10000);
    return aggregate.applyFounderFollowUpDecision(
      engineerId: 'eng-01',
      decision: PublicDemoFounderFollowUpDecision.investSupport,
    );
  }

  bool belowFloor(PublicDemoAggregate aggregate) => aggregate
      .workflow
      .assignments
      .any((a) => a.isPriced && a.monthlyRate! < a.priceTier!.minRate);

  group('予算削減で帯の下限を割った単価のセーブ', () {
    test('a contract cut below its band floor saves and reloads '
        'byte-identically, keeping the cut price', () {
      const codec = PublicDemoSaveCodec();
      var found = 0;
      for (var seed = 0; seed < 300; seed++) {
        final aggregate = septemberAfterFollowUp(seed);
        if (!belowFloor(aggregate)) continue;
        found++;
        final raw = codec.encode(aggregate);
        final restored = codec.decode(raw);
        expect(restored, isNotNull, reason: 'seed $seed');
        expect(codec.encode(restored!), raw, reason: 'seed $seed');
        final before = aggregate.workflow.assignments.firstWhere(
          (a) => a.engineerId == 'eng-01',
        );
        final after = restored.workflow.assignments.firstWhere(
          (a) => a.engineerId == 'eng-01',
        );
        expect(after.monthlyRate, before.monthlyRate, reason: 'seed $seed');
        expect(
          after.monthlyRate,
          lessThan(after.priceTier!.minRate),
          reason: 'seed $seed',
        );
      }
      // 3000 seeds held 207 such states when the bug was found (about 7%).
      expect(found, greaterThan(0));
    });

    test('the floor allows the events\' cuts and nothing more', () {
      final row = septemberAfterFollowUp(
        0,
      ).workflow.assignments.firstWhere((a) => a.isPriced);
      final floor =
          row.priceTier!.minRate - PublicDemoAssignment.maxEventRateCutTotal;
      Map<String, dynamic> withRate(int rate) =>
          row.toJson()..['monthlyRate'] = rate;

      expect(PublicDemoAssignment.fromJson(withRate(floor)).monthlyRate, floor);
      expect(
        () => PublicDemoAssignment.fromJson(withRate(floor - 1)),
        throwsFormatException,
      );
    });

    test('maxEventRateCutTotal covers every rate cut a random event makes '
        '(each kind happens at most once a year)', () {
      const budgetCut = PublicDemoRandomEventInstance(
        kind: PublicDemoRandomEventKind.budgetCut,
        month: 8,
        clientEngineerId: 'eng-01',
      );
      const earlyEnd = PublicDemoRandomEventInstance(
        kind: PublicDemoRandomEventKind.earlyEnd,
        month: 8,
        clientEngineerId: 'eng-01',
      );
      int worstCut(
        PublicDemoRandomEventInstance event,
        Iterable<String?> optionIds,
        int Function(PublicDemoRandomEventEffect effect) cutOf,
      ) {
        var worst = 0;
        for (final optionId in optionIds) {
          for (final success in [true, false]) {
            final cut = cutOf(
              PublicDemoRandomEvent.effectFor(
                event: event,
                optionId: optionId,
                success: success,
                targetWorking: true,
              ),
            );
            if (cut > worst) worst = cut;
          }
        }
        return worst;
      }

      int rateCut(PublicDemoRandomEventEffect e) => -(e.rate['eng-01'] ?? 0);
      int renewalCut(PublicDemoRandomEventEffect e) =>
          -(e.extendContract['eng-01'] ?? 0);

      final budgetCutWorst = worstCut(budgetCut, const [
        null,
        'negotiate',
        'meetHalfway',
      ], rateCut);
      final earlyEndWorst = worstCut(earlyEnd, const [
        null,
        'visit',
        'discount',
      ], renewalCut);
      expect(budgetCutWorst, 30000);
      expect(earlyEndWorst, 20000);
      expect(
        budgetCutWorst + earlyEndWorst,
        lessThanOrEqualTo(PublicDemoAssignment.maxEventRateCutTotal),
      );
    });
  });
}
