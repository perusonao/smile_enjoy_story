import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_month_label.dart';
import '../../presentation/home/models/home_navigator_display.dart';
import 'frame/public_demo_face.dart';
import 'frame/public_demo_frame_display.dart' show publicDemoManYen;
import 'public_demo_monthly_report_display_data.dart';

/// Why 純利益 can differ from the cash change (read-only narration of the
/// 売上/入金 figures already shown). `null` when they agree.
String? _cashDivergenceCaption(PublicDemoMonthlyReportDisplayData data) {
  if (data.revenue == data.cashReceived) return null;
  final isMarch = data.closedMonth == 15;
  final parts = <String>[
    if (data.revenue > 0)
      isMarch
          ? '売上${publicDemoManYen(data.revenue)}は年度末時点で未収'
          : '売上${publicDemoManYen(data.revenue)}は来月入金',
    if (data.cashReceived > 0) '入金${publicDemoManYen(data.cashReceived)}は先月分',
  ];
  if (parts.isEmpty) return null;
  return '${parts.join('・')}のため現金の増減と合いません。';
}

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
            : Image.asset(
                path,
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

/// 第3.5段階（モックv3）: 月末の経営結果. 大きな数字に小さなラベル、細かい
/// 内訳は小さく、金額はすべて万円単位（プレイ検証の指摘5）.
///
/// Read-only: it calls no command and only pops itself. March (internal
/// month 15) leads to the year-end result, so its button says so.
class PublicDemoMonthlyReportDialog extends StatelessWidget {
  const PublicDemoMonthlyReportDialog({super.key, required this.data});

  final PublicDemoMonthlyReportDisplayData data;

  bool get _isYearEndClose => data.closedMonth == 15;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final up = data.cashDelta >= 0;
    final net = data.netIncome;
    Widget figure(String label, String value, Color color, Key key) => Expanded(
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
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
    final details = <(String, String)>[
      ('入金', publicDemoManYen(data.cashReceived)),
      ('売掛金（来月入金）', publicDemoManYen(data.receivables)),
      ('給与', publicDemoManYen(data.salaryPaid)),
      ('固定費（家賃・水道光熱費など）', publicDemoManYen(data.fixedCostsPaid)),
      if (data.bonusPaid > 0) ('賞与', publicDemoManYen(data.bonusPaid)),
      if (data.trainingCost > 0) ('研修費', publicDemoManYen(data.trainingCost)),
      if (data.recruitmentCost > 0)
        ('採用費', publicDemoManYen(data.recruitmentCost)),
    ];
    final caption = _cashDivergenceCaption(data);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const Key('public-demo-monthly-report-dialog'),
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${publicDemoMonthLabel(data.closedMonth)}の経営結果',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            // 主役: 現金がどう動いたか.
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '現金',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text.rich(
                      key: const Key('public-demo-monthly-report-cash'),
                      TextSpan(
                        children: [
                          TextSpan(
                            text:
                                '${publicDemoManYen(data.openingCash)} → '
                                '${publicDemoManYen(data.closingCash)}',
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          TextSpan(
                            text:
                                '（${up ? '▲' : '▼'}'
                                '${publicDemoManYen(data.cashDelta.abs())}）',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: up
                                  ? PublicDemoFacePalette.working
                                  : PublicDemoFacePalette.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                figure(
                  '売上',
                  publicDemoManYen(data.revenue),
                  PublicDemoFacePalette.working,
                  const Key('public-demo-monthly-report-revenue'),
                ),
                figure(
                  '支出',
                  publicDemoManYen(data.totalExpenses),
                  PublicDemoFacePalette.danger,
                  const Key('public-demo-monthly-report-expenses'),
                ),
                figure(
                  net >= 0 ? '利益' : '赤字',
                  publicDemoManYen(net, signed: true),
                  net >= 0
                      ? PublicDemoFacePalette.working
                      : PublicDemoFacePalette.danger,
                  const Key('public-demo-monthly-report-net'),
                ),
              ],
            ),
            if (caption != null)
              Text(
                caption,
                key: const Key('public-demo-monthly-report-caption'),
                maxLines: 2,
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            const SizedBox(height: 6),
            // 細かい内訳は小さく2列で.
            Wrap(
              key: const Key('public-demo-monthly-report-details'),
              runSpacing: 2,
              children: [
                for (final (label, value) in details)
                  FractionallySizedBox(
                    widthFactor: label.length > 8 ? 1 : 0.5,
                    child: Text(
                      '$label  $value',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '稼働${data.assignedCount}人・待機${data.waitingCount}人'
              '${data.nextMonthJoinNames.isEmpty ? '' : '・来月入社 ${data.nextMonthJoinNames.join('・')}'}',
              key: const Key('public-demo-monthly-report-people'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                      publicDemoMonthlyReportHiyoriComment(data),
                      key: const Key(
                        'public-demo-monthly-report-hiyori-comment',
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
            if (data.nextActionHeadline != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: Color(0xFFEF6C00),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      data.nextActionHeadline!,
                      key: const Key('public-demo-monthly-report-next-action'),
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            FilledButton(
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
          ],
        ),
      ),
    );
  }
}
