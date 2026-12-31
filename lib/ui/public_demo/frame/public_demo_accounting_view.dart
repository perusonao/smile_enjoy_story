import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_enterprise_value.dart';
import '../../../game/public_demo/public_demo_numbers.dart';
import '../../../game/public_demo/public_demo_money_outlook.dart';
import '../../../game/public_demo/public_demo_office.dart';
import '../../../game/public_demo/public_demo_play_mode_result.dart';
import '../../../game/public_demo/public_demo_privacy_cert.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_state.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_glossary.dart';
import 'public_demo_money_sheet.dart';

/// 会計タブ: 現金推移・収支・企業価値の内訳.
class PublicDemoAccountingMetrics {
  const PublicDemoAccountingMetrics._();

  static const double chartMaxHeight = 150;

  /// 余りを埋めるときのグラフの最小の高さ（オフィスの欄を入れても
  /// 360×800 でスクロールしない高さ）. 私生活エピソードの見舞金・接待費が
  /// 「その他：出来事」に出て、「今月すでに動いた分」と2行になっても収まるよう、
  /// 88 から 74 に詰めた（2026-12-20）. 社員10人以上の盤面の
  /// 19px のはみ出しを直すため 66 に詰めた（2026-12-24）. 称号の基準の1行を
  /// 足した分、同じ盤面が収まるよう 51 に詰めた（2026-12-27）.
  /// 企業価値の棒を足す分と引く分の凡例に分けた分、35 に詰めた（2026-12-30）.
  static const double chartMinFillHeight = 35;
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
    required this.value,
    required this.summaryMonth,
    this.outlook,
    this.office,
    this.modeLine,
    this.certLine,
  });

  /// Pマーク／ISMSの取得状況の一行（Owner決定 2026-12-20）. null なら出さない.
  final String? certLine;

  /// 製品版3モード: 遊び方の進み・結果の1行（体験版は null）.
  final String? modeLine;

  /// レイアウトレビュー: ほかの画面にないオフィス段階の条件（null なら出さない）.
  final PublicDemoAccountingOffice? office;

  /// Past month-end cash (solid), then the outlook (dotted).
  final List<PublicDemoCashPoint> points;

  /// お金の見込み統一: this month's money, the same outlook the home's
  /// 内訳シート shows (null once no close is ahead).
  final PublicDemoMoneyOutlook? outlook;
  final int summaryMonth;
  final PublicDemoEnterpriseValueBreakdown value;

  static PublicDemoAccountingDisplay of(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    final history = aggregate.management.cashHistory;
    final outlook = aggregate.moneyOutlook;
    final forecast = aggregate.cashForecast(monthsAhead: 12);
    // The dotted line starts at the outlook's month-end (the same number as
    // the home and the breakdown); the later months keep the forecast's own
    // month-to-month changes from there.
    final first = forecast.months.firstOrNull;
    final shift = outlook == null || first == null
        ? 0
        : outlook.closingCash - first.closingCash;
    // 製品版3モード: 2年目からは今の年度（前の3月末〜この3月）だけを描く.
    final offset = PublicDemoCalendar.monthsPerYear * (state.year - 1);
    bool inYear(int month) => month >= offset + 3 && month <= offset + 15;
    final points = <PublicDemoCashPoint>[
      // 期首（4月の始まり）.
      if (offset == 0)
        PublicDemoCashPoint(
          3,
          PublicDemoState.aprilStart().cash,
          future: false,
        ),
      for (final entry
          in history.entries.toList()
            ..sort((a, b) => int.parse(a.key).compareTo(int.parse(b.key))))
        if (inYear(int.parse(entry.key)))
          PublicDemoCashPoint(
            int.parse(entry.key) - offset,
            entry.value,
            future: false,
          ),
      if (outlook != null)
        for (final month in forecast.months)
          if (inYear(month.month))
            PublicDemoCashPoint(
              month.month - offset,
              month.closingCash + shift,
              future: true,
            ),
    ];
    final value = aggregate.enterpriseValue;
    return PublicDemoAccountingDisplay(
      points: points,
      outlook: outlook,
      summaryMonth: state.month,
      office: PublicDemoAccountingOffice(
        stage: aggregate.officeStage,
        headcount: aggregate.officeHeadcount,
        joining: aggregate.officeBreakdown.joining,
        nextMoveCost: switch (aggregate.officeStage.next) {
          final next? => aggregate.officeMoveCostTo(next),
          null => null,
        },
      ),
      value: value,
      certLine: PublicDemoPrivacy.statusLabelIn(
        aggregate.management,
        state.month,
      ),
      modeLine:
          PublicDemoPlayModeResult.finalLine(state, value.value) ??
          PublicDemoPlayModeResult.progressLine(state, value.value),
    );
  }
}

/// 会計タブのオフィスの行: 今の段階・人数・家賃と、次の段階の条件.
class PublicDemoAccountingOffice {
  const PublicDemoAccountingOffice({
    required this.stage,
    required this.headcount,
    this.joining = 0,
    this.nextMoveCost,
  });

  final PublicDemoOfficeStage stage;
  final int headcount;
  final int joining;

  /// 次の段階へ移るときに払うお金（今の敷金を引いた額）.
  final int? nextMoveCost;

  /// 「ワンルーム 3/5人・家賃8万円/月」.
  String get currentLine =>
      '${stage.label} $headcount/${stage.capacity}人'
      '${joining > 0 ? '（入社予定$joining含む）' : ''}・'
      '家賃${publicDemoManYen(stage.monthlyRent)}/月';

  /// 「次は小さなオフィス：8人まで・家賃18万円・移転44万円」.
  String get nextLine => switch ((stage.next, nextMoveCost)) {
    (final next?, final cost?) =>
      '${headcount >= stage.capacity ? '満員。' : ''}'
          '次は${next.label}：${next.capacity}人まで・家賃'
          '${publicDemoManYen(next.monthlyRent)}・移転${publicDemoManYen(cost)}',
    _ => 'いちばん広いオフィスです',
  };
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
              minHeight: PublicDemoAccountingMetrics.chartMinFillHeight,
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

/// 企業価値の棒と凡例の1項目（[yen] は0以上。[always] は0でも凡例に出す）.
typedef _ValuePart = ({
  String name,
  int yen,
  Color color,
  String? term,
  Key? key,
  bool always,
});

/// 会計タブ（第3.5段階・見た目はモックv3）: グラフと大きな数字が中心。
/// 現金の推移、今月末の現金と内訳（ホームの内訳シートと同じ）、企業価値
/// （大きな数字＋内訳の積み上げ棒）.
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
  static const Color _discountColor = Color(0xFFBCAAA4);
  static const Color _inHouseColor = Color(0xFF66BB6A);
  static const Color _negativeCashColor = Color(0xFFE57373);
  static const Color _fixedCostColor = Color(0xFF8D6E63);
  static const Color _bonusColor = Color(0xFFFFA726);
  static const Color _departureColor = PublicDemoFacePalette.danger;

  /// 「ランク（万円） S1200〜 A900〜 B600〜 C300〜 D300未満」. 線は年度結果と
  /// 同じ [PublicDemoCompanyTitle.linesForYear]（年で変わる）。今の段階は太字.
  /// 360幅で縮まずに読めるよう、単位は先頭に1回だけ出す.
  static TextSpan _titleLines(
    PublicDemoEnterpriseValueBreakdown value,
    ColorScheme scheme,
  ) {
    final lines = PublicDemoCompanyTitle.linesForYear(value.year);
    String man(int yen) => '${yen ~/ 10000}';
    TextSpan item(PublicDemoCompanyTitle title, String text) => TextSpan(
      text: ' ${title.label}$text',
      style: title == value.title
          ? TextStyle(fontWeight: FontWeight.w900, color: scheme.primary)
          : null,
    );
    return TextSpan(
      children: [
        const TextSpan(text: 'ランク（万円）'),
        for (final (title, line) in lines.reversed)
          item(title, '${man(line)}〜'),
        item(PublicDemoCompanyTitle.d, '${man(lines.first.$2)}未満'),
      ],
    );
  }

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

    Widget legend(Color color, String name, int yen, {String? term}) {
      final row = Row(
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
              style: const TextStyle(fontSize: 11.5, height: 1.15),
            ),
          ),
        ],
      );
      return term == null
          ? row
          : PublicDemoTerm(term: term, showIcon: false, child: row);
    }

    final earningDiscount =
        value.unprovenDiscount +
        value.retentionDiscount +
        value.partnerShortfall;
    // 割引の名前は内訳の文（[PublicDemoValueBreakdownText]）と同じ.
    final discounts = [
      if (value.unprovenDiscount > 0)
        '実績の浅い分 −${publicDemoManYen(value.unprovenDiscount)}',
      if (value.retentionDiscount > 0)
        '定着の割引 −${publicDemoManYen(value.retentionDiscount)}',
      if (value.partnerShortfall > 0)
        'BP契約の残り分 −${publicDemoManYen(value.partnerShortfall)}',
    ];
    // 1行に並べると縮んで読めないので、2項目ずつ折り返す.
    final discountLines = [
      for (var i = 0; i < discounts.length; i += 2)
        discounts.sublist(i, math.min(i + 2, discounts.length)).join('・'),
    ];
    // 足す分と引く分は別の棒と凡例にする（2026-12-30）. 以前は棒が名前なしで
    // 2本並び、割引と固定費の色は凡例になく、借入超過の純資金は「純資金」の
    // 青い丸のまま下の赤い棒に入っていた. 凡例と棒は同じ一覧から作る.
    _ValuePart part(
      String name,
      int yen,
      Color color, {
      String? term,
      Key? key,
      bool always = false,
    }) => (
      name: name,
      yen: yen,
      color: color,
      term: term,
      key: key,
      always: always,
    );
    final netCashName = value.officeDeposit > 0 ? '純資金（敷金込み）' : '純資金';
    final plus = [
      if (value.netCash >= 0)
        part(netCashName, value.netCash, _netCashColor, always: true),
      part(
        '稼ぐ力',
        value.earningPower,
        _earningColor,
        term: '稼ぐ力',
        always: true,
      ),
      part('自社開発', value.inHouseValue, _inHouseColor),
    ];
    // 引く分（[yen] は引く大きさ. 凡例には「−」を付けて出す）.
    final minus = [
      if (value.netCash < 0)
        part(netCashName, -value.netCash, _negativeCashColor),
      part(
        '待機',
        value.waitingCost,
        _waitingColor,
        term: '待機コスト',
        always: true,
      ),
      part('固定費', value.fixedCost, _fixedCostColor, term: '固定費・賞与'),
      part('賞与の積立', value.bonusReserve, _bonusColor, term: '固定費・賞与'),
      // 実績の浅い分・定着の割引・BP契約の残り分は1項目にまとめる（内訳の
      // 名前と額は純資金の内訳の下に出る。凡例を分けると360×800に収まらない）.
      part('稼ぐ力の割引', earningDiscount, _discountColor),
      if (value.departureCount > 0)
        part(
          '退職${value.departureCount}名',
          value.departureLoss,
          _departureColor,
          key: const Key('public-demo-accounting-departure-loss'),
          always: true,
        ),
      part(
        '資金ショート歴',
        value.creditPenalty,
        _departureColor,
        key: const Key('public-demo-accounting-credit-penalty'),
      ),
    ];
    final plusTotal = plus.fold<int>(0, (a, p) => a + p.yen);
    final minusTotal = minus.fold<int>(0, (a, p) => a + p.yen);
    final scale = math.max(plusTotal, minusTotal);
    // 万円に丸めた足し引きが合わない月は、「＝」ではなく「≒」にする.
    final formulaSign =
        PublicDemoNumbers.man(plusTotal) - PublicDemoNumbers.man(minusTotal) ==
            PublicDemoNumbers.man(value.value)
        ? '＝'
        : '≒';
    // 1つの組: 棒（2組は同じ縮尺）と、「足す/引く 合計」で始まる凡例.
    List<Widget> side({
      required String name,
      required String total,
      required List<_ValuePart> parts,
      required int sum,
      required bool negative,
      required Key barKey,
      required Key totalKey,
    }) => [
      Row(
        children: [
          if (sum > 0)
            Expanded(
              flex: math.max(1, sum ~/ 10000),
              child: bar(
                [for (final p in parts) (p.yen, p.color)],
                height: 8,
                key: barKey,
              ),
            ),
          if (scale > sum)
            Spacer(flex: math.max(1, (scale - sum) ~/ 10000)),
        ],
      ),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '$name $total',
            key: totalKey,
            style: const TextStyle(
              fontSize: 13,
              height: 1.15,
              fontWeight: FontWeight.w800,
            ),
          ),
          for (final p in parts)
            if (p.always || p.yen > 0)
              KeyedSubtree(
                key: p.key,
                child: legend(
                  p.color,
                  p.name,
                  negative ? -p.yen : p.yen,
                  term: p.term,
                ),
              ),
        ],
      ),
    ];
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
        const SizedBox(height: 4),
        box(
          key: const Key('public-demo-accounting-balance-3'),
          children: [
            if (display.outlook case final outlook?) ...[
              PublicDemoMoneyBreakdown(outlook: outlook, incomeTotals: true),
            ] else
              label('${publicDemoMonthLabel(display.summaryMonth)}の見込みはありません'),
          ],
        ),
        if (display.office case final office?) ...[
          const SizedBox(height: 4),
          box(
            key: const Key('public-demo-accounting-office'),
            children: [
              Row(
                children: [
                  label('オフィス'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        office.currentLine,
                        key: const Key('public-demo-accounting-office-current'),
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        office.nextLine,
                        key: const Key('public-demo-accounting-office-next'),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          color: office.headcount >= office.stage.capacity
                              ? const Color(0xFFE65100)
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  if (display.certLine case final cert?) ...[
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 140),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '認証：$cert',
                          key: const Key('public-demo-accounting-cert'),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
        const SizedBox(height: 4),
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
                      PublicDemoTerm(
                        term: '企業価値',
                        // 固定費の内訳は見出しの行に並べて、高さを増やさない.
                        child: value.fixedCost > 0
                            ? FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '企業価値（6か月分・固定費＝管理費'
                                  '${publicDemoManYen(value.monthlyIndirectCost)}'
                                  '＋家賃${publicDemoManYen(value.monthlyRent)}/月）',
                                  key: const Key(
                                    'public-demo-accounting-fixed-cost-detail',
                                  ),
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              )
                            : label('企業価値（稼ぐ力・費用は6か月分）'),
                      ),
                      // 純資金の内訳（2026-12-24 定期テストプレイ）は、大きな
                      // 数字の横に置いて高さを増やさない（360×800）.
                      Row(
                        children: [
                          // 文字を大きくしても横にはみ出さないように縮める.
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 160),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: big(
                                publicDemoManYen(value.value),
                                key: const Key('public-demo-accounting-value'),
                                size: 38,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                '純資金 ${publicDemoManYen(value.netCash)}＝\n'
                                '現金${publicDemoManYen(value.cash)}'
                                '+売掛金${publicDemoManYen(value.pendingRevenue)}'
                                '−借入残${publicDemoManYen(value.loanBalance)}'
                                '${value.officeDeposit > 0 ? '+敷金${publicDemoManYen(value.officeDeposit)}' : ''}'
                                '${discountLines.isEmpty ? '' : '\n${discountLines.join('\n')}'}',
                                key: const Key(
                                  'public-demo-accounting-net-cash',
                                ),
                                textAlign: TextAlign.right,
                                maxLines: 3,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.2,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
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
            // 称号（ランク）の線。丸の1文字だけでは、何で決まるか分からない.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text.rich(
                key: const Key('public-demo-accounting-title-lines'),
                _titleLines(value, scheme),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.2,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (display.modeLine case final line?)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  line,
                  key: const Key('public-demo-accounting-mode-line'),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
              ),
            // 企業価値の式: 足す合計 − 引く合計 ＝ 企業価値. 大きく出す.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '足す ${publicDemoManYen(plusTotal)} − '
                '引く ${publicDemoManYen(minusTotal)} $formulaSign '
                '${publicDemoManYen(value.value)}',
                key: const Key('public-demo-accounting-value-formula'),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 17,
                  height: 1.15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            ...side(
              name: '足す',
              total: publicDemoManYen(plusTotal, signed: true),
              parts: plus,
              sum: plusTotal,
              negative: false,
              barKey: const Key('public-demo-accounting-value-bar-plus'),
              totalKey: const Key('public-demo-accounting-value-plus-total'),
            ),
            const SizedBox(height: 2),
            ...side(
              name: '引く',
              total: publicDemoManYen(-minusTotal),
              parts: minus,
              sum: minusTotal,
              negative: true,
              barKey: const Key('public-demo-accounting-value-bar-minus'),
              totalKey: const Key('public-demo-accounting-value-minus-total'),
            ),
          ],
        ),
      ],
    );
  }
}
