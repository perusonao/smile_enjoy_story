part of 'public_demo_aggregate.dart';

/// 社員紹介の紹介手当（Owner承認 2026-12-27）: 締めでの支払い.
extension PublicDemoReferralCommands on PublicDemoAggregate {
  /// [month] の締めで払う手当（今の在籍者で決まる）.
  List<PublicDemoReferralPayment> referralPaymentsIn(int month) =>
      PublicDemoReferralAllowance.paymentsIn(
        month: month,
        referrals: management.referrals,
        joinMonths: management.joinMonths,
        employeeIds: {for (final e in workflow.engineers) e.id},
      );

  int referralCostFor(int month) =>
      referralPaymentsIn(month).fold(0, (sum, payment) => sum + payment.amount);

  /// 締めで払った紹介手当を残し（会計・月末の結果の内訳に使う）、出来事に書く.
  PublicDemoAggregate _withReferralCost(PublicDemoAggregate closed) {
    if (identical(closed, this)) return closed;
    final payments = referralPaymentsIn(state.month);
    if (payments.isEmpty) return closed;
    var m = closed.management.copyWith(
      referralCosts: {
        ...closed.management.referralCosts,
        '${state.month}': referralCostFor(state.month),
      },
    );
    for (final payment in payments) {
      final name = _engineerName(payment.referral.applicantId);
      m = m.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.referralAllowance,
          engineerId: payment.referral.referrerId,
          text:
              '${payment.referral.referrerName}に紹介手当'
              '${payment.amount ~/ 10000}万円を支給（'
              '${payment.isSecond ? '$nameの入社6か月' : '$nameの入社'}）',
        ),
      );
    }
    return closed._copyWith(state: closed.state.withManagement(m));
  }
}
