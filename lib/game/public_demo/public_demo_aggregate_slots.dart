part of 'public_demo_aggregate.dart';

/// 取引先枠の内訳と、採用して待機になる見込み（Owner決定 2026-12-29）.
extension PublicDemoSlotCommands on PublicDemoAggregate {
  PublicDemoSlotOverview get slotOverview {
    final clients = <PublicDemoClientSlot>[];
    final seated = <String>{};
    for (final id in clientBook.clientIds) {
      if (id == PublicDemoClientBook.directClientId) continue;
      // 取引先の倒産: 倒れた会社の枠は出さない.
      if (clientBook.bankruptMonths.containsKey(id)) continue;
      final ids = clientHeadcount(id);
      seated.addAll(ids);
      clients.add(
        PublicDemoClientSlot(
          clientId: id,
          name: PublicDemoCompanyCatalog.nameOf(id),
          trustLabel: clientBook.trustOf(id)?.label ?? '',
          capacity: clientCapacity(id),
          members: [for (final member in ids) _slotMember(member, id)],
        ),
      );
    }
    return PublicDemoSlotOverview(
      clients: clients,
      waitingNames: [
        for (final e in workflow.engineers)
          if (!seated.contains(e.id) && !hasSecuredPlacement(e.id)) e.name,
      ],
      joiningNames: [
        for (final a in workflow.applicants)
          if (!a.hasJoined &&
              !seated.contains(a.id) &&
              a.stage != PublicDemoApplicantStage.juneOrdered &&
              a.bindingOffer?.fiscalCloseId.internalMonth == state.month &&
              PublicDemoMoneyCommands._acceptedBeforeJoining(a))
            a.name,
      ],
      outlookLine: slotOutlookLine,
    );
  }

  PublicDemoSlotMember _slotMember(String id, String clientId) {
    if (id.startsWith('partner:')) {
      final name = state.management.partnerContracts
          .where((c) => 'partner:${c.candidateId}' == id)
          .firstOrNull
          ?.name;
      return PublicDemoSlotMember(
        name: 'BP${name ?? ''}',
        use: PublicDemoSlotUse.partner,
      );
    }
    final applicant = workflow.applicants
        .where((a) => a.id == id && !a.hasJoined)
        .firstOrNull;
    final PublicDemoSlotUse use;
    if (applicant != null) {
      use = PublicDemoSlotUse.preEntry;
    } else if (staffRequestCommittedId == id) {
      use = PublicDemoSlotUse.staffRequest;
    } else if (seatedAssignments.any(
      (a) => a.engineerId == id && clientIdOfAssignment(a) == clientId,
    )) {
      // この会社の契約がある人だけが「参画中」. 別の会社の（終わった）契約の
      // 行があるだけの人は、提案・面談中として出す.
      use = PublicDemoSlotUse.working;
    } else if (heldOffersFor(id).isNotEmpty) {
      use = PublicDemoSlotUse.heldOffer;
    } else {
      use = PublicDemoSlotUse.inSelection;
    }
    return PublicDemoSlotMember(name: _engineerName(id), use: use);
  }

  /// 新規開拓で枠が増えるまでの条件と月.
  String get slotOutlookLine {
    const capacity = '新しい取引先は初取引で同時1人（大きな案件の会社は2人）';
    final prospect = clientBook.prospect;
    if (prospect != null) {
      if (!prospectOpensInTime) return prospectStallNote ?? '';
      return '開拓中の${PublicDemoCompanyCatalog.nameOf(prospect.clientId)}は'
          '$prospectProposableLabel。$capacity';
    }
    final block = prospectBlockReason();
    if (block == null) {
      return '新規開拓は行動1。今月始めると$prospectProposableLabel。$capacity';
    }
    return '新規開拓は今はできない（$block）。始めた月から提案できるまで'
        '$prospectClosesToOpenか月。$capacity';
  }

  /// 採用を決める前の見込み（[inexperienced] は入社前の営業に出られない人）.
  /// 枠に余裕があるときは空き枠だけ、足りないときは待機になる見込みの警告と
  /// 見通しを返す.
  ({bool warns, List<String> lines}) hireSlotForecast({
    required bool inexperienced,
    required int monthlySalary,
  }) {
    final slots = slotOverview;
    if (slots.clients.isEmpty) return (warns: false, lines: const []);
    if (slots.hasRoomForNewHire) {
      return (
        warns: false,
        lines: [
          '${slots.countLine}。参画先を待っている人は${slots.demand}人',
          '内訳：${slots.breakdownLine}',
        ],
      );
    }
    final wait = publicDemoExactManYen(
      PublicDemoSalary.laborCostFor(monthlySalary),
    );
    return (
      warns: true,
      lines: [
        '⚠ ${slots.countLine}'
            '${slots.demand > 0 ? '・空き待ち${slots.demand}人' : ''}。'
            '採用すると待機になる見込み（待機でも人件費 月$wait）',
        '内訳：${slots.breakdownLine}',
        inexperienced ? '未経験の人は入社前の提案ができず、入社後に枠が必要' : '入社前の提案で決まれば、枠が満員でも参画できる',
        slots.outlookLine,
      ],
    );
  }
}
