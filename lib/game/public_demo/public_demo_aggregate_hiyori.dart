part of 'public_demo_aggregate.dart';

/// 佐倉ひよりの成長（Owner決定 2026-12-20）の操作.
///
/// 1年目の途中（[PublicDemoHiyoriRules.offerFirstMonth]月〜）に、ひより本人の
/// 希望と会社の状況を見て進路を選ぶ強制イベントが出る。選ぶと次の月から進路の
/// 効きと給与が始まり、節目（選んでからの月数と会社の人数）で段階が進む.
extension PublicDemoHiyoriCommands on PublicDemoAggregate {
  PublicDemoHiyori get hiyori => management.journey.hiyori;

  /// 今月の成長段階（0＝進路を選ぶ前）.
  int get hiyoriStage => hiyori.stageIn(state.month);

  /// マネージャーのひよりが、退職予兆の手前から「要注意」と知らせる幅（満足度の点）.
  int get hiyoriEarlyMargin =>
      PublicDemoHiyoriRules.earlyMarginIn(hiyori, state.month);

  /// 肩書き（「総務リーダー」など）.
  String get hiyoriTitle => PublicDemoHiyoriVoice.titleOf(hiyori, state.month);

  /// 進路を決めた月の予告（「来月からマネージャー補佐・月給23万円」）. 肩書きと
  /// 給与は次の月から変わるので、決めた月だけ出す（2026-12-26 テストプレイ:
  /// 決定の直後も総務・20万円のままに見えた）.
  String? get hiyoriNextMonthNotice {
    final h = hiyori;
    if (h.chosenMonth != state.month) return null;
    final next = state.month + 1;
    return '来月から${PublicDemoHiyoriVoice.titleOf(h, next)}・月給'
        '${publicDemoExactManYen(PublicDemoHiyoriRules.salaryIn(h, next))}';
  }

  /// 進路を選ぶ強制イベントを出す時期か（選ぶまで毎月並ぶ）.
  bool get hiyoriOfferOpen =>
      !hiyori.hasChosen &&
      !state.isCloseBlocked &&
      !state.financialStatus.isTerminal &&
      state.month >= PublicDemoHiyoriRules.offerFirstMonth &&
      state.month <= PublicDemoHiyoriRules.offerLastMonth &&
      state.month < state.runEndMonth &&
      (state.month >= PublicDemoHiyoriRules.offerLatestMonth ||
          workflow.engineers.length >=
              PublicDemoHiyoriRules.offerEngineerCount);

  /// ひより本人の希望（会社の状況から決まる）.
  ///
  /// 満足度の低い人・退職予兆がいる → マネージャー（みんなが心配）、
  /// 待機している人が多い → 営業（仕事を取ってきたい）、それ以外 → 総務.
  PublicDemoHiyoriPath get hiyoriHope {
    final satisfaction = satisfactionByEngineerId;
    final worried = satisfaction.values
        .where((v) => v < PublicDemoSatisfaction.warningThreshold + 20)
        .length;
    if (management.warningMonths.isNotEmpty || worried >= 2) {
      return PublicDemoHiyoriPath.manager;
    }
    final waiting = workflow.engineers
        .where(
          // 参画が決まった人は待機に数えない（2026-12-26）.
          (e) => !hasSecuredPlacement(e.id),
        )
        .length;
    if (waiting >= 2) return PublicDemoHiyoriPath.sales;
    return PublicDemoHiyoriPath.general;
  }

  /// 進路 [path] を選ぶ（次の月から効く）。選べない・もう選んだなら変わらない.
  PublicDemoAggregate chooseHiyoriPath(PublicDemoHiyoriPath path) {
    if (hiyori.hasChosen || state.isCloseBlocked) return this;
    final m = management;
    return _copyWith(
      state: state.withManagement(
        m
            .copyWith(
              journey: m.journey.copyWith(
                hiyori: hiyori.copyWith(path: path, chosenMonth: state.month),
              ),
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.journey,
                text: 'ひよりの進路：${path.label}（来月から）',
              ),
            ),
      ),
    );
  }

  /// 総務・マネージャーの評価の点. 営業の成績は営業の評価（[salesRecordOf]）.
  int get hiyoriReviewPoints => PublicDemoHiyoriRules.reviewPoints(
    averageSatisfaction: PublicDemoSatisfaction.averageOf(
      satisfactionByEngineerId,
    ),
    departuresThisYear: management.departures
        .where((d) => !d.isRetirement)
        .where(
          (d) =>
              PublicDemoCalendar.yearOf(d.month) ==
              PublicDemoCalendar.yearOf(state.month),
        )
        .length,
    warnedCount: management.warningMonths.length,
  );

  /// 締めた直後の [built] で、段階が上がる節目なら上げて、節目の演出を足す.
  PublicDemoAggregate _withHiyoriGrowthAfterClose(
    PublicDemoAggregate built, {
    required int month,
  }) {
    final h = built.hiyori;
    if (!PublicDemoHiyoriRules.readyForNext(
      h: h,
      month: month,
      headcount: built.workflow.engineers.length,
    )) {
      return built;
    }
    final stage = h.stageIn(month) + 1;
    final m = built.management;
    final before = m.journey.milestones;
    final managed = m
        .copyWith(
          journey: m.journey.copyWith(
            hiyori: h.copyWith(stageMonths: [...h.stageMonths, month]),
            milestones: before.withScenes([
              PublicDemoScene(
                kind: PublicDemoMilestoneKind.hiyoriGrowth,
                month: month,
                figure: stage,
              ),
            ]),
          ),
        )
        .withEvent(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.journey,
            text:
                'ひよりが${PublicDemoHiyoriVoice.titleOf(h.copyWith(stageMonths: [...h.stageMonths, month]), month + 1)}'
                'になった（月給${publicDemoExactManYen(PublicDemoHiyoriRules.salaryIn(h.copyWith(stageMonths: [...h.stageMonths, month]), month + 1))}）',
          ),
        );
    return built._copyWith(state: built.state.withManagement(managed));
  }
}
