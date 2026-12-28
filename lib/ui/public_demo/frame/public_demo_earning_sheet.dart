import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_enterprise_value.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';

/// 「今月の稼ぐ力」の内訳: 誰の「単価 − 人件費」を足した数字かを見せる.
Future<void> showPublicDemoEarningSheet(
  BuildContext context,
  List<PublicDemoEarningLine> lines,
) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxWidth: PublicDemoSheetMetrics.maxWidth,
      maxHeight: height > 0 ? height * 0.92 : double.infinity,
    ),
    builder: (sheetContext) =>
        SafeArea(top: false, child: PublicDemoEarningSheet(lines: lines)),
  );
}

class PublicDemoEarningSheet extends StatelessWidget {
  const PublicDemoEarningSheet({super.key, required this.lines});

  final List<PublicDemoEarningLine> lines;

  @override
  Widget build(BuildContext context) {
    final total = lines.fold<int>(0, (sum, l) => sum + l.gross);
    final totalColor = total < 0
        ? PublicDemoFrameColors.danger
        : PublicDemoFrameColors.positive;
    return SingleChildScrollView(
      key: const Key('public-demo-earning-sheet'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: '今月の稼ぐ力　'),
                TextSpan(
                  text: '${publicDemoManYen(total, signed: true)}/月',
                  style: TextStyle(color: totalColor),
                ),
              ],
            ),
            key: const Key('public-demo-earning-sheet-total'),
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const Text(
            '参画中の人の「単価−人件費（BPは支払い）」の合計です。人件費に賞与は含みません。待機の人の人件費も引いていません。',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 8),
          if (lines.isEmpty)
            const Text(
              '今月は参画中の人がいません。',
              key: Key('public-demo-earning-sheet-empty'),
              style: TextStyle(fontSize: 13),
            ),
          for (var i = 0; i < lines.length; i++)
            _EarningRow(index: i, line: lines[i]),
        ],
      ),
    );
  }
}

class _EarningRow extends StatelessWidget {
  const _EarningRow({required this.index, required this.line});

  final int index;
  final PublicDemoEarningLine line;

  @override
  Widget build(BuildContext context) => Padding(
    key: Key('public-demo-earning-sheet-row-$index'),
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.partner ? '${line.name}（BP）' : line.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '単価${publicDemoManYen(line.rate)}'
                '−${line.partner ? '支払い' : '人件費'}'
                '${publicDemoManYen(line.cost)}',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          publicDemoManYen(line.gross, signed: true),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: line.gross < 0
                ? PublicDemoFrameColors.danger
                : PublicDemoFrameColors.positive,
          ),
        ),
      ],
    ),
  );
}
