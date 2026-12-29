import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_money_outlook.dart';
import '../../game/public_demo/public_demo_monthly_cash_flow.dart';
import '../../game/public_demo/public_demo_month_label.dart';
import '../theme.dart';

/// A compact, player-facing explanation of a completed Public Demo month's
/// cash movement (FINANCE-UX-1).
///
/// This renders only [PublicDemoMonthlyCashFlow]'s recorded facts — it does
/// not recompute salary, revenue, or receivables. The always-visible rows
/// satisfy the core accounting contract (openingCash + inflow - outflow =
/// closingCash) at a glance; the itemized breakdown and the 30-day
/// receivable explanation live behind an [ExpansionTile] so the card stays
/// short on a phone screen.
class PublicDemoMonthlyCashFlowCard extends StatelessWidget {
  const PublicDemoMonthlyCashFlowCard({
    super.key,
    required this.flow,
    this.money,
  });

  final PublicDemoMonthlyCashFlow flow;

  /// 同じ月の内訳（[PublicDemoMoneyCommands.latestMoneyResult] の実績）.
  /// 認証・移転・福利厚生などの出金は記録の給与の中にあるので、ここから
  /// 行に分ける. null なら [flow] の項目だけで作る.
  final PublicDemoMoneyMonth? money;

  @override
  Widget build(BuildContext context) {
    final monthLabel = publicDemoMonthLabel(flow.month);
    final money =
        this.money ?? PublicDemoMoneyMonth.fromFlow(flow, eventCash: 0);
    // 出金の行: 足すと必ず「支出合計」（[PublicDemoMoneyMonth.paidOut]）になる.
    final paidRows = <(String, int)>[
      ('給与', money.labor),
      ('固定費', money.rent),
      for (final item in money.otherItems)
        if (item.kind != PublicDemoMoneyItemKind.foundingLoan &&
            item.kind != PublicDemoMoneyItemKind.extraLoan)
          (_labelOf(item.kind), item.amount),
    ];
    return Card(
      key: const Key('public-demo-monthly-cash-flow-card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$monthLabel 月次決算：現金の内訳',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _Row('月初現金', formatYen(flow.openingCash)),
            _Row('入金', '+${formatYen(flow.cashReceived)}'),
            if (money.borrowed != 0)
              _Row('借入れ（入金）', _signed(money.borrowed)),
            _Row('支出合計', _signed(-money.paidOut)),
            const Divider(height: 16),
            _Row(
              '月末現金',
              formatYen(flow.closingCash),
              emphasis: true,
              color: flow.closingCash >= 0
                  ? Colors.green.shade700
                  : Colors.red.shade700,
            ),
            const SizedBox(height: 10),
            _Row('売上', formatYen(flow.revenue)),
            _Row('売掛金（来月入金予定）', formatYen(flow.receivables)),
            if (flow.revenue > 0) ...[
              const SizedBox(height: 4),
              Text(
                '今月の売上は来月に入金されます',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            // Own PageStorage slot: the tab's scroll offset (a double) and this
            // tile's expanded flag (a bool) must not share one identifier.
            KeyedSubtree(
              key: const PageStorageKey(
                'public-demo-monthly-cash-flow-expansion',
              ),
              child: Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  key: const Key('public-demo-monthly-cash-flow-details'),
                  tilePadding: EdgeInsets.zero,
                  title: const Text('支出の内訳を見る', style: TextStyle(fontSize: 13)),
                  childrenPadding: const EdgeInsets.only(bottom: 4),
                  children: [
                    for (final (label, amount) in paidRows)
                      _Row(label, _signed(-amount)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 「-¥300,000」「+¥500,000」. 出金は負で渡す.
String _signed(int yen) => '${yen <= 0 ? '-' : '+'}${formatYen(yen.abs())}';

String _labelOf(PublicDemoMoneyItemKind kind) => switch (kind) {
  PublicDemoMoneyItemKind.training => '研修費',
  PublicDemoMoneyItemKind.recruitment => '採用費',
  PublicDemoMoneyItemKind.loanRepaid => '融資返済',
  PublicDemoMoneyItemKind.office => '移転・戻り',
  PublicDemoMoneyItemKind.certification => 'Pマーク・ISMS',
  PublicDemoMoneyItemKind.partner => '協力会社',
  _ => kind.label,
};

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.emphasis = false, this.color});

  final String label;
  final String value;
  final bool emphasis;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: emphasis ? 15 : 13.5,
              fontWeight: emphasis ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        // SES ACCOUNTING-UI-PHASE-1: at a large TextScaler (2.0), the
        // longest real label/value pairs in this card's own breakdown
        // (e.g. "売掛金（来月入金予定）" / a 7-digit yen figure) together
        // exceeded the 360px width even with the label already `Expanded`
        // — the un-flexible value `Text` kept demanding its full intrinsic
        // width. `Flexible` + `FittedBox(scaleDown)` mirrors the existing
        // `_Tile` pattern in `public_demo_cash_shortage_card.dart`: it only
        // affects painting (scales down to fit), never the underlying text
        // data, so every existing `find.text(value)` assertion is unaffected.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(
                fontSize: emphasis ? 15 : 13.5,
                fontWeight: emphasis ? FontWeight.bold : FontWeight.w600,
                color: color,
              ),
              maxLines: 1,
            ),
          ),
        ),
      ],
    ),
  );
}
