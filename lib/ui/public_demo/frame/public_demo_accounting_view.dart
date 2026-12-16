import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_cash_forecast.dart';
import '../../../game/public_demo/public_demo_enterprise_value.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_state.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';

/// 会計タブ: 現金推移・収支・企業価値の内訳.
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
    this.monthlyExpenses = 0,
    this.bonusPaid = 0,
    this.loanRepaid = 0,
  });

  /// 公開版4〜9月検証: 出金の内訳（毎月の費用・賞与・返済）.
  final int monthlyExpenses;
  final int bonusPaid;
  final int loanRepaid;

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
      monthlyExpenses: next?.monthlyExpenses ?? 0,
      bonusPaid: next?.bonusPaid ?? 0,
      loanRepaid: next?.loanRepaid ?? 0,
      value: PublicDemoEnterpriseValue.evaluate(
        state: state,
        workflow: aggregate.workflow,
        departureCount: aggregate.management.departures.length,
      ),
    );
  }
}

class PublicDemoCashChart extends StatelessWidget {
  const PublicDemoCashChart({
    super.key,
    required this.points,
    this.fill = false,
  });

  final List<PublicDemoCashPoint> points;

  /// プレイ検証の指摘6: grow taller than [PublicDemoAccountingMetrics
  /// .chartMaxHeight] to take the tab's spare height (needs a bounded
  /// parent, e.g. an [Expanded]).
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final paint = CustomPaint(
      painter: _CashChartPainter(
        points: points,
        line: scheme.primary,
        grid: scheme.outlineVariant,
        text: scheme.onSurfaceVariant,
        labelStyle: DefaultTextStyle.of(context).style,
      ),
      child: const SizedBox.expand(),
    );
    return fill
        ? ConstrainedBox(
            key: const Key('public-demo-cash-chart'),
            constraints: const BoxConstraints(
              minHeight: PublicDemoAccountingMetrics.chartMaxHeight,
            ),
            child: paint,
          )
        : SizedBox(
            key: const Key('public-demo-cash-chart'),
            height: PublicDemoAccountingMetrics.chartMaxHeight,
            child: paint,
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

/// 会計タブ（第3.5段階・見た目はモックv3）: グラフと大きな数字が中心。
/// 現金の推移、今月末の収支（大きな数字3つ＋棒1本）、企業価値（大きな数字
/// ＋内訳の積み上げ棒）.
class PublicDemoAccountingSummary extends StatelessWidget {
  const PublicDemoAccountingSummary({
    super.key,
    required this.display,
    this.fill = false,
  });

  final PublicDemoAccountingDisplay display;

  /// The cash chart takes the spare height (no blank band under the cards).
  final bool fill;

  static const Color _netCashColor = Color(0xFF1E88E5);
  static const Color _earningColor = PublicDemoFacePalette.working;
  static const Color _waitingColor = Color(0xFF9E9E9E);
  static const Color _departureColor = PublicDemoFacePalette.danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = display.value;
    Widget label(String text) => Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
    );
    Widget big(String text, {Key? key, Color? color, double size = 22}) =>
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            key: key,
            maxLines: 1,
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        );
    Widget box({
      required Key key,
      required List<Widget> children,
      bool grow = false,
    }) => Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: grow ? MainAxisSize.max : MainAxisSize.min,
        children: children,
      ),
    );
    Widget figure(String name, int yen, {Key? key, Color? color}) => Expanded(
      // 数字どうしがくっつかないよう右に少し空ける.
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            label(name),
            // 公開版4〜9月検証: 数字を大きく（20 → 28）.
            big(publicDemoManYen(yen), key: key, color: color, size: 28),
          ],
        ),
      ),
    );
    Widget bar(List<(int, Color)> parts, {double height = 12, Key? key}) {
      final shown = [
        for (final p in parts)
          if (p.$1 > 0) p,
      ];
      return ClipRRect(
        key: key,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          height: height,
          child: shown.isEmpty
              ? ColoredBox(color: scheme.surfaceContainerHigh)
              // 中身のない色の箱は縦に伸ばさないと高さ0になり、棒が
              // 見えなかった（会計タブの空白の一因）. 縦いっぱいに広げる.
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final p in shown)
                      Expanded(
                        flex: math.max(1, p.$1 ~/ 10000),
                        child: ColoredBox(color: p.$2),
                      ),
                  ],
                ),
        ),
      );
    }

    Widget legend(Color color, String name, int yen) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            '$name ${publicDemoManYen(yen)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
    );

    final net = display.net;
    final outParts = [
      if (display.monthlyExpenses > 0)
        '給与・固定費 ${publicDemoManYen(display.monthlyExpenses)}',
      if (display.bonusPaid > 0) '賞与 ${publicDemoManYen(display.bonusPaid)}',
      if (display.loanRepaid > 0) '返済 ${publicDemoManYen(display.loanRepaid)}',
    ];
    final positives = [
      (math.max(0, value.netCash), _netCashColor),
      (math.max(0, value.earningPower), _earningColor),
    ];
    final negatives = [
      (math.max(0, -value.netCash), _departureColor),
      (value.waitingCost, _waitingColor),
      (value.departureLoss, _departureColor),
    ];
    final positiveTotal = positives.fold<int>(0, (a, p) => a + p.$1);
    final negativeTotal = negatives.fold<int>(0, (a, p) => a + p.$1);
    final scale = math.max(positiveTotal, negativeTotal);
    final chartBox = box(
      key: const Key('public-demo-accounting-chart-box'),
      grow: fill,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: label('現金の推移')),
            const SizedBox(width: 8),
            Flexible(child: label('点線＝見込み・赤線＝倒産')),
          ],
        ),
        if (fill)
          Expanded(
            child: PublicDemoCashChart(points: display.points, fill: true),
          )
        else
          PublicDemoCashChart(points: display.points),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (fill) Expanded(child: chartBox) else chartBox,
        const SizedBox(height: 8),
        box(
          key: const Key('public-demo-accounting-balance-3'),
          children: [
            label('${publicDemoMonthLabel(display.summaryMonth)}末の収支（見込み）'),
            Row(
              children: [
                figure('入金', display.revenue, color: _earningColor),
                figure('出金', display.expenses, color: _departureColor),
                figure(
                  '差し引き',
                  net,
                  key: const Key('public-demo-accounting-net'),
                  color: net < 0 ? _departureColor : _earningColor,
                ),
              ],
            ),
            const SizedBox(height: 4),
            bar(
              [
                (math.min(display.expenses, display.revenue), _departureColor),
                (math.max(0, net), _earningColor),
                (math.max(0, -net), const Color(0xFFFFCDD2)),
              ],
              height: 14,
              key: const Key('public-demo-accounting-balance-bar'),
            ),
            if (outParts.isNotEmpty) ...[
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '出金の内訳：${outParts.join('・')}',
                  key: const Key('public-demo-accounting-expense-parts'),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        box(
          key: const Key('public-demo-accounting-value-breakdown'),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      label('企業価値'),
                      big(
                        publicDemoManYen(value.value),
                        key: const Key('public-demo-accounting-value'),
                        size: 38,
                      ),
                    ],
                  ),
                ),
                Container(
                  key: const Key('public-demo-accounting-title'),
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    value.title.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // 積み上げ棒: 上段が足す分（純資金・稼ぐ力）、下段が引く分
            // （待機コスト・退職の損失）。同じ縮尺で並べる。
            Row(
              children: [
                Expanded(
                  flex: math.max(1, positiveTotal ~/ 10000),
                  child: bar(
                    positives,
                    key: const Key('public-demo-accounting-value-bar-plus'),
                  ),
                ),
                if (scale > positiveTotal)
                  Spacer(flex: math.max(1, (scale - positiveTotal) ~/ 10000)),
              ],
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                if (negativeTotal > 0)
                  Expanded(
                    flex: math.max(1, negativeTotal ~/ 10000),
                    child: bar(
                      negatives,
                      height: 8,
                      key: const Key('public-demo-accounting-value-bar-minus'),
                    ),
                  ),
                Spacer(flex: math.max(1, (scale - negativeTotal) ~/ 10000)),
              ],
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 10,
              runSpacing: 2,
              children: [
                legend(_netCashColor, '純資金', value.netCash),
                legend(_earningColor, '稼ぐ力', value.earningPower),
                legend(_waitingColor, '待機', -value.waitingCost),
                if (value.departureCount > 0)
                  KeyedSubtree(
                    key: const Key('public-demo-accounting-departure-loss'),
                    child: legend(
                      _departureColor,
                      '退職${value.departureCount}名',
                      -value.departureLoss,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
