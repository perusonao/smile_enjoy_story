import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_money_outlook.dart';
import '../../game/public_demo/public_demo_month_label.dart';
import '../../presentation/home/models/home_navigator_display.dart';
import 'frame/public_demo_face.dart';
import 'frame/public_demo_frame_display.dart' show publicDemoManYen;
import 'frame/public_demo_images.dart';
import 'public_demo_monthly_report_display_data.dart';
import '../../game/public_demo/public_demo_numbers.dart';

/// Opens the month-end result as a bottom sheet (プレイ検証の指摘5: 判断シート
/// と同じ見た目。金額は万円単位). The player must press the button to go on.
Future<void> showPublicDemoMonthlyReportSheet(
  BuildContext context,
  PublicDemoMonthlyReportDisplayData data,
) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    showDragHandle: true,
    constraints: BoxConstraints(maxHeight: height * 0.9),
    builder: (_) => PublicDemoMonthlyReportDialog(data: data),
  );
}

class _HiyoriPortrait extends StatelessWidget {
  const _HiyoriPortrait();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final path = HomeNavigatorIdentity.portraitAssetFor(
      NavigatorExpression.normal,
    );
    return SizedBox(
      key: const Key('public-demo-monthly-report-hiyori-portrait'),
      width: 40,
      height: 40,
      child: ClipOval(
        child: path == null
            ? Icon(Icons.person, size: 22, color: scheme.onSurfaceVariant)
            : Image(
                image: PublicDemoImages.face(
                  path,
                  size: 40,
                  devicePixelRatio:
                      MediaQuery.maybeDevicePixelRatioOf(context) ?? 2,
                ),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.person,
                  size: 22,
                  color: scheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }
}

/// 「その他」の内訳の行（借入れは別の行）と、その名前.
const publicDemoMonthlyReportOtherKinds = [
  PublicDemoMoneyItemKind.recruitment,
  PublicDemoMoneyItemKind.bonus,
  PublicDemoMoneyItemKind.training,
  PublicDemoMoneyItemKind.loanRepaid,
  PublicDemoMoneyItemKind.interest,
  PublicDemoMoneyItemKind.office,
  PublicDemoMoneyItemKind.welfare,
  PublicDemoMoneyItemKind.referral,
  PublicDemoMoneyItemKind.retirement,
  PublicDemoMoneyItemKind.partner,
  PublicDemoMoneyItemKind.inHouse,
  PublicDemoMoneyItemKind.returnDay,
  PublicDemoMoneyItemKind.event,
  PublicDemoMoneyItemKind.certification,
  PublicDemoMoneyItemKind.contractWork,
];

String _labelOf(PublicDemoMoneyItemKind kind) => switch (kind) {
  PublicDemoMoneyItemKind.recruitment => '求人費',
  PublicDemoMoneyItemKind.bonus => '賞与',
  PublicDemoMoneyItemKind.training => '研修費',
  PublicDemoMoneyItemKind.loanRepaid => '返済',
  PublicDemoMoneyItemKind.office => '移転・戻り',
  PublicDemoMoneyItemKind.welfare => '福利厚生',
  PublicDemoMoneyItemKind.referral => '紹介手当',
  PublicDemoMoneyItemKind.retirement => '退職金',
  PublicDemoMoneyItemKind.certification => 'Pマーク・ISMS',
  PublicDemoMoneyItemKind.partner => '協力会社',
  PublicDemoMoneyItemKind.returnDay => '帰社日',
  PublicDemoMoneyItemKind.event => '出来事',
  _ => kind.label,
};

/// お金の見込み統一（2026-12-17）: 見込み／実績／差 of the four money lines
/// and the month-end cash, in 万円. A gap that leaves less cash is red.
class _PlanTable extends StatelessWidget {
  const _PlanTable({required this.money});

  final PublicDemoMoneyResult money;

  @override
  Widget build(BuildContext context) {
    // 見込み列は、月末直前の見込み（月の途中で決めた移転・旅行・採用・求人・
    // 賞与・融資・返済などを含む）。予想外のずれだけが赤になる（2026-12-23）.
    final plan = money.expected;
    final actual = money.actual;
    final scheme = Theme.of(context).colorScheme;
    final head = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    const value = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
    Widget cell(String text, TextStyle style) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(text, maxLines: 1, style: style),
      ),
    );
    // [cashSign] is +1 where more is better for the cash (入金・現金).
    TableRow row(String label, int? planned, int done, int cashSign) {
      // 差は、左の2列（万円に丸めた値）の引き算と必ず一致する.
      final gap = planned == null
          ? null
          : PublicDemoNumbers.diffYen(done, planned);
      final hurts = gap != null && gap * cashSign <= -10000;
      return TableRow(
        children: [
          Text(label, style: const TextStyle(fontSize: 13)),
          cell(planned == null ? '—' : publicDemoManYen(planned), value),
          cell(publicDemoManYen(done), value),
          cell(
            gap == null || gap == 0
                ? '±0'
                : publicDemoManYen(gap, signed: true),
            value.copyWith(
              color: hurts ? PublicDemoFacePalette.danger : scheme.onSurface,
            ),
          ),
        ],
      );
    }

    return Table(
      key: const Key('public-demo-monthly-report-plan-table'),
      columnWidths: const {
        0: FlexColumnWidth(1.1),
        1: FlexColumnWidth(1.3),
        2: FlexColumnWidth(1.3),
        3: FlexColumnWidth(1.2),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            const SizedBox.shrink(),
            cell('月末前の見込み', head),
            cell('実績', head),
            cell('差', head),
          ],
        ),
        row('入金', plan?.received, actual.received, 1),
        row('人件費', plan?.labor, actual.labor, -1),
        row('家賃', plan?.rent, actual.rent, -1),
        // 「その他」は1行にまとめず、何のお金かを名前で分ける.
        for (final kind in publicDemoMonthlyReportOtherKinds)
          if ((plan?.itemOf(kind) ?? 0) != 0 || actual.amountOf(kind) != 0)
            row(_labelOf(kind), plan?.itemOf(kind), actual.amountOf(kind), -1),
        if ((plan?.borrowed ?? 0) != 0 || actual.borrowed != 0)
          row('借入れ', plan?.borrowed, actual.borrowed, 1),
        row('月末現金', plan?.closingCash, actual.closingCash, 1),
      ],
    );
  }
}

/// 第3.5段階（モックv3）: 月末の経営結果. Owner実プレイ指摘で、細かい金額
/// と0円の行の表をやめ、大きな数字3つ（売上・支出・月末の現金）と売上／支出
/// の棒、ひよりの一言1行だけにした。金額はすべて万円単位.
///
/// Read-only: it calls no command and only pops itself. March (internal
/// month 15) leads to the year-end result, so its button says so.
class PublicDemoMonthlyReportDialog extends StatelessWidget {
  const PublicDemoMonthlyReportDialog({super.key, required this.data});

  final PublicDemoMonthlyReportDisplayData data;

  bool get _isYearEndClose => data.closedMonth == data.runEndMonth;

  /// 入金の内訳（誰の分がいくらか）. 名前ごとの金額は、足すと見出しの
  /// 入金になるように丸める（内訳シートと同じ）.
  String _incomeBreakdown(int received) {
    final shares = data.incomeShares;
    final man = PublicDemoNumbers.apportionMan([
      for (final share in shares) share.amount,
    ], PublicDemoNumbers.man(received));
    return '入金の内訳：'
        '${[for (var i = 0; i < shares.length; i++) '${shares[i].name}${man[i]}万'].join('・')}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final up = data.cashDelta >= 0;
    Widget figure(
      String label,
      String value,
      Color color,
      Key key, {
      String? sub,
      Color? subColor,
    }) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: key,
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          if (sub != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                sub,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: subColor,
                ),
              ),
            ),
        ],
      ),
    );
    final received = data.receivedThisMonth;
    final paidOut = data.paidOutThisMonth;
    final largest = [received, paidOut, 1].reduce((a, b) => a > b ? a : b);
    Widget bar(String label, int value, Color color, Key key) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: Text(label, style: const TextStyle(fontSize: 11)),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  key: key,
                  height: 12,
                  width: value <= 0 ? 2 : box.maxWidth * value / largest,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    // 「翌月へ進む」は本文の外に固定する（内訳と定義の行で本文が長くなっても、
    // 閉じるボタンが画面の外へ出ない）.
    final body = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${publicDemoMonthLabel(data.closedMonth)}の経営結果',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              // お金の見込み統一: 黒字／赤字 follows the cash.
              Container(
                key: const Key('public-demo-monthly-report-result-label'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: data.isSurplus
                      ? PublicDemoFacePalette.working
                      : PublicDemoFacePalette.danger,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  data.isSurplus ? '黒字' : '赤字',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              figure(
                '入金',
                publicDemoManYen(received),
                PublicDemoFacePalette.working,
                const Key('public-demo-monthly-report-revenue'),
              ),
              figure(
                '出金',
                publicDemoManYen(paidOut),
                PublicDemoFacePalette.danger,
                const Key('public-demo-monthly-report-expenses'),
              ),
              figure(
                '月末の現金',
                publicDemoManYen(data.closingCash),
                scheme.onSurface,
                const Key('public-demo-monthly-report-cash'),
                sub:
                    '${PublicDemoNumbers.deltaLabel(data.shownCashDelta)}'
                    '${data.roundingResidualMan == 0 ? '' : '（端数${PublicDemoNumbers.deltaLabel(data.roundingResidualMan * 10000)}）'}',
                subColor: up
                    ? PublicDemoFacePalette.working
                    : PublicDemoFacePalette.danger,
              ),
            ],
          ),
          const SizedBox(height: 6),
          bar(
            '入金',
            received,
            PublicDemoFacePalette.working,
            const Key('public-demo-monthly-report-revenue-bar'),
          ),
          bar(
            '出金',
            paidOut,
            PublicDemoFacePalette.danger,
            const Key('public-demo-monthly-report-expenses-bar'),
          ),
          if (data.incomeShares.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _incomeBreakdown(received),
              key: const Key('public-demo-monthly-report-income-parts'),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
          if (data.revenue > 0) ...[
            const SizedBox(height: 4),
            Text(
              '今月の売上${publicDemoManYen(data.revenue)}は来月入金されます',
              key: const Key('public-demo-monthly-report-billed'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
          // 売上が単価の合計や先月と違う理由（精算・参画の増減・単価の変更）.
          if (data.salesDifferenceLine case final line?) ...[
            const SizedBox(height: 2),
            Text(
              line,
              key: const Key('public-demo-monthly-report-sales-difference'),
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
          if (data.money case final money?) ...[
            const SizedBox(height: 8),
            _PlanTable(money: money),
            const SizedBox(height: 4),
            Text(
              money.reasonLine,
              key: const Key('public-demo-monthly-report-reason'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            '${PublicDemoMoneyDefinitions.income}。'
            '${PublicDemoMoneyDefinitions.paidOut}。'
            '${PublicDemoMoneyDefinitions.rounding}',
            key: const Key('public-demo-monthly-report-definitions'),
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              color: scheme.onSurfaceVariant,
            ),
          ),
          // 取引先の倒産: 兆しと倒産の知らせ（見落とさないよう枠つき）.
          if (data.clientAlertLines.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('public-demo-monthly-report-client-alerts'),
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                data.clientAlertLines.join('\n'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onErrorContainer,
                ),
              ),
            ),
          ],
          if (data.renewalLines.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('public-demo-monthly-report-renewals'),
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '契約更新の結果',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  for (final line in data.renewalLines)
                    Text(line, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          ],
          // 単価の変更の通知（2027-01-01）: 誰の単価が、何円、なぜ動いたか.
          if (data.rateChangeLines.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('public-demo-monthly-report-rate-changes'),
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '単価の変更',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  for (final line in data.rateChangeLines)
                    Text(line, style: const TextStyle(fontSize: 13)),
                ],
              ),
            ),
          ],
          // 評判が動いた月の内訳（2026-12-22）: 何が何点動いたかを1〜2行で.
          // 月次レポートの高さを増やしすぎないよう、見出しも枠も付けない.
          if (data.reputationLines.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              data.reputationLines.join('\n'),
              key: const Key('public-demo-monthly-report-reputation'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          // 応募者が他社に決まった月の通知（2026-12-22 再テストプレイ）:
          // 1人1行。月次レポートの高さを増やしすぎないよう、見出しも枠も
          // 付けない。5人以上の月だけ、4人目以降を「ほかN人」にまとめる.
          if (data.lostApplicantLines.isNotEmpty) ...[
            const SizedBox(height: 4),
            Builder(
              builder: (context) {
                final lines = data.lostApplicantLines;
                final shown = lines.length <= 4
                    ? lines
                    : [...lines.take(3), 'ほか${lines.length - 3}人も他社に決まりました'];
                return Text(
                  shown.join('\n'),
                  key: const Key('public-demo-monthly-report-lost-applicants'),
                  maxLines: shown.length,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant,
                  ),
                );
              },
            ),
          ],
          if (data.yearEndSummary case final summary?) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('public-demo-monthly-report-year-end-summary'),
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                summary,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _HiyoriPortrait(),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    publicDemoMonthlyReportHiyoriLine(data),
                    key: const Key('public-demo-monthly-report-hiyori-comment'),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return SafeArea(
      top: false,
      child: Column(
        key: const Key('public-demo-monthly-report-dialog'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: body),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
            child: FilledButton(
              key: const Key('public-demo-monthly-report-dismiss'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                _isYearEndClose ? '年度結果を見る' : '翌月へ進む',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
