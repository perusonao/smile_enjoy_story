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
    return ListView(
      key: const PageStorageKey('public-demo-menu-tab'),
      addSemanticIndexes: false,
      padding: const EdgeInsets.all(16),
      children: [
        _sectionHeader('メニュー', icon: Icons.menu_outlined),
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
                    ? 'オン：吹き出しと光るボタンで次にやることを案内します'
                    : 'オフ：吹き出しも光るボタンも出ません。オンに戻すと続きから案内します',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Pマーク／ISMSの取得（Owner決定 2026-12-20）: 設定からも申請できる.
        if (PublicDemoPrivacyCard.visible(_game)) ...[
          PublicDemoPrivacyCard(
            aggregate: _game,
            onOpen: _openPrivacyCert,
            cardKey: 'public-demo-menu-privacy-card',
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
        _publicDemoDevMenuSection(),
      ],
    );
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
