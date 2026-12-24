part of 'public_demo_aggregate.dart';

/// 合格オファー（Owner決定 2026-12-19）.
///
/// 客先面談に合格しても、すぐ参画は決まらない。合格は「合格オファー」として
/// その月末まで保持され、同じ月に別の案件へも提案できる。オファーがそろったら
/// 比べて1つ選び（そのあと単価交渉）、参画を決める。選ばなかった案件は上位
/// 会社の担当へ断りの連絡を入れ、その取引先の信頼度が小さく下がる.
///
/// 新しいセーブ項目は、取引先の断りの月（[PublicDemoClientBook.declinedMonths]）
/// だけ。オファー自体は、案件ごとの候補（[PublicDemoOfferCandidate]）の合格
/// （面談記録つき）から導く.
extension PublicDemoOfferHolding on PublicDemoAggregate {
  /// [engineerId] が保持している合格オファー（客先面談に合格し、まだ参画を
  /// 決めていない案件）。参画中・稼働待ちの人は空.
  List<PublicDemoOfferCandidate> heldOffersFor(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage == PublicDemoSalesStage.ordered ||
        workflow.assignedEngineerIds(month: state.month).contains(engineerId)) {
      return const [];
    }
    return [
      for (final c in workflow.offerCandidates)
        if (c.engineerId == engineerId &&
            c.stage == PublicDemoOfferCandidateStage.clientInterviewPassed &&
            c.hasGenuineInterviewRecord)
          c,
    ];
  }

  bool holdsOffers(String engineerId) => heldOffersFor(engineerId).isNotEmpty;

  /// 合格オファーを保持している人.
  List<PublicDemoEngineerSales> get offerHoldingEngineers => [
    for (final e in workflow.engineers)
      if (holdsOffers(e.id)) e,
  ];

  /// 取引先 [clientId] に、いま保持しているオファーの人（枠・人数の数え方用）.
  Set<String> heldOfferEngineerIdsFor(String clientId) => {
    for (final c in workflow.offerCandidates)
      if (c.stage == PublicDemoOfferCandidateStage.clientInterviewPassed &&
          c.hasGenuineInterviewRecord &&
          PublicDemoClientBook.parseId(c.projectId)?.clientId == clientId &&
          holdsOffers(c.engineerId))
        c.engineerId,
  };

  /// 一覧に出す単価（テストプレイ 2026-12-23）: 帳簿の案件は、いま契約した
  /// ときの単価（案件単価＋営業担当の上乗せ）。盛り・期待値の調整は人ごとに
  /// 決まるので入れない。帳簿の案件でなければ [baseRate] のまま.
  int quotedRateOf(String projectId, int baseRate) =>
      PublicDemoClientBook.isBookProjectId(projectId)
      ? baseRate +
            PublicDemoSalesRep.newContractPremiumIn(state, month: state.month)
      : baseRate;

  /// いま盛ったスキルシートで出ている案件（参画中・提案中・保持中のオファー）.
  /// 盛り表示はこれと [PublicDemoClientBook.isPadded] だけを元にする。取り下げ・
  /// 終了した案件に印が残っていても表示しない.
  String? activePaddedProjectIdOf(String engineerId) {
    final projectId = clientBook.paddedSkillSheets[engineerId];
    if (projectId == null) return null;
    final working = workflow.assignments.any(
      (a) => a.engineerId == engineerId && a.projectId == projectId,
    );
    final proposed =
        workflow.matchingProposalFor(engineerId)?.projectId == projectId;
    final held = heldOffersFor(engineerId).any((c) => c.projectId == projectId);
    return working || proposed || held ? projectId : null;
  }

  /// 業界ニュースで動いた分（円）。帳簿の案件でない・動いていないなら0.
  int newsRateAdjustmentOf(String projectId) {
    final offer = PublicDemoClientBook.parseId(projectId);
    if (offer == null) return 0;
    int rate({required bool withNews}) => PublicDemoClientBook.rateFor(
      runSeed: state.runSeed,
      month: offer.month,
      clientId: offer.clientId,
      kind: offer.kind,
      withNews: withNews,
    );
    return rate(withNews: true) - rate(withNews: false);
  }

  /// 案件の行に添える短い理由（「（ニュース+3万）」）。いつもの単価なら空.
  String rateNewsTagOf(String projectId) {
    final delta = newsRateAdjustmentOf(projectId);
    if (delta == 0) return '';
    return '（ニュース${delta > 0 ? '+' : '−'}${delta.abs() ~/ 10000}万）';
  }

  /// 「案件単価49万円+営業の上乗せ2万円」。案件単価のままなら null.
  /// [engineerId] があれば、その人の盛り・期待値の調整も並べる.
  String? rateBreakdownOf(String projectId, {String? engineerId}) {
    if (!PublicDemoClientBook.isBookProjectId(projectId)) return null;
    final base = PublicDemoSeededProjectGenerator.regenerate(
      runSeed: state.runSeed,
      projectId: projectId,
    )?.monthlyRate;
    if (base == null) return null;
    const bump = PublicDemoSkillSheetPadding.rateBump;
    final premium = PublicDemoSalesRep.newContractPremiumIn(
      state,
      month: state.month,
    );
    String man(int yen) => yen % 10000 == 0
        ? '${yen ~/ 10000}万円'
        : '${(yen / 10000).toStringAsFixed(1)}万円';
    final news = newsRateAdjustmentOf(projectId);
    final parts = [
      if (news != 0) '${news > 0 ? '+' : '−'}業界ニュース${man(news.abs())}',
      if (premium > 0) '+営業の上乗せ${man(premium)}',
      if (engineerId != null && clientBook.isPadded(engineerId, projectId))
        '+経験の盛り${man(bump)}',
      if (engineerId != null && clientBook.isRateLowered(engineerId, projectId))
        '−期待値の調整${man(bump)}',
    ];
    return parts.isEmpty ? null : '案件単価${man(base - news)}${parts.join()}';
  }

  /// 提示単価（単価交渉の前）。帳簿の案件でなければ null.
  int? offeredRateOf(String engineerId, String projectId) {
    final price = PublicDemoAssignmentPricing.bookContractPrice(
      state: state,
      engineerId: engineerId,
      projectId: projectId,
      withNegotiation: false,
    );
    return price?.$2;
  }

  /// 保持しているオファーのうち、提示単価が一番高いもの（月末の自動の決め方）.
  PublicDemoOfferCandidate? bestHeldOffer(String engineerId) {
    PublicDemoOfferCandidate? best;
    var bestRate = -1;
    for (final c in heldOffersFor(engineerId)) {
      final rate = offeredRateOf(engineerId, c.projectId) ?? 0;
      if (rate > bestRate) {
        best = c;
        bestRate = rate;
      }
    }
    return best;
  }

  /// 追加の提案の前に、いまの合格をオファーとして預けて営業中に戻す.
  /// オファーがなければ何もしない.
  PublicDemoAggregate parkHeldOffer(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage != PublicDemoSalesStage.clientInterviewPassed ||
        !holdsOffers(engineerId)) {
      return this;
    }
    return _copyWith(workflow: workflow.parkClientPass(engineerId));
  }

  /// 保持しているオファー [projectId] を選ぶ（まだ参画は決めない。このあと
  /// 単価交渉で提示単価のまま受けるか交渉し、受けると参画が決まる）.
  /// 途中の別の提案は取り下げる。選べないときは `this`.
  PublicDemoAggregate selectOffer(String engineerId, String projectId) {
    final held = heldOffersFor(engineerId);
    if (!held.any((c) => c.projectId == projectId)) return this;
    return _copyWith(
      workflow: workflow.resumeClientPass(
        engineerId: engineerId,
        projectId: projectId,
        month: state.month,
      ),
    );
  }

  /// 面談に落ちたあと、保持しているオファーがあれば、その一番よいものへ
  /// 戻す（追加の提案が不合格でも、オファーは残る）.
  PublicDemoAggregate restoreHeldOffer(String engineerId) {
    final best = bestHeldOffer(engineerId);
    if (best == null) return this;
    final stage = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    if (stage != PublicDemoSalesStage.partnerInterviewFailed &&
        stage != PublicDemoSalesStage.clientInterviewFailed) {
      return this;
    }
    return selectOffer(engineerId, best.projectId);
  }

  /// 保持しているオファーをすべて断る。上位会社の担当へ断りの連絡を入れ、
  /// 断った取引先の信頼度が小さく下がる。断ったオファーを返す.
  ({PublicDemoAggregate aggregate, List<PublicDemoOfferCandidate> declined})
  declineAllOffers(String engineerId) {
    final held = heldOffersFor(engineerId);
    if (held.isEmpty) return (aggregate: this, declined: const []);
    final next = _copyWith(
      workflow: workflow.declineClientPasses(engineerId, {
        for (final c in held) c.projectId,
      }),
    )._withDeclineStrain(held);
    return (aggregate: next, declined: held);
  }

  /// 断った案件の取引先ごとに、断りを記録する（信頼度の下がり方は
  /// [PublicDemoClientBook.withDecline]）.
  PublicDemoAggregate _withDeclineStrain(
    Iterable<PublicDemoOfferCandidate> declined,
  ) {
    var book = clientBook;
    // 同じ客先の案件を一度にまとめて断っても、断りは1回として数える.
    final clients = <String>{
      for (final c in declined)
        if (PublicDemoClientBook.parseId(c.projectId)?.clientId
            case final clientId?)
          clientId,
    };
    for (final clientId in clients) {
      book = book.withDecline(clientId, state.month);
    }
    return identical(book, clientBook) ? this : _withBook(book);
  }
}
