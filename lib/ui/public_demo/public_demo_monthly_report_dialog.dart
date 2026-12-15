import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_month_label.dart';
import '../../presentation/home/models/home_navigator_display.dart';
import 'frame/public_demo_face.dart';
import 'frame/public_demo_frame_display.dart' show publicDemoManYen;
import 'public_demo_monthly_report_display_data.dart';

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

/// 第3.5段階（モックv3）: 月末の経営結果. Owner実プレイ指摘で、細かい金額
/// と0円の行の表をやめ、大きな数字3つ（売上・支出・月末の現金）と売上／支出
/// の棒、ひよりの一言1行だけにした。金額はすべて万円単位.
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
    final largest = [
      data.revenue,
      data.totalExpenses,
      1,
    ].reduce((a, b) => a > b ? a : b);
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
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                  '月末の現金',
                  publicDemoManYen(data.closingCash),
                  scheme.onSurface,
                  const Key('public-demo-monthly-report-cash'),
                  sub:
                      '${up ? '▲' : '▼'}${publicDemoManYen(data.cashDelta.abs())}',
                  subColor: up
                      ? PublicDemoFacePalette.working
                      : PublicDemoFacePalette.danger,
                ),
              ],
            ),
            const SizedBox(height: 6),
            bar(
              '売上',
              data.revenue,
              PublicDemoFacePalette.working,
              const Key('public-demo-monthly-report-revenue-bar'),
            ),
            bar(
              '支出',
              data.totalExpenses,
              PublicDemoFacePalette.danger,
              const Key('public-demo-monthly-report-expenses-bar'),
            ),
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
                      key: const Key(
                        'public-demo-monthly-report-hiyori-comment',
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
