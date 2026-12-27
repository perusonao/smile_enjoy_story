import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_first_ask.dart';
import '../../../game/public_demo/public_demo_hiring_aim.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_decisions.dart';
import 'public_demo_office_decisions.dart';
import 'public_demo_sales_decisions.dart';
import 'public_demo_home_view.dart';

/// 1年目のガイド（Owner決定 2026-12-17、2026-12-18 作り直し）: 吹き出し＋
/// 光るボタン＋矢印.
///
/// 説明カードは増やさず、押すボタンのすぐそばに出すひよりの大きな吹き出しと、
/// そのボタンの発光・矢印で案内する。文は「〇〇するなら、このボタンを押して
/// ください」のように今の画面で押すものを書き、別のタブへ戻らせる文は使わない。強制ではなく、ほかのボタンも押せる。進み具合はゲームの
/// 状態から毎回読み直す（セーブに何も足さないので、オフにしてもオンに
/// 戻せば続きから案内でき、前のセーブもそのまま読める）.
///
/// 8つの案内:
/// 1. 佐藤を案件に提案する
/// 2. 面談に同席する
/// 3. 結果（落ちたら理由1行と、提案し直し）
/// 4. 鈴木を案件に入れる
/// 5. 新しい取引先を開拓する
/// 6. 5月: 創業融資300万円を決める
/// 7. 2人の参画後: 募集・履歴書・面接・採用（1回だけ）
/// 8. 年度末: 企業価値の内訳
///
/// 6月以降は、契約更新・研修・1on1 など「初めての判断」だけ1行添える
/// （[tipFor]）。山場は前の月に1行で予告する.
class PublicDemoGuide {
  const PublicDemoGuide._();

  static const int stepCount = 8;

  /// 光っているボタンを指す決まり文句.
  static const String pressThis = 'このボタンを押してください';

  /// 案内2の文（ホームでも営業タブでも同じ）.
  static String attendTextFor(String name) => '$nameさんの面談に同席するなら、$pressThis';

  static const String satoId = PublicDemoClientBook.firstEngineerId;
  static const String suzukiId = 'eng-02';

  /// 「初めての判断」の1行（6月以降。操作の説明だけで、ミッションの
  /// 繰り返しにはしない）.
  static const Map<PublicDemoDecisionKind, String> tips = {
    PublicDemoDecisionKind.renewal: '契約の期限です。続けるか決めるなら、$pressThis',
    PublicDemoDecisionKind.continuation: '7月以降も続けるか確かめるなら、$pressThis',
    PublicDemoDecisionKind.trainIdle: '待機中の人を研修に出すなら、$pressThis',
    PublicDemoDecisionKind.departureWarning:
        '満足度が下がっています。1on1で話を聞くなら、$pressThis',
    PublicDemoDecisionKind.raise: '昇給の相談です。答えを選ぶなら、$pressThis',
    PublicDemoDecisionKind.summerBonus: '賞与の査定をするなら、$pressThis',
    PublicDemoDecisionKind.officeMove: 'オフィスが満員です。移転先を選ぶなら、$pressThis',
    PublicDemoDecisionKind.partnerStaff:
        '協力会社から人材の紹介です。案件に提案するか選ぶなら、$pressThis',
    PublicDemoDecisionKind.returnDay: '今月の帰社日を決めるなら、$pressThis（前回と同じは1タップ）',
    PublicDemoDecisionKind.salesReview: '営業の評価と給与を決めるなら、$pressThis',
    PublicDemoDecisionKind.welfare: '福利厚生を見直せる月です。段階を選ぶなら、$pressThis',
    PublicDemoDecisionKind.randomEvent: '急な出来事です。対応を選ぶなら、$pressThis',
    PublicDemoDecisionKind.consultation: '社員から相談です。話を聞くなら、$pressThis',
    PublicDemoDecisionKind.vacancy: '急に人が辞めて現場に穴が空きました。代わりを当てるなら、$pressThis',
    PublicDemoDecisionKind.trouble: '社員がトラブルを起こしました。対応を選ぶなら、$pressThis',
    PublicDemoDecisionKind.life: '社員の暮らしに出来事がありました。対応を選ぶなら、$pressThis',
    PublicDemoDecisionKind.contact: '客先の担当者との関係を深めるなら、$pressThis',
    PublicDemoDecisionKind.securityTraining: 'セキュリティ研修を受けさせるなら、$pressThis',
    PublicDemoDecisionKind.replacement: '交代の相談です。答えを選ぶなら、$pressThis',
    PublicDemoDecisionKind.teamProposal: 'そろった人でチーム案件に提案するなら、$pressThis',
    PublicDemoDecisionKind.story: '今月の山場です。判断するなら、$pressThis',
    PublicDemoDecisionKind.idleBlocked: '提案できない理由を見るなら、$pressThis',
  };

  /// 初めての判断の案内を出し始める月（6月）.
  static const int tipsFromMonth = 6;

  /// ガイドが指す [decision] を今実際に実行できるか（満員取引先・低成功率案件・
  /// オフィス満員での面接・行動切れなど、実行できない行動を促さないための事前チェック）.
  static bool isActionable(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final state = aggregate.state;
    if (state.isCloseBlocked) return false;
    switch (decision.kind) {
      case PublicDemoDecisionKind.placeIdle:
        if (state.salesRemaining <= 0) return false;
        final engineerId = decision.engineerId;
        if (engineerId == null) return false;
        if (decision.projectId != null &&
            !PublicDemoSalesDecisions.isProjectRecommendedFor(
              aggregate,
              engineerId,
              decision.projectId!,
            )) {
          return false;
        }
        return PublicDemoSalesDecisions.recommendedProjectFor(
              aggregate,
              engineerId,
            ) !=
            null;
      case PublicDemoDecisionKind.candidateInterview:
        final applicantId = decision.applicantId;
        if (applicantId == null) return false;
        final pending = aggregate.hiringInterviewPending(applicantId);
        if (pending) return true;
        return state.salesRemaining > 0 && !aggregate.officeIsFull;
      case PublicDemoDecisionKind.hireDecision:
        return !aggregate.officeIsFull && !state.isFinanciallyRestricted;
      case PublicDemoDecisionKind.officeMove:
        return PublicDemoOfficeDecisions.destinations(
          aggregate,
        ).any((stage) => aggregate.officeMoveBlockers(stage).isEmpty);
      case PublicDemoDecisionKind.prospect:
        return decision.forced || aggregate.prospectBlockReason() == null;
      case PublicDemoDecisionKind.trainIdle:
        final engineerId = decision.engineerId;
        return engineerId != null &&
            PublicDemoSalesDecisions.canTrain(aggregate, engineerId);
      case PublicDemoDecisionKind.departureWarning:
        final engineerId = decision.engineerId;
        return state.salesRemaining > 0 ||
            (engineerId != null && aggregate.oneOnOnePending(engineerId));
      case PublicDemoDecisionKind.teamProposal ||
          PublicDemoDecisionKind.partnerStaff ||
          PublicDemoDecisionKind.contact:
        return state.salesRemaining > 0;
      default:
        return true;
    }
  }

  /// 受託案件が解放された告知の鍵（2026-12-22 再テストプレイ）.
  static const String contractUnlockKey = 'unlock-contract-work';

  /// 自社開発が解放された告知の鍵.
  static const String inHouseUnlockKey = 'unlock-in-house';

  /// 受託案件は解放されたが依頼がまだない月の告知の鍵（出したら翌月には出さない。
  /// 依頼が届いたら [contractUnlockKey] の告知をあらためて出す）.
  static const String contractWaitKey = 'unlock-contract-work-wait';

  /// 自社開発は解放されたが回せる人がいない月の告知の鍵（同上）.
  static const String inHouseWaitKey = 'unlock-in-house-wait';

  /// 押すものがない告知の鍵.
  static const Set<String> waitKeys = {contractWaitKey, inHouseWaitKey};

  /// 解放の告知の鍵か（「閉じる」はその告知だけを閉じる）.
  static bool isUnlockKey(String? key) =>
      key != null && key.startsWith('unlock-');

  /// 解放の告知（2026-12-22 再テストプレイ指摘3）: 受託案件・自社開発が使える
  /// ようになったことを、ひよりの吹き出しで知らせる。入口はホームの「事業」の
  /// 札（営業タブ・設定タブにも同じカードがある）。ホームでは札を光らせ、
  /// 設定タブでは入口のカードを矢印で指す。
  /// 入口のカードを開くと出し終える（[seenTips] に鍵が入る）。受託は1件でも
  /// 受けたあと、自社開発は一度でも始めたあとは出さない.
  static PublicDemoGuideHint? unlockHintFor(
    PublicDemoAggregate aggregate, {
    required PublicDemoGuideProgress progress,
    required Set<String> seenTips,
  }) {
    if (aggregate.state.isCloseBlocked) return null;
    PublicDemoGuideHint hint(
      String key,
      String text, {
      PublicDemoGuideTarget target = PublicDemoGuideTarget.entry,
    }) => PublicDemoGuideHint(
      step: 0,
      doneCount: progress.doneCount,
      text: text,
      target: target,
      tipKey: key,
    );
    if (aggregate.contractWorkUnlocked &&
        aggregate.contractWork.acceptedCount == 0 &&
        !seenTips.contains(contractUnlockKey)) {
      // 2026-12-25 テストプレイ夜の回: 依頼がない月に「札を押してください」と
      // 出すと、開いても「依頼待ち」で何もできない.
      if (aggregate.contractOffer != null ||
          aggregate.contractDelayDue != null) {
        return hint(
          contractUnlockKey,
          '受託案件が解放されました。入口はホームの「受託案件」の札です。$pressThis',
        );
      }
      if (!seenTips.contains(contractWaitKey)) {
        return hint(
          contractWaitKey,
          '受託案件が解放されました。依頼が届いたら、ホームの「受託案件」の札で受けられます',
          target: PublicDemoGuideTarget.none,
        );
      }
    }
    if (aggregate.inHouseUnlocked &&
        aggregate.inHouseLog.projects.isEmpty &&
        !seenTips.contains(inHouseUnlockKey)) {
      if (aggregate.inHouseCandidateIds.isNotEmpty) {
        return hint(
          inHouseUnlockKey,
          '自社開発が解放されました。入口はホームの「自社開発」の札です。$pressThis',
        );
      }
      if (!seenTips.contains(inHouseWaitKey)) {
        return hint(
          inHouseWaitKey,
          '自社開発が解放されました。待機の人が出たら、開発に回せます',
          target: PublicDemoGuideTarget.none,
        );
      }
    }
    return null;
  }

  /// 設定タブで入口のカードを指すときの文.
  static String unlockCardText(String? tipKey) => tipKey == inHouseUnlockKey
      ? '自社開発が解放されました。待機の人を開発に回すなら、このカードを押してください'
      : '受託案件が解放されました。オファーを見るなら、このカードを押してください';

  /// 今の案内（なければ null: ふだんのひより1行に戻る）.
  ///
  /// [listed] はホームに並ぶ判断、[mission] は今月のミッション、
  /// [seenTips] は出し終えた「初めての判断」, [failureLine] は直前に
  /// 見送られた面談の理由（画面が覚えている1行）.
  static PublicDemoGuideHint? hintFor(
    PublicDemoAggregate aggregate, {
    required List<PublicDemoPendingDecision> listed,
    required PublicDemoMonthMission mission,
    Set<String> seenTips = const {},
    String? failureLine,
  }) {
    final state = aggregate.state;
    if (state.isFinanciallyTerminal) return null;
    final progress = PublicDemoGuideProgress.of(aggregate);
    PublicDemoPendingDecision? find(
      bool Function(PublicDemoPendingDecision) t,
    ) => listed.where((d) => t(d) && isActionable(aggregate, d)).firstOrNull;

    final candidates = <PublicDemoGuideHint>[];
    void add(int step, PublicDemoPendingDecision? decision, String text) {
      if (decision == null ||
          progress.isDone(step) ||
          !isActionable(aggregate, decision)) {
        return;
      }
      candidates.add(
        PublicDemoGuideHint(
          step: step,
          doneCount: progress.doneCount,
          text: text,
          target: PublicDemoGuideTarget.mission,
          decisionId: decision.id,
        ),
      );
    }

    // 1〜3: 佐藤.
    final satoName = _surname(aggregate, satoId);
    final satoPlace = find((d) => d.id == 'place-$satoId');
    final satoAttend = find((d) => d.id == 'attend-$satoId');
    final satoStart = find((d) => d.id == 'start-$satoId');
    if (!progress.isDone(3)) {
      final failed = progress.failedThisMonth(satoId);
      if (failed && satoPlace != null) {
        candidates.add(
          PublicDemoGuideHint(
            step: 3,
            doneCount: progress.doneCount,
            text: failureLine != null
                ? '見送り：$failureLine。別の案件に提案し直すなら、$pressThis'
                : '面談は見送りでした。別の案件に提案し直すなら、$pressThis',
            target: PublicDemoGuideTarget.mission,
            decisionId: satoPlace.id,
          ),
        );
      } else if (satoPlace != null) {
        add(1, satoPlace, '$satoNameさんを案件に提案するなら、$pressThis');
      } else if (satoAttend != null) {
        add(2, satoAttend, attendTextFor(satoName));
      } else if (satoStart != null) {
        add(3, satoStart, '$satoNameさんの参画を決めるなら、$pressThis（稼働は来月から、入金は再来月末です）');
      }
    }

    // 4: 鈴木.
    final suzukiName = _surname(aggregate, suzukiId);
    add(
      4,
      find((d) => d.id == 'place-$suzukiId'),
      progress.isDone(3)
          ? '$satoNameさん参画決定！$suzukiNameさんも提案するなら、$pressThis'
          : aggregate.satoExhaustedThisMonth
          ? '$satoNameさんは今月の案件すべてで見送りでした。$suzukiNameさんを提案するなら、$pressThis'
          : '$suzukiNameさんも案件に提案するなら、$pressThis',
    );
    add(4, find((d) => d.id == 'attend-$suzukiId'), attendTextFor(suzukiName));
    add(
      4,
      find((d) => d.id == 'start-$suzukiId'),
      '$suzukiNameさんの参画を決めるなら、$pressThis（稼働は来月から、入金は再来月末です）',
    );

    // 5: 新規開拓.
    add(
      5,
      find((d) => d.kind == PublicDemoDecisionKind.prospect),
      '新しい取引先を開拓するなら、$pressThis（案件が増えます）',
    );

    // 6: 創業融資（5月）.
    add(
      6,
      find((d) => d.storyKind == PublicDemoStoryEventKind.foundingLoan),
      '創業融資の300万円を借りるか決めるなら、$pressThis',
    );

    // 7: 採用（2人の参画のあと、1回だけ）.
    if (progress.isDone(3) && progress.isDone(4) || state.month >= 6) {
      add(
        7,
        find((d) => d.storyKind == PublicDemoStoryEventKind.firstHire),
        'はじめての採用面接です。面接に進むなら、$pressThis',
      );
      final hire = find((d) => d.kind == PublicDemoDecisionKind.hireDecision);
      add(
        7,
        hire,
        '${_applicantName(aggregate, hire)}さんを採用するか決めるなら、$pressThis',
      );
      final interview = find(
        (d) => d.kind == PublicDemoDecisionKind.candidateInterview,
      );
      add(
        7,
        interview,
        '${_applicantName(aggregate, interview)}さんの面接をするなら、$pressThis',
      );
      add(
        7,
        find((d) => d.kind == PublicDemoDecisionKind.recruit),
        '社員の募集を出すなら、$pressThis（来月に応募が届きます）',
      );
    }

    // 解放の告知: 序盤の営業の案内（1〜4）が残っていなければ、解放の入口を
    // 知らせる（開拓・融資・採用の案内より先。解放の月に知らせるため）.
    if (candidates.every((c) => c.step >= 5)) {
      final unlock = unlockHintFor(
        aggregate,
        progress: progress,
        seenTips: seenTips,
      );
      if (unlock != null) return unlock;
    }

    if (candidates.isNotEmpty) {
      final missionId = mission.decision?.id;
      final matching = candidates
          .where((c) => c.decisionId == missionId)
          .firstOrNull;
      if (matching != null) return matching;
      if (mission.buttonReady) return candidates.first;
      return _forMission(aggregate, progress, mission) ?? candidates.first;
    }

    // 待機者のミッションがあるときは、吹き出しもそのカードを指す（2026-12-27）.
    if (mission.waiting && !mission.buttonReady) {
      final hint =
          _yearlyHint(aggregate, listed, mission, progress) ??
          _forMission(aggregate, progress, mission);
      if (hint != null) return hint;
    }

    // 月を止めている判断があるのに、月送りや予告を案内しない（2026-12-26）.
    // 年度末の案内（8）は下で扱う.
    if (state.month != PublicDemoStoryEventKind.yearEnd.month) {
      final blocker = listed
          .where((d) => d.mustDecide && isActionable(aggregate, d))
          .firstOrNull;
      if (blocker != null) {
        return PublicDemoGuideHint(
          step: 0,
          doneCount: progress.doneCount,
          text: '「${blocker.title}」を決めるまで月を進められません。決めるなら、$pressThis',
          target: PublicDemoGuideTarget.mission,
          decisionId: blocker.id,
        );
      }
    }

    // 2年目以降（Owner決定 2026-12-21）: ひよりの案内を「今年の採用目安」として
    // 続ける. 判断の先頭は「待機中の人を提案」に固定する.
    final yearly = _yearlyHint(aggregate, listed, mission, progress);
    if (yearly != null) return yearly;

    // 8: 年度末.
    if (!progress.isDone(8) &&
        state.month == PublicDemoStoryEventKind.yearEnd.month) {
      final missionActionable =
          mission.decision != null &&
          isActionable(aggregate, mission.decision!);
      final ready = mission.buttonReady || !missionActionable;
      return PublicDemoGuideHint(
        step: 8,
        doneCount: progress.doneCount,
        text: ready
            ? '3月を終えて1年の企業価値の内訳を見るなら、$pressThis'
            : '3月を終えると、1年の企業価値の内訳が見られます。先に今月の判断をするなら、$pressThis',
        target: ready
            ? PublicDemoGuideTarget.month
            : PublicDemoGuideTarget.mission,
        decisionId: ready ? null : mission.decision?.id,
      );
    }

    // 6月以降: 初めての判断だけ1行（実際にできる判断だけ）.
    final first =
        (mission.decision != null && isActionable(aggregate, mission.decision!)
            ? mission.decision
            : null) ??
        listed.where((d) => isActionable(aggregate, d)).firstOrNull;
    if (first != null && state.month >= tipsFromMonth) {
      final tip = tipTextFor(first);
      final key = tipKeyFor(first.kind);
      if (tip != null && !seenTips.contains(key)) {
        return PublicDemoGuideHint(
          step: 0,
          doneCount: progress.doneCount,
          text: tip,
          target: PublicDemoGuideTarget.mission,
          decisionId: first.id,
          tipKey: key,
        );
      }
    }

    // 無理なく提案できる案件が1件もない月（満員取引先や成功率の低い案件のみを含む）は、
    // 提案を促し続けず来月を待つことを案内する.
    if (mission.buttonReady &&
        state.month >= 4 &&
        PublicDemoSalesDecisions.idleEngineers(aggregate).isNotEmpty &&
        PublicDemoSalesDecisions.idleEngineers(aggregate).every(
          (e) =>
              PublicDemoSalesDecisions.recommendedProjectFor(aggregate, e.id) ==
              null,
        ) &&
        listed.every(
          (d) =>
              d.kind != PublicDemoDecisionKind.placeIdle ||
              !isActionable(aggregate, d),
        )) {
      return PublicDemoGuideHint(
        step: 0,
        doneCount: progress.doneCount,
        // 社員カードに「提案できる案件」が出る人（見込みの低い案件だけ）が
        // いる月は、ないとは言わない（2026-12-26）.
        text:
            PublicDemoSalesDecisions.idleEngineers(aggregate).any(
              (e) =>
                  PublicDemoSalesDecisions.bestProjectFor(aggregate, e.id) !=
                  null,
            )
            ? '今月は見込みのある案件がありません。来月の案件を待つなら、$pressThis'
            : '今月は提案できる案件がありません。来月の案件を待ちましょう。次の月へ進むなら、$pressThis',
        target: PublicDemoGuideTarget.month,
      );
    }

    // 山場は前の月に1行で予告.
    final next = PublicDemoHighlight.nextKind(aggregate);
    if (next != null && next.month == state.month + 1) {
      // 今月もう面接できる応募者がいるのに「来月、採用面接」とだけ言わない.
      if (next == PublicDemoStoryEventKind.firstHire &&
          PublicDemoHighlight.canInterviewNow(aggregate, listed)) {
        return PublicDemoGuideHint(
          step: 0,
          doneCount: progress.doneCount,
          text: mission.buttonReady
              ? '${PublicDemoHighlight.interviewNowLine}。次の月へ進むなら、$pressThis'
              : PublicDemoHighlight.interviewNowLine,
          target: mission.buttonReady
              ? PublicDemoGuideTarget.month
              : PublicDemoGuideTarget.none,
        );
      }
      return PublicDemoGuideHint(
        step: 0,
        doneCount: progress.doneCount,
        text: mission.buttonReady
            ? '来月は「${PublicDemoHighlight.nextTitle(next)}」。次の月へ進むなら、$pressThis'
            : '来月は「${PublicDemoHighlight.nextTitle(next)}」。行動を残しておくと安心です',
        target: mission.buttonReady
            ? PublicDemoGuideTarget.month
            : PublicDemoGuideTarget.none,
      );
    }

    // 今月の案内が済んだら、月を進めるボタンを光らせる.
    if (mission.buttonReady && progress.doneCount < stepCount) {
      return PublicDemoGuideHint(
        step: 0,
        doneCount: progress.doneCount,
        text: '今月の案内は済みました。次の月へ進むなら、$pressThis',
        target: PublicDemoGuideTarget.month,
      );
    }
    return null;
  }

  /// 2年目以降の案内: ①待機中の人を提案（常に先頭）②今年の採用目安.
  static PublicDemoGuideHint? _yearlyHint(
    PublicDemoAggregate aggregate,
    List<PublicDemoPendingDecision> listed,
    PublicDemoMonthMission mission,
    PublicDemoGuideProgress progress,
  ) {
    if (!PublicDemoHiringAim.appliesTo(aggregate)) return null;
    final head = mission.decision;
    if (head != null &&
        head.kind == PublicDemoDecisionKind.placeIdle &&
        isActionable(aggregate, head)) {
      return PublicDemoGuideHint(
        step: 0,
        doneCount: progress.doneCount,
        text:
            '待機中の${_surname(aggregate, head.engineerId ?? '')}さんを案件に提案するなら、$pressThis',
        target: PublicDemoGuideTarget.mission,
        decisionId: head.id,
      );
    }
    if (!mission.buttonReady) return null;
    final aim = PublicDemoHiringAim.of(aggregate);
    if (aim.remaining <= 0) return null;
    PublicDemoPendingDecision? find(PublicDemoDecisionKind kind) => listed
        .where((d) => d.kind == kind && isActionable(aggregate, d))
        .firstOrNull;
    final hire = find(PublicDemoDecisionKind.hireDecision);
    final interview = find(PublicDemoDecisionKind.candidateInterview);
    final recruit = find(PublicDemoDecisionKind.recruit);
    final lead = '今年の採用目安：あと${aim.remaining}人。';
    final (decision, text) = hire != null
        ? (
            hire,
            '$lead${_applicantName(aggregate, hire)}さんを採用するか決めるなら、$pressThis',
          )
        : interview != null
        ? (
            interview,
            '$lead${_applicantName(aggregate, interview)}さんの面接をするなら、$pressThis',
          )
        : recruit != null
        ? (recruit, '$lead社員の募集を出すなら、$pressThis')
        : (null, '');
    if (decision == null) return null;
    return PublicDemoGuideHint(
      step: 0,
      doneCount: progress.doneCount,
      text: text,
      target: PublicDemoGuideTarget.mission,
      decisionId: decision.id,
    );
  }

  static PublicDemoGuideHint? _forMission(
    PublicDemoAggregate aggregate,
    PublicDemoGuideProgress progress,
    PublicDemoMonthMission mission,
  ) {
    final decision = mission.decision;
    if (decision == null || !isActionable(aggregate, decision)) return null;
    return PublicDemoGuideHint(
      step: 0,
      doneCount: progress.doneCount,
      text: tipTextFor(decision) ?? '今月のミッションに進むなら、$pressThis',
      target: PublicDemoGuideTarget.mission,
      decisionId: decision.id,
    );
  }

  /// 判断ごとの案内文。人が決まっている判断（昇給・契約更新・1on1 など）は、
  /// 判断の題（「木村 大輔の昇給」）を頭に付けて、誰の何のボタンかが分かる
  /// ようにする（2026-12-20 テストプレイ: 別の人の名前を指す案内をなくす）.
  static String? tipTextFor(PublicDemoPendingDecision decision) {
    final tip = tips[decision.kind];
    if (tip == null) return null;
    // 提案できない理由は、カードに題が出ているので短く言う.
    final personal =
        decision.kind != PublicDemoDecisionKind.idleBlocked &&
        (decision.personId != null || decision.engineerId != null);
    return personal ? '${decision.title}。$tip' : tip;
  }

  static String tipKeyFor(PublicDemoDecisionKind kind) => 'tip-${kind.name}';

  /// 候補者の名字（判断に名前がなければ「候補者」）.
  static String _applicantName(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision? decision,
  ) {
    final id = decision?.applicantId;
    final name = aggregate.workflow.applicants
        .where((a) => a.id == id)
        .firstOrNull
        ?.name;
    return name == null ? '応募者' : name.split(' ').first;
  }

  /// 社員の名字（「佐藤」）.
  static String surnameOf(PublicDemoAggregate aggregate, String id) =>
      _surname(aggregate, id);

  static String _surname(PublicDemoAggregate aggregate, String id) {
    final name =
        aggregate.workflow.engineers
            .where((e) => e.id == id)
            .firstOrNull
            ?.name ??
        publicDemoInitialEngineers.where((e) => e.id == id).firstOrNull?.name ??
        '';
    return name.split(' ').first;
  }
}

/// 8つの案内のうち、済んだもの（ゲームの状態から読む）.
class PublicDemoGuideProgress {
  const PublicDemoGuideProgress._(this._done, this._failedThisMonth);

  final Set<int> _done;
  final Set<String> _failedThisMonth;

  bool isDone(int step) => _done.contains(step);
  int get doneCount => _done.length;
  bool failedThisMonth(String engineerId) =>
      _failedThisMonth.contains(engineerId);

  static PublicDemoGuideProgress of(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    final book = aggregate.clientBook;
    final engineers = aggregate.workflow.engineers;
    PublicDemoSalesStage? stageOf(String id) =>
        engineers.where((e) => e.id == id).firstOrNull?.stage;
    bool gone(String id) => stageOf(id) == null;
    final satoOrdered = book.hasOrdered(PublicDemoGuide.satoId);
    final satoStage = stageOf(PublicDemoGuide.satoId);
    final failed = <String>{
      for (final id in const [PublicDemoGuide.satoId, PublicDemoGuide.suzukiId])
        if (!book.hasOrdered(id) && book.lastFailMonth[id] == state.month) id,
    };
    final satoTried =
        satoOrdered ||
        gone(PublicDemoGuide.satoId) ||
        failed.contains(PublicDemoGuide.satoId) ||
        satoStage != PublicDemoSalesStage.waiting;
    final satoInterviewed =
        satoOrdered ||
        gone(PublicDemoGuide.satoId) ||
        failed.contains(PublicDemoGuide.satoId) ||
        satoStage == PublicDemoSalesStage.partnerInterviewPassed ||
        satoStage == PublicDemoSalesStage.clientInterviewPassed;
    final hired =
        aggregate.workflow.joinedApplicants.isNotEmpty ||
        aggregate.workflow.applicants.any(
          (a) =>
              a.stage == PublicDemoApplicantStage.offerAccepted ||
              a.stage.index >=
                  PublicDemoApplicantStage.preEntrySkillSheet.index,
        );
    final done = <int>{
      if (satoTried) 1,
      if (satoInterviewed) 2,
      if (satoOrdered || gone(PublicDemoGuide.satoId)) 3,
      if (book.hasOrdered(PublicDemoGuide.suzukiId) ||
          gone(PublicDemoGuide.suzukiId))
        4,
      // 「増やさない」と決めた人にも、開拓を案内し続けない（2026-12-26）.
      if (book.prospect != null ||
          book.trust.length > 1 ||
          aggregate.firstAskAnswered(PublicDemoFirstAsk.clients))
        5,
      if (state.foundingLoanTaken ||
          aggregate.management.storyChoices.containsKey(
            PublicDemoStoryEventKind.foundingLoan.key,
          ) ||
          state.month > PublicDemoStoryEventKind.foundingLoan.month)
        6,
      if (hired) 7,
      if (state.isCloseBlocked) 8,
    };
    return PublicDemoGuideProgress._(done, failed);
  }
}

enum PublicDemoGuideTarget {
  /// ホームの今月のミッションのボタン.
  mission,

  /// 月を進めるボタン.
  month,

  /// 解放された機能の入口（ホームでは設定の⚙、設定タブでは入口のカード）.
  entry,

  /// 光らせるボタンはない（吹き出しだけ）.
  none,
}

class PublicDemoGuideHint {
  const PublicDemoGuideHint({
    required this.step,
    required this.doneCount,
    required this.text,
    required this.target,
    this.decisionId,
    this.tipKey,
  });

  /// 1〜8（初めての判断・予告・月送りは 0）.
  final int step;

  /// 済んだ案内の数.
  final int doneCount;
  final String text;
  final PublicDemoGuideTarget target;

  /// 光らせるボタンが開く判断（ホームのミッションのカードに出す）.
  final String? decisionId;

  /// 初めての判断の案内なら、その印（判断を開いたら出し終える）.
  final String? tipKey;

  /// 「案内 3/8」: 今の案内の番号（全部済んだら 8/8）.
  String get progressLabel {
    final current = step > 0 ? step : doneCount + 1;
    final shown = current > PublicDemoGuide.stepCount
        ? PublicDemoGuide.stepCount
        : current;
    return '案内 $shown/${PublicDemoGuide.stepCount}';
  }
}

/// 今月のミッション（4月：佐藤を案件に入れる、5月：創業融資を決める…）.
///
/// 済むまでは月を進めるボタンを控えめ（白地に青枠）にし、済んだら青くする.
class PublicDemoMonthMission {
  const PublicDemoMonthMission({
    required this.title,
    required this.done,
    this.decision,
    this.steps = const [],
    this.stepIndex = 0,
    this.waiting = false,
    this.monthReadyWhileWaiting,
  });

  /// 「4月：佐藤を案件に入れる」（決まった題がない月は null）.
  final String? title;
  final bool done;

  /// ミッションを進める判断（ないときは null）.
  final PublicDemoPendingDecision? decision;

  /// 進み具合（「提案・面談・参画」）と、今どこか（済んだ数）.
  final List<String> steps;
  final int stepIndex;

  /// 待機中の社員の提案（または提案できない理由）のミッション. 期限の契約
  /// 更新より先にホームのカードに出す（2026-12-27）.
  final bool waiting;

  /// 理由だけを出す月に、月を進めるボタンを青くしてよいか（ほかに決めることが
  /// ないか）.
  final bool? monthReadyWhileWaiting;

  bool get blocked => decision?.kind == PublicDemoDecisionKind.idleBlocked;

  /// 月を進めるボタンを青くしてよいか（済んだか、今月できることがない）.
  bool get buttonReady => monthReadyWhileWaiting ?? (done || decision == null);

  /// 待機者の提案そのもの（面談・参画の決定まで含む）の判断.
  static const Set<PublicDemoDecisionKind> _proposalKinds = {
    PublicDemoDecisionKind.startWork,
    PublicDemoDecisionKind.joinOffer,
    PublicDemoDecisionKind.rateOffer,
    PublicDemoDecisionKind.attendInterview,
    PublicDemoDecisionKind.placeIdle,
  };

  /// ミッションに数えない判断（いつでもできる・急がない）.
  static const Set<PublicDemoDecisionKind> optionalKinds = {
    PublicDemoDecisionKind.salesRep,
    PublicDemoDecisionKind.prospect,
    PublicDemoDecisionKind.recruit,
    PublicDemoDecisionKind.officeMove,
    PublicDemoDecisionKind.partnerStaff,
    PublicDemoDecisionKind.welfare,
    PublicDemoDecisionKind.privacyCert,
    PublicDemoDecisionKind.returnDayActivity,
    PublicDemoDecisionKind.contractOffer,
    PublicDemoDecisionKind.contractDelay,
    PublicDemoDecisionKind.securityTraining,
    PublicDemoDecisionKind.contact,
    PublicDemoDecisionKind.trainIdle,
    PublicDemoDecisionKind.teamProposal,
  };

  /// 待機者がいる月は、提案（進行中の面談・参画を含む）か、提案できない理由を
  /// 最優先のミッションにする（Owner決定 2026-12-27）. どちらもなければ
  /// ふだんの月のミッション.
  static PublicDemoMonthMission of(
    PublicDemoAggregate aggregate,
    List<PublicDemoPendingDecision> listed,
  ) {
    final base = _baseOf(aggregate, listed);
    if (aggregate.state.isCloseBlocked) return base;
    final proposal = listed
        .where(
          (d) =>
              _proposalKinds.contains(d.kind) &&
              PublicDemoGuide.isActionable(aggregate, d),
        )
        .firstOrNull;
    // 4月の一本道は、佐藤の提案・面談・参画の進み具合を出す.
    if (base.steps.isNotEmpty && base.decision != null) {
      return PublicDemoMonthMission(
        title: base.title,
        done: base.done,
        decision: base.decision,
        steps: base.steps,
        stepIndex: base.stepIndex,
        waiting: true,
      );
    }
    if (proposal != null) {
      return PublicDemoMonthMission(
        title: null,
        done: false,
        decision: proposal,
        waiting: true,
      );
    }
    final blocked = PublicDemoSalesDecisions.blockedIdleDecision(aggregate);
    if (blocked == null) return base;
    return PublicDemoMonthMission(
      title: '${publicDemoMonthLabel(aggregate.state.month)}：待機中の人の提案',
      done: false,
      decision: blocked,
      waiting: true,
      monthReadyWhileWaiting:
          base.buttonReady && !listed.any((d) => d.mustDecide),
    );
  }

  static PublicDemoMonthMission _baseOf(
    PublicDemoAggregate aggregate,
    List<PublicDemoPendingDecision> listed,
  ) {
    final state = aggregate.state;
    final month = state.month;
    final label = publicDemoMonthLabel(month);
    final progress = PublicDemoGuideProgress.of(aggregate);
    if (month == 4) {
      final sato = PublicDemoGuide._surname(aggregate, PublicDemoGuide.satoId);
      final decision = listed
          .where(
            (d) =>
                d.engineerId == PublicDemoGuide.satoId &&
                (d.kind == PublicDemoDecisionKind.placeIdle ||
                    d.kind == PublicDemoDecisionKind.attendInterview ||
                    d.kind == PublicDemoDecisionKind.rateOffer ||
                    d.kind == PublicDemoDecisionKind.joinOffer ||
                    d.kind == PublicDemoDecisionKind.startWork) &&
                PublicDemoGuide.isActionable(aggregate, d),
          )
          .firstOrNull;
      // 佐藤が全案件で見送られたら、ミッションは鈴木の提案に切り替える.
      final suzukiPlace = listed
          .where(
            (d) =>
                d.id == 'place-${PublicDemoGuide.suzukiId}' &&
                PublicDemoGuide.isActionable(aggregate, d),
          )
          .firstOrNull;
      final decision2 =
          decision ?? (aggregate.satoExhaustedThisMonth ? suzukiPlace : null);
      final done = progress.isDone(3);
      final failed = progress.failedThisMonth(PublicDemoGuide.satoId);
      return PublicDemoMonthMission(
        title: '$label：$satoを案件に提案する',
        done: done,
        decision: done ? null : decision2,
        steps: const ['提案', '面談', '参画'],
        stepIndex: done
            ? 3
            : failed
            ? 0
            : progress.isDone(2)
            ? 2
            : progress.isDone(1)
            ? 1
            : 0,
      );
    }
    if (month == PublicDemoStoryEventKind.foundingLoan.month) {
      final decision = listed
          .where((d) => d.storyKind == PublicDemoStoryEventKind.foundingLoan)
          .firstOrNull;
      if (decision != null || progress.isDone(6)) {
        return PublicDemoMonthMission(
          title: '$label：創業融資を決める',
          done: decision == null,
          decision: decision,
        );
      }
    }
    if (month == PublicDemoStoryEventKind.firstHire.month) {
      final decision = listed
          .where((d) => d.storyKind == PublicDemoStoryEventKind.firstHire)
          .firstOrNull;
      if (decision != null) {
        return PublicDemoMonthMission(
          title: '$label：はじめての採用面接',
          done: false,
          decision: decision,
        );
      }
    }
    final required = listed.where(
      (d) =>
          !optionalKinds.contains(d.kind) &&
          PublicDemoGuide.isActionable(aggregate, d),
    );
    // 期限のある契約更新を先に（2026-12-20）.
    final decision =
        required
            .where((d) => d.kind == PublicDemoDecisionKind.renewal)
            .firstOrNull ??
        required.firstOrNull;
    return PublicDemoMonthMission(
      title: null,
      done: decision == null,
      decision: decision,
    );
  }
}
