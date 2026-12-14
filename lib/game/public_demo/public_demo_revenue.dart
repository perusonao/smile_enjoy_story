/// Monthly SES revenue for Public Demo 01.
///
/// 再設計 第1段階（2026-12-15 Owner決定）: the flat ¥600,000 × assigned
/// headcount is abolished. Each assignment bills its own contract price
/// ([PublicDemoAssignment.monthlyRate], see [PublicDemoAssignmentPricing]),
/// and [monthlyRevenueForRates] is the single sum every revenue path uses.
/// [monthlyRevenueForAssignedCount] remains only as the fallback for
/// headcount with no priced contract behind it (a legacy save's unpriced
/// assignment, or a caller with no roster at hand), billed at
/// [unpricedRatePerEngineer] — the entry band's midpoint.
class PublicDemoRevenue {
  const PublicDemoRevenue._();

  /// ¥/month for an engineer with no priced contract: the entry band's
  /// midpoint (入門 45〜55万円 → 50万円).
  static const int unpricedRatePerEngineer = 500000;

  /// Sum of the given per-engineer contract rates.
  static int monthlyRevenueForRates(Iterable<int> rates) {
    var total = 0;
    for (final rate in rates) {
      assert(rate >= 0, 'rate must not be negative');
      if (rate > 0) total += rate;
    }
    return total;
  }

  /// Fallback for [assignedCount] engineers with no priced contract.
  static int monthlyRevenueForAssignedCount(int assignedCount) {
    assert(assignedCount >= 0, 'assignedCount must not be negative');
    final normalizedCount = assignedCount < 0 ? 0 : assignedCount;
    return normalizedCount * unpricedRatePerEngineer;
  }

  /// [rates] when given, reconciled to [assignedCount] (cut, or padded
  /// with [unpricedRatePerEngineer]); otherwise the unpriced fallback.
  static int monthlyRevenue({
    required int assignedCount,
    List<int>? rates,
  }) {
    if (rates == null) return monthlyRevenueForAssignedCount(assignedCount);
    final count = assignedCount < 0 ? 0 : assignedCount;
    final used = rates.length > count ? rates.sublist(0, count) : rates;
    return monthlyRevenueForRates(used) +
        monthlyRevenueForAssignedCount(count - used.length);
  }
}
