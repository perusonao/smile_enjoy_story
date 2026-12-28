import 'public_demo_management_state.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_rng.dart';
import 'public_demo_workflow_state.dart';

/// 紹介手当（社員紹介制度）: 会社が額を決めると、社員がときどき知り合いを
/// 応募者として紹介してくれる。紹介された人が入社したら、紹介した社員に
/// 手当を2回に分けて払う（紹介のときに決まっていた額。後半が重い）:
///
/// - 入社時: 働き始めた月の締めで [PublicDemoReferralAllowance.onJoin]。
/// - 6か月後: その6か月後の締めで
///   [PublicDemoReferralAllowance.afterSixMonths]。紹介された人が働き始めた月
///   から6か月以内（S〜S+5の締め）に退職していれば払わない。
///
/// 仕様と、リポジトリから分からなかった点:
/// `docs/decisions/SES_REFERRAL-ALLOWANCE_2026-12-27.md`.
enum PublicDemoReferralAllowance {
  none(0, 0, 0, 'なし'),
  standard(30000, 70000, 12, '10万円'),
  high(100000, 200000, 25, '30万円');

  const PublicDemoReferralAllowance(
    this.onJoin,
    this.afterSixMonths,
    this.chancePercent,
    this.label,
  );

  /// 入社時（働き始めた月の締め）に払う額（円）.
  final int onJoin;

  /// 6か月後の締めに払う額（円）.
  final int afterSixMonths;

  /// 1人の入社につき払う総額（円）.
  int get amount => onJoin + afterSixMonths;

  /// 「入社時3万円+6か月後7万円」.
  String get splitLabel =>
      '入社時${onJoin ~/ 10000}万円+6か月後${afterSixMonths ~/ 10000}万円';

  /// 月の始まりに紹介が来る見込み（％）.
  final int chancePercent;
  final String label;

  static PublicDemoReferralAllowance? fromAmount(Object? amount) =>
      values.where((a) => a.amount == amount).firstOrNull;
}

/// 紹介の記録（1件）.
class PublicDemoReferral {
  const PublicDemoReferral({
    required this.applicantId,
    required this.referrerId,
    required this.referrerName,
    required this.month,
    required this.allowance,
    this.payMonth,
  });

  final String applicantId;
  final String referrerId;
  final String referrerName;

  /// 紹介が来た月（内部の月）.
  final int month;

  /// 紹介のときに決まった手当の総額（円）.
  final int allowance;

  /// 1回目を払う月の締め（紹介された人が働き始めた月）。入社前は null.
  /// 2回目はこの [PublicDemoReferralCost.secondAfterMonths] か月後.
  final int? payMonth;

  PublicDemoReferral payingAt(int month) => PublicDemoReferral(
    applicantId: applicantId,
    referrerId: referrerId,
    referrerName: referrerName,
    month: this.month,
    allowance: allowance,
    payMonth: month,
  );

  Map<String, dynamic> toJson() => {
    'applicantId': applicantId,
    'referrerId': referrerId,
    'referrerName': referrerName,
    'month': month,
    'allowance': allowance,
    if (payMonth != null) 'payMonth': payMonth,
  };

  factory PublicDemoReferral.fromJson(Object? raw) {
    if (raw
        case {
          'applicantId': final String applicantId,
          'referrerId': final String referrerId,
          'referrerName': final String referrerName,
          'month': final int month,
          'allowance': final int allowance,
        }
        when allowance > 0 &&
            PublicDemoReferralAllowance.fromAmount(allowance) != null) {
      final payMonth = raw['payMonth'];
      if (payMonth == null || payMonth is int) {
        return PublicDemoReferral(
          applicantId: applicantId,
          referrerId: referrerId,
          referrerName: referrerName,
          month: month,
          allowance: allowance,
          payMonth: payMonth as int?,
        );
      }
    }
    throw const FormatException('Invalid referral');
  }
}

/// 紹介手当のルール（乱数は `(runSeed, 月)` で決まる）.
abstract final class PublicDemoReferralRules {
  /// この月から紹介が来る（6月。4月・5月の創業の流れは変えない）.
  static const int firstMonth = 6;

  /// 紹介してくれる社員に必要な満足度.
  static const int minimumSatisfaction = 60;

  /// 次の紹介が来るまでに空ける月数.
  static const int cooldownMonths = 3;

  /// 手当を受け取った社員の満足度の上がり.
  static const int referrerSatisfaction = 5;

  /// 紹介の応募者の枠（求人の応募者の番号と重ならない番号）.
  static const int applicantSlot = 90;

  /// [month] に紹介が来るか. [candidates]（紹介できる社員id）が空なら null、
  /// 来るときは紹介する社員のid.
  static String? rollReferrer({
    required int runSeed,
    required int month,
    required PublicDemoReferralAllowance allowance,
    required List<String> candidates,
  }) {
    if (candidates.isEmpty) return null;
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.referral,
      identifier: 'referral',
    );
    if (random.nextInt(100) >= allowance.chancePercent) return null;
    return candidates[random.nextInt(candidates.length)];
  }
}

/// 1回分の支払い.
class PublicDemoReferralPayment {
  const PublicDemoReferralPayment({
    required this.referral,
    required this.amount,
    required this.isSecond,
  });

  final PublicDemoReferral referral;
  final int amount;

  /// 6か月後の2回目.
  final bool isSecond;
}

/// 紹介手当の支払い（締め・満足度・資金の見込みで同じ判定を使う）.
abstract final class PublicDemoReferralCost {
  /// 1回目の月から2回目の月まで.
  static const int secondAfterMonths = 6;

  /// [month] の締めで払う手当. [currentMonth] を渡すと、受け入れ済みでまだ
  /// 入社していない人を「今の月の締めで入社して翌月に払う」として数える.
  static List<PublicDemoReferralPayment> paymentsIn(
    PublicDemoManagementState management,
    PublicDemoWorkflowState workflow,
    int month, {
    int? currentMonth,
  }) {
    final payments = <PublicDemoReferralPayment>[];
    for (final r in management.referrals) {
      var payMonth = r.payMonth;
      if (payMonth == null &&
          currentMonth != null &&
          workflow.applicants.any(
            (a) => a.id == r.applicantId && _awaitsJoin(a.stage),
          )) {
        payMonth = currentMonth + 1;
      }
      if (payMonth == null || leftBefore(management, r.referrerId, month)) {
        continue;
      }
      // 記録の総額は、知っている額だけを読み込む（fromJson）.
      final rank = PublicDemoReferralAllowance.fromAmount(r.allowance)!;
      if (month == payMonth) {
        payments.add(
          PublicDemoReferralPayment(
            referral: r,
            amount: rank.onJoin,
            isSecond: false,
          ),
        );
      } else if (month == payMonth + secondAfterMonths &&
          !leftBefore(management, r.applicantId, month)) {
        payments.add(
          PublicDemoReferralPayment(
            referral: r,
            amount: rank.afterSixMonths,
            isSecond: true,
          ),
        );
      }
    }
    return payments;
  }

  /// [month] の締めで払う額.
  static int of(
    PublicDemoManagementState management,
    PublicDemoWorkflowState workflow,
    int month, {
    int? currentMonth,
  }) => paymentsIn(
    management,
    workflow,
    month,
    currentMonth: currentMonth,
  ).fold(0, (sum, p) => sum + p.amount);

  /// [engineerId] が [month] より前の締めで退職していた.
  static bool leftBefore(
    PublicDemoManagementState management,
    String engineerId,
    int month,
  ) => management.departures.any(
    (d) => d.engineerId == engineerId && d.month < month,
  );

  static bool _awaitsJoin(PublicDemoApplicantStage stage) => switch (stage) {
    PublicDemoApplicantStage.offerAccepted ||
    PublicDemoApplicantStage.preEntrySkillSheet ||
    PublicDemoApplicantStage.preEntrySelling ||
    PublicDemoApplicantStage.preEntryIntroduced ||
    PublicDemoApplicantStage.preEntryPartnerPassed ||
    PublicDemoApplicantStage.preEntryPartnerFailed ||
    PublicDemoApplicantStage.preEntryClientPassed ||
    PublicDemoApplicantStage.preEntryClientFailed ||
    PublicDemoApplicantStage.juneOrdered => true,
    _ => false,
  };
}
