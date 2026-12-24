import 'dart:async';

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_management_state.dart';
import '../../../game/public_demo/public_demo_play_mode.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_widgets.dart';

/// 退職の記録（Owner決定 2026-12-21）: 退職した人を、あとから確認できる.
///
/// 社員タブの「退職した人」と、年度結果のその年の退職者が、同じ表示データ
/// （[PublicDemoDepartedData]）と同じ1行（[PublicDemoDepartedRow]）を読む。
/// 表示専用で、セーブには何も足さない（記録は [PublicDemoDeparture]）.
class PublicDemoDepartedData {
  const PublicDemoDepartedData({
    required this.engineerId,
    required this.name,
    required this.month,
    required this.monthLabel,
    required this.tenureLabel,
    required this.reasonLabel,
  });

  final String engineerId;
  final String name;

  /// 退職した月（内部の月）.
  final int month;

  /// 「1年目 12月」.
  final String monthLabel;

  /// 「在籍 9か月」「在籍 1年3か月」. 分からない古い記録は「在籍期間は不明」.
  final String tenureLabel;

  /// 理由1行. 古い記録で、理由が分からないときは「理由は記録されていません」.
  final String reasonLabel;

  static const String unknownTenure = '在籍期間は不明';
  static const String unknownReason = '理由は記録されていません';

  /// 退職した年月の表示（「2年目 7月」）.
  static String monthLabelOf(int month) =>
      '${PublicDemoCalendar.yearOf(month)}年目 '
      '${PublicDemoCalendar.calendarMonth(month)}月';

  /// 在籍した月数の表示（12か月以上は「1年3か月」「2年」）.
  static String tenureLabelOf(int? months) {
    if (months == null) return unknownTenure;
    final years = months ~/ 12;
    final rest = months % 12;
    if (years == 0) return '在籍 $monthsか月';
    return rest == 0 ? '在籍 $years年' : '在籍 $years年$restか月';
  }

  /// 退職した人を新しい順に. [year] を渡すと、その年度の退職者だけ.
  static List<PublicDemoDepartedData> of(
    PublicDemoManagementState management, {
    int? year,
  }) => [
    for (final d in management.departuresNewestFirst)
      if (year == null || PublicDemoCalendar.yearOf(d.month) == year)
        PublicDemoDepartedData(
          engineerId: d.engineerId,
          name: d.name,
          month: d.month,
          monthLabel: monthLabelOf(d.month),
          tenureLabel: tenureLabelOf(d.tenureMonths),
          reasonLabel: management.departureReasonOf(d)?.label ?? unknownReason,
        ),
  ];
}

/// 退職した人の1行: 顔・名前・退職した年月・在籍期間・理由1行.
class PublicDemoDepartedRow extends StatelessWidget {
  const PublicDemoDepartedRow({
    super.key,
    required this.data,
    this.faceSize = 40,
    this.compact = false,
  });

  final PublicDemoDepartedData data;
  final double faceSize;

  /// 年度結果の小さな欄用: 名前と年月・在籍を1行にまとめる（理由は次の1行）.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      key: Key('public-demo-departed-row-${data.engineerId}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Opacity(
          opacity: 0.85,
          child: PublicDemoFace(
            personId: data.engineerId,
            size: faceSize,
            mouth: PublicDemoMouth.flat,
            ring: PublicDemoFaceRing.waiting,
            semanticLabel: '${data.name}（退職）',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (compact)
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: '退職 ',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: PublicDemoFrameColors.danger,
                        ),
                      ),
                      TextSpan(
                        text: data.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: '  ${data.monthLabel}・${data.tenureLabel}',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                  key: Key('public-demo-departed-when-${data.engineerId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              else ...[
                Text(
                  data.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${data.monthLabel}に退職・${data.tenureLabel}',
                  key: Key('public-demo-departed-when-${data.engineerId}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
              Text(
                data.reasonLabel,
                key: Key('public-demo-departed-reason-${data.engineerId}'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 社員タブの「退職した人」の入口（1行）. 押すと一覧のシートが開く.
/// 入口は常に出す（2026-12-22）。退職した人がいないときも1行出し、押すと
/// 「まだ退職した人はいません」の空表示のシートが開く.
class PublicDemoDepartedEntry extends StatelessWidget {
  const PublicDemoDepartedEntry({
    super.key,
    required this.management,
    required this.onOpen,
  });

  final PublicDemoManagementState management;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final list = PublicDemoDepartedData.of(management);
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final latest = list.firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: InkWell(
        key: const Key('public-demo-departed-entry'),
        borderRadius: BorderRadius.circular(8),
        onTap: onOpen,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Row(
            children: [
              if (list.isEmpty)
                Icon(Icons.logout, size: 24, color: muted)
              else
                SizedBox(
                  width: 28.0 + 14.0 * (list.length.clamp(1, 3) - 1),
                  height: 28,
                  child: Stack(
                    children: [
                      for (var i = list.length.clamp(1, 3) - 1; i >= 0; i--)
                        Positioned(
                          left: 14.0 * i,
                          child: PublicDemoFace(
                            personId: list[i].engineerId,
                            size: 28,
                            mouth: PublicDemoMouth.flat,
                            ring: PublicDemoFaceRing.waiting,
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '退職した人 ${list.length}名',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      TextSpan(
                        text: latest == null
                            ? '  まだいません'
                            : '  最近：${latest.name}（${latest.monthLabel}）',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// 募集ボタンの横に並べる小さな入口「退職 N名」. 標準の社員タブは1画面に
/// 収める（行を増やせない）ので、ボタンと同じ高さの1個だけ足す.
class PublicDemoDepartedChip extends StatelessWidget {
  const PublicDemoDepartedChip({
    super.key,
    required this.count,
    required this.onOpen,
  });

  final int count;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: const Key('public-demo-departed-entry'),
    onPressed: onOpen,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 40),
      // 募集ボタンの行を低くする（360×800でスクロールさせない）.
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 10),
    ),
    icon: const Icon(Icons.logout, size: 18),
    label: Text(
      '退職した人 $count名',
      maxLines: 1,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
    ),
  );
}

/// 退職した人の一覧のシート. [title] は「退職した人」「第1期の退職者」など.
Future<void> showPublicDemoDepartedSheet(
  BuildContext context, {
  required List<PublicDemoDepartedData> list,
  String title = '退職した人',
}) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxWidth: PublicDemoSheetMetrics.maxWidth,
      maxHeight: height > 0 ? height * 0.78 : double.infinity,
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Column(
        key: const Key('public-demo-departed-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              list.isEmpty ? title : '$title（${list.length}名）',
              key: const Key('public-demo-departed-sheet-title'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          if (list.isEmpty)
            const Padding(
              key: Key('public-demo-departed-empty'),
              padding: EdgeInsets.fromLTRB(16, 4, 16, 24),
              child: Text(
                'まだ退職した人はいません。退職した人は、顔・退職した年月・在籍期間・理由とともにここに残ります。',
                style: TextStyle(fontSize: 13.5, height: 1.4),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 16),
                itemBuilder: (_, i) => PublicDemoDepartedRow(data: list[i]),
              ),
            ),
        ],
      ),
    ),
  );
}

/// 年度結果「資金と人員」に出す、その年の退職者. いなければ「退職なし」の1行.
/// 3名まで並べ、それ以上は「ほかN名」を押すと一覧のシートが開く.
class PublicDemoYearDepartedBlock extends StatelessWidget {
  const PublicDemoYearDepartedBlock({
    super.key,
    required this.list,
    this.title = 'この一年の退職',
  });

  final List<PublicDemoDepartedData> list;
  final String title;

  static const int shownRows = 2;

  @override
  Widget build(BuildContext context) {
    // 退職がなければ何も出さない（年度結果のページを詰めない）.
    if (list.isEmpty) return const SizedBox.shrink();
    final shown = list.take(shownRows).toList();
    final rest = list.length - shown.length;
    return Container(
      key: const Key('public-demo-year-end-departed'),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
      decoration: BoxDecoration(
        color: PublicDemoFrameColors.danger.withValues(alpha: .06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: PublicDemoFrameColors.danger.withValues(alpha: .3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final data in shown) ...[
            PublicDemoDepartedRow(data: data, faceSize: 28, compact: true),
            const SizedBox(height: 4),
          ],
          if (rest > 0)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('public-demo-year-end-departed-more'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => unawaited(
                  showPublicDemoDepartedSheet(
                    context,
                    list: list,
                    title: title,
                  ),
                ),
                child: Text(
                  'ほか$rest名を見る',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
