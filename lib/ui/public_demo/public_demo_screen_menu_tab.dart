part of 'public_demo_01_placeholder_screen.dart';

/// 第3段階の分割（挙動不変）: メニュータブ。
/// 元は [_S] のメソッドで、同じライブラリの拡張に移しただけです。
extension _SMenuTab on _S {
  /// メニュー (index 4) — secondary/development/test content that does not
  /// belong on HOME. Reuses [_publicDemoDevMenuSection] verbatim in
  /// behavior (the same collapsed-by-default toggle and test-only restart
  /// control PUBLIC-DEMO-HOME-UI-3A/3B already built).
  ///
  /// QA-MICRO-FIX (post-#173/#174): [BuildInfoLabel] itself sits here,
  /// always visible near the top of this tab, above the collapsed
  /// "開発・テストメニュー" section — so deployed Screen Verification can read
  /// the running deploy SHA/PR without expanding anything destructive. This
  /// is the label's only mount point; it is not duplicated inside the
  /// collapsed card.
  ///
  /// SES MENU VISUAL COMPLETE: adopts the icon-led section-header +
  /// bordered-card visual language every other NON-HOME tab's Visual
  /// Complete already established
  /// (`docs/design/SES_NON-HOME-UI_VISUAL-SSOT.md`), using the new
  /// メニュータブ-local widgets in `public_demo_menu_visual.dart`. The build
  /// identity moves into [PublicDemoMenuBuildInfoRow] — a low-emphasis row
  /// that renders nothing (no empty bordered card) when
  /// `BuildInfo.isAvailable` is false, matching this tab's own long-standing
  /// "no empty content" precedent. Only actual production Menu content
  /// (build identity + the existing dev/test menu) is Visual Complete here —
  /// every Reference-only feature absent from production (manual save/load,
  /// difficulty/display/sound settings, tutorial, help/FAQ/contact, About,
  /// Credits, a Menu-local ひよりのアドバイス card) is intentionally not
  /// implemented; see
  /// `docs/reports/SES_NON-HOME-UI_MENU_Visual-Complete_Result.md`.
  Widget _buildMenuTab(BuildContext c) {
    final buildInfo = widget.buildInfo ?? BuildInfo.fromEnvironment();
    // 機能の解放の告知（2026-12-22）: 入口のカードを光らせ、吹き出しが指す.
    final focus = _guideFocus(_guideHint);
    // 入口のカードが画面の外にあるときは、見える所まで送る（矢印が指せる）.
    if (focus?.spot != _GuideSpot.menuEntry) _guideScrolledTo = null;
    Widget entry(String key, Widget card) {
      final active = focus?.glows(_GuideSpot.menuEntry, key) ?? false;
      return PublicDemoGuideGlow(
        active: active,
        radius: 12,
        child: active
            ? Builder(
                builder: (context) {
                  if (_guideScrolledTo != key) {
                    _guideScrolledTo = key;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (context.mounted) {
                        Scrollable.ensureVisible(context, alignment: 0.5);
                        // 送ったあとの位置で、吹き出しの矢印を測り直す.
                        _setState(() {});
                      }
                    });
                  }
                  return card;
                },
              )
            : card,
      );
    }

    return ListView(
      key: const PageStorageKey('public-demo-menu-tab'),
      // 項目は少ないので、画面の外の行も作っておく（下の開発メニューも探せる）.
      // ignore: deprecated_member_use
      cacheExtent: 2000,
      addSemanticIndexes: false,
      padding: const EdgeInsets.all(16),
      children: [
        _sectionHeader('メニュー', icon: Icons.menu_outlined),
        if (_fullVersionEntryVisible) ...[
          _playerMenuRow(
            const Key('public-demo-menu-full-version'),
            widget.fullVersion!.isOwned
                ? Icons.verified_outlined
                : Icons.lock_open_outlined,
            widget.fullVersion!.isOwned
                ? '製品版 購入済み（遊び方を選ぶ）'
                : '製品版を購入・復元',
            () => unawaited(_openFullVersion()),
          ),
          const SizedBox(height: 16),
        ],
        if (BrowserTrial.isBrowserTrial) ...[
          const PublicDemoMenuCard(
            key: Key('public-demo-menu-browser-trial'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  PublicDemoBrowserTrialBadge.label,
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 4),
                PublicDemoAppVersionLink(),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        // 1年目のガイド: 開始画面の切り替え・吹き出しの「案内を閉じる」と同じ設定.
        _guideSettingCard(
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              key: const Key('public-demo-guide-switch'),
              contentPadding: EdgeInsets.zero,
              value: _guideEnabled,
              onChanged: _setGuideEnabled,
              title: const Text(
                'ガイド（ひよりの案内）',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                _guideEnabled
                    ? 'オン：9月まで、次にやることを光るボタンで案内します'
                    : 'オフ：案内も光るボタンも出ません。オンに戻すと続きから案内します',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // 自社開発（Owner決定 2026-12-21）: 設定からも開ける.
        // 開く前の説明は営業タブだけに出す（設定の並びを長くしない）.
        if (PublicDemoInHouseCard.visible(_game) && _game.inHouseUnlocked) ...[
          entry(
            PublicDemoGuide.inHouseUnlockKey,
            PublicDemoInHouseCard(
              aggregate: _game,
              onOpen: _openInHouse,
              cardKey: 'public-demo-menu-in-house-card',
            ),
          ),
          const SizedBox(height: 16),
        ],
        // Pマーク／ISMSの取得（Owner決定 2026-12-20）: 設定からも申請できる.
        if (PublicDemoPrivacyCard.visible(_game)) ...[
          PublicDemoPrivacyCard(
            aggregate: _game,
            onOpen: _openPrivacyCert,
            cardKey: 'public-demo-menu-privacy-card',
          ),
          const SizedBox(height: 16),
        ],
        // 受託案件（Owner決定 2026-12-21）: オファー・進捗・遅れの判断の入口.
        if (_game.contractWorkMenuEntryVisible) ...[
          entry(
            PublicDemoGuide.contractUnlockKey,
            PublicDemoContractWorkCard(
              aggregate: _game,
              onOpen: _openContractWork,
              cardKey: 'public-demo-menu-contract-work-card',
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (buildInfo.isAvailable) ...[
          PublicDemoMenuCard(
            child: PublicDemoMenuBuildInfoRow(
              isAvailable: buildInfo.isAvailable,
              buildInfoLabel: BuildInfoLabel(buildInfo: buildInfo),
            ),
          ),
          const SizedBox(height: 16),
        ],
        // 開発用の項目は公開版では隠す（Owner決定 2026-12-20）.
        if (PublicDemo01PlaceholderScreen.devMenuVisible) ...[
          _publicDemoDevMenuSection(),
          const SizedBox(height: 16),
        ],
        // 一般のプレイヤー向け: 遊び方・新しく始める・セーブの削除.
        _playerMenuSection(),
      ],
    );
  }

  /// 遊び方（ヘルプ）・新しく始める・セーブの削除. 取り消せない操作は、確認の
  /// ダイアログを挟む.
  Widget _playerMenuSection() => Column(
    key: const Key('public-demo-player-menu'),
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionHeader('ゲーム', icon: Icons.sports_esports_outlined),
      _playerMenuRow(
        const Key('public-demo-menu-help'),
        Icons.help_outline,
        '遊び方（ヘルプ）',
        _showHelp,
      ),
      const SizedBox(height: 8),
      _playerMenuRow(
        const Key('public-demo-menu-new-game'),
        Icons.restart_alt,
        '新しく始める',
        () => _confirmPlayerReset(
          dialogKey: const Key('public-demo-new-game-dialog'),
          title: '新しく始めますか？',
          body: '今の進行をやめて、4月から新しく始めます。今のセーブデータは新しい進行で置き換わります。',
          confirmKey: const Key('public-demo-new-game-confirm'),
          confirmLabel: '新しく始める',
        ),
      ),
      const SizedBox(height: 8),
      _playerMenuRow(
        const Key('public-demo-menu-delete-save'),
        Icons.delete_outline,
        'セーブを削除',
        () => _confirmPlayerReset(
          dialogKey: const Key('public-demo-delete-save-dialog'),
          title: 'セーブデータを削除しますか？',
          body: '保存されたセーブデータを削除し、4月の最初の状態に戻ります。削除したデータは元に戻せません。',
          confirmKey: const Key('public-demo-delete-save-confirm'),
          confirmLabel: '削除する',
        ),
      ),
    ],
  );

  Widget _playerMenuRow(
    Key key,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  Future<void> _showHelp() => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('public-demo-help-dialog'),
      title: const Text('遊び方'),
      content: SingleChildScrollView(
        child: Text(
          '・4月から翌年3月まで、1か月ずつ会社を育てます。\n'
          // [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
          '${publicDemoTrialLimitNotice(s.playMode) == null ? '' : '・${publicDemoTrialLimitNotice(s.playMode)}\n'}'
          '・ホームの「今月の必須」は区分ごとのカードの枚数、「任意・繰越」は判断の件数です。後回しできるものは「あとで」で次へ送れます。\n'
          '・社員を案件に提案し、面談に通ると売上になります（入金は翌月）。待機中は給与だけが出ていきます。\n'
          '・下の「月を進める」で今月を締めます。決める必要のある判断（融資など）が残っていれば、先に決めます。\n'
          '・1年が終わると、企業価値と1年の振り返りが出ます。',
        ),
      ),
      actions: [
        TextButton(
          key: const Key('public-demo-help-close'),
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('閉じる'),
        ),
      ],
    ),
  );

  /// 新しく始める／セーブを削除: 確認してから、進行と保存データを初期状態へ.
  Future<void> _confirmPlayerReset({
    required Key dialogKey,
    required String title,
    required String body,
    required Key confirmKey,
    required String confirmLabel,
  }) async {
    if (_isRestoring || _isRestarting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: dialogKey,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('やめる'),
          ),
          FilledButton(
            key: confirmKey,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _restartGame();
  }

  /// ガイドの切り替え（メニューの枠と同じ見た目。BuildInfo の枠とは別物）.
  Widget _guideSettingCard(Widget child) => Container(
    key: const Key('public-demo-guide-setting'),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    padding: const EdgeInsets.all(12),
    child: child,
  );
}
