part of 'public_demo_01_placeholder_screen.dart';

/// 常駐フレーム（上部バー・稼ぐ力帯・ひより1行・下部4タブ）と、ホーム
/// （第3.5段階: 次にやること1件＋山場＋今月の見込み＋月を進める）、判断
/// シートの入口。
extension _SFrame on _S {
  PublicDemoFrameDisplay get _frameDisplay => PublicDemoFrameDisplay.of(_game);

  /// "見送る／様子を見る" で閉じた判断の id（月ごと）.
  Set<String> get _dismissedThisMonth => {
    for (final key in _dismissedDecisionKeys)
      if (key.startsWith('${s.month}:')) key.substring('${s.month}:'.length),
  };

  List<PublicDemoPendingDecision> get _pendingDecisions {
    if (s.isCloseBlocked) return const [];
    final base = PublicDemoDecisions.of(_game, dismissed: _dismissedThisMonth);
    return [...base, ..._monthTaskDecisions(base)];
  }

  /// プレイ検証の指摘9: 月末の確認（Month Guard）が「未対応」と言う推奨の
  /// 行動のうち、判断待ちにまだ並んでいないものを最初から並べる。月末に
  /// 初めて知らされることがないようにする.
  List<PublicDemoPendingDecision> _monthTaskDecisions(
    List<PublicDemoPendingDecision> base,
  ) {
    final covered = {
      for (final d in base)
        ...[d.engineerId, d.applicantId, d.personId].whereType<String>(),
    };
    final kinds = {for (final d in base) d.kind};
    return [
      for (final candidate in _recommendedActionCandidates)
        if (_isMonthGuardKind(candidate.action.kind) &&
            !covered.contains(candidate.action.targetId) &&
            !(candidate.action.kind == HomeRecommendedActionKind.raiseRequest &&
                kinds.contains(PublicDemoDecisionKind.raise)))
          PublicDemoPendingDecision(
            id: 'month-task:${_monthTaskId(candidate.action)}',
            kind: PublicDemoDecisionKind.monthTask,
            title: candidate.action.headline,
            detail: '月末までに済ませる推奨の行動',
            costLabel: '要確認',
            importance: 90,
            buttonLabel: candidate.action.kind.ctaLabel,
          ),
    ];
  }

  static String _monthTaskId(HomeRecommendedAction action) =>
      action.targetId == null
      ? action.kind.name
      : '${action.kind.name}:${action.targetId}';

  bool _isMonthGuardKind(HomeRecommendedActionKind kind) =>
      !kind.isInformational &&
      kind != HomeRecommendedActionKind.summerBonusDecision &&
      kind != HomeRecommendedActionKind.founderFollowUp &&
      kind != HomeRecommendedActionKind.recruitmentMedia;

  List<String> get _hiyoriLines =>
      PublicDemoHiyoriLines.of(_game, _pendingDecisions, head: _headDecision);

  /// 次に処理する1件（2026-12-20 テストプレイ）: ホームのカード・ガイドの
  /// 吹き出し・下部の「次は…」・判断キューの先頭は、すべてこの1件を指す.
  PublicDemoPendingDecision? get _headDecision =>
      _homeCardDecision(_listedDecisions, _monthMission, _guideHint);

  void _toggleHiyori() => _setState(() => _hiyoriExpanded = !_hiyoriExpanded);

  /// ホームに並ぶ判断（一覧に出すもの）.
  List<PublicDemoPendingDecision> get _listedDecisions => [
    for (final decision in _pendingDecisions)
      if (decision.listed) decision,
  ];

  /// 今月のミッション（「4月：佐藤を案件に入れる」など）.
  PublicDemoMonthMission get _monthMission =>
      PublicDemoMonthMission.of(_game, _listedDecisions);

  /// 1年目のガイドの今の案内. ガイドがオフのときは、解放の告知（受託案件・
  /// 自社開発）だけを出す（2026-12-22 確認テストプレイ: 告知はガイドの設定と
  /// 独立。「案内を閉じる」でガイドを止めても、解放の月には知らせる）.
  PublicDemoGuideHint? get _guideHint {
    if (_showOpening) return null;
    if (_guideEnabled) {
      return PublicDemoGuide.hintFor(
        _game,
        listed: _listedDecisions,
        mission: _monthMission,
        seenTips: _guideSeenTips,
        failureLine: _guideFailureLine,
      );
    }
    if (_game.state.isFinanciallyTerminal ||
        !PublicDemo01PlaceholderScreen.standaloneUnlockNoticeForTesting) {
      return null;
    }
    return PublicDemoGuide.unlockHintFor(
      _game,
      progress: PublicDemoGuideProgress.of(_game),
      seenTips: _guideSeenTips,
    );
  }

  /// 吹き出しの「閉じる」: ガイドがオンなら案内ごと閉じ、オフで出ている
  /// 解放の告知なら、その告知だけを閉じる.
  void _closeGuideBubble(PublicDemoGuideHint hint) {
    final tip = hint.tipKey;
    // 解放の告知は、ガイドがオンでもその告知だけを閉じる（2026-12-25）.
    if (tip != null && PublicDemoGuide.isUnlockKey(tip)) {
      _markGuideTipSeen(tip);
    } else if (_guideEnabled) {
      _setGuideEnabled(false);
    }
  }

  /// ガイドのオン/オフ（設定・開始画面・「案内を閉じる」が同じ設定を変える）.
  void _setGuideEnabled(bool enabled) {
    _setState(() {
      _guideEnabled = enabled;
      _hiyoriExpanded = false;
    });
    unawaited(_guideStore.setEnabled(enabled));
  }

  /// ホームのミッションのカードに出す判断: ミッションが残っていればそれ、
  /// 済んでいればガイドの案内する判断、なければ一覧の先頭.
  PublicDemoPendingDecision? _homeCardDecision(
    List<PublicDemoPendingDecision> listed,
    PublicDemoMonthMission mission,
    PublicDemoGuideHint? hint,
  ) {
    // 待機者の提案（か提案できない理由）は、何より先（2026-12-27）.
    if (mission.waiting && mission.decision != null) return mission.decision;
    // 期限のある契約更新は、ガイドの序盤の案内中でなければ先頭に出す（2026-12-20）.
    if (hint == null || hint.step == 0) {
      final renewal = listed.where(publicDemoIsDeadlineDecision).firstOrNull;
      if (renewal != null) return renewal;
    }
    if (mission.decision case final decision?) return decision;
    if (hint?.decisionId case final id?) {
      final guided = listed.where((d) => d.id == id).firstOrNull;
      if (guided != null) return guided;
    }
    return listed.firstOrNull;
  }

  /// 1年目のガイド（2026-12-18 作り直し）: 今いるタブで、吹き出しが指す
  /// ボタンと文. そのタブに押すものがなければ null（吹き出しを出さない。
  /// 別のタブへ戻らせる文は使わない）.
  _GuideFocus? _guideFocus(PublicDemoGuideHint? hint) {
    if (hint == null || _hiyoriExpanded || _tabDetails) return null;
    final missionDecision = _monthMission.decision;
    final decision = hint.decisionId == null
        ? null
        : _pendingDecisions.where((d) => d.id == hint.decisionId).firstOrNull ??
              (missionDecision?.id == hint.decisionId ? missionDecision : null);
    String nameOf(String? id) =>
        id == null ? '' : PublicDemoGuide.surnameOf(_game, id);
    switch (_selectedTabIndex) {
      case _S._homeTabIndex:
        switch (hint.target) {
          case PublicDemoGuideTarget.month:
            return _GuideFocus(hint.text, _GuideSpot.homeMonth);
          case PublicDemoGuideTarget.none:
            return _GuideFocus(hint.text, _GuideSpot.none);
          // 解放の告知: ホームでは「事業」の入口の札を光らせる.
          case PublicDemoGuideTarget.entry:
            return _GuideFocus(
              hint.text,
              _GuideSpot.businessEntry,
              hint.tipKey,
            );
          case PublicDemoGuideTarget.mission:
            final card = _homeCardDecision(
              _listedDecisions,
              _monthMission,
              hint,
            );
            if (decision != null && card?.id == decision.id) {
              return _GuideFocus(hint.text, _GuideSpot.homeNext);
            }
            // 必須の判断がカードにないときは「今月の必須」を指す.
            if (hint.requiredText case final text?) {
              return _GuideFocus(text, _GuideSpot.homeRequired);
            }
            return null;
        }
      // 解放の告知: 設定タブでは入口のカードを矢印で指す.
      case _S._menuTabIndex when hint.target == PublicDemoGuideTarget.entry:
        return _GuideFocus(
          PublicDemoGuide.unlockCardText(hint.tipKey),
          _GuideSpot.menuEntry,
          hint.tipKey,
        );
      case _S._salesTabIndex:
        if (decision == null) return null;
        // 2026-12-17: 面談の同席などは営業タブの上の帯からも決められる.
        if (_salesNextDecision?.id == decision.id) {
          return _GuideFocus(hint.text, _GuideSpot.salesBand);
        }
        if (decision.kind == PublicDemoDecisionKind.placeIdle) {
          final engineerId = decision.engineerId;
          if (engineerId == null) return null;
          final rawId = _highlightProjectId ?? decision.projectId;
          final projectId =
              rawId != null &&
                  PublicDemoSalesDecisions.isProjectRecommendedFor(
                    _game,
                    engineerId,
                    rawId,
                  )
              ? rawId
              : PublicDemoSalesDecisions.recommendedProjectFor(
                  _game,
                  engineerId,
                )?.id;
          if (projectId == null ||
              !_salesProjectCards().shown.any(
                (p) => p.projectId == projectId,
              )) {
            return null;
          }
          final name = nameOf(engineerId);
          final lead = hint.text.startsWith('見送り：')
              ? '${hint.text.split('。').first}。'
              : '';
          return _GuideFocus(
            '$lead$nameさんをこの案件に提案するなら、光っている案件を押してください',
            _GuideSpot.salesProject,
            projectId,
          );
        }
        return null;
      case _S._employeesTabIndex:
        if (decision == null) return null;
        switch (decision.kind) {
          case PublicDemoDecisionKind.candidateInterview ||
              PublicDemoDecisionKind.hireDecision:
            final id = decision.applicantId;
            if (id == null || !_shownCandidateIds().contains(id)) return null;
            return _GuideFocus(hint.text, _GuideSpot.candidate, id);
          // 6月の「はじめての採用面接」（2026-12-22）: 判断シートの「応募者を
          // 見る」で社員タブに来たら、面接できる応募者のカードを指す.
          case PublicDemoDecisionKind.story
              when decision.storyKind == PublicDemoStoryEventKind.firstHire:
            final target = PublicDemoCandidateCardData.ofAll(_game)
                .take(_candidateCardCount())
                .where((c) => _candidateDecisionFor(c.applicantId) != null)
                .firstOrNull;
            if (target == null) return null;
            return _GuideFocus(
              '${nameOf(target.applicantId)}さんの面接に進むなら、光っているところを押してください',
              _GuideSpot.candidate,
              target.applicantId,
            );
          case PublicDemoDecisionKind.trainIdle ||
              PublicDemoDecisionKind.departureWarning ||
              PublicDemoDecisionKind.consultation:
            final id = decision.engineerId;
            if (id == null || !_shownEmployeeIds().contains(id)) return null;
            final name = nameOf(id);
            return _GuideFocus(
              switch (decision.kind) {
                PublicDemoDecisionKind.trainIdle =>
                  '$nameさんを研修に出すなら、光っているところを押してください',
                PublicDemoDecisionKind.consultation =>
                  '$nameさんの相談を聞くなら、光っているところを押してください',
                _ => '$nameさんと1on1で話すなら、光っているところを押してください',
              },
              _GuideSpot.employee,
              id,
            );
          default:
            return null;
        }
      default:
        return null;
    }
  }

  /// 営業タブの一番上に出す「次にやること」.
  PublicDemoPendingDecision? get _salesNextDecision {
    const salesKinds = {
      PublicDemoDecisionKind.startWork,
      PublicDemoDecisionKind.attendInterview,
      PublicDemoDecisionKind.rateOffer,
      PublicDemoDecisionKind.joinOffer,
      PublicDemoDecisionKind.preEntrySales,
      PublicDemoDecisionKind.continuation,
      PublicDemoDecisionKind.replacement,
    };
    return _pendingDecisions
        .where((d) => salesKinds.contains(d.kind))
        .firstOrNull;
  }

  void _openSettings() {
    _setState(() {
      _hiyoriExpanded = false;
      _selectedTabIndex = _selectedTabIndex == _S._menuTabIndex
          ? _S._homeTabIndex
          : _S._menuTabIndex;
    });
  }

  /// 序盤の強制イベント（Owner決定 2026-12-19）を、画面が落ち着いたあとに
  /// 確認する。ビルドのたびに予約するが、強制の場面でなければ何もしない.
  void _scheduleForcedSales() {
    if (_forcedSalesScheduled || _forcedSalesBusy) return;
    _forcedSalesScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _forcedSalesScheduled = false;
      if (mounted) {
        // 最初の2人の提案・面談は、ここでは開かない（2026-12-23 Owner承認:
        // 開始直後や画面遷移直後に唐突に開くのをやめる）。ホームのミッション
        // 「案件に提案する」か「月を進める」を押したときだけ開く.
        unawaited(_showPendingScene());
        unawaited(_runRescueEvent());
      }
    });
  }

  /// 節目演出（Owner決定 2026-12-20）: 達成した節目の演出を、画面が落ち着いた
  /// あとに出す（閉じるだけ。見せ終えたらセーブに反映）.
  Future<void> _showPendingScene() async {
    if (PublicDemoMilestoneDialog.open || !_forcedSalesReady) return;
    final scene = _game.pendingScene;
    if (scene == null) return;
    PublicDemoMilestoneDialog.open = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            PublicDemoMilestoneDialog(aggregate: _game, scene: scene),
      );
    } finally {
      PublicDemoMilestoneDialog.open = false;
    }
    if (!mounted) return;
    _commitAggregate(_game.acknowledgeScene());
    _scheduleForcedSales();
  }

  /// 「月を進める」を押しても月が進まない理由のうち、必須の判断の一覧
  /// （[PublicDemoHomeView.forcedLabels]）では言えないもの. 順番は
  /// [_stoppedByForcedDecision] と同じ.
  String? get _monthBlockReason {
    if (_game.isRescuePending) return '資金の不足への対応を決めてから月を進めます';
    if (!_forcedSalesPending) return null;
    String name(String? id) =>
        id == null ? '' : PublicDemoGuide.surnameOf(_game, id);
    if (PublicDemoForcedSales.nextProposal(_game) case final proposal?) {
      return '${name(proposal.engineerId)}さんの案件提案を済ませてから月を進めます';
    }
    final interview = PublicDemoForcedSales.nextInterview(_game);
    return '${name(interview?.engineerId)}さんの面談を済ませてから月を進めます';
  }

  /// 強制の場面を開ける状態か（開始画面・ほかのダイアログの上では開かない）.
  bool get _forcedSalesReady =>
      mounted &&
      !_isRestoring &&
      !_isRestarting &&
      !_showOpening &&
      !_showModeSelect &&
      !_tabDetails &&
      PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  /// 最初の2人の提案・面談が、まだ残っているか（月を進める前に必要）.
  bool get _forcedSalesPending =>
      PublicDemo01PlaceholderScreen.forcedSalesEventsForTesting &&
      (PublicDemoForcedSales.nextProposal(_game) != null ||
          PublicDemoForcedSales.nextInterview(_game) != null);

  /// 最初の2人の「提案→面談」を、1回の操作につき1人ぶん進める（選ぶ→進む）.
  /// 提案の判断シートも面談の判断シートも、選ぶまで閉じられない。次の人
  /// （2人目）は、勝手に続けて開かず、もう一度ボタンを押してから開く.
  /// ホームのミッションのボタンと「月を進める」だけがここへ入る.
  Future<void> _runForcedSales() async {
    if (_forcedSalesBusy || !_forcedSalesReady) return;
    _forcedSalesBusy = true;
    try {
      var proposed = false;
      // 提案→面談の2手で足りるが、念のため上限を置く.
      for (var round = 0; round < 3 && _forcedSalesReady; round++) {
        final before = _game;
        final proposal = PublicDemoForcedSales.nextProposal(_game);
        if (proposal != null) {
          // 1人ぶんを終えたら止める（次の人の提案を続けて開かない）.
          if (proposed) break;
          await _forcedProposal(proposal.engineerId, proposal.projects);
          proposed = true;
        } else if (PublicDemoForcedSales.nextInterview(_game)
            case final decision?) {
          await _forcedInterview(decision);
          // 面談まで済んだら、この操作はここまで.
          if (!identical(before, _game)) break;
        } else {
          break;
        }
        // 何も進まなかったとき（面談ミニゲームを途中で閉じたなど）は止める。
        // 判断はホームの「次にやること」に残る.
        if (identical(before, _game)) break;
      }
    } finally {
      _forcedSalesBusy = false;
    }
  }

  /// 強制の提案: 案件を選ぶと、盛らずにそのまま提案する.
  Future<void> _forcedProposal(
    String engineerId,
    List<PublicDemoProjectCandidate> projects,
  ) async {
    final choice = await showPublicDemoDecisionSheet(
      context,
      PublicDemoForcedSales.proposalSpec(
        _game,
        engineerId: engineerId,
        projects: projects,
      ),
      forced: true,
    );
    if (!mounted || choice == null || !choice.startsWith('propose:')) return;
    final result = PublicDemoSalesDecisions.propose(
      _game,
      engineerId: engineerId,
      projectId: choice.substring('propose:'.length),
    );
    if (identical(result.aggregate, _game)) return;
    _setState(() => _highlightProjectId = null);
    _commitAggregate(result.aggregate);
  }

  /// 強制の面談: 同席するかどうかだけ選んで、面談ミニゲームから合否へ進む.
  Future<void> _forcedInterview(PublicDemoPendingDecision decision) async {
    final engineerId = decision.engineerId;
    if (engineerId == null) return;
    final choice = await showPublicDemoDecisionSheet(
      context,
      PublicDemoForcedSales.interviewSpec(_game, decision),
      forced: true,
    );
    if (!mounted || choice == null) return;
    if (await _playInterviewGame(engineerId, attended: choice == 'attend')) {
      return;
    }
    // 面談ミニゲームを開けないとき（行動が足りない等）は、通常の面談と同じ
    // コマンドで合否まで進める.
    final result = PublicDemoDecisions.apply(_game, decision, choice);
    if (identical(result.aggregate, _game)) return;
    _commitAggregate(result.aggregate);
    if (result.outcome case final outcome? when mounted) {
      await showPublicDemoOutcomeSheet(
        context,
        success: outcome.success,
        title: outcome.title,
        line: outcome.line,
        personId: outcome.personId,
        detail: outcome.detail,
      );
      if (_game.holdsOffers(engineerId)) await _openJoinOffer(engineerId);
    }
  }

  /// Opens the 判断シート of [decision] and applies the choice.
  ///
  /// 第3.5段階: 判断シートのない判断（待機中の人を案件に入れる・昇給・
  /// 創業メンバーのフォロー）は、営業タブの該当案件へ誘導するか、その判断の
  /// ダイアログを開く。旧画面（案件マッチング・オファー比較）へは遷移しない。
  Future<void> _openDecision(PublicDemoPendingDecision decision) async {
    await _openDecisionSheet(decision);
    // 序盤の強制イベント: この判断で2人目の提案ができるようになったときなど.
    _scheduleForcedSales();
  }

  /// ガイドバー（ひより1行）のタップ: 該当の画面へ移るだけで、実行はしない
  /// （PR #361 のショートカット化の意図。2026-12-24: 推奨の行動がタップで
  /// そのまま実行されていた）。判断のシートがあるものはシートを開き、
  /// シートのない推奨の行動は、そのボタンがあるホームのカードへ移る.
  void _goToDecision(PublicDemoPendingDecision decision) {
    if (decision.kind == PublicDemoDecisionKind.monthTask) {
      _switchTab(_S._homeTabIndex);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          publicDemoSnackBar(
            content: Text('ホームの「${decision.buttonLabel}」を押すと進みます。'),
          ),
        );
      return;
    }
    unawaited(_openDecision(decision));
  }

  /// Pマーク／ISMSの申請シート（営業タブ・メニュー・壁の額縁から）.
  Future<void> _openPrivacyCert() =>
      _openDecision(PublicDemoPrivacyDecisions.decisionFor(_game));

  /// 自社開発のリリースの結果（リリースの締めを済ませた直後に1回だけ出す）.
  Future<void> _showInHouseRelease(int closedMonth) async {
    final released = _game.inHouseLog.projects
        .where((p) => !p.isWithdrawn && p.lastDevMonth == closedMonth)
        .firstOrNull;
    if (released == null) return;
    final outcome = released.outcome!;
    final body = switch (outcome) {
      PublicDemoInHouseOutcome.hit =>
        '毎月${publicDemoManYen(released.monthlyRevenue)}の収益が入ります。企業価値にも乗ります。',
      PublicDemoInHouseOutcome.modest =>
        '毎月${publicDemoManYen(released.monthlyRevenue)}の収益が入ります。当たりとは言えませんが、開発費は取り返せる見込みです。',
      PublicDemoInHouseOutcome.flop =>
        '収益は入りません。開発費${publicDemoManYen(released.totalFee)}と、担当が参画に出ていれば稼げた分が消えました。',
    };
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('public-demo-in-house-release-dialog'),
        title: Text('『${released.theme.label}』をリリース：${outcome.label}！'),
        content: Text(body),
        actions: [
          FilledButton(
            key: const Key('public-demo-in-house-release-ok'),
            onPressed: () => Navigator.pop(context),
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }

  /// ホームの「事業」の入口（2026-12-22 指摘5）. 開いていない間も、条件と
  /// 今の到達度を札に出す。鍵の札を押すと、条件の説明（営業タブと同じカード）.
  List<PublicDemoBusinessEntry> _businessEntries(_GuideFocus? focus) {
    final game = _game;
    if (!game.contractWorkEntryVisible && !game.inHouseEntryVisible) {
      return const [];
    }
    final work = game.contractWork;
    final contractLocked =
        !game.contractWorkUnlocked && work.acceptedCount == 0;
    final contractAttention =
        game.contractOffer != null || game.contractDelayDue != null;
    final contractStatus = contractLocked
        ? '社員${game.employeeCount}/${PublicDemoContractRules.unlockEngineerCount}名で解放'
        : work.active != null
        ? '進行中'
        : game.contractDelayDue != null
        ? '遅れ・対応が必要'
        : game.contractOffer != null
        ? '依頼が届いています'
        : '解放済み・依頼待ち';
    final inHouseLock = game.inHouseLockReason;
    final current = game.inHouseCurrent;
    final inHouseStatus = inHouseLock != null
        ? '2年目か${PublicDemoInHouse.unlockEngineerCount}名で解放'
        : current != null
        ? '開発中 ${game.state.month - current.startMonth}/'
              '${PublicDemoInHouse.devMonths}か月'
        : '解放済み・開発に回せます';
    void openLocked(Widget card) {
      unawaited(
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (sheetContext) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SingleChildScrollView(child: card),
            ),
          ),
        ),
      );
    }

    return [
      if (game.contractWorkEntryVisible)
        PublicDemoBusinessEntry(
          id: 'contract-work',
          icon: Icons.assignment_turned_in_outlined,
          title: '受託案件',
          status: contractStatus,
          locked: contractLocked,
          attention: contractAttention,
          glow:
              focus?.glows(
                _GuideSpot.businessEntry,
                PublicDemoGuide.contractUnlockKey,
              ) ??
              false,
          onTap: () {
            if (contractLocked) {
              openLocked(
                PublicDemoContractWorkCard(
                  aggregate: game,
                  onOpen: () {},
                  cardKey: 'public-demo-home-contract-work-card',
                ),
              );
            } else if (contractAttention) {
              unawaited(_openContractWork());
            } else {
              _markGuideTipSeen(PublicDemoGuide.contractUnlockKey);
              openLocked(
                PublicDemoContractWorkCard(
                  aggregate: game,
                  onOpen: () {},
                  cardKey: 'public-demo-home-contract-work-card',
                ),
              );
            }
          },
        ),
      if (game.inHouseEntryVisible)
        PublicDemoBusinessEntry(
          id: 'in-house',
          icon: Icons.rocket_launch_outlined,
          title: '自社開発',
          status: inHouseStatus,
          locked: inHouseLock != null,
          glow:
              focus?.glows(
                _GuideSpot.businessEntry,
                PublicDemoGuide.inHouseUnlockKey,
              ) ??
              false,
          onTap: () {
            if (inHouseLock != null) {
              openLocked(
                PublicDemoInHouseCard(
                  aggregate: game,
                  onOpen: () {},
                  cardKey: 'public-demo-home-in-house-card',
                ),
              );
            } else {
              unawaited(_openInHouse());
            }
          },
        ),
    ];
  }

  /// 自社開発の画面（営業タブ・メニューの入口から）.
  Future<void> _openInHouse() async {
    _markGuideTipSeen(PublicDemoGuide.inHouseUnlockKey);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) =>
            PublicDemoInHouseSheet(game: _game, onCommit: _commitAggregate),
      ),
    );
  }

  /// 受託案件のオファー・遅れの判断シート（営業タブのカードから）.
  Future<void> _openContractWork() async {
    _markGuideTipSeen(PublicDemoGuide.contractUnlockKey);
    final decision = PublicDemoContractWorkDecisions.decisionFor(_game);
    if (decision != null) await _openDecision(decision);
  }

  /// 案内の出し終わり（解放の告知は、入口のカードを開いたら出し終える）.
  void _markGuideTipSeen(String tip) {
    if (_guideSeenTips.contains(tip)) return;
    _setState(() => _guideSeenTips = {..._guideSeenTips, tip});
    unawaited(_guideStore.markTipSeen(tip));
  }

  Future<void> _openDecisionSheet(PublicDemoPendingDecision decision) async {
    // 1年目のガイド: ミッション・初めての判断の案内は、その判断を開いたら
    // 出し終える.
    final hint = _guideHint;
    if (hint?.tipKey case final tip? when hint!.decisionId == decision.id) {
      _markGuideTipSeen(tip);
    }
    // 最初の2人の提案・面談（強制）は、ミッションのボタンを押したときに開く.
    if ((decision.kind == PublicDemoDecisionKind.placeIdle ||
            decision.kind == PublicDemoDecisionKind.attendInterview) &&
        _forcedSalesPending) {
      await _runForcedSales();
      return;
    }
    // 待機の人を提案できない理由: 案件と理由の一覧（研修が必要な人は社員詳細）.
    if (decision.kind == PublicDemoDecisionKind.idleBlocked) {
      final engineerId = decision.engineerId!;
      final untrained = PublicDemoSalesDecisions.untrainedIdleEngineers(
        _game,
      ).any((e) => e.id == engineerId);
      if (untrained) {
        await _openDecision(
          PublicDemoSalesDecisions.employeeDecision(_game, engineerId),
        );
      } else {
        await _proposeFromEmployee(engineerId);
      }
      return;
    }
    // 合格オファーの比較（月を進める前の強制の選択もここ）.
    if (decision.kind == PublicDemoDecisionKind.joinOffer &&
        decision.engineerId != null) {
      await _openJoinOffer(decision.engineerId!, forced: decision.mustDecide);
      return;
    }
    // 上位面談に合格済み: 面談の判断シートは出さず、結果連絡へ.
    if (decision.kind == PublicDemoDecisionKind.attendInterview &&
        decision.engineerId != null &&
        _stageOf(decision.engineerId!) ==
            PublicDemoSalesStage.partnerInterviewPassed) {
      await _resumeClientResult(decision.engineerId!);
      return;
    }
    if (!PublicDemoDecisions.hasSheet(decision)) {
      switch (decision.kind) {
        case PublicDemoDecisionKind.placeIdle:
          _setState(() => _highlightProjectId = decision.projectId);
          _switchTab(_S._salesTabIndex);
        case PublicDemoDecisionKind.raise:
          final index = workflow.applicants.indexWhere(
            (a) => a.id == decision.applicantId,
          );
          if (index >= 0) await raise(index);
        case PublicDemoDecisionKind.summerBonus:
          await decideSummerBonus();
        case PublicDemoDecisionKind.founderFollowUp:
          final engineer = workflow.engineers
              .where((e) => e.id == decision.engineerId)
              .firstOrNull;
          if (engineer != null) await founderFollowUp(engineer);
        case PublicDemoDecisionKind.monthTask:
          final candidate = _recommendedActionCandidates
              .where(
                (c) => 'month-task:${_monthTaskId(c.action)}' == decision.id,
              )
              .firstOrNull;
          candidate?.invoke();
        default:
          break;
      }
      return;
    }
    // 採用面談ミニゲーム（2026-12-18）: 面談が終わった人の採否は、シートでは
    // なく、提示額ごとの成功率が出るミニゲームの画面で決める.
    final hiringId = _hiringApplicantId(decision);
    if (hiringId != null && _game.hiringInterviewComplete(hiringId)) {
      await _playHiringInterview(hiringId);
      return;
    }
    final spec = PublicDemoDecisions.specFor(_game, decision);
    var choice = await showPublicDemoDecisionSheet(context, spec);
    if (!mounted || choice == null) return;
    // 撤退・契約を延長しない: 取り返しにくいので、確認を1回挟む.
    if ((choice == 'withdraw' || choice == 'nonRenewal') &&
        decision.engineerId != null) {
      final confirmed = await showPublicDemoDecisionSheet(
        context,
        PublicDemoSalesDecisions.contractConfirmSpec(
          _game,
          engineerId: decision.engineerId!,
          optionId: choice,
        ),
      );
      if (!mounted || confirmed != choice) return;
    }
    // 帰社日の廃止: 取り返しにくく、並びの入れ替わりで誤って押した事故があるため、
    // 確認を1回挟む（「やめる」なら何も決めず、判断は残る）.
    if (choice == PublicDemoReturnDayDecisions.abolishOptionId &&
        decision.kind == PublicDemoDecisionKind.returnDay) {
      final confirmed = await showPublicDemoDecisionSheet(
        context,
        PublicDemoReturnDayDecisions.abolishConfirmSpec(_game),
      );
      if (!mounted || confirmed != choice) return;
    }
    // 初回だけ強制の「取引先を増やしますか？」: 「増やす」なら続けてタイプを選ぶ.
    // タイプを選ばずに閉じたら何も決まらず、まだ強制のまま残る.
    if (decision.kind == PublicDemoDecisionKind.prospect &&
        choice == PublicDemoSalesDecisions.prospectYesOptionId) {
      final picked = await showPublicDemoDecisionSheet(
        context,
        PublicDemoSalesDecisions.prospectTypeSpec(_game, decision),
      );
      if (!mounted || picked == null) return;
      choice = picked;
    }
    // 採用前・採用提示シートから「移転先を選ぶ」を選んだら移転シートを開く.
    if (choice == 'move-office') {
      final move = PublicDemoOfficeDecisions.decisionFor(_game);
      if (move != null) await _openDecision(move);
      return;
    }
    // 採用面談ミニゲーム: 「面談する」を選んだら、履歴書のあと3問の面談へ
    // （面接の行動1は最初の質問に答えたときに使う）.
    if (hiringId != null && choice == 'interview') {
      await _playHiringInterview(hiringId);
      return;
    }
    // 1on1ミニゲーム（Owner決定 2026-12-19）: 「1on1で話す」を選んだら、
    // 顔と様子を見て聞き方を選ぶ3問へ（行動1は最初の質問に答えたときに使う）.
    if (choice == 'talk' &&
        decision.engineerId != null &&
        (decision.kind == PublicDemoDecisionKind.employee ||
            decision.kind == PublicDemoDecisionKind.trainIdle ||
            decision.kind == PublicDemoDecisionKind.departureWarning)) {
      await _playOneOnOne(decision.engineerId!);
      return;
    }
    // 社員詳細の「案件を提案する」（Owner決定 2026-12-21）: 提案先の案件を
    // 選んで、ふだんの提案の流れ（盛る→同席→合否）へ.
    if (choice == 'propose' &&
        decision.engineerId != null &&
        (decision.kind == PublicDemoDecisionKind.employee ||
            decision.kind == PublicDemoDecisionKind.trainIdle)) {
      await _proposeFromEmployee(decision.engineerId!);
      return;
    }
    // 2026-12-17: 提案〜面談〜合否は一本道. 出す人を選んだら、スキル
    // シートの出し方（盛るか）→ 同席するか、と続けて決め、合否まで進む.
    if (decision.kind == PublicDemoDecisionKind.proposeProject &&
        choice.startsWith('propose:') &&
        decision.projectId != null) {
      await _proposeAndInterview(
        choice.substring('propose:'.length),
        decision.projectId!,
      );
      return;
    }
    // 面談ミニゲーム（2026-12-17）: 帳簿の案件の面談は、3問のミニゲームで
    // 合否まで進む（同席なら振る舞いを選び、同席しなければ自動で見せる）.
    if (decision.kind == PublicDemoDecisionKind.attendInterview &&
        (choice == 'attend' || choice == 'alone') &&
        decision.engineerId != null &&
        await _playInterviewGame(
          decision.engineerId!,
          attended: choice == 'attend',
        )) {
      return;
    }
    final before = _game;
    final result = PublicDemoDecisions.apply(_game, decision, choice);
    // 2026-12-26: 「増やさない」「まだしない」を選んだ月は、同じ案内を
    // 任意の判断として出し直さない（決定済みの見送り）.
    if ((PublicDemoDecisions.dismisses(decision, choice) &&
            identical(result.aggregate, before)) ||
        choice == 'prospect:none' ||
        choice == 'recruit:later') {
      _setState(() => _dismissedDecisionKeys.add('${s.month}:${decision.id}'));
    }
    if (decision.kind == PublicDemoDecisionKind.proposeProject &&
        !identical(result.aggregate, before)) {
      _setState(() => _highlightProjectId = null);
    }
    _commitAggregate(result.aggregate);
    switch (result.followUp) {
      case PublicDemoDecisionFollowUp.openPeople:
        _switchTab(_S._employeesTabIndex);
      case PublicDemoDecisionFollowUp.openSales:
        _switchTab(_S._salesTabIndex);
      case PublicDemoDecisionFollowUp.none:
        break;
    }
    if (identical(result.aggregate, before) || !mounted) return;
    if (result.outcome case final outcome?) {
      // 1年目のガイド: 見送られた面談の理由を吹き出しで1行だけ繰り返す.
      _setState(
        () => _guideFailureLine = outcome.success ? null : outcome.line,
      );
      // 2026-12-20: 面談の合否・見送りは大きく出すが、ただの「受注OK」「開拓OK」
      // のような成功の確認は、OKを押させずに上のトーストで伝える.
      // 2026-12-27: 入社前提案の受注は、取引先・案件・単価がトーストに
      // 収まらないのでシートで出す.
      if (outcome.success &&
          !outcome.needsSheet &&
          choice != 'negotiate' &&
          decision.kind != PublicDemoDecisionKind.attendInterview) {
        ScaffoldMessenger.of(context).showSnackBar(
          publicDemoSnackBar(content: Text('${outcome.title}：${outcome.line}')),
        );
        return;
      }
      await showPublicDemoOutcomeSheet(
        context,
        success: outcome.success,
        title: outcome.title,
        line: outcome.line,
        personId: outcome.personId,
        detail: outcome.detail,
      );
      if (decision.kind == PublicDemoDecisionKind.attendInterview &&
          decision.engineerId != null &&
          _game.holdsOffers(decision.engineerId!)) {
        await _openJoinOffer(decision.engineerId!);
      }
      return;
    }
    final option = spec.options.where((o) => o.id == choice).firstOrNull;
    if (option != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        publicDemoSnackBar(content: Text('「${option.label}」に決めました。')),
      );
    }
  }

  /// 採用面談ミニゲームで扱う応募者の id（技術者の応募者か、営業の応募者）.
  /// 採用面談・採否の判断でなければ null.
  String? _hiringApplicantId(PublicDemoPendingDecision decision) {
    switch (decision.kind) {
      case PublicDemoDecisionKind.candidateInterview:
      case PublicDemoDecisionKind.hireDecision:
        return decision.applicantId;
      case PublicDemoDecisionKind.salesRep
          when decision.id == 'sales-candidate' || decision.id == 'sales-hire':
        return _game.management.salesApplicant?.id;
      default:
        return null;
    }
  }

  /// 1on1ミニゲーム（Owner決定 2026-12-19）を開く.
  Future<void> _playOneOnOne(String engineerId) async {
    if (_game.oneOnOneSubjectFor(engineerId) == null) return;
    await showPublicDemoOneOnOne(
      context,
      engineerId: engineerId,
      currentGame: () => _game,
      commit: _commitAggregate,
    );
    if (!mounted) return;
    _setState(() {});
  }

  /// 採用面談ミニゲーム（Owner決定 2026-12-18）を開く.
  Future<void> _playHiringInterview(String applicantId) async {
    if (_game.hiringSubjectFor(applicantId) == null) return;
    await showPublicDemoHiringInterview(
      context,
      applicantId: applicantId,
      currentGame: () => _game,
      commit: _commitAggregate,
      onMoveOffice: (dialogContext) async {
        final move = PublicDemoOfficeDecisions.decisionFor(_game);
        if (move == null) return null;
        final spec = PublicDemoOfficeDecisions.specFor(_game, move);
        final picked = await showPublicDemoDecisionSheet(dialogContext, spec);
        if (!mounted || picked == null) return null;
        final next = PublicDemoOfficeDecisions.apply(_game, picked).aggregate;
        if (identical(next, _game)) return null;
        _commitAggregate(next);
        return next;
      },
    );
    if (!mounted) return;
    _setState(() {});
  }

  /// 帰社日（2026-12-17）: 帰社日シートで今月の方針を決める（行動は使わない）.
  /// 出向先ボード（2026-12-18）: 壁のホワイトボードを押すとモーダル. 人の行を
  /// 押すと、その人の判断待ちがあれば開き、なければ社員タブへ.
  Future<void> _openDispatchBoard(
    List<PublicDemoPendingDecision> pending,
  ) async {
    final board = PublicDemoHomeRoster.of(_game, pending: pending).board;
    final id = await showPublicDemoDispatchBoard(context, board);
    if (!mounted || id == null) return;
    final decision = pending
        .where((d) => d.engineerId == id || d.personId == id)
        .firstOrNull;
    if (decision != null) {
      await _openDecision(decision);
    } else {
      _switchTab(_S._employeesTabIndex);
    }
  }

  /// 業界ニュースの詳細。悪いニュースに対応を選んだら実行する.
  Future<void> _openIndustryNews() async {
    final startMonth = await showPublicDemoNewsSheet(context, _game);
    if (!mounted || startMonth == null) return;
    final next = _game.respondToNews(startMonth);
    if (identical(next, _game)) return;
    _commitAggregate(next);
    ScaffoldMessenger.of(context).showSnackBar(
      publicDemoSnackBar(content: Text('ニュースに対応しました。今月の締めで費用を払います。')),
    );
  }

  Future<void> _openReturnDay() async {
    if (_game.returnDayBlockReason != null) return;
    final policy = await showPublicDemoReturnDaySheet(context, _game);
    if (!mounted || policy == null) return;
    final next = _game.chooseReturnDay(policy);
    if (!identical(next, _game)) {
      _commitAggregate(next);
      ScaffoldMessenger.of(context).showSnackBar(
        publicDemoSnackBar(content: Text('帰社日を「${policy.label}」にしました。')),
      );
    }
    // 前回のやることは自動で続く。開いたときは、やることも変えられる.
    final activity = PublicDemoReturnDayDecisions.activityChangeDecision(_game);
    if (activity != null && mounted) await _openDecision(activity);
  }

  /// 提案の一本道（2026-12-17）: スキルシートの出し方（盛るなら、ひよりが
  /// 「本当にやりますか」と止める）→ 提案 → 面談に同席するかの判断シート.
  /// 途中で閉じたら、そこで止まる（提案前なら何も変わらない）.
  /// 社員詳細から提案する: 提案先の案件を選んでから、ふだんの提案の流れへ.
  Future<void> _proposeFromEmployee(String engineerId) async {
    final picked = await showPublicDemoDecisionSheet(
      context,
      PublicDemoSalesDecisions.employeeProposeSpec(_game, engineerId),
    );
    if (!mounted || picked == null || !picked.startsWith('project:')) return;
    await _proposeAndInterview(engineerId, picked.substring('project:'.length));
  }

  Future<void> _proposeAndInterview(String engineerId, String projectId) async {
    final sheet = await showPublicDemoDecisionSheet(
      context,
      PublicDemoSalesDecisions.skillSheetSpec(
        _game,
        engineerId: engineerId,
        projectId: projectId,
      ),
    );
    if (!mounted || sheet == null) return;
    var padded = sheet == 'pad';
    if (padded) {
      final confirm = await showPublicDemoDecisionSheet(
        context,
        PublicDemoSalesDecisions.paddingConfirmSpec(
          _game,
          engineerId: engineerId,
        ),
      );
      if (!mounted || confirm == null) return;
      padded = confirm == 'pad';
    }
    final before = _game;
    final result = PublicDemoSalesDecisions.propose(
      _game,
      engineerId: engineerId,
      projectId: projectId,
      padded: padded,
    );
    if (identical(result.aggregate, before)) return;
    _setState(() => _highlightProjectId = null);
    _commitAggregate(result.aggregate);
    final attend = PublicDemoSalesDecisions.attendDecisionFor(
      _game,
      engineerId,
    );
    if (attend != null && mounted) await _openDecision(attend);
  }

  PublicDemoSalesStage? _stageOf(String engineerId) =>
      workflow.engineers.where((e) => e.id == engineerId).firstOrNull?.stage;

  /// 上位面談のミニゲームを開き、終わったら結果を反映する（Owner決定
  /// 2026-12-19）. 合格なら合格の演出 →「客先面談の結果を受ける」→ 上位会社の
  /// 担当からの連絡、と進む。帳簿の案件の面談でなければ（またはまだ上位面談
  /// の前でなければ）false を返し、これまでどおりに進める.
  Future<bool> _playInterviewGame(
    String engineerId, {
    required bool attended,
  }) async {
    final stage = _stageOf(engineerId);
    if (stage == PublicDemoSalesStage.partnerInterviewPassed) {
      // 上位面談には合格済み（保存から再開）: 結果連絡から続ける.
      await _resumeClientResult(engineerId);
      return true;
    }
    if (stage != PublicDemoSalesStage.introduced) return false;
    if (attended && _game.state.salesRemaining <= 0) return false;
    final partner = _game.interviewPlanFor(
      engineerId,
      partner: true,
      attended: attended,
    );
    if (partner == null) return false;
    PublicDemoDecisionResult? partnerResult;
    PublicDemoDecisionOutcome? clientOutcome;
    PublicDemoInterviewRun? clientRun;
    final before = _game;
    final review = _interviewReviewInputs(engineerId);
    await showPublicDemoInterviewGame(
      context,
      engineerId: engineerId,
      partner: partner,
      decisiveWorkLine: review.decisiveWorkLine,
      payNote: review.payNote,
      padded: review.padded,
      clientRun: () => clientRun,
      clientOutlook: () =>
          PublicDemoSalesDecisions.clientOutlookLine(_game, engineerId),
      onPartnerFinished: (moves) {
        partnerResult = PublicDemoSalesDecisions.attendPartner(
          before,
          engineerId,
          attended: attended,
          moves: moves,
        );
        // 上位面談の結果はここで保存する（合格後・結果連絡の前で閉じても、
        // 続きから再開できる）.
        if (partnerResult != null &&
            !identical(partnerResult!.aggregate, before)) {
          _commitAggregate(partnerResult!.aggregate);
        }
        return partnerResult?.outcome;
      },
      onReceiveClientResult: () {
        // 受ける前の状態から、判定と同じ客先の進行を残す（振り返り用）.
        clientRun = _game.bookInterviewRunFor(engineerId, partner: false);
        final received = PublicDemoSalesDecisions.receiveClientResult(
          _game,
          engineerId,
        );
        if (!identical(received.aggregate, _game)) {
          _commitAggregate(received.aggregate);
        }
        clientOutcome = received.outcome;
        return clientOutcome;
      },
    );
    if (!mounted || partnerResult == null) return true;
    if (identical(partnerResult!.aggregate, before)) return true;
    await _afterInterview(engineerId, clientOutcome ?? partnerResult!.outcome);
    return true;
  }

  /// 上位面談に合格して、まだ客先の結果を受けていない人の続き.
  Future<void> _resumeClientResult(String engineerId) async {
    final partner = _game.interviewPlanFor(
      engineerId,
      partner: true,
      attended: true,
    );
    PublicDemoDecisionOutcome? received;
    // 再開時は上位面談の選び方が残っていないので、客先の分だけ振り返る.
    final review = _interviewReviewInputs(engineerId);
    final partnerGauge = _game.partnerInterviewGaugeFor(engineerId);
    PublicDemoInterviewRun? clientRun;
    final outcome = await showPublicDemoClientResult(
      context,
      engineerId: engineerId,
      engineerName: PublicDemoSalesDecisions.nameOf(_game, engineerId),
      interviewerId:
          partner?.interviewerId ?? PublicDemoInterviewPlan.clientInterviewerId,
      clientOutlook: () =>
          PublicDemoSalesDecisions.clientOutlookLine(_game, engineerId),
      onReview: () {
        final run = clientRun;
        if (run == null) return;
        showPublicDemoInterviewReview(
          context,
          decisiveWorkLine: review.decisiveWorkLine,
          sections: [
            PublicDemoInterviewReviewSection.of(
              run,
              padded: review.padded,
              partnerGauge: partnerGauge,
            ),
          ],
          payNote: review.payNote,
        );
      },
      onReceive: () {
        clientRun = _game.bookInterviewRunFor(engineerId, partner: false);
        final result = PublicDemoSalesDecisions.receiveClientResult(
          _game,
          engineerId,
        );
        if (!identical(result.aggregate, _game)) {
          _commitAggregate(result.aggregate);
        }
        received = result.outcome;
        return received;
      },
    );
    if (!mounted) return;
    await _afterInterview(engineerId, outcome ?? received);
  }

  /// 振り返り（2026-12-30）に使う、面談前の単価・月給・盛りの有無・決め手の仕事.
  ({String decisiveWorkLine, PublicDemoInterviewPayNote? payNote, bool padded})
  _interviewReviewInputs(String engineerId) {
    final projectId = workflow.matchingProposalFor(engineerId)?.projectId;
    final padded =
        projectId != null &&
        _game.management.clientBook.isPadded(engineerId, projectId);
    final price = PublicDemoAssignmentPricing.bookContractPrice(
      state: _game.state,
      engineerId: engineerId,
      projectId: projectId,
      withNegotiation: false,
    );
    final salary = PublicDemoFrameDisplay.monthlySalaryOf(_game, engineerId);
    return (
      decisiveWorkLine: PublicDemoDecisiveWork.lineFor(
        _game,
        engineerId,
        projectId,
      ),
      padded: padded,
      payNote: price == null || salary <= 0
          ? null
          : PublicDemoInterviewPayNote(
              engineerName: PublicDemoSalesDecisions.nameOf(_game, engineerId),
              monthlyRate: price.$2,
              monthlySalary: salary,
              monthlyLaborCost: PublicDemoFrameDisplay.laborCostOf(
                _game,
                engineerId,
              ),
            ),
    );
  }

  /// 面談のあと: 見送りなら理由を1行残し、客先も合格なら参画先を決める.
  Future<void> _afterInterview(
    String engineerId,
    PublicDemoDecisionOutcome? outcome,
  ) async {
    if (!mounted) return;
    // 1年目のガイド: 見送られた面談の理由を吹き出しで1行だけ繰り返す.
    _setState(
      () => _guideFailureLine = outcome == null || outcome.success
          ? null
          : outcome.line,
    );
    if (_game.holdsOffers(engineerId)) await _openJoinOffer(engineerId);
  }

  /// 参画先の決定（Owner決定 2026-12-19）: 合格オファーを比べて1つ選ぶ。
  /// 選んだら単価交渉へ進み、選ばなかったオファーは断りの連絡を入れる。
  /// 別の案件にも提案するなら営業タブへ、すべて断ることもできる.
  Future<void> _openJoinOffer(String engineerId, {bool forced = false}) async {
    if (!mounted) return;
    final held = _game.heldOffersFor(engineerId);
    if (held.isEmpty) return;
    final choice = await showPublicDemoJoinOffer(
      context,
      aggregate: _game,
      engineerId: engineerId,
      canProposeMore:
          _game.state.month <= PublicDemoContract.fiscalYearLastMonth &&
          PublicDemoForcedSales.candidateProjects(_game, engineerId).isNotEmpty,
      forced: forced,
    );
    if (!mounted || choice == null) return;
    final name = PublicDemoSalesDecisions.nameOf(_game, engineerId);
    if (choice == 'more') {
      _switchTab(_S._salesTabIndex);
      return;
    }
    final heldBefore = PublicDemoOfferSummary.heldOf(_game, engineerId);
    final trustBefore = _trustsOf(heldBefore);
    if (choice == 'declineAll') {
      final declined = _game.declineAllOffers(engineerId);
      _commitAggregate(declined.aggregate);
      if (!mounted) return;
      await showPublicDemoDeclineNotice(
        context,
        engineerId: engineerId,
        engineerName: name,
        declined: heldBefore,
        trustDropped: _trustDropped(heldBefore, trustBefore),
      );
      return;
    }
    if (!choice.startsWith('join:')) return;
    final projectId = choice.substring('join:'.length);
    final selected = _game.selectOffer(engineerId, projectId);
    if (identical(selected, _game)) return;
    _commitAggregate(selected);
    await _openRateOfferIfAny(engineerId);
    if (!mounted) return;
    // 参画が決まったら、選ばなかったオファーへ断りの連絡.
    if (_game.holdsOffers(engineerId)) return;
    final others = [
      for (final o in heldBefore)
        if (o.projectId != projectId) o,
    ];
    if (others.isEmpty) return;
    await showPublicDemoDeclineNotice(
      context,
      engineerId: engineerId,
      engineerName: name,
      declined: others,
      trustDropped: _trustDropped(others, trustBefore),
    );
  }

  Map<String, PublicDemoClientTrust?> _trustsOf(
    List<PublicDemoOfferSummary> offers,
  ) => {
    for (final o in offers) o.clientId: _game.clientBook.trustOf(o.clientId),
  };

  bool _trustDropped(
    List<PublicDemoOfferSummary> offers,
    Map<String, PublicDemoClientTrust?> before,
  ) => offers.any((o) {
    final was = before[o.clientId];
    final now = _game.clientBook.trustOf(o.clientId);
    return was != null && now != null && now.index < was.index;
  });

  /// 単価交渉（Owner決定 2026-12-18）: 参画先を選んだあとに「提示単価の
  /// まま受ける／単価を交渉する」を開く. 閉じたら判断待ちに残る（決めないまま
  /// 月を締めたら、提示単価のまま受ける）.
  Future<void> _openRateOfferIfAny(String engineerId) async {
    if (!mounted) return;
    final decision = PublicDemoSalesDecisions.rateOfferDecisionFor(
      _game,
      engineerId,
    );
    if (decision != null) await _openDecision(decision);
  }

  /// 社員タブに1人ずつ並べる（カードに入らない）候補者の数の上限.
  static const int _maxCandidateChips = 4;

  /// 応募者全員の一覧（押すと履歴書）.
  Future<void> _openCandidateList(
    List<PublicDemoCandidateCardData> candidates,
  ) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          key: const Key('public-demo-candidate-list'),
          shrinkWrap: true,
          children: [
            for (final data in candidates)
              ListTile(
                key: Key('public-demo-candidate-list-${data.applicantId}'),
                dense: true,
                leading: PublicDemoFace(personId: data.applicantId, size: 32),
                title: Text(data.interviewed ? '${data.name}（面接済）' : data.name),
                subtitle: Text(
                  '${PublicDemoAnnualIncome.requestedLabel(data.salary)}・'
                  '${switch (data.rateRange) {
                    null => '今は単価の目安なし',
                    (final low, final high) when low == high => '狙える単価${publicDemoManYen(low)}',
                    (final low, final high) => '狙える単価${(low / 10000).round()}〜${publicDemoManYen(high)}',
                  }}',
                ),
                onTap: () => Navigator.of(sheetContext).pop(data.applicantId),
              ),
          ],
        ),
      ),
    );
    if (!mounted || picked == null) return;
    await _openResume(picked);
  }

  /// 今月の必須と任意・繰越の振り分け（[PublicDemoAgendaLedger]）.
  PublicDemoAgendaPlan get _agendaPlan {
    final listed = _listedDecisions;
    final dismissedIds = _dismissedThisMonth;
    final plan = _agendaLedger.plan(
      runSeed: _game.state.runSeed,
      month: s.month,
      // 見送りにした判断も一覧に残すので、ここには含めて渡す.
      listed: s.isCloseBlocked
          ? const []
          : [
              ...listed,
              for (final d in PublicDemoDecisions.of(_game))
                if (d.listed &&
                    dismissedIds.contains(d.id) &&
                    !listed.any((l) => l.id == d.id))
                  d,
            ],
      dismissed: dismissedIds,
      head: _headDecision,
    );
    if (_agendaLedger.dirty) {
      _agendaLedger.dirty = false;
      unawaited(_agendaStore.save(_agendaLedger.encode()));
    }
    return plan;
  }

  /// ホームの「今月の必須N件」・キューが数える、必須のカード.
  List<PublicDemoDecisionGroup> get _requiredGroups =>
      publicDemoRequiredGroups(_agendaPlan.required, head: _headDecision);

  /// 「任意・繰越」の一覧を開き、選んだ1件を決める（または同じ種類を見送る）.
  Future<void> _openCarryList() async {
    final plan = _agendaPlan;
    final answer = await showPublicDemoCarryListSheet(
      context,
      carry: plan.carry,
      dismissed: plan.dismissed,
      carriedSince: _agendaLedger.carriedSince,
    );
    if (!mounted || answer == null) return;
    switch (answer) {
      case PublicDemoCarryDismiss(:final decisions):
        await _dismissTogether(decisions);
      case PublicDemoCarryOpen(:final decision):
        // 見送りにしたものを開き直すときは、見送りを取り消す.
        _setState(
          () => _dismissedDecisionKeys.remove('${s.month}:${decision.id}'),
        );
        await _openDecision(decision);
    }
  }

  /// まとめて見送る. 面接が始まっている人（面接の途中・採否の判断待ち）は、
  /// 今月だけの見送りにせず、面接を終える（1件ずつの「見送る」と同じ）。
  /// 取り消せないので名前を出して確かめる. やめたら何もせず `false`.
  Future<bool> _dismissTogether(
    List<PublicDemoPendingDecision> decisions,
  ) async {
    final interviews = {
      for (final d in decisions)
        if (PublicDemoDecisions.openInterviewName(_game, d) case final name?)
          d: name,
    };
    if (interviews.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('面接を終えて見送りますか？'),
          content: Text(
            '${interviews.values.join('・')}さんの採用は見送り、面接はこれで終了です。'
            '取り消せません。',
            key: const Key('public-demo-dismiss-interviews-message'),
          ),
          actions: [
            TextButton(
              key: const Key('public-demo-dismiss-interviews-cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('やめる'),
            ),
            FilledButton(
              key: const Key('public-demo-dismiss-interviews-ok'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('見送る（面接終了）'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return false;
      for (final d in interviews.keys) {
        final result = PublicDemoDecisions.apply(_game, d, 'decline');
        if (!identical(result.aggregate, _game)) {
          _commitAggregate(result.aggregate);
        }
      }
    }
    _setState(() {
      for (final d in decisions) {
        if (!interviews.containsKey(d)) {
          _dismissedDecisionKeys.add('${s.month}:${d.id}');
        }
      }
    });
    return true;
  }

  /// 判断を1件ずつイベントとして順に処理する（Owner決定 2026-12-20）.
  ///
  /// 先頭はホームのカード・ガイドと同じ [_headDecision]。同じ区分の判断は1件の
  /// カードに束ね（[publicDemoDecisionGroups]）、「1件ずつ決める」で中身を順に
  /// 開く。「あとで」は束ごと次へ送る（この周回だけ。判断は残る）。どちらかを
  /// 必ず選ぶ判断は「あとで」を出さない。[mustOnly] は月を進める前の確認で、
  /// 必須の判断だけを1件ずつ処理する.
  /// 処理したら `true`（判断が1件もなければ `false`）.
  Future<bool> _runDecisionQueue({bool mustOnly = false}) async {
    final deferred = <String>{};
    // 「今月の必須」があるあいだは必須だけを順に出す. なければ任意・繰越を出す.
    final fromRequired = !mustOnly && _requiredGroups.isNotEmpty;
    List<PublicDemoDecisionGroup> queue() => mustOnly
        // 月を進める前の確認は、判断の重要度の順（ホームの先頭とは別）.
        ? publicDemoDecisionGroups(
            PublicDemoDecisions.forcedOf(_game, dismissed: _dismissedThisMonth),
            mustOnly: true,
          )
        : fromRequired
        ? publicDemoRequiredGroups(
            _agendaPlan.required,
            head: _headDecision,
            deferred: deferred,
          )
        : publicDemoDecisionGroups(
            _agendaPlan.carry,
            head: _headDecision,
            deferred: deferred,
          );
    final first = queue();
    if (first.isEmpty) return false;
    var done = 0;
    final startTotal = first.length;
    while (mounted) {
      final rest = queue();
      if (rest.isEmpty) break;
      final group = rest.first;
      final total = math.max(startTotal, done + rest.length);
      // 必須が1件だけのときは、カードを挟まず判断シートを直接開く.
      final PublicDemoQueueAnswer? answer = mustOnly && total == 1
          ? PublicDemoQueueAnswer.decide
          : await showPublicDemoDecisionEventCard(
              context,
              group: group,
              position: done + 1,
              total: total,
              remainingCards: rest.length,
              remainingDecisions: rest.fold<int>(0, (n, g) => n + g.count),
              canDefer: !mustOnly,
              canPickFromList:
                  !mustOnly && rest.fold<int>(0, (n, g) => n + g.count) >= 2,
            );
      if (!mounted || answer == null) break;
      // 束の中身がすべて片づいた（または送った）数だけ進める. 束が1件に
      // 減って id が変わっても、中身が残っていれば進めない.
      void advance() {
        final now = {
          for (final g in queue())
            for (final d in g.members) d.id,
        };
        done += rest
            .where((g) => g.members.every((d) => !now.contains(d.id)))
            .length;
      }

      if (answer == PublicDemoQueueAnswer.later) {
        deferred.addAll([for (final d in group.members) d.id]);
        advance();
        continue;
      }
      if (answer == PublicDemoQueueAnswer.pickFromList) {
        final picked = await showPublicDemoPendingListSheet(context, [
          for (final g in rest) ...g.members,
        ], groups: rest);
        if (!mounted || picked == null) break;
        await _openDecision(picked);
        if (!mounted) break;
        final stillPending = _listedDecisions.any((d) => d.id == picked.id);
        if (stillPending || _selectedTabIndex != _S._homeTabIndex) break;
        advance();
        continue;
      }
      if (answer == PublicDemoQueueAnswer.batchDismiss) {
        // 束の中身をまとめて今月見送りにする（必須・期限つき契約更新は束ねて
        // いないので、見送れるものだけ）.
        if (!await _dismissTogether([
          for (final d in group.members)
            if (!d.mustDecide) d,
        ])) {
          continue;
        }
        advance();
        continue;
      }
      if (answer == PublicDemoQueueAnswer.batchConfirm) {
        // 同じ種類の確認・参画の開始を、まとめて実行する（1件ずつ選ぶのと同じ
        // 操作。行動もお金もかからない）.
        for (final member in group.members) {
          final result = PublicDemoDecisions.apply(
            _game,
            member,
            publicDemoBatchApplyOptions[member.kind]!,
          );
          if (!identical(result.aggregate, _game)) {
            _commitAggregate(result.aggregate);
          }
        }
        advance();
        continue;
      }
      if (answer == PublicDemoQueueAnswer.batchRenew) {
        // 期限の契約更新を、すべて同条件で更新する（1件ずつ決めるのと同じ操作）.
        for (final renewal in group.members) {
          final result = PublicDemoDecisions.apply(
            _game,
            renewal,
            PublicDemoRenewalChoice.renewSame.name,
          );
          if (!identical(result.aggregate, _game)) {
            _commitAggregate(result.aggregate);
          }
        }
        advance();
        continue;
      }
      final decision = group.focus;
      await _openDecision(decision);
      if (!mounted) break;
      // 選べたら次の1件へ。選ばずに閉じた・別のタブへ案内された判断は、
      // そこで止める（判断は残る）.
      final stillPending = _listedDecisions.any((d) => d.id == decision.id);
      if (stillPending || _selectedTabIndex != _S._homeTabIndex) break;
      advance();
    }
    return true;
  }

  Widget _buildNewHomeTab(BuildContext c) {
    final pending = _pendingDecisions;
    final listed = _listedDecisions;
    final mission = _monthMission;
    final hint = _guideHint;
    final next = _homeCardDecision(listed, mission, hint);
    // 序盤の選択肢を絞る（2026-12-16）: 山場のカードは出さないので、
    // 山場の判断も「ほかの判断」に入れる.
    final monthly = _monthlyPrimaryAction;
    final terminal = s.isFinanciallyTerminal;
    // 「今月の必須」はカードの枚数、「任意・繰越」は判断1つずつの数.
    final agenda = _agendaPlan;
    final requiredGroups = _requiredGroups;
    final carryCount = agenda.carry.length + agenda.dismissed.length;
    return PublicDemoHomeView(
      terminal: terminal,
      requiredCount: terminal ? 0 : requiredGroups.length,
      requiredUrgent: requiredGroups.any(
        (g) => g.isRenewalBundle || g.hasMust,
      ),
      carryCount: terminal ? 0 : carryCount,
      onOpenCarry: () => unawaited(_openCarryList()),
      business: terminal ? const [] : _businessEntries(_guideFocus(hint)),
      next: terminal || next == null
          ? null
          : PublicDemoNextActionData.of(_game, next),
      mission: terminal ? null : mission,
      monthReady: mission.buttonReady,
      glowNext: !terminal && _guideFocus(hint)?.spot == _GuideSpot.homeNext,
      glowMonth: !terminal && _guideFocus(hint)?.spot == _GuideSpot.homeMonth,
      glowRequired:
          !terminal && _guideFocus(hint)?.spot == _GuideSpot.homeRequired,
      blockReason: terminal ? null : _monthBlockReason,
      otherCount: terminal ? 0 : requiredGroups.length,
      cardUnlisted: next != null && !next.listed,
      onNext: () => unawaited(_openDecision(next!)),
      onOpenOthers: () => unawaited(_runDecisionQueue()),
      roster: terminal
          ? null
          : PublicDemoHomeRoster.of(_game, pending: pending),
      onOpenOffice: terminal
          ? null
          : () {
              final move = PublicDemoOfficeDecisions.decisionFor(_game);
              if (move != null) unawaited(_openDecision(move));
            },
      onOpenReturnDay: terminal ? null : () => unawaited(_openReturnDay()),
      onOpenBoard: terminal
          ? null
          : () => unawaited(_openDispatchBoard(pending)),
      onOpenCert: terminal ? null : () => unawaited(_openPrivacyCert()),
      cashRoad: terminal
          ? null
          : switch ((PublicDemoCashRoadData.of(_game), _game.moneyOutlook)) {
              (final road?, final outlook?) => PublicDemoCashRoad(
                data: road,
                onTap: () => unawaited(showPublicDemoMoneySheet(c, outlook)),
              ),
              _ => null,
            },
      newsStrip: !terminal && PublicDemoNewsStrip.visible(_game)
          ? PublicDemoNewsStrip(
              aggregate: _game,
              onOpen: () => unawaited(_openIndustryNews()),
            )
          : null,
      onOpenPeople: terminal ? null : () => _switchTab(_S._employeesTabIndex),
      onOpenPerson: terminal
          ? null
          : (id) {
              final decision = pending
                  .where((d) => d.engineerId == id || d.personId == id)
                  .firstOrNull;
              if (decision != null) {
                unawaited(_openDecision(decision));
              } else {
                _switchTab(_S._employeesTabIndex);
              }
            },
      pendingLabels: terminal
          ? const []
          : {for (final d in listed) d.kind.shortLabel}.toList(),
      forcedLabels: terminal
          ? const []
          : [
              for (final d in listed)
                if (d.mustDecide) d.title,
            ],
      // 年度が終わったあとは、月を進める代わりに「年度結果を見る」を固定表示
      // する（再読み込みしても同じ。行き止まりにしない）.
      monthLabel: terminal
          ? null
          : s.fiscalYearCompleted
          ? '年度結果を見る'
          : monthly?.label,
      scrollController: _scrollController,
      onAdvanceMonth: terminal
          ? null
          : s.fiscalYearCompleted
          ? () => unawaited(_showYearEndResult())
          : monthly == null || !monthly.enabled
          ? null
          : monthly.onPressed,
      alerts: [
        if (s.financialStatus == PublicDemoFinancialStatus.cashShortage)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PublicDemoCashShortageCard(
              state: s,
              nextClose: _nextCloseForecastEntry,
              onConfirm: () => unawaited(_runRescueEvent()),
            ),
          ),
        // 賞与の支払いで資金が足りなくなる見込み（2026-12-29）.
        if (_game.moneyOutlook case final outlook?
            when !s.isFinanciallyTerminal &&
                (outlook.bonusReserve?.isShortfall ?? false))
          // ホームは360×800に収めるので1行。積立の内訳はタップした先で出す.
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: InkWell(
              key: const Key('public-demo-bonus-shortage-alert'),
              onTap: () => unawaited(showPublicDemoMoneySheet(c, outlook)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  PublicDemoBonusReserveLines.homeLine(outlook.bonusReserve!),
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: PublicDemoFacePalette.danger,
                  ),
                ),
              ),
            ),
          ),
        if (s.isFinanciallyTerminal)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _bankruptcyTerminalCard(),
          ),
      ],
    );
  }

  /// 退職の記録（Owner決定 2026-12-21）: 社員タブの「退職した人」の入口.
  /// 退職した人がいるときだけ出て、押すと一覧（顔・名前・退職した年月・
  /// 在籍期間・理由）のシートが開く。この1行は「詳しい操作」の中（スクロール
  /// する画面）に置く。標準の画面は、募集ボタンの横の [PublicDemoDepartedChip].
  Widget _departedEntry() => PublicDemoDepartedEntry(
    management: _game.management,
    onOpen: _openDepartedSheet,
  );

  void _openReferralSheet() => unawaited(
    showPublicDemoReferralSheet(
      context,
      game: _game,
      onSelect: (to) => _commitAggregate(_game.changeReferralAllowance(to)),
    ),
  );

  void _openDepartedSheet() => unawaited(
    showPublicDemoDepartedSheet(
      context,
      list: PublicDemoDepartedData.of(_game.management),
    ),
  );

  /// 公開版検証の指摘: 名前付きの候補者12名以外（求人で生成された応募者と、
  /// その人が入社した社員）にも顔の絵を当てるため、今の状態の名前を絵の
  /// 引き当てに渡す（表示専用、セーブには持たない）.
  void _rememberPortraitNames() {
    PublicDemoPortraits.rememberNames({
      for (final applicant in workflow.applicants) applicant.id: applicant.name,
      for (final applicant in workflow.joinedApplicants)
        applicant.id: applicant.name,
      for (final engineer in workflow.engineers) engineer.id: engineer.name,
      // 退職した人の顔（退職の記録の一覧）も、同じ絵を当てる.
      for (final departure in _game.management.departures)
        departure.engineerId: departure.name,
      // 営業担当の応募者と、雇った営業担当（早川 誠は専用の絵）.
      if (_game.management.salesApplicant case final sales?)
        sales.personId: sales.name,
      _game.salesRepPersonId: _game.salesRepName,
      for (final staff in _game.salesStaffNames) staff.id: staff.name,
    });
    PublicDemoPortraits.rememberGenders({
      for (final applicant in workflow.applicants)
        applicant.id: applicant.effectiveGender,
      for (final engineer in workflow.engineers)
        engineer.id: _game.genderOfEngineer(engineer.id),
    });
    PublicDemoPortraits.rememberApplicants(workflow.applicants);
    PublicDemoPortraits.salesVoicePersonId = _game.salesRepPersonId;
    PublicDemoPortraits.rememberFaces({
      for (final entry in _game.editor.people.entries)
        if (entry.value.face case final face?) entry.key: face,
    });
  }

  /// 上部バー＋稼ぐ力帯＋（タブ本文とひよりの展開）＋ひより1行.
  Widget _buildFrameBody(BuildContext c, Widget tabBody) {
    final display = _frameDisplay;
    final lines = _hiyoriLines;
    final guideHint = _guideHint;
    final focus = _guideFocus(guideHint);
    final terminal = s.isFinanciallyTerminal;
    final caution =
        (display.monthEndCash ?? display.cash) < 0 ||
        display.faces.any((f) => f.state == PublicDemoFaceState.danger);
    return Column(
      children: [
        // 旧 AppBar の題名「S.E.S. Public Demo 0.1」は画面から消えたが、
        // 読み上げ（とブラウザの E2E）ではこのデモだと分かるように残す。
        Semantics(
          container: true,
          label: 'S.E.S. Public Demo 0.1',
          child: PublicDemoTopBar(
            display: display,
            onSettings: _openSettings,
            settingsOpen: _selectedTabIndex == _S._menuTabIndex,
            glowSettings: !terminal && focus?.spot == _GuideSpot.settings,
            onMoney: terminal
                ? null
                : switch (display.outlook) {
                    final outlook? => () => unawaited(
                      showPublicDemoMoneySheet(c, outlook),
                    ),
                    null => null,
                  },
          ),
        ),
        PublicDemoEarningBand(
          display: display,
          onTap: terminal ? null : () => _switchTab(_S._employeesTabIndex),
          onEarningTap: terminal
              ? null
              : () => unawaited(
                  showPublicDemoEarningSheet(
                    c,
                    PublicDemoEnterpriseValue.earningLinesOf(
                      state: _game.state,
                      workflow: _game.workflow,
                    ),
                  ),
                ),
          reputation: PublicDemoReputation.enabled
              ? PublicDemoReputationBadgeData(
                  value: _game.management.reputation,
                  label: PublicDemoReputation.labelFor(
                    _game.management.reputation,
                  ),
                )
              : null,
          onReputationTap: terminal || !PublicDemoReputation.enabled
              ? null
              : () => unawaited(
                  showPublicDemoReputationSheet(
                    c,
                    PublicDemoReputationBadgeData(
                      value: _game.management.reputation,
                      label: PublicDemoReputation.labelFor(
                        _game.management.reputation,
                      ),
                      recentLines: [
                        for (final event
                            in _game.management.events.reversed
                                .where(
                                  (e) =>
                                      e.kind ==
                                      PublicDemoManagementEventKind.reputation,
                                )
                                .take(3))
                          '${publicDemoMonthLabel(event.month)} ${event.text}',
                      ],
                    ),
                  ),
                ),
        ),
        Expanded(
          child: Stack(
            key: const Key('public-demo-frame-center'),
            children: [
              Positioned.fill(child: tabBody),
              if (!terminal && _hiyoriExpanded)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: PublicDemoHiyoriExpanded(
                    heading: PublicDemoHiyoriVoice.headingOf(
                      _game.hiyori,
                      _game.state.month,
                    ),
                    lines: lines,
                    onClose: _toggleHiyori,
                  ),
                ),
            ],
          ),
        ),
        if (!terminal) _buildHiyoriSlot(lines.first, caution, guideHint, focus),
        // トーストはガイドバーの下に出す（重ならない）.
        PublicDemoToastSlot(visible: _toastsVisible),
      ],
    );
  }

  /// 下の1行: ガイドの案内があればそれ、なければひより1行. 画面の上には
  /// 何も浮かせないので、操作対象に重ならない（Owner決定 2026-12-28）.
  Widget _buildHiyoriSlot(
    String message,
    bool caution,
    PublicDemoGuideHint? guideHint,
    _GuideFocus? focus,
  ) {
    // 1行が「次は「〇〇」」なら、押すとその判断へ. 必須の判断を案内して
    // いる間は、案内を押すとその判断へ.
    final guided = guideHint?.requiredText == null || focus == null
        ? null
        : _listedDecisions
              .where((d) => d.id == guideHint!.decisionId)
              .firstOrNull;
    final VoidCallback? onGo = switch (guided ?? _headDecision) {
      final next? => () {
        if (_hiyoriExpanded) _toggleHiyori();
        _goToDecision(next);
      },
      null => null,
    };
    final line = PublicDemoHiyoriLine(
      message: message,
      expanded: _hiyoriExpanded,
      onToggle: _toggleHiyori,
      onGo: onGo,
      caution: caution,
      // ART-25: 今月やることが済んだら喜び（困り顔の条件が優先）.
      mood: caution
          ? null
          : _pendingDecisions.any((d) => d.listed)
          ? null
          : PublicDemoHiyoriMood.joy,
    );
    if (guideHint == null || focus == null) return line;
    // トーストが出ている間は案内を出さない（順番に出す。2026-12-25）.
    return ValueListenableBuilder<int>(
      valueListenable: _toastsVisible,
      builder: (context, toasts, guide) => toasts > 0 ? line : guide!,
      child: PublicDemoGuideModalGate(
        fallback: line,
        child: PublicDemoGuideBar(
          hint: guideHint,
          text: focus.text,
          standalone:
              !_guideEnabled || PublicDemoGuide.isUnlockKey(guideHint.tipKey),
          onClose: () => _closeGuideBubble(guideHint),
          onTap: onGo ?? _toggleHiyori,
        ),
      ),
    );
  }
}

/// 第3.5段階: 社員・営業・会計タブ（新しいカードだけ。360×800 でスクロール
/// なし）。第2段階までの詳しい操作への入口は画面からなくした。
extension _SFrameTabs on _S {
  Widget _stage3SectionTitle(
    String title, {
    String? trailing,
    Key? key,
    Widget? legend,
    Widget? action,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.only(top: 2, bottom: 4),
    // 右のボタンは非伸縮なので、狭い幅・大きい文字だと行がはみ出していた.
    // 行の 7 割を上限にして、超えるときはボタンごと縮める.
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          Text(
            title,
            maxLines: 1,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 6),
            // 凡例があるときは件数（短い）を詰め、残りを凡例に回す.
            if (legend != null)
              Text(trailing, maxLines: 1, style: const TextStyle(fontSize: 12))
            else
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    trailing,
                    maxLines: 1,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
          ],
          if (legend != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: legend),
            ),
          ],
          if (action != null) ...[
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * .7),
              child: FittedBox(fit: BoxFit.scaleDown, child: action),
            ),
          ],
        ],
      ),
    ),
  );

  /// The 判断 of one candidate card (面接する／採用を決める), if any.
  PublicDemoPendingDecision? _candidateDecisionFor(String applicantId) =>
      _pendingDecisions
          .where(
            (d) =>
                d.applicantId == applicantId &&
                (d.kind == PublicDemoDecisionKind.candidateInterview ||
                    d.kind == PublicDemoDecisionKind.hireDecision),
          )
          .firstOrNull;

  /// 候補者カードを押したとき: 履歴書シート（Owner決定 2026-12-18）.
  /// シートの「面接する」は、一覧の「面接する」と同じ判断シートを開く.
  Future<void> _openResume(String applicantId) async {
    final data = PublicDemoResumeData.of(_game, applicantId);
    if (data == null) return;
    final decision = _candidateDecisionFor(applicantId);
    final pendingInterview = _game.hiringInterviewPending(applicantId);
    final officeWarning =
        _game.officeIsFull && !data.interviewed && !pendingInterview
        ? PublicDemoOfficeDecisions.fullWarning(_game)
        : null;
    final canMoveOffice = _game.officeIsFull && _game.officeStage.next != null;
    final action = await showPublicDemoResumeSheet(
      context,
      data: data,
      officeFullWarning: _game.officeIsFull
          ? PublicDemoOfficeDecisions.fullWarning(_game)
          : null,
      canMoveOffice: canMoveOffice,
      disabledReason:
          officeWarning ??
          (decision != null
              ? null
              : _game.state.salesRemaining <= 0
              ? '今月の行動は使い切り（来月回復）'
              : 'この応募者は、今の状態では面接できません'),
    );
    if (!mounted) return;
    if (action == PublicDemoResumeAction.moveOffice) {
      final move = PublicDemoOfficeDecisions.decisionFor(_game);
      if (move != null) await _openDecision(move);
      return;
    }
    if (action != PublicDemoResumeAction.interview || decision == null) return;
    // 2026-12-20: 履歴書で「面接する」を押したのに、判断シートでもう一度
    // 「面接する」を選ばせていた。ここからは面接の画面へ直接進む.
    if (decision.kind == PublicDemoDecisionKind.candidateInterview &&
        !_game.hiringInterviewComplete(applicantId)) {
      await _playHiringInterview(applicantId);
      return;
    }
    await _openDecision(decision);
  }

  /// 社員タブ: 社員カード（顔・粗利の大きな数字）と候補者カード（最大2件）.
  /// BP人材（2026-12-18）: 働いている・来月から働く協力会社の人材.
  /// 社員ではないので、満足度の顔は出さない. 3人まで、それより多ければ
  /// 「ほかN名」.
  List<Widget> _partnerRows() {
    final contracts = [
      ..._game.activePartnerContracts,
      ..._game.upcomingPartnerContracts,
    ];
    if (contracts.isEmpty) return const [];
    const shownMax = 3;
    final scheme = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: 4),
      _stage3SectionTitle('協力会社（BP）', trailing: '${contracts.length}名'),
      for (final c in contracts.take(shownMax))
        Padding(
          key: Key('public-demo-partner-row-${c.candidateId}'),
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Icon(Icons.handshake_outlined, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${c.name}（${c.companyName}）・${c.projectName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                c.startMonth > s.month
                    ? PublicDemoContractPeriod.label(
                        s.month,
                        c.startMonth,
                        c.endMonth,
                      )
                    : '粗利${PublicDemoNumbers.grossMan(c.rate, c.payment)}万円/月・${PublicDemoContractPeriod.label(s.month, c.startMonth, c.endMonth)}',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      if (contracts.length > shownMax)
        Text(
          'ほか${contracts.length - shownMax}名',
          style: const TextStyle(fontSize: 12),
        ),
    ];
  }

  /// 福利厚生パッケージ（2026-12-18）: 2年目以降、今の段階と次に見直せる月.
  List<Widget> _welfareRows() {
    if (s.year < PublicDemoWelfare.firstChangeYear) return const [];
    final package = _game.welfarePackage;
    final cost = _game.welfareCostFor(s.month);
    final next = PublicDemoWelfare.nextChangeMonthFrom(
      _game.canReviewWelfare ? s.month + 1 : s.month,
    );
    final scheme = Theme.of(context).colorScheme;
    return [
      const SizedBox(height: 4),
      Row(
        key: const Key('public-demo-welfare-row'),
        children: [
          Icon(Icons.volunteer_activism, size: 18, color: scheme.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '福利厚生：${package.label}'
              '${cost == 0 ? '' : '（月${publicDemoManYen(cost)}）'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          Text(
            _game.canReviewWelfare
                ? '今月見直せる'
                : '次の見直し ${publicDemoMonthLabel(next)}',
            style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    ];
  }

  /// 育成ボードへの入口（育成とエピソード 2026-12-18）: 教育方針と、スカウト・
  /// BP試用・契約と給与. 社員タブの高さを増やさないよう、見出しの右に置く.
  Widget? _nurtureAction() {
    if (workflow.engineers.isEmpty) return null;
    final nurture = _nurtureEntry();
    final scheme = Theme.of(context).colorScheme;
    // 第3弾（2026-12-18）: 社員エディットと観戦の入口は、見出しが詰まらない
    // よう文字なしのアイコン（読み上げの名前つき）にする.
    Widget icon(Key key, IconData data, String label, VoidCallback onTap) =>
        Tooltip(
          message: label,
          child: InkWell(
            key: key,
            onTap: onTap,
            child: SizedBox(
              width: 32,
              height: 28,
              child: Icon(data, size: 18, color: scheme.primary),
            ),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (nurture != null) nurture,
        // 組織編成（2026-12-20）: 社員が6人になると組織図が開く.
        if (_game.orgOpen)
          icon(
            const Key('public-demo-org-entry'),
            Icons.account_tree,
            _game.orgAlerts.isEmpty ? '組織図' : '組織図（気になる点あり）',
            () => unawaited(
              showPublicDemoOrgChart(
                context,
                read: () => _game,
                commit: _commitAggregate,
              ),
            ),
          ),
        icon(
          const Key('public-demo-editor-entry'),
          Icons.face_retouching_natural,
          '社員エディット',
          () => unawaited(
            showPublicDemoEditorSheet(
              context,
              read: () => _game,
              commit: _commitAggregate,
            ),
          ),
        ),
        icon(
          const Key('public-demo-watch-entry'),
          Icons.visibility,
          '観戦モード',
          () => unawaited(showPublicDemoWatch(context, read: () => _game)),
        ),
      ],
    );
  }

  Widget? _nurtureEntry() {
    if (s.month < PublicDemoSatisfaction.firstEffectiveMonth ||
        workflow.engineers.isEmpty) {
      return null;
    }
    final scheme = Theme.of(context).colorScheme;
    final policy = _game.nurture.education;
    return InkWell(
      key: const Key('public-demo-nurture-row'),
      onTap: () => unawaited(
        showPublicDemoNurtureBoard(
          context,
          read: () => _game,
          commit: _commitAggregate,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24, minWidth: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.trending_up, size: 16, color: scheme.primary),
            const SizedBox(width: 2),
            Text(
              policy == null ? '育成' : '育成・${policy.label}',
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                color: scheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 社員タブに並ぶ社員の行（待機中が上、10人まで）.
  List<PublicDemoEmployeeCardData> _shownEmployees() =>
      PublicDemoEmployeeRow.sorted(
        PublicDemoEmployeeCardData.ofAll(_game),
      ).take(_maxEmployeeRows).toList();

  Set<String> _shownEmployeeIds() => {
    for (final e in _shownEmployees()) e.engineerId,
  };

  /// 社員タブに並ぶ人数（社員＋総務のひより）から表示の大きさを決める.
  PublicDemoPeopleDensity _peopleDensity() => PublicDemoPeopleDensity.forCount(
    PublicDemoEmployeeCardData.ofAll(_game).length + 1,
  );

  /// 社員タブにカードで並ぶ候補者の数（人数が多いと1行にたたむ）.
  int _candidateCardCount() => switch (_peopleDensity()) {
    PublicDemoPeopleDensity.large => PublicDemoCardMetrics.candidateLimit,
    PublicDemoPeopleDensity.medium => 1,
    PublicDemoPeopleDensity.compact => 0,
  };

  Set<String> _shownCandidateIds() => {
    for (final c in PublicDemoCandidateCardData.ofAll(
      _game,
    ).take(_candidateCardCount()))
      c.applicantId,
  };

  /// 入社を承諾して、来月から社員になる人（2026-12-20: ホームの席には
  /// 座っているのに、社員タブにはどこにも出ていなかった）.
  List<Widget> _pendingJoinRows() {
    final pending = [
      for (final a in workflow.applicants)
        if (!a.hasJoined &&
            _applicantLifecycleBucket(a) ==
                _ApplicantLifecycleBucket.awaitingJoin)
          a,
    ];
    if (pending.isEmpty) return const [];
    return [
      for (final a in pending)
        Padding(
          key: Key('public-demo-people-pending-join-${a.id}'),
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              PublicDemoFace(personId: a.id, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${a.name}さん・入社予定（来月から社員）',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  /// 判断が必要な人に出す行動ボタンの名前（その人に実際にできる行動だけ）.
  String? _employeeActionLabel(
    String engineerId,
    Map<String?, PublicDemoPendingDecision> warned,
  ) {
    final decision = warned[engineerId];
    if (decision != null) {
      return switch (decision.kind) {
        PublicDemoDecisionKind.departureWarning => '1on1する',
        PublicDemoDecisionKind.consultation => '相談に乗る',
        PublicDemoDecisionKind.trouble => '対応する',
        PublicDemoDecisionKind.life => '声をかける',
        _ => '話を聞く',
      };
    }
    if (_game.trainingUnlockedFor(engineerId) &&
        !PublicDemoFrameDisplay.isWorking(_game, engineerId) &&
        !PublicDemoFrameDisplay.isInSales(_game, engineerId)) {
      return '研修させる';
    }
    return null;
  }

  /// 総務（佐倉ひより）の行（状態バッジは紫）. 進路を選ぶ前後で一言が変わる.
  Widget _hiyoriRow(PublicDemoPeopleDensity density) {
    final pathPending = _pendingDecisions.any(
      (d) => d.kind == PublicDemoDecisionKind.hiyoriPath,
    );
    final comment = pathPending
        ? '私の進路、決めてもらえますか？'
        : switch (_game.hiyori.path) {
            final path? when _game.hiyoriStage >= 2 =>
              PublicDemoHiyoriVoice.growthLine(path, _game.hiyoriStage),
            _ => '案内役の総務です。迷ったら、まず私に聞いてくださいね。',
          };
    return Padding(
      padding: EdgeInsets.only(bottom: density.gap),
      child: PublicDemoStaffRow(
        personId: 'hiyori',
        name: '佐倉 ひより',
        ageLabel: '${_game.hiyoriAge}歳',
        badge: _game.hiyoriTitle,
        comment: comment,
        notice: _game.hiyoriNextMonthNotice,
        density: density,
        attention: pathPending,
        onTap: pathPending
            ? () => unawaited(
                _openDecision(
                  _pendingDecisions.firstWhere(
                    (d) => d.kind == PublicDemoDecisionKind.hiyoriPath,
                  ),
                ),
              )
            : null,
      ),
    );
  }

  /// 社員タブの下の大きな「募集する」ボタン.
  Widget _recruitButton() {
    // 「今月は出さない」「まだしない」は今月の判断の一覧から外すだけで、
    // 求人は出していない。募集ボタンは、その月に出せる間は押せる.
    final pending = PublicDemoDecisions.of(_game)
        .where(
          (d) => d.kind == PublicDemoDecisionKind.recruit && d.id == 'recruit',
        )
        .firstOrNull;
    // 紹介手当の入口が並ぶ月は、幅が足りないのでアイコンを外す.
    final showReferral = s.month >= PublicDemoReferralRules.firstMonth;
    final button = FilledButton.icon(
      key: const Key('public-demo-people-recruit-button'),
      onPressed: pending == null
          ? null
          : () => unawaited(_openDecision(pending)),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: showReferral
          ? null
          : const Icon(Icons.person_add_alt_1, size: 20),
      // 2行に折り返すとボタンが高くなり、360×800でスクロールが出る.
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          pending != null
              ? '募集する'
              : showReferral
              ? '募集不可'
              : '募集する（今は出せない）',
          maxLines: 1,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
    );
    // 退職の記録（2026-12-21）: 募集ボタンの横に「退職した人 N名」を並べる
    // （行を増やさない. 360×800でスクロールさせない）。退職者がいなくても
    // 入口は常に出し、押すと空表示のシートが開く（2026-12-22）.
    final departed = _game.management.departures.length;
    // 紹介手当（2026-12-27）: 紹介が来る6月から入口を置く。ふだんは募集の
    // 行に並べ、文字が大きいときは横に入らないので下の行にする.
    final referral = showReferral
        ? PublicDemoReferralChip(
            allowance: _game.referralAllowance,
            onOpen: _openReferralSheet,
          )
        : null;
    final referralBelow = MediaQuery.textScalerOf(context).scale(10) >= 13;
    final row = Row(
      children: [
        Expanded(child: button),
        const SizedBox(width: 8),
        if (referral != null && !referralBelow) ...[
          referral,
          const SizedBox(width: 6),
        ],
        PublicDemoDepartedChip(count: departed, onOpen: _openDepartedSheet),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: referral != null && referralBelow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [row, const SizedBox(height: 2), referral],
            )
          : row,
    );
  }

  /// 吹き出しが指すカードが画面の外にあるときは、見える所まで送り、
  /// 送ったあとの位置で矢印を測り直す（解放の告知の入口のカードと同じ）.
  Widget _guideScrollTo({
    required bool active,
    required String key,
    required Widget child,
  }) {
    if (!active) {
      if (_guideScrolledTo == key) _guideScrolledTo = null;
      return child;
    }
    return Builder(
      builder: (context) {
        if (_guideScrolledTo != key) {
          _guideScrolledTo = key;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) {
              Scrollable.ensureVisible(context, alignment: 0.5);
              _setState(() {});
            }
          });
        }
        return child;
      },
    );
  }

  Widget _peopleTopSection() {
    final employees = PublicDemoEmployeeCardData.ofAll(_game);
    final candidates = PublicDemoCandidateCardData.ofAll(_game);
    final focus = _guideFocus(_guideHint);
    final warned = {
      for (final d in _pendingDecisions)
        // 相談（2026-12-18）がある人は、社員カードからも相談を開く.
        if (d.kind == PublicDemoDecisionKind.departureWarning ||
            d.kind == PublicDemoDecisionKind.consultation ||
            d.kind == PublicDemoDecisionKind.trouble ||
            d.kind == PublicDemoDecisionKind.life ||
            d.kind == PublicDemoDecisionKind.episode)
          d.engineerId: d,
    };
    void tapEmployee(String id) {
      final decision =
          warned[id] ?? PublicDemoSalesDecisions.employeeDecision(_game, id);
      unawaited(_openDecision(decision));
    }

    // レイアウトレビュー（2026-12-17）: 1人1行、待機中を上に。10人まで
    // スクロールなしに並べる（それ以上は「ほかN名」）.
    final shownEmployees = _shownEmployees();
    // 人数が多いと候補者はカードではなく1行（押すと一覧）にたたむ.
    final candidateCards = _candidateCardCount();
    final shownCandidates = candidates.take(candidateCards).toList();
    final hiddenCandidates = candidates.skip(candidateCards).toList();
    final office = _game.officeStage;
    final density = _peopleDensity();
    return Column(
      key: const Key('public-demo-people-top'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _stage3SectionTitle(
          '社員',
          trailing:
              '社員${_game.employeeCount}名・${office.label} '
              '${_game.officeHeadcount}/${office.capacity}人'
              '${_game.officeBreakdown.joining > 0 ? '（入社予定${_game.officeBreakdown.joining}含む）' : ''}',
          action: _nurtureAction(),
        ),
        for (final data in shownEmployees) ...[
          PublicDemoGuideGlow(
            active: focus?.glows(_GuideSpot.employee, data.engineerId) ?? false,
            radius: 10,
            child: PublicDemoEmployeeRow(
              data: data,
              density: density,
              actionLabel: _employeeActionLabel(data.engineerId, warned),
              onTap: () => tapEmployee(data.engineerId),
            ),
          ),
          SizedBox(height: density.gap),
        ],
        _hiyoriRow(density),
        if (employees.length > shownEmployees.length)
          Text(
            'ほか${employees.length - shownEmployees.length}名',
            style: const TextStyle(fontSize: 12),
          ),
        ..._pendingJoinRows(),
        ..._partnerRows(),
        ..._welfareRows(),
        _recruitButton(),
        if (candidates.isNotEmpty) ...[
          _stage3SectionTitle(
            '応募者',
            trailing: _game.officeIsFull
                ? '${candidates.length}名・満員(${_game.officeHeadcount}/${office.capacity}人)'
                : '${candidates.length}名',
            action: _game.officeIsFull && _game.officeStage.next != null
                ? TextButton(
                    key: const Key('public-demo-people-move-office'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 24),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: PublicDemoFrameColors.danger,
                    ),
                    onPressed: () {
                      final move = PublicDemoOfficeDecisions.decisionFor(_game);
                      if (move != null) unawaited(_openDecision(move));
                    },
                    child: const Text(
                      '移転先を選ぶ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                : null,
          ),
          for (final data in shownCandidates) ...[
            _guideScrollTo(
              active:
                  focus?.glows(_GuideSpot.candidate, data.applicantId) ?? false,
              key: 'candidate:${data.applicantId}',
              child: PublicDemoCandidateCard(
                data: data,
                onDecide: switch (_candidateDecisionFor(data.applicantId)) {
                  final decision? => () => unawaited(_openDecision(decision)),
                  null => null,
                },
                onOpen: () => unawaited(_openResume(data.applicantId)),
                glow:
                    focus?.glows(_GuideSpot.candidate, data.applicantId) ??
                    false,
              ),
            ),
            const SizedBox(height: 6),
          ],
          // テストプレイ 2026-12-23: 「ほかN名」では残りの人がどこにいるか
          // 分からなかった。カードに入らない人も1人ずつ並べる（押すと履歴書）。
          // 多すぎて 360×800 に入らないときは、全員の一覧を開くボタンにする。
          // 市場の常駐化（2026-12-24）: フルリモート案件があると応募者が増える。
          // 大きいカードを2枚以上出している画面では、残り3人以上は札が2段に
          // なってはみ出すので、一覧のボタンにする.
          if (hiddenCandidates.length >
              (candidateCards >= 2 ? 2 : _SFrame._maxCandidateChips))
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('public-demo-candidates-all'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 32),
                ),
                onPressed: () => unawaited(_openCandidateList(candidates)),
                child: Text(
                  '応募者を全員見る（${candidates.length}名）',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            )
          else if (hiddenCandidates.isNotEmpty)
            Wrap(
              key: const Key('public-demo-candidates-rest'),
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final data in hiddenCandidates)
                  ActionChip(
                    key: Key('public-demo-candidate-chip-${data.applicantId}'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    labelPadding: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.all(2),
                    avatar: PublicDemoFace(
                      personId: data.applicantId,
                      size: 22,
                    ),
                    label: Text(
                      data.interviewed ? '${data.name}（面接済）' : data.name,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () => unawaited(_openResume(data.applicantId)),
                  ),
              ],
            ),
        ],
      ],
    );
  }

  /// 営業タブ: パイプライン（提案中›面談›結果待ち）＋次アクションの帯＋
  /// 今月の案件カード（タップで判断シート）.
  /// 営業タブの案件カード: 序盤の選択肢を絞る（2026-12-16）: 取引先が
  /// 増えると案件も増えるので、今出せる案件を先に並べ、カードは4件まで
  /// （5件以上なら3件＋「ほかの案件」）.
  ({
    List<PublicDemoProjectCardData> all,
    List<PublicDemoProjectCardData> shown,
    List<PublicDemoProjectCardData> hidden,
  })
  _salesProjectCards() {
    final month = PublicDemoProjectCardData.ofMonth(_game);
    var all = [
      ...month.where((p) => p.staffable),
      ...month.where((p) => !p.staffable),
    ];
    // ミッションが勧める案件は先頭に出す（2026-12-23 定期テストプレイ:
    // 「ほかの案件」に入って見つけにくかった）.
    final recommendedId = _recommendedProjectId();
    final recommendedIndex = recommendedId == null
        ? -1
        : all.indexWhere((p) => p.projectId == recommendedId);
    if (recommendedIndex > 0) {
      all = [
        all[recommendedIndex],
        ...all.take(recommendedIndex),
        ...all.skip(recommendedIndex + 1),
      ];
    }
    final shown = all.length <= _projectCardLimit
        ? all
        : all.take(_projectCardLimit - 1).toList();
    return (all: all, shown: shown, hidden: all.skip(shown.length).toList());
  }

  /// ミッション（ホームの次の一手）が勧める案件のid. 案件を勧めていなければ null.
  String? _recommendedProjectId() {
    final decision = _monthMission.decision ?? _headDecision;
    if (decision == null ||
        decision.kind != PublicDemoDecisionKind.placeIdle ||
        decision.engineerId == null) {
      return null;
    }
    final engineerId = decision.engineerId!;
    final raw = _highlightProjectId ?? decision.projectId;
    if (raw != null &&
        PublicDemoSalesDecisions.isProjectRecommendedFor(
          _game,
          engineerId,
          raw,
        )) {
      return raw;
    }
    return PublicDemoSalesDecisions.recommendedProjectFor(
      _game,
      engineerId,
    )?.id;
  }

  Widget _salesTopSection() {
    final rows = PublicDemoSalesPhase.of(_game);
    final cards = _salesProjectCards();
    final all = cards.all;
    final projects = cards.shown;
    final hidden = cards.hidden;
    final focus = _guideFocus(_guideHint);
    void openProject(PublicDemoProjectCardData data) => unawaited(
      _openDecision(
        PublicDemoSalesDecisions.projectDecision(_game, data.projectId),
      ),
    );
    final next = _salesNextDecision;
    final highlightId = projects.any((p) => p.projectId == _highlightProjectId)
        ? _highlightProjectId
        : null;
    return Column(
      key: const Key('public-demo-sales-top'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Owner実プレイ指摘: 次アクションはホームと同じ形で一番上に固定.
        if (next != null) ...[
          PublicDemoNextActionBand(
            title: next.title,
            personId: next.personId,
            buttonLabel: next.buttonLabel,
            glow: focus?.spot == _GuideSpot.salesBand,
            onTap: () => unawaited(_openDecision(next)),
          ),
          const SizedBox(height: 3),
        ],
        _stage3SectionTitle(
          '進行中',
          // 営業職の募集の常設の入口（見送ったあとでも再開できる）.
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                key: const Key('public-demo-sales-clients-entry'),
                onPressed: () =>
                    unawaited(showPublicDemoClientDirectory(context, _game)),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.business, size: 16),
                label: const Text('取引先', style: TextStyle(fontSize: 12)),
              ),
              if (_game.salesRecruitShown)
                TextButton.icon(
                  key: const Key('public-demo-sales-recruit-entry'),
                  onPressed: () => unawaited(
                    _openDecision(
                      PublicDemoSalesDecisions.salesRecruitDecision,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.person_add_alt_1, size: 16),
                  label: Text(
                    _game.salesRecruitBlockReason(paid: false) == null ||
                            _game.salesRecruitBlockReason(paid: true) == null
                        ? '営業を募集する'
                        : '営業の募集',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          trailing: () {
            final prospect = _game.state.management.clientBook.prospect;
            final parts = [
              if (rows.where((r) => r.phase.isSelling).length case final n
                  when n > 0)
                '営業中$n件',
              if (rows.where((r) => !r.phase.isSelling).length case final n
                  when n > 0)
                '参画中$n人',
              // 開拓の進み（2026-12-20: 何か月で終わるのか見えなかった）.
              if (prospect != null)
                '開拓中 ${prospect.progress}/${PublicDemoClientBook.prospectGoal}',
            ];
            return parts.isEmpty ? null : parts.join('・');
          }(),
        ),
        PublicDemoSalesPipeline(rows: rows),
        const SizedBox(height: 3),
        PublicDemoClientStrip(
          aggregate: _game,
          onOpenDirectory: () =>
              unawaited(showPublicDemoClientDirectory(context, _game)),
          onProspect: _game.canStartProspecting
              ? () => unawaited(
                  _openDecision(
                    _pendingDecisions
                            .where(
                              (d) => d.kind == PublicDemoDecisionKind.prospect,
                            )
                            .firstOrNull ??
                        const PublicDemoPendingDecision(
                          id: 'prospect',
                          kind: PublicDemoDecisionKind.prospect,
                          title: '新しい取引先を開拓するか',
                          detail: '開拓が終わると、その会社の案件に提案できる',
                          costLabel: '行動1',
                          importance: 40,
                          buttonLabel: '開拓先を選ぶ',
                        ),
                  ),
                )
              : null,
        ),
        const SizedBox(height: 3),
        _stage3SectionTitle(
          '今月の案件',
          trailing: '${all.length}件',
          // 公開版4〜9月検証: 相性の記号の凡例.
          legend: projects.isEmpty ? null : const PublicDemoFitLegend(),
          // 案件単価が月で変わる理由は、押すと出る.
          action: const PublicDemoTerm(
            term: '単価の変動',
            child: Text('単価の変動', style: TextStyle(fontSize: 11)),
          ),
        ),
        for (final (index, data) in projects.indexed) ...[
          // 案件どうしの間だけ空ける（最後の下は空けない）.
          if (index > 0) const SizedBox(height: 3),
          PublicDemoGuideGlow(
            active:
                focus?.glows(_GuideSpot.salesProject, data.projectId) ?? false,
            radius: 12,
            child: PublicDemoProjectCard(
              data: data,
              highlighted: data.projectId == highlightId,
              onTap: () => openProject(data),
            ),
          ),
        ],
        if (hidden.isNotEmpty) ...[
          const SizedBox(height: 3),
          PublicDemoMoreProjectsRow(
            count: hidden.length,
            onTap: () async {
              final picked = await showPublicDemoProjectListSheet(
                context,
                hidden,
              );
              if (!mounted || picked == null) return;
              openProject(picked);
            },
          ),
        ],
      ],
    );
  }

  /// 社員タブに1行ずつ並べる上限（360×800 でスクロールしない数）.
  static const int _maxEmployeeRows = 10;

  /// 営業タブに並べる案件カードの上限（360×800 でスクロールしない数）.
  static const int _maxProjectCards = 3;

  /// 開拓中は進捗バーの1行が増えるので、案件カードを1枚減らす.
  int get _projectCardLimit => _game.clientBook.prospect == null
      ? _maxProjectCards
      : _maxProjectCards - 1;

  /// 会計タブ: 現金推移・収支・企業価値の内訳（グラフと大きな数字）.
  Widget _accountingTopSection() => Column(
    key: const Key('public-demo-accounting-top'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: PublicDemoAccountingSummary(
          display: PublicDemoAccountingDisplay.of(_game),
          fill: true,
        ),
      ),
    ],
  );

  /// 第2段階までのテストだけが使う「詳しい操作」への入口（製品では出さない）.
  Widget _tabDetailsOpener(String label) =>
      !PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting
      ? const SizedBox.shrink()
      : Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            key: const Key('public-demo-tab-details-open'),
            onPressed: () => _setState(() => _tabDetails = true),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              minimumSize: const Size(0, 36),
            ),
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right, size: 18),
            label: Text(label, style: const TextStyle(fontSize: 13)),
          ),
        );

  Widget _tabDetailsCloser() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      key: const Key('public-demo-tab-details-close'),
      onPressed: () => _setState(() => _tabDetails = false),
      icon: const Icon(Icons.chevron_left, size: 18),
      label: const Text('カード表示に戻る', style: TextStyle(fontSize: 13)),
    ),
  );
}

/// 1年目のガイドの吹き出しが指す場所（タブごと）.
enum _GuideSpot {
  /// ホームの今月のミッションのボタン.
  homeNext,

  /// ホームの月を進めるボタン.
  homeMonth,

  /// ホームの「今月の必須」ボタン.
  homeRequired,

  /// 営業タブの一番上の「次にやること」の帯.
  salesBand,

  /// 営業タブの案件カード（[_GuideFocus.id] は案件）.
  salesProject,

  /// 社員タブの候補者の「面接する」ボタン（[_GuideFocus.id] は候補者）.
  candidate,

  /// 社員タブの社員の行（[_GuideFocus.id] は社員）.
  employee,

  /// 上のバーの⚙（設定）.
  settings,

  /// ホームの「事業」の入口の札（[_GuideFocus.id] は告知の鍵）.
  businessEntry,

  /// 設定タブの入口のカード（[_GuideFocus.id] は告知の鍵）.
  menuEntry,

  /// 指すボタンはない（画面の下に吹き出しだけ）.
  none,
}

class _GuideFocus {
  const _GuideFocus(this.text, this.spot, [this.id]);

  final String text;
  final _GuideSpot spot;
  final String? id;

  bool glows(_GuideSpot at, String id) => spot == at && this.id == id;
}
