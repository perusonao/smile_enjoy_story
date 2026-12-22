part of 'public_demo_aggregate.dart';

/// 育成とエピソード（Owner決定 2026-12-18、パワプロ・ファイプロ風の第2弾）の操作.
///
/// - 能力の成長: 特訓／自習支援・社員の物語・教育方針で成長ポイントが貯まり、
///   100で1段（低→中→高）上がる。上がった瞬間は出来事に残す.
/// - 社員の物語: 月末の締めで来月の物語を抽選（1か月に1件まで）。選ばなくても
///   何も悪いことは起きない（機会を逃すだけ）.
/// - 参考要素: 専門適性・契約の質・待遇要求（Software Inc.）、契約延長の時期・
///   給与構造・BP試用・スカウティング（Football Manager）、隠れステータス・
///   職種変更・教育（ゲーム発展国++）.
extension PublicDemoNurtureCommands on PublicDemoAggregate {
  PublicDemoNurture get nurture => management.nurture;

  PublicDemoAggregate _withNurture(
    PublicDemoNurture next, {
    PublicDemoState? base,
    PublicDemoManagementState? managed,
  }) => _copyWith(
    state: (base ?? state).withManagement(
      (managed ?? management).copyWith(nurture: next),
    ),
  );

  bool _isOnRoster(String engineerId) =>
      workflow.engineers.any((e) => e.id == engineerId);

  int _scaledCost(int base) => (base * _troubleScalePercent / 100).round();

  /// 育成の対象にできるパラメータ（素行・勤怠・健康は出来事でしか動かない）.
  static const List<PublicDemoTrait> trainableTraits = [
    PublicDemoTrait.techDev,
    PublicDemoTrait.techInfra,
    PublicDemoTrait.techOps,
    PublicDemoTrait.sociability,
    PublicDemoTrait.proposal,
    PublicDemoTrait.negotiation,
    PublicDemoTrait.patience,
    PublicDemoTrait.ambition,
  ];

  // ---- 成長の見える化 ----

  /// [trait] の成長（元の帯・今の帯・次の段までの進み）.
  PublicDemoGrowthView growthViewOf(String engineerId, PublicDemoTrait trait) =>
      PublicDemoGrowth.view(
        baseTraitsOf(engineerId).bandOf(trait),
        nurture.pointsOf(engineerId, trait),
      );

  /// 元の帯から合計で何段上がったか.
  int growthStepsOf(String engineerId) =>
      nurture.stepsOf(engineerId, baseTraitsOf(engineerId));

  /// 隠れステータスの真の値.
  PublicDemoHiddenLevel hiddenLevelOf(
    String engineerId,
    PublicDemoHiddenStat stat,
  ) => PublicDemoHidden.levelOf(
    runSeed: runSeed,
    engineerId: engineerId,
    stat: stat,
  );

  /// その人の専門（職種変更で決めた技術、なければ一番高い技術）.
  PublicDemoTrait specialtyOf(String engineerId) {
    final chosen = nurture.specialties[engineerId];
    if (chosen != null) return chosen;
    final traits = traitsOf(engineerId);
    var best = PublicDemoTrait.techDev;
    for (final trait in const [
      PublicDemoTrait.techDev,
      PublicDemoTrait.techInfra,
      PublicDemoTrait.techOps,
    ]) {
      if (publicDemoBandIndex(traits.bandOf(trait)) >
          publicDemoBandIndex(traits.bandOf(best))) {
        best = trait;
      }
    }
    return best;
  }

  /// 専門適性: 案件の種類ごとの技術の帯.
  Map<PublicDemoProjectCategory, PublicDemoTraitBand> specialtyFitOf(
    String engineerId,
  ) {
    final traits = traitsOf(engineerId);
    return {
      for (final category in PublicDemoProjectCategory.values)
        category: traits.bandOf(category.trait),
    };
  }

  /// この月に育成を受けたか.
  bool trainedThisMonth(String engineerId) =>
      nurture.trainedMonths[engineerId] == state.month;

  // ---- 相性・指導役 ----

  /// 二人の相性（真の値）.
  PublicDemoCompat compatOf(String a, String b) =>
      PublicDemoCompat.of(traitsOf(a), traitsOf(b));

  /// 相性を画面に出してよいか（社交性・忍耐力が二人とも分かっている）.
  bool compatIsKnown(String a, String b) {
    bool known(String id) {
      final k = traitKnowledgeOf(id);
      return k.clarityOf(PublicDemoTrait.sociability) != null &&
          k.clarityOf(PublicDemoTrait.patience) != null;
    }

    return known(a) && known(b);
  }

  /// [engineerId] が [trait] を教わる指導役の候補（その技術が自分より上の人）.
  /// 相性のよい順.
  List<String> mentorCandidatesFor(String engineerId, PublicDemoTrait trait) {
    final mine = publicDemoBandIndex(traitsOf(engineerId).bandOf(trait));
    final result = <String>[
      for (final e in workflow.engineers)
        if (e.id != engineerId &&
            !management.isTransferredToSales(e.id) &&
            publicDemoBandIndex(traitsOf(e.id).bandOf(trait)) > mine)
          e.id,
    ];
    result.sort(
      (a, b) => compatOf(
        engineerId,
        b,
      ).factor.compareTo(compatOf(engineerId, a).factor),
    );
    return result;
  }

  // ---- 特訓・自習支援 ----

  int trainingCostOf(PublicDemoTrainingMode mode) => _scaledCost(mode.cost);

  /// 育成を決められない理由（決められるなら null）.
  String? trainingBlockReason(
    String engineerId,
    PublicDemoTrait trait,
    PublicDemoTrainingMode mode, {
    String? mentorId,
  }) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (state.month < PublicDemoSatisfaction.firstEffectiveMonth ||
        state.month >= state.runEndMonth) {
      return '今は育成できない';
    }
    if (!_isOnRoster(engineerId)) return 'この社員はいない';
    if (!trainableTraits.contains(trait)) {
      return '${trait.label}は特訓では変わらない（出来事で動く）';
    }
    if (trainedThisMonth(engineerId)) return 'この人は今月もう育成した';
    if (growthViewOf(engineerId, trait).maxed) {
      return '${trait.label}はもう最高ランク';
    }
    if (mentorId != null) {
      if (mode != PublicDemoTrainingMode.intensive) return '指導役は特訓のときだけ付けられる';
      if (!mentorCandidatesFor(engineerId, trait).contains(mentorId)) {
        return 'この人は指導役になれない';
      }
    }
    if (mode.usesAction && state.salesRemaining <= 0) {
      return '今月の行動は使い切り（来月回復）';
    }
    if (!_canSpend(trainingCostOf(mode))) {
      return publicDemoShortCashReason(trainingCostOf(mode));
    }
    return null;
  }

  /// 画面に出す伸びの見込み（分かっている情報だけで見積もる: 素質は
  /// 分かっていなければ「ふつう」、向上心は分かっていなければ「中」）.
  int trainingEstimateOf(
    String engineerId,
    PublicDemoTrait trait,
    PublicDemoTrainingMode mode, {
    String? mentorId,
  }) {
    final known = traitKnowledgeOf(engineerId);
    final ambition = known.clarityOf(PublicDemoTrait.ambition) == null
        ? PublicDemoTraitBand.medium
        : traitsOf(engineerId).bandOf(PublicDemoTrait.ambition);
    final talent = nurture.knowsHidden(engineerId, PublicDemoHiddenStat.talent)
        ? hiddenLevelOf(engineerId, PublicDemoHiddenStat.talent)
        : PublicDemoHiddenLevel.normal;
    return PublicDemoTrainingMath.gain(
      mode: mode,
      ambition: ambition,
      talent: talent,
      compat: mentorId == null ? null : compatOf(engineerId, mentorId),
      mentoring:
          mentorId != null &&
              nurture.knowsHidden(mentorId, PublicDemoHiddenStat.mentoring)
          ? hiddenLevelOf(mentorId, PublicDemoHiddenStat.mentoring)
          : null,
      educationMatches: _educationMatches(engineerId, trait),
    );
  }

  bool _educationMatches(String engineerId, PublicDemoTrait trait) =>
      switch (nurture.education) {
        PublicDemoEducationPolicy.tech => trait.isTech,
        PublicDemoEducationPolicy.people => !trait.isTech,
        null => false,
      };

  /// 特訓／自習支援を受けさせる. 結果は出来事に残り、成長のゲージが動く.
  PublicDemoAggregate trainSpecial(
    String engineerId,
    PublicDemoTrait trait,
    PublicDemoTrainingMode mode, {
    String? mentorId,
  }) {
    if (trainingBlockReason(engineerId, trait, mode, mentorId: mentorId) !=
        null) {
      return this;
    }
    final name = _engineerName(engineerId);
    final traits = traitsOf(engineerId);
    final gain = PublicDemoTrainingMath.gain(
      mode: mode,
      ambition: traits.bandOf(PublicDemoTrait.ambition),
      talent: hiddenLevelOf(engineerId, PublicDemoHiddenStat.talent),
      compat: mentorId == null ? null : compatOf(engineerId, mentorId),
      mentoring: mentorId == null
          ? null
          : hiddenLevelOf(mentorId, PublicDemoHiddenStat.mentoring),
      educationMatches: _educationMatches(engineerId, trait),
    );
    final cost = trainingCostOf(mode);
    final lines = <String>[];
    var m = management.withEventCash(state.month, cost);
    m = _growTrait(m, engineerId, trait, gain, lines, reveal: true);
    var nur = m.nurture;
    final count = (nur.trainCounts[engineerId] ?? 0) + 1;
    nur = nur.copyWith(
      trainedMonths: {...nur.trainedMonths, engineerId: state.month},
      trainCounts: {...nur.trainCounts, engineerId: count},
    );
    // 3回受けさせると素質が分かる. 指導役を付けると指導力が分かる.
    if (count >= 3)
      nur = nur.withHidden(engineerId, PublicDemoHiddenStat.talent);
    if (mentorId != null) {
      nur = nur.withHidden(mentorId, PublicDemoHiddenStat.mentoring);
    }
    final mentorName = mentorId == null ? null : _engineerName(mentorId);
    final headline =
        '$nameに${mode.label}（${trait.label}'
        '${mentorName == null ? '' : '・指導役$mentorName'}'
        '・${_manYen(cost)}）';
    m = m
        .copyWith(nurture: nur)
        .withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.nurture,
            engineerId: engineerId,
            text: [headline, ...lines].join('。'),
          ),
        );
    return _copyWith(
      state: (mode.usesAction ? state.useSalesSlot() : state).withManagement(m),
    );
  }

  /// [m] の [engineerId] の [trait] に [delta] ポイント足し、上がった段を
  /// [lines] に書く. [reveal] なら、その値がはっきり分かる（うっすらなら見え始め）.
  PublicDemoManagementState _growTrait(
    PublicDemoManagementState m,
    String engineerId,
    PublicDemoTrait trait,
    int delta,
    List<String> lines, {
    bool reveal = false,
  }) {
    if (delta == 0) return m;
    final base = baseTraitsOf(engineerId).bandOf(trait);
    final before = PublicDemoGrowth.view(
      base,
      m.nurture.pointsOf(engineerId, trait),
    );
    final nur = m.nurture.withPoints(engineerId, trait, base, delta);
    final after = PublicDemoGrowth.view(base, nur.pointsOf(engineerId, trait));
    var next = m.copyWith(nurture: nur);
    final gained = after.points - before.points;
    if (gained != 0) {
      lines.add(
        '${trait.label} ${gained > 0 ? '+' : ''}$gained'
        '${after.band != before.band
            ? '（${publicDemoBandLetter(before.band)}→${publicDemoBandLetter(after.band)}に成長！）'
            : after.maxed
            ? '（最高ランク）'
            : '（次の段まであと${after.toNext}）'}',
      );
    }
    next = next.withKnowledge(
      engineerId,
      (known) => known.reveal([
        trait,
      ], reveal ? PublicDemoTraitClarity.clear : PublicDemoTraitClarity.faint),
    );
    return next;
  }

  // ---- 教育方針 ----

  /// 方針を変えられない理由（変えられるなら null）.
  String? educationBlockReason(PublicDemoEducationPolicy? policy) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (state.month < PublicDemoSatisfaction.firstEffectiveMonth) {
      return '教育方針は${PublicDemoSatisfaction.firstEffectiveMonth}月から決められます';
    }
    if (state.month >= state.runEndMonth) return '最後の月は決められません';
    if (workflow.engineers.isEmpty) return '社員がいない';
    if (nurture.education == policy) return '今の方針のまま';
    return null;
  }

  int get educationMonthlyCost =>
      _scaledCost(PublicDemoEducationPolicy.monthlyCost);

  /// 教育方針を決める（毎月の締めで費用を払い、成長ポイントが貯まる）.
  PublicDemoAggregate setEducation(PublicDemoEducationPolicy? policy) {
    if (educationBlockReason(policy) != null) return this;
    final next = policy == null
        ? nurture.copyWith(clearEducation: true)
        : nurture.copyWith(education: policy);
    return _withNurture(
      next,
      managed: management.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.nurture,
          text: policy == null
              ? '教育方針をやめた'
              : '教育方針を「${policy.label}」にした'
                    '（毎月${_manYen(educationMonthlyCost)}。${policy.effect}）',
        ),
      ),
    );
  }

  // ---- 職種変更 ----

  static const int jobChangeCost = 100000;
  static const int jobChangeCooldown = 6;

  /// 職種変更ができない理由（できるなら null）. [byEpisode] は物語の選択肢から
  /// （費用と行動は選択肢で払うので、ここでは見ない）.
  String? jobChangeBlockReason(
    String engineerId,
    PublicDemoTrait target, {
    bool byEpisode = false,
  }) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (!_isOnRoster(engineerId)) return 'この社員はいない';
    if (!target.isTech) return '技術のパラメータだけ';
    if (specialtyOf(engineerId) == target) return 'もうその専門';
    if (troubleSiteOf(engineerId) != null) return '参画中は職種を変えられない';
    final last = nurture.jobChangeMonths[engineerId];
    if (last != null && state.month - last < jobChangeCooldown) {
      return '職種変更は$jobChangeCooldownか月に1回まで';
    }
    if (!byEpisode) {
      if (state.salesRemaining <= 0) return '今月の行動は使い切り（来月回復）';
      if (!_canSpend(_scaledCost(jobChangeCost))) {
        return publicDemoShortCashReason(_scaledCost(jobChangeCost));
      }
    }
    return null;
  }

  /// 職種変更（専門を [target] にする）。新しい専門が+60、前の専門は−40.
  PublicDemoAggregate changeJob(String engineerId, PublicDemoTrait target) {
    if (jobChangeBlockReason(engineerId, target) != null) return this;
    final cost = _scaledCost(jobChangeCost);
    final m = _applyJobChange(
      management.withEventCash(state.month, cost),
      engineerId,
      target,
      costText: '（${_manYen(cost)}）',
    );
    return _copyWith(state: state.useSalesSlot().withManagement(m));
  }

  PublicDemoManagementState _applyJobChange(
    PublicDemoManagementState source,
    String engineerId,
    PublicDemoTrait target, {
    String costText = '',
  }) {
    final old = specialtyOf(engineerId);
    final lines = <String>[];
    var m = _growTrait(source, engineerId, target, 60, lines, reveal: true);
    m = _growTrait(m, engineerId, old, -40, lines, reveal: true);
    final nur = m.nurture.copyWith(
      specialties: {...m.nurture.specialties, engineerId: target},
      jobChangeMonths: {...m.nurture.jobChangeMonths, engineerId: state.month},
    );
    return m
        .copyWith(nurture: nur)
        .withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.nurture,
            engineerId: engineerId,
            text: [
              '${_engineerName(engineerId)}が${old.label}から${target.label}へ職種変更$costText',
              ...lines,
            ].join('。'),
          ),
        );
  }

  // ---- 社員の物語（エピソード） ----

  /// 今月起きていて、まだ選んでいない物語.
  List<PublicDemoEpisode> get openEpisodes => [
    for (final e in nurture.episodes)
      if (e.month == state.month && !e.answered && _isOnRoster(e.engineerId)) e,
  ];

  PublicDemoEpisode? episodeOf(String engineerId) =>
      nurture.openEpisodeOf(engineerId, state.month);

  /// 物語の本文（名前を埋めたもの）.
  String episodeStoryOf(PublicDemoEpisode episode) => PublicDemoEpisodes.fill(
    PublicDemoEpisodes.scriptOf(episode.kind).story,
    name: _engineerName(episode.engineerId),
    partner: episode.partnerId == null
        ? null
        : _engineerName(episode.partnerId!),
    target: episode.targetTrait?.label,
  );

  /// 選択肢で払う実際のお金.
  int episodeCostOf(PublicDemoEpisodeOption option) => _scaledCost(option.cost);

  /// 選択肢を選べない理由（選べるなら null）.
  String? episodeBlockReason(String engineerId, String optionId) {
    final episode = episodeOf(engineerId);
    if (episode == null) return '今は対象の出来事がありません';
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    final option = PublicDemoEpisodes.optionOf(episode.kind, optionId);
    if (option == null) return 'この選択肢はない';
    if (option.usesAction && state.salesRemaining <= 0) {
      return '今月の行動は使い切り（来月回復）';
    }
    if (!_canSpend(episodeCostOf(option))) {
      return publicDemoShortCashReason(episodeCostOf(option));
    }
    if (option.jobChange) {
      final target = episode.targetTrait;
      if (target == null) return '行き先が決まっていない';
      return jobChangeBlockReason(engineerId, target, byEpisode: true);
    }
    return null;
  }

  /// 物語の選択肢を選ぶ. 行動とお金は今、成長ポイントも今入る.
  PublicDemoAggregate respondToEpisode(String engineerId, String optionId) {
    if (episodeBlockReason(engineerId, optionId) != null) return this;
    final episode = episodeOf(engineerId)!;
    final option = PublicDemoEpisodes.optionOf(episode.kind, optionId)!;
    final lines = <String>[];
    var m = management;
    final cost = episodeCostOf(option);
    if (cost > 0) m = m.withEventCash(state.month, cost);
    if (option.satisfaction != 0) {
      m = m.copyWith(
        satisfactionDeltas: {
          ...m.satisfactionDeltas,
          engineerId: m.satisfactionDeltaFor(engineerId) + option.satisfaction,
        },
      );
    }
    if (option.specialty != 0) {
      m = _growTrait(
        m,
        engineerId,
        specialtyOf(engineerId),
        option.specialty,
        lines,
      );
    }
    option.growth.forEach((trait, delta) {
      m = _growTrait(m, engineerId, trait, delta, lines);
    });
    if (option.mentor &&
        episode.partnerId != null &&
        episode.targetTrait != null) {
      final mentorId = episode.partnerId!;
      final gain = PublicDemoTrainingMath.gain(
        mode: PublicDemoTrainingMode.intensive,
        ambition: traitsOf(engineerId).bandOf(PublicDemoTrait.ambition),
        talent: hiddenLevelOf(engineerId, PublicDemoHiddenStat.talent),
        compat: compatOf(engineerId, mentorId),
        mentoring: hiddenLevelOf(mentorId, PublicDemoHiddenStat.mentoring),
        educationMatches: false,
      );
      m = _growTrait(m, engineerId, episode.targetTrait!, gain, lines);
      m = m.copyWith(
        nurture: m.nurture.withHidden(mentorId, PublicDemoHiddenStat.mentoring),
      );
    }
    if (option.jobChange && episode.targetTrait != null) {
      m = _applyJobChange(m, engineerId, episode.targetTrait!);
    }
    // 物語を2つ経験すると、その人の素質が見えてくる.
    final answeredBefore = m.nurture.storyOf(engineerId).length;
    var nur = m.nurture.copyWith(
      episodes: [
        for (final e in m.nurture.episodes)
          if (identical(e, episode) ||
              (e.engineerId == engineerId &&
                  e.month == episode.month &&
                  e.kind == episode.kind))
            e.answeredWith(optionId)
          else
            e,
      ],
    );
    if (answeredBefore + 1 >= 2) {
      nur = nur.withHidden(engineerId, PublicDemoHiddenStat.talent);
    }
    final result = PublicDemoEpisodes.fill(
      option.result,
      name: _engineerName(engineerId),
      partner: episode.partnerId == null
          ? null
          : _engineerName(episode.partnerId!),
    );
    m = m
        .copyWith(nurture: nur)
        .withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.nurture,
            engineerId: engineerId,
            text: [
              '${_engineerName(engineerId)}の「${episode.kind.label}」：$result'
                  '${cost > 0 ? '（${_manYen(cost)}）' : ''}',
              ...lines,
            ].join('。'),
          ),
        );
    return _copyWith(
      state: (option.usesAction ? state.useSalesSlot() : state).withManagement(
        m,
      ),
    );
  }

  // ---- スカウティング ----

  static const int scoutCost = 30000;

  int get scoutCostYen => _scaledCost(scoutCost);

  /// スカウトできない理由（できるなら null）.
  String? scoutBlockReason(String applicantId) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return 'この応募者はいない';
    if (applicant.stage != PublicDemoApplicantStage.applied &&
        applicant.stage != PublicDemoApplicantStage.resumeReviewed) {
      return '面談のあとはスカウトできない';
    }
    if (nurture.scouted.contains(applicantId)) return 'もうスカウトした';
    if (state.salesRemaining <= 0) return '今月の行動は使い切り（来月回復）';
    if (!_canSpend(scoutCostYen)) {
      return publicDemoShortCashReason(scoutCostYen);
    }
    return null;
  }

  /// 応募者をスカウトする（行動1）. 得意な技術・向上心・素行がうっすら分かり、
  /// 素質（隠れステータス）が見える. 面接より前に、人柄の見当がつく.
  PublicDemoAggregate scoutApplicant(String applicantId) {
    if (scoutBlockReason(applicantId) != null) return this;
    final applicant = workflow.applicants.firstWhere(
      (a) => a.id == applicantId,
    );
    final language = _runtimeForJoined(applicant, runSeed).primaryLanguage;
    final skill = PublicDemoProjectCategory.ofLanguage(language).trait;
    final traits = traitsOf(applicantId);
    final cost = scoutCostYen;
    var m = management.withEventCash(state.month, cost);
    final seen = [skill, PublicDemoTrait.ambition, PublicDemoTrait.conduct];
    m = m.withKnowledge(
      applicantId,
      (known) => known.reveal(seen, PublicDemoTraitClarity.faint),
    );
    final talent = hiddenLevelOf(applicantId, PublicDemoHiddenStat.talent);
    final nur = m.nurture
        .copyWith(scouted: [...m.nurture.scouted, applicantId])
        .withHidden(applicantId, PublicDemoHiddenStat.talent);
    final report = [
      for (final trait in seen)
        '${trait.label}は${traits.bandOf(trait).label}そう',
    ].join('・');
    m = m
        .copyWith(nurture: nur)
        .withEvent(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.nurture,
            engineerId: applicantId,
            text:
                '${applicant.name}をスカウト（${_manYen(cost)}）：$report。'
                '${PublicDemoHidden.phrase(PublicDemoHiddenStat.talent, talent)}',
          ),
        );
    return _copyWith(state: state.useSalesSlot().withManagement(m));
  }

  // ---- BP試用 ----

  /// 協力会社の人を試した結果（契約の質のランク）と、また頼みたいか.
  List<PublicDemoBpTrial> get bpTrials {
    final result = <PublicDemoBpTrial>[];
    final seen = <String>{};
    for (final contract in management.partnerContracts.reversed) {
      if (!seen.add(contract.companyName)) continue;
      if (state.month <= contract.startMonth) continue;
      final trust =
          management.clientBook.trustOf(contract.clientId) ??
          PublicDemoClientTrust.firstDeal;
      final grossPercent = contract.rate <= 0
          ? 0
          : (contract.gross * 100 / contract.rate).round();
      final term = contract.endMonth - contract.startMonth + 1;
      final score =
          (45 +
                  (grossPercent - 10).clamp(-10, 20) +
                  trust.index * 6 +
                  (term >= 6
                      ? 8
                      : term >= 3
                      ? 4
                      : 0))
              .clamp(0, 100);
      result.add(
        PublicDemoBpTrial(
          contract: contract,
          grade: PublicDemoContractGrade.ofScore(score),
          favorite: nurture.bpFavorites.contains(contract.companyName),
        ),
      );
    }
    return result;
  }

  /// 「また頼みたい」と記録できない理由（できるなら null）.
  String? bpFavoriteBlockReason(String companyName) {
    if (state.isCloseBlocked) return '年度が終わっているため、もう決められません';
    if (!bpTrials.any((t) => t.contract.companyName == companyName)) {
      return '試した実績がない';
    }
    return null;
  }

  /// BP試用の結果、また頼みたい会社として記録する（次から、その会社の人は
  /// 面談の見込みが少し上がる）. 外すこともできる.
  PublicDemoAggregate setBpFavorite(String companyName, {required bool on}) {
    if (bpFavoriteBlockReason(companyName) != null) return this;
    final list = [...nurture.bpFavorites]..remove(companyName);
    if (on) list.add(companyName);
    if (list.length == nurture.bpFavorites.length &&
        list.contains(companyName) ==
            nurture.bpFavorites.contains(companyName)) {
      return this;
    }
    return _withNurture(
      nurture.copyWith(bpFavorites: list),
      managed: management.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.nurture,
          text: on
              ? 'BP試用：$companyNameを「また頼みたい会社」にした'
                    '（その会社の人は面談の見込み+${PublicDemoBpTrial.favoriteBonus}%）'
              : 'BP試用：$companyNameの記録を外した',
        ),
      ),
    );
  }

  // ---- 契約の質・待遇要求・契約延長の時期 ----

  /// 参画中の人の契約の質（参画中でなければ null）.
  PublicDemoContractQuality? contractQualityOf(String engineerId) {
    final site = troubleSiteOf(engineerId);
    if (site == null || site.monthlyRate == null) return null;
    final category = PublicDemoProjectCategory.ofProjectId(site.projectId);
    final fit = traitsOf(engineerId).bandOf(category.trait);
    final clientId = PublicDemoAssignmentPricing.clientIdFor(state, site);
    final trust = clientId == null
        ? null
        : management.clientBook.trustOf(clientId);
    final salary =
        PublicDemoSatisfaction.salaryWithRaiseOf(
          state: state,
          workflow: workflow,
          engineerId: engineerId,
          month: state.month,
        ) ??
        0;
    final satisfaction = satisfactionByEngineerId[engineerId] ?? 50;
    final score = PublicDemoContractGrade.scoreOf(
      fit: fit,
      rate: site.monthlyRate!,
      salary: salary,
      trustIndex: trust?.index ?? 0,
      satisfaction: satisfaction,
      termMonths: site.contractTermMonths ?? 0,
    );
    final end = site.contractEndMonth;
    return PublicDemoContractQuality(
      grade: PublicDemoContractGrade.ofScore(score),
      score: score,
      category: category,
      fit: fit,
      projectName: site.projectName,
      rate: site.monthlyRate!,
      salary: salary,
      endMonth: end,
      monthsLeft: end == null
          ? null
          : PublicDemoExtensionTiming.monthsLeft(state.month, end),
    );
  }

  /// 待遇要求（成長と気持ちから）.
  PublicDemoPayDemand payDemandOf(String engineerId) => PublicDemoPayDemand.of(
    growthSteps: growthStepsOf(engineerId),
    satisfaction: satisfactionByEngineerId[engineerId] ?? 50,
    ambition: traitsOf(engineerId).bandOf(PublicDemoTrait.ambition),
  );

  // ---- 締め ----

  /// 締めの終わりに: 教育方針の成長と費用、来月の物語の抽選、片付け.
  /// 何もしていなければ（空の育成なら）物語の抽選だけをする.
  PublicDemoManagementState _closeNurture({
    required PublicDemoManagementState m,
    required int month,
    required bool yearEnd,
    required Set<String> departedIds,
    required PublicDemoState nextState,
    required PublicDemoWorkflowState nextWorkflow,
    required PublicDemoPendingTeamContract? pending,
    required List<PublicDemoManagementEvent> events,
  }) {
    final next = month + 1;
    var work = m;
    final present = [
      for (final e in nextWorkflow.engineers)
        if (!departedIds.contains(e.id)) e.id,
    ];

    // 教育方針: 毎月の成長ポイントと、来月の締めで払う費用.
    final policy = work.nurture.education;
    if (policy != null && !yearEnd && next < state.runEndMonth) {
      final lines = <String>[];
      for (final id in present) {
        if (work.isTransferredToSales(id)) continue;
        final trait = switch (policy) {
          PublicDemoEducationPolicy.tech => specialtyOf(id),
          PublicDemoEducationPolicy.people => _lowestPeopleTrait(id),
        };
        final talent = PublicDemoHidden.talentFactor(
          hiddenLevelOf(id, PublicDemoHiddenStat.talent),
        );
        final delta = (policy.monthlyPoints * talent).round();
        final one = <String>[];
        final before = work.nurture.pointsOf(id, trait);
        work = _growTrait(work, id, trait, delta, one);
        if (work.nurture.pointsOf(id, trait) != before &&
            one.any((l) => l.contains('成長！'))) {
          lines.add('${_engineerName(id)}：${one.join('、')}');
        }
      }
      work = work.withEventCash(next, educationMonthlyCost);
      if (lines.isNotEmpty) {
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.nurture,
            text: '${policy.label}の成果：${lines.join('／')}',
          ),
        );
      }
    }

    // 来月の物語の抽選（月に1件まで）.
    var episodes = [
      for (final e in work.nurture.episodes)
        if (e.answered && present.contains(e.engineerId)) e,
    ];
    if (!yearEnd &&
        next < state.runEndMonth &&
        next > PublicDemoSatisfaction.firstEffectiveMonth) {
      final hits = <(String, PublicDemoEpisodeKind, PublicDemoEpisode)>[];
      final satisfaction = PublicDemoSatisfaction.byEngineerId(
        state: nextState,
        workflow: nextWorkflow,
      );
      final assignedNext = nextWorkflow.assignedEngineerIds(month: next);
      for (final id in present) {
        final last = work.nurture.episodes
            .where((e) => e.engineerId == id)
            .map((e) => e.month)
            .fold<int?>(null, (a, b) => a == null || b > a ? b : a);
        if ((last != null && next - last < PublicDemoEpisodes.cooldownMonths) ||
            (pending?.memberIds.contains(id) ?? false) ||
            work.isTransferredToSales(id)) {
          continue;
        }
        if (!PublicDemoEpisodes.roll(
          runSeed: runSeed,
          month: month,
          engineerId: id,
        )) {
          continue;
        }
        final traits = traitsOf(id);
        // 指導役の候補（自分より上の技術・人柄）と、相性の悪い相手.
        PublicDemoTrait? learnTrait;
        String? mentor;
        for (final trait in trainableTraits) {
          final candidates = mentorCandidatesFor(
            id,
            trait,
          ).where((other) => present.contains(other)).toList();
          if (candidates.isNotEmpty) {
            learnTrait = trait;
            mentor = candidates.first;
            break;
          }
        }
        String? rival;
        for (final other in present) {
          if (other != id &&
              !work.isTransferredToSales(other) &&
              compatOf(id, other) == PublicDemoCompat.bad) {
            rival = other;
            break;
          }
        }
        final special = specialtyOf(id);
        PublicDemoTrait? betterTech;
        for (final trait in const [
          PublicDemoTrait.techDev,
          PublicDemoTrait.techInfra,
          PublicDemoTrait.techOps,
        ]) {
          if (trait != special &&
              publicDemoBandIndex(traits.bandOf(trait)) >
                  publicDemoBandIndex(traits.bandOf(special))) {
            betterTech = trait;
            break;
          }
        }
        final kinds = [
          for (final kind in PublicDemoEpisodeKind.values)
            if (PublicDemoEpisodes.eligible(
              kind: kind,
              traits: traits,
              onSite: assignedNext.contains(id),
              satisfaction: satisfaction[id] ?? 50,
              growthSteps: growthStepsOf(id),
              hasPartner: rival != null,
              hasMentor: mentor != null,
              hasBetterOtherTech: betterTech != null,
            ))
              kind,
        ];
        if (kinds.isEmpty) continue;
        final kind = PublicDemoEpisodes.pick(
          runSeed: runSeed,
          month: month,
          engineerId: id,
          kinds: kinds,
        );
        hits.add((
          id,
          kind,
          PublicDemoEpisode(
            engineerId: id,
            kind: kind,
            month: next,
            targetTrait: switch (kind) {
              PublicDemoEpisodeKind.mentorRequest => learnTrait,
              PublicDemoEpisodeKind.careerChange => betterTech,
              _ => null,
            },
            partnerId: switch (kind) {
              PublicDemoEpisodeKind.mentorRequest => mentor,
              PublicDemoEpisodeKind.rivalry => rival,
              _ => null,
            },
          ),
        ));
      }
      if (hits.isNotEmpty) {
        hits.sort(
          (a, b) =>
              PublicDemoEpisodes.pickOrder(
                runSeed: runSeed,
                month: month,
                engineerId: a.$1,
              ).compareTo(
                PublicDemoEpisodes.pickOrder(
                  runSeed: runSeed,
                  month: month,
                  engineerId: b.$1,
                ),
              ),
        );
        final (id, kind, episode) = hits.first;
        episodes = [...episodes, episode];
        events.add(
          PublicDemoManagementEvent(
            month: month,
            kind: PublicDemoManagementEventKind.nurture,
            engineerId: id,
            text:
                '${_engineerName(id)}に「${kind.label}」：'
                '${PublicDemoEpisodes.fill(PublicDemoEpisodes.scriptOf(kind).story, name: _engineerName(id), partner: episode.partnerId == null ? null : _engineerName(episode.partnerId!), target: episode.targetTrait?.label)}'
                '（来月中に決める）',
          ),
        );
      }
    }
    if (episodes.length > PublicDemoEpisodes.keepCount) {
      episodes = episodes.sublist(
        episodes.length - PublicDemoEpisodes.keepCount,
      );
    }
    // 去った人の記録を片付ける.
    bool stays(String id) => !departedIds.contains(id);
    final cleaned = work.nurture.copyWith(
      episodes: episodes,
      growth: {
        for (final e in work.nurture.growth.entries)
          if (stays(e.key)) e.key: e.value,
      },
      trainedMonths: {
        for (final e in work.nurture.trainedMonths.entries)
          if (stays(e.key)) e.key: e.value,
      },
    );
    return work.copyWith(nurture: cleaned);
  }

  /// 人間力のうち、いちばん低い（伸びしろのある）パラメータ.
  PublicDemoTrait _lowestPeopleTrait(String engineerId) {
    final traits = traitsOf(engineerId);
    var lowest = PublicDemoTrait.sociability;
    for (final trait in const [
      PublicDemoTrait.sociability,
      PublicDemoTrait.patience,
      PublicDemoTrait.proposal,
      PublicDemoTrait.negotiation,
    ]) {
      if (publicDemoBandIndex(traits.bandOf(trait)) <
          publicDemoBandIndex(traits.bandOf(lowest))) {
        lowest = trait;
      }
    }
    return lowest;
  }
}

/// BP試用の結果（協力会社ごと）.
class PublicDemoBpTrial {
  const PublicDemoBpTrial({
    required this.contract,
    required this.grade,
    required this.favorite,
  });

  /// また頼みたい会社の人に足す面談の見込み（%）.
  static const int favoriteBonus = 3;

  final PublicDemoPartnerContract contract;
  final PublicDemoContractGrade grade;
  final bool favorite;
}

/// 参画中の人の契約の質（Software Inc. 風の「契約品質」）.
class PublicDemoContractQuality {
  const PublicDemoContractQuality({
    required this.grade,
    required this.score,
    required this.category,
    required this.fit,
    required this.projectName,
    required this.rate,
    required this.salary,
    required this.endMonth,
    required this.monthsLeft,
  });

  final PublicDemoContractGrade grade;
  final int score;
  final PublicDemoProjectCategory category;

  /// 専門適性（案件の種類に対する技術の帯）.
  final PublicDemoTraitBand fit;
  final String projectName;
  final int rate;
  final int salary;
  final int? endMonth;
  final int? monthsLeft;
}
