part of 'public_demo_aggregate.dart';

/// 序盤の選択肢を絞る（Owner決定 2026-12-16）: 取引先・案件・提案の流れ.
///
/// - 4月は取引先1社（Axis Soft）・案件2件。提案できるのは佐藤健だけ.
/// - 佐藤が参画すると、鈴木葵の提案と新規開拓が開く.
/// - 取引先との関係は 初取引→顔なじみ（参画で案件+1件）→信頼（契約更新で
///   高単価案件）.
/// - 面談の合否は、経験と案件の条件の差で決まる（力の数値は使わない）.
extension PublicDemoClientBookCommands on PublicDemoAggregate {
  PublicDemoClientBook get clientBook => state.management.clientBook;

  PublicDemoAggregate _withBook(PublicDemoClientBook book) => _copyWith(
    state: state.withManagement(state.management.copyWith(clientBook: book)),
  );

  /// [engineerId] が今入っている案件の（客先名, 案件名）. 入っていなければ
  /// null. 出来事の文に実際の案件名を入れるために使う（Owner決定 2026-12-21:
  /// 「客先が…」と案件名が混ざらず、どの案件の話か分かるように）.
  /// 参画中の案件の本当の名前（2026-12-23）. 取引先の帳簿の案件（`projectId`
  /// がある）は、提案のときと同じ案件名。保存された `projectName` は、どの
  /// 社員も同じ仮名「新規開発支援」のことがあるので、そのまま画面や出来事に
  /// 出さない。引けない古い契約だけ、保存された名前を使う.
  String assignmentTitleOf(PublicDemoAssignment assignment) {
    // 契約の期間・単価がある行は、いまの契約の案件（`projectId`）がそのまま
    // 本当の案件. 古い「代わりの案件」の行（契約の記録なしで、代わりが決まった
    // 段階）だけは `projectId` が終わる案件を指すので、保存された名前を使う.
    final projectId =
        !assignment.hasContractTerm &&
            assignment.replacementStage == PublicDemoReplacementStage.ordered
        ? null
        : assignment.projectId;
    if (projectId == null) return assignment.projectName;
    return PublicDemoSeededProjectGenerator.regenerate(
          runSeed: state.runSeed,
          projectId: projectId,
        )?.title ??
        assignment.projectName;
  }

  ({String client, String title})? assignmentPlaceOf(String? engineerId) {
    if (engineerId == null) return null;
    final assignment = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    if (assignment == null) return null;
    final projectId = assignment.projectId;
    if (projectId != null) {
      for (var month = state.month; month >= 1; month--) {
        final hit = projectCandidatesForMonth(
          month,
        ).where((c) => c.id == projectId).firstOrNull;
        if (hit != null) return (client: hit.clientName, title: hit.title);
      }
    }
    return (
      client: clientNameOfAssignment(assignment) ?? '客先',
      title: assignmentTitleOf(assignment),
    );
  }

  /// 案件の id がない契約（増員の要請）の取引先名. ほかの契約は null.
  String? clientNameOfAssignment(PublicDemoAssignment assignment) {
    final clientId = assignment.clientId;
    return assignment.projectId != null || clientId == null
        ? null
        : PublicDemoCompanyCatalog.nameOf(clientId);
  }

  /// 今月、[clientId] に入っている社員とBP人材の名前（取引先の倒産の影響を
  /// 受ける全員）.
  List<String> peopleAtClient(String clientId) {
    final billing = workflow.assignedEngineerIds(month: state.month);
    return [
      for (final a in workflow.assignments)
        if (billing.contains(a.engineerId) &&
            PublicDemoClientBankruptcy.clientOf(state, a) == clientId)
          _engineerName(a.engineerId),
      for (final c in state.management.partnerContracts)
        if (c.clientId == clientId && c.holdsSeatIn(state.month)) 'BP${c.name}',
    ];
  }

  /// 取引先の倒産リスクの影響を受ける会社にいる人の名前。[target] は契約が
  /// 終わりうる人、[others] は同じ会社に入っている他の社員・BP人材（この
  /// 出来事では契約が変わらない）.
  ({String target, List<String> others}) clientBankruptcyPeople(
    PublicDemoRandomEventInstance event,
  ) {
    final targetId = event.clientEngineerId!;
    String? clientOf(PublicDemoAssignment a) => a.projectId == null
        ? null
        : PublicDemoClientBook.parseId(a.projectId!)?.clientId;
    final clientId = workflow.assignments
        .where((a) => a.engineerId == targetId)
        .map(clientOf)
        .firstOrNull;
    final billing = workflow.assignedEngineerIds(month: state.month);
    return (
      target: _engineerName(targetId),
      others: [
        if (clientId != null) ...[
          for (final a in workflow.assignments)
            if (a.engineerId != targetId &&
                billing.contains(a.engineerId) &&
                clientOf(a) == clientId)
              _engineerName(a.engineerId),
          for (final c in state.management.partnerContracts)
            if (c.clientId == clientId && c.holdsSeatIn(state.month))
              'BP${c.name}',
        ],
      ],
    );
  }

  /// 倒産リスクの結末の後ろに付ける、人ごとの影響（[ended] は対象の人の
  /// 契約が終わるとき）.
  String clientBankruptcyImpactLine(
    PublicDemoRandomEventInstance event, {
    required bool ended,
  }) {
    final people = clientBankruptcyPeople(event);
    return [
      '${people.target}は${ended ? '来月から待機' : '契約が続く'}',
      if (people.others.isNotEmpty) '${people.others.join('・')}の契約は変わらない',
    ].join('、');
  }

  /// 出来事の題（案件の話なら「題（客先「案件名」）」）.
  String randomEventHeading(PublicDemoRandomEventInstance event) {
    final place = switch (event.kind) {
      PublicDemoRandomEventKind.budgetCut ||
      PublicDemoRandomEventKind.staffRequest ||
      PublicDemoRandomEventKind.fireSupport ||
      PublicDemoRandomEventKind.earlyEnd ||
      PublicDemoRandomEventKind.clientReorg ||
      PublicDemoRandomEventKind.rateRevision ||
      PublicDemoRandomEventKind.latePayment ||
      PublicDemoRandomEventKind.clientBankruptcy => assignmentPlaceOf(
        event.clientEngineerId,
      ),
      _ => null,
    };
    return place == null
        ? event.kind.title
        : '${event.kind.title}（${place.client}「${place.title}」）';
  }

  /// 佐藤が一度参画するまでは、佐藤以外は案件に出せない.
  bool canProposeEngineer(String engineerId) {
    // 営業へ配置転換した社員は案件に出さない.
    if (state.management.isTransferredToSales(engineerId)) return false;
    if (isInHouseDeveloper(engineerId)) return false;
    if (engineerId == PublicDemoClientBook.firstEngineerId) return true;
    final firstPresent = workflow.engineers.any(
      (e) => e.id == PublicDemoClientBook.firstEngineerId,
    );
    return !firstPresent ||
        clientBook.hasOrdered(PublicDemoClientBook.firstEngineerId) ||
        satoExhaustedThisMonth;
  }

  /// 佐藤が今月の案件すべてで見送られ、もう出せる案件が残っていないか
  /// （Owner実プレイ指摘 2026-12-20）. 真なら、参画決定を待たずに鈴木の提案と
  /// 新規開拓を開く（詰み防止）. 佐藤本人の案件探しは [proposalBlockReason] の
  /// 佐藤の分だけを見るので、鈴木側の判定とは循環しない.
  bool get satoExhaustedThisMonth {
    const satoId = PublicDemoClientBook.firstEngineerId;
    if (clientBook.hasOrdered(satoId)) return false;
    if (clientBook.lastFailMonth[satoId] != state.month) return false;
    final sato = workflow.engineers.where((e) => e.id == satoId).firstOrNull;
    if (sato == null) return false;
    if (sato.stage != PublicDemoSalesStage.partnerInterviewFailed &&
        sato.stage != PublicDemoSalesStage.clientInterviewFailed &&
        sato.stage != PublicDemoSalesStage.selling) {
      return false;
    }
    if (hasSecuredPlacement(satoId)) return false;
    return projectCandidatesForMonth(
      state.month,
    ).every((c) => proposalBlockReason(satoId, c.id) != null);
  }

  /// [projectId] に今入っている（提案中〜参画の）人数.
  int seatsTaken(String projectId) =>
      workflow.engineers
          .where(
            (e) =>
                workflow.matchingProposalFor(e.id)?.projectId == projectId &&
                switch (e.stage) {
                  PublicDemoSalesStage.introduced ||
                  PublicDemoSalesStage.partnerInterviewPassed ||
                  PublicDemoSalesStage.clientInterviewPassed ||
                  PublicDemoSalesStage.ordered => true,
                  _ => false,
                },
          )
          .length +
      // 合格オファー（2026-12-19）: 保持中のオファーも、決めるまで枠を押さえる.
      workflow.offerCandidates
          .where(
            (c) =>
                c.projectId == projectId &&
                c.stage ==
                    PublicDemoOfferCandidateStage.clientInterviewPassed &&
                c.hasGenuineInterviewRecord &&
                holdsOffers(c.engineerId) &&
                workflow.matchingProposalFor(c.engineerId)?.projectId !=
                    projectId,
          )
          .length +
      // 入社前提案で決まった人は、入社するまで枠を押さえる.
      _pendingPreEntryOrders
          .where((a) => a.preEntryProjectId == projectId)
          .length +
      // BP人材（2026-12-18）: 受注したBPも枠を使う.
      state.management.partnerContracts
          .where((c) => c.projectId == projectId)
          .length;

  /// [projectId] の枠に今入っている人の名前（提案中〜参画・合格オファーを保持）.
  List<String> projectSeatNames(String projectId) => [
    for (final e in workflow.engineers)
      if ((workflow.matchingProposalFor(e.id)?.projectId == projectId &&
              switch (e.stage) {
                PublicDemoSalesStage.introduced ||
                PublicDemoSalesStage.partnerInterviewPassed ||
                PublicDemoSalesStage.clientInterviewPassed ||
                PublicDemoSalesStage.ordered => true,
                _ => false,
              }) ||
          workflow.offerCandidates.any(
            (c) =>
                c.engineerId == e.id &&
                c.projectId == projectId &&
                c.stage ==
                    PublicDemoOfferCandidateStage.clientInterviewPassed &&
                c.hasGenuineInterviewRecord &&
                holdsOffers(c.engineerId),
          ))
        e.name,
    for (final a in _pendingPreEntryOrders)
      if (a.preEntryProjectId == projectId) a.name,
    for (final c in state.management.partnerContracts)
      if (c.projectId == projectId) 'BP${c.name}',
  ];

  /// 入社前提案で案件が決まり、まだ入社していない人.
  Iterable<PublicDemoApplicant> get _pendingPreEntryOrders =>
      workflow.applicants.where(
        (a) =>
            a.stage == PublicDemoApplicantStage.juneOrdered &&
            !a.hasJoined &&
            a.preEntryProjectId != null,
      );

  /// 入社前提案の受注 [applicantId] の取引先・案件・単価（通知と社員シートで
  /// 使う）. 受注していなければ null. 案件一覧の外の受注は、取引先が分からない
  /// ことと単価が入社月に決まることを書く.
  String? preEntryOrderLine(String applicantId) {
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null ||
        applicant.stage != PublicDemoApplicantStage.juneOrdered) {
      return null;
    }
    final assignment = workflow.assignments
        .where((a) => a.engineerId == applicantId)
        .firstOrNull;
    final projectId = assignment?.projectId ?? applicant.preEntryProjectId;
    final project = projectId == null
        ? null
        : PublicDemoSeededProjectGenerator.regenerate(
            runSeed: runSeed,
            projectId: projectId,
          );
    final rate =
        assignment?.monthlyRate ??
        applicant.preEntryMonthlyRate ??
        (project == null
            ? null
            : quotedRateOf(project.id, project.monthlyRate));
    return '取引先：${project?.clientName ?? PublicDemoOrderDisplay.unknownClientLabel}\n'
        '案件：${project?.title ?? assignment?.projectName ?? '新規開発支援'}\n'
        '単価：${rate == null ? '入社月の契約で決まる' : '${_manPerMonth(rate)}/月'}';
  }

  static String _manPerMonth(int yen) => yen % 10000 == 0
      ? '${yen ~/ 10000}万円'
      : '${(yen / 10000).toStringAsFixed(1)}万円';

  int seatsLeft(String projectId) {
    final parsed = PublicDemoClientBook.parseId(projectId);
    if (parsed == null) return 1;
    final left = parsed.kind.seats - seatsTaken(projectId);
    return left < 0 ? 0 : left;
  }

  /// 今の月に、参画先の席を使っている契約の行.
  ///
  /// 契約の行は、続かないと決まったあとも残ることがある（6月に終了すると、
  /// 6月分の売上のために行を消さない。[PublicDemoWorkflowState.endAssignment]
  /// 参照。7月以降も、本人を出し直すまで行は残る）。行があるだけでは「参画中」
  /// ではないので、7月以降は「次の受注がなく、代わりも決まっていない」行を
  /// 数えない（[assignedEngineerIds] が請求に数えるかどうかと同じ線引き）.
  Iterable<PublicDemoAssignment> get seatedAssignments => state.month < 7
      ? workflow.assignments
      : workflow.assignments.where(
          (a) =>
              a.nextOrderStatus != PublicDemoNextOrderStatus.notOffered ||
              a.replacementStage == PublicDemoReplacementStage.ordered,
        );

  /// [clientId] に今いる（参画中か、提案して面談中の）人。[excluding] は
  /// 数えない.
  Set<String> clientHeadcount(String clientId, {String? excluding}) {
    final ids = <String>{};
    for (final assignment in seatedAssignments) {
      if (clientIdOfAssignment(assignment) == clientId) {
        ids.add(assignment.engineerId);
      }
    }
    // 増員の要請に出すと決めた人（契約は今月の締めでできる）.
    final committed = staffRequestCommittedId;
    if (committed != null) {
      final site = workflow.assignments
          .where((a) => a.engineerId == currentRandomEvent!.clientEngineerId)
          .firstOrNull;
      if (site != null &&
          PublicDemoClientBankruptcy.clientOf(state, site) == clientId) {
        ids.add(committed);
      }
    }
    for (final engineer in workflow.engineers) {
      final projectId = workflow.matchingProposalFor(engineer.id)?.projectId;
      if (projectId == null) continue;
      if (PublicDemoClientBook.parseId(projectId)?.clientId != clientId) {
        continue;
      }
      final inProgress = switch (engineer.stage) {
        PublicDemoSalesStage.introduced ||
        PublicDemoSalesStage.partnerInterviewPassed ||
        PublicDemoSalesStage.clientInterviewPassed ||
        PublicDemoSalesStage.ordered => true,
        _ => false,
      };
      if (inProgress) ids.add(engineer.id);
    }
    ids.addAll(heldOfferEngineerIdsFor(clientId));
    for (final applicant in _pendingPreEntryOrders) {
      if (PublicDemoClientBook.parseId(
            applicant.preEntryProjectId!,
          )?.clientId ==
          clientId) {
        ids.add(applicant.id);
      }
    }
    // BP人材（2026-12-18）: 受注してから契約が終わるまで、BPもその会社の
    // 受け入れ人数に数える.
    for (final contract in state.management.partnerContracts) {
      if (contract.clientId == clientId && contract.holdsSeatIn(state.month)) {
        ids.add('partner:${contract.candidateId}');
      }
    }
    if (excluding != null) ids.remove(excluding);
    return ids;
  }

  /// 契約の行の取引先. 案件の id がない契約（増員の要請）は契約の取引先.
  String? clientIdOfAssignment(PublicDemoAssignment assignment) {
    final projectId = assignment.projectId;
    return projectId == null
        ? assignment.clientId
        : PublicDemoClientBook.parseId(projectId)?.clientId;
  }

  /// [clientId] が同時に受け入れる人数（関係が深まると増える）.
  /// 直契約の相手はLv4の2名まで.
  int clientCapacity(String clientId) =>
      clientId == PublicDemoClientBook.directClientId
      ? PublicDemoPosition.pmLevel4Count
      : (clientBook.trustOf(clientId) ?? PublicDemoClientTrust.firstDeal)
            .headcountFor(clientBook.clientTypes[clientId]);

  /// [clientId] の受け入れ枠に今入っている人の名前（面談中・合格オファーを
  /// 持つ人・BPも数える）.
  List<String> clientSeatNames(String clientId, {String? excluding}) => [
    for (final id in clientHeadcount(clientId, excluding: excluding))
      if (id.startsWith('partner:'))
        'BP${state.management.partnerContracts.where((c) => 'partner:${c.candidateId}' == id).firstOrNull?.name ?? ''}'
      else
        _engineerName(id),
  ];

  /// 取引先枠の人数の言い方（どの画面も同じ）.
  static String seatCount(int taken, int capacity) => '今$taken人／上限$capacity人';

  /// 取引先枠の1行（「今2人／上限3人（顔なじみ）」）.
  String clientSeatLine(String clientId, {String? excluding}) {
    final taken = clientHeadcount(clientId, excluding: excluding).length;
    final capacity = clientCapacity(clientId);
    final level = clientId == PublicDemoClientBook.directClientId
        ? null
        : clientBook.trustOf(clientId);
    final notes = [?level?.label, if (taken >= capacity) '満員'].join('・');
    return '${seatCount(taken, capacity)}${notes.isEmpty ? '' : '（$notes）'}';
  }

  /// 取引先枠が満員の説明（空いていれば null）. 人数・誰で埋まっているか・
  /// 増え方・空く条件をまとめる. [short] は前の2つだけ.
  String? clientFullReason(
    String clientId, {
    String? excluding,
    bool short = false,
  }) {
    final here = clientHeadcount(clientId, excluding: excluding);
    final capacity = clientCapacity(clientId);
    if (here.length < capacity) return null;
    final name = PublicDemoCompanyCatalog.nameOf(clientId);
    final who = clientSeatNames(clientId, excluding: excluding).join('・');
    final head = '$nameの取引先枠は満員：${seatCount(here.length, capacity)}（$who）';
    if (short) return head;
    if (clientId == PublicDemoClientBook.directClientId) {
      return '$head。直契約先の上限はLv4の人数';
    }
    final level =
        clientBook.trustOf(clientId) ?? PublicDemoClientTrust.firstDeal;
    final nextAt = level.nextAt;
    final next = PublicDemoClientTrust.values
        .where((t) => t.minPoints == nextAt)
        .firstOrNull;
    final grow = next == null || nextAt == null
        ? '上限はこれ以上増えない'
        : '信頼度が$nextAt（今${clientBook.pointsOf(clientId)}）で'
              '上限${next.headcountFor(clientBook.clientTypes[clientId])}人';
    return '$head。$grow。参画中の契約が終わるか、面談の結果が出ると空く';
  }

  /// 製品版 調整1: Lv4のエンジニアの数.
  int get level4EngineerCount => workflow.engineers
      .where(
        (e) =>
            PublicDemoAssignmentPricing.levelFor(state, e.id) >=
            PublicDemoEngineerLevel.maxLevel,
      )
      .length;

  /// 製品版 調整1: 直契約のプライム案件が出ていない理由（出ていれば null）.
  /// 2年目から、エンジニア8名以上かつLv4が2名で開く（体験版と1年目は出ない）.
  String? get directPrimeLockReason {
    if (!state.playMode.isProduct || state.year < 2) return '2年目から';
    // Pマーク／ISMS（2026-12-20）: 取得していると、少ない人数で開く.
    final primeHeadcount =
        PublicDemoPosition.pmCompanyHeadcount -
        PublicDemoPrivacy.headcountReliefIn(management, state.month);
    if (state.engineerCount < primeHeadcount) {
      return 'エンジニア$primeHeadcount名以上で開く';
    }
    final level4Needed = PublicDemoPrivacy.primeLevel4CountIn(
      management,
      state.month,
    );
    if (level4EngineerCount < level4Needed) {
      return 'Lv4が$level4Needed名そろうと開く';
    }
    return null;
  }

  bool get directPrimeOpen => directPrimeLockReason == null;

  /// 今月の見送りで、[engineerId] を [projectId] に出せないか.
  bool isRejectedProjectFor(String engineerId, String projectId) {
    if (!clientBook.failedProjects.containsKey(projectId)) return false;
    // 佐藤が全案件で見送られた月は、鈴木は同じ案件に出し直せる（見送りは
    // 本人のもの）. 鈴木自身が今月落ちたあとは、通常どおり出せない.
    return !(engineerId != PublicDemoClientBook.firstEngineerId &&
        clientBook.lastFailMonth[engineerId] != state.month &&
        satoExhaustedThisMonth);
  }

  /// 案件の募集が埋まっている理由（取引先枠と同じ「今○人／上限」の言い方）.
  String projectFullReason(String projectId) {
    final seats = PublicDemoClientBook.parseId(projectId)?.kind.seats;
    if (seats == null) return 'この案件の募集は満員';
    final names = projectSeatNames(projectId);
    return 'この案件の募集は満員：'
        '${seatCount(seatsTaken(projectId), seats)}'
        '${names.isEmpty ? '' : '（${names.join('・')}）'}';
  }

  /// [engineerId] を [projectId] に出せない理由（出せるなら null）.
  String? proposalBlockReason(String engineerId, String projectId) {
    if (state.management.isTransferredToSales(engineerId)) {
      return '営業として働いている';
    }
    if (isInHouseDeveloper(engineerId)) return '自社開発に取り組んでいる';
    if (staffRequestCommittedId == engineerId) return '増員で来月から参画が決まった';
    if (!canProposeEngineer(engineerId)) {
      return '佐藤健が参画すると提案できる';
    }
    if (visaBlocksProposal(engineerId)) {
      return '在留資格が切れている（更新すると提案できる）';
    }
    if (isRejectedProjectFor(engineerId, projectId)) {
      return '今月はこの案件で見送られた';
    }
    if (heldOffersFor(engineerId).any((c) => c.projectId == projectId)) {
      return 'この案件のオファーを持っている';
    }
    if (PublicDemoClientBook.parseId(projectId)?.kind ==
            PublicDemoOfferKind.directPrime &&
        PublicDemoAssignmentPricing.levelFor(state, engineerId) <
            PublicDemoEngineerLevel.maxLevel) {
      return '直契約はLv4の人だけ出せる';
    }
    final current = workflow.matchingProposalFor(engineerId)?.projectId;
    if (current != projectId && seatsLeft(projectId) <= 0) {
      return projectFullReason(projectId);
    }
    final parsed = PublicDemoClientBook.parseId(projectId);
    if (parsed != null && current != projectId) {
      final here = clientHeadcount(parsed.clientId, excluding: engineerId);
      if (here.length >= clientCapacity(parsed.clientId)) {
        // 取引先枠が満員の理由をその場で明示する（Owner決定 2026-12-21）.
        return clientFullReason(parsed.clientId, excluding: engineerId);
      }
    }
    return null;
  }

  /// 入社前の提案で [applicantId] を [projectId] に出したときの単価・人件費・
  /// 見込み粗利。帳簿の案件でなければ null. ここで返す単価が、そのまま
  /// 入社後の契約単価になる.
  PublicDemoPreEntryOffer? preEntryOfferFor(
    String applicantId,
    String projectId,
  ) {
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    final parsed = PublicDemoClientBook.parseId(projectId);
    if (applicant == null || parsed == null) return null;
    final price = PublicDemoAssignmentPricing.bookContractPrice(
      state: state,
      engineerId: applicantId,
      projectId: projectId,
      withNegotiation: false,
    );
    final salary = applicant.acceptedMonthlySalary;
    if (price == null || salary == null) return null;
    final runtime = _runtimeForJoined(applicant, state.runSeed);
    final skill =
        runtime.languageSkills[PublicDemoClientBook.languageFor(
          parsed.clientId,
          parsed.kind,
        )];
    return PublicDemoPreEntryOffer(
      projectId: projectId,
      language: PublicDemoClientBook.languageFor(parsed.clientId, parsed.kind),
      requiredYears: parsed.kind.requiredYears,
      languageMonths: skill?.actualExperienceMonths ?? 0,
      monthlyRate: price.$2,
      laborCost: PublicDemoSalary.laborCostFor(salary),
      rawScore: applicant.salesSkillFit,
    );
  }

  /// 入社前の提案で出せない理由（出せるなら null）.
  ///
  /// 取引先の人数枠（[clientCapacity]）は見ない（Owner決定 2026-12-28）:
  /// 最初の取引先は創業メンバー2人で埋まるため、枠を見ると入社前に選べる
  /// 案件がほとんど出ない。案件の募集枠は守る。入社前に決めた人は取引先の
  /// 人数には数えるので、その会社の参画が上限を超えることがある.
  String? preEntryBlockReason(String applicantId, String projectId) {
    final parsed = PublicDemoClientBook.parseId(projectId);
    if (parsed == null) return '取引先の案件ではありません';
    if (parsed.kind == PublicDemoOfferKind.directPrime) {
      return '直契約はLv4の人だけ出せる';
    }
    if (seatsLeft(projectId) <= 0) return projectFullReason(projectId);
    return null;
  }

  /// 入社前の提案の案件を決める（今月の出せる案件だけ）。単価はここで求めた
  /// 値を保存する. 出せないときは何も変えない.
  PublicDemoAggregate selectPreEntryProject(
    String applicantId,
    String projectId,
  ) {
    final offered = projectCandidatesForMonth(
      state.month,
    ).any((c) => c.id == projectId);
    final offer = preEntryOfferFor(applicantId, projectId);
    if (!offered ||
        offer == null ||
        preEntryBlockReason(applicantId, projectId) != null) {
      return this;
    }
    final next = workflow.choosePreEntryProject(
      applicantId,
      projectId: projectId,
      monthlyRate: offer.monthlyRate,
      unexperienced: offer.unexperienced,
    );
    return identical(next, workflow) ? this : _copyWith(workflow: next);
  }

  /// 帳簿の案件に対する [engineerId] の見込み（帳簿の案件でなければ null）.
  /// [padded] を渡すと、盛る／盛らないで出したときの見込み（省くと、今の
  /// 提案のとおり）.
  PublicDemoOfferFit? offerFitFor(
    String engineerId,
    String projectId, {
    bool? padded,
  }) {
    final parsed = PublicDemoClientBook.parseId(projectId);
    final runtime = state.runtimeForOrNull(engineerId);
    if (parsed == null || runtime == null) return null;
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    final humanity = engineer?.interviewProfile.humanity ?? 60;
    // 募集ポジション・分野（2026-12-20）: 案件の単価と分野、技術者の格と分野経験.
    final candidate = PublicDemoSeededProjectGenerator.regenerate(
      runSeed: runSeed,
      projectId: projectId,
    );
    final industry = candidate?.project.industry;
    final currentMonths = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .fold<int>(0, (sum, a) => sum + a.monthsCredited);
    return PublicDemoClientBook.fitFor(
      runtime: runtime,
      humanity: humanity,
      clientId: parsed.clientId,
      kind: parsed.kind,
      trust:
          clientBook.trustOf(parsed.clientId) ??
          PublicDemoClientTrust.firstDeal,
      trustPoints: clientBook.trustOf(parsed.clientId) == null
          ? null
          : clientBook.pointsOf(parsed.clientId),
      // 営業担当がいる月は、通りやすさが少し上がる（リード/チーム案件と同じ）.
      salesRepBonus: PublicDemoSalesRep.proposalBonusIn(
        state,
        month: state.month,
      ),
      officeUpperBandBonus: officeStage.upperBandChanceBonus,
      certTrustBonus: PublicDemoPrivacy.trustBonusIn(management, state.month),
      certUpperBandBonus: PublicDemoPrivacy.upperBandBonusIn(
        management,
        state.month,
      ),
      // 業界ニュース（2026-12-20）: 分野の需要.
      newsChanceBonus: PublicDemoIndustryNews.chanceBonusIn(
        management,
        runSeed,
        state.month,
        PublicDemoClientBook.specialtyFieldFor(parsed.clientId),
      ),
      // 社員パラメータ（2026-12-16）: 技術力・社交性・満足度・勤怠が効く.
      traits: interviewTraitsFor(engineerId, projectId),
      padded: padded ?? clientBook.isPadded(engineerId, projectId),
      declineStrain: clientBook.declineStrain(parsed.clientId, state.month),
      // 客先担当者（2026-12-20）: 関係が深いほど優先して紹介される.
      contactBonus: contacts.proposalBonusOf(parsed.clientId),
      projectPosition: candidate == null
          ? null
          : PublicDemoClientBook.positionFor(
              candidate.id,
              candidate.monthlyRate,
            ),
      engineerPosition: PublicDemoEngineerPosition.ofRuntime(
        runtime,
        currentAssignedMonths: currentMonths,
      ),
      workStyle: candidate == null
          ? null
          : PublicDemoWorkStyle.of(candidate.project.remotePolicy),
      workPreference: workPreferenceFor(engineerId),
      industry: industry,
      industryMonths: industry == null
          ? 0
          : (runtime.industryExperience[industry] ?? 0),
      // 外国籍の仕組み（2026-12-20）: 案件の日本語の要否と、グローバル案件.
      requiredJapaneseLevel: candidate == null
          ? null
          : PublicDemoForeign.requiredJapaneseLevel(
              industry: candidate.project.industry,
              remotePolicy: candidate.project.remotePolicy,
              workCategory: candidate.project.workCategory,
              position: PublicDemoClientBook.positionFor(
                candidate.id,
                candidate.monthlyRate,
              ),
            ),
      globalProject:
          candidate != null &&
          PublicDemoForeign.isGlobalProject(
            projectId: candidate.id,
            industry: candidate.project.industry,
          ),
    );
  }

  /// 入社前提案で [applicantId] を今月出せる案件（[preEntryBlockReason] が
  /// ないもの）. 取引先の人数枠と求める経験年数は見ない（Owner決定
  /// 2026-12-28）. 案件の技術が未経験なら面談の点が下がる.
  List<PublicDemoProjectCandidate> preEntryProjectsFor(String applicantId) {
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null || !applicant.canEnterPreJoinSales) return const [];
    return [
      for (final candidate in projectCandidatesForMonth(state.month))
        if (preEntryBlockReason(applicantId, candidate.id) == null) candidate,
    ];
  }

  /// [preEntryProjectsFor] の単価の幅（円/月、案件一覧と同じ単価）. 出せる
  /// 案件がなければ null.
  (int, int)? preEntryRateRangeFor(String applicantId) {
    final rates = [
      for (final c in preEntryProjectsFor(applicantId))
        quotedRateOf(c.id, c.monthlyRate),
    ]..sort();
    return rates.isEmpty ? null : (rates.first, rates.last);
  }

  /// [preEntryRateRangeFor] が null の理由（出せる案件があれば null）.
  String? preEntryUnavailableReason(String applicantId) {
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null || preEntryProjectsFor(applicantId).isNotEmpty) {
      return null;
    }
    if (!applicant.canEnterPreJoinSales) return '未経験の人は入社前提案の対象外';
    return '今月の案件は募集がすべて満員';
  }

  /// 市場の常駐化（2026-12-24）: 社員・応募者の勤務形態の希望.
  PublicDemoWorkPreference workPreferenceFor(String personId) =>
      PublicDemoWorkPreference.of(
        runSeed: runSeed,
        personId: personId,
        stored: workflow.applicants.where((a) => a.id == personId).firstOrNull,
      );

  /// フルリモート可の会社・案件は応募が集まりやすい: フルリモートの現場で働く
  /// 社員がいれば+20、今月の案件にフルリモートがあれば+10（応募人数の抽選）.
  int get remoteApplicantRollBonus {
    bool isRemote(String? projectId) =>
        projectId != null &&
        PublicDemoWorkStyle.ofProject(runSeed: runSeed, projectId: projectId) ==
            PublicDemoWorkStyle.remote;
    final working = workflow
        .assignedEngineerIds(month: state.month)
        .any(
          (id) => workflow.assignments.any(
            (a) => a.engineerId == id && isRemote(a.projectId),
          ),
        );
    final offered = projectCandidatesForMonth(state.month).any(
      (c) =>
          PublicDemoWorkStyle.of(c.project.remotePolicy) ==
          PublicDemoWorkStyle.remote,
    );
    return (working ? remoteAssignedRollBonus : 0) +
        (offered ? remoteOfferedRollBonus : 0);
  }

  static const int remoteAssignedRollBonus = 20;
  static const int remoteOfferedRollBonus = 10;

  /// スキルシートの「盛り」（2026-12-17）: [engineerId] を [projectId] に
  /// 盛って出しているか.
  bool isPaddedProposal(String engineerId, String projectId) =>
      clientBook.isPadded(engineerId, projectId);

  /// 盛って出した [engineerId] が、上位会社面談で経歴を突っ込まれるか
  /// （盛っていなければ false）.
  bool paddingProbedFor(String engineerId, String projectId) =>
      clientBook.isPadded(engineerId, projectId) &&
      PublicDemoSkillSheetPadding.rollProbe(
        runSeed: runSeed,
        month: state.month,
        engineerId: engineerId,
        projectId: projectId,
      );

  /// 提案を取り下げる（2026-12-17）: 面談前の提案をやめ、営業中に戻す.
  /// 行動もお金もかからない.
  PublicDemoAggregate withdrawProposal(String engineerId) {
    final next = workflow.withdrawProposal(engineerId);
    if (identical(next, workflow)) return this;
    return _copyWith(
      workflow: next,
      state: state.withManagement(
        state.management.copyWith(
          clientBook: clientBook
              .withPadding(engineerId, null)
              .withNegotiation(engineerId, null),
        ),
      ),
    );
  }

  /// 単価交渉（Owner決定 2026-12-18）: 客先面談に合格した人の、提示単価と
  /// 交渉の見込み（帳簿の案件で、まだ受けていないときだけ。ほかは null）.
  PublicDemoNewContractOffer? newContractOfferFor(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage != PublicDemoSalesStage.clientInterviewPassed) {
      return null;
    }
    final projectId = workflow.matchingProposalFor(engineerId)?.projectId;
    final clientId = projectId == null
        ? null
        : PublicDemoClientBook.parseId(projectId)?.clientId;
    if (projectId == null || clientId == null) return null;
    // 本当に客先面談に合格した案件だけ（セーブを書き換えた主張では出さない）.
    final candidate = workflow.offerCandidateFor(engineerId, projectId);
    if (candidate == null ||
        candidate.stage !=
            PublicDemoOfferCandidateStage.clientInterviewPassed ||
        !candidate.hasGenuineInterviewRecord) {
      return null;
    }
    final price = PublicDemoAssignmentPricing.bookContractPrice(
      state: state,
      engineerId: engineerId,
      projectId: projectId,
      withNegotiation: false,
    );
    if (price == null) return null;
    final (tier, offered) = price;
    final trust = clientBook.trustOf(clientId);
    final padded = clientBook.isPadded(engineerId, projectId);
    final repBonus = PublicDemoSalesRep.negotiationBonusIn(
      state,
      month: state.month,
    );
    final String? block;
    if (clientBook.hasNegotiated(engineerId, projectId)) {
      block = 'この案件ではもう交渉した';
    } else if (!PublicDemoRateNegotiation.hasRoom(rate: offered, tier: tier)) {
      block =
          '単価が上限（${PublicDemoRateNegotiation.ceilingFor(tier) ~/ 10000}万円/月）';
    } else if (state.isCloseBlocked || state.salesRemaining <= 0) {
      block = '今月の行動は使い切り（来月回復）';
    } else {
      block = null;
    }
    return PublicDemoNewContractOffer(
      engineerId: engineerId,
      projectId: projectId,
      tier: tier,
      offeredRate: offered,
      raisedRate: PublicDemoRateNegotiation.raisedRate(
        rate: offered,
        tier: tier,
      ),
      chance: PublicDemoRateNegotiation.newContractChance(
        trust: trust ?? PublicDemoClientTrust.firstDeal,
        salesRepBonus: repBonus,
        padded: padded,
        contactBonus: contacts.negotiationBonusOf(clientId),
      ),
      reason: PublicDemoRateNegotiation.reasonLine(
        trust: trust ?? PublicDemoClientTrust.firstDeal,
        salesRep: repBonus > 0,
        padded: padded,
      ),
      blockReason: block,
    );
  }

  /// 単価交渉（2026-12-18）: 提示単価のまま受ける（行動なし）.
  PublicDemoAggregate acceptNewContractOffer(String engineerId) =>
      recordOrder(engineerId);

  /// 単価交渉（2026-12-18）: 単価を交渉して受ける（行動1）. 通れば単価が
  /// +5万円（単価帯の上限+5万円まで）、だめなら単価はそのままで、この契約の
  /// 客先との関係が少し下がる. どちらでも受注は決まる. 交渉できなければ
  /// [this].
  PublicDemoAggregate negotiateNewContractRate(String engineerId) {
    final offer = newContractOfferFor(engineerId);
    if (offer == null || !offer.canNegotiate) return this;
    final won = PublicDemoRateNegotiation.rollNewContract(
      runSeed: runSeed,
      month: state.month,
      engineerId: engineerId,
      projectId: offer.projectId,
      chance: offer.chance,
    );
    return _copyWith(
      state: state.useSalesSlot().withManagement(
        state.management.copyWith(
          clientBook: clientBook.withNegotiation(
            engineerId,
            offer.projectId,
            won: won,
          ),
        ),
      ),
    ).recordOrder(engineerId);
  }

  /// 合格オファー（Owner決定 2026-12-19）: 月末の自動決定はしない。オファーを
  /// 持つ人は、月を進める前に自分で参画先を選ぶ強制イベント（joinOffer）を
  /// 通す（すべて断ることも選べる）.
  PublicDemoAggregate _acceptUndecidedOffers() => this;

  /// 締めのときに、まだ面談前の提案（帳簿の案件）を取り下げる. 提案中の
  /// まま来月へ持ち越さない（2026-12-17）.
  PublicDemoAggregate _withdrawUnheardProposals() {
    var next = this;
    for (final engineer in workflow.engineers) {
      if (engineer.stage != PublicDemoSalesStage.introduced) continue;
      final projectId = workflow.matchingProposalFor(engineer.id)?.projectId;
      if (projectId == null ||
          !PublicDemoClientBook.isBookProjectId(projectId)) {
        continue;
      }
      next = next.withdrawProposal(engineer.id);
    }
    return next;
  }

  /// 提案中の帳簿の案件の見込み（なければ null）.
  PublicDemoOfferFit? proposedOfferFitFor(String engineerId) {
    final projectId = workflow.matchingProposalFor(engineerId)?.projectId;
    if (projectId == null) return null;
    return offerFitFor(engineerId, projectId);
  }

  /// 面談ミニゲーム（2026-12-17）: 提案中の帳簿の案件の面談を組み立てる.
  /// [partner] が false なら客先面談（同席できない）。帳簿の案件でなければ
  /// null.
  PublicDemoInterviewPlan? interviewPlanFor(
    String engineerId, {
    required bool partner,
    bool attended = true,
  }) {
    final projectId = workflow.matchingProposalFor(engineerId)?.projectId;
    if (projectId == null) return null;
    final fit = offerFitFor(engineerId, projectId);
    if (fit == null) return null;
    final name =
        workflow.engineers.where((e) => e.id == engineerId).firstOrNull?.name ??
        engineerId;
    return PublicDemoInterviewPlan.build(
      runSeed: runSeed,
      month: state.month,
      engineerId: engineerId,
      engineerName: name,
      projectId: projectId,
      fit: fit,
      traits: traitsOf(engineerId),
      partner: partner,
      attended: attended,
      probed: partner && paddingProbedFor(engineerId, projectId),
      // 客先の結果は、上位会社面談の手応え（保存済みの点）で補正する.
      partnerScore: partner ? null : _partnerScoreOf(engineerId),
      experience: _interviewExperienceOf(engineerId, fit.language),
    );
  }

  /// 面談のセリフに使う、本人の実際の経験（盛った分は含めない）.
  PublicDemoInterviewExperience _interviewExperienceOf(
    String engineerId,
    ProgrammingLanguage language,
  ) {
    final runtime = state.runtimeForOrNull(engineerId);
    if (runtime == null) return const PublicDemoInterviewExperience();
    final skills =
        [
          for (final entry in runtime.languageSkills.entries)
            if (entry.value.actualExperienceMonths > 0) entry,
        ]..sort(
          (a, b) => b.value.actualExperienceMonths.compareTo(
            a.value.actualExperienceMonths,
          ),
        );
    final held = runtime.languageSkills[language]?.actualExperienceMonths ?? 0;
    final longest = skills.firstOrNull;
    return PublicDemoInterviewExperience(
      projectLanguageMonths: held,
      otherLanguage: held > 0 || longest == null
          ? null
          : PublicDemoClientBook.languageLabel(longest.key),
      totalMonths: max(
        runtime.totalItExperienceMonths,
        longest?.value.actualExperienceMonths ?? 0,
      ),
    );
  }

  /// 客先面談の結果を受ける前の、上位会社面談の手応え（保存済みの点から戻す）.
  /// 上位面談に合格して客先の結果待ちでなければ null.
  int? partnerInterviewGaugeFor(String engineerId) {
    final score = _partnerScoreOf(engineerId);
    final projectId = workflow.matchingProposalFor(engineerId)?.projectId;
    if (score == null || projectId == null) return null;
    return PublicDemoInterviewPlan.partnerGaugeFromScore(
      partnerScore: score,
      roll: PublicDemoInterviewPlan.partnerRollFor(
        runSeed: runSeed,
        month: state.month,
        engineerId: engineerId,
        projectId: projectId,
      ),
    );
  }

  /// 客先判定の理由（2026-12-21）: 客先面談の結果を受ける前に、何が判定に
  /// 効いたかを短い文で返す（上位面談の手応え・案件の厳しさ・担当の型）.
  /// 帳簿の案件でなければ空.
  List<String> clientJudgementLinesFor(String engineerId) {
    final plan = interviewPlanFor(engineerId, partner: false, attended: false);
    if (plan == null) return const [];
    // 結果を受けるときの判定（[bookInterviewRunFor]）と同じ進行から合否を
    // 出し、手応えの文も理由もその合否にそろえる.
    final run = bookInterviewRunFor(engineerId, partner: false);
    if (run == null) return const [];
    final passed = run.passed!;
    final lines = <String>[];
    final score = _partnerScoreOf(engineerId);
    final projectId = workflow.matchingProposalFor(engineerId)?.projectId;
    if (score != null && projectId != null) {
      final gauge = PublicDemoInterviewPlan.partnerGaugeFromScore(
        partnerScore: score,
        roll: PublicDemoInterviewPlan.partnerRollFor(
          runSeed: runSeed,
          month: state.month,
          engineerId: engineerId,
          projectId: projectId,
        ),
      );
      final bonus = PublicDemoInterviewPlan.clientBonusFor(gauge);
      lines.add(
        bonus >= 2
            ? (passed
                  ? '上位面談の手応え$gaugeがよく、客先の印象を押し上げた'
                  : '上位面談の手応え$gaugeはよかったが、客先の判定には届かなかった')
            : bonus <= -2
            ? (passed
                  ? '上位面談の手応え$gaugeはぎりぎりだったが、客先は通した'
                  : '上位面談の手応え$gaugeがぎりぎりで、客先は慎重だった')
            : '上位面談の手応え$gaugeは並。客先の印象は動かず',
      );
    }
    for (final f in run.reasonFactors) {
      lines.add(f.text);
    }
    return lines;
  }

  /// 帳簿の案件の面談の進行（合否を決める唯一の計算）. 記録
  /// （[_recordBookInterview]）も、画面に出す理由も、これを使う. [moves] が
  /// 足りない分は一番よい振る舞い. 帳簿の案件でなければ null.
  PublicDemoInterviewRun? bookInterviewRunFor(
    String engineerId, {
    required bool partner,
    bool attended = true,
    List<PublicDemoInterviewMove>? moves,
  }) {
    final plan = interviewPlanFor(
      engineerId,
      partner: partner,
      attended: partner && attended,
    );
    if (plan == null) return null;
    final best = plan.bestMoves;
    return plan.play([
      ...?moves?.take(plan.questions.length),
      for (var i = moves?.length ?? 0; i < plan.questions.length; i++) best[i],
    ]);
  }

  int? _partnerScoreOf(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null ||
        engineer.stage != PublicDemoSalesStage.partnerInterviewPassed) {
      return null;
    }
    return engineer.lastInterviewScore;
  }

  /// 帳簿の案件で面談する（上位会社＝同席なら行動1、客先＝行動なし）.
  /// 面談ミニゲーム（2026-12-17）: 3問の振る舞い [moves] で合否が決まる
  /// （null なら一番よい振る舞い。同席しなければ本人がそのまま答える）.
  PublicDemoAggregate _recordBookInterview({
    required PublicDemoEngineerSales engineer,
    required PublicDemoInterviewType type,
    required String projectId,
    required PublicDemoOfferFit fit,
    bool attended = true,
    List<PublicDemoInterviewMove>? moves,
  }) {
    final partner = type == PublicDemoInterviewType.partner;
    final withPresident = partner && attended;
    final run = bookInterviewRunFor(
      engineer.id,
      partner: partner,
      attended: withPresident,
      moves: moves,
    )!;
    final passed = run.passed!;
    var next = _copyWith(
      state: withPresident ? state.useSalesSlot() : state,
      workflow: workflow.applyBookInterviewResult(
        engineerId: engineer.id,
        type: type,
        passed: passed,
        score: run.effectiveRate,
        projectId: projectId,
      ),
    );
    // 社員パラメータ（2026-12-16）: 面談同席で社交性と提案力が分かる.
    if (withPresident) next = next._revealOnAttendance(engineer.id);
    if (!passed) {
      next = next._withBook(
        next.clientBook
            .withFailure(
              engineerId: engineer.id,
              projectId: projectId,
              month: state.month,
            )
            // 合格オファー（2026-12-19）: 別の案件の印（保持中のオファーの
            // 盛り・期待値）は、この案件が見送られても消さない.
            .withPadding(
              engineer.id,
              next.clientBook.isPadded(engineer.id, projectId)
                  ? null
                  : next.clientBook.paddedSkillSheets[engineer.id],
            )
            .withLoweredRate(
              engineer.id,
              next.clientBook.isRateLowered(engineer.id, projectId)
                  ? null
                  : next.clientBook.loweredRates[engineer.id],
            )
            .withNegotiation(
              engineer.id,
              next.clientBook.hasNegotiated(engineer.id, projectId)
                  ? null
                  : (next.clientBook.negotiatedRates[engineer.id] ??
                        next.clientBook.failedNegotiations[engineer.id]),
              won: next.clientBook.negotiatedRates.containsKey(engineer.id),
            ),
      );
    } else if (run.rateLowered) {
      next = next._withBook(
        next.clientBook.withLoweredRate(engineer.id, projectId),
      );
    }
    // 営業の成績（2026-12-20）: 面談の通過・単価交渉の成功.
    if (passed) {
      final m = PublicDemoSalesReview.credit(
        next.state.management,
        month: state.month,
        kind: PublicDemoSalesCredit.pass,
      );
      next = next._copyWith(state: next.state.withManagement(m));
    }
    return next;
  }

  /// 面談ミニゲームの合否を帳簿の見込みで決めるときの基準（帳簿の案件で
  /// なければ null で、これまでどおり）.
  int? _bookStepRateFor(
    String engineerId,
    String projectId, {
    required bool partner,
  }) {
    final fit = offerFitFor(engineerId, projectId);
    if (fit == null) return null;
    return partner ? fit.stepRate : fit.clientStepRate;
  }

  /// 面談ミニゲームで落ちたとき、帳簿に残す.
  PublicDemoAggregate _rememberFailureIfAny(
    String engineerId,
    String projectId,
  ) {
    if (!PublicDemoClientBook.isBookProjectId(projectId)) return this;
    final stage = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull
        ?.stage;
    if (stage != PublicDemoSalesStage.partnerInterviewFailed &&
        stage != PublicDemoSalesStage.clientInterviewFailed) {
      return this;
    }
    return _withBook(
      clientBook.withFailure(
        engineerId: engineerId,
        projectId: projectId,
        month: state.month,
      ),
    );
  }

  /// 受注したら、その取引先は顔なじみになる.
  PublicDemoAggregate _rememberOrderIfAny(String engineerId) {
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null || engineer.stage != PublicDemoSalesStage.ordered) {
      return this;
    }
    final projectId =
        engineer.genuineInterviewProjectId ??
        workflow.matchingProposalFor(engineerId)?.projectId;
    final parsed = projectId == null
        ? null
        : PublicDemoClientBook.parseId(projectId);
    if (parsed == null) {
      if (clientBook.hasOrdered(engineerId)) return this;
      return _withBook(
        clientBook.copyWith(
          orderedEngineerIds: [...clientBook.orderedEngineerIds, engineerId],
        ),
      );
    }
    final before = clientBook.trustOf(parsed.clientId);
    final booked = clientBook.withOrder(
      engineerId: engineerId,
      clientId: parsed.clientId,
    );
    var m = state.management.copyWith(clientBook: booked);
    // 営業の成績（2026-12-20）: 参画決定と、取引先の信頼度の上昇.
    m = PublicDemoSalesReview.credit(
      m,
      month: state.month,
      kind: PublicDemoSalesCredit.placement,
    );
    if (before != booked.trustOf(parsed.clientId)) {
      m = PublicDemoSalesReview.credit(
        m,
        month: state.month,
        kind: PublicDemoSalesCredit.trust,
      );
    }
    return _copyWith(state: state.withManagement(m));
  }

  // -------------------------------------------------------------------------
  // 新規開拓
  // -------------------------------------------------------------------------

  /// 開拓の月末ごとの進み（営業担当がいると増える）.
  int get prospectPace =>
      1 + PublicDemoSalesRep.developmentBonusIn(state, month: state.month);

  /// 開拓が開通するまでに、月末の締めをあと何回迎えるか. 開拓中でなければ、
  /// 今月始めた場合の回数（始めた月の月末から進む）.
  int get prospectClosesToOpen {
    final left =
        PublicDemoClientBook.prospectGoal -
        (clientBook.prospect?.progress ?? 0);
    return left <= 0 ? 0 : (left / prospectPace).ceil();
  }

  /// 開拓が開通する月（その月末の締めで取引が始まる。その会社の案件に
  /// 提案できるのは翌月から）. 開拓中でなければ、今月始めた場合.
  int get prospectOpenMonth => state.month + prospectClosesToOpen - 1;

  /// 開拓が、終わりの月までに開通できるか（Owner決定 2026-12-21）. 開通に
  /// 間に合わない開拓は、開拓中と表示されたまま取引が始まらない状態になるので、
  /// 始められない. 年度末から次の年へ進める遊び方は、年をまたいで開通できる.
  // [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
  bool get prospectOpensInTime =>
      state.playMode.canContinueAfterYearEnd ||
      prospectOpenMonth <= state.runEndMonth;

  /// 今月を含めて、プレイの終わりの月末まであと何回の締めがあるか.
  int get prospectMonthsToRunEnd {
    final left = state.runEndMonth - state.month + 1;
    return left < 0 ? 0 : left;
  }

  /// 開拓した会社の案件に提案できる最初の月（開通の翌月）. 画面で開拓の月を
  /// 出すときは、開通の月ではなくこの月にそろえる（2027-01-01 朝テストプレイ:
  /// 「7月末に開通」と「8月から提案できる」の2つの月が並んでいた）.
  int get prospectProposableMonth => prospectOpenMonth + 1;

  /// 「8月から提案できる」. 開通が最後の月で、提案できる月が残らないときは
  /// その旨を書く.
  // [体験版1年制限] docs/TRIAL_BUILD_SWITCHES.md
  String get prospectProposableLabel =>
      state.playMode.canContinueAfterYearEnd ||
          prospectProposableMonth <= state.runEndMonth
      ? '${publicDemoMonthLabel(prospectProposableMonth)}から提案できる'
      : '提案できる月がない';

  /// 開拓中の会社が、終わりの月までに開通しないときの知らせ（開通できる、
  /// または開拓中でなければ null）.
  String? get prospectStallNote {
    final prospect = clientBook.prospect;
    if (prospect == null || prospectOpensInTime) return null;
    return '${PublicDemoCompanyCatalog.nameOf(prospect.clientId)}の開拓は'
        '終了に間に合わない（提案できる月がない）';
  }

  /// 開通の条件を1行で（開拓の判断シート・取引先の画面で共通）.
  String get prospectConditionLine {
    const goal = PublicDemoClientBook.prospectGoal;
    final rep = prospectPace > 1;
    return '月末ごとに進み$prospectPace${rep ? '（営業担当）' : ''}、'
        '$goalたまると開通し、翌月からその会社の案件に提案できる'
        '（最短${(goal / prospectPace).ceil()}か月後）';
  }

  /// 新規開拓を始められない理由（始められるなら null）.
  String? prospectBlockReason() {
    if (!clientBook.hasOrdered(PublicDemoClientBook.firstEngineerId) &&
        !satoExhaustedThisMonth &&
        workflow.engineers.any(
          (e) => e.id == PublicDemoClientBook.firstEngineerId,
        )) {
      return '佐藤健が参画すると開拓できる';
    }
    if (clientBook.prospect != null) return '開拓中の会社がある';
    if (prospectCandidates.isEmpty) return '開拓できる会社が残っていない';
    if (!state.fiscalYearCompleted && !prospectOpensInTime) {
      return '終了までに開通しない（開通に$prospectClosesToOpenか月・'
          '終了まであと$prospectMonthsToRunEndか月）';
    }
    if (state.fiscalYearCompleted || state.salesRemaining <= 0) {
      return '今月の行動は使い切り（来月回復）';
    }
    return null;
  }

  bool get canStartProspecting => prospectBlockReason() == null;

  /// 開拓の候補（具体的な会社名。2026-12-20）. 取引のない上位会社と、
  /// 開いていればBP協力会社（信頼度の低い順）。画面に収まるよう最大5社.
  List<PublicDemoCompanyProfile> get prospectCandidates {
    final uppers = [
      for (final id in PublicDemoClientBook.clientOrder)
        if (!clientBook.trust.containsKey(id))
          ?PublicDemoCompanyCatalog.byId(id),
    ];
    final partners = partnerUnlocked
        ? ([...PublicDemoCompanyCatalog.partners]..sort(
            (a, b) =>
                clientBook.pointsOf(a.id).compareTo(clientBook.pointsOf(b.id)),
          ))
        : <PublicDemoCompanyProfile>[];
    final partnerCount = partners.isEmpty ? 0 : (uppers.length >= 4 ? 1 : 2);
    final upperCount =
        5 - (partners.length < partnerCount ? partners.length : partnerCount);
    return [
      ...uppers.take(upperCount),
      ...partners.take(partnerCount),
    ].take(5).toList();
  }

  /// 開拓する会社を名前で指定して始める（行動1）.
  PublicDemoAggregate startProspectingCompany(String clientId) {
    if (!canStartProspecting) return this;
    final company = prospectCandidates
        .where((c) => c.id == clientId)
        .firstOrNull;
    if (company == null) return this;
    final type = switch (company.upperType) {
      PublicDemoCompanyUpperType.premium => PublicDemoProspectType.premium,
      PublicDemoCompanyUpperType.team => PublicDemoProspectType.team,
      _ => PublicDemoProspectType.easy,
    };
    return _copyWith(
      state: state.useSalesSlot().withManagement(
        state.management.copyWith(
          clientBook: clientBook.copyWith(
            prospect: PublicDemoProspect(
              type: type,
              clientId: clientId,
              startedMonth: state.month,
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 初回だけ強制のイベント（Owner決定 2026-12-19）
  // -------------------------------------------------------------------------

  /// 初回の問いにもう答えたか。「しない」と答えた場合も含む。この機能より前の
  /// セーブは、すでに新規開拓を始めた／求人を出した人なら答え済みとみなす
  /// （あとから強制で聞き直さない）.
  bool firstAskAnswered(PublicDemoFirstAsk ask) {
    if (state.management.hasAnswered(ask)) return true;
    return switch (ask) {
      PublicDemoFirstAsk.clients =>
        clientBook.prospect != null || clientBook.trust.length > 1,
      PublicDemoFirstAsk.recruitment =>
        state.recruitmentMediumUsedMonth != null,
    };
  }

  /// 初回の問いに答えた、と記録する（セーブに残る）.
  PublicDemoAggregate answerFirstAsk(PublicDemoFirstAsk ask) {
    final management = state.management;
    if (management.hasAnswered(ask)) return this;
    return _copyWith(
      state: state.withManagement(
        management.copyWith(firstAsks: [...management.firstAsks, ask.name]),
      ),
    );
  }

  /// 新規開拓を始める（行動1）。進みは月末に1つ
  /// たまり（営業担当がいれば3つ）、[PublicDemoClientBook.prospectGoal] で取引先が増える.
  PublicDemoAggregate startProspecting(PublicDemoProspectType type) {
    if (!canStartProspecting) return this;
    final clientId = clientBook.clientForProspect(type);
    if (clientId == null) return this;
    return _copyWith(
      state: state.useSalesSlot().withManagement(
        state.management.copyWith(
          clientBook: clientBook.copyWith(
            prospect: PublicDemoProspect(
              type: type,
              clientId: clientId,
              startedMonth: state.month,
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // 研修・募集の開く条件
  // -------------------------------------------------------------------------

  /// 研修が開いているか: 5月以降、面談で落ちた直後か、2か月以上待機した人.
  bool trainingUnlockedFor(String engineerId) {
    if (state.month < 5) return false;
    final failed = clientBook.lastFailMonth[engineerId];
    if (failed != null && failed >= state.month - 1) return true;
    return (clientBook.idleMonths[engineerId] ?? 0) >= 2;
  }

  /// 研修で経験を埋める技術: 直前に落ちた案件の技術（なければ得意な技術）.
  ProgrammingLanguage trainingLanguageFor(String engineerId) {
    final primary =
        state.runtimeForOrNull(engineerId)?.primaryLanguage ??
        ProgrammingLanguage.java;
    final failed = clientBook.lastFailMonth[engineerId];
    final proposal = workflow.matchingProposalFor(engineerId)?.projectId;
    final parsed = proposal == null
        ? null
        : PublicDemoClientBook.parseId(proposal);
    if (failed != null && failed >= state.month - 1 && parsed != null) {
      return PublicDemoClientBook.languageFor(parsed.clientId, parsed.kind);
    }
    return primary;
  }

  /// 募集が開いているか: 5月以降、創業メンバー2人とも参画した後.
  bool get recruitmentUnlocked {
    if (state.month < 5) return false;
    for (final id in const ['eng-01', 'eng-02']) {
      final present = workflow.engineers.any((e) => e.id == id);
      if (present && !clientBook.hasOrdered(id)) return false;
    }
    return true;
  }

  // -------------------------------------------------------------------------
  // 履歴書と面談で分かること
  // -------------------------------------------------------------------------

  /// 応募者 [applicantId] の履歴書。面談（行動1）の後は、人柄と給与交渉の
  /// 余地も分かる. 応募者でなければ null.
  PublicDemoApplicantResume? resumeFor(String applicantId) {
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return null;
    final runtime = _runtimeForJoined(applicant, state.runSeed);
    final skill = runtime.languageSkills[runtime.primaryLanguage];
    final summary = applicant.resumeSummary;
    final slash = summary.lastIndexOf(' / ');
    final interviewed = applicant.hasBeenInterviewed;
    // 採用面談ミニゲーム（2026-12-18）: 記録がある人は、聞き方で分かった
    // ことだけを出す（記録のない面談済みの人は、従来どおり全部分かる）.
    final run = interviewed ? hiringRunFor(applicantId) : null;
    if (run != null) {
      final character = run.clarityOf(PublicDemoHiringTopic.character);
      final salary = run.clarityOf(PublicDemoHiringTopic.salary);
      final clear = salary == PublicDemoHiringClarity.clear;
      return PublicDemoApplicantResume(
        applicantId: applicant.id,
        name: applicant.name,
        careerMonths: applicant.experienceMonths,
        language: runtime.primaryLanguage,
        languageMonths: skill?.displayedExperienceMonths ?? 0,
        requestedMonthlySalary: applicant.requestedMonthlySalary,
        previousAnnualIncome: applicant.previousAnnual,
        selfPr: slash < 0 ? summary : summary.substring(slash + 3),
        workPreference: workPreferenceFor(applicant.id),
        interviewed: interviewed,
        impression: switch (character) {
          PublicDemoHiringClarity.none => null,
          PublicDemoHiringClarity.faint =>
            applicant.interviewScore >= 75
                ? '明るそうな人'
                : applicant.interviewScore >= 60
                ? '落ち着いていそうな人'
                : '口数が少なそうな人',
          PublicDemoHiringClarity.clear =>
            applicant.interviewScore >= 75
                ? '受け答えが明るく、客先でも好かれそう'
                : applicant.interviewScore >= 60
                ? '真面目で落ち着いている'
                : '口数が少なく、客先の面談は練習が要りそう',
        },
        salaryRoom: clear
            ? _roomOf(
                applicant,
                PublicDemoHiringInterview.lowestAcceptingAnnual(
                  run.subject,
                  run.rapportStep,
                ),
              )
            : null,
        acceptsRequested:
            !clear ||
            PublicDemoHiringInterview.scoreAtAnnual(
                  run.subject,
                  applicant.requestedAnnual,
                  run.rapportStep,
                ) >=
                PublicDemoHiringInterview.acceptScore,
        salaryHint: salary == PublicDemoHiringClarity.faint
            ? PublicDemoHiringInterview.salaryLine(
                run,
                salary,
              )?.replaceFirst('給与 ', '')
            : null,
      );
    }
    var room = 0;
    if (interviewed) {
      for (final step in const [30000, 20000, 10000]) {
        final lowered = applicant.requestedMonthlySalary - step;
        if (lowered <= 0) continue;
        if (PublicDemoSalaryOfferEvaluator.evaluate(
          applicant: applicant,
          offeredMonthlySalary: lowered,
        ).accepted) {
          room = step;
          break;
        }
      }
    }
    return PublicDemoApplicantResume(
      applicantId: applicant.id,
      name: applicant.name,
      careerMonths: applicant.experienceMonths,
      language: runtime.primaryLanguage,
      languageMonths: skill?.displayedExperienceMonths ?? 0,
      requestedMonthlySalary: applicant.requestedMonthlySalary,
      previousAnnualIncome: applicant.previousAnnual,
      selfPr: slash < 0 ? summary : summary.substring(slash + 3),
      workPreference: workPreferenceFor(applicant.id),
      interviewed: interviewed,
      impression: !interviewed
          ? null
          : applicant.interviewScore >= 75
          ? '受け答えが明るく、客先でも好かれそう'
          : applicant.interviewScore >= 60
          ? '真面目で落ち着いている'
          : '口数が少なく、客先の面談は練習が要りそう',
      salaryRoom: interviewed ? room : null,
      acceptsRequested:
          !interviewed ||
          PublicDemoSalaryOfferEvaluator.evaluate(
            applicant: applicant,
            offeredMonthlySalary: applicant.requestedMonthlySalary,
          ).accepted,
    );
  }

  // -------------------------------------------------------------------------
  // 月末
  // -------------------------------------------------------------------------

  /// 月末の帳簿: 開拓の進み・待機の月数・応募者の辞退（他社へ）.
  PublicDemoAggregate _closeClientBook({
    required int closedMonth,
    required Set<String> assignedInClosedMonth,
  }) {
    final idle = <String>[];
    final busy = <String>[];
    for (final engineer in workflow.engineers) {
      if (assignedInClosedMonth.contains(engineer.id) ||
          engineer.stage == PublicDemoSalesStage.ordered ||
          // 営業へ配置転換した社員は待機に数えない.
          state.management.isTransferredToSales(engineer.id) ||
          // 自社開発に回っている社員も、待機に数えない（2026-12-21）.
          isInHouseDeveloper(engineer.id)) {
        busy.add(engineer.id);
      } else {
        idle.add(engineer.id);
      }
    }
    final result = clientBook.closeMonth(
      closedMonth: closedMonth,
      idleEngineerIds: idle,
      busyEngineerIds: busy,
      salesDevelopmentBonus: PublicDemoSalesRep.developmentBonusIn(
        state,
        month: closedMonth,
      ),
    );
    var management = state.management.copyWith(clientBook: result.book);
    final added = result.newClientId;
    if (added != null) {
      management = PublicDemoSalesReview.credit(
        management,
        month: closedMonth,
        kind: PublicDemoSalesCredit.prospect,
      );
      final name = PublicDemoCompanyCatalog.nameOf(added);
      final partner = PublicDemoCompanyCatalog.isPartnerId(added);
      management = management.withEvent(
        PublicDemoManagementEvent(
          month: closedMonth,
          kind: PublicDemoManagementEventKind.story,
          text: partner
              ? '新規開拓：$nameとの関係が深まった（信頼度${result.book.pointsOf(added)}）'
              : '新規開拓：$nameと取引が始まった（信頼度${result.book.pointsOf(added)}）',
        ),
      );
    }
    var next = _copyWith(state: state.withManagement(management));
    // 面接しなかった応募者は、応募の翌月末で他社に決まる.
    for (final applicant in next.workflow.applicants) {
      if (applicant.hasJoined) continue;
      if (applicant.stage != PublicDemoApplicantStage.applied &&
          applicant.stage != PublicDemoApplicantStage.resumeReviewed) {
        continue;
      }
      final applied = clientBook.appliedMonthOf(applicant.id);
      if (applied == null || closedMonth < applied + 1) continue;
      var reviewed = next;
      if (applicant.stage == PublicDemoApplicantStage.applied) {
        reviewed = reviewed.reviewResume(applicant.id);
      }
      final rejected = reviewed.rejectApplicant(applicant.id);
      if (identical(rejected, reviewed)) continue;
      next = rejected._copyWith(
        state: rejected.state.withManagement(
          rejected.state.management.withEvent(
            PublicDemoManagementEvent(
              month: closedMonth,
              kind: PublicDemoManagementEventKind.story,
              text: PublicDemoClientBook.lostToOtherLine(applicant.name),
            ),
          ),
        ),
      );
    }
    return next._closeHeldApplicants(closedMonth);
  }

  /// 面接のあと返事を保留した応募者は、応募から2か月目の月末で他社に決まる
  /// （Owner決定 2026-12-21: 10年テストプレイで、保留した応募者が17か月残って
  /// 採用の判断が詰まった）. 面接は応募の月か翌月に受けるので、面接から
  /// 1〜2か月で流れる. 営業の応募者も同じ.
  PublicDemoAggregate _closeHeldApplicants(int closedMonth) {
    var next = this;
    for (final applicant in workflow.applicants) {
      if (applicant.hasJoined ||
          applicant.stage != PublicDemoApplicantStage.interviewed) {
        continue;
      }
      final applied = next.clientBook.appliedMonthOf(applicant.id);
      if (applied == null) {
        // 応募の月が記録にない人（出来事で来た人・前のセーブ）は、今月末から
        // 数え始める（いつまでも残らない）.
        final book = next.clientBook;
        next = next._withBook(
          book.copyWith(
            appliedMonths: {...book.appliedMonths, applicant.id: closedMonth},
          ),
        );
        continue;
      }
      if (closedMonth < applied + PublicDemoClientBook.heldApplicantMonths) {
        continue;
      }
      final rejected = next.rejectApplicant(applicant.id);
      if (identical(rejected, next)) continue;
      next = rejected._withStoryEvent(
        closedMonth,
        PublicDemoClientBook.lostToOtherLine(applicant.name),
      );
    }
    final sales = next.management.salesApplicant;
    if (sales != null) {
      final limit = sales.interviewed
          ? PublicDemoClientBook.heldApplicantMonths
          : 1;
      if (closedMonth >= sales.appliedMonth + limit) {
        next = next
            ._copyWith(
              state: next.state.withManagement(
                next.management.copyWith(clearSalesApplicant: true),
              ),
            )
            ._withStoryEvent(
              closedMonth,
              PublicDemoClientBook.lostToOtherLine(sales.name, sales: true),
            );
      }
    }
    return next;
  }

  PublicDemoAggregate _withStoryEvent(int month, String text) => _copyWith(
    state: state.withManagement(
      management.withEvent(
        PublicDemoManagementEvent(
          month: month,
          kind: PublicDemoManagementEventKind.story,
          text: text,
        ),
      ),
    ),
  );

  /// 受けてくれる一番低い年収 [lowest] を、希望月給からいくら下げられるか
  /// （円・1万円単位の月給換算。0 なら下げられない）に直す.
  static int _roomOf(PublicDemoApplicant applicant, int? lowest) {
    if (lowest == null) return 0;
    final drop = applicant.requestedAnnual - lowest;
    if (drop <= 0) return 0;
    return drop ~/ PublicDemoAnnualIncome.totalMonths ~/ 10000 * 10000;
  }
}

/// 受注の表示で使う文言.
abstract final class PublicDemoOrderDisplay {
  /// 取引先がどこか分からない参画・受注の表示（2026-12-27）.
  static const String unknownClientLabel = '取引先の記録なし';
}
