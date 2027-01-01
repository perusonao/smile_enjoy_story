part of 'public_demo_aggregate.dart';

/// 受託案件（Owner決定 2026-12-21）: オファー・担当の割り当て・遅れの判断・
/// 月末の進み・納品／失敗.
///
/// お金は専用の台帳（[PublicDemoContractWork.ledger]）で月の締めに精算する:
/// 残業代は判断した月の締め、納品の報酬・失敗の違約金は納期の翌月の締め.
extension PublicDemoContractWorkCommands on PublicDemoAggregate {
  PublicDemoContractWork get contractWork => management.contractWork;

  /// 受託案件が解放されているか（エンジニア5名以上、または信頼の取引先）.
  bool get contractWorkUnlocked => PublicDemoContractRules.unlocked(
    engineerCount: state.engineerCount,
    book: clientBook,
  );

  /// 今月届いているオファー（なければ null）.
  PublicDemoContractOffer? get contractOffer {
    if (state.isCloseBlocked || state.isRescuePending) return null;
    final offer = PublicDemoContractRules.offerFor(
      runSeed: state.runSeed,
      month: state.month,
      runEndMonth: state.runEndMonth,
      engineerCount: state.engineerCount,
      book: clientBook,
      work: contractWork,
    );
    // 担当がそろわない依頼は届けない（2026-12-23 定期テストプレイ: 受けられ
    // ないのに「断る」しか押せなかった）。見送りにはしないので、月内に待機の
    // 人が増えれば（案件の決着・提案の取り下げなど）同じ依頼が届く.
    if (offer != null && contractEligibleEngineers.length < offer.headcount) {
      return null;
    }
    return offer;
  }

  /// 営業タブの入口を出すか。解放の条件に届く前から出して、条件と今の
  /// 到達度を見せる（2026-12-22。自社開発の入口と同じ）.
  bool get contractWorkEntryVisible => !state.isCloseBlocked;

  /// 設定（メニュー）の入口を出すか。開く前の説明は営業タブだけに出し、設定の
  /// 並びは長くしない（解放済み、または進行中・実績がある）.
  bool get contractWorkMenuEntryVisible =>
      contractWorkEntryVisible &&
      (contractWorkUnlocked || contractWork.acceptedCount > 0);

  /// 受託の担当にできる社員（待機していて、SESの提案・受注の途中でない人）.
  List<PublicDemoEngineerSales> get contractEligibleEngineers {
    final assigned = workflow.assignedEngineerIds(month: state.month);
    return [
      for (final engineer in workflow.engineers)
        if (!assigned.contains(engineer.id) &&
            switch (engineer.stage) {
              PublicDemoSalesStage.waiting ||
              PublicDemoSalesStage.skillSheet ||
              PublicDemoSalesStage.selling ||
              PublicDemoSalesStage.partnerInterviewFailed ||
              PublicDemoSalesStage.clientInterviewFailed => true,
              _ => false,
            } &&
            !management.isTransferredToSales(engineer.id) &&
            !state.trainingSelections.containsKey(engineer.id) &&
            !contractWork.isStaffed(engineer.id, state.month) &&
            management.staffRequestCommittedIdIn(state.month) != engineer.id &&
            // 受注したチーム案件の開始待ちの人は参画決定済み（2027-01-01）.
            !_isPendingTeamMember(engineer.id) &&
            state.runtimeForOrNull(engineer.id) != null &&
            !hasSecuredPlacement(engineer.id))
          engineer,
    ];
  }

  /// 力の高い順に並べた、担当にできる社員.
  List<PublicDemoEngineerSales> get contractEligibleByCapability {
    final list = [...contractEligibleEngineers];
    list.sort((a, b) {
      final byCap = _contractCapabilityOf(b.id) - _contractCapabilityOf(a.id);
      return byCap != 0 ? byCap : a.id.compareTo(b.id);
    });
    return list;
  }

  /// 待機が長い順（同じなら力の高い順）に並べた、担当にできる社員.
  /// 待機が長い人は、SESの案件がなかなか決まらない人（受託で働けば、
  /// 待機のままにしておくよりよい）.
  List<PublicDemoEngineerSales> get contractEligibleByIdleness {
    final list = [...contractEligibleEngineers];
    int idle(String id) => clientBook.idleMonths[id] ?? 0;
    list.sort((a, b) {
      final byIdle = idle(b.id) - idle(a.id);
      if (byIdle != 0) return byIdle;
      final byCap = _contractCapabilityOf(b.id) - _contractCapabilityOf(a.id);
      return byCap != 0 ? byCap : a.id.compareTo(b.id);
    });
    return list;
  }

  /// 待機した月数（続けて）.
  int contractIdleMonthsOf(String engineerId) =>
      clientBook.idleMonths[engineerId] ?? 0;

  int _contractCapabilityOf(String engineerId) =>
      state.runtimeForOrNull(engineerId)?.actualCapability ?? 0;

  /// [offer] を [memberIds] で受けられない理由（空なら受けられる）.
  List<String> contractAcceptBlockers(
    PublicDemoContractOffer offer,
    List<String> memberIds,
  ) {
    final eligible = {for (final e in contractEligibleEngineers) e.id};
    return [
      if (state.isCloseBlocked) '年度が終わっています',
      if (memberIds.length != offer.headcount) '担当は${offer.headcount}名です',
      if (memberIds.toSet().length != memberIds.length) '同じ人は重ねられません',
      if (memberIds.any((id) => !eligible.contains(id))) '待機中の人だけ担当にできます',
      if (eligible.length < offer.headcount)
        '待機中の人が足りません（あと${offer.headcount - eligible.length}名）',
    ];
  }

  /// 受ける. 担当は今月から受託に入る（SESの案件には出せない）.
  PublicDemoAggregate acceptContractWork(List<String> memberIds) {
    final offer = contractOffer;
    if (offer == null || contractAcceptBlockers(offer, memberIds).isNotEmpty) {
      return this;
    }
    final work = contractWork.copyWith(active: offer.toProject(memberIds));
    return _copyWith(
      state: state.withManagement(
        management
            .copyWith(contractWork: work)
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.contractWork,
                text:
                    '受託案件「${offer.title}」を受けた（'
                    '${PublicDemoCompanyCatalog.nameOf(offer.clientId)}・'
                    '${_manYen(offer.fee)}・${PublicDemoContractPeriod.range(offer.startMonth, offer.deadlineMonth)}・'
                    '${offer.headcount}名）',
              ),
            ),
      ),
    );
  }

  /// 断る（今月のオファーを見送る. 来月以降にまた届くことがある）.
  PublicDemoAggregate declineContractWork() {
    final offer = contractOffer;
    if (offer == null) return this;
    return _copyWith(
      state: state.withManagement(
        management.copyWith(
          contractWork: contractWork.copyWith(
            declinedMonths: [...contractWork.declinedMonths, state.month],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 進み方・遅れの判断
  // -------------------------------------------------------------------------

  /// 今月の1か月の進みの見込み（残業・慣れていない人の割り引きを除く、
  /// 月ごとのぶれの平均を使う）.
  int _contractNominalOutput(PublicDemoContractWorkProject project) {
    var sum = 0;
    for (final id in project.memberIds) {
      if (!workflow.engineers.any((e) => e.id == id)) continue;
      sum += PublicDemoContractRules.productivityPercent(
        _contractCapabilityOf(id),
      );
    }
    return sum *
        97 ~/
        100 *
        PublicDemoContractRules.teamEfficiencyPercent(
          project.memberIds.length,
        ) ~/
        100;
  }

  /// このまま進んだときの仕上がりの見込み（％。100未満なら間に合わない）.
  int contractProjectedPercent(PublicDemoContractWorkProject project) {
    if (project.requiredPoints == 0) return 100;
    final remaining = project.deadlineMonth - state.month + 1;
    final projected =
        project.progressPoints + _contractNominalOutput(project) * remaining;
    return projected * 100 ~/ project.requiredPoints;
  }

  /// 遅れの判断が必要な案件（間に合わない見込みで、今月まだ答えていない）.
  PublicDemoContractWorkProject? get contractDelayDue {
    final project = contractWork.active;
    if (project == null ||
        state.isCloseBlocked ||
        state.month <= project.startMonth ||
        !project.worksIn(state.month) ||
        project.answeredIn(state.month)) {
      return null;
    }
    return contractProjectedPercent(project) < 100 ? project : null;
  }

  /// 増員できる社員（力の高い順の先頭が候補）.
  List<PublicDemoEngineerSales> get contractAddCandidates {
    final project = contractWork.active;
    if (project == null) return const [];
    if (project.memberIds.length >=
        project.headcount + PublicDemoContractRules.maxExtraMembers) {
      return const [];
    }
    return contractEligibleByCapability;
  }

  /// 残業代（担当全員の月給の一定割合）.
  int contractOvertimePay(PublicDemoContractWorkProject project) {
    var pay = 0;
    for (final id in project.memberIds) {
      if (!workflow.engineers.any((e) => e.id == id)) continue;
      pay +=
          _bonusSalaryOf(id) *
          PublicDemoContractRules.overtimePayPercent ~/
          100;
    }
    return pay;
  }

  /// 納期交渉が通る確率（％）.
  int contractExtensionChance(PublicDemoContractWorkProject project) =>
      PublicDemoContractRules.extensionChancePercent(
        clientBook.pointsOf(project.clientId),
      );

  /// 遅れの判断 [action] を選べない理由（null なら選べる）.
  String? contractDelayBlocker(PublicDemoContractDelayAction action) {
    final project = contractDelayDue;
    if (project == null) return '遅れの判断は今ありません';
    switch (action) {
      case PublicDemoContractDelayAction.overtime:
        final pay = contractOvertimePay(project);
        if (!_canSpend(pay)) return publicDemoShortCashReason(pay);
        return null;
      case PublicDemoContractDelayAction.addMember:
        if (project.memberIds.length >=
            project.headcount + PublicDemoContractRules.maxExtraMembers) {
          return 'これ以上は増やせません';
        }
        return contractAddCandidates.isEmpty ? '待機中の人がいません' : null;
      case PublicDemoContractDelayAction.negotiate:
        if (project.extensionUsed) return 'この案件では交渉済みです';
        if (project.deadlineMonth + 2 > state.runEndMonth) {
          return '入金が年度を過ぎるため、のばせません';
        }
        return null;
      case PublicDemoContractDelayAction.hold:
        return null;
    }
  }

  /// 遅れの判断に答える. 月に1回まで. 増員は [addEngineerId]（なければ
  /// 力の高い人）.
  PublicDemoAggregate answerContractDelay(
    PublicDemoContractDelayAction action, {
    String? addEngineerId,
  }) {
    final project = contractDelayDue;
    if (project == null || contractDelayBlocker(action) != null) return this;
    final month = state.month;
    var next = project.copyWith(
      answeredMonths: [...project.answeredMonths, month],
    );
    var mgmt = management;
    var work = contractWork;
    var line = '';
    switch (action) {
      case PublicDemoContractDelayAction.hold:
        line = '「${project.title}」はこのまま進める';
      case PublicDemoContractDelayAction.overtime:
        final pay = contractOvertimePay(project);
        final delta = PublicDemoContractRules.overtimeSatisfactionDelta(
          project.overtimeStreakBefore(month),
        );
        next = next.copyWith(
          overtimeMonths: [...project.overtimeMonths, month],
        );
        work = work.withCash(month, pay);
        mgmt = _withSatisfactionShift(mgmt, project.memberIds, delta);
        line = '「${project.title}」は残業で巻き返す（残業代${_manYen(pay)}・担当の満足度$delta）';
      case PublicDemoContractDelayAction.addMember:
        final candidates = contractAddCandidates;
        final chosen =
            candidates.where((e) => e.id == addEngineerId).firstOrNull ??
            candidates.first;
        next = next.copyWith(
          memberIds: [...project.memberIds, chosen.id],
          joinMonths: {...project.joinMonths, chosen.id: month},
        );
        line = '「${project.title}」に${chosen.name}を増員した（今月は慣れるまで進みが半分）';
      case PublicDemoContractDelayAction.negotiate:
        final points = clientBook.pointsOf(project.clientId);
        final accepted = PublicDemoContractRules.extensionAccepted(
          runSeed: state.runSeed,
          projectId: project.id,
          month: month,
          points: points,
        );
        if (accepted) {
          final newFee =
              project.fee *
              PublicDemoContractRules.extensionFeePercent ~/
              100 ~/
              10000 *
              10000;
          next = next.copyWith(
            extensionUsed: true,
            extended: true,
            durationMonths: project.durationMonths + 1,
            fee: newFee,
          );
          mgmt = mgmt.copyWith(
            clientBook: _contractTrustShift(
              mgmt.clientBook,
              project.clientId,
              PublicDemoContractRules.extensionTrustOnSuccess,
            ),
          );
          line = '「${project.title}」の納期が1か月のびた（報酬は${_manYen(newFee)}に）';
        } else {
          next = next.copyWith(extensionUsed: true);
          mgmt = mgmt.copyWith(
            clientBook: _contractTrustShift(
              mgmt.clientBook,
              project.clientId,
              PublicDemoContractRules.extensionTrustOnFailure,
            ),
          );
          line = '「${project.title}」の納期交渉は断られた（取引先の信頼度が下がった）';
        }
    }
    work = work.copyWith(active: next);
    return _copyWith(
      state: state.withManagement(
        mgmt
            .copyWith(contractWork: work)
            .withEvent(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.contractWork,
                text: line,
              ),
            ),
      ),
    );
  }

  PublicDemoManagementState _withSatisfactionShift(
    PublicDemoManagementState m,
    Iterable<String> ids,
    int delta,
  ) {
    if (delta == 0) return m;
    final next = {...m.satisfactionDeltas};
    for (final id in ids) {
      if (!workflow.engineers.any((e) => e.id == id)) continue;
      next[id] = (next[id] ?? 0) + delta;
    }
    return m.copyWith(satisfactionDeltas: next);
  }

  /// 取引先の信頼度を [delta] 動かす（上がって段階の境目を越えたら段階も上がる）.
  PublicDemoClientBook _contractTrustShift(
    PublicDemoClientBook book,
    String clientId,
    int delta,
  ) {
    final level = book.trustOf(clientId);
    if (level == null || delta == 0) return book;
    final target = book.pointsOf(clientId) + delta;
    final nextAt = level.nextAt;
    if (delta > 0 && nextAt != null && target >= nextAt) {
      final promoted = switch (level) {
        PublicDemoClientTrust.firstDeal => PublicDemoClientTrust.familiar,
        _ => PublicDemoClientTrust.trusted,
      };
      return book
          .copyWith(trust: {...book.trust, clientId: promoted})
          .withPoints(clientId, target);
    }
    return book.withPoints(clientId, target);
  }

  // -------------------------------------------------------------------------
  // 月末
  // -------------------------------------------------------------------------

  /// 締めのあと（[closedMonth] を締めた直後）: 受託案件を1か月ぶん進め、
  /// 納期の月なら納品か失敗にする.
  PublicDemoAggregate _afterContractClose({required int closedMonth}) {
    final project = management.contractWork.active;
    if (project == null ||
        state.financialStatus.isTerminal ||
        !project.worksIn(closedMonth)) {
      return this;
    }
    // その月の進み.
    var output = 0;
    for (final id in project.memberIds) {
      if (!workflow.engineers.any((e) => e.id == id)) continue;
      var part = PublicDemoContractRules.productivityPercent(
        _contractCapabilityOf(id),
      );
      if (project.joinMonths[id] == closedMonth) {
        part = part * PublicDemoContractRules.newMemberRampPercent ~/ 100;
      }
      output += part;
    }
    final noise = PublicDemoContractRules.noisePercent(
      runSeed: state.runSeed,
      projectId: project.id,
      month: closedMonth,
    );
    output =
        output *
        noise ~/
        100 *
        PublicDemoContractRules.teamEfficiencyPercent(
          project.memberIds.length,
        ) ~/
        100;
    if (project.isOvertimeIn(closedMonth)) {
      output = output * PublicDemoContractRules.overtimeOutputPercent ~/ 100;
    }
    var next = project.copyWith(
      progressPoints: project.progressPoints + output,
      monthsWorked: project.monthsWorked + 1,
    );
    if (closedMonth < project.deadlineMonth) {
      return _copyWith(
        state: state.withManagement(
          management.copyWith(
            contractWork: management.contractWork.copyWith(active: next),
          ),
        ),
      );
    }
    // 納期の月: 納品か失敗.
    final delivered = next.progressPoints >= next.requiredPoints;
    final outcome = delivered
        ? PublicDemoContractOutcome.delivered
        : PublicDemoContractOutcome.failed;
    next = next.copyWith(outcome: outcome, resolvedMonth: closedMonth);
    var work = management.contractWork.copyWith(
      clearActive: true,
      history: [...management.contractWork.history, next],
    );
    var mgmt = management;
    final name = PublicDemoCompanyCatalog.nameOf(next.clientId);
    String text;
    if (delivered) {
      work = work.withCash(next.payoutMonth, -next.fee);
      mgmt = mgmt.copyWith(
        clientBook: _contractTrustShift(
          mgmt.clientBook,
          next.clientId,
          PublicDemoContractRules.deliveredTrust,
        ),
        reputationValue: PublicDemoReputation.clamp(
          mgmt.reputation + PublicDemoContractRules.deliveredReputation,
        ),
      );
      mgmt = _withSatisfactionShift(
        mgmt,
        next.memberIds,
        PublicDemoContractRules.deliveredSatisfaction,
      );
      text =
          '「${next.title}」を納品した（$name・${_manYen(next.fee)}は'
          '${publicDemoMonthLabel(next.payoutMonth)}に入金・信頼度+'
          '${PublicDemoContractRules.deliveredTrust}）';
    } else {
      work = work.withCash(next.payoutMonth, next.penalty);
      mgmt = mgmt.copyWith(
        clientBook: _contractTrustShift(
          mgmt.clientBook,
          next.clientId,
          PublicDemoContractRules.failedTrust,
        ),
        reputationValue: PublicDemoReputation.clamp(
          mgmt.reputation + PublicDemoContractRules.failedReputation,
        ),
      );
      mgmt = _withSatisfactionShift(
        mgmt,
        next.memberIds,
        PublicDemoContractRules.failedSatisfaction,
      );
      text =
          '「${next.title}」が納期に間に合わなかった（$name・違約金'
          '${_manYen(next.penalty)}・評判と信頼度が下がった）';
    }
    // 評判が動いた理由を残す（2026-12-22: 何が何点動いたかを内訳で読める）.
    final reputationAfter = mgmt.reputation;
    var closed = mgmt
        .copyWith(contractWork: work)
        .withEvent(
          PublicDemoManagementEvent(
            month: closedMonth,
            kind: PublicDemoManagementEventKind.contractWork,
            text: text,
          ),
        );
    if (reputationAfter != management.reputation) {
      closed = closed.withEvent(
        PublicDemoManagementEvent(
          month: closedMonth,
          kind: PublicDemoManagementEventKind.reputation,
          text:
              '会社の評判 ${management.reputation}→$reputationAfter'
              '（${delivered ? '受託の納品' : '受託の遅れ・失敗'} '
              '${PublicDemoReputation.signedText(reputationAfter - management.reputation)}）',
        ),
      );
    }
    return _copyWith(state: state.withManagement(closed));
  }
}
