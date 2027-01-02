import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_settlement.dart';
import '../../../domain/models/settlement_range.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_position.dart';
import '../../../game/public_demo/public_demo_contract.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_exact_man.dart';
import '../../../game/public_demo/public_demo_project_generator.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_return_day_view.dart' show PublicDemoWorkStyleBadge;
import 'public_demo_sales_decisions.dart';

/// 合格オファーの比較画面（Owner決定 2026-12-19）.
///
/// 客先面談に合格した案件は、月末まで「合格オファー」として保持される。
/// ここで単価・勤務形態・契約期間・客先を並べて比べ、参画先を1つ選ぶ
/// （選んだあとに、その案件の単価交渉）。360×800 でスクロールなし.
class PublicDemoOfferSummary {
  const PublicDemoOfferSummary({
    required this.projectId,
    required this.clientId,
    required this.clientName,
    required this.trustLabel,
    required this.title,
    required this.rate,
    required this.style,
    required this.termMonths,
    required this.periodLabel,
    this.fieldLabel = '',
    this.position,
    this.gapLabel = '',
    this.rateNote,
    this.preference,
    this.deficit,
    this.settlement = SettlementRange.standard,
  });

  /// 粗利がマイナスになるときの赤字の1行（黒字なら null）.
  final String? deficit;

  /// 本人の勤務形態の希望（合否を札の隣に出す）.
  final PublicDemoWorkPreference? preference;

  /// 提示単価が案件単価と違うときの内訳（「案件49万+2万」）.
  final String? rateNote;

  /// 募集ポジション（単価帯の主軸。「SE／単価70万円」の「SE」）.
  final PublicDemoPosition? position;

  /// 技術者の格との差（「格どおり」「もったいない（格が上）」など。格が
  /// 分からなければ空）.
  final String gapLabel;

  /// 分野（「金融」など）.
  final String fieldLabel;

  /// 精算幅.
  final SettlementRange settlement;

  final String projectId;
  final String clientId;
  final String clientName;
  final String? trustLabel;
  final String title;

  /// 提示単価（円/月。表示は万円に換算する。`PublicDemoProjectCandidate.monthlyRate` と同じ単位）.
  final int rate;
  final PublicDemoWorkStyle style;
  final int termMonths;

  /// 参画した場合の契約期間（「8月〜10月末」）.
  final String periodLabel;

  /// [engineerId] が保持している合格オファーを、比べやすい形で.
  static List<PublicDemoOfferSummary> heldOf(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) {
    final summaries = <PublicDemoOfferSummary>[];
    for (final held in aggregate.heldOffersFor(engineerId)) {
      final project = PublicDemoSalesDecisions.projectById(
        aggregate,
        held.projectId,
      );
      if (project == null) continue;
      summaries.add(
        of(aggregate, engineerId, held.projectId, project: project),
      );
    }
    return summaries;
  }

  static PublicDemoOfferSummary of(
    PublicDemoAggregate aggregate,
    String engineerId,
    String projectId, {
    PublicDemoProjectCandidate? project,
  }) {
    project ??= PublicDemoSalesDecisions.projectById(aggregate, projectId)!;
    final parsed = PublicDemoClientBook.parseId(projectId);
    final trust = parsed == null
        ? null
        : aggregate.clientBook.trustOf(parsed.clientId);
    final position = PublicDemoClientBook.positionFor(
      projectId,
      project.monthlyRate,
    );
    final engineerPosition = PublicDemoEngineerPosition.forEngineer(
      state: aggregate.state,
      workflow: aggregate.workflow,
      engineerId: engineerId,
    );
    final labor = PublicDemoFrameDisplay.laborCostOf(aggregate, engineerId);
    final rate =
        aggregate.offeredRateOf(engineerId, projectId) ?? project.monthlyRate;
    final month = aggregate.state.month;
    final term = PublicDemoContract.termFor(
      runSeed: aggregate.state.runSeed,
      startMonth: PublicDemoContract.termStartFor(month),
      contractIdentity: '$engineerId:$projectId',
    );
    return PublicDemoOfferSummary(
      deficit: labor > 0 && rate < labor
          ? '赤字：粗利${publicDemoExactManYen(rate - labor)}/月'
          : null,
      position: position,
      gapLabel: engineerPosition == null
          ? ''
          : PublicDemoPositionRules.gapLabel(
              PublicDemoPositionRules.gap(engineerPosition, position),
            ),
      projectId: projectId,
      clientId: parsed?.clientId ?? projectId,
      clientName: project.clientName,
      trustLabel: trust?.label,
      title: project.title,
      rate: rate,
      rateNote: switch ((aggregate.offeredRateOf(engineerId, projectId) ??
              project.monthlyRate) -
          project.monthlyRate) {
        0 => null,
        final d =>
          '案件${(project.monthlyRate / 10000).round()}万'
              '${d > 0 ? '+' : '−'}${(d.abs() / 10000).round()}万',
      },
      style: PublicDemoWorkStyle.of(project.project.remotePolicy),
      preference: aggregate.workPreferenceFor(engineerId),
      fieldLabel: PublicDemoField.label(project.project.industry),
      settlement: project.project.settlementRange,
      termMonths: term,
      // 7月より前の受注は翌月から働き（試用）、契約は7月からの1期.
      periodLabel:
          PublicDemoContractPeriod.range(
            PublicDemoContract.workStartMonthFor(month),
            PublicDemoContract.termStartFor(month) + term - 1,
          ) +
          PublicDemoContractPeriod.offerTrialNote(
            PublicDemoContract.workStartMonthFor(month),
          ),
    );
  }
}

/// 参画先の比較画面を開く。返すのは `join:<projectId>`（この案件に参画）・
/// `more`（別の案件にも提案する）・`declineAll`（すべて断る）。[forced] の
/// ときは閉じられない（月を進める前の強制の選択）.
Future<String?> showPublicDemoJoinOffer(
  BuildContext context, {
  required PublicDemoAggregate aggregate,
  required String engineerId,
  required bool canProposeMore,
  bool forced = false,
}) => showGeneralDialog<String>(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black54,
  pageBuilder: (dialogContext, _, _) => PopScope(
    canPop: !forced,
    child: Dialog.fullscreen(
      key: const Key('public-demo-join-offer'),
      backgroundColor: const Color(0xFFFFF8EE),
      child: SafeArea(
        child: PublicDemoJoinOfferView(
          engineerId: engineerId,
          engineerName: PublicDemoSalesDecisions.nameOf(aggregate, engineerId),
          offers: PublicDemoOfferSummary.heldOf(aggregate, engineerId),
          canProposeMore: canProposeMore,
          forced: forced,
          startNote: PublicDemoJoinOfferView.startNoteFor(
            aggregate.state.month,
          ),
          onPick: (id) => Navigator.of(dialogContext).pop(id),
          onClose: forced ? null : () => Navigator.of(dialogContext).pop(),
        ),
      ),
    ),
  ),
);

class PublicDemoJoinOfferView extends StatelessWidget {
  const PublicDemoJoinOfferView({
    super.key,
    required this.engineerId,
    required this.engineerName,
    required this.offers,
    required this.canProposeMore,
    required this.forced,
    required this.onPick,
    this.onClose,
    this.startNote,
  });

  /// 「稼働は5月から（1年目の4〜6月は、決まった翌月から稼働）」.
  static String startNoteFor(int month) =>
      '稼働は'
      '${publicDemoMonthLabel(PublicDemoContract.workStartMonthFor(month))}'
      'から（${PublicDemoContract.workStartReason(month)}）';

  /// 稼働開始月とその理由の一行（見出しに出す）.
  final String? startNote;

  final String engineerId;
  final String engineerName;
  final List<PublicDemoOfferSummary> offers;
  final bool canProposeMore;
  final bool forced;
  final void Function(String id) onPick;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final best = offers.isEmpty
        ? null
        : offers.map((o) => o.rate).reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PublicDemoFace(
                personId: engineerId,
                size: 56,
                mouth: PublicDemoMouth.smile,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$engineerNameの参画先',
                      key: const Key('public-demo-join-offer-title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      offers.length > 1
                          ? '合格オファー${offers.length}件。1つ選ぶ（月末まで）'
                          : '合格オファー1件（月末まで）',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                    if (startNote case final note?)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          note,
                          key: const Key('public-demo-join-offer-start-note'),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    // 「もったいない」の意味は、高さに余裕のある見出しに1行で
                    // （カードは360×800に収まる高さがない）.
                    if (offers.any((o) => o.gapLabel.startsWith('もったいない')))
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'もったいない＝合否は不利にならないが、満足度が毎月下がる',
                          key: Key('public-demo-join-offer-gap-legend'),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFFE65100),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final count = offers.isEmpty ? 1 : offers.length;
                // 件数に応じて高さを割り当て、スクロールなしで収める.
                final gap = 6.0;
                final height = ((box.maxHeight - gap * (count - 1)) / count)
                    .clamp(64.0, 120.0);
                return Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    for (var i = 0; i < offers.length; i++) ...[
                      if (i > 0) SizedBox(height: gap),
                      SizedBox(
                        height: height,
                        child: _OfferCard(
                          offer: offers[i],
                          isBest: offers.length > 1 && offers[i].rate == best,
                          onPick: () => onPick('join:${offers[i].projectId}'),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          if (canProposeMore)
            SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                key: const Key('public-demo-join-offer-more'),
                onPressed: () => onPick('more'),
                icon: const Icon(Icons.add_circle_outline, size: 20),
                label: const Text(
                  '別の案件にも提案する',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          if (canProposeMore) const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: TextButton(
              key: const Key('public-demo-join-offer-decline-all'),
              onPressed: () => onPick('declineAll'),
              child: const Text(
                'すべて断る（担当に断りの連絡）',
                style: TextStyle(color: PublicDemoFrameColors.danger),
              ),
            ),
          ),
          if (onClose != null)
            SizedBox(
              height: 36,
              child: TextButton(
                key: const Key('public-demo-join-offer-close'),
                onPressed: onClose,
                child: const Text('あとで決める'),
              ),
            ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    required this.offer,
    required this.isBest,
    required this.onPick,
  });

  final PublicDemoOfferSummary offer;
  final bool isBest;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('public-demo-join-offer-card-${offer.projectId}'),
      padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isBest ? const Color(0xFFFF8F00) : Colors.black12,
          width: isBest ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          // 単価が一番目立つ.
          SizedBox(
            width: 82,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${(offer.rate / 10000).round()}',
                    key: Key('public-demo-join-offer-rate-${offer.projectId}'),
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      height: 1,
                    ),
                  ),
                ),
                Text(
                  '万円/月',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '精算${offer.settlement.label}',
                    key: Key(
                      'public-demo-join-offer-settlement-${offer.projectId}',
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (offer.rateNote case final note?)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      note,
                      key: Key(
                        'public-demo-join-offer-rate-note-${offer.projectId}',
                      ),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                Text(
                  (offer.position ?? PublicDemoPosition.forRate(offer.rate)).short,
                  key: Key('public-demo-join-offer-position-${offer.projectId}'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF455A64),
                  ),
                ),
                if (isBest)
                  const Text(
                    '最高単価',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE65100),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  offer.clientName +
                      (offer.trustLabel == null ? '' : '（${offer.trustLabel}）'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (offer.deficit case final deficit?)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      deficit,
                      key: Key(
                        'public-demo-join-offer-deficit-${offer.projectId}',
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: PublicDemoFrameColors.danger,
                      ),
                    ),
                  ),
                Text.rich(
                  TextSpan(
                    children: [
                      // 市場の常駐化（2026-12-24）: 本人の勤務形態の希望との合否.
                      if (offer.preference case final preference?)
                        TextSpan(
                          text: switch (preference.fitFor(offer.style)) {
                            PublicDemoWorkFit.ok => '希望○ ',
                            PublicDemoWorkFit.mild => '希望△ ',
                            PublicDemoWorkFit.bad => '希望✕ ',
                          },
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color:
                                preference.fitFor(offer.style) ==
                                    PublicDemoWorkFit.ok
                                ? Colors.black87
                                : const Color(0xFFE65100),
                          ),
                        ),
                      TextSpan(text: offer.title),
                    ],
                  ),
                  key: Key(
                    'public-demo-join-offer-preference-${offer.projectId}',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
                ),
                const SizedBox(height: 1),
                Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (offer.fieldLabel.isNotEmpty)
                      Text(
                        offer.fieldLabel,
                        key: Key('public-demo-join-offer-field-${offer.projectId}'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.black54,
                        ),
                      ),
                    PublicDemoWorkStyleBadge(style: offer.style),
                    if (offer.gapLabel.isNotEmpty)
                      Text(
                        offer.gapLabel,
                        key: Key('public-demo-join-offer-gap-${offer.projectId}'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: offer.gapLabel.startsWith('もったいない')
                              ? const Color(0xFFE65100)
                              : Colors.black54,
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF546E7A),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Text(
                        offer.periodLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    PublicDemoSettlement.scenarioLine(
                      offer.rate,
                      offer.settlement,
                    ),
                    key: Key(
                      'public-demo-join-offer-scenario-${offer.projectId}',
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.1,
                      color: Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 64,
            height: 48,
            child: FilledButton(
              key: Key('public-demo-join-offer-pick-${offer.projectId}'),
              style: FilledButton.styleFrom(
                padding: EdgeInsets.zero,
                backgroundColor: PublicDemoFrameColors.positive,
              ),
              onPressed: onPick,
              child: const Text(
                '参画\nする',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 選ばなかった案件への「断りの連絡」（上位会社の担当へ電話・メッセージ）.
/// 断った取引先の心証が少し下がることを、1行で見せる.
Future<void> showPublicDemoDeclineNotice(
  BuildContext context, {
  required String engineerId,
  required String engineerName,
  required List<PublicDemoOfferSummary> declined,
  required bool trustDropped,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black54,
  pageBuilder: (dialogContext, _, _) => PopScope(
    canPop: false,
    child: Dialog.fullscreen(
      key: const Key('public-demo-decline-notice'),
      backgroundColor: const Color(0xFFFFF8EE),
      child: SafeArea(
        child: PublicDemoDeclineNoticeView(
          engineerId: engineerId,
          engineerName: engineerName,
          declined: declined,
          trustDropped: trustDropped,
          onClose: () => Navigator.of(dialogContext).pop(),
        ),
      ),
    ),
  ),
);

class PublicDemoDeclineNoticeView extends StatelessWidget {
  const PublicDemoDeclineNoticeView({
    super.key,
    required this.engineerId,
    required this.engineerName,
    required this.declined,
    required this.trustDropped,
    required this.onClose,
  });

  final String engineerId;
  final String engineerName;
  final List<PublicDemoOfferSummary> declined;
  final bool trustDropped;
  final VoidCallback onClose;

  static const int maxShown = 4;

  @override
  Widget build(BuildContext context) {
    final shown = declined.take(maxShown).toList();
    final more = declined.length - shown.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF455A64),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              children: [
                Icon(Icons.phone_forwarded, color: Colors.white),
                SizedBox(width: 8),
                Text(
                  '断りの連絡',
                  key: Key('public-demo-decline-notice-title'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Column(
              children: [
                for (final offer in shown)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _DeclineRow(offer: offer),
                    ),
                  ),
                if (more > 0)
                  Text(
                    'ほか$more件にも連絡',
                    style: const TextStyle(color: Colors.black54),
                  ),
              ],
            ),
          ),
          if (trustDropped)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                '続けて断ったので、この客先の信頼度が下がり、信頼の段階が1つ下がった',
                key: Key('public-demo-decline-notice-trust-drop'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: PublicDemoFrameColors.danger,
                ),
              ),
            ),
          const Text(
            '断ると、その客先の次の面談が少し通りにくくなる',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: FilledButton(
              key: const Key('public-demo-decline-notice-close'),
              onPressed: onClose,
              child: const Text(
                '閉じる',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeclineRow extends StatelessWidget {
  const _DeclineRow({required this.offer});

  final PublicDemoOfferSummary offer;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('public-demo-decline-row-${offer.projectId}'),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black12),
      ),
      child: Row(
        children: [
          PublicDemoFace(
            personId: offer.clientId,
            size: 52,
            mouth: PublicDemoMouth.flat,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${offer.clientName}の担当',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F2FD),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '今回は辞退させてください',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
