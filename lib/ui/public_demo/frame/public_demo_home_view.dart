import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decisions.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';

/// 再設計 第3段階: ホーム＝山場カード1枚＋判断待ち最大3件＋月を進めるボタン.
class PublicDemoHomeMetrics {
  const PublicDemoHomeMetrics._();

  static const double highlightMaxHeight = 170;
  static const double decisionRowMaxHeight = 64;
  static const double monthButtonHeight = 56;
}

/// The 山場カード of the month.
class PublicDemoHighlight {
  const PublicDemoHighlight({
    required this.eyebrow,
    required this.title,
    required this.body,
    this.decision,
    this.resolvedLine,
  });

  /// "5月の山場" / "次の山場は10月".
  final String eyebrow;
  final String title;
  final String body;

  /// Set when the peak still waits for the player's call.
  final PublicDemoPendingDecision? decision;

  /// Set when the player already chose this month.
  final String? resolvedLine;

  static PublicDemoStoryEventKind? nextKind(PublicDemoAggregate aggregate) {
    final month = aggregate.state.month;
    for (final kind in PublicDemoStoryEventKind.values) {
      if (kind.month > month) return kind;
    }
    return null;
  }

  static String _nextTitle(PublicDemoStoryEventKind kind) =>
      kind.month == PublicDemoStoryEventKind.poaching.month
      ? '引き抜きか、創業メンバーの岐路'
      : kind.title;

  static PublicDemoHighlight of(
    PublicDemoAggregate aggregate,
    List<PublicDemoPendingDecision> pending,
  ) {
    final state = aggregate.state;
    final month = state.month;
    final story = PublicDemoStoryEvent.kindFor(
      state: state,
      workflow: aggregate.workflow,
    );
    final display = PublicDemoFrameDisplay.of(aggregate);
    final working = display.faces
        .where((f) => f.state == PublicDemoFaceState.working)
        .length;
    final waiting = display.faces.length - working;
    if (story != null) {
      final decision = pending.where((d) => d.storyKind == story).firstOrNull;
      final choice = aggregate.management.storyChoiceFor(story.key);
      final option = choice == null
          ? null
          : PublicDemoStoryEvent.optionFor(story, choice);
      return PublicDemoHighlight(
        eyebrow: '${publicDemoMonthLabel(month)}の山場',
        title: story.title,
        body: decision?.detail ?? '今月の山場は決めました。',
        decision: decision,
        resolvedLine: decision != null
            ? null
            : option?.result ??
                  (choice == PublicDemoStoryEvent.skipOptionId
                      ? '今回は見送りました'
                      : '決めました'),
      );
    }
    final next = nextKind(aggregate);
    final nextLine = next == null
        ? '今期の山場はすべて終わりました。'
        : '次の山場は${publicDemoMonthLabel(next.month)}の「${_nextTitle(next)}」。';
    return PublicDemoHighlight(
      eyebrow: '${publicDemoMonthLabel(month)}の動き',
      title: waiting == 0 ? '全員が稼働しています' : '待機中が$waiting人います',
      body: waiting == 0
          ? '稼ぐ力は月${publicDemoManYen(display.earningPower)}。$nextLine'
          : '待機中は給与だけが出ていきます。営業で案件に入れましょう。$nextLine',
    );
  }
}

/// ひよりの1行と、タップで開く数行（予告と翻訳）.
class PublicDemoHiyoriLines {
  const PublicDemoHiyoriLines._();

  static List<String> of(
    PublicDemoAggregate aggregate,
    List<PublicDemoPendingDecision> pending,
  ) {
    final state = aggregate.state;
    final lines = <String>[];
    final display = PublicDemoFrameDisplay.of(aggregate);
    final story = PublicDemoStoryEvent.kindFor(
      state: state,
      workflow: aggregate.workflow,
    );
    if (state.isFinanciallyTerminal) {
      return ['ここで会社はおしまいです。最初からやり直せます。'];
    }
    if (story != null && pending.any((d) => d.storyKind == story)) {
      lines.add('今月は「${story.title}」の月です。山場カードから決めましょう。');
    } else if (pending.isNotEmpty) {
      lines.add('判断待ちが${pending.length}件あります。上から順に見ましょう。');
    } else {
      lines.add('今月の判断はそろいました。月を進めて大丈夫です。');
    }
    // 予告.
    final next = PublicDemoHighlight.nextKind(aggregate);
    if (next != null && next.month == state.month + 1) {
      lines.add(
        '来月は「${PublicDemoHighlight._nextTitle(next)}」があります。手番を残しておくと安心です。',
      );
    }
    // 翻訳: 現金.
    final forecast = display.nextMonthEndCash ?? display.cash;
    if (forecast < 0) {
      lines.add('このままだと来月末に現金が${publicDemoManYen(-forecast)}足りません。');
    } else {
      lines.add('来月末の現金は約${publicDemoManYen(forecast)}の見込みです。');
    }
    // 翻訳: 待機と危険.
    final waiting = display.faces
        .where((f) => f.state != PublicDemoFaceState.working)
        .toList();
    final danger = display.faces
        .where((f) => f.state == PublicDemoFaceState.danger)
        .toList();
    if (danger.isNotEmpty) {
      lines.add(
        '${danger.map((f) => f.name).join('・')}さんの顔が赤いのは、満足度が${PublicDemoSatisfaction.warningThreshold}を切りそうだからです。',
      );
    } else if (waiting.isNotEmpty) {
      lines.add('灰色の顔は待機中です。給与は出るのに売上がありません。');
    }
    lines.add('稼ぐ力は「単価−人件費」の合計です。企業価値はこれの6か月分が中心です。');
    return lines;
  }
}

class PublicDemoHighlightCard extends StatelessWidget {
  const PublicDemoHighlightCard({
    super.key,
    required this.highlight,
    required this.onDecide,
  });

  final PublicDemoHighlight highlight;
  final VoidCallback? onDecide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final peak = highlight.decision != null;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoHomeMetrics.highlightMaxHeight,
        ),
      ),
      child: Container(
        key: const Key('public-demo-highlight-card'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: peak ? const Color(0xFFFFF4E0) : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: peak ? const Color(0xFFE8A33D) : scheme.outlineVariant,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              highlight.eyebrow,
              style: TextStyle(
                fontSize: PublicDemoFrameMetrics.bodyFont,
                color: peak ? const Color(0xFF9A5B00) : scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              highlight.title,
              key: const Key('public-demo-highlight-title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              highlight.resolvedLine ?? highlight.body,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, height: 1.35),
            ),
            if (peak) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('public-demo-highlight-decide'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: onDecide,
                  child: const Text(
                    '判断する',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PublicDemoDecisionRow extends StatelessWidget {
  const PublicDemoDecisionRow({
    super.key,
    required this.decision,
    required this.onTap,
  });

  final PublicDemoPendingDecision decision;
  final VoidCallback onTap;

  IconData get _icon => switch (decision.kind) {
    PublicDemoDecisionKind.story => Icons.flag_outlined,
    PublicDemoDecisionKind.departureWarning => Icons.sentiment_dissatisfied,
    PublicDemoDecisionKind.renewal => Icons.autorenew,
    PublicDemoDecisionKind.teamProposal => Icons.groups_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warn = decision.kind == PublicDemoDecisionKind.departureWarning;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoHomeMetrics.decisionRowMaxHeight,
        ),
      ),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('public-demo-decision-row-${decision.id}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: warn
                    ? PublicDemoFrameColors.danger
                    : scheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _icon,
                  size: 22,
                  color: warn ? PublicDemoFrameColors.danger : scheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        decision.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        decision.detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: PublicDemoFrameMetrics.bodyFont,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    decision.costLabel,
                    style: const TextStyle(
                      fontSize: PublicDemoFrameMetrics.bodyFont,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ホームタブの中身（360×800 でスクロールなし）.
class PublicDemoHomeView extends StatelessWidget {
  const PublicDemoHomeView({
    super.key,
    required this.highlight,
    required this.decisions,
    required this.pendingCount,
    required this.onOpenDecision,
    required this.monthLabel,
    this.scrollController,
    required this.onAdvanceMonth,
    this.alerts = const [],
  });

  final PublicDemoHighlight highlight;

  /// Already cut to [PublicDemoDecisions.homeLimit], highlight's own peak
  /// left out.
  final List<PublicDemoPendingDecision> decisions;

  /// Every pending decision including the peak (for the warning).
  final int pendingCount;
  final ValueChanged<PublicDemoPendingDecision> onOpenDecision;
  final String? monthLabel;
  final VoidCallback? onAdvanceMonth;

  /// Lets the screen scroll HOME back to the top (re-tapping ホーム).
  final ScrollController? scrollController;

  /// Cash shortage / bankruptcy cards, shown only when they apply.
  final List<Widget> alerts;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Fits 360×800 with no scroll; on a shorter surface (tests run at
    // 800×600) it scrolls instead of overflowing.
    return LayoutBuilder(
      // ListView (1 child) so other tabs and HOME scroll the same way.
      key: const Key('public-demo-home-view'),
      builder: (context, constraints) => ListView(
        // PageStorage: keeps HOME's scroll offset apart from the other tabs'.
        key: const PageStorageKey('public-demo-home-tab'),
        // 1件だけの一覧なので位置番号の読み上げ情報は付けない（付けると
        // ダイアログ表示中の更新で Flutter の読み上げ位置計算が落ちる）。
        addSemanticIndexes: false,
        controller: scrollController,
        padding: EdgeInsets.zero,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(child: _content(context, scheme)),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...alerts,
          PublicDemoHighlightCard(
            highlight: highlight,
            onDecide: highlight.decision == null
                ? null
                : () => onOpenDecision(highlight.decision!),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '判断待ち',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                decisions.isEmpty ? 'なし' : '${decisions.length}件',
                key: const Key('public-demo-decisions-count'),
                style: TextStyle(
                  fontSize: PublicDemoFrameMetrics.bodyFont,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (decisions.isEmpty)
            Container(
              key: const Key('public-demo-decisions-empty'),
              height: 48,
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: scheme.surfaceContainerLowest,
              ),
              child: Text(
                '今は決めることはありません。人・営業タブで手番を使えます。',
                style: TextStyle(
                  fontSize: PublicDemoFrameMetrics.bodyFont,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (final decision in decisions) ...[
              PublicDemoDecisionRow(
                decision: decision,
                onTap: () => onOpenDecision(decision),
              ),
              const SizedBox(height: 6),
            ],
          const Spacer(),
          if (monthLabel != null) ...[
            if (pendingCount > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'まだ決めていないことが$pendingCount件。進めると今月は見送りになります',
                  key: const Key('public-demo-undecided-warning'),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: PublicDemoFrameMetrics.bodyFont,
                    color: PublicDemoFrameColors.danger,
                  ),
                ),
              ),
            SizedBox(
              height: PublicDemoHomeMetrics.monthButtonHeight,
              child: FilledButton(
                key: const Key('public-demo-monthly-primary-cta'),
                onPressed: onAdvanceMonth,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        '月を進める',
                        style: TextStyle(
                          fontSize: PublicDemoFrameMetrics.bodyFont,
                        ),
                      ),
                      Text(
                        monthLabel!,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
