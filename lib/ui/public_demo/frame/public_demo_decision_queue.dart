import 'package:flutter/material.dart';

import 'public_demo_decisions.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_home_view.dart';

/// 判断のイベント画面（Owner決定 2026-12-20）: 判断をホームに一覧で積まず、
/// 「判断がN件あります」から1件ずつカードで出して、選んだら次の1件へ進む.
///
/// 順番はホームのカード・ガイドの吹き出しと同じ1件が先頭。後回しできる判断は
/// 「あとで」で次へ送れる。どちらかを必ず選ぶ判断（融資・オファー選択など）と
/// 月末までに必要な判断は、月を進める前に残っていればこのカードで1件ずつ
/// 処理する（そのときは「あとで」を出さない）.
enum PublicDemoQueueAnswer { decide, later, batchRenew }

/// 期限のある判断（今月末で期限の契約更新）。キューの先頭に出す.
bool publicDemoIsDeadlineDecision(PublicDemoPendingDecision d) =>
    d.kind == PublicDemoDecisionKind.renewal;

/// 先頭 [head] を最初にして、見送った [deferred] を除いた処理順.
/// [mustOnly] なら月を進める前に必要な判断だけ.
List<PublicDemoPendingDecision> publicDemoDecisionQueue(
  List<PublicDemoPendingDecision> listed, {
  PublicDemoPendingDecision? head,
  Set<String> deferred = const {},
  bool mustOnly = false,
}) {
  // 2026-12-20: 期限のある判断（契約更新）を先頭に、次にホームの先頭の1件、
  // 残りは一覧の順. 契約更新が一覧に埋もれないようにする.
  final deadline = [
    for (final d in listed)
      if (publicDemoIsDeadlineDecision(d)) d,
  ];
  final ordered = [
    ...deadline,
    if (head != null &&
        !publicDemoIsDeadlineDecision(head) &&
        listed.any((d) => d.id == head.id))
      head,
    for (final d in listed)
      if (!publicDemoIsDeadlineDecision(d) && d.id != head?.id) d,
  ];
  return [
    for (final d in ordered)
      if (!deferred.contains(d.id) && (!mustOnly || d.mustDecide)) d,
  ];
}

abstract final class PublicDemoDecisionEventMetrics {
  static const double maxWidth = 340;
}

/// 判断を1件ずつ出すカード。閉じる（外を押す・×）と null（キューを抜ける）.
Future<PublicDemoQueueAnswer?> showPublicDemoDecisionEventCard(
  BuildContext context, {
  required PublicDemoPendingDecision decision,
  required int position,
  required int total,
  bool canDefer = true,
  int renewalCount = 0,
}) => showDialog<PublicDemoQueueAnswer>(
  context: context,
  builder: (dialogContext) => PublicDemoDecisionEventCard(
    decision: decision,
    position: position,
    total: total,
    canDefer: canDefer,
    renewalCount: renewalCount,
  ),
);

class PublicDemoDecisionEventCard extends StatelessWidget {
  const PublicDemoDecisionEventCard({
    super.key,
    required this.decision,
    required this.position,
    required this.total,
    this.canDefer = true,
    this.renewalCount = 0,
  });

  /// 期限の契約更新が何件残っているか（2件以上なら、まとめて同条件で更新できる）.
  final int renewalCount;

  final PublicDemoPendingDecision decision;
  final int position;
  final int total;

  /// 「あとで」を出すか。月を進める前の確認（必須の判断だけ）では出さない.
  /// 判断そのものが必須（[PublicDemoPendingDecision.mustDecide]）のときは「あとで」
  /// ではなく「先にほかを見る（決めるのは月末まで）」と、見送れないことが分かる
  /// 文言にする.
  final bool canDefer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final must = decision.mustDecide;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: PublicDemoDecisionEventMetrics.maxWidth,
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
                    '$position/$total件目',
                    key: const Key('public-demo-queue-progress'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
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
              const SizedBox(height: 14),
              Center(
                child: decision.personId != null
                    ? PublicDemoFace(personId: decision.personId!, size: 72)
                    : Icon(
                        PublicDemoNextActionData.iconFor(decision.kind),
                        size: 56,
                        color: scheme.primary,
                      ),
              ),
              const SizedBox(height: 10),
              Text(
                decision.title,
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
                decision.detail,
                textAlign: TextAlign.center,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14),
              ),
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
              const SizedBox(height: 14),
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const Key('public-demo-queue-decide'),
                  onPressed: () =>
                      Navigator.of(context).pop(PublicDemoQueueAnswer.decide),
                  child: Text(
                    decision.buttonLabel,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              if (decision.kind == PublicDemoDecisionKind.renewal &&
                  renewalCount >= 2) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    key: const Key('public-demo-queue-batch-renew'),
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(PublicDemoQueueAnswer.batchRenew),
                    child: Text(
                      'まとめて同条件で更新（$renewalCount件）',
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                ),
              ],
              // 必須の判断に「あとで」を並べると矛盾して見えた（2026-12-20 公開版
              // 通し検証）。必須では「あとで」とは書かず、順番を入れ替えるだけで
              // あること（月を進める前には必ず決める）を文言で示す.
              if (canDefer) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    key: const Key('public-demo-queue-later'),
                    onPressed: () =>
                        Navigator.of(context).pop(PublicDemoQueueAnswer.later),
                    child: Text(
                      must ? '先にほかを見る（決めるのは月末まで）' : 'あとで',
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
