import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_office.dart';
import '../../../game/public_demo/public_demo_random_event.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../../game/public_demo/public_demo_client_persona.dart';
import '../../asset_paths.dart';
import 'public_demo_decisions.dart';
import 'public_demo_face.dart';
import 'public_demo_random_event_decisions.dart';
import 'public_demo_sales_decisions.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_portraits.dart';

/// ホーム＝オフィスの絵＋今月のミッション1件＋ほかの判断の入口＋
/// 月を進めるボタン（序盤の選択肢を絞る、Owner決定 2026-12-16）.
class PublicDemoHomeMetrics {
  const PublicDemoHomeMetrics._();

  static const double nextActionMaxHeight = 236;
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
    final forecast = display.monthEndCash ?? display.cash;
    final when = display.monthEndLabel;
    if (forecast < 0) {
      lines.add('このままだと$whenに現金が${publicDemoManYen(-forecast)}足りません。');
    } else {
      lines.add('$whenの現金は約${publicDemoManYen(forecast)}の見込みです。');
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
    PublicDemoDecisionKind.prospect => Icons.travel_explore,
    PublicDemoDecisionKind.summerBonus => Icons.card_giftcard,
    PublicDemoDecisionKind.salesRep => Icons.badge,
    PublicDemoDecisionKind.officeMove => Icons.apartment,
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
      // 序盤の選択肢を絞る（2026-12-16）: 相性ではなく合格の見込み（高・中・低）.
      fitSymbol: switch ((project, personId)) {
        (final project?, final id?) =>
          aggregate.offerFitFor(id, project.id)?.outlook.label,
        _ => null,
      },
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
    final projectLine = data.projectTitle == null
        ? null
        : [
            data.projectTitle!,
            if (data.clientName != null) '客先 ${data.clientName}',
            if (data.rateBand != null) data.rateBand!,
          ].join('・');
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
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text(
                      '今月のミッション',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: PublicDemoNextActionCard.orange,
                      ),
                    ),
                    if (data.fitSymbol != null) ...[
                      const Spacer(),
                      Container(
                        key: const Key('public-demo-next-action-fit'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: PublicDemoNextActionCard.orange,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '見込み${data.fitSymbol}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    SizedBox(
                      width: 52,
                      height: 52,
                      child: FittedBox(child: lead),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            decision.title,
                            key: const Key('public-demo-next-action-title'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                            ),
                          ),
                          if (projectLine != null)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                projectLine,
                                key: const Key(
                                  'public-demo-next-action-project',
                                ),
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: data.clientColor ?? scheme.primary,
                                ),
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
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 46,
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

/// ホームのオフィスの絵の下に並べる社員の顔（営業担当は案件に出ないので出さない）.
class PublicDemoHomeRoster {
  const PublicDemoHomeRoster({
    required this.faces,
    this.stage = PublicDemoOfficeStage.oneRoom,
    this.headcount = 0,
    this.waitingIds = const {},
  });

  final List<PublicDemoFaceDisplay> faces;

  /// オフィス4段階: 今のオフィスと人数.
  final PublicDemoOfficeStage stage;
  final int headcount;

  /// 判断待ちの人（吹き出しと「！」）.
  final Set<String> waitingIds;

  static PublicDemoHomeRoster of(
    PublicDemoAggregate aggregate, {
    List<PublicDemoPendingDecision> pending = const [],
  }) => PublicDemoHomeRoster(
    faces: PublicDemoFrameDisplay.facesOf(aggregate),
    stage: aggregate.officeStage,
    headcount: aggregate.officeHeadcount,
    waitingIds: {
      for (final decision in pending)
        if (decision.listed) ...[
          if (decision.personId != null) decision.personId!,
          if (decision.engineerId != null) decision.engineerId!,
        ],
    },
  );
}

/// ホームタブの中身（360×800 でスクロールなし）.
class PublicDemoHomeView extends StatelessWidget {
  const PublicDemoHomeView({
    super.key,
    required this.next,
    required this.otherCount,
    required this.onNext,
    required this.onOpenOthers,
    required this.monthLabel,
    required this.pendingLabels,
    this.scrollController,
    required this.onAdvanceMonth,
    this.alerts = const [],
    this.roster,
    this.onOpenPeople,
    this.onOpenPerson,
    this.onOpenOffice,
  });

  final PublicDemoNextActionData? next;

  /// 今月のミッション以外の判断待ち.
  final int otherCount;
  final VoidCallback onNext;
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

  /// オフィス4段階: オフィスの段階の札を押したとき（移転のシート）.
  final VoidCallback? onOpenOffice;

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
    // 序盤の選択肢を絞る（Owner決定 2026-12-16）: ホームはオフィスの絵が主役。
    // 今月のミッション1件と「ほかの判断」の入口だけを出し、説明カード（山場・
    // 見込み・みんなの様子）は出さない。360×800 でスクロールしない.
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...alerts,
          Expanded(
            child: PublicDemoOfficePicture(
              faces: roster?.faces ?? const [],
              stage: roster?.stage ?? PublicDemoOfficeStage.oneRoom,
              headcount: roster?.headcount ?? 0,
              waitingIds: roster?.waitingIds ?? const {},
              onTap: onOpenPeople,
              onOpenPerson: onOpenPerson,
              onOpenOffice: onOpenOffice,
            ),
          ),
          const SizedBox(height: 8),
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
                      '今月のミッションは済みました',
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
                      vertical: 6,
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
                          child: Text('ほかの判断', style: TextStyle(fontSize: 13)),
                        ),
                        const Icon(Icons.chevron_right, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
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

/// 序盤の選択肢を絞る（Owner決定 2026-12-16）: ホームの主役のオフィスの絵.
/// 社員の顔を絵の下に並べ、押すと社員タブ（顔なら、その人の判断）を開く.
class PublicDemoOfficePicture extends StatelessWidget {
  const PublicDemoOfficePicture({
    super.key,
    required this.faces,
    this.stage = PublicDemoOfficeStage.oneRoom,
    this.headcount = 0,
    this.waitingIds = const {},
    this.onTap,
    this.onOpenPerson,
    this.onOpenOffice,
  });

  final List<PublicDemoFaceDisplay> faces;

  /// オフィス4段階: 今のオフィス（部屋の広さと机の数）.
  final PublicDemoOfficeStage stage;

  /// オフィスにいる人数（社員・総務・営業担当）.
  final int headcount;

  /// 判断待ちの人（吹き出しと「！」を出す）.
  final Set<String> waitingIds;
  final VoidCallback? onTap;
  final ValueChanged<String>? onOpenPerson;

  /// 段階の札を押したとき（移転のシート）.
  final VoidCallback? onOpenOffice;

  static String stateLabel(PublicDemoFaceDisplay face) =>
      switch (face.workState) {
        PublicDemoFaceState.working => '参画中',
        PublicDemoFaceState.pending => '参画決定',
        _ => '待機',
      };

  /// 名札は姓だけ（「佐藤 健」→「佐藤」）.
  static String surnameOf(String name) {
    final parts = name.trim().split(RegExp(r'[ 　]+'));
    return parts.isEmpty || parts.first.isEmpty ? name : parts.first;
  }

  /// 部屋の横幅（建物の幅に対する割合）。段階が上がるほど広い.
  static double roomWidthFactor(PublicDemoOfficeStage stage) =>
      switch (stage) {
        PublicDemoOfficeStage.oneRoom => 0.62,
        PublicDemoOfficeStage.smallOffice => 0.76,
        PublicDemoOfficeStage.stationOffice => 0.9,
        PublicDemoOfficeStage.buildingFloor => 1.0,
      };

  /// 机の並び（列の数）.
  static int deskColumns(PublicDemoOfficeStage stage) => switch (stage) {
    PublicDemoOfficeStage.oneRoom => 3,
    PublicDemoOfficeStage.smallOffice => 4,
    PublicDemoOfficeStage.stationOffice => 4,
    PublicDemoOfficeStage.buildingFloor => 5,
  };

  /// 顔の大きさ。人数が増えたら小さくする.
  static double faceSizeFor(int people) => switch (people) {
    <= 4 => 40,
    <= 8 => 32,
    <= 12 => 26,
    _ => 22,
  };

  @override
  Widget build(BuildContext context) => PublicDemoNoIntrinsicHeight(
    child: Semantics(
      button: onTap != null,
      label: 'オフィス',
      child: Material(
        key: const Key('public-demo-office-picture'),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        // 建物の外（部屋が狭いあいだは左右に見える）.
        color: const Color(0xFFB0BEC5),
        child: InkWell(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, constraints) => _room(context, constraints),
          ),
        ),
      ),
    ),
  );

  Widget _room(BuildContext context, BoxConstraints constraints) {
    final width = constraints.maxWidth;
    final height = constraints.maxHeight;
    final roomWidth = width * roomWidthFactor(stage);
    final roomLeft = (width - roomWidth) / 2;
    const top = 30.0;
    final columns = deskColumns(stage);
    final rows = (stage.capacity / columns).ceil();
    final cellWidth = roomWidth / columns;
    final cellHeight = (height - top - 4) / rows;
    final faceSize = math.min(
      faceSizeFor(headcount),
      math.max(14.0, math.min(cellWidth - 10, cellHeight - 24)),
    );
    final full = headcount >= stage.capacity;
    final occupants = math.max(headcount, faces.length);
    final children = <Widget>[
      // 部屋（壁の絵＋床）.
      Positioned(
        left: roomLeft,
        top: 0,
        width: roomWidth,
        height: height,
        child: DecoratedBox(
          key: Key('public-demo-office-room-${stage.level}'),
          decoration: const BoxDecoration(color: Color(0xFFF3ECE0)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  height: top + 14,
                  width: double.infinity,
                  child: Image.asset(
                    AssetPaths.locationOfficeDayHomeBanner,
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                    cacheWidth: 720,
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: Color(0xFFE3EEF7)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ];
    for (var index = 0; index < stage.capacity; index++) {
      final column = index % columns;
      final row = index ~/ columns;
      final left = roomLeft + column * cellWidth;
      final cellTop = top + row * cellHeight;
      final face = index < faces.length ? faces[index] : null;
      final occupied = index < occupants;
      children.add(
        Positioned(
          left: left,
          top: cellTop,
          width: cellWidth,
          height: cellHeight,
          child: _desk(face: face, occupied: occupied, faceSize: faceSize),
        ),
      );
    }
    children.add(
      Positioned(
        left: roomLeft + 6,
        top: 5,
        child: _stageChip(full),
      ),
    );
    return Stack(fit: StackFit.expand, children: children);
  }

  Widget _stageChip(bool full) => Material(
    key: const Key('public-demo-office-stage'),
    color: full ? PublicDemoNextActionCard.orange : const Color(0xE6FFFFFF),
    borderRadius: BorderRadius.circular(10),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onOpenOffice,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          '${stage.label} $headcount/${stage.capacity}人',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: full ? Colors.white : Colors.black87,
          ),
        ),
      ),
    ),
  );

  Widget _desk({
    required PublicDemoFaceDisplay? face,
    required bool occupied,
    required double faceSize,
  }) {
    final desk = Container(
      width: faceSize * 1.4,
      height: math.max(5, faceSize / 5),
      decoration: BoxDecoration(
        color: occupied ? const Color(0xFF8D6E63) : const Color(0xFFBCAAA4),
        borderRadius: BorderRadius.circular(2),
      ),
    );
    // 小さな画面でもはみ出さないよう、机ごとに縮めて収める.
    Widget fit(Widget child) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomCenter,
      child: child,
    );
    if (face == null) {
      return fit(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (occupied)
            Icon(
              Icons.person,
              size: faceSize * 0.8,
              color: const Color(0xFF90A4AE),
            ),
          desk,
          SizedBox(height: faceSize < 26 ? 2 : 4),
        ],
      ));
    }
    final waiting = waitingIds.contains(face.engineerId);
    final nameSize = faceSize >= 32 ? 11.0 : 9.0;
    return GestureDetector(
      key: Key('public-demo-office-face-${face.engineerId}'),
      onTap: onOpenPerson == null ? null : () => onOpenPerson!(face.engineerId),
      child: fit(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              PublicDemoFace(
                personId: face.engineerId,
                mouth: face.mood.mouth,
                ring: face.ring,
                size: faceSize,
                semanticLabel: '${face.name}・${stateLabel(face)}',
              ),
              if (waiting)
                Positioned(
                  key: Key('public-demo-office-bubble-${face.engineerId}'),
                  right: -faceSize * 0.28,
                  top: -faceSize * 0.22,
                  child: _bubble(faceSize),
                ),
            ],
          ),
          desk,
          Text(
            surnameOf(face.name),
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: TextStyle(
              fontSize: nameSize,
              height: 1.1,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      )),
    );
  }

  /// 判断待ちの人だけに出す吹き出し（「！」）.
  static Widget _bubble(double faceSize) {
    final size = math.max(14.0, faceSize * 0.5);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: PublicDemoNextActionCard.orange, width: 2),
      ),
      child: Text(
        '！',
        style: TextStyle(
          fontSize: size * 0.6,
          height: 1,
          fontWeight: FontWeight.w900,
          color: PublicDemoNextActionCard.orange,
        ),
      ),
    );
  }
}
