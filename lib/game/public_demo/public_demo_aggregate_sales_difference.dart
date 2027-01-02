part of 'public_demo_aggregate.dart';

/// 売上差の内訳（2027-01-02 昼テストプレイ: 月末の経営結果の売上が、単価の合計
/// とも先月とも違うのに理由が出なかった）.
///
/// 月の請求は、契約の単価に精算幅の超過・控除を足した額で、稼働時間は月ごとに
/// 変わる。参画の開始・終了や単価の更新でも動く。ここでは、締めた月の請求
/// （[PublicDemoAssignmentPricing.assignedBillings] と同じもの）と、その前の
/// 締めの請求を人ごとに比べて、差の理由を金額の大きい順に返す。表示だけで、
/// 請求額は変えない.
extension PublicDemoSalesDifference on PublicDemoAggregate {
  /// 締める直前の自分（this）と、締めた後の [closed] から作る。差が万円単位で
  /// 出ない月は空.
  List<PublicDemoSalesDifferenceLine> salesDifferenceAfter(
    PublicDemoAggregate closed,
  ) {
    final previous = management.receivableShares;
    final current = closed.management.receivableShares;
    final month = state.month;
    final lines = <PublicDemoSalesDifferenceLine>[];
    for (final id in {...previous.keys, ...current.keys}) {
      final before = previous[id] ?? 0;
      final now = current[id] ?? 0;
      final name = closed._moneyNameOf(id);
      void add(PublicDemoSalesDifferenceReason reason, int amount) {
        if (amount == 0) return;
        lines.add(
          PublicDemoSalesDifferenceLine(
            name: name,
            reason: reason,
            amount: amount,
          ),
        );
      }

      final assignment =
          workflow.assignments.where((a) => a.engineerId == id).firstOrNull ??
          closed.workflow.assignments
              .where((a) => a.engineerId == id)
              .firstOrNull;
      final settled = assignment == null
          ? null
          : PublicDemoAssignmentPricing.settlementFor(
              runSeed: state.runSeed,
              month: month,
              assignment: assignment,
            );
      // 今月の請求のうち、単価からの超過・控除の分.
      final settlement = settled == null || settled.amount != now
          ? 0
          : settled.adjustment;
      if (before == 0) {
        add(PublicDemoSalesDifferenceReason.started, now - settlement);
        add(PublicDemoSalesDifferenceReason.settlement, settlement);
        continue;
      }
      if (now == 0) {
        add(PublicDemoSalesDifferenceReason.ended, -before);
        continue;
      }
      if (before == now) continue;
      if (settled == null || settled.amount != now) {
        add(PublicDemoSalesDifferenceReason.priceChanged, now - before);
        continue;
      }
      // 先月の請求を作った単価を、同じ案件・先月の稼働時間から逆に探す.
      final lastPrice = _lastBilledPrice(
        assignment!,
        month: month - 1,
        amount: before,
        price: settled.price,
      );
      if (lastPrice == null) {
        add(PublicDemoSalesDifferenceReason.priceChanged, now - before);
        continue;
      }
      add(PublicDemoSalesDifferenceReason.priceChanged,
          settled.price - lastPrice);
      // 精算の分の変化（今月の超過・控除 − 先月の超過・控除）.
      add(
        PublicDemoSalesDifferenceReason.settlement,
        settlement - (before - lastPrice),
      );
    }
    lines.sort((a, b) => b.amount.abs().compareTo(a.amount.abs()));
    return lines;
  }

  /// [month] の請求が [amount] になる単価（1万円刻みで今の単価の近くを探す）.
  int? _lastBilledPrice(
    PublicDemoAssignment assignment, {
    required int month,
    required int amount,
    required int price,
  }) {
    final past = PublicDemoAssignmentPricing.settlementFor(
      runSeed: state.runSeed,
      month: month,
      assignment: assignment,
    );
    if (past == null) return null;
    for (var step = 0; step <= 30; step++) {
      for (final sign in step == 0 ? const [1] : const [1, -1]) {
        final candidate = price + sign * step * 10000;
        if (candidate <= 0) continue;
        if (past.range.settle(candidate, past.hours) == amount) {
          return candidate;
        }
      }
    }
    return null;
  }

  /// この月の精算（超過・控除）が出ている人。来月入るお金の内訳に添える.
  Map<String, int> get settlementAdjustmentsThisMonth => {
    for (final billing in PublicDemoAssignmentPricing.assignedBillings(
      state: state,
      workflow: workflow,
    ))
      if (billing.engineerId != null && billing.amount != billing.rate)
        billing.engineerId!: billing.amount - billing.rate,
  };
}

enum PublicDemoSalesDifferenceReason {
  settlement('精算'),
  started('参画開始'),
  ended('参画終了'),
  priceChanged('単価の変更');

  const PublicDemoSalesDifferenceReason(this.label);

  final String label;
}

class PublicDemoSalesDifferenceLine {
  const PublicDemoSalesDifferenceLine({
    required this.name,
    required this.reason,
    required this.amount,
  });

  final String name;
  final PublicDemoSalesDifferenceReason reason;

  /// 先月の請求との差（円。増えたら正）.
  final int amount;
}
