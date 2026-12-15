import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_cash_forecast.dart';
import '../../../game/public_demo/public_demo_enterprise_value.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_state.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';

/// 再設計 第3段階: 会計タブの上段（現金推移・収支3行・企業価値内訳）.
class PublicDemoAccountingMetrics {
  const PublicDemoAccountingMetrics._();

  static const double chartMaxHeight = 150;
}

class PublicDemoCashPoint {
  const PublicDemoCashPoint(this.month, this.cash, {required this.future});

  final int month;
  final int cash;
  final bool future;
}

class PublicDemoAccountingDisplay {
  const PublicDemoAccountingDisplay({
    required this.points,
    required this.revenue,
    required this.expenses,
    required this.net,
    required this.value,
    required this.summaryMonth,
  });

  /// Past month-end cash (solid), today, then the forecast (dotted).
  final List<PublicDemoCashPoint> points;

  /// 収支3行（今月末の見込み）.
  final int revenue;
  final int expenses;
  final int net;
  final int summaryMonth;
  final PublicDemoEnterpriseValueBreakdown value;

  static PublicDemoAccountingDisplay of(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    final history = aggregate.management.cashHistory;
    final forecast = PublicDemoCashForecast.forecast(
      state: state,
      workflow: aggregate.workflow,
      monthsAhead: 12,
    );
    final points = <PublicDemoCashPoint>[
      // 期首（4月の始まり）.
      PublicDemoCashPoint(3, PublicDemoState.aprilStart().cash, future: false),
      for (final entry
          in history.entries.toList()
            ..sort((a, b) => int.parse(a.key).compareTo(int.parse(b.key))))
        PublicDemoCashPoint(int.parse(entry.key), entry.value, future: false),
      for (final month in forecast.months)
        PublicDemoCashPoint(month.month, month.closingCash, future: true),
    ];
    final next = forecast.months.firstOrNull;
    final revenue = next?.cashReceived ?? 0;
    final expenses = next == null
        ? 0
        : next.monthlyExpenses + next.bonusPaid + next.loanRepaid;
    return PublicDemoAccountingDisplay(
      points: points,
      revenue: revenue,
      expenses: expenses,
      net: revenue - expenses,
      summaryMonth: state.month,
      value: PublicDemoEnterpriseValue.evaluate(
        state: state,
        workflow: aggregate.workflow,
        departureCount: aggregate.management.departures.length,
      ),
    );
  }
}

class PublicDemoCashChart extends StatelessWidget {
  const PublicDemoCashChart({super.key, required this.points});

  final List<PublicDemoCashPoint> points;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      key: const Key('public-demo-cash-chart'),
      height: PublicDemoAccountingMetrics.chartMaxHeight,
      child: CustomPaint(
        painter: _CashChartPainter(
          points: points,
          line: scheme.primary,
          grid: scheme.outlineVariant,
          text: scheme.onSurfaceVariant,
          labelStyle: DefaultTextStyle.of(context).style,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _CashChartPainter extends CustomPainter {
  _CashChartPainter({
    required this.points,
    required this.line,
    required this.grid,
    required this.text,
    required this.labelStyle,
  });

  /// 画面の文字設定（フォント）を図の目盛りにも使う。
  final TextStyle labelStyle;
  final List<PublicDemoCashPoint> points;
  final Color line;
  final Color grid;
  final Color text;

  static const double _left = 34;
  static const double _bottom = 16;
  static const double _top = 8;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    const firstMonth = 3;
    const lastMonth = 15;
    final values = [for (final p in points) p.cash, 0];
    final maxV = values.reduce(math.max).toDouble();
    final minV = values.reduce(math.min).toDouble();
    final span = math.max(1.0, maxV - minV);
    final chartW = size.width - _left - 4;
    final chartH = size.height - _top - _bottom;
    double x(int month) =>
        _left + chartW * (month - firstMonth) / (lastMonth - firstMonth);
    double y(num v) => _top + chartH * (1 - (v - minV) / span);

    // 倒産ライン（現金0）.
    final zeroY = y(0);
    final danger = Paint()
      ..color = PublicDemoFrameColors.danger
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(_left, zeroY),
      Offset(size.width - 4, zeroY),
      danger,
    );
    _label(canvas, '倒産', Offset(0, zeroY - 7), PublicDemoFrameColors.danger);
    _label(canvas, '${(maxV / 10000).round()}万', Offset(0, _top - 2), text);

    // 月の目盛り（4・7・10・1・3月）.
    for (final month in const [4, 7, 10, 13, 15]) {
      _label(
        canvas,
        publicDemoMonthLabel(month),
        Offset(x(month) - 8, size.height - _bottom + 2),
        text,
      );
    }

    final solid = Paint()
      ..color = line
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    final dotted = Paint()
      ..color = line.withValues(alpha: 0.7)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 1; i < points.length; i++) {
      final a = Offset(x(points[i - 1].month), y(points[i - 1].cash));
      final b = Offset(x(points[i].month), y(points[i].cash));
      if (points[i].future) {
        _dash(canvas, a, b, dotted);
      } else {
        canvas.drawLine(a, b, solid);
      }
    }
    final dot = Paint()..color = line;
    for (final p in points) {
      canvas.drawCircle(Offset(x(p.month), y(p.cash)), p.future ? 2 : 3, dot);
    }
  }

  void _dash(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 4.0;
    const gap = 3.0;
    final total = (b - a).distance;
    final dir = (b - a) / total;
    var d = 0.0;
    while (d < total) {
      final end = math.min(d + dash, total);
      canvas.drawLine(a + dir * d, a + dir * end, paint);
      d = end + gap;
    }
  }

  void _label(Canvas canvas, String value, Offset at, Color color) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: labelStyle.copyWith(fontSize: 12, color: color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, at);
  }

  @override
  bool shouldRepaint(covariant _CashChartPainter old) =>
      old.points != points || old.line != line;
}

class PublicDemoAccountingSummary extends StatelessWidget {
  const PublicDemoAccountingSummary({super.key, required this.display});

  final PublicDemoAccountingDisplay display;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = display.value;
    Widget row(
      String label,
      int yen, {
      Key? key,
      bool bold = false,
      Color? color,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text(
            publicDemoManYen(yen, signed: bold),
            key: key,
            style: TextStyle(
              fontSize: PublicDemoFrameMetrics.numberFont,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
    Widget box({
      required Key key,
      required String title,
      required List<Widget> children,
    }) => Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: PublicDemoFrameMetrics.bodyFont,
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          ...children,
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        box(
          key: const Key('public-demo-accounting-chart-box'),
          title: '現金の推移（実線＝これまで、点線＝見込み、赤線＝倒産ライン）',
          children: [PublicDemoCashChart(points: display.points)],
        ),
        const SizedBox(height: 8),
        box(
          key: const Key('public-demo-accounting-balance-3'),
          title: '${publicDemoMonthLabel(display.summaryMonth)}末の収支（見込み）',
          children: [
            row('入金', display.revenue),
            row('出金（給与・経費・返済）', -display.expenses),
            row(
              '差し引き',
              display.net,
              key: const Key('public-demo-accounting-net'),
              bold: true,
              color: display.net < 0
                  ? PublicDemoFrameColors.danger
                  : PublicDemoFrameColors.positive,
            ),
          ],
        ),
        const SizedBox(height: 8),
        box(
          key: const Key('public-demo-accounting-value-breakdown'),
          title: '企業価値の内訳（いつでも同じ式）',
          children: [
            row('純資金（現金＋未入金−借入）', value.netCash),
            row(
              '稼ぐ力 ${publicDemoManYen(value.monthlyGrossProfit)}×6か月×定着${value.retentionCoefficient}',
              value.earningPower,
            ),
            row('待機コスト（6か月分）', -value.waitingCost),
            if (value.departureCount > 0)
              row(
                '退職の損失 ${value.departureCount}名×採用費${publicDemoManYen(PublicDemoEnterpriseValue.replacementCostPerDeparture)}',
                -value.departureLoss,
                key: const Key('public-demo-accounting-departure-loss'),
              ),
            const Divider(height: 8),
            row(
              '企業価値（${value.title.label}）',
              value.value,
              key: const Key('public-demo-accounting-value'),
              bold: true,
            ),
          ],
        ),
      ],
    );
  }
}
