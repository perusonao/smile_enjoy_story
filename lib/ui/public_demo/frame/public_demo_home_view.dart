import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_random_event.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../../game/public_demo/public_demo_client_persona.dart';
import '../../../game/public_demo/public_demo_matching_fit.dart';
import 'public_demo_decisions.dart';
import 'public_demo_face.dart';
import 'public_demo_random_event_decisions.dart';
import 'public_demo_sales_decisions.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_portraits.dart';

/// 第3.5段階（モックv2の遷移・v3の見た目）: ホーム＝「次にやること」1件を
/// 大きく＋山場（アイコン＋題名）＋今月の見込み（大きな数字3つ＋棒1本）＋
/// 月を進めるボタン.
class PublicDemoHomeMetrics {
  const PublicDemoHomeMetrics._();

  static const double nextActionMaxHeight = 236;
  static const double highlightMaxHeight = 52;
  static const double outlookMaxHeight = 150;
  static const double decisionRowMaxHeight = 44;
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
    this.event,
    this.bad = false,
    this.stake,
    this.eventsStartMonth,
    this.story,
  });

  /// ART-25: 山場の月なら、その山場（場面の絵を小さく出す）.
  final PublicDemoStoryEventKind? story;

  /// 再設計 第4段階: ランダムイベントの月はその出来事を出す.
  final PublicDemoRandomEventKind? event;

  /// 公開版4〜9月検証: まだ決めていない出来事の大きな数字（「単価−3万円」）.
  /// 賞与など別の判断が「次にやること」の月でも見落とさないよう2行目に出す.
  final String? stake;

  /// 公開版4〜9月検証: 出来事がまだ始まっていない月（4〜6月）に出す
  /// 「出来事は7月から」の月. 出来事は7月から月1件（仕様）.
  final int? eventsStartMonth;

  /// 悪い出来事（赤）か良い出来事（緑）か.
  final bool bad;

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

  /// 出来事の始まる月（まだ始まっていない月だけ。始まったあとは null）.
  static int? _eventsStartMonth(int month) {
    if (!PublicDemoRandomEvent.enabled) return null;
    final first = PublicDemoRandomEvent.eventMonths.reduce(
      (a, b) => a < b ? a : b,
    );
    return month < first ? first : null;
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
    final counts = PublicDemoRosterCounts.of(aggregate);
    if (story != null) {
      final decision = pending.where((d) => d.storyKind == story).firstOrNull;
      final choice = aggregate.management.storyChoiceFor(story.key);
      final option = choice == null
          ? null
          : PublicDemoStoryEvent.optionFor(story, choice);
      return PublicDemoHighlight(
        eventsStartMonth: _eventsStartMonth(month),
        eyebrow: '${publicDemoMonthLabel(month)}の山場',
        title: story.title,
        story: story,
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
    final event = aggregate.currentRandomEvent;
    if (event != null) {
      final decision = pending
          .where((d) => d.kind == PublicDemoDecisionKind.randomEvent)
          .firstOrNull;
      return PublicDemoHighlight(
        eyebrow: PublicDemoRandomEventDecisions.eyebrowOf(aggregate),
        title: event.kind.title,
        body:
            decision?.detail ??
            PublicDemoRandomEventDecisions.situationOf(aggregate, event),
        decision: decision,
        resolvedLine: decision != null
            ? null
            : PublicDemoRandomEventDecisions.resolvedLineOf(aggregate) ??
                  '今回は何もしなかった',
        event: event.kind,
        bad: event.kind.isBad,
        stake: decision == null
            ? null
            : PublicDemoRandomEventDecisions.headlineOf(event),
      );
    }
    final next = nextKind(aggregate);
    final nextLine = next == null
        ? '今期の山場はすべて終わりました。'
        : '次の山場は${publicDemoMonthLabel(next.month)}の「${_nextTitle(next)}」。';
    return PublicDemoHighlight(
      eventsStartMonth: _eventsStartMonth(month),
      eyebrow: '${publicDemoMonthLabel(month)}の動き',
      title: counts.headline,
      body: counts.waiting == 0
          ? '稼ぐ力は月${publicDemoManYen(display.earningPower)}。$nextLine'
          : '待機中は給与だけが出ていきます。営業で案件に入れましょう。$nextLine',
    );
  }
}

/// プレイ検証の指摘3: 人数の数え方を1か所にまとめる。稼働＝今月売上が立つ人、
/// 受注済み＝受注が決まり稼働を待つ人（待機に数えない）、待機＝それ以外の
/// 技術者。営業担当は案件に出ないので、どれにも数えない.
class PublicDemoRosterCounts {
  const PublicDemoRosterCounts({
    required this.working,
    required this.pending,
    required this.waiting,
    required this.salesRep,
  });

  final int working;
  final int pending;
  final int waiting;
  final bool salesRep;

  static PublicDemoRosterCounts of(PublicDemoAggregate aggregate) {
    var working = 0, pending = 0, waiting = 0;
    for (final engineer in aggregate.workflow.engineers) {
      if (!aggregate.satisfactionByEngineerId.containsKey(engineer.id)) {
        continue;
      }
      if (PublicDemoFrameDisplay.isWorking(aggregate, engineer.id)) {
        working++;
      } else if (PublicDemoFrameDisplay.isPending(aggregate, engineer.id)) {
        pending++;
      } else {
        waiting++;
      }
    }
    return PublicDemoRosterCounts(
      working: working,
      pending: pending,
      waiting: waiting,
      salesRep: aggregate.management.salesRepActiveIn(aggregate.state.month),
    );
  }

  /// 「待機1人・受注済み1人」/「全員が稼働しています」.
  String get headline {
    if (waiting == 0 && pending == 0) return '全員が稼働しています';
    return [
      if (waiting > 0) '待機$waiting人',
      if (pending > 0) '参画決定$pending人',
    ].join('・');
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
    final listed = [
      for (final d in pending)
        if (d.listed) d,
    ];
    if (listed.isNotEmpty) {
      final first = listed.first;
      final title = first.title.startsWith('次：')
          ? first.title.substring('次：'.length)
          : first.title;
      lines.add('次は「$title」です。');
      if (state.salesRemaining > 0) {
        lines.add('今月の行動はあと${state.salesRemaining}回です。');
      }
    } else if (state.salesRemaining > 0) {
      lines.add('今月できることは済みました。月を進めて大丈夫です。');
    } else {
      lines.add('今月の行動は使い切りました。月を進めて大丈夫です。');
    }
    if (story != null && pending.any((d) => d.storyKind == story)) {
      lines.add('今月は「${story.title}」の月です。');
    }
    // 再設計 第4段階: ランダムイベントと評判.
    final event = aggregate.currentRandomEvent;
    if (event != null &&
        pending.any((d) => d.kind == PublicDemoDecisionKind.randomEvent)) {
      lines.add(
        '今月は「${event.kind.title}」が起きています。何もしないと月末に${PublicDemoRandomEvent.ifDeclinedFor(event.kind)}。',
      );
    }
    // 公開版4〜9月検証: 出来事は7月から月1件（仕様）. 始まる前の月に予告する.
    if (PublicDemoHighlight._eventsStartMonth(state.month) case final first?) {
      lines.add('${publicDemoMonthLabel(first)}からは毎月1件、急な出来事が起きます。');
    }
    if (PublicDemoRandomEventDecisions.reputationLabel(aggregate)
        case final reputation?) {
      lines.add(
        '$reputation。退職や不満が続くと下がり、応募が減って希望給与が上がります。'
        '上の「評判」を押すと詳しく読めます。',
      );
    }
    // 予告.
    final next = PublicDemoHighlight.nextKind(aggregate);
    if (next != null && next.month == state.month + 1) {
      lines.add(
        '来月は「${PublicDemoHighlight._nextTitle(next)}」があります。行動を残しておくと安心です。',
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
        .where((f) => f.state == PublicDemoFaceState.waiting)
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
    final counts = PublicDemoRosterCounts.of(aggregate);
    if (counts.pending > 0) {
      lines.add('参画が決まった${counts.pending}人は来月から稼働します。待機には数えません。');
    }
    if (counts.salesRep) {
      lines.add('営業担当は案件に出ないので、稼働・待機の人数に入りません。');
    }
    lines.add('稼ぐ力は「単価−人件費」の合計です。企業価値はこれの6か月分が中心です。');
    return lines;
  }
}

/// 客先ごとの色（帯・色ブロック）.
class PublicDemoClientColors {
  const PublicDemoClientColors._();

  static const List<Color> palette = [
    Color(0xFF1E88E5),
    Color(0xFF8E24AA),
    Color(0xFF00897B),
    Color(0xFFF4511E),
    Color(0xFF3949AB),
    Color(0xFF6D4C41),
    Color(0xFFC0CA33),
    Color(0xFFD81B60),
  ];

  static Color of(String clientId) {
    var hash = 0;
    for (final unit in clientId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return palette[hash % palette.length];
  }
}

/// 「次にやること」に出す中身.
class PublicDemoNextActionData {
  const PublicDemoNextActionData({
    required this.decision,
    required this.icon,
    this.personId,
    this.mouth = PublicDemoMouth.smile,
    this.ring = PublicDemoFaceRing.waiting,
    this.projectTitle,
    this.rateBand,
    this.clientName,
    this.contactName,
    this.clientColor,
    this.fitSymbol,
    this.eventBad,
    this.clientId,
  });

  /// ART-25: 客先の担当者の顔（絵）を引く鍵.
  final String? clientId;

  /// 再設計 第4段階: ランダムイベントなら、悪い出来事か（true＝赤・false＝緑）.
  final bool? eventBad;

  final PublicDemoPendingDecision decision;
  final IconData icon;
  final String? personId;
  final PublicDemoMouth mouth;
  final PublicDemoFaceRing ring;
  final String? projectTitle;
  final String? rateBand;

  /// 客先の会社名（「客先」ラベルを添えて出す）.
  final String? clientName;

  /// 客先の担当者（「担当」ラベルを添えて出す）.
  final String? contactName;
  final Color? clientColor;

  /// オススメ案件の相性（◎○△）. 人と案件がそろうときだけ.
  final String? fitSymbol;

  static IconData iconFor(PublicDemoDecisionKind kind) => switch (kind) {
    PublicDemoDecisionKind.story => Icons.flag,
    PublicDemoDecisionKind.randomEvent => Icons.bolt,
    PublicDemoDecisionKind.departureWarning => Icons.sentiment_dissatisfied,
    PublicDemoDecisionKind.renewal => Icons.autorenew,
    PublicDemoDecisionKind.teamProposal => Icons.groups,
    PublicDemoDecisionKind.recruit => Icons.campaign,
    PublicDemoDecisionKind.summerBonus => Icons.card_giftcard,
    PublicDemoDecisionKind.salesRep => Icons.badge,
    PublicDemoDecisionKind.continuation => Icons.event_repeat,
    PublicDemoDecisionKind.trainIdle => Icons.school,
    _ => Icons.work,
  };

  static PublicDemoNextActionData of(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final project = decision.projectId == null
        ? null
        : PublicDemoSalesDecisions.projectById(aggregate, decision.projectId!);
    final personId = decision.personId;
    final faces = PublicDemoFrameDisplay.facesOf(aggregate);
    final face = faces.where((f) => f.engineerId == personId).firstOrNull;
    final persona = project == null
        ? null
        : PublicDemoClientPersona.forClientId(project.client.id);
    return PublicDemoNextActionData(
      decision: decision,
      eventBad: decision.kind == PublicDemoDecisionKind.randomEvent
          ? aggregate.currentRandomEvent?.kind.isBad
          : null,
      icon: iconFor(decision.kind),
      personId: personId,
      mouth: face?.mood.mouth ?? PublicDemoMouth.smile,
      ring: face?.ring ?? PublicDemoFaceRing.waiting,
      projectTitle: project?.title,
      rateBand: project == null
          ? null
          : PublicDemoProjectBands.rateBandFor(project.monthlyRate),
      clientName: project?.clientName,
      contactName: persona?.contactName,
      clientId: persona?.clientId,
      clientColor: project == null
          ? null
          : PublicDemoClientColors.of(project.client.id),
      fitSymbol: switch ((project, personId)) {
        (final project?, final id?) => switch (aggregate.state.runtimeForOrNull(
          id,
        )) {
          final runtime? => switch (PublicDemoEngineerProjectFit.compute(
            runtime: runtime,
            project: project.project,
          ).prospect) {
            PublicDemoMatchingProspect.high => '◎',
            PublicDemoMatchingProspect.medium => '○',
            PublicDemoMatchingProspect.low => '△',
          },
          null => null,
        },
        _ => null,
      },
    );
  }
}

/// 今月の見込み（売上・人件費・来月末現金）.
class PublicDemoOutlook {
  const PublicDemoOutlook({
    required this.revenue,
    required this.laborCost,
    required this.nextMonthEndCash,
  });

  final int revenue;
  final int laborCost;
  final int nextMonthEndCash;

  static PublicDemoOutlook of(PublicDemoAggregate aggregate) {
    final display = PublicDemoFrameDisplay.of(aggregate);
    final revenue = aggregate.billingRates.fold<int>(0, (a, b) => a + b);
    // 人件費＝社員全員の月の人件費（待機中の人も含む）.
    final laborCost = [
      for (final id in aggregate.satisfactionByEngineerId.keys)
        PublicDemoFrameDisplay.laborCostOf(aggregate, id),
    ].fold<int>(0, (a, b) => a + b);
    return PublicDemoOutlook(
      revenue: revenue,
      laborCost: laborCost,
      nextMonthEndCash: display.nextMonthEndCash ?? display.cash,
    );
  }
}

/// 「次にやること」: 大きな顔 ➜ 案件の色ブロック（題名＋大きな単価）＋理由1行＋
/// 大きなボタン1つ.
class PublicDemoNextActionCard extends StatelessWidget {
  const PublicDemoNextActionCard({
    super.key,
    required this.data,
    required this.onPressed,
  });

  final PublicDemoNextActionData data;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final decision = data.decision;
    Widget lead = data.personId != null
        ? PublicDemoFace(
            key: Key('public-demo-next-action-face-${data.personId}'),
            personId: data.personId!,
            mouth: data.mouth,
            ring: data.ring,
            // 顔＋満足度の帯で、以前の顔（64）と同じ高さに収める.
            size: 60,
            showMoodBand: true,
          )
        : Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: PublicDemoNextActionCard.orange,
            ),
            child: Icon(data.icon, color: Colors.white, size: 34),
          );
    // ART-25: 山場が「次にやること」の月は、旗の丸の代わりに場面の絵（同じ大きさ）.
    if (data.personId == null && decision.storyKind != null) {
      final scene = PublicDemoPortraits.sceneFor(decision.storyKind!);
      if (scene != null) {
        final fallback = lead;
        lead = Container(
          key: const Key('public-demo-next-action-scene'),
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: PublicDemoNextActionCard.orange,
          ),
          child: ClipOval(
            child: Image.asset(
              scene,
              fit: BoxFit.cover,
              cacheWidth: 180,
              errorBuilder: (_, _, _) => fallback,
            ),
          ),
        );
      }
    }
    final block = data.projectTitle != null
        ? Container(
            key: const Key('public-demo-next-action-project'),
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            decoration: BoxDecoration(
              color: data.clientColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        data.projectTitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          data.rateBand!,
                          style: const TextStyle(
                            fontSize: 24,
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                      ),
                      // 客先名を省略しない（長いときは縮める）.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          [
                            if (data.clientName != null)
                              '客先 ${data.clientName}',
                            if (data.contactName != null)
                              '担当 ${data.contactName}',
                          ].join('・'),
                          key: const Key('public-demo-next-action-client'),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (data.clientId != null &&
                    PublicDemoPortraits.forPersonId(data.clientId!) != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: PublicDemoFace(
                      key: Key(
                        'public-demo-next-action-contact-face-${data.clientId}',
                      ),
                      personId: data.clientId!,
                      ringColor: Colors.white,
                      size: 40,
                      semanticLabel: data.contactName,
                    ),
                  ),
              ],
            ),
          )
        : Container(
            key: data.eventBad == null
                ? null
                : const Key('public-demo-next-action-event'),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: switch (data.eventBad) {
                true => const Color(0xFFFFEBEE),
                false => const Color(0xFFE8F5E9),
                null => const Color(0xFFFFF3E0),
              },
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  data.icon,
                  color: switch (data.eventBad) {
                    true => PublicDemoFacePalette.danger,
                    false => PublicDemoFacePalette.working,
                    null => PublicDemoNextActionCard.orange,
                  },
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      decision.costLabel,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: data.eventBad == null ? 20 : 24,
                        fontWeight: FontWeight.w800,
                        color: switch (data.eventBad) {
                          true => PublicDemoFacePalette.danger,
                          false => PublicDemoFacePalette.working,
                          null => null,
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoHomeMetrics.nextActionMaxHeight,
        ),
      ),
      // プレイ検証の指摘4: the whole card answers a tap, not only the button.
      child: Material(
        key: const Key('public-demo-next-action'),
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(
            color: PublicDemoNextActionCard.orange,
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        // A plain GestureDetector kept out of semantics: an InkWell here
        // merged every text of the card into one semantics node, so the
        // browser E2E could no longer find the title by its exact text. The
        // button inside still offers the same action to assistive tech.
        child: GestureDetector(
          key: const Key('public-demo-next-action-card-tap'),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text(
                      '次にやること',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: PublicDemoNextActionCard.orange,
                      ),
                    ),
                    // Owner実プレイ指摘: オススメの案件であることと理由（相性）.
                    if (data.projectTitle != null &&
                        data.fitSymbol != null) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                key: const Key(
                                  'public-demo-next-action-recommended',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: PublicDemoNextActionCard.orange,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'オススメ',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '相性${data.fitSymbol}・待機を減らせる',
                                key: const Key('public-demo-next-action-fit'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: PublicDemoNextActionCard.orange,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    lead,
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(
                        Icons.arrow_forward,
                        color: PublicDemoNextActionCard.orange,
                        size: 26,
                      ),
                    ),
                    Expanded(child: block),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  decision.title,
                  key: const Key('public-demo-next-action-title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  decision.detail,
                  key: const Key('public-demo-next-action-reason'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    key: const Key('public-demo-next-action-button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: PublicDemoNextActionCard.orange,
                    ),
                    onPressed: onPressed,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        decision.buttonLabel,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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

  static const Color orange = Color(0xFFEF6C00);
}

/// 山場: アイコン＋題名の1行.
class PublicDemoHighlightRow extends StatelessWidget {
  const PublicDemoHighlightRow({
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
    final isEvent = highlight.event != null;
    // 公開版4〜9月検証: 決め終えた山場・出来事には「済」を付ける（行は1行の
    // まま。2行にすると下の「みんなの様子」が入らない月がある）. 決める前の
    // 出来事だけ、放っておくと／対応すればどうなるかを2行目に出す.
    final done = !peak && highlight.resolvedLine != null;
    final sceneAsset = highlight.story == null
        ? null
        : PublicDemoPortraits.sceneFor(highlight.story!);
    final sub = peak && isEvent && highlight.stake != null
        ? '${highlight.bad ? '放っておくと' : '対応すれば'} ${highlight.stake}　対応を決める'
        : null;
    // 再設計 第4段階: 悪い出来事は赤、良い出来事は緑。山場は橙.
    final accent = !isEvent
        ? const Color(0xFFE8A33D)
        : highlight.bad
        ? PublicDemoFacePalette.danger
        : PublicDemoFacePalette.working;
    final background = !peak
        ? scheme.surfaceContainerLow
        : !isEvent
        ? const Color(0xFFFFF4E0)
        : highlight.bad
        ? const Color(0xFFFFEBEE)
        : const Color(0xFFE8F5E9);
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: publicDemoScaledMaxHeight(
          context,
          PublicDemoHomeMetrics.highlightMaxHeight,
        ),
      ),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const Key('public-demo-highlight-card'),
          borderRadius: BorderRadius.circular(12),
          onTap: onDecide,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                if (highlight.story != null && sceneAsset != null)
                  ClipRRect(
                    key: const Key('public-demo-highlight-scene'),
                    borderRadius: BorderRadius.circular(
                      highlight.story == PublicDemoStoryEventKind.founderBranch
                          ? 20
                          : 8,
                    ),
                    child: Image.asset(
                      sceneAsset,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      cacheWidth: 120,
                      errorBuilder: (_, _, _) => Icon(
                        Icons.flag,
                        size: 24,
                        color: peak ? accent : scheme.outline,
                      ),
                    ),
                  )
                else
                  Icon(
                    isEvent
                        ? Icons.bolt
                        : peak
                        ? Icons.flag
                        : Icons.flag_outlined,
                    key: isEvent
                        ? const Key('public-demo-highlight-event-icon')
                        : null,
                    size: 24,
                    color: peak || isEvent ? accent : scheme.outline,
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            highlight.eyebrow,
                            style: TextStyle(
                              fontSize: 11,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              highlight.title,
                              key: const Key('public-demo-highlight-title'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (sub != null)
                        Text(
                          sub,
                          key: const Key('public-demo-highlight-sub'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                ),
                if (done)
                  Container(
                    key: const Key('public-demo-highlight-done'),
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: PublicDemoFacePalette.working,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '済',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                if (highlight.eventsStartMonth case final first?)
                  Container(
                    key: const Key('public-demo-highlight-events-start'),
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: scheme.outlineVariant),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '出来事は\n${publicDemoMonthLabel(first)}から',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9,
                        height: 1.15,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (peak)
                  const Icon(
                    Icons.chevron_right,
                    key: Key('public-demo-highlight-decide'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 今月の見込み: 大きな数字3つ＋棒1本（売上のうち人件費の割合）.
class PublicDemoOutlookCard extends StatelessWidget {
  const PublicDemoOutlookCard({
    super.key,
    required this.outlook,
    this.large = false,
  });

  final PublicDemoOutlook outlook;

  /// 判断待ちがない月は大きく出して中央を埋める.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final numberSize = large ? 26.0 : 20.0;
    Widget figure(String label, int yen, Color color, Key key) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              publicDemoManYen(yen),
              key: key,
              style: TextStyle(
                fontSize: numberSize,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
    final revenue = outlook.revenue;
    final share = revenue <= 0
        ? 1.0
        : (outlook.laborCost / revenue).clamp(0.0, 1.0);
    return Container(
      key: const Key('public-demo-outlook'),
      padding: EdgeInsets.fromLTRB(12, 8, 12, large ? 14 : 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '今月の見込み',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              figure(
                '売上',
                outlook.revenue,
                PublicDemoFacePalette.working,
                const Key('public-demo-outlook-revenue'),
              ),
              figure(
                '人件費',
                outlook.laborCost,
                PublicDemoFacePalette.danger,
                const Key('public-demo-outlook-labor'),
              ),
              figure(
                '来月末現金',
                outlook.nextMonthEndCash,
                outlook.nextMonthEndCash < 0
                    ? PublicDemoFacePalette.danger
                    : scheme.onSurface,
                const Key('public-demo-outlook-cash'),
              ),
            ],
          ),
          SizedBox(height: large ? 10 : 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              key: const Key('public-demo-outlook-bar'),
              height: large ? 14 : 10,
              child: Row(
                children: [
                  Expanded(
                    flex: (share * 1000).round(),
                    child: Container(color: PublicDemoFacePalette.danger),
                  ),
                  Expanded(
                    flex: ((1 - share) * 1000).round(),
                    child: Container(color: PublicDemoFacePalette.working),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// プレイ検証の指摘4: ホーム中央の「みんなの様子」. 稼働・受注済み・待機を
/// 大きい人数と顔で並べる。営業担当は案件に出ないので数えない.
class PublicDemoHomeRoster {
  const PublicDemoHomeRoster({
    required this.counts,
    required this.faces,
    this.notes = const {},
    this.waitingLaborCost = 0,
  });

  final PublicDemoRosterCounts counts;
  final List<PublicDemoFaceDisplay> faces;

  /// 公開版4〜9月検証: 待機中の人の人件費の合計（月）. 待機の行の下が空くとき、
  /// 白いままにせず「待機中は給与だけが出ていく」ことを数字で出す.
  final int waitingLaborCost;

  /// Owner実プレイ指摘: 待機の人ごとの次にやること／出せない理由.
  final Map<String, ({String text, bool ok})> notes;

  static PublicDemoHomeRoster of(PublicDemoAggregate aggregate) {
    final faces = PublicDemoFrameDisplay.facesOf(aggregate);
    final roster = PublicDemoHomeRoster(
      counts: PublicDemoRosterCounts.of(aggregate),
      faces: faces,
    );
    var waitingLabor = 0;
    for (final face in roster.facesIn(PublicDemoFaceState.waiting)) {
      waitingLabor += PublicDemoFrameDisplay.laborCostOf(
        aggregate,
        face.engineerId,
      );
    }
    return PublicDemoHomeRoster(
      counts: roster.counts,
      faces: faces,
      waitingLaborCost: waitingLabor,
      notes: {
        for (final face in faces)
          if (PublicDemoSalesDecisions.waitingNote(aggregate, face.engineerId)
              case final note?)
            face.engineerId: note,
      },
    );
  }

  /// 次にやること／出せない理由を出す待機の人.
  List<PublicDemoFaceDisplay> get waitingWithNotes => [
    for (final face in facesIn(PublicDemoFaceState.waiting))
      if (notes.containsKey(face.engineerId)) face,
  ];

  List<PublicDemoFaceDisplay> facesIn(PublicDemoFaceState group) => [
    for (final face in faces)
      if (_groupOf(face) == group) face,
  ];

  /// 危険の顔は、仕事の状態の列（稼働／受注済み／待機）に入れる.
  PublicDemoFaceState _groupOf(PublicDemoFaceDisplay face) =>
      face.state != PublicDemoFaceState.danger ? face.state : face.workState;
}

/// Fills whatever height the home column leaves (never forces a scroll):
/// its intrinsic height is 0, so the column sizes without it, and it shows
/// a compact or a full layout by the space it gets.
class PublicDemoHomeRosterPanel extends StatelessWidget {
  const PublicDemoHomeRosterPanel({
    super.key,
    required this.roster,
    this.onTap,
    this.onOpenPerson,
  });

  final PublicDemoHomeRoster roster;
  final VoidCallback? onTap;

  /// 待機の人の行を押したとき（その人の判断を開く）.
  final ValueChanged<String>? onOpenPerson;

  /// Below this the panel draws nothing (the home stays scroll-free).
  static const double minHeight = 60;

  @override
  Widget build(BuildContext context) => PublicDemoNoIntrinsicHeight(
    child: LayoutBuilder(
      builder: (context, constraints) {
        // 文字を大きくする設定では、入る高さも大きく見積もる.
        final textScale = MediaQuery.textScalerOf(context).scale(10) / 10;
        if (constraints.maxHeight < minHeight * textScale ||
            roster.faces.isEmpty) {
          return const SizedBox.shrink();
        }
        final scheme = Theme.of(context).colorScheme;
        final counts = roster.counts;
        // 公開版4〜9月検証: 高さに余裕がある月は顔と人数を大きくし、列を上下の
        // 中央に置く（下半分が白く空かないように）.
        final roomy = constraints.maxHeight >= 190 * textScale;
        final faceSize = roomy
            ? 42.0
            : constraints.maxHeight >= 150
            ? 34.0
            : constraints.maxHeight >= 110
            ? 28.0
            : 22.0;
        final compact = constraints.maxHeight < 110 * textScale;
        final waiting = roster.waitingWithNotes;
        if (waiting.isNotEmpty) {
          return _waitingRows(context, constraints, textScale, waiting);
        }
        Widget column(
          String label,
          int count,
          PublicDemoFaceState group,
          Color color,
        ) {
          final faces = roster.facesIn(group);
          if (compact) {
            // 低いときは「稼働 2 ☺☺」を1行で.
            return Expanded(
              child: FittedBox(
                key: Key('public-demo-home-roster-${group.name}'),
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '$count',
                      key: Key('public-demo-home-roster-${group.name}-count'),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: count == 0 ? scheme.outline : color,
                      ),
                    ),
                    for (final face in faces.take(3))
                      Padding(
                        padding: const EdgeInsets.only(left: 2),
                        child: PublicDemoFace(
                          personId: face.engineerId,
                          mouth: face.mood.mouth,
                          ring: face.ring,
                          size: faceSize,
                          semanticLabel: face.name,
                        ),
                      ),
                    if (faces.length > 3)
                      Text(
                        '+${faces.length - 3}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ),
            );
          }
          return Expanded(
            child: Column(
              key: Key('public-demo-home-roster-${group.name}'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '$count',
                          key: Key(
                            'public-demo-home-roster-${group.name}-count',
                          ),
                          style: TextStyle(
                            fontSize: roomy ? 34 : 26,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            color: count == 0 ? scheme.outline : color,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (faces.isNotEmpty)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 2,
                          runSpacing: 2,
                          children: [
                            for (final face in faces.take(6))
                              PublicDemoFace(
                                personId: face.engineerId,
                                mouth: face.mood.mouth,
                                ring: face.ring,
                                size: faceSize,
                                semanticLabel: face.name,
                              ),
                            if (faces.length > 6)
                              Text(
                                '+${faces.length - 6}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 8),
          child: Material(
            color: scheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('public-demo-home-roster'),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      counts.salesRep ? 'みんなの様子（営業担当は別）' : 'みんなの様子',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          column(
                            '稼働',
                            counts.working,
                            PublicDemoFaceState.working,
                            PublicDemoFacePalette.working,
                          ),
                          column(
                            '参画決定',
                            counts.pending,
                            PublicDemoFaceState.pending,
                            PublicDemoFacePalette.pending,
                          ),
                          column(
                            '待機',
                            counts.waiting,
                            PublicDemoFaceState.waiting,
                            PublicDemoFacePalette.danger,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  /// 待機の人がいるとき: 見出しに人数をまとめ、待機の人ごとに顔・名前・
  /// 次にやること（緑）か出せない理由（赤）を1行で並べる.
  Widget _waitingRows(
    BuildContext context,
    BoxConstraints constraints,
    double textScale,
    List<PublicDemoFaceDisplay> waiting,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final counts = roster.counts;
    final baseRowHeight = 26.0 * textScale;
    // 外側4+4・内側5+5・見出し・すき間2 を引いて、1行も入らなければ出さない.
    final headerHeight = 8.0 + 10.0 + 17.0 * textScale + 2.0;
    if (constraints.maxHeight - headerHeight < baseRowHeight) {
      return const SizedBox.shrink();
    }
    // 公開版4〜9月検証: 少人数の月に行の下が白く空かないよう、高さに余裕が
    // あれば1行を少し高く（顔も大きく）する.
    final others = [
      ...roster.facesIn(PublicDemoFaceState.working),
      ...roster.facesIn(PublicDemoFaceState.pending),
    ];
    final wantedLines =
        waiting.length + (others.isNotEmpty ? 1 : 0) + 1; // +1 は人件費の行.
    final rowHeight = ((constraints.maxHeight - headerHeight) / wantedLines)
        .clamp(baseRowHeight, 34.0 * textScale);
    final large = rowHeight >= 30 * textScale;
    // 1人1行に入りきらないときは、1行に2人ずつ短い表示で並べる.
    String short(String text, bool ok) {
      // 「不足：力52（60で出せる）→研修」は「不足：力52/60」にまとめる.
      final head = text
          .replaceFirstMapped(RegExp(r'（(\d+)で出せる）.*'), (m) => '/${m[1]}')
          .split(RegExp('[（。→]'))
          .first;
      return ok ? head.split('：').first : head;
    }

    Widget person(PublicDemoFaceDisplay face, {required bool compact}) {
      final note = roster.notes[face.engineerId]!;
      final color = note.ok
          ? PublicDemoFacePalette.working
          : PublicDemoFacePalette.danger;
      return InkWell(
        key: Key('public-demo-home-waiting-${face.engineerId}'),
        onTap: onOpenPerson == null
            ? null
            : () => onOpenPerson!(face.engineerId),
        child: SizedBox(
          height: rowHeight,
          child: Row(
            children: [
              PublicDemoFace(
                personId: face.engineerId,
                mouth: face.mood.mouth,
                ring: face.ring,
                size: compact
                    ? 22
                    : large
                    ? 28
                    : 24,
                semanticLabel: face.name,
              ),
              const SizedBox(width: 4),
              Text(
                compact ? face.name.split(' ').first : face.name,
                maxLines: 1,
                style: TextStyle(
                  fontSize: large && !compact ? 13 : 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      compact ? short(note.text, note.ok) : note.text,
                      key: Key(
                        'public-demo-home-waiting-note-${face.engineerId}',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              if (!compact)
                Icon(Icons.chevron_right, size: 18, color: scheme.outline),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Material(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          key: const Key('public-demo-home-roster'),
          padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: onTap,
                child: Text(
                  'みんなの様子　稼働${counts.working}・参画決定${counts.pending}・'
                  '待機${counts.waiting}${counts.salesRep ? '（営業担当は別）' : ''}',
                  key: const Key('public-demo-home-roster-summary'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              // 入る行数は実際に残った高さで決める（はみ出さない）.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final lines = (box.maxHeight / rowHeight).floor();
                    if (lines <= 0) return const SizedBox.shrink();
                    // PR #275再検証: 待機の行の下に空白を残さない。余った高さに
                    // 稼働・参画決定の人の顔を1行で並べ、それも入らなければ
                    // 行を上下の中央に寄せる.
                    // 公開版4〜9月検証: それでも余れば「待機中の人件費」の行を
                    // 足し、残りは行のあいだに均等に配る（下にまとめて白く
                    // 残さない）.
                    Widget fill(int usedLines, List<Widget> rows) {
                      var left = box.maxHeight - usedLines * rowHeight;
                      final strip = left >= 18 && others.isNotEmpty;
                      final stripHeight = strip
                          ? math.min(left, rowHeight + 2)
                          : 0.0;
                      left -= stripHeight;
                      final costLine =
                          roster.waitingLaborCost > 0 && left >= 18 * textScale;
                      return Column(
                        mainAxisAlignment: strip || costLine
                            ? MainAxisAlignment.spaceEvenly
                            : MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...rows,
                          if (strip)
                            SizedBox(
                              height: stripHeight,
                              child: _workingStrip(
                                context,
                                others,
                                faceSize: (stripHeight - 4).clamp(16.0, 28.0),
                              ),
                            ),
                          if (costLine)
                            _waitingCostLine(context, roster.waitingLaborCost),
                        ],
                      );
                    }

                    if (lines >= waiting.length) {
                      return fill(waiting.length, [
                        for (final face in waiting)
                          person(face, compact: false),
                      ]);
                    }
                    final shown = waiting.take(lines * 2).toList();
                    final rest = waiting.length - shown.length;
                    return fill((shown.length / 2).ceil(), [
                      for (var i = 0; i < shown.length; i += 2)
                        Row(
                          children: [
                            Expanded(child: person(shown[i], compact: true)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: i + 1 < shown.length
                                  ? person(shown[i + 1], compact: true)
                                  : rest > 0
                                  ? Text(
                                      'ほか待機$rest人',
                                      style: const TextStyle(fontSize: 11),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                    ]);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 公開版4〜9月検証: 待機の行の下に出す「待機中の人件費 月−63万円」の1行.
Widget _waitingCostLine(BuildContext context, int waitingLaborCost) =>
    FittedBox(
      key: const Key('public-demo-home-roster-waiting-cost'),
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: '待機中の人件費 '),
            TextSpan(
              text: '月${publicDemoManYen(-waitingLaborCost)}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: PublicDemoFacePalette.danger,
              ),
            ),
            const TextSpan(text: '　案件に入れば売上に変わります'),
          ],
        ),
        maxLines: 1,
        style: TextStyle(
          fontSize: 11,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );

/// 待機の行の下の余りに出す「稼働 ☺☺☺・参画決定 ☺」の1行.
Widget _workingStrip(
  BuildContext context,
  List<PublicDemoFaceDisplay> faces, {
  required double faceSize,
}) {
  final scheme = Theme.of(context).colorScheme;
  return Align(
    alignment: Alignment.centerLeft,
    child: FittedBox(
      key: const Key('public-demo-home-roster-working-strip'),
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            faces.any((f) => f.workState == PublicDemoFaceState.pending)
                ? '稼働・参画決定'
                : '稼働中',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
          for (final face in faces.take(8))
            Padding(
              padding: const EdgeInsets.only(left: 3),
              child: PublicDemoFace(
                personId: face.engineerId,
                mouth: face.mood.mouth,
                ring: face.ring,
                size: faceSize,
                semanticLabel: face.name,
              ),
            ),
          if (faces.length > 8)
            Padding(
              padding: const EdgeInsets.only(left: 3),
              child: Text(
                '+${faces.length - 8}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// ホームタブの中身（360×800 でスクロールなし）.
class PublicDemoHomeView extends StatelessWidget {
  const PublicDemoHomeView({
    super.key,
    required this.next,
    required this.highlight,
    this.showHighlight = true,
    required this.outlook,
    required this.otherCount,
    required this.onNext,
    required this.onOpenHighlight,
    required this.onOpenOthers,
    required this.monthLabel,
    required this.pendingLabels,
    this.scrollController,
    required this.onAdvanceMonth,
    this.alerts = const [],
    this.roster,
    this.onOpenPeople,
    this.onOpenPerson,
  });

  final PublicDemoNextActionData? next;
  final PublicDemoHighlight highlight;

  /// false のとき山場のカードを出さない（山場が次にやることと同じ判断）.
  final bool showHighlight;
  final PublicDemoOutlook outlook;

  /// 「次にやること」以外の判断待ち（山場は除く）.
  final int otherCount;
  final VoidCallback onNext;
  final VoidCallback? onOpenHighlight;
  final VoidCallback onOpenOthers;
  final String? monthLabel;

  /// Every pending decision (for the warning above the month button).
  /// 未決定の判断の短い名前（同じ種類は1つにまとめる）.
  final List<String> pendingLabels;
  final VoidCallback? onAdvanceMonth;
  final ScrollController? scrollController;
  final List<Widget> alerts;

  /// プレイ検証の指摘4: 中央の空きに出す「みんなの様子」（null なら出さない）.
  final PublicDemoHomeRoster? roster;
  final VoidCallback? onOpenPeople;

  /// 待機の人の行を押したとき.
  final ValueChanged<String>? onOpenPerson;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    key: const Key('public-demo-home-view'),
    builder: (context, constraints) => ListView(
      key: const PageStorageKey('public-demo-home-tab'),
      // 1件だけの一覧なので位置番号の読み上げ情報は付けない（付けると
      // ダイアログ表示中の更新で Flutter の読み上げ位置計算が落ちる）。
      addSemanticIndexes: false,
      controller: scrollController,
      padding: EdgeInsets.zero,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(child: _content(context)),
        ),
      ],
    ),
  );

  Widget _content(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...alerts,
          if (next case final next?)
            PublicDemoNextActionCard(data: next, onPressed: onNext)
          else
            Container(
              key: const Key('public-demo-next-action-none'),
              padding: const EdgeInsets.symmetric(vertical: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle,
                    color: PublicDemoFacePalette.working,
                    size: 28,
                  ),
                  SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '今月の判断はそろいました',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (otherCount > 0) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: publicDemoScaledMaxHeight(
                  context,
                  PublicDemoHomeMetrics.decisionRowMaxHeight,
                ),
              ),
              child: Material(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  key: const Key('public-demo-more-decisions'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: onOpenOthers,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: PublicDemoFacePalette.danger,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$otherCount',
                            key: const Key('public-demo-decisions-count'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'ほかの判断待ち',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                        const Icon(Icons.chevron_right, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          // Owner実プレイ指摘: 山場が「次にやること」になっている月は、
          // 山場のカードを重ねて出さない.
          if (showHighlight) ...[
            const SizedBox(height: 8),
            PublicDemoHighlightRow(
              highlight: highlight,
              onDecide: onOpenHighlight,
            ),
          ],
          const SizedBox(height: 8),
          PublicDemoOutlookCard(outlook: outlook, large: next == null),
          if (roster case final roster?)
            Expanded(
              child: PublicDemoHomeRosterPanel(
                roster: roster,
                onTap: onOpenPeople,
                onOpenPerson: onOpenPerson,
              ),
            )
          else
            const Spacer(),
          if (monthLabel != null) ...[
            if (pendingLabels.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                // 1行に収める（ホーム中央の「みんなの様子」の高さを削らない）.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    // Owner実プレイ指摘: 何が未決定かを書く.
                    '未決定（${pendingLabels.length <= 3 ? pendingLabels.join('・') : '${pendingLabels.take(3).join('・')}ほか${pendingLabels.length - 3}種'}）は今月見送り',
                    key: const Key('public-demo-undecided-warning'),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: PublicDemoFrameMetrics.bodyFont,
                      color: PublicDemoFrameColors.danger,
                    ),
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

/// ほかの判断待ちの一覧（ホームから開くシート）.
///
/// 残り修正: 以前は画面の7割で止まり、下の行が少しだけ覗いたまま上に
/// 引き出せなかった. 件数に合わせた高さで開き、上に引けば画面の9割まで
/// 広がる（それでも入らない分は中でスクロール）.
Future<PublicDemoPendingDecision?> showPublicDemoPendingListSheet(
  BuildContext context,
  List<PublicDemoPendingDecision> decisions,
) {
  final height = MediaQuery.sizeOf(context).height;
  const rowHeight = 58.0;
  const chrome = 24.0 + 30.0 + 14.0; // つまみ・見出し・下の余白.
  const maxSize = PublicDemoPendingListSheet.maxSize;
  final fit = height > 0
      ? ((chrome + decisions.length * rowHeight) / height).clamp(0.25, maxSize)
      : 0.7;
  final initial = fit < 0.7 ? fit : 0.7;
  return showModalBottomSheet<PublicDemoPendingDecision>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(
      maxWidth: PublicDemoSheetMetrics.maxWidth,
    ),
    builder: (sheetContext) => DraggableScrollableSheet(
      key: const Key('public-demo-pending-sheet'),
      expand: false,
      initialChildSize: initial,
      minChildSize: initial < 0.3 ? initial : 0.3,
      maxChildSize: fit > initial ? fit : initial,
      snap: true,
      builder: (sheetContext, controller) => SafeArea(
        top: false,
        child: ListView(
          key: const Key('public-demo-pending-list'),
          controller: controller,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'ほかの判断待ち ${decisions.length}件',
                key: const Key('public-demo-pending-list-title'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final decision in decisions)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: Theme.of(sheetContext).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: Key('public-demo-decision-row-${decision.id}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(sheetContext).pop(decision),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          if (decision.personId case final id?)
                            PublicDemoFace(personId: id, size: 36)
                          else
                            Icon(
                              PublicDemoNextActionData.iconFor(decision.kind),
                              size: 30,
                              color: PublicDemoNextActionCard.orange,
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  decision.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  decision.detail,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            decision.costLabel,
                            style: const TextStyle(fontSize: 12),
                          ),
                          const Icon(Icons.chevron_right, size: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// [showPublicDemoPendingListSheet] の大きさの上限.
abstract final class PublicDemoPendingListSheet {
  static const double maxSize = 0.9;
}
