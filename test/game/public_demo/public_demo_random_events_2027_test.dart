import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_troubles.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 追加の4件（客先の単価改定・社員の副業相談・取引先の支払い遅延・採用市場の
/// 変化、2027-01-01）.
void main() {
  const added = [
    PublicDemoRandomEventKind.rateRevision,
    PublicDemoRandomEventKind.sideJobRequest,
    PublicDemoRandomEventKind.latePayment,
    PublicDemoRandomEventKind.hiringMarket,
  ];

  // 出来事ごとに、返事の前の盤面を1つ（行動が残っている月）.
  final boards = <PublicDemoRandomEventKind, PublicDemoAggregate>{};
  setUpAll(() {
    for (var seed = 0; seed < 600 && boards.length < added.length; seed++) {
      for (final policy in [
        PublicDemoStrategyPolicy.standard,
        PublicDemoStrategyPolicy.growthWithLoan,
      ]) {
        PublicDemoStrategyBot.run(
          seed,
          policy,
          onMonthStart: (a) {
            final kind = a.currentRandomEvent?.kind;
            if (kind != null &&
                added.contains(kind) &&
                a.randomEventIsOpen &&
                a.state.salesRemaining > 0) {
              boards.putIfAbsent(kind, () => a);
            }
          },
        );
      }
    }
  });

  PublicDemoAggregate board(PublicDemoRandomEventKind kind) {
    final found = boards[kind];
    expect(found, isNotNull, reason: '$kind が一度も出ない');
    return found!;
  }

  /// 今月の出来事に関わる現金（今月と翌月の精算）.
  (int, int) eventCash(PublicDemoAggregate a, int month) => (
    a.state.management.eventCashFor(month),
    a.state.management.eventCashFor(month + 1),
  );

  test('all four come up, with options that say what they gain and cost', () {
    for (final kind in added) {
      final a = board(kind);
      final options = a.randomEventOptions;
      // 判断シートに出るのは2択＋「何もしない」まで.
      expect(options.length, 2, reason: '$kind');
      for (final option in options) {
        final why = '$kind/${option.id}';
        expect(option.merit, isNotEmpty, reason: why);
        expect(option.demerit, isNotEmpty, reason: why);
        expect(option.resultDetail, isNotEmpty, reason: why);
        if (option.chancePercent != null) {
          expect(option.failDetail, isNotEmpty, reason: why);
        }
      }
      expect(options.any((o) => o.usesTurn), isTrue, reason: '$kind');
    }
  });

  test('every option can be chosen, closed and survives a save', () {
    const codec = PublicDemoSaveCodec();
    for (final kind in added) {
      final a = board(kind);
      for (final option in a.randomEventOptions) {
        if (option.disabledReason != null) continue;
        final chosen = a.chooseRandomEventOption(option.id);
        expect(chosen.randomEventIsOpen, isFalse, reason: '$kind');
        final closed = chosen.closeMonthAsPlayed();
        expect(closed.state.month, a.state.month + 1, reason: '$kind');
        expect(codec.decode(codec.encode(closed)), isNotNull, reason: '$kind');
      }
      expect(codec.decode(codec.encode(a)), isNotNull, reason: '$kind');
    }
  });

  test('単価改定: accepting the offer raises the unit price by 1万円', () {
    final a = board(PublicDemoRandomEventKind.rateRevision);
    final id = a.currentRandomEvent!.clientEngineerId!;
    final closed = a.chooseRandomEventOption('accept').closeMonthAsPlayed();
    final ignored = a.closeMonthAsPlayed();
    int? rate(PublicDemoAggregate x) => x.workflow.assignments
        .where((r) => r.engineerId == id)
        .firstOrNull
        ?.monthlyRate;
    expect(
      rate(closed)! - rate(ignored)!,
      PublicDemoRandomEvent.revisionOfferedRaise,
    );
  });

  test('副業相談: allowing it with rules settles the matter, so 副業バレ '
      'no longer happens to that person', () {
    final a = board(PublicDemoRandomEventKind.sideJobRequest);
    final id = a.currentRandomEvent!.targetId!;
    bool declared(PublicDemoAggregate x) => x.state.management.troubles
        .markedIn(PublicDemoTroubles.markDeclared, id, x.state.month);
    expect(declared(a), isFalse);
    expect(declared(a.chooseRandomEventOption('rules')), isTrue);
    expect(declared(a.chooseRandomEventOption('allowance')), isFalse);
    final closed = a.chooseRandomEventOption('rules').closeMonthAsPlayed();
    expect(declared(closed), isTrue);
  });

  test('支払い遅延: 30万円 moves from this close to the next one, and a '
      'successful claim or factoring brings it back', () {
    final a = board(PublicDemoRandomEventKind.latePayment);
    final month = a.state.month;
    const late = PublicDemoRandomEvent.latePaymentAmount;
    // 起きた時点で、今月は30万円少なく、翌月に30万円戻る.
    expect(eventCash(a, month), (late, -late));

    final factored = a.chooseRandomEventOption('factoring');
    expect(eventCash(factored, month), (PublicDemoRandomEvent.factoringFee, 0));

    final chased = a.chooseRandomEventOption('chase');
    final failed = chased.state.management
        .randomEventChoiceFor(month)!
        .endsWith(PublicDemoRandomEvent.failSuffix);
    expect(eventCash(chased, month), failed ? (late, -late) : (0, 0));

    // 締めの現金: 今月だけを見れば遅れた分（手数料を除く）少ない.
    final ignored = a.closeMonthAsPlayed();
    expect(
      factored.closeMonthAsPlayed().state.cash - ignored.state.cash,
      late - PublicDemoRandomEvent.factoringFee,
    );
  });

  test('採用市場: leaving it alone lowers the staff\'s satisfaction, and a '
      'job ad adds an applicant for 10万円', () {
    final a = board(PublicDemoRandomEventKind.hiringMarket);
    final ids = a.currentRandomEvent!.memberIds;
    expect(ids, isNotEmpty);
    final ignored = a.closeMonthAsPlayed();
    final talked = a.chooseRandomEventOption('talk').closeMonthAsPlayed();
    for (final id in ids) {
      if (ignored.satisfactionByEngineerId[id] == null) continue;
      expect(
        talked.satisfactionByEngineerId[id]!,
        greaterThan(ignored.satisfactionByEngineerId[id]!),
        reason: id,
      );
    }
    if (a.randomEventOptions.any((o) => o.id == 'ad')) {
      final chosen = a.chooseRandomEventOption('ad');
      expect(
        chosen.workflow.applicants.length,
        a.workflow.applicants.length + 1,
      );
    }
  });

  test('支払い遅延 is not scaled up in a long run', () {
    final a = board(PublicDemoRandomEventKind.latePayment);
    expect(
      PublicDemoRandomEvent.moneyScalePercentOf(
        PublicDemoRandomEventKind.latePayment,
        a.state,
      ),
      100,
    );
  });
}
