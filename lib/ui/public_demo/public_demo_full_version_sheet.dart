import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/purchase/full_version_controller.dart';

/// 製品版（買い切り）の案内・購入・復元. 設定タブと年度結果から開く.
///
/// 返り値が true なら、購入済みで「遊び方を選ぶ」が押された.
Future<bool> showPublicDemoFullVersionSheet(
  BuildContext context,
  FullVersionController controller,
) async {
  unawaited(controller.loadProduct());
  final chooseMode = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => PublicDemoFullVersionSheet(controller: controller),
  );
  return chooseMode ?? false;
}

class PublicDemoFullVersionSheet extends StatelessWidget {
  const PublicDemoFullVersionSheet({super.key, required this.controller});

  final FullVersionController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final owned = controller.isOwned;
          final product = controller.product;
          final idle = controller.activity == FullVersionActivity.idle;
          return SingleChildScrollView(
            key: const Key('public-demo-full-version-sheet'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  owned ? '製品版を購入済みです' : '製品版（買い切り）',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '体験版は1年経営です。製品版では次の3つの遊び方が選べます。\n'
                  '・年数を決める（1〜3年）\n'
                  '・目的達成（企業価値の目標を目指す）\n'
                  '・破産まで（資金が尽きるまで続ける）',
                ),
                const SizedBox(height: 14),
                if (controller.message case final message?) ...[
                  Text(
                    message,
                    key: const Key('public-demo-full-version-message'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  const SizedBox(height: 8),
                ],
                if (owned)
                  FilledButton(
                    key: const Key('public-demo-full-version-choose-mode'),
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('遊び方を選ぶ'),
                  )
                else ...[
                  if (product == null && !controller.isLoadingProduct)
                    OutlinedButton(
                      key: const Key('public-demo-full-version-reload'),
                      onPressed: () => unawaited(controller.loadProduct()),
                      child: const Text('商品の情報を読み直す'),
                    )
                  else
                    FilledButton(
                      key: const Key('public-demo-full-version-buy'),
                      onPressed: product != null && idle
                          ? () => unawaited(controller.buy())
                          : null,
                      child: Text(switch (controller.activity) {
                        FullVersionActivity.purchasing => '購入の処理中…',
                        _ when product == null => '読み込み中…',
                        _ => '${product.price}で購入する',
                      }),
                    ),
                  const SizedBox(height: 6),
                  TextButton(
                    key: const Key('public-demo-full-version-restore'),
                    onPressed:
                        controller.activity == FullVersionActivity.restoring
                        ? null
                        : () => unawaited(controller.restore()),
                    child: Text(
                      controller.activity == FullVersionActivity.restoring
                          ? '確認中…'
                          : '購入を復元',
                    ),
                  ),
                ],
                TextButton(
                  key: const Key('public-demo-full-version-close'),
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('閉じる'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
