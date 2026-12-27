/// 社員紹介の紹介手当（Owner承認 2026-12-27）.
///
/// 月の出来事「紹介の応募者」で社員が知り合いを紹介し、その人が入社したら、
/// 紹介した社員に手当を払う。払うのは2回で、後半を重くする。
///
/// - 入社時: 入社した月（働き始めた月）の締めで [onJoin]。
/// - 6か月後: 入社月から数えて6か月後の締めで [afterSixMonths]。それまでの
///   6か月（入社月〜入社月+5）のうちに紹介された人が辞めていれば払わない。
/// - 紹介した社員が辞めていれば、払う相手がいないので払わない。
///
/// 金額の根拠は `docs/reports/2026-12-27_referral_allowance.md`.
library;

/// 紹介の記録: 誰が、どの応募者を紹介したか.
class PublicDemoEmployeeReferral {
  const PublicDemoEmployeeReferral({
    required this.applicantId,
    required this.referrerId,
    required this.referrerName,
  });

  /// 紹介された人（入社後の社員 id も同じ）.
  final String applicantId;
  final String referrerId;
  final String referrerName;

  Map<String, dynamic> toJson() => {
    'applicantId': applicantId,
    'referrerId': referrerId,
    'referrerName': referrerName,
  };

  factory PublicDemoEmployeeReferral.fromJson(Object? json) {
    if (json case {
      'applicantId': final String applicantId,
      'referrerId': final String referrerId,
      'referrerName': final String referrerName,
    }) {
      return PublicDemoEmployeeReferral(
        applicantId: applicantId,
        referrerId: referrerId,
        referrerName: referrerName,
      );
    }
    throw const FormatException('Invalid employee referral');
  }
}

/// 1回分の支払い.
class PublicDemoReferralPayment {
  const PublicDemoReferralPayment({
    required this.referral,
    required this.amount,
    required this.isSecond,
  });

  final PublicDemoEmployeeReferral referral;
  final int amount;
  final bool isSecond;
}

/// 紹介手当の金額と、月の支払いの決め方.
class PublicDemoReferralAllowance {
  const PublicDemoReferralAllowance._();

  /// 入社時.
  static const int onJoin = 100000;

  /// 6か月後.
  static const int afterSixMonths = 200000;

  static const int total = onJoin + afterSixMonths;

  /// 入社月から2回目の支払い月まで.
  static const int secondPaymentAfterMonths = 6;

  /// [month] の締めで払う手当. [joinMonths] は入社した人が働き始めた月、
  /// [employeeIds] は締める時点で在籍している社員. 在籍していない
  /// （辞めた）人への支払いや、紹介者がいない支払いはしない.
  static List<PublicDemoReferralPayment> paymentsIn({
    required int month,
    required Iterable<PublicDemoEmployeeReferral> referrals,
    required Map<String, int> joinMonths,
    required Set<String> employeeIds,
  }) {
    final result = <PublicDemoReferralPayment>[];
    for (final referral in referrals) {
      final joined = joinMonths[referral.applicantId];
      if (joined == null ||
          !employeeIds.contains(referral.applicantId) ||
          !employeeIds.contains(referral.referrerId)) {
        continue;
      }
      if (month == joined) {
        result.add(
          PublicDemoReferralPayment(
            referral: referral,
            amount: onJoin,
            isSecond: false,
          ),
        );
      } else if (month == joined + secondPaymentAfterMonths) {
        result.add(
          PublicDemoReferralPayment(
            referral: referral,
            amount: afterSixMonths,
            isSecond: true,
          ),
        );
      }
    }
    return result;
  }
}
