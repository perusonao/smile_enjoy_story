import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_enterprise_value.dart';
import '../../game/public_demo/public_demo_play_mode.dart';

/// 製品版3モード: 新しく始めるときの遊び方の選択.
///
/// 製品版（購入済み、または `SES_PRODUCT_BUILD`）だけで出る. 体験版は今までどおり
/// 1年目から始まる. 360×800 でスクロールせずに収まる大きさにしている。
/// 入りきらない画面ではスクロールする.
class PublicDemoModeSelectScreen extends StatelessWidget {
  const PublicDemoModeSelectScreen({
    super.key,
    required this.onSelect,
    this.onBack,
  });

  final ValueChanged<PublicDemoPlayMode> onSelect;

  /// 遊んでいる途中で開いたときの「今の会社に戻る」. 新規開始では null.
  final VoidCallback? onBack;

  static String _man(int yen) {
    final man = yen ~/ 10000;
    final digits = man.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '$digits万';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget section({
      required Key key,
      required String title,
      required String description,
      required List<Widget> buttons,
    }) => Card(
      key: key,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 2),
            Text(
              description,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < buttons.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(child: buttons[i]),
                ],
              ],
            ),
          ],
        ),
      ),
    );
    Widget choice(Key key, String label, String sub, PublicDemoPlayMode mode) =>
        FilledButton.tonal(
          key: key,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          ),
          onPressed: () => onSelect(mode),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(sub, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        );
    return Scaffold(
      key: const Key('public-demo-mode-select'),
      body: SafeArea(
        // 低い画面や大きい文字では、下の「始める」が画面の外にはみ出すので、
        // 入らないときだけスクロールする（360×800 は収まる）.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (onBack != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('public-demo-mode-select-back'),
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back),
                    label: const Text('今の会社に戻る'),
                  ),
                ),
              Text(
                '遊び方を選ぶ',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '1年目の流れはどれも同じです。2年目からは直契約・営業2人目などが開きます。',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              section(
                key: const Key('public-demo-mode-fixed'),
                title: '年数を決める',
                description:
                    '決めた年数の最後の3月の企業価値（純資金+稼ぐ力−待機・固定費など）で称号が決まります。',
                buttons: [
                  for (final years in PublicDemoPlayMode.fixedYearChoices)
                    choice(
                      Key('public-demo-mode-fixed-$years'),
                      '$years年',
                      'S ${_man(PublicDemoCompanyTitle.sThresholdForYear(years))}〜',
                      PublicDemoPlayMode.fixedYears(years),
                    ),
                ],
              ),
              section(
                key: const Key('public-demo-mode-goal'),
                title: '目的達成',
                description:
                    '3月の決算で企業価値が目標に届いたら達成。早いほど称号が上がります'
                    '（最長${PublicDemoPlayMode.goalMaxYears}年）。',
                buttons: [
                  for (final level in PublicDemoGoalLevel.values)
                    choice(
                      Key('public-demo-mode-goal-${level.name}'),
                      level.label,
                      _man(level.targetValue),
                      PublicDemoPlayMode.goal(level),
                    ),
                ],
              ),
              section(
                key: const Key('public-demo-mode-bankruptcy'),
                title: '破産まで',
                description:
                    '資金が尽きるまで続けます（最長${PublicDemoPlayMode.untilBankruptcyMaxYears}年）。'
                    '2年目から退職の上限がなくなり、給与の相場とイベントの金額が年ごとに上がります。',
                buttons: [
                  choice(
                    const Key('public-demo-mode-bankruptcy-start'),
                    '始める',
                    '最長${PublicDemoPlayMode.untilBankruptcyMaxYears}年',
                    PublicDemoPlayMode.untilBankruptcy(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
