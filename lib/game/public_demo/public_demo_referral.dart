import 'public_demo_management_state.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_rng.dart';
import 'public_demo_workflow_state.dart';

/// 紹介手当（社員紹介制度）: 会社が額を決めると、社員がときどき知り合いを
/// 応募者として紹介してくれる。紹介された人が入社したら、紹介した社員に
/// 手当を払う（働き始めた月の締め。紹介のときに決まっていた額）.
///
/// 仕様と、リポジトリから分からなかった点:
/// `docs/decisions/SES_REFERRAL-ALLOWANCE_2026-12-27.md`.
enum PublicDemoReferralAllowance {
  none(0, 0, 'なし'),
  standard(100000, 12, '10万円'),
  high(300000, 25, '30万円');

  const PublicDemoReferralAllowance(this.amount, this.chancePercent, this.label);

  /// 1人の入社につき払う額（円）.
  final int amount;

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

  /// 紹介のときに決まった手当（円）.
  final int allowance;

  /// 手当を払う月の締め（紹介された人が働き始めた月）。入社前は null.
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
        when allowance > 0) {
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

/// 紹介手当の支払額（締めと資金の見込みで同じ計算を使う）.
abstract final class PublicDemoReferralCost {
  /// [month] の締めで払う額. [currentMonth] を渡すと、受け入れ済みでまだ
  /// 入社していない人を「今の月の締めで入社して翌月に払う」として数える.
  static int of(
    PublicDemoManagementState management,
    PublicDemoWorkflowState workflow,
    int month, {
    int? currentMonth,
  }) {
    var cost = 0;
    for (final r in management.referrals) {
      var payMonth = r.payMonth;
      if (payMonth == null &&
          currentMonth != null &&
          workflow.applicants.any(
            (a) => a.id == r.applicantId && _awaitsJoin(a.stage),
          )) {
        payMonth = currentMonth + 1;
      }
      if (payMonth == month && !leftBefore(management, r, month)) {
        cost += r.allowance;
      }
    }
    return cost;
  }

  /// 紹介した社員が、支払いの月より前に辞めていたら払わない.
  static bool leftBefore(
    PublicDemoManagementState management,
    PublicDemoReferral referral,
    int payMonth,
  ) => management.departures.any(
    (d) => d.engineerId == referral.referrerId && d.month < payMonth,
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
