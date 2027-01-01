import 'package:flutter/material.dart';

import '../../../app/browser_trial.dart';
import '../public_demo_browser_trial.dart';
import 'package:flutter/rendering.dart';

import '../../asset_paths.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_guide_widgets.dart' show PublicDemoGuideGlow;
import 'public_demo_images.dart';
import '../../../game/public_demo/public_demo_numbers.dart';

/// 再設計 第3段階「見た目と物語」: the resident frame (360×800 基準).
///
/// 上部バー ≤54 / 稼ぐ力帯 ≤56 / 中央 580 / ひより ≤48 / 下部タブ ≤62.
class PublicDemoFrameMetrics {
  const PublicDemoFrameMetrics._();

  static const double topBarHeight = 54;
  static const double earningBandHeight = 56;
  static const double hiyoriLineHeight = 48;
  static const double bottomTabHeight = 62;

  /// Body text never goes below this; numbers never below [numberFont].
  static const double bodyFont = 12;
  static const double numberFont = 15;
}

/// Colours of the frame (kept here so cards and band agree).
class PublicDemoFrameColors {
  const PublicDemoFrameColors._();

  static const Color working = PublicDemoFacePalette.working;
  static const Color waiting = Color(0xFF9E9E9E);
  static const Color danger = Color(0xFFD32F2F);
  static const Color positive = Color(0xFF2E7D32);
  static const Color band = Color(0xFFE8F1FB);
  static const Color hiyori = Color(0xFFFFF7E6);
  static const Color sales = Color(0xFFFFEDE6);

  static Color forFace(PublicDemoFaceState state) => switch (state) {
    PublicDemoFaceState.working => working,
    PublicDemoFaceState.waiting => waiting,
    PublicDemoFaceState.danger => danger,
    PublicDemoFaceState.pending => PublicDemoFacePalette.pending,
  };
}

/// 顔枠: a circle with the person's first character. 絵は顔枠のみ — no
/// portrait art is drawn for employees, candidates or clients.
class PublicDemoFaceFrame extends StatelessWidget {
  const PublicDemoFaceFrame({
    super.key,
    required this.initial,
    required this.color,
    this.size = 26,
    this.filled = true,
  });

  final String initial;
  final Color color;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: filled ? color : Colors.white,
      border: Border.all(color: color, width: 2),
    ),
    child: Text(
      initial,
      style: TextStyle(
        fontSize: size * 0.46,
        height: 1,
        fontWeight: FontWeight.bold,
        color: filled ? Colors.white : color,
      ),
    ),
  );
}

/// 上部バー: 月・現金と月末見込み・今月の行動 and the ⚙ entry (the former
/// メニュー tab). お金の見込み統一: the cash pill opens the 内訳シート.
class PublicDemoTopBar extends StatelessWidget {
  const PublicDemoTopBar({
    super.key,
    required this.display,
    required this.onSettings,
    this.settingsOpen = false,
    this.glowSettings = false,
    this.onMoney,
  });

  final PublicDemoFrameDisplay display;
  final VoidCallback onSettings;
  final bool settingsOpen;

  /// ガイドが⚙（設定）を指している間は光らせる（機能の解放の告知）.
  final bool glowSettings;

  /// 現金ピルを押したとき（内訳シートを開く）.
  final VoidCallback? onMoney;

  @override
  Widget build(BuildContext context) {
    final delta = display.monthEndDelta;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('public-demo-top-bar'),
      height: PublicDemoFrameMetrics.topBarHeight,
      padding: const EdgeInsets.only(left: 12, right: 2),
      color: scheme.primary,
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white),
        child: Row(
          children: [
            // レイアウトレビュー: 「4月（1/12か月目）」。月の下に小さく.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    display.monthLabel,
                    key: const Key('public-demo-top-bar-month'),
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.1,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  if (BrowserTrial.isBrowserTrial)
                    const PublicDemoBrowserTrialBadge(
                      key: Key('public-demo-top-bar-browser-trial'),
                    ),
                  if (display.monthProgressLabel case final progress?)
                    Text(
                      progress,
                      key: const Key('public-demo-top-bar-month-progress'),
                      style: const TextStyle(
                        fontSize: 9,
                        height: 1.1,
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              // 文字を大きくする設定でも高さ54に収まるよう縮める。
              child: InkWell(
                key: const Key('public-demo-top-bar-money'),
                onTap: onMoney,
                borderRadius: BorderRadius.circular(8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '現金 ${publicDemoManYen(display.cash)}',
                        key: const Key('public-demo-top-bar-cash'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: display.cash < 0
                              ? const Color(0xFFFFCDD2)
                              : Colors.white,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            delta == null
                                ? '月末の見込みなし'
                                : '${display.monthEndLabel} '
                                      '${publicDemoManYen(display.monthEndCash!)}'
                                      '（${PublicDemoNumbers.deltaLabel(delta)}）',
                            key: const Key('public-demo-top-bar-forecast'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                          // 押すと内訳シートが開く印.
                          if (onMoney != null)
                            const Icon(
                              Icons.chevron_right,
                              size: 16,
                              color: Colors.white,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // 文字を大きくする設定でも右端からはみ出さないよう縮める。
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 116),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _TurnDots(
                  remaining: display.turnsRemaining,
                  capacity: display.turnCapacity,
                ),
              ),
            ),
            PublicDemoGuideGlow(
              active: glowSettings,
              radius: 24,
              child: IconButton(
                key: const Key('public-demo-settings'),
                tooltip: settingsOpen ? '設定を閉じる' : '設定',
                onPressed: onSettings,
                icon: Icon(
                  settingsOpen ? Icons.close : Icons.settings_outlined,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TurnDots extends StatelessWidget {
  const _TurnDots({required this.remaining, required this.capacity});

  final int remaining;
  final int capacity;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '今月の行動 残り$remaining回（月$capacity回）',
    child: Column(
      key: const Key('public-demo-top-bar-turns'),
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: '今月の行動 ', style: TextStyle(fontSize: 11)),
              TextSpan(
                text: '$remaining',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextSpan(
                text: '/$capacity',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
          style: const TextStyle(color: Colors.white, height: 1.1),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < capacity; i++)
              Padding(
                padding: const EdgeInsets.only(left: 3),
                child: Icon(
                  i < remaining ? Icons.circle : Icons.circle_outlined,
                  size: 11,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

/// 稼ぐ力帯: 今月の稼ぐ力 and the face row (稼働=色／待機=灰／危険=赤, 最大8人+n).
/// 公開版4〜9月検証: 判断シートなどの下から出るシートの幅の上限。広い画面で
/// 全幅に伸びると、本文は左に寄り成功率の円だけが右端に離れてしまうため.
class PublicDemoSheetMetrics {
  const PublicDemoSheetMetrics._();

  static const double maxWidth = 480;
}

class PublicDemoEarningBand extends StatelessWidget {
  const PublicDemoEarningBand({
    super.key,
    required this.display,
    this.onTap,
    this.reputation,
    this.onReputationTap,
    this.onEarningTap,
  });

  final PublicDemoFrameDisplay display;
  final VoidCallback? onTap;

  /// 稼ぐ力の数字を押したとき（内訳を開く）.
  final VoidCallback? onEarningTap;

  /// 公開版4〜9月検証: 評判のバッジを押したとき（説明を開く）.
  final VoidCallback? onReputationTap;

  /// 再設計 第4段階: 会社の評判（null なら出さない）.
  final PublicDemoReputationBadgeData? reputation;

  @override
  Widget build(BuildContext context) => Material(
    color: PublicDemoFrameColors.band,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        key: const Key('public-demo-earning-band'),
        height: PublicDemoFrameMetrics.earningBandHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Semantics(
                button: onEarningTap != null,
                label: onEarningTap != null ? '稼ぐ力の内訳を開く' : null,
                child: GestureDetector(
                  key: const Key('public-demo-earning-breakdown-button'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onEarningTap,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              '今月の稼ぐ力',
                              style: TextStyle(fontSize: 12),
                            ),
                            if (onEarningTap != null) ...const [
                              SizedBox(width: 2),
                              Icon(Icons.info_outline, size: 11),
                            ],
                          ],
                        ),
                        Text(
                          '${publicDemoManYen(display.earningPower, signed: true)}/月',
                          key: const Key('public-demo-earning-power'),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: display.earningPower < 0
                                ? PublicDemoFrameColors.danger
                                : PublicDemoFrameColors.positive,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (reputation case final reputation?) ...[
                const SizedBox(width: 8),
                // 文字が大きい設定でも帯の高さ・幅からはみ出さないよう縮める.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Semantics(
                      button: onReputationTap != null,
                      label: onReputationTap != null ? '評判の説明を開く' : null,
                      child: GestureDetector(
                        key: const Key('public-demo-reputation-button'),
                        behavior: HitTestBehavior.opaque,
                        onTap: onReputationTap,
                        child: PublicDemoReputationBadge(
                          data: reputation,
                          showInfo: onReputationTap != null,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  // 社員が増えて幅が足りないときは顔を少し小さくして収める.
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    key: const Key('public-demo-earning-faces'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final face in display.visibleFaces)
                        Padding(
                          padding: const EdgeInsets.only(left: 2),
                          child: PublicDemoFace(
                            key: Key(
                              'public-demo-face-${face.engineerId}-${face.state.name}',
                            ),
                            personId: face.engineerId,
                            mouth: face.mood.mouth,
                            ring: face.ring,
                            size: 28,
                            semanticLabel:
                                '${face.name} ${publicDemoFaceStateLabel(face.state)}',
                          ),
                        ),
                      if (display.hiddenFaceCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            '+${display.hiddenFaceCount}',
                            key: const Key('public-demo-earning-faces-more'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

String publicDemoFaceStateLabel(PublicDemoFaceState state) => switch (state) {
  PublicDemoFaceState.working => '稼働',
  PublicDemoFaceState.waiting => '待機',
  PublicDemoFaceState.danger => '危険',
  PublicDemoFaceState.pending => '参画決定・来月から稼働',
};

/// ひより1行: the 慎重派 voice above the tabs. One line; tapping opens the
/// full message (予告・翻訳) as an overlay so the frame never changes height.
///
/// 「次は「〇〇」」を案内しているとき（[onGo] がある。テストプレイ 2026-12-23）
/// は、1行を押すとその判断へ移り、右の矢印が全文を開く.
class PublicDemoHiyoriLine extends StatelessWidget {
  const PublicDemoHiyoriLine({
    super.key,
    required this.message,
    required this.expanded,
    required this.onToggle,
    this.caution = false,
    this.mood,
    this.onGo,
  });

  final String message;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback? onGo;
  final bool caution;

  /// ART-25: 表情を直接指定する（null なら [caution] で困り顔か普通）.
  final PublicDemoHiyoriMood? mood;

  @override
  Widget build(BuildContext context) => Material(
    color: PublicDemoFrameColors.hiyori,
    child: InkWell(
      key: const Key('public-demo-hiyori-line'),
      onTap: onGo ?? onToggle,
      child: SizedBox(
        height: PublicDemoFrameMetrics.hiyoriLineHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              PublicDemoHiyoriFace(caution: caution, mood: mood),
              const SizedBox(width: 8),
              Expanded(
                // プレイ検証の指摘6: 長い1行を「…」で切らず、2行まで出す.
                child: Text(
                  message,
                  key: const Key('public-demo-hiyori-text'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, height: 1.2),
                ),
              ),
              if (onGo == null)
                Icon(expanded ? Icons.expand_more : Icons.expand_less, size: 20)
              else ...[
                Icon(
                  Icons.chevron_right,
                  key: const Key('public-demo-hiyori-go'),
                  size: 20,
                ),
                IconButton(
                  key: const Key('public-demo-hiyori-expand'),
                  tooltip: expanded ? '閉じる' : 'くわしく',
                  onPressed: onToggle,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  icon: Icon(
                    expanded ? Icons.expand_more : Icons.expand_less,
                    size: 20,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// ART-25: ひよりの表情（アニメ風の切り抜き）. 困り顔は現金不足や危険な社員が
/// いるとき、真剣は判断シート、喜びは今月やることが済んだとき.
enum PublicDemoHiyoriMood { normal, joy, trouble, serious }

class PublicDemoHiyoriFace extends StatelessWidget {
  const PublicDemoHiyoriFace({
    super.key,
    this.caution = false,
    this.mood,
    this.size = 40,
  });

  /// 旧来の指定（true なら困り顔）. [mood] があればそちらが優先.
  final bool caution;
  final PublicDemoHiyoriMood? mood;
  final double size;

  PublicDemoHiyoriMood get effectiveMood =>
      mood ??
      (caution ? PublicDemoHiyoriMood.trouble : PublicDemoHiyoriMood.normal);

  static String assetFor(PublicDemoHiyoriMood mood) => switch (mood) {
    PublicDemoHiyoriMood.normal => AssetPaths.navigatorHomeCompact,
    PublicDemoHiyoriMood.joy => AssetPaths.navigatorJoy,
    PublicDemoHiyoriMood.trouble => AssetPaths.navigatorCaution,
    PublicDemoHiyoriMood.serious => AssetPaths.navigatorSerious,
  };

  @override
  Widget build(BuildContext context) {
    final current = effectiveMood;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    return ClipOval(
      key: Key('public-demo-hiyori-face-${current.name}'),
      child: SizedBox(
        width: size,
        height: size,
        child: Image(
          image: PublicDemoImages.face(
            assetFor(current),
            size: size,
            devicePixelRatio: dpr,
          ),
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => PublicDemoFace(
            personId: 'hiyori-fallback',
            hairColor: const Color(0xFF5D4037),
            ring: PublicDemoFaceRing.staff,
            size: size,
          ),
        ),
      ),
    );
  }
}

/// The expanded ひより message, drawn over the bottom of the centre area.
class PublicDemoHiyoriExpanded extends StatelessWidget {
  const PublicDemoHiyoriExpanded({
    super.key,
    required this.lines,
    required this.onClose,
    this.heading = 'ひより（総務）',
  });

  /// 見出し（ひよりの成長で、肩書きが変わる）.
  final String heading;
  final List<String> lines;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Material(
    key: const Key('public-demo-hiyori-expanded'),
    elevation: 6,
    color: PublicDemoFrameColors.hiyori,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
    child: InkWell(
      onTap: onClose,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              heading,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(line, style: const TextStyle(fontSize: 13)),
              ),
          ],
        ),
      ),
    ),
  );
}

/// 第3段階の高さ上限（360×800・標準の文字サイズで測った値）を、端末の文字サイズ設定に
/// 合わせて伸ばす。標準では上限そのまま、文字を大きくすると同じ割合で伸びる。
double publicDemoScaledMaxHeight(BuildContext context, double maxHeight) {
  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
  return scale <= 1 ? maxHeight : maxHeight * scale;
}

/// プレイ検証の指摘6: a tab body whose [fill] takes the height left under
/// [top] (no blank band). [fill] is sized to the larger of the space left
/// and its own max intrinsic height, so taller content still scrolls.
class PublicDemoFillViewport extends StatelessWidget {
  const PublicDemoFillViewport({
    super.key,
    required this.storageKey,
    required this.padding,
    this.top,
    required this.fill,
  });

  final Key storageKey;
  final EdgeInsets padding;
  final Widget? top;
  final Widget fill;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    key: storageKey,
    slivers: [
      if (top case final top?)
        SliverPadding(
          padding: padding.copyWith(bottom: 0),
          sliver: SliverToBoxAdapter(child: top),
        ),
      SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: top == null ? padding : padding.copyWith(top: 0),
          child: fill,
        ),
      ),
    ],
  );
}

/// Reports zero intrinsic size so an [IntrinsicHeight] parent sizes the
/// column without it (a [LayoutBuilder] cannot answer intrinsics). Use it
/// under an [Expanded] that fills whatever height is left.
class PublicDemoNoIntrinsicHeight extends SingleChildRenderObjectWidget {
  const PublicDemoNoIntrinsicHeight({
    super.key,
    this.minHeight = 0,
    required super.child,
  });

  /// 中身に関係なく、親の高さの計算に申告する高さ. 0より大きいと、
  /// `IntrinsicHeight` の中の `Expanded` はこの高さより低くならない.
  final double minHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNoIntrinsicHeight(minHeight);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderNoIntrinsicHeight).minHeight = minHeight;
}

class _RenderNoIntrinsicHeight extends RenderProxyBox {
  _RenderNoIntrinsicHeight(this._minHeight);

  double _minHeight;
  set minHeight(double value) {
    if (value == _minHeight) return;
    _minHeight = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _minHeight;

  @override
  double computeMaxIntrinsicHeight(double width) => _minHeight;

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.smallest;
}

/// 再設計 第4段階: 会社の評判の小さな表示（稼ぐ力の帯の中）.
class PublicDemoReputationBadgeData {
  const PublicDemoReputationBadgeData({
    required this.value,
    required this.label,
    this.recentLines = const [],
  });

  final int value;

  /// 直近の月末に評判が動いた理由（新しい順。「9月 会社の評判 38→30（退職1人 −10）」）.
  final List<String> recentLines;

  /// 目標の評判（「良い」の下限）.
  static const int goal = 65;

  /// 良い／ふつう／下がり気味／悪い.
  final String label;

  Color get color => value >= 65
      ? PublicDemoFrameColors.positive
      : value >= 45
      ? const Color(0xFF546E7A)
      : value >= 30
      ? const Color(0xFFEF6C00)
      : PublicDemoFrameColors.danger;
}

class PublicDemoReputationBadge extends StatelessWidget {
  const PublicDemoReputationBadge({
    super.key,
    required this.data,
    this.showInfo = false,
  });

  final PublicDemoReputationBadgeData data;

  /// 押すと説明が開くことを示す小さな「i」.
  final bool showInfo;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('public-demo-reputation'),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: data.color, width: 1.5),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('評判', style: TextStyle(fontSize: 10, height: 1.1)),
            // レイアウトレビュー: 目標つき（「良い」になる65）.
            Text(
              data.value >= PublicDemoReputationBadgeData.goal
                  ? ' 目標達成'
                  : ' 目標${PublicDemoReputationBadgeData.goal}',
              key: const Key('public-demo-reputation-goal'),
              style: TextStyle(fontSize: 9, height: 1.1, color: data.color),
            ),
            if (showInfo) ...[
              const SizedBox(width: 2),
              Icon(
                Icons.info_outline,
                key: const Key('public-demo-reputation-info'),
                size: 10,
                color: data.color,
              ),
            ],
          ],
        ),
        Text(
          '${data.label}${data.value}',
          key: const Key('public-demo-reputation-value'),
          style: TextStyle(
            fontSize: 13,
            height: 1.15,
            fontWeight: FontWeight.w800,
            color: data.color,
          ),
        ),
      ],
    ),
  );
}
