import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_enterprise_value.dart';
import '../theme.dart';
import 'public_demo_year_end_display_data.dart';

/// SES YEAR-END-PHASE-1: one label/value line inside [PublicDemoYearEndResultCard].
///
/// Label above, value below (matching the existing
/// `PublicDemoFinanceSummarySection`/`_FinanceRow` pattern) rather than a
/// horizontal `Row` — a `Row`'s non-flex value `Text` takes its full
/// intrinsic width before the flex label gets any space, so a long value
/// (e.g. "¥4,000,000 → ¥5,200,000") genuinely overflowed at 360/390px in
/// that layout. Stacking vertically gives the value the full card width to
/// wrap into instead, which cannot overflow at any width this screen
/// supports.
class _YearEndStatRow extends StatelessWidget {
  const _YearEndStatRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

/// SES YEAR-END-PHASE-1: the accounting tab's existing "第1期終了" area,
/// enhanced to show the year's authoritative facts instead of only the
/// final cash balance — see [PublicDemoYearEndDisplayData]'s own doc for
/// exactly which fields back each line and why nothing here is fabricated.
///
/// [onReplay] is wired by the caller to the SAME canonical restart
/// confirmation flow the existing "開発・テストメニュー" and bankruptcy
/// terminal card already use ([PublicDemo01PlaceholderScreen
/// ._confirmRestartFromApril]/`_restartGame`) — this widget defines no
/// reset behavior of its own, only a button that invokes whatever callback
/// it is given.
class PublicDemoYearEndResultCard extends StatelessWidget {
  const PublicDemoYearEndResultCard({
    super.key,
    required this.data,
    required this.onReplay,
    this.onNextTerm,
    this.nextTermLabel,
    this.replayLabel = '4月からもう一度',
    this.termNumber = 1,
    this.isReplaying = false,
    this.enterpriseValue,
    this.policyLine,
    this.cardKey = const Key('public-demo-fiscal-year-complete'),
  });

  /// 2026-12-20 テストプレイ: 年度末の「来期の方針」を選んだ内容の振り返り
  /// （選んでいなければ null）.
  final String? policyLine;

  /// 会計タブと年度結果シートで同じカードを使うので、鍵は呼び出し側で変える.
  final Key cardKey;

  /// 再設計 第1段階: 年度末の企業価値と称号. `null` hides the block.
  final PublicDemoEnterpriseValueBreakdown? enterpriseValue;

  final PublicDemoYearEndDisplayData data;
  final VoidCallback onReplay;

  /// 2026-12-20 公開版通し検証: 年度結果から「次の期」へ進む導線. 同じ遊び方
  /// （モード）で新しい期を始める. `null` のときは出さない.
  final VoidCallback? onNextTerm;

  /// 「次の期を始める」の補足（遊び方の名前）.
  final String? nextTermLabel;

  /// [onReplay]（遊び方の選び直し）のボタン文言.
  final String replayLabel;

  /// 何期目の結果か（見出し用. 1始まり）.
  final int termNumber;

  /// Mirrors the existing restart buttons' own in-flight guard
  /// (`_isRestarting`) so this CTA cannot be double-tapped while a restart
  /// is already in progress elsewhere on screen.
  final bool isReplaying;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: cardKey,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('第$termNumber期終了', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('1年間の経営が終了しました。'),
            const SizedBox(height: 12),
            if (enterpriseValue != null) ...[
              Text(
                '企業価値 ${formatYen(enterpriseValue!.value)}',
                key: const Key('public-demo-year-end-enterprise-value'),
                style: theme.textTheme.titleMedium,
              ),
              Text(
                '称号 ${enterpriseValue!.title.label}（${enterpriseValue!.title.description}）',
                key: const Key('public-demo-year-end-title'),
              ),
              Text(
                '内訳: 純資金 ${formatYen(enterpriseValue!.netCash)}'
                '${enterpriseValue!.officeDeposit > 0 ? '（うち敷金 ${formatYen(enterpriseValue!.officeDeposit)}）' : ''}'
                ' ＋ 稼ぐ力 ${formatYen(enterpriseValue!.earningPower)}'
                ' − 待機 ${formatYen(enterpriseValue!.waitingCost)}'
                '${enterpriseValue!.departureCount > 0 ? ' − 退職 ${formatYen(enterpriseValue!.departureLoss)}' : ''}',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
            ],

            if (policyLine != null) ...[
              Text(
                policyLine!,
                key: const Key('public-demo-year-end-policy'),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
            ],
            Text(
              '資金',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 12),
            _YearEndStatRow(
              label: '開始時現金 → 終了時現金',
              value:
                  '${formatYen(data.startingCash)} → ${formatYen(data.finalCash)}',
            ),
            _YearEndStatRow(
              label: '年間の増減',
              value: data.cashDelta >= 0
                  ? '+${formatYen(data.cashDelta)}'
                  : '-${formatYen(-data.cashDelta)}',
            ),
            const SizedBox(height: 12),

            Text(
              '人員',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 12),
            _YearEndStatRow(
              label: '最終社員数',
              value: '${data.finalEmployeeCount}名',
            ),
            _YearEndStatRow(label: '年間採用数', value: '${data.annualHireCount}名'),
            _YearEndStatRow(
              label: '最終参画人数',
              value: '${data.finalParticipatingCount}名',
            ),
            _YearEndStatRow(
              label: '最終待機人数',
              value: '${data.finalWaitingCount}名',
            ),
            const SizedBox(height: 12),

            Text(
              '創業社員の成長',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 12),
            for (final founder in data.founderGrowth)
              _YearEndStatRow(
                key: Key(
                  'public-demo-year-end-founder-growth-${founder.engineerId}',
                ),
                label: founder.name,
                value:
                    '${founder.initialCapability} → ${founder.currentCapability}'
                    ' (${founder.capabilityDelta >= 0 ? '+' : ''}${founder.capabilityDelta})',
              ),
            const SizedBox(height: 12),

            Text(
              'ひよりからの年度総括',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const Divider(height: 12),
            Text(
              key: const Key('public-demo-year-end-hiyori-summary'),
              publicDemoYearEndHiyoriSummary(data),
            ),
            const SizedBox(height: 16),

            if (onNextTerm != null) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('public-demo-year-end-next-term-button'),
                  onPressed: isReplaying ? null : onNextTerm,
                  child: Text(
                    isReplaying
                        ? '準備中…'
                        : '第${termNumber + 1}期を始める'
                              '${nextTermLabel == null ? '' : '（$nextTermLabel）'}',
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '同じ遊び方で、新しい会社を4月から始めます。',
                key: Key('public-demo-year-end-next-term-note'),
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: onNextTerm == null
                  ? FilledButton(
                      key: const Key('public-demo-year-end-replay-button'),
                      onPressed: isReplaying ? null : onReplay,
                      child: Text(isReplaying ? '再開準備中…' : replayLabel),
                    )
                  : OutlinedButton(
                      key: const Key('public-demo-year-end-replay-button'),
                      onPressed: isReplaying ? null : onReplay,
                      child: Text(isReplaying ? '再開準備中…' : replayLabel),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 年度結果のシート（2026-12-20 テストプレイ: 3月の経営結果で「年度結果を
/// 見る」を押しても結果が出ず、行き止まりになった）。1年の推移・企業価値・
/// 方針の振り返りと、デモ終了後の次の行動（4月からもう一度）を出す.
Future<void> showPublicDemoYearEndSheet(
  BuildContext context, {
  required PublicDemoYearEndDisplayData data,
  required PublicDemoEnterpriseValueBreakdown enterpriseValue,
  required String? policyLine,
  required VoidCallback onReplay,
  required bool isReplaying,
  VoidCallback? onNextTerm,
  String? nextTermLabel,
  String replayLabel = '4月からもう一度',
  int termNumber = 1,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  constraints: const BoxConstraints(maxWidth: 480),
  builder: (sheetContext) => DraggableScrollableSheet(
    key: const Key('public-demo-year-end-sheet'),
    expand: false,
    initialChildSize: 0.92,
    minChildSize: 0.5,
    maxChildSize: 0.95,
    builder: (context, controller) => SafeArea(
      top: false,
      child: ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: const Key('public-demo-year-end-sheet-close'),
              onPressed: () => Navigator.of(sheetContext).pop(),
              icon: const Icon(Icons.close),
              label: const Text('閉じる'),
            ),
          ),
          PublicDemoYearEndResultCard(
            cardKey: const Key('public-demo-year-end-sheet-card'),
            data: data,
            enterpriseValue: enterpriseValue,
            policyLine: policyLine,
            isReplaying: isReplaying,
            termNumber: termNumber,
            nextTermLabel: nextTermLabel,
            replayLabel: replayLabel,
            onNextTerm: onNextTerm == null
                ? null
                : () {
                    Navigator.of(sheetContext).pop();
                    onNextTerm();
                  },
            onReplay: () {
              Navigator.of(sheetContext).pop();
              onReplay();
            },
          ),
        ],
      ),
    ),
  ),
);
