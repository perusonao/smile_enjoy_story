import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_emergency_loan.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_financial_status.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_monthly_close.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';

/// 月末の資金ショート（Owner決定 2026-12-20）: 緊急融資の金額・利息・返済、
/// 1回だけ、融資後の次のマイナスは即ゲームオーバー、3月末の扱い、セーブ.
void main() {
  PublicDemoState fixture({
    required int month,
    required int cash,
    int pendingRevenue = 0,
    int loanPrincipal = 0,
    int loanBalance = 0,
  }) => PublicDemoState(
    month: month,
    cash: cash,
    engineerCount: 2,
    adminCount: 1,
    salesCapacity: 4,
    salesUsed: 0,
    engineersWaiting: 2,
    engineersAssigned: 0,
    pendingRevenue: pendingRevenue,
    emergencyLoanTaken: loanPrincipal > 0,
    emergencyLoanPrincipal: loanPrincipal,
    emergencyLoanBalance: loanBalance,
  );

  /// 売上のないまま締めを重ねた、本物の経路（最初のマイナスの締めで判断待ち）.
  PublicDemoAggregate pendingAtSeptember() {
    var game = PublicDemoAggregate.initial(runSeed: 1)
        .closeApril(monthlyExpenses: 800000)
        .closeMay(week: 9, monthlyExpenses: 800000)
        .closeJune(assignedInJuly: 0, monthlyExpenses: 800000)
        .closeJuly(monthlyExpenses: 800000)
        .closeOrdinaryMonth(monthlyExpenses: 800000);
    game = game
        .recruit(PublicDemoRecruitmentMedium.free)
        .aggregate!
        .closeOrdinaryMonth(monthlyExpenses: 800000);
    return game;
  }

  group('条件（金額・利息・返済）', () {
    test('金額は不足額＋固定支出2か月分を10万円単位に切り上げ、下限・上限で止める', () {
      expect(
        PublicDemoEmergencyLoan.principalFor(
          shortfall: 247500,
          monthlyFixedCost: 942500,
        ),
        2200000,
      );
      expect(
        PublicDemoEmergencyLoan.principalFor(shortfall: 1, monthlyFixedCost: 0),
        PublicDemoEmergencyLoan.minPrincipal,
        reason: '小さな不足でも下限まで借りる',
      );
      expect(
        PublicDemoEmergencyLoan.principalFor(
          shortfall: 50000000,
          monthlyFixedCost: 5000000,
        ),
        PublicDemoEmergencyLoan.maxPrincipal,
      );
    });

    test('利息は残高の月2%、返済は元本を4か月で均等に、残高を超えない', () {
      expect(PublicDemoEmergencyLoan.interestFor(2000000), 40000);
      expect(PublicDemoEmergencyLoan.interestFor(0), 0);
      expect(PublicDemoEmergencyLoan.monthlyRepaymentFor(2000000), 500000);
      expect(
        PublicDemoEmergencyLoan.repaymentFor(
          principal: 2000000,
          balance: 300000,
        ),
        300000,
      );
      expect(
        PublicDemoEmergencyLoan.repaymentFor(principal: 2000000, balance: 0),
        0,
      );
    });
  });

  group('強制イベント（判断待ちの間は締めが進まない）', () {
    test('最初のマイナスの締めは判断待ち。締めは確定し、現金はマイナスのまま', () {
      final game = pendingAtSeptember();
      final s = game.state;
      expect(s.financialStatus, PublicDemoFinancialStatus.cashShortage);
      expect(s.isRescuePending, isTrue);
      expect(s.cash, isNegative);
      expect(s.canTakeEmergencyLoan, isTrue);
      expect(s.emergencyLoanOffer, greaterThan(s.cash.abs()));
      expect(s.latestMonthlyCashFlow, isNotNull, reason: '締めは記録済み');
    });

    test('判断前の締めは何も起きない（二重に進まない）', () {
      final game = pendingAtSeptember();
      final again = game.closeOrdinaryMonth(monthlyExpenses: 800000);
      expect(again.state.cash, game.state.cash);
      expect(again.state.month, game.state.month);
      expect(
        again.state.latestMonthlyCashFlow?.toJson(),
        game.state.latestMonthlyCashFlow?.toJson(),
      );
    });

    test('受ける: 現金は融資額だけ増え、借入残が付き、続けられる', () {
      final game = pendingAtSeptember();
      final before = game.state;
      final offer = before.emergencyLoanOffer;
      final borrowed = game.takeEmergencyLoan();
      final s = borrowed.state;
      expect(s.emergencyLoanTaken, isTrue);
      expect(s.emergencyLoanPrincipal, offer);
      expect(s.emergencyLoanBalance, offer);
      expect(s.cash, before.cash + offer);
      expect(s.cash, greaterThanOrEqualTo(0));
      expect(s.financialStatus, PublicDemoFinancialStatus.normal);
      expect(s.isMonthCloseBlocked, isFalse);
      // 締めた月の最終結果にも借入として載り、月の現金の流れが合う.
      final flow = s.latestMonthlyCashFlow!;
      expect(
        flow.loanReceived,
        before.latestMonthlyCashFlow!.loanReceived + offer,
      );
      expect(flow.closingCash, s.cash);
      // 1回だけ: もう一度は何も起きない.
      expect(borrowed.takeEmergencyLoan().state.cash, s.cash);
      expect(s.canTakeEmergencyLoan, isFalse);
    });

    test('受けない: ゲームオーバー（倒産）。現金は動かさない', () {
      final game = pendingAtSeptember();
      final over = game.declineEmergencyLoan();
      expect(over.state.financialStatus, PublicDemoFinancialStatus.bankruptcy);
      expect(over.state.isFinanciallyTerminal, isTrue);
      expect(over.state.cash, game.state.cash);
      // 倒産のあとは締めも融資も何も起きない.
      expect(over.takeEmergencyLoan().state.cash, over.state.cash);
      expect(
        over.closeOrdinaryMonth(monthlyExpenses: 800000).state.month,
        over.state.month,
      );
    });

    test('融資を受けても立て直せず、次にマイナスになったら即ゲームオーバー'
        '（二度目の判断は出ない）', () {
      var game = pendingAtSeptember().takeEmergencyLoan();
      var closes = 0;
      while (!game.state.isFinanciallyTerminal && closes < 6) {
        game = game.closeOrdinaryMonth(monthlyExpenses: 800000);
        closes++;
        expect(
          game.state.isRescuePending,
          isFalse,
          reason: '緊急融資は1回だけ。二度目の判断待ちにはならない',
        );
      }
      expect(game.state.financialStatus, PublicDemoFinancialStatus.bankruptcy);
      expect(game.state.cash, isNegative);
    });
  });

  group('利息と返済（8月の締め以降）', () {
    test('9月の締め: 残高の2%の利息と元本の4分の1が引かれ、残高が減る', () {
      final start = fixture(
        month: 9,
        cash: 5000000,
        loanPrincipal: 2000000,
        loanBalance: 2000000,
      );
      expect(start.emergencyLoanInterestDue, 40000);
      expect(start.emergencyLoanRepaymentDue, 500000);
      final result = PublicDemoMonthlyClose.closeOrdinaryMonth(
        state: start,
        monthlyExpenses: 800000,
      ).state;
      expect(result.cash, 5000000 - 800000 - 40000 - 500000);
      expect(result.emergencyLoanBalance, 1500000);
      final flow = result.latestMonthlyCashFlow!;
      expect(flow.interestPaid, 40000);
      expect(flow.loanRepaid, 500000);
      expect(flow.closingCash, result.cash);
    });

    test('4回の締めで元本を返し終える。返済後は利息も出ない', () {
      var s = fixture(
        month: 9,
        cash: 20000000,
        loanPrincipal: 2000000,
        loanBalance: 2000000,
      );
      var interest = 0;
      for (var i = 0; i < 4; i++) {
        s = PublicDemoMonthlyClose.closeOrdinaryMonth(
          state: s,
          monthlyExpenses: 800000,
        ).state;
        interest += s.latestMonthlyCashFlow!.interestPaid;
      }
      expect(s.emergencyLoanBalance, 0);
      expect(interest, 40000 + 30000 + 20000 + 10000);
      expect(s.totalLoanBalance, s.foundingLoanBalance);
      final after = PublicDemoMonthlyClose.closeOrdinaryMonth(
        state: s,
        monthlyExpenses: 800000,
      ).state;
      expect(after.latestMonthlyCashFlow!.interestPaid, 0);
    });

    test('8月より前に受けた分は、8月の締めまで利息も返済も出ない', () {
      final s = fixture(
        month: 7,
        cash: 5000000,
        loanPrincipal: 2000000,
        loanBalance: 2000000,
      );
      expect(s.emergencyLoanInterestDue, 0);
      expect(s.emergencyLoanRepaymentDue, 0);
    });
  });

  group('企業価値', () {
    test('借入残と信用減点で、受けた会社の企業価値は下がる', () {
      final plain = fixture(month: 15, cash: 5000000);
      final borrowed = fixture(
        month: 15,
        cash: 5000000,
        loanPrincipal: 2000000,
        loanBalance: 1000000,
      );
      final workflow = PublicDemoAggregate.initial().workflow;
      final a = PublicDemoEnterpriseValue.evaluate(
        state: plain,
        workflow: workflow,
      );
      final b = PublicDemoEnterpriseValue.evaluate(
        state: borrowed,
        workflow: workflow,
      );
      expect(
        a.value - b.value,
        1000000 + PublicDemoEmergencyLoan.creditPenalty,
        reason: '借入残100万円＋信用減点',
      );
      expect(b.creditPenalty, PublicDemoEmergencyLoan.creditPenalty);
      expect(a.creditPenalty, 0);
    });
  });

  group('3月末', () {
    test('3月末のマイナスも判断待ち。年度完了は選ぶまで保留、受ければ完了、'
        '受けなければ3月の資金不足', () {
      final start = fixture(month: 15, cash: 500000);
      final closed = PublicDemoMonthlyClose.closeOrdinaryMonth(
        state: start,
        monthlyExpenses: 800000,
      ).state;
      expect(closed.financialStatus, PublicDemoFinancialStatus.cashShortage);
      expect(closed.fiscalYearCompleted, isFalse);
      expect(closed.isRescuePending, isTrue);

      final borrowed = closed.takeEmergencyLoan();
      expect(borrowed.fiscalYearCompleted, isTrue);
      expect(borrowed.cash, greaterThanOrEqualTo(0));
      expect(borrowed.financialStatus, PublicDemoFinancialStatus.normal);

      final declined = closed.declineEmergencyLoan();
      expect(
        declined.financialStatus,
        PublicDemoFinancialStatus.marchCashShortageFailure,
      );
      expect(declined.fiscalYearCompleted, isFalse);
    });
  });

  group('セーブ', () {
    test('融資を受けた状態は JSON で往復する', () {
      final state = fixture(
        month: 10,
        cash: 1200000,
        loanPrincipal: 2000000,
        loanBalance: 1500000,
      );
      final back = PublicDemoState.fromJson(state.toJson());
      expect(back.emergencyLoanTaken, isTrue);
      expect(back.emergencyLoanPrincipal, 2000000);
      expect(back.emergencyLoanBalance, 1500000);
      expect(back.cash, state.cash);
      final json = state.toJson();
      expect(json['emergencyLoanTaken'], isTrue);
      expect(json['emergencyLoanBalance'], 1500000);
    });

    test('融資のない状態は、融資のキーを書かない（既存のセーブと同じ形）', () {
      final json = PublicDemoState.aprilStart().toJson();
      expect(json.containsKey('emergencyLoanTaken'), isFalse);
      expect(json.containsKey('emergencyLoanPrincipal'), isFalse);
      expect(json.containsKey('emergencyLoanBalance'), isFalse);
      final back = PublicDemoState.fromJson(json);
      expect(back.emergencyLoanTaken, isFalse);
      expect(back.emergencyLoanBalance, 0);
    });

    test('判断待ちの状態・融資後の状態を保存して読み直せる', () {
      const codec = PublicDemoSaveCodec();
      final pending = pendingAtSeptember();
      final pendingBack = codec.decode(codec.encode(pending));
      expect(pendingBack, isNotNull);
      expect(pendingBack!.state.isRescuePending, isTrue);
      expect(codec.encode(pendingBack), codec.encode(pending));

      final borrowed = pending.takeEmergencyLoan();
      final borrowedBack = codec.decode(codec.encode(borrowed));
      expect(borrowedBack, isNotNull);
      expect(
        borrowedBack!.state.emergencyLoanBalance,
        borrowed.state.emergencyLoanBalance,
      );
      expect(codec.encode(borrowedBack), codec.encode(borrowed));
    });

    test('つじつまの合わない融資の記録は読み込まない', () {
      const codec = PublicDemoSaveCodec();
      final borrowed = pendingAtSeptember().takeEmergencyLoan();
      Map<String, dynamic> mutate(void Function(Map<String, dynamic>) f) {
        final json = codec.toJson(borrowed);
        final agg = (json['aggregate'] as Map).cast<String, dynamic>();
        final state = (agg['state'] as Map).cast<String, dynamic>();
        f(state);
        agg['state'] = state;
        json['aggregate'] = agg;
        return json;
      }

      // 残高が元本を超える.
      expect(
        codec.fromJson(
          mutate(
            (s) => s['emergencyLoanBalance'] =
                (s['emergencyLoanPrincipal'] as int) + 1,
          ),
        ),
        isNull,
      );
      // 借りていないのに元本だけがある.
      expect(
        codec.fromJson(mutate((s) => s['emergencyLoanTaken'] = false)),
        isNull,
      );
      // 元本が0.
      expect(
        codec.fromJson(mutate((s) => s['emergencyLoanPrincipal'] = 0)),
        isNull,
      );
    });
  });
}
