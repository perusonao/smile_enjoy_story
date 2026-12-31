import 'package:flutter/material.dart';

import 'public_demo_decision_groups.dart';
import 'public_demo_decisions.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_guide.dart';
import 'public_demo_home_view.dart';

/// 判断のイベント画面（Owner決定 2026-12-20）: 判断をホームに一覧で積まず、
/// 「判断N件」から1件ずつカードで出して、選んだら次の1件へ進む.
///
/// 順番は期限つき契約更新 → 必須 → 重要 → 任意の重要度順。後回しできる判断は
/// 「あとで」で次へ送れる。判断が積み上がったときは、同じ区分の判断を1件の
/// カードに束ね（[publicDemoDecisionGroups]）、「一覧」から直接選ぶか、
/// 「まとめて今月見送る」で整理できる。強制イベントと期限つき契約更新は月を
/// 進める前に処理する既存仕様を維持する.
///
/// ボタンの位置と意味（2026-12-21 固定）: 上から
/// ①「決める」（必ず先頭・塗りつぶし）、
/// ②「あとで」（必ず2番目。必須の判断では「先にほかを見る」）、
/// ③「まとめて…」（まとめて処理できる束のときだけ・件数つき）。
/// 先頭の判断の種類が変わっても、同じ位置のボタンの意味は変わらない.
enum PublicDemoQueueAnswer {
  decide,
  later,

  /// ③ 期限の契約更新をまとめて同条件で更新する.
  batchRenew,
  pickFromList,

  /// ③ 束の中身をまとめて今月見送る.
  batchDismiss,

  /// ③ 同じ区分の継続の確認を、まとめて客先に確かめる.
  batchConfirm,
}

/// 判断キューでの優先度区分（上が先に出る）.
enum PublicDemoDecisionTier {
  /// 今月末で期限の契約更新.
  deadline('今月末で期限'),

  /// 月を進める前に必ず決める強制判断.
  required('必須'),

  /// 経営・稼働に影響が大きい重要判断.
  important('重要'),

  /// 今月見送っても進められる任意判断.
  optional('任意・見送り可');

  const PublicDemoDecisionTier(this.label);
  final String label;
}

/// 期限のある判断（今月末で期限の契約更新）。キューの先頭に出す.
bool publicDemoIsDeadlineDecision(PublicDemoPendingDecision d) =>
    d.kind == PublicDemoDecisionKind.renewal;

/// 判断の優先度区分を返す.
PublicDemoDecisionTier publicDemoDecisionTierOf(PublicDemoPendingDecision d) {
  if (publicDemoIsDeadlineDecision(d)) return PublicDemoDecisionTier.deadline;
  if (d.mustDecide) return PublicDemoDecisionTier.required;
  if (PublicDemoMonthMission.optionalKinds.contains(d.kind) ||
      d.kind == PublicDemoDecisionKind.episode ||
      d.kind == PublicDemoDecisionKind.life ||
      d.kind == PublicDemoDecisionKind.returnDayActivity ||
      d.kind == PublicDemoDecisionKind.founderFollowUp) {
    return PublicDemoDecisionTier.optional;
  }
  return PublicDemoDecisionTier.important;
}

/// 必須・期限つき（優先的に見るべき）判断か.
bool publicDemoIsUrgentDecision(PublicDemoPendingDecision d) {
  final tier = publicDemoDecisionTierOf(d);
  return tier == PublicDemoDecisionTier.deadline ||
      tier == PublicDemoDecisionTier.required;
}

/// 期限つき契約更新 → 必須 → 先頭 [head] → 重要 → 任意（各区分内は importance 昇順）
/// の順で、見送った [deferred] を除いた処理順を返す.
/// [mustOnly] なら月を進める前に必要な判断だけ.
List<PublicDemoPendingDecision> publicDemoDecisionQueue(
  List<PublicDemoPendingDecision> listed, {
  PublicDemoPendingDecision? head,
  Set<String> deferred = const {},
  bool mustOnly = false,
}) {
  final filtered = [
    for (final d in listed)
      if (!deferred.contains(d.id) && (!mustOnly || d.mustDecide)) d,
  ];
  int compare(PublicDemoPendingDecision a, PublicDemoPendingDecision b) {
    final ta = publicDemoDecisionTierOf(a);
    final tb = publicDemoDecisionTierOf(b);
    if (ta != tb) return ta.index.compareTo(tb.index);
    // 重要区分の中でホーム先頭 [head] があれば先頭に置く.
    if (head != null) {
      if (a.id == head.id && b.id != head.id) return -1;
      if (b.id == head.id && a.id != head.id) return 1;
    }
    return a.importance.compareTo(b.importance);
  }

  return [...filtered]..sort(compare);
}

abstract final class PublicDemoDecisionEventMetrics {
  static const double maxWidth = 340;
}

/// 判断を1件ずつ（束は1件として）出すカード。閉じる（外を押す・×）と null
/// （キューを抜ける）.
Future<PublicDemoQueueAnswer?> showPublicDemoDecisionEventCard(
  BuildContext context, {
  required PublicDemoDecisionGroup group,
  required int position,
  required int total,
  int? remainingCards,
  int? remainingDecisions,
  bool canDefer = true,
  bool canPickFromList = false,
}) => showDialog<PublicDemoQueueAnswer>(
  context: context,
  builder: (dialogContext) => PublicDemoDecisionEventCard(
    group: group,
    position: position,
    total: total,
    remainingCards: remainingCards,
    remainingDecisions: remainingDecisions,
    canDefer: canDefer,
    canPickFromList: canPickFromList,
  ),
);

class PublicDemoDecisionEventCard extends StatelessWidget {
  const PublicDemoDecisionEventCard({
    super.key,
    required this.group,
    required this.position,
    required this.total,
    this.remainingCards,
    this.remainingDecisions,
    this.canDefer = true,
    this.canPickFromList = false,
  });

  /// このカードが表す判断（1件だけか、同じ区分の束）.
  final PublicDemoDecisionGroup group;

  /// 一覧から直接選ぶボタンを出すか（残り2件以上・通常キュー時）.
  final bool canPickFromList;

  final int position;
  final int total;

  /// このカードを含む、残りのカードの枚数と判断の件数（束は中身の数）.
  final int? remainingCards;
  final int? remainingDecisions;

  /// 「枚」と「件」の意味を1行で示す.
  String get countMeaning =>
      'このカードは判断${group.count}件'
      '${remainingCards == null || remainingDecisions == null ? '' : '。残りは$remainingCards枚で判断$remainingDecisions件'}';

  /// 「あとで」を出すか。月を進める前の確認（必須の判断だけ）では出さない.
  /// 判断そのものが必須（[PublicDemoPendingDecision.mustDecide]）のときは「あとで」
  /// ではなく「先にほかを見る（決めるのは月末まで）」と、見送れないことが分かる
  /// 文言にする.
  final bool canDefer;

  Color _tierColor(PublicDemoDecisionTier tier, ColorScheme scheme) =>
      switch (tier) {
        PublicDemoDecisionTier.required => PublicDemoFrameColors.danger,
        PublicDemoDecisionTier.deadline => const Color(0xFFEF6C00),
        PublicDemoDecisionTier.important => scheme.primary,
        PublicDemoDecisionTier.optional => Colors.black54,
      };

  /// ③ まとめて処理するボタン（なければ null）. 状態を変えるのは契約更新だけで、
  /// 押すと確認を1回挟む。ほかは今月の見送りで、判断そのものは変わらない.
  Widget? _batchButton(BuildContext context) {
    if (!canDefer) return null;
    if (group.isRenewalBundle) {
      return OutlinedButton(
        key: const Key('public-demo-queue-batch-renew'),
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: Text(
                group.members.any((d) => d.ratePriceChanges)
                    ? 'まとめて更新'
                    : '同条件でまとめて更新',
              ),
              content: Text(
                [
                  '期限の契約更新${group.count}件の更新を申し込みます。単価の交渉はしません。',
                  for (final d in group.members)
                    if (d.rateLine case final line?) '${d.title}：$line',
                ].join('\n'),
              ),
              actions: [
                TextButton(
                  key: const Key('public-demo-queue-batch-renew-cancel'),
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('やめる'),
                ),
                FilledButton(
                  key: const Key('public-demo-queue-batch-renew-ok'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('更新する'),
                ),
              ],
            ),
          );
          if (ok == true && context.mounted) {
            Navigator.of(context).pop(PublicDemoQueueAnswer.batchRenew);
          }
        },
        child: Text(
          group.members.any((d) => d.ratePriceChanges)
              ? 'まとめて更新（${group.count}件）'
              : 'まとめて同条件で更新（${group.count}件）',
          style: const TextStyle(fontSize: 14),
        ),
      );
    }
    if (group.canConfirmAll) {
      return OutlinedButton(
        key: const Key('public-demo-queue-batch-confirm'),
        onPressed: () =>
            Navigator.of(context).pop(PublicDemoQueueAnswer.batchConfirm),
        child: Text(
          'まとめて確かめる（${group.count}件）',
          style: const TextStyle(fontSize: 14),
        ),
      );
    }
    if (group.canDismissAll) {
      return OutlinedButton(
        key: const Key('public-demo-queue-batch-dismiss'),
        onPressed: () =>
            Navigator.of(context).pop(PublicDemoQueueAnswer.batchDismiss),
        child: Text(
          'まとめて今月は見送る（${group.count}件）',
          style: const TextStyle(fontSize: 14),
        ),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final decision = group.focus;
    final must = group.hasMust;
    final tier = group.tier;
    final tierColor = _tierColor(tier, scheme);
    final batch = _batchButton(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: PublicDemoDecisionEventMetrics.maxWidth,
        ),
        // テストと読み上げのために、束の中身の id を1つのキーに持たせる.
        child: KeyedSubtree(
          key: Key(
            'public-demo-queue-members:${group.members.map((d) => d.id).join(',')}',
          ),
          child: KeyedSubtree(
            key: Key(
              'public-demo-queue-titles:${group.members.map((d) => d.title).join('|')}',
            ),
            child: Padding(
              key: Key('public-demo-queue-card-${decision.id}'),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '$position/$total枚目',
                        key: const Key('public-demo-queue-progress'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        key: const Key('public-demo-queue-tier'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tierColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tier.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: tierColor,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (canPickFromList)
                        TextButton(
                          key: const Key('public-demo-queue-open-list'),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => Navigator.of(
                            context,
                          ).pop(PublicDemoQueueAnswer.pickFromList),
                          child: const Text(
                            '一覧',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      IconButton(
                        key: const Key('public-demo-queue-close'),
                        tooltip: '閉じる',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: total <= 0 ? 0 : (position - 1) / total,
                      minHeight: 6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    countMeaning,
                    key: const Key('public-demo-queue-count-meaning'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: decision.personId != null && group.isSingle
                        ? PublicDemoFace(personId: decision.personId!, size: 68)
                        : Icon(
                            PublicDemoNextActionData.iconFor(decision.kind),
                            size: 52,
                            color: scheme.primary,
                          ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    group.title,
                    key: const Key('public-demo-queue-title'),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    group.detail,
                    key: const Key('public-demo-queue-detail'),
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                  if (!group.isSingle && !group.isRenewalBundle) ...[
                    const SizedBox(height: 4),
                    Text(
                      '最初に開く：${decision.title}',
                      key: const Key('public-demo-queue-first'),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                  if (must) ...[
                    const SizedBox(height: 8),
                    const Text(
                      '必須：月を進める前に必ず決めます（見送れません）',
                      key: Key('public-demo-queue-must'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PublicDemoFrameColors.danger,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // ① 決める（いつも先頭）.
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      key: const Key('public-demo-queue-decide'),
                      onPressed: () => Navigator.of(
                        context,
                      ).pop(PublicDemoQueueAnswer.decide),
                      child: Text(
                        group.buttonLabel,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  // ② あとで（いつも2番目）. 必須の判断に「あとで」を並べると矛盾して
                  // 見えた（2026-12-20 公開版通し検証）。必須では「あとで」とは書かず、
                  // 順番を入れ替えるだけであること（月を進める前には必ず決める）を
                  // 文言で示す.
                  if (canDefer) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        key: const Key('public-demo-queue-later'),
                        onPressed: () => Navigator.of(
                          context,
                        ).pop(PublicDemoQueueAnswer.later),
                        child: Text(
                          must ? '先にほかを見る（決めるのは月末まで）' : 'あとで',
                          style: const TextStyle(fontSize: 15),
                        ),
                      ),
                    ),
                  ],
                  // ③ まとめて処理（できる束のときだけ。件数を必ず書く）.
                  if (batch != null) ...[
                    const SizedBox(height: 8),
                    SizedBox(height: 44, child: batch),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
