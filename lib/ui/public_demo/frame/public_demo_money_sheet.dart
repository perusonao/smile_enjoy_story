import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_bonus.dart';
import '../../../game/public_demo/public_demo_bonus_reserve.dart';
import '../../../game/public_demo/public_demo_money_outlook.dart';
import '../../../game/public_demo/public_demo_numbers.dart';
import '../../../game/public_demo/public_demo_settlement.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart' show publicDemoManYen;
import 'public_demo_person_name.dart';

/// お金の見込み統一（2026-12-17）: the one breakdown of this month's money,
/// drawn the same way in the 内訳シート (ホーム上部の現金を押す) and on the
/// 会計タブ. Every number comes from [PublicDemoMoneyOutlook], a trial run
/// of the month's own close, so it matches the month-end result.
class PublicDemoMoneyColors {
  const PublicDemoMoneyColors._();

  static const Color income = PublicDemoFacePalette.working;
  static const Color labor = Color(0xFFE53935);
  static const Color rent = Color(0xFFFB8C00);
  static const Color other = Color(0xFF8E24AA);
  static const Color later = Color(0xFF81C784);
}

/// Opens the 内訳シート. Read-only: it only shows the outlook.
Future<void> showPublicDemoMoneySheet(
  BuildContext context,
  PublicDemoMoneyOutlook outlook,
) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(maxHeight: height * 0.9),
    builder: (context) => SafeArea(
      top: false,
      child: Padding(
        key: const Key('public-demo-money-sheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        // 低い画面・大きい文字では下の「閉じる」が切れるので、入らないとき
        // だけスクロールする.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PublicDemoMoneyBreakdown(outlook: outlook),
              const SizedBox(height: 10),
              PublicDemoMoneyIncomeLists(outlook: outlook),
              const SizedBox(height: 8),
              Text(
                [
                  PublicDemoMoneyDefinitions.income,
                  PublicDemoMoneyDefinitions.labor,
                  PublicDemoMoneyDefinitions.rounding,
                ].join('\n'),
                key: const Key('public-demo-money-definitions'),
                style: TextStyle(
                  fontSize: 11,
                  height: 1.35,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                key: const Key('public-demo-money-sheet-close'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('閉じる'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 月末の現金（大きな数字）と、そこまでの4つの内訳（入金・人件費・家賃・
/// その他）と1本の棒. 今月すでに払った分は1行で添える.
class PublicDemoMoneyBreakdown extends StatelessWidget {
  const PublicDemoMoneyBreakdown({
    super.key,
    required this.outlook,
    this.incomeTotals = false,
  });

  final PublicDemoMoneyOutlook outlook;

  /// 会計タブ: 今月入る／来月入るお金の合計を月末の現金の右に添える
  /// （誰の分かは内訳シート）.
  final bool incomeTotals;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final change = outlook.changeFromNow;
    final month = publicDemoMonthLabel(outlook.monthNumber);
    final reserve = (outlook.bonusReserve?.expected ?? 0) > 0
        ? outlook.bonusReserve
        : null;
    Widget small(String text, {Key? key}) => Text(
      text,
      key: key,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
    );
    Widget figure(String label, int yen, Color color, Key key) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 3),
              Flexible(child: small(label)),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              publicDemoManYen(yen),
              key: key,
              maxLines: 1,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    final otherNames = [
      for (final item in outlook.otherAtClose)
        '${item.kind.label}${publicDemoManYen(item.amount)}',
    ];
    final settled = [
      for (final item in outlook.settledThisMonth)
        '${item.kind.label}${publicDemoManYen(item.amount.abs())}'
            '${item.amount < 0 ? '（入金）' : ''}',
    ];
    final laborParts = outlook.month.laborParts;
    // 万円に丸めた分と合計が合うように、社員の分は合計から引いて出す.
    int man(int yen) => PublicDemoNumbers.man(yen);
    final staffMan =
        man(outlook.labor) - laborParts.fold(0, (a, p) => a + man(p.amount));
    final laborLine = laborParts.isEmpty
        ? null
        : '人件費：社員$staffMan万'
              '${[for (final p in laborParts) '・${p.name}${man(p.amount)}万'].join()}';
    final closingText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        publicDemoManYen(outlook.closingCash),
        key: const Key('public-demo-money-closing'),
        maxLines: 1,
        style: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: outlook.closingCash < 0
              ? PublicDemoFacePalette.danger
              : scheme.onSurface,
        ),
      ),
    );
    final residual = outlook.roundingResidualMan;
    final changeLabel = Text(
      '今より${PublicDemoNumbers.deltaLabel(change)}'
      '${residual == 0 ? '' : '（端数${PublicDemoNumbers.deltaLabel(residual * 10000)}）'}',
      key: const Key('public-demo-money-change'),
      maxLines: 1,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: change >= 0
            ? PublicDemoFacePalette.working
            : PublicDemoFacePalette.danger,
      ),
    );
    // 端数の注記が付くと長い。切らさず、入らない幅では縮めて1行で出す.
    final changeText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: changeLabel,
    );
    final totals = Column(
      key: const Key('public-demo-money-income-totals'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (label, yen, color) in [
          ('今月入る', outlook.incomeThisMonth, PublicDemoMoneyColors.income),
          ('来月入る', outlook.incomeNextMonth, PublicDemoMoneyColors.later),
        ])
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label ',
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                TextSpan(
                  text: publicDemoManYen(yen),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ],
            ),
            maxLines: 1,
          ),
      ],
    );
    return Column(
      key: const Key('public-demo-money-breakdown'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 会計タブは360×800に収めるので、賞与の積立は見出しの右に1行で出す
        // （内訳シートには下の2行で出す）.
        if (incomeTotals && reserve != null)
          Row(
            children: [
              small('$month末の現金'),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    PublicDemoBonusReserveLines.chipLine(reserve),
                    key: const Key('public-demo-bonus-reserve-chip'),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: reserve.hasWarning ? FontWeight.w700 : null,
                      color: reserve.hasWarning
                          ? PublicDemoFacePalette.danger
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          )
        else
          small('$month末の現金（見込み・万円は四捨五入）'),
        if (incomeTotals)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [closingText, changeText],
                ),
              ),
              const SizedBox(width: 8),
              totals,
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              closingText,
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: changeText,
                ),
              ),
            ],
          ),
        const SizedBox(height: 6),
        Row(
          children: [
            figure(
              '入金',
              outlook.incomeThisMonth,
              PublicDemoMoneyColors.income,
              const Key('public-demo-money-income'),
            ),
            figure(
              '人件費',
              outlook.labor,
              PublicDemoMoneyColors.labor,
              const Key('public-demo-money-labor'),
            ),
            figure(
              '家賃',
              outlook.rent,
              PublicDemoMoneyColors.rent,
              const Key('public-demo-money-rent'),
            ),
            figure(
              'その他',
              outlook.shownOtherAtClose,
              PublicDemoMoneyColors.other,
              const Key('public-demo-money-other'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _MoneyBar(outlook: outlook),
        if (laborLine != null) ...[
          const SizedBox(height: 4),
          // 高さを増やさず、切らさないように縮める（360×800）.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              laborLine,
              key: const Key('public-demo-money-labor-parts'),
              maxLines: 1,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ),
        ],
        if (otherNames.isNotEmpty) ...[
          const SizedBox(height: 4),
          small(
            'その他：${otherNames.join('・')}',
            key: const Key('public-demo-money-other-parts'),
          ),
        ],
        if (settled.isNotEmpty) ...[
          const SizedBox(height: 2),
          small(
            '今月すでに動いた分：${settled.join('・')}',
            key: const Key('public-demo-money-settled'),
          ),
        ],
        if (!incomeTotals && reserve != null) ...[
          const SizedBox(height: 4),
          PublicDemoBonusReserveLines(reserve: reserve),
        ],
      ],
    );
  }
}

/// 賞与の積立の2行（内訳シート・会計タブ・査定シートで共通）と、資金が
/// 足りなくなりそうなときの警告.
class PublicDemoBonusReserveLines extends StatelessWidget {
  const PublicDemoBonusReserveLines({super.key, required this.reserve});

  final PublicDemoBonusReserve reserve;

  /// 「夏の賞与（7月末）」.
  static String payLabel(PublicDemoBonusReserve reserve) =>
      '${PublicDemoBonus.seasonLabel(reserve.payMonth)}の賞与'
      '（${publicDemoMonthLabel(reserve.payMonth)}末）';

  static String summaryLine(PublicDemoBonusReserve reserve) =>
      '賞与の積立：今月${publicDemoManYen(reserve.monthly)}・'
      '累計${publicDemoManYen(reserve.accrued)}／'
      '${payLabel(reserve)}の${reserve.decided ? '決定額' : '見込み'}'
      '${publicDemoManYen(reserve.expected)}';

  /// ホームの注意の1行（資金が足りない見込みのときだけ使う）.
  static String homeLine(PublicDemoBonusReserve reserve) =>
      '⚠ ${payLabel(reserve)}で資金が'
      '${publicDemoManYen(-reserve.cashAfterPayment)}不足の見込み';

  /// 会計タブの見出しの右に出す短い1行.
  static String chipLine(PublicDemoBonusReserve reserve) {
    final base =
        '賞与積立 月${publicDemoManYen(reserve.monthly)}・'
        '計${publicDemoManYen(reserve.accrued)}';
    if (reserve.isShortfall || reserve.isUnderFunded) return '⚠ $base 不足';
    if (reserve.isTight) return '⚠ $base 残少';
    return base;
  }

  /// 警告の1行（なければ null）.
  static String? warningLine(PublicDemoBonusReserve reserve) {
    if (reserve.isShortfall) {
      return '⚠ ${payLabel(reserve)}を払うと資金が'
          '${publicDemoManYen(-reserve.cashAfterPayment)}足りない見込み'
          '（決まっている入出金だけ）';
    }
    if (reserve.isUnderFunded) {
      return '⚠ 積立不足：月末の現金が積立累計'
          '${publicDemoManYen(reserve.accrued)}を下回る見込み';
    }
    if (reserve.isTight) {
      return '⚠ ${payLabel(reserve)}の支払い後の残りは'
          '${publicDemoManYen(reserve.cashAfterPayment)}。'
          '1か月分の支出を下回る見込み';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warning = warningLine(reserve);
    return Column(
      key: const Key('public-demo-bonus-reserve'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          summaryLine(reserve),
          key: const Key('public-demo-bonus-reserve-summary'),
          maxLines: 2,
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        if (warning != null)
          Text(
            warning,
            key: const Key('public-demo-bonus-reserve-warning'),
            maxLines: 2,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PublicDemoFacePalette.danger,
            ),
          ),
      ],
    );
  }
}

/// 入金（上）と出ていくお金（下：人件費・家賃・その他）を同じ縮尺で.
class _MoneyBar extends StatelessWidget {
  const _MoneyBar({required this.outlook});

  final PublicDemoMoneyOutlook outlook;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final outs = [
      (outlook.labor, PublicDemoMoneyColors.labor),
      (outlook.rent, PublicDemoMoneyColors.rent),
      (math.max(0, outlook.otherAtCloseTotal), PublicDemoMoneyColors.other),
    ];
    final outTotal = outs.fold<int>(0, (a, p) => a + p.$1);
    final scale = math.max(1, math.max(outlook.incomeThisMonth, outTotal));
    Widget row(List<(int, Color)> parts, Key key) {
      final total = parts.fold<int>(0, (a, p) => a + math.max(0, p.$1));
      return SizedBox(
        height: 10,
        child: Row(
          key: key,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final part in parts)
              if (part.$1 > 0)
                Expanded(
                  flex: math.max(1, part.$1 * 1000 ~/ scale),
                  child: ColoredBox(color: part.$2),
                ),
            if (scale > total)
              Expanded(
                flex: math.max(1, (scale - total) * 1000 ~/ scale),
                child: ColoredBox(color: scheme.surfaceContainerHigh),
              ),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Column(
        children: [
          row([
            (outlook.incomeThisMonth, PublicDemoMoneyColors.income),
          ], const Key('public-demo-money-bar-in')),
          const SizedBox(height: 2),
          row(outs, const Key('public-demo-money-bar-out')),
        ],
      ),
    );
  }
}

/// 今月入るお金（先月の売上）と来月入るお金（今月の売上）を、誰の分が
/// いくらか並べる. 売上は翌月に入金されるので、2つは別に出す.
/// [maxRows] 0 shows the two totals only (会計タブ; the names are in the
/// 内訳シート).
class PublicDemoMoneyIncomeLists extends StatelessWidget {
  const PublicDemoMoneyIncomeLists({
    super.key,
    required this.outlook,
    this.maxRows = 5,
  });

  final PublicDemoMoneyOutlook outlook;
  final int maxRows;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: _IncomeList(
          key: const Key('public-demo-money-income-this-month'),
          title: '今月入るお金',
          total: outlook.incomeThisMonth,
          shares: outlook.incomeThisMonthShares,
          color: PublicDemoMoneyColors.income,
          maxRows: maxRows,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: _IncomeList(
          key: const Key('public-demo-money-income-next-month'),
          title: '来月入るお金',
          total: outlook.incomeNextMonth,
          shares: outlook.incomeNextMonthShares,
          color: PublicDemoMoneyColors.later,
          maxRows: maxRows,
        ),
      ),
    ],
  );
}

class _IncomeList extends StatelessWidget {
  const _IncomeList({
    super.key,
    required this.title,
    required this.total,
    required this.shares,
    required this.color,
    required this.maxRows,
  });

  final String title;
  final int total;
  final List<PublicDemoMoneyShare> shares;
  final Color color;
  final int maxRows;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = maxRows <= 0
        ? const <PublicDemoMoneyShare>[]
        : shares.length <= maxRows
        ? shares
        : shares.sublist(0, maxRows - 1);
    final rest = maxRows <= 0 ? 0 : shares.length - shown.length;
    final restAmount = shares
        .skip(shown.length)
        .fold<int>(0, (a, s) => a + s.amount);
    // 名前ごとの金額は、足すと見出しの合計になるように丸める.
    final shownMan = PublicDemoNumbers.apportionMan([
      for (final share in shown) share.amount,
      if (rest > 0) restAmount,
    ], PublicDemoNumbers.man(total));
    Widget line(String name, int yen) => Padding(
      padding: const EdgeInsets.only(top: 1),
      child: Row(
        children: [
          Expanded(
            child: PublicDemoPersonName(
              name,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Text(
            publicDemoManYen(yen),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            publicDemoManYen(total),
            maxLines: 1,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
        if (shares.isEmpty && maxRows > 0)
          Text(
            'なし',
            style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          ),
        for (var i = 0; i < shown.length; i++)
          line(shown[i].name, shownMan[i] * 10000),
        if (rest > 0) line('ほか$rest人', shownMan.last * 10000),
        // 単価と違う額になる理由（精算の超過・控除）.
        if (maxRows > 0 && shares.any((s) => s.adjustment != 0))
          Text(
            '精算込み：${[for (final s in shares.where((s) => s.adjustment != 0)) '${s.name}${s.adjustment > 0 ? '超過+' : '控除−'}${PublicDemoSettlement.amountLabel(s.adjustment.abs())}'].join('・')}',
            key: Key('$title-settlement'),
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
      ],
    );
  }
}
