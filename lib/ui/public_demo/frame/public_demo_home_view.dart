import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_hiring_aim.dart';
import '../../../game/public_demo/public_demo_hiyori.dart';
import '../../../game/public_demo/public_demo_sales_applicant.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_office.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_position.dart';
import '../../../game/public_demo/public_demo_random_event.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../../game/public_demo/public_demo_client_persona.dart';
import '../../../game/public_demo/public_demo_client_bankruptcy.dart';
import '../../../game/public_demo/public_demo_client_catalog.dart';
import 'public_demo_decision_groups.dart';
import 'public_demo_decisions.dart';
import 'public_demo_dispatch_board.dart';
import 'public_demo_face.dart';
import 'public_demo_random_event_decisions.dart';
import 'public_demo_sales_decisions.dart';
import 'public_demo_cash_road.dart';
import 'public_demo_cert_frame.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_guide.dart';
import 'public_demo_guide_widgets.dart';
import 'public_demo_office_chibi.dart';
import 'public_demo_portraits.dart';
import 'public_demo_return_day_view.dart';

/// ホーム＝オフィスの絵＋今月のミッション1件＋ほかの判断の入口＋
/// 月を進めるボタン（序盤の選択肢を絞る、Owner決定 2026-12-16）.
class PublicDemoHomeMetrics {
  const PublicDemoHomeMetrics._();

  static const double nextActionMaxHeight = 236;
  static const double decisionRowMaxHeight = 44;
  static const double monthButtonHeight = 56;

  /// オフィスの絵がこれより低くならない（2026-12-30）. 以前は残りの高さだけを
  /// もらい、カードが多い月は48pxまで潰れていた. 詰めても入らないときは
  /// ホームを少しスクロールする（月を進めるボタンは下に固定のまま）.
  static const double officeMinHeight = 96;

  /// ホームのスクロール部分がこれより低い画面で「お金の道」が出る月は、
  /// 余白とお金の道を詰めて、オフィスの絵の高さに回す.
  static const double compactBelowViewport = 600;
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
    final hired = PublicDemoGuideProgress.of(aggregate).isDone(7);
    for (final kind in PublicDemoStoryEventKind.values) {
      if (kind.month <= month) continue;
      // 2026-12-20 テストプレイ: 予告は暦どおりではなく、まだ起きる山場だけ.
      // 採用面接が済んでいるのに「来月ははじめての採用面接」と出さない.
      if (kind == PublicDemoStoryEventKind.firstHire && hired) continue;
      if (aggregate.management.storyChoiceFor(kind.key) != null) continue;
      return kind;
    }
    return null;
  }

  /// 応募者の面接が今月できるか（できる月は「来月、採用面接」と予告しない）.
  static bool canInterviewNow(
    PublicDemoAggregate aggregate,
    List<PublicDemoPendingDecision> pending,
  ) => pending.any(
    (d) =>
        d.kind == PublicDemoDecisionKind.candidateInterview &&
        PublicDemoGuide.isActionable(aggregate, d),
  );

  static const String interviewNowLine = '今いる応募者の面接は、今月からできます';

  /// 出来事の始まる月（まだ始まっていない月だけ。始まったあとは null）.
  static int? _eventsStartMonth(int month) {
    if (!PublicDemoRandomEvent.enabled) return null;
    final first = PublicDemoRandomEvent.eventMonths.reduce(
      (a, b) => a < b ? a : b,
    );
    return month < first ? first : null;
  }

  /// 1年目のガイド: 予告に使う山場の名前.
  static String nextTitle(PublicDemoStoryEventKind kind) => _nextTitle(kind);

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
      // 条件がそろわないチーム案件は判断に出ないので、理由を出す
      // （「決めました」とは言わない）.
      final unmet =
          decision == null &&
              choice == null &&
              story == PublicDemoStoryEventKind.teamProject &&
              !aggregate.management.hasWon(
                PublicDemoStoryEvent.octoberTeamKind,
              ) &&
              !aggregate.management.proposedIn(
                PublicDemoStoryEvent.octoberTeamKind,
                month,
              )
          ? PublicDemoDecisions.teamStoryBlockReason(aggregate)
          : null;
      return PublicDemoHighlight(
        eventsStartMonth: _eventsStartMonth(month),
        eyebrow: '${publicDemoMonthLabel(month)}の山場',
        title: story.title,
        story: story,
        body: decision?.detail ?? unmet ?? '今月の山場は決めました。',
        decision: decision,
        resolvedLine: decision != null
            ? null
            : unmet != null
            ? '条件がそろっていません'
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
        : next == PublicDemoStoryEventKind.firstHire &&
              canInterviewNow(aggregate, pending)
        ? '$interviewNowLine。'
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

  /// 行動を使える判断が、残りの行動より多いときの1行（2027-01-02: 12月に
  /// 契約更新4件・冬の賞与・引き抜きが重なり、行動が0になった理由と、
  /// 見送るとどうなるかが分からなかった）。足りていれば null.
  static String? actionShortageLine(
    PublicDemoAggregate aggregate,
    List<PublicDemoPendingDecision> listed,
  ) {
    final wanting = listed.where((d) => _canUseAction(aggregate, d)).length;
    final left = aggregate.state.salesRemaining;
    if (wanting == 0 || wanting <= left) return null;
    final capacity = aggregate.state.salesCapacity;
    final head = left > 0
        ? '今月の行動はあと$left回（毎月$capacity回）。行動を使える判断は$wanting件あるので、全部には使えません。'
        : '今月の行動$capacity回は使い切りました。来月に回復します。';
    final renewal =
        listed.any((d) => d.kind == PublicDemoDecisionKind.renewal)
        ? '契約更新は、決めなければそのまま更新を申し込みます。'
        : '';
    return '$head$renewal見送った場合にどうなるかは、各判断の画面に出ます。';
  }

  static bool _canUseAction(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision d,
  ) => d.kind == PublicDemoDecisionKind.randomEvent
      // 急な出来事の札は痛手の数字なので、選択肢を見る.
      ? aggregate.randomEventOptions.any((o) => o.usesTurn)
      : d.costLabel.contains('行動') && !d.costLabel.startsWith('行動なし');

  static List<String> of(
    PublicDemoAggregate aggregate,
    List<PublicDemoPendingDecision> pending, {
    PublicDemoPendingDecision? head,
  }) {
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
      // 2026-12-20 テストプレイ: 下部の「次は…」はホームのカード・ガイドと
      // 同じ1件（[head]）を指す。一覧の先頭を別に数えない.
      final first = head ?? listed.first;
      final title = first.title.startsWith('次：')
          ? first.title.substring('次：'.length)
          : first.title;
      lines.add(
        PublicDemoHiyoriVoice.nextLine(aggregate.hiyori, state.month, title),
      );
      if (actionShortageLine(aggregate, listed) case final shortage?) {
        lines.add(shortage);
      } else if (state.salesRemaining > 0) {
        lines.add('今月の行動はあと${state.salesRemaining}回です。');
      }
    } else if (state.salesRemaining > 0) {
      lines.add(
        PublicDemoHiyoriVoice.doneLine(
          aggregate.hiyori,
          state.month,
          noMore: false,
        ),
      );
    } else {
      lines.add(
        PublicDemoHiyoriVoice.doneLine(
          aggregate.hiyori,
          state.month,
          noMore: true,
        ),
      );
    }
    // 取引先の倒産: 兆しが出ているあいだは、毎月知らせる.
    if (PublicDemoClientBankruptcy.activeOmen(aggregate.clientBook)
        case final omen?) {
      final names = aggregate.peopleAtClient(omen.clientId);
      lines.add(
        '${PublicDemoCompanyCatalog.nameOf(omen.clientId)}の支払いが遅れています。'
        '倒産すると、参画中の${names.isEmpty ? '全員' : '全員（${names.join('・')}）'}'
        'が同時に待機になります。ほかの営業先を用意しておきましょう。',
      );
    }
    // 2年目以降も、ひよりが「今年の採用目安」を案内し続ける（Owner決定 2026-12-21）.
    if (PublicDemoHiringAim.appliesTo(aggregate)) {
      lines.add(PublicDemoHiringAim.of(aggregate).line);
    }
    if (story != null && pending.any((d) => d.storyKind == story)) {
      lines.add('今月は「${story.title}」の月です。');
    }
    // 再設計 第4段階: ランダムイベントと評判.
    final event = aggregate.currentRandomEvent;
    if (event != null &&
        pending.any((d) => d.kind == PublicDemoDecisionKind.randomEvent)) {
      final declined = PublicDemoRandomEvent.ifDeclinedFor(event.kind);
      lines.add(
        '今月は「${event.kind.title}」が起きています。何もしないと'
        '${declined.startsWith('今月末') ? '' : '月末に'}$declined。',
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
    if (next == PublicDemoStoryEventKind.firstHire &&
        PublicDemoHighlight.canInterviewNow(aggregate, pending)) {
      lines.add('${PublicDemoHighlight.interviewNowLine}。');
    } else if (next != null && next.month == state.month + 1) {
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
      // 赤い顔には2通りある: 予兆が出ている人と、満足度が線を下回る人.
      final warned = [
        for (final f in danger)
          if (aggregate.management.isWarned(f.engineerId)) f,
      ];
      final low = [
        for (final f in danger)
          if (!aggregate.management.isWarned(f.engineerId)) f,
      ];
      for (final f in warned) {
        lines.add(
          '${f.name}さんには${aggregate.departureTermsOf(f.engineerId)!.sentence}。',
        );
      }
      if (low.isNotEmpty) {
        final line =
            PublicDemoSatisfaction.warningThreshold +
            aggregate.hiyoriEarlyMargin;
        lines.add(
          '${low.map((f) => f.name).join('・')}さんの顔が赤いのは、満足度が$lineを下回っているからです。'
          '${aggregate.hiyoriEarlyMargin > 0 ? '（予兆が出る線は${PublicDemoSatisfaction.warningThreshold}ですが、マネージャーの私は早めにお知らせしています）' : '${PublicDemoSatisfaction.warningThreshold}を下回って月を締めると、退職の予兆が出ます。'}',
        );
      }
    } else if (waiting.isNotEmpty) {
      lines.add('灰色の顔は待機中です。給与は出るのに売上がありません。');
    }
    final counts = PublicDemoRosterCounts.of(aggregate);
    if (counts.pending > 0) {
      lines.add('参画が決まった${counts.pending}人は来月から稼働します。待機には数えません。');
    }
    if (counts.salesRep) {
      lines.add('営業担当は案件に参画しないため、参画中・待機の人数に入りません。');
    }
    lines.add('稼ぐ力は「単価−人件費」の合計です。企業価値はこれの6か月分が中心です。');
    // ひよりの成長: 進路を選んだあとは、進路の目線の一言を最後に足す.
    if (PublicDemoHiyoriVoice.pathTip(aggregate.hiyori, state.month)
        case final tip?) {
      lines.add(tip);
    }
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
    PublicDemoDecisionKind.partnerStaff => Icons.handshake,
    PublicDemoDecisionKind.welfare => Icons.volunteer_activism,
    PublicDemoDecisionKind.privacyCert => Icons.verified_user,
    PublicDemoDecisionKind.contractOffer => Icons.assignment_turned_in,
    PublicDemoDecisionKind.contractDelay => Icons.timer_off,
    PublicDemoDecisionKind.visaRenewal => Icons.badge_outlined,
    PublicDemoDecisionKind.hiyoriPath => Icons.person_pin,
    PublicDemoDecisionKind.consultation => Icons.forum,
    PublicDemoDecisionKind.vacancy => Icons.person_search,
    PublicDemoDecisionKind.trouble => Icons.report_problem,
    PublicDemoDecisionKind.life => Icons.favorite,
    PublicDemoDecisionKind.contact => Icons.handshake_outlined,
    PublicDemoDecisionKind.securityTraining => Icons.security,
    PublicDemoDecisionKind.continuation => Icons.event_repeat,
    PublicDemoDecisionKind.trainIdle => Icons.school,
    PublicDemoDecisionKind.retirement => Icons.elderly,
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
          : '${PublicDemoPosition.lineFor(aggregate.quotedRateOf(project.id, project.monthlyRate), position: PublicDemoClientBook.positionFor(project.id, project.monthlyRate), range: project.project.settlementRange)}'
                '${aggregate.rateNewsTagOf(project.id)}'
                '・${PublicDemoField.label(project.project.industry)}',
      clientName: project?.clientName,
      contactName: project == null
          ? null
          : aggregate.contactNameOf(project.client.id),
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
    this.missionTitle,
    this.missionDone = false,
    this.steps = const [],
    this.stepIndex = 0,
    this.glow = false,
    this.compact = false,
  });

  /// 余白とボタンの高さを詰める（中身の文は減らさない）.
  final bool compact;

  final PublicDemoNextActionData data;
  final VoidCallback onPressed;

  /// 1年目のガイド: 「4月：佐藤を案件に入れる」（決まった題がない月は null）.
  final String? missionTitle;

  /// 今月のミッションが済み、カードが「次にできること」を出している.
  final bool missionDone;

  /// ミッションの進み具合（「提案・面談・参画」）と、済んだ数.
  final List<String> steps;
  final int stepIndex;

  /// ガイドがこのカードのボタンを光らせている.
  final bool glow;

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
              padding: compact
                  ? const EdgeInsets.fromLTRB(12, 4, 12, 4)
                  : const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (missionDone) ...[
                        const Icon(
                          Icons.check_circle,
                          size: 14,
                          color: PublicDemoFacePalette.working,
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        missionDone ? 'ミッション達成・次にできること' : '今月のミッション',
                        key: const Key('public-demo-mission-label'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: missionDone
                              ? PublicDemoFacePalette.working
                              : PublicDemoNextActionCard.orange,
                        ),
                      ),
                      if (missionTitle != null && !missionDone) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            // 「4月：」は上部バーの月と同じなので、カードでは省く.
                            missionTitle!.replaceFirst(RegExp(r'^\d+月：'), ''),
                            key: const Key('public-demo-mission-title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                      if (data.fitSymbol != null) ...[
                        if (missionTitle == null || missionDone) const Spacer(),
                        const SizedBox(width: 4),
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
                  SizedBox(height: compact ? 2 : 4),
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
                            // 案件の行が2行あるときは、題名を1行に収めて
                            // カードの高さを増やさない.
                            if (data.rateBand != null)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  decision.title,
                                  key: const Key(
                                    'public-demo-next-action-title',
                                  ),
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    height: 1.2,
                                  ),
                                ),
                              )
                            else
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
                            // 単価と精算幅は、縮めずに読める1行にする.
                            if (data.rateBand case final rate?)
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  rate,
                                  key: const Key(
                                    'public-demo-next-action-rate',
                                  ),
                                  maxLines: 1,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: data.clientColor ?? scheme.primary,
                                  ),
                                ),
                              ),
                            Text(
                              decision.detail,
                              key: const Key('public-demo-next-action-reason'),
                              // 理由や期限は切らさない（2026-12-29）. 提案できない理由は、
                              // 埋めている人の名前まで全部出す.
                              maxLines:
                                  decision.kind == PublicDemoDecisionKind.idleBlocked
                                  ? null
                                  : 2,
                              overflow:
                                  decision.kind == PublicDemoDecisionKind.idleBlocked
                                  ? null
                                  : TextOverflow.ellipsis,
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
                  if (steps.isNotEmpty && !missionDone) ...[
                    const SizedBox(height: 4),
                    PublicDemoMissionProgress(steps: steps, index: stepIndex),
                  ],
                  SizedBox(height: compact ? 4 : 8),
                  PublicDemoGuideGlow(
                    active: glow,
                    radius: 23,
                    child: SizedBox(
                      height: compact ? 40 : 46,
                      child: FilledButton(
                        key: const Key('public-demo-next-action-button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: PublicDemoNextActionCard.orange,
                          // 低くしたときに、テーマの上下の余白で文字が縮まない.
                          padding: compact
                              ? const EdgeInsets.symmetric(horizontal: 16)
                              : null,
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

/// 今月のミッションの進み具合（「提案 › 面談 › 参画」、済んだものに印）.
class PublicDemoMissionProgress extends StatelessWidget {
  const PublicDemoMissionProgress({
    super.key,
    required this.steps,
    required this.index,
  });

  final List<String> steps;

  /// 済んだ数（steps.length なら全部済み）.
  final int index;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ミッションの進み具合 ${index.clamp(0, steps.length)}/${steps.length}',
    excludeSemantics: true,
    child: Row(
      key: const Key('public-demo-mission-progress'),
      children: [
        for (final (i, step) in steps.indexed) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.chevron_right, size: 14, color: Colors.black38),
            ),
          Icon(
            i < index
                ? Icons.check_circle
                : i == index
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            size: 14,
            color: i < index
                ? PublicDemoFacePalette.working
                : i == index
                ? PublicDemoNextActionCard.orange
                : Colors.black38,
          ),
          const SizedBox(width: 2),
          Text(
            step,
            style: TextStyle(
              fontSize: 12,
              fontWeight: i == index ? FontWeight.w800 : FontWeight.w500,
              color: i <= index ? Colors.black87 : Colors.black45,
            ),
          ),
        ],
      ],
    ),
  );
}

/// ホームのオフィスの机に座る人（Owner決定 2026-12-17: ちびキャラ）.
/// 社員（[faces]）のあとに、総務のひより・営業担当・入社前の人（[staff]）.
class PublicDemoHomeRoster {
  const PublicDemoHomeRoster({
    required this.faces,
    this.staff = const [],
    this.stage = PublicDemoOfficeStage.oneRoom,
    this.headcount = 0,
    this.joiningCount = 0,
    this.waitingIds = const {},
    this.returnDay,
    this.board = PublicDemoDispatchBoard.empty,
    this.gatheredIds = const {},
    this.cert = PublicDemoCertWall.none,
  });

  /// Pマーク／ISMSの額縁（Owner決定 2026-12-20）: 取得済み・審査中のとき壁に飾る.
  final PublicDemoCertWall cert;

  /// オフィスの机に座る社員（待機・営業・帰社日に集まった人）。客先に出て
  /// いる人（参画中・参画決定）は座らず、[board]（ホワイトボード）に載る.
  final List<PublicDemoFaceDisplay> faces;

  /// 出向先ボード（Owner決定 2026-12-18）: 参画中・参画決定の人.
  final PublicDemoDispatchBoard board;

  /// 帰社日で、客先から会社に集まっている参画中の人.
  final Set<String> gatheredIds;

  /// 帰社日（2026-12-17）: 今月の方針の札（決められない月は null）.
  final PublicDemoReturnDayStatus? returnDay;

  /// 社員以外でオフィスにいる人（総務・営業担当・入社前）.
  final List<PublicDemoOfficeMember> staff;

  /// オフィス4段階: 今のオフィスと人数.
  final PublicDemoOfficeStage stage;
  final int headcount;

  /// [headcount] のうち、まだ入社していない人（入社予定）.
  final int joiningCount;

  /// 判断待ちの人（吹き出しと「！」）.
  final Set<String> waitingIds;

  static PublicDemoHomeRoster of(
    PublicDemoAggregate aggregate, {
    List<PublicDemoPendingDecision> pending = const [],
  }) {
    final allFaces = PublicDemoFrameDisplay.facesOf(aggregate);
    final gathered = gatheredOf(aggregate);
    final faces = [
      for (final face in allFaces)
        if (seatedInOffice(aggregate, face, gathered)) face,
    ];
    final waiting = {
      for (final decision in pending)
        if (decision.listed) ...[
          if (decision.personId != null) decision.personId!,
          if (decision.engineerId != null) decision.engineerId!,
        ],
    };
    return PublicDemoHomeRoster(
      faces: faces,
      board: PublicDemoDispatchBoard.of(aggregate, decisionIds: waiting),
      gatheredIds: gathered,
      staff: staffOf(
        aggregate,
        // 客先に出ている人は入社前の行（[staffOf]）に重ねて出さない.
        engineerIds: {for (final f in allFaces) f.engineerId},
      ),
      stage: aggregate.officeStage,
      headcount: aggregate.officeHeadcount,
      joiningCount: aggregate.officeBreakdown.joining,
      returnDay: PublicDemoReturnDayStatus.of(aggregate),
      waitingIds: waiting,
      cert: PublicDemoCertWall.of(aggregate),
    );
  }

  /// 帰社日（強制・任意）の今月、会社に来ている参画中の人.
  /// オンライン併用は画面越しなので集めない. 帰社日がない月・方針が未定の
  /// 月・廃止は空.
  static Set<String> gatheredOf(PublicDemoAggregate aggregate) {
    if (!aggregate.returnDayActive) return const {};
    final policy = aggregate.returnDayPolicy;
    if (policy != PublicDemoReturnDayPolicy.forced &&
        policy != PublicDemoReturnDayPolicy.voluntary) {
      return const {};
    }
    return {
      for (final person in aggregate.returnDayPreview())
        if (person.attends) person.engineerId,
    };
  }

  /// オフィスの机に座るか（Owner決定 2026-12-18）: 待機中と営業（配置転換）の
  /// 社員だけ. 参画中・参画決定は客先に出ているので座らず、帰社日に集まった
  /// 参画中の人だけ座る.
  static bool seatedInOffice(
    PublicDemoAggregate aggregate,
    PublicDemoFaceDisplay face,
    Set<String> gathered,
  ) {
    if (PublicDemoFrameDisplay.isInSales(aggregate, face.engineerId)) {
      return true;
    }
    return switch (face.workState) {
      PublicDemoFaceState.waiting || PublicDemoFaceState.danger => true,
      PublicDemoFaceState.working => gathered.contains(face.engineerId),
      PublicDemoFaceState.pending => false,
    };
  }

  /// 総務のひより・雇った営業担当・入社を待っている人（[PublicDemoOffice.headcount]
  /// が数える人のうち社員の顔以外）.
  static List<PublicDemoOfficeMember> staffOf(
    PublicDemoAggregate aggregate, {
    required Set<String> engineerIds,
  }) {
    final departed = {
      for (final departure in aggregate.management.departures)
        departure.engineerId,
    };
    return [
      const PublicDemoOfficeMember(
        id: 'hiyori',
        name: 'ひより',
        plate: 'ひより',
        kind: PublicDemoOfficeMemberKind.generalAffairs,
      ),
      if (aggregate.management.salesRepHiredMonth != null)
        PublicDemoOfficeMember(
          id: aggregate.salesRepPersonId,
          name: aggregate.salesRepName,
          kind: PublicDemoOfficeMemberKind.salesRep,
        ),
      for (final member in aggregate.salesTeam.members)
        PublicDemoOfficeMember(
          id: PublicDemoSalesApplicant.personIdFor(member.name),
          name: member.name,
          kind: PublicDemoOfficeMemberKind.salesRep,
        ),
      if (aggregate.management.secondStaffHiredMonth != null)
        PublicDemoOfficeMember(
          id: 'second-staff',
          name: aggregate.management.secondStaffKind?.label ?? '営業',
          kind: PublicDemoOfficeMemberKind.salesRep,
        ),
      for (final applicant in aggregate.workflow.applicants)
        if ((applicant.hasJoined || PublicDemoOffice.isCommitted(applicant)) &&
            !engineerIds.contains(applicant.id) &&
            !departed.contains(applicant.id) &&
            !aggregate.workflow.engineers.any((e) => e.id == applicant.id))
          PublicDemoOfficeMember(
            id: applicant.id,
            name: applicant.name,
            kind: applicant.hasJoined
                ? PublicDemoOfficeMemberKind.newcomer
                : PublicDemoOfficeMemberKind.joining,
          ),
    ];
  }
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
    this.forcedLabels = const [],
    this.alerts = const [],
    this.roster,
    this.onOpenPeople,
    this.onOpenPerson,
    this.onOpenOffice,
    this.onOpenReturnDay,
    this.onOpenBoard,
    this.onOpenCert,
    this.newsStrip,
    this.cashRoad,
    this.mission,
    this.monthReady = true,
    this.glowNext = false,
    this.glowMonth = false,
    this.glowRequired = false,
    this.blockReason,
    this.terminal = false,
    this.requiredCount = 0,
    this.requiredUrgent = false,
    this.carryCount = 0,
    this.onOpenCarry,
    this.business = const [],
    this.cardUnlisted = false,
  });

  /// ミッションのカードが判断の一覧にないもの（提案できない理由）を出している.
  /// そのときは、1件でも判断があれば「ほかの判断」の行を出す.
  final bool cardUnlisted;

  /// 事業の入口（受託案件・自社開発。2026-12-22 指摘5）: 条件に届く前から
  /// ホームに出し、開く条件と今の到達度を見せる.
  final List<PublicDemoBusinessEntry> business;

  final PublicDemoNextActionData? next;

  /// 倒産・3月資金不足など終了状態か. true のあいだは倒産カードだけを見せ、
  /// 案件ミッション・判断・ニュース・オフィスなどの他導線を一切出さない.
  final bool terminal;

  /// 今月の必須（カードの枚数. 同じ区分は1件）.
  final int requiredCount;

  /// 必須の中に、月を進める前に決める判断か期限の契約更新がある.
  final bool requiredUrgent;

  /// 任意・繰越の件数（判断1つずつの数）.
  final int carryCount;
  final VoidCallback? onOpenCarry;

  /// 1年目のガイド: 今月のミッション（題と進み具合）.
  final PublicDemoMonthMission? mission;

  /// 今月のミッションが済んだ（月を進めるボタンを青くする）.
  final bool monthReady;

  /// ガイドが光らせるボタン.
  final bool glowNext;
  final bool glowMonth;
  final bool glowRequired;

  /// 月を進められない理由（[forcedLabels] より先に、月を進めるボタンの上に出す）.
  final String? blockReason;

  /// 判断待ちの件数（今月のミッションのカードの1件を含む）.
  final int otherCount;
  final VoidCallback onNext;
  final VoidCallback onOpenOthers;
  final String? monthLabel;

  /// Every pending decision (for the warning above the month button).
  /// 未決定の判断の短い名前（同じ種類は1つにまとめる）.
  final List<String> pendingLabels;

  /// 強制判断（Owner決定 2026-12-19）: 月を進める前に必ず決める判断の短い名前.
  final List<String> forcedLabels;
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

  /// 帰社日の札を押したとき（帰社日シート）.
  final VoidCallback? onOpenReturnDay;

  /// 壁のホワイトボード（出向先ボード）を押したとき.
  final VoidCallback? onOpenBoard;

  /// 壁のPマーク／ISMSの額縁を押したとき（Owner決定 2026-12-20）.
  final VoidCallback? onOpenCert;

  /// 業界ニュース（Owner決定 2026-12-20）: 今のニュースと影響の常駐1行
  /// （null なら出さない）.
  final Widget? newsStrip;

  /// 序盤の資金繰り（2026-12-21）: 参画決定→稼働→入金の「お金の道」
  /// （null なら出さない）. [PublicDemoCashRoad].
  final Widget? cashRoad;

  /// 2026-12-20 テストプレイ: 月を進めるボタン（と未決定の警告）は常に下に
  /// 固定する。判断の件数が増えても、押し出されて画面の外に出ない。判断は
  /// ホームに積まず、「判断がN件あります」から1件ずつ処理する.
  @override
  Widget build(BuildContext context) => Column(
    key: const Key('public-demo-home-view'),
    children: [
      Expanded(
        child: LayoutBuilder(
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
                child: IntrinsicHeight(
                  child: _content(
                    context,
                    compact:
                        cashRoad != null &&
                        constraints.maxHeight <
                            PublicDemoHomeMetrics.compactBelowViewport,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (!terminal) _monthArea(context),
    ],
  );

  Widget _content(BuildContext context, {required bool compact}) {
    final scheme = Theme.of(context).colorScheme;
    if (terminal) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...alerts],
        ),
      );
    }
    // 序盤の選択肢を絞る（Owner決定 2026-12-16）: ホームはオフィスの絵が主役。
    // 今月のミッション1件と「ほかの判断」の入口だけを出し、説明カード（山場・
    // 見込み・みんなの様子）は出さない。360×800 でスクロールしない.
    final gap = compact ? 3.0 : 6.0;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: compact ? 4 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...alerts,
          if (newsStrip case final strip?) ...[strip, SizedBox(height: gap)],
          Expanded(
            child: PublicDemoOfficePicture(
              faces: roster?.faces ?? const [],
              staff: roster?.staff ?? const [],
              stage: roster?.stage ?? PublicDemoOfficeStage.oneRoom,
              headcount: roster?.headcount ?? 0,
              joiningCount: roster?.joiningCount ?? 0,
              waitingIds: roster?.waitingIds ?? const {},
              onTap: onOpenPeople,
              onOpenPerson: onOpenPerson,
              onOpenOffice: onOpenOffice,
              returnDay: roster?.returnDay,
              onOpenReturnDay: onOpenReturnDay,
              board: roster?.board ?? PublicDemoDispatchBoard.empty,
              onOpenBoard: onOpenBoard,
              cert: roster?.cert ?? PublicDemoCertWall.none,
              onOpenCert: onOpenCert,
            ),
          ),
          SizedBox(height: compact ? 4 : 8),
          if (next case final next?)
            PublicDemoNextActionCard(
              data: next,
              onPressed: onNext,
              missionTitle: mission?.title,
              missionDone: mission?.done ?? false,
              steps: mission?.decision?.id == next.decision.id
                  ? mission!.steps
                  : const [],
              stepIndex: mission?.stepIndex ?? 0,
              glow: glowNext,
              compact: compact,
            )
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
          // 現金の見込みのカードも、吹き出しが覆ってはいけない場所（2026-12-22）.
          // ミッションのカードの下に置き、吹き出しが上から指しても覆わない.
          if (cashRoad case final road?) ...[
            SizedBox(height: gap),
            PublicDemoCashRoadDensity(compact: compact, child: road),
          ],
          // 解放カード（受託案件・自社開発の札）は、吹き出しが覆ってはいけない
          // 場所（2026-12-25 テストプレイ夜の回）。吹き出しはミッションの上に
          // 出るので、札はミッションより下に置く.
          if (business.isNotEmpty) ...[
            SizedBox(height: gap),
            PublicDemoBusinessRow(entries: business),
          ],
          if (carryCount > 0 ||
              (requiredCount > 0 &&
                  (glowRequired || otherCount > (cardUnlisted ? 0 : 1)))) ...[
            SizedBox(height: gap),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: publicDemoScaledMaxHeight(
                  context,
                  PublicDemoHomeMetrics.decisionRowMaxHeight,
                ),
              ),
              // 2026-12-28: 「今月の必須」と「任意・繰越」を並べて、どちらも
              // 埋もれないようにする.
              child: Row(
                children: [
                  if (requiredCount > 0)
                    Expanded(
                      child: PublicDemoGuideGlow(
                        active: glowRequired,
                        radius: 10,
                        child: _decisionButton(
                          context,
                          key: 'public-demo-more-decisions',
                          labelKey: 'public-demo-decisions-label',
                          countKey: 'public-demo-decisions-count',
                          count: requiredCount,
                          unit: '枚',
                          label: '今月の必須',
                          color: requiredUrgent
                              ? PublicDemoFacePalette.danger
                              : scheme.primary,
                          onTap: onOpenOthers,
                        ),
                      ),
                    ),
                  if (requiredCount > 0 && carryCount > 0)
                    const SizedBox(width: 6),
                  if (carryCount > 0)
                    Expanded(
                      child: _decisionButton(
                        context,
                        key: 'public-demo-carry-decisions',
                        labelKey: 'public-demo-carry-label',
                        countKey: 'public-demo-carry-count',
                        count: carryCount,
                        unit: '件',
                        label: '任意・繰越',
                        color: Colors.black54,
                        onTap: onOpenCarry,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _decisionButton(
    BuildContext context, {
    required String key,
    required String labelKey,
    required String countKey,
    required int count,
    required String unit,
    required String label,
    required Color color,
    required VoidCallback? onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: Key(key),
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(10),
                ),
                // 「枚」はカードの数、「件」は判断の数（数字だけでは区別できない）.
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$count',
                      key: Key(countKey),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      unit,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  key: Key(labelKey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  static String _forcedWarningText(List<String> forcedLabels) {
    final cleaned = [
      for (final label in forcedLabels)
        label.endsWith('を決める')
            ? label.substring(0, label.length - 'を決める'.length)
            : label.endsWith('を査定する')
            ? '${label.substring(0, label.length - 'を査定する'.length)}の査定'
            : label,
    ];
    return '${cleaned.join('・')}を決めてから月を進めます';
  }

  Widget _monthArea(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (monthLabel == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (blockReason != null ||
              pendingLabels.isNotEmpty ||
              forcedLabels.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              // 1行に収める（ホーム中央の「みんなの様子」の高さを削らない）.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  // Owner実プレイ指摘: 何が未決定かを書く.
                  blockReason ??
                      (forcedLabels.isNotEmpty
                          ? _forcedWarningText(forcedLabels)
                      : '未決定（${pendingLabels.length <= 3 ? pendingLabels.join('・') : '${pendingLabels.take(3).join('・')}ほか${pendingLabels.length - 3}種'}）は今月見送り'),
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
          PublicDemoGuideGlow(
            active: glowMonth,
            radius: 28,
            child: SizedBox(
              height: PublicDemoHomeMetrics.monthButtonHeight,
              child: FilledButton(
                key: const Key('public-demo-monthly-primary-cta'),
                onPressed: onAdvanceMonth,
                // レビュー反映: ミッションが済むまでは控えめ（白地に青枠）.
                style: monthReady
                    ? null
                    : FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: scheme.primary,
                        side: BorderSide(color: scheme.primary, width: 1.5),
                      ),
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
          ),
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
///
/// 件数の数え方（2026-12-29）: 「件」は判断1つずつの数、カード（束）は「枚」。
/// ホームの「今月の必須」と下部ナビのバッジはカードの数、「任意・繰越」は判断の
/// 数。この一覧の題名は両方を出す。
/// [groups] を渡すと、束ねた区分は1行（「継続の確認（2件）」）で出し、押すと
/// その束の先頭の判断を開く。渡さなければ [decisions] を1件ずつ出す.
Future<PublicDemoPendingDecision?> showPublicDemoPendingListSheet(
  BuildContext context,
  List<PublicDemoPendingDecision> decisions, {
  List<PublicDemoDecisionGroup>? groups,
}) {
  final rows = groups != null
      ? [
          for (final g in groups)
            (
              id: g.id,
              focus: g.focus,
              title: g.title,
              detail: g.detail,
              cost: g.isSingle ? g.focus.costLabel : '${g.count}件',
              single: g.isSingle,
              members: g.isSingle
                  ? const <PublicDemoPendingDecision>[]
                  : g.members,
            ),
        ]
      : [
          for (final d in decisions)
            (
              id: d.id,
              focus: d,
              title: d.title,
              detail: d.detail,
              cost: d.costLabel,
              single: true,
              members: const <PublicDemoPendingDecision>[],
            ),
        ];
  final memberRows = rows.fold<int>(0, (n, r) => n + r.members.length);
  final decisionCount = rows.fold<int>(
    0,
    (n, r) => n + (r.members.isEmpty ? 1 : r.members.length),
  );
  final height = MediaQuery.sizeOf(context).height;
  const rowHeight = 58.0;
  const chrome = 24.0 + 30.0 + 14.0; // つまみ・見出し・下の余白.
  const maxSize = PublicDemoPendingListSheet.maxSize;
  final fit = height > 0
      ? ((chrome + rows.length * rowHeight + memberRows * 34.0) / height).clamp(
          0.25,
          maxSize,
        )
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
                decisionCount == rows.length
                    ? '判断待ち $decisionCount件'
                    : '判断待ち ${rows.length}枚（$decisionCount件）',
                key: const Key('public-demo-pending-list-title'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (decisionCount != rows.length)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  '「枚」はカードの数、「件」は判断の数です。',
                  style: TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
              ),
            for (final row in rows) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: Theme.of(sheetContext).colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: Key('public-demo-decision-row-${row.id}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(sheetContext).pop(row.focus),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          if (row.single && row.focus.personId != null)
                            PublicDemoFace(
                              personId: row.focus.personId!,
                              size: 36,
                            )
                          else
                            Icon(
                              PublicDemoNextActionData.iconFor(row.focus.kind),
                              size: 30,
                              color: PublicDemoNextActionCard.orange,
                            ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  row.detail,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            publicDemoCostChipText(row.cost),
                            style: const TextStyle(fontSize: 12),
                          ),
                          const Icon(Icons.chevron_right, size: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // 束の中の判断は、束の行の下に小さく並べて1件ずつも選べる（件数は束の数のまま）.
              for (final member in row.members)
                Padding(
                  padding: const EdgeInsets.only(left: 28, bottom: 4),
                  child: InkWell(
                    key: Key('public-demo-decision-row-${member.id}'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => Navigator.of(sheetContext).pop(member),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              member.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          const Icon(Icons.chevron_right, size: 16),
                        ],
                      ),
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

/// [showPublicDemoPendingListSheet] の大きさの上限.
abstract final class PublicDemoPendingListSheet {
  static const double maxSize = 0.9;
}

/// 序盤の選択肢を絞る（Owner決定 2026-12-16）: ホームの主役のオフィスの絵.
///
/// ちびキャラ（Owner決定 2026-12-17）: 社員は顔のアイコンではなく、机に座る
/// 2頭身の全身の絵で並べる. 総務（ひより）・営業担当・入社前の人も顔のある絵.
/// 人数（オフィスの段階の机の数）が増えたら小さくして並べ、名札は姓だけ、
/// 状態は絵の縁取りの色、吹き出しと「！」は判断待ちの人だけ. 押すと社員タブ
/// （社員なら、その人の判断）を開く.
class PublicDemoOfficePicture extends StatelessWidget {
  const PublicDemoOfficePicture({
    super.key,
    required this.faces,
    this.staff = const [],
    this.stage = PublicDemoOfficeStage.oneRoom,
    this.headcount = 0,
    this.joiningCount = 0,
    this.waitingIds = const {},
    this.onTap,
    this.onOpenPerson,
    this.onOpenOffice,
    this.returnDay,
    this.onOpenReturnDay,
    this.board = PublicDemoDispatchBoard.empty,
    this.onOpenBoard,
    this.cert = PublicDemoCertWall.none,
    this.onOpenCert,
  });

  /// 壁に飾るPマーク／ISMSの額縁（Owner決定 2026-12-20）.
  final PublicDemoCertWall cert;
  final VoidCallback? onOpenCert;

  /// 壁のホワイトボード（出向先ボード）に並べる、客先に出ている人.
  final PublicDemoDispatchBoard board;
  final VoidCallback? onOpenBoard;

  /// 机に座っている社員（待機・営業・帰社日に集まった人）.
  final List<PublicDemoFaceDisplay> faces;

  /// 帰社日（2026-12-17）: 右上の札（null なら出さない）.
  final PublicDemoReturnDayStatus? returnDay;
  final VoidCallback? onOpenReturnDay;

  /// 社員以外でオフィスにいる人（総務・営業担当・入社前）. 社員のあとに座る.
  final List<PublicDemoOfficeMember> staff;

  /// オフィス4段階: 今のオフィス（部屋の広さと机の数）.
  final PublicDemoOfficeStage stage;

  /// オフィスの席を使う人数（社員・総務・営業担当・入社予定）.
  final int headcount;

  /// [headcount] のうち入社予定（まだ入社していない人）. 札に内数として出す.
  final int joiningCount;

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
  static double roomWidthFactor(PublicDemoOfficeStage stage) => switch (stage) {
    PublicDemoOfficeStage.oneRoom => 0.62,
    PublicDemoOfficeStage.smallOffice => 0.76,
    PublicDemoOfficeStage.stationOffice => 0.9,
    PublicDemoOfficeStage.buildingFloor => 1.0,
  };

  /// 机の並び（列の数）. 定員の机が部屋（[roomWidth]×[height]）に入るうち、
  /// 絵がいちばん大きくなる列の数（空白を大きくしない）.
  static int deskColumns(
    PublicDemoOfficeStage stage, {
    required double roomWidth,
    required double height,
  }) {
    var best = 1;
    var bestSize = 0.0;
    for (var columns = 2; columns <= math.min(stage.capacity, 6); columns++) {
      final size = _fit(stage, columns, roomWidth: roomWidth, height: height);
      if (size > bestSize + 0.5) {
        best = columns;
        bestSize = size;
      }
    }
    return best;
  }

  /// 机の列の数（[columns] ずつ、端数の列は奥）.
  static int deskRows(PublicDemoOfficeStage stage, int columns) =>
      (stage.capacity / columns).ceil();

  /// ちびキャラの高さの上限. 人数が増えたら小さくする.
  static double faceSizeFor(int people) => switch (people) {
    <= 4 => 150,
    <= 8 => 118,
    <= 12 => 96,
    _ => 80,
  };

  /// 机の行が上下に重なってよい割合（絵の上の空いたところに奥の机が入る）.
  /// 奥の人の名札が手前の人の頭の上に来る深さ.
  static const double rowOverlap = 0.15;

  /// 机ごとの絵の左右のはみ出し（絵の左右の空いたところが隣に重なる）.
  static const double columnOverlap = 0.14;

  /// 1列おきに右へずらす量（絵の幅に対する割合）. 奥の人の名札が手前の人の
  /// 頭（吹き出し）と重ならず、机が斜めに並ぶ.
  static const double rowStagger = 0.16;

  /// 部屋の上の段階の札の高さ.
  static const double chipHeight = 24;

  /// 壁のホワイトボード（出向先ボード）の位置と高さ. 札の下に掛け、机の列は
  /// その下から始める（絵が重ならない）.
  static const double boardTop = chipHeight + 6;
  static const double boardHeight = 46;

  /// 絵の高さがこれより低い（資金不足の案内などで狭い）ときは、ホワイト
  /// ボードを見出しの1行だけにして、机の絵を潰さない.
  static const double compactBoardBelow = 200;
  static const double compactBoardHeight = 26;

  static double boardHeightFor(double height) =>
      height < compactBoardBelow ? compactBoardHeight : boardHeight;

  /// 上の札とホワイトボードが占める高さ.
  static double topReserveFor(double height) =>
      boardTop + boardHeightFor(height) + 4;

  static double _fit(
    PublicDemoOfficeStage stage,
    int columns, {
    required double roomWidth,
    required double height,
  }) {
    final rows = deskRows(stage, columns);
    // 机の幅は絵の幅÷(1+はみ出し). 2列以上なら1列おきに [rowStagger] ずらす.
    final widthUnits =
        columns / (1 + columnOverlap) + (rows > 1 ? rowStagger : 0);
    final byWidth = roomWidth / widthUnits / PublicDemoChibiLayout.aspect;
    // rows 行が (1-overlap) ずつ重なって [height - chip] に入る.
    final byHeight =
        (height - topReserveFor(height)) / (1 + (rows - 1) * (1 - rowOverlap));
    return math.min(byWidth, byHeight);
  }

  /// 部屋に入る絵の高さ（建物 [width]×[height]、[people] 人）.
  static double figureHeightFor({
    required PublicDemoOfficeStage stage,
    required double width,
    required double height,
    required int people,
  }) {
    final roomWidth = width * roomWidthFactor(stage);
    final columns = deskColumns(stage, roomWidth: roomWidth, height: height);
    return math.max(
      24,
      math.min(
        faceSizeFor(people),
        _fit(stage, columns, roomWidth: roomWidth, height: height),
      ),
    );
  }

  /// 机の座席の並び（前の列から埋める）. [index] 番目の人の座る列と行.
  /// 行0がいちばん奥. 端数の列は奥に置き、左右の真ん中に寄せる.
  static ({int row, int column, int columnsInRow}) seatOf(
    PublicDemoOfficeStage stage,
    int index, {
    required int columns,
  }) {
    final rows = deskRows(stage, columns);
    final frontRow = index ~/ columns;
    final row = rows - 1 - frontRow;
    final remainder = stage.capacity - (rows - 1) * columns;
    final columnsInRow = row == 0 ? remainder : columns;
    return (row: row, column: index % columns, columnsInRow: columnsInRow);
  }

  List<PublicDemoOfficeMember> get _members => [
    for (final face in faces) PublicDemoOfficeMember.engineer(face),
    for (final member in staff)
      if (!faces.any((f) => f.engineerId == member.id)) member,
  ];

  @override
  Widget build(BuildContext context) => PublicDemoNoIntrinsicHeight(
    minHeight: PublicDemoHomeMetrics.officeMinHeight,
    child: Semantics(
      button: onTap != null,
      label: 'オフィス',
      child: Material(
        key: const Key('public-demo-office-picture'),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        color: PublicDemoOfficeRoomPainter.wall,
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
    final members = _members;
    final occupants = math.min(
      stage.capacity,
      math.max(headcount, members.length),
    );
    final figure = figureHeightFor(
      stage: stage,
      width: width,
      height: height,
      people: occupants,
    );
    final figureWidth = figure * PublicDemoChibiLayout.aspect;
    final columns = deskColumns(stage, roomWidth: roomWidth, height: height);
    final rows = deskRows(stage, columns);
    final rowStep = figure * (1 - rowOverlap);
    // 机の列の全体の高さ. 余りは上（壁）と下に分けて、空白を大きくしない.
    final block = figure + (rows - 1) * rowStep;
    final topReserve = topReserveFor(height);
    final spare = math.max(0.0, height - topReserve - block);
    final blockTop = topReserve + spare * 0.6;
    final wallHeight = math.max(
      topReserve + 10,
      math.min(height * 0.45, blockTop + figure * 0.42),
    );
    final full = headcount >= stage.capacity;
    final seats = <({int row, Widget child})>[];
    final overlays = <Widget>[];
    // 隣の机との中心の間隔. 名札の幅はこれを超えない（超えると名札どうしが
    // 重なっていた）.
    final cell = figureWidth / (1 + columnOverlap);
    final plates = <Rect>[];
    final bubbles = <({String id, Rect rect})>[];
    for (var index = 0; index < stage.capacity; index++) {
      final seat = seatOf(stage, index, columns: columns);
      final stagger = rows > 1 ? figureWidth * rowStagger : 0.0;
      final gridLeft = roomLeft + (roomWidth - (cell * columns + stagger)) / 2;
      // 手前から数えて奇数の列だけ右へずらす.
      final shifted = (rows - 1 - seat.row).isOdd;
      final rowLeft =
          gridLeft +
          (shifted ? stagger : 0) +
          cell * (columns - seat.columnsInRow) / 2;
      final centerX = rowLeft + cell * (seat.column + 0.5);
      final top = blockTop + seat.row * rowStep;
      final member = index < members.length ? members[index] : null;
      final left = centerX - figureWidth / 2;
      if (member != null) {
        final plate = plateRect(member, left, top, figure, cell);
        plates.add(plate);
        overlays.add(_nameplate(member, plate, figure));
        if (waitingIds.contains(member.id)) {
          bubbles.add((id: member.id, rect: bubbleRect(left, top, figure)));
        }
      }
      seats.add((
        row: seat.row,
        child: Positioned(
          left: left,
          top: top,
          width: figureWidth,
          height: figure,
          child: member == null
              ? _emptyDesk(occupied: false, size: figure)
              : _seat(member, figure),
        ),
      ));
    }
    // 「！」は名札を避けて置く（全員の名札の位置が決まってから）.
    for (final bubble in bubbles) {
      final rect = clearOfPlates(bubble.rect, plates);
      overlays.add(
        Positioned(
          key: Key('public-demo-office-bubble-${bubble.id}'),
          left: rect.left,
          top: rect.top,
          child: IgnorePointer(child: _bubble(figure)),
        ),
      );
    }
    // 奥の列から描く（手前の人が前に重なる）.
    seats.sort((a, b) => a.row.compareTo(b.row));
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.hardEdge,
      children: [
        // 部屋の左右も壁と床でつなげ、灰色の帯を出さない.
        Positioned.fill(
          child: CustomPaint(
            painter: PublicDemoOfficeRoomPainter(
              stage: stage,
              wallHeight: wallHeight,
              windows: false,
            ),
          ),
        ),
        Positioned(
          left: roomLeft,
          top: 0,
          width: roomWidth,
          height: height,
          child: CustomPaint(
            key: Key('public-demo-office-room-${stage.level}'),
            painter: PublicDemoOfficeRoomPainter(
              stage: stage,
              wallHeight: wallHeight,
            ),
          ),
        ),
        // 壁のホワイトボード（出向先ボード）. 机の人は手前に座る.
        _board(roomLeft: roomLeft, roomWidth: roomWidth, height: height),
        for (final seat in seats) seat.child,
        // 名札と吹き出しは絵の上にまとめて描く（手前の人に隠れない）.
        ...overlays,
        // 段階の札は左上、帰社日の札は建物の右上（絵の高さは変えない）. 1つの
        // 行にして、札どうしが重ならないようにする（狭いときは段階の札を縮める）.
        Positioned(
          // 入社予定の内数があると長くなるので、建物の左端まで使う.
          left: joiningCount > 0 ? 6 : roomLeft + 6,
          right: 6,
          top: 5,
          // 札の段の高さは固定（下のホワイトボードの位置が決まっている）.
          // 文字を大きくすると札が伸びてボードに被っていたので、段の高さに
          // 収め、入らない分は札を縮める.
          height: chipHeight,
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _stageChip(full),
                  ),
                ),
              ),
              if (returnDay case final status?) ...[
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: PublicDemoReturnDayChip(
                      status: status,
                      onTap: onOpenReturnDay,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 部屋の壁に掛けたホワイトボード. 段階の札・帰社日の札の下に置く.
  Widget _board({
    required double roomLeft,
    required double roomWidth,
    required double height,
  }) {
    final boardH = boardHeightFor(height);
    // Pマーク／ISMSの額縁は、ホワイトボードの右隣に掛ける（取得・審査中だけ）.
    return Positioned(
      left: roomLeft + roomWidth * 0.06,
      width: roomWidth * 0.88,
      top: boardTop,
      height: boardH,
      child: Row(
        children: [
          Expanded(
            child: PublicDemoWhiteboard(board: board, onTap: onOpenBoard),
          ),
          if (!cert.isEmpty) ...[
            const SizedBox(width: 6),
            PublicDemoCertFrame(wall: cert, side: boardH, onTap: onOpenCert),
          ],
        ],
      ),
    );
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
          '${stage.label} $headcount/${stage.capacity}人'
          '${joiningCount > 0 ? '（入社予定$joiningCount含む）' : ''}',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: full ? Colors.white : Colors.black87,
          ),
        ),
      ),
    ),
  );

  /// 空いている机. 人数に入っているが絵のない人（[occupied]）は人の形を置く.
  Widget _emptyDesk({required bool occupied, required double size}) => Stack(
    clipBehavior: Clip.none,
    children: [
      const Positioned.fill(
        child: Opacity(
          opacity: 0.85,
          child: CustomPaint(painter: PublicDemoEmptyDeskPainter()),
        ),
      ),
      if (occupied)
        Positioned(
          left: size * 0.06,
          top: size * 0.18,
          child: Icon(
            Icons.person,
            size: size * 0.42,
            color: const Color(0xFF90A4AE),
          ),
        ),
    ],
  );

  /// 縁取りの色: 社員は状態の色、ほかの人は白.
  static Color outlineOf(PublicDemoOfficeMember member) =>
      switch (member.face) {
        final PublicDemoFaceDisplay face => PublicDemoFacePalette.ring(
          face.ring,
        ),
        null => Colors.white,
      };

  static String semanticsOf(PublicDemoOfficeMember member) =>
      switch (member.kind) {
        PublicDemoOfficeMemberKind.engineer =>
          '${member.name}・${stateLabel(member.face!)}',
        PublicDemoOfficeMemberKind.generalAffairs => '${member.name}・総務',
        PublicDemoOfficeMemberKind.salesRep => '${member.name}・営業担当',
        PublicDemoOfficeMemberKind.newcomer => '${member.name}・社員',
        PublicDemoOfficeMemberKind.joining => '${member.name}・入社予定',
      };

  static double _plateFontSize(double size) =>
      size >= 100 ? 12.0 : (size >= 70 ? 10.5 : 9.0);

  /// [member] の名札の場所（机の前）. 幅は机の間隔 [cell] を超えない.
  /// 名札はこの中に収め、入らない長い姓は縮める（切らない）.
  Rect plateRect(
    PublicDemoOfficeMember member,
    double left,
    double top,
    double size,
    double cell,
  ) {
    final width = size * PublicDemoChibiLayout.aspect;
    final fontSize = _plateFontSize(size);
    final plateWidth = math.max(12.0, math.min(size * 0.9, cell - 2));
    final lines = member.kind == PublicDemoOfficeMemberKind.joining ? 2 : 1;
    return Rect.fromLTWH(
      left + width * PublicDemoChibiLayout.plateX - plateWidth / 2,
      top + size * PublicDemoChibiLayout.plateY - fontSize * 0.8,
      plateWidth,
      lines * (fontSize * 1.15 + 4),
    );
  }

  /// 判断待ちの吹き出し（頭の左上）の場所.
  static Rect bubbleRect(double left, double top, double size) {
    final width = size * PublicDemoChibiLayout.aspect;
    final bubble = _bubbleSize(size);
    return Rect.fromLTWH(
      left + width * PublicDemoChibiLayout.bubbleX - bubble / 2,
      top + size * PublicDemoChibiLayout.bubbleY - bubble / 2,
      bubble,
      bubble,
    );
  }

  /// [bubble] が名札（たいてい奥の列の人のもの）に被るときは、名札の上へ
  /// 逃がす.
  static Rect clearOfPlates(Rect bubble, List<Rect> plates) {
    var rect = bubble;
    // 下の名札から順に見れば、上へ逃がした先の名札も拾える.
    for (final plate in [...plates]..sort((a, b) => b.top.compareTo(a.top))) {
      if (rect.overlaps(plate)) {
        rect = rect.shift(Offset(0, plate.top - rect.bottom));
      }
    }
    return rect.top < 0 ? rect.shift(Offset(0, -rect.top)) : rect;
  }

  Widget _nameplate(PublicDemoOfficeMember member, Rect rect, double size) {
    final fontSize = _plateFontSize(size);
    return Positioned(
      key: Key('public-demo-office-plate-${member.id}'),
      left: rect.left,
      width: rect.width,
      top: rect.top,
      height: rect.height,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: member.kind == PublicDemoOfficeMemberKind.joining
                ? _joiningPlate(member, fontSize)
                : _plate(member.plate ?? surnameOf(member.name), fontSize),
          ),
        ),
      ),
    );
  }

  /// 入社予定の人の名札: 姓の下に「入社予定」（まだ会社にいないと分かる）.
  Widget _joiningPlate(PublicDemoOfficeMember member, double fontSize) =>
      Column(
        key: Key('public-demo-office-joining-${member.id}'),
        mainAxisSize: MainAxisSize.min,
        children: [
          _plate(surnameOf(member.name), fontSize),
          _plate('入社予定', math.max(8.0, fontSize - 1.5)),
        ],
      );

  Widget _seat(PublicDemoOfficeMember member, double size) {
    final asset = PublicDemoPortraits.officeChibiFor(member.id);
    final outline = outlineOf(member);
    final width = size * PublicDemoChibiLayout.aspect;
    Widget fallback() => Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: _emptyDesk(occupied: false, size: size)),
        Positioned(
          left: size * 0.04,
          top: size * 0.12,
          child: PublicDemoFace(
            personId: member.id,
            mouth: member.face?.mood.mouth ?? PublicDemoMouth.smile,
            ring: member.face?.ring ?? PublicDemoFaceRing.working,
            ringColor: member.face == null ? outline : null,
            size: size * 0.46,
          ),
        ),
      ],
    );
    final child = Semantics(
      label: semanticsOf(member),
      child: asset == null
          ? SizedBox(width: width, height: size, child: fallback())
          : Align(
              alignment: Alignment.bottomCenter,
              child: PublicDemoOutlinedChibi(
                asset: asset,
                height: size,
                color: outline,
                errorBuilder: (_, _, _) =>
                    SizedBox(width: width, height: size, child: fallback()),
              ),
            ),
    );
    // 入社予定の人は薄く描き、社員と見分けられるようにする.
    if (member.kind == PublicDemoOfficeMemberKind.joining) {
      return Opacity(opacity: 0.5, child: child);
    }
    if (member.kind != PublicDemoOfficeMemberKind.engineer) return child;
    return GestureDetector(
      key: Key('public-demo-office-face-${member.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: onOpenPerson == null ? null : () => onOpenPerson!(member.id),
      child: child,
    );
  }

  /// 机の前の名札（姓だけ）.
  static Widget _plate(String text, double fontSize) => Container(
    padding: EdgeInsets.symmetric(horizontal: fontSize * 0.4, vertical: 1),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF4DF),
      borderRadius: BorderRadius.circular(3),
      border: Border.all(color: const Color(0xFFB98A55), width: 1),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.clip,
      softWrap: false,
      style: TextStyle(
        fontSize: fontSize,
        height: 1.15,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF4E342E),
      ),
    ),
  );

  static double _bubbleSize(double figure) => math.max(16.0, figure * 0.2);

  /// 判断待ちの人だけに出す吹き出し（「！」）.
  static Widget _bubble(double figure) {
    final size = _bubbleSize(figure);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: PublicDemoNextActionCard.orange, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 2)],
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


/// ホームの「事業」の入口1つ（受託案件／自社開発）.
class PublicDemoBusinessEntry {
  const PublicDemoBusinessEntry({
    required this.id,
    required this.icon,
    required this.title,
    required this.status,
    required this.locked,
    required this.onTap,
    this.glow = false,
    this.attention = false,
  });

  /// キー用の名前（'contract-work' / 'in-house'）.
  final String id;
  final IconData icon;
  final String title;

  /// 1行の状態（鍵なら開く条件と今の到達度）.
  final String status;
  final bool locked;

  /// ガイドが指している.
  final bool glow;

  /// 依頼が届いている・遅れが出ているなど、押すと決めることがある.
  final bool attention;
  final VoidCallback onTap;
}

/// 受託案件・自社開発の専用入口（ホームに常に出す2つの札）.
class PublicDemoBusinessRow extends StatelessWidget {
  const PublicDemoBusinessRow({super.key, required this.entries});

  final List<PublicDemoBusinessEntry> entries;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      key: const Key('public-demo-business-row'),
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: PublicDemoGuideGlow(
              active: entries[i].glow,
              radius: 10,
              child: Material(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  key: Key('public-demo-business-${entries[i].id}'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: entries[i].onTap,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: entries[i].attention
                            ? PublicDemoFacePalette.danger
                            : scheme.outlineVariant,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          entries[i].locked
                              ? Icons.lock_outline
                              : entries[i].icon,
                          size: 18,
                          color: entries[i].locked
                              ? Colors.black45
                              : scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                entries[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              // 状態は切らさず、幅に合わせて縮める.
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  entries[i].status,
                                  key: Key(
                                    'public-demo-business-${entries[i].id}-status',
                                  ),
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    height: 1.15,
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
