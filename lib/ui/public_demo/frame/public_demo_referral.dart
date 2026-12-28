import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_referral.dart';
import 'public_demo_frame_widgets.dart';

/// 紹介手当（2026-12-27）: 社員タブの募集ボタンの行に置く入口.
class PublicDemoReferralChip extends StatelessWidget {
  const PublicDemoReferralChip({
    super.key,
    required this.allowance,
    required this.onOpen,
  });

  final PublicDemoReferralAllowance allowance;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    key: const Key('public-demo-referral-entry'),
    onPressed: onOpen,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 40),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 8),
    ),
    // 募集ボタンの行に3つ並ぶので、短い言い方にする（360×800）.
    child: Text(
      allowance == PublicDemoReferralAllowance.none
          ? '紹介 なし'
          : '紹介 ${allowance.amount ~/ 10000}万',
      maxLines: 1,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
    ),
  );
}

/// 紹介手当の額を選ぶシート.
Future<void> showPublicDemoReferralSheet(
  BuildContext context, {
  required PublicDemoAggregate game,
  required ValueChanged<PublicDemoReferralAllowance> onSelect,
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
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final current = game.referralAllowance;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          key: const Key('public-demo-referral-sheet'),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('紹介手当', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              const Text(
                '満足度${PublicDemoReferralRules.minimumSatisfaction}以上の'
                '社員が、ときどき知り合いを応募者として紹介してくれます。'
                '手当は2回に分けて、紹介された人が働き始めた月の締めと、'
                'その6か月後の締めに払います（採用しなければ0円。'
                '6か月以内に退職したら2回目は払いません）。行動は使いません。',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              for (final option in PublicDemoReferralAllowance.values) ...[
                _option(sheetContext, game, option, current, onSelect),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      );
    },
  );
}

Widget _option(
  BuildContext context,
  PublicDemoAggregate game,
  PublicDemoReferralAllowance option,
  PublicDemoReferralAllowance current,
  ValueChanged<PublicDemoReferralAllowance> onSelect,
) {
  final selected = option == current;
  final blocker = selected
      ? null
      : game.referralAllowanceBlockers(option).firstOrNull;
  final effect = option == PublicDemoReferralAllowance.none
      ? '紹介は来ない'
      : '紹介が来る見込み 毎月約${option.chancePercent}%';
  return OutlinedButton(
    key: Key('public-demo-referral-option-${option.name}'),
    onPressed: selected || blocker != null
        ? null
        : () {
            onSelect(option);
            Navigator.of(context).pop();
          },
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
    child: Text(
      '${option.label}${selected ? '（今）' : ''}：$effect'
      '${option == PublicDemoReferralAllowance.none ? '' : '\n${option.splitLabel}'}'
      '${blocker == null ? '' : '\n$blocker'}',
      textAlign: TextAlign.center,
    ),
  );
}
