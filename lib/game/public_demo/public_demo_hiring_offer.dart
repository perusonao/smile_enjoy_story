import 'public_demo_recruitment.dart';
import 'public_demo_rng.dart';
import 'public_demo_salary_offer.dart';

/// 採用条件の再設計（Owner決定 2026-12-16）.
///
/// The player may offer a candidate less than the salary they asked for.
/// Whether the candidate accepts is shown as 高／中／低 with a one-line
/// reason, never as a number (HIDDEN-PARAMS-1):
///
/// - up to 10% below the request: 高
/// - up to 20% below: 中
/// - more than 20% below: 低
///
/// The outcome is one seeded roll per (run, month, applicant, offered
/// salary), so a reload never re-rolls it. A discounted offer can only be
/// accepted by a candidate who would accept the requested salary, and a
/// refusal ends the hiring for that candidate (offerDeclined), as any
/// declined offer already does. The economy bot always offers the requested
/// salary, so nothing here changes the 1000-seed verification.
class PublicDemoHiringOffer {
  const PublicDemoHiringOffer._();

  /// Acceptance chance (percent) used for the roll — never shown.
  static const int highChancePercent = 85;
  static const int mediumChancePercent = 55;
  static const int lowChancePercent = 25;

  /// The salary [percent]% below [requested], rounded UP to a whole 1万円
  /// so the offer never drops further than the label says.
  static int discounted(int requested, int percent) {
    final raw = requested * (100 - percent) / 100;
    final rounded = (raw / 10000).ceil() * 10000;
    return rounded > requested ? requested : rounded;
  }

  /// How far [offered] is below [requested], in percent (0 when not below).
  static double discountPercent({required int requested, required int offered}) {
    if (requested <= 0 || offered >= requested) return 0;
    return (requested - offered) * 100 / requested;
  }

  static PublicDemoHiringChance chanceFor({
    required int requested,
    required int offered,
  }) {
    final percent = discountPercent(requested: requested, offered: offered);
    if (percent <= 0) return PublicDemoHiringChance.certain;
    if (percent <= 10) return PublicDemoHiringChance.high;
    if (percent <= 20) return PublicDemoHiringChance.medium;
    return PublicDemoHiringChance.low;
  }

  /// One reason line for the 高／中／低 circle.
  static String reasonFor(PublicDemoHiringChance chance) => switch (chance) {
    PublicDemoHiringChance.certain => '希望どおりの給与なので、必ず入社する',
    PublicDemoHiringChance.high => '下げ幅が希望の1割以内なので受けやすい（2割で中、それ以上は低）',
    PublicDemoHiringChance.medium => '下げ幅が希望の2割近いので五分五分（1割までなら高）',
    PublicDemoHiringChance.low => '下げ幅が希望の2割を超えるので断られやすい',
  };

  static int _percentOf(PublicDemoHiringChance chance) => switch (chance) {
    PublicDemoHiringChance.certain => 100,
    PublicDemoHiringChance.high => highChancePercent,
    PublicDemoHiringChance.medium => mediumChancePercent,
    PublicDemoHiringChance.low => lowChancePercent,
  };

  /// The offer to hand to [PublicDemoOfferAcceptance] for [offered]: its
  /// salary, morale and trust effects come from
  /// [PublicDemoSalaryOfferEvaluator]; whether it is accepted comes from
  /// the request-salary verdict and, below the request, the seeded roll.
  static PublicDemoSalaryOffer decide({
    required int runSeed,
    required int month,
    required PublicDemoApplicant applicant,
    required int offered,
  }) {
    final evaluated = PublicDemoSalaryOfferEvaluator.evaluate(
      applicant: applicant,
      offeredMonthlySalary: offered,
    );
    final requested = applicant.requestedMonthlySalary;
    if (offered >= requested) return evaluated;
    final atRequest = PublicDemoSalaryOfferEvaluator.evaluate(
      applicant: applicant,
      offeredMonthlySalary: requested,
    );
    final chance = chanceFor(requested: requested, offered: offered);
    final roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.hiringOffer,
      identifier: '${applicant.id}:$offered',
    ).nextInt(100);
    final accepted = atRequest.accepted && roll < _percentOf(chance);
    return PublicDemoSalaryOffer(
      requestedMonthlySalary: requested,
      offeredMonthlySalary: offered,
      // The verdict lives in acceptanceScore (accepted == score >= 60).
      acceptanceScore: accepted
          ? (evaluated.acceptanceScore < 60 ? 60 : evaluated.acceptanceScore)
          : (evaluated.acceptanceScore >= 60 ? 59 : evaluated.acceptanceScore),
      motivationDelta: evaluated.motivationDelta,
      trustDelta: evaluated.trustDelta,
    );
  }
}

enum PublicDemoHiringChance {
  /// At or above the request — no roll.
  certain('確実'),
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoHiringChance(this.label);
  final String label;
}
