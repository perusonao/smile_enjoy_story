import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_month_guard.dart';
import 'frame/public_demo_decision_sheet.dart';

/// Issue #119 PLAYTHROUGH-BLOCKER-1: shown at a month-close attempt when the
/// Domain-owned Month Guard names outstanding `recommended`-level actions —
/// never for `required` ones, which block the close entirely before this
/// sheet is ever reached (see `july()`'s own guard check).
///
/// 第3.5段階プレイ検証の指摘9: 旧式の AlertDialog をやめ、ほかの判断と同じ
/// 判断シートで出す。選択肢は2つ:
///  * `タスクに戻る`: 月末処理をやめる。月は進まないので、ここで挙げた行動は
///    そのまま残っている。
///  * `このまま月末へ進む`: 推奨の行動は見送って月を締める。
class PublicDemoMonthGuardWarningDialog extends StatelessWidget {
  const PublicDemoMonthGuardWarningDialog({
    super.key,
    required this.items,
    required this.onChoose,
  });

  /// Every `recommended`-level item outstanding for this close attempt.
  /// Never empty — the caller only shows this sheet when it isn't.
  final List<PublicDemoMonthGuardItem> items;

  final ValueChanged<String> onChoose;

  static const String reviewId = 'month-guard-review';
  static const String proceedId = 'month-guard-proceed';

  static PublicDemoDecisionSpec specFor(List<PublicDemoMonthGuardItem> items) =>
      PublicDemoDecisionSpec(
        id: 'month-guard',
        title: '未対応のタスクがあります',
        situation: [for (final item in items) '・${item.message}'].join('\n'),
        hiyoriOpinion: 'このまま進めると、残りの行動は今月見送りになります。',
        salesOpinion: '',
        options: const [
          PublicDemoDecisionOption(
            id: reviewId,
            label: 'タスクに戻る',
            cost: 'なし',
            ifDeclined: '',
            outcome: '月末処理をやめて、残りの行動を先に済ませる',
          ),
          PublicDemoDecisionOption(
            id: proceedId,
            label: 'このまま月末へ進む',
            cost: 'なし',
            ifDeclined: '',
            outcome: '残りの行動は見送って、今月を締める',
            pass: true,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const Key('public-demo-month-guard-warning-dialog'),
    child: PublicDemoDecisionSheet(spec: specFor(items), onChoose: onChoose),
  );
}

/// Opens the month-guard sheet. `true` means the player chose to close the
/// month anyway; `false` (or dismissing the sheet) keeps the month open.
Future<bool> showPublicDemoMonthGuardSheet(
  BuildContext context,
  List<PublicDemoMonthGuardItem> items,
) async {
  final height = MediaQuery.sizeOf(context).height;
  final id = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      // 画面の大きさが分からないとき（0）は高さを絞らない.
      maxHeight: height > 0
          ? height * PublicDemoDecisionSpec.maxHeightFactor
          : double.infinity,
    ),
    builder: (sheetContext) => PublicDemoMonthGuardWarningDialog(
      items: items,
      onChoose: (id) => Navigator.of(sheetContext).pop(id),
    ),
  );
  return id == PublicDemoMonthGuardWarningDialog.proceedId;
}
