part of 'public_demo_aggregate.dart';

/// 採用面談ミニゲーム（Owner決定 2026-12-18）の集約コマンド.
///
/// - 面接は行動1のまま。最初の聞き方を選んだ時点で、従来の面接（技術者は
///   [completeInterview]、営業は [interviewSalesApplicant]）が行動を1つ使う。
///   2問目以降は行動を使わない。
/// - セーブに残すのは聞き方の記録（[PublicDemoManagementState.hiringInterviews]）
///   だけ。手応え・表情・分かったことは [PublicDemoHiringInterview.play] が
///   (応募者の人柄, 聞き方) から毎回同じ結果として決める。
/// - 記録のない面談済みの人（前のセーブ）は、従来どおり面談で全部分かった扱い.
extension PublicDemoHiringInterviewCommands on PublicDemoAggregate {
  /// 6月の「はじめての採用面接」が出る時点で、社員タブに応募者のカードを
  /// 必ず1人置く（2026-12-22 テストプレイ指摘）. 5月までに応募者が来ていない
  /// （求人を出していない・0人の月だった）と、ミッションだけが出てカードが
  /// ない状態になっていた。すでに面接した人・見られる応募者がいれば何もしない。
  /// 費用はかからず、求人の媒体も使わない（応募者は同じシードから決まる）.
  PublicDemoAggregate withFirstHireApplicant() {
    final kind = PublicDemoStoryEventKind.firstHire;
    if (state.month != kind.month ||
        management.storyChoices.containsKey(kind.key)) {
      return this;
    }
    final hasCard = workflow.applicants.any(
      (a) =>
          a.stage == PublicDemoApplicantStage.applied ||
          a.stage == PublicDemoApplicantStage.resumeReviewed ||
          a.stage.index >= PublicDemoApplicantStage.interviewed.index,
    );
    if (hasCard) return this;
    final applicant = PublicDemoSeededRecruitmentGenerator.generateSlot(
      runSeed: state.runSeed,
      month: state.month,
      medium: PublicDemoRecruitmentMedium.free,
      slot: PublicDemoSeededRecruitmentGenerator.introducedSlot,
    );
    final book = management.clientBook;
    return _copyWith(
      state: state.withManagement(
        management.copyWith(
          clientBook: book.copyWith(
            appliedMonths: {...book.appliedMonths, applicant.id: state.month},
          ),
        ),
      ),
      workflow: workflow.withGeneratedApplicants([applicant]),
    );
  }

  /// 営業の応募者 id か.
  bool isSalesApplicantId(String id) => management.salesApplicant?.id == id;

  /// [applicantId] の聞き方の記録（なければ null）.
  List<int>? hiringChoicesOf(String applicantId) =>
      PublicDemoHiringInterview.decode(
        management.hiringInterviews[applicantId],
      );

  bool hasHiringInterview(String applicantId) =>
      hiringChoicesOf(applicantId) != null;

  /// 面談を始めたが、3問が終わっていない.
  bool hiringInterviewPending(String applicantId) {
    final choices = hiringChoicesOf(applicantId);
    return choices != null &&
        choices.length < PublicDemoHiringRun.questionCount;
  }

  bool hiringInterviewComplete(String applicantId) {
    final choices = hiringChoicesOf(applicantId);
    return choices != null &&
        choices.length >= PublicDemoHiringRun.questionCount;
  }

  /// 面談の相手の、聞き方への反応を決める真の値. 応募者でなければ null.
  PublicDemoHiringSubject? hiringSubjectFor(String applicantId) {
    final sales = management.salesApplicant;
    if (sales != null && sales.id == applicantId) {
      final traits = PublicDemoEmployeeTraits.of(
        runSeed: runSeed,
        engineerId: sales.id,
      );
      final roll = PublicDemoRng.random(
        runSeed: runSeed,
        month: 0,
        namespace: PublicDemoRngNamespace.recruitmentInterview,
        identifier: 'hiring-salary:${sales.id}',
      ).nextInt(100);
      return PublicDemoHiringSubject(
        kind: PublicDemoHiringKind.sales,
        personId: sales.personId,
        name: sales.name,
        sociability: traits.bandOf(PublicDemoTrait.sociability),
        patience: traits.bandOf(PublicDemoTrait.patience),
        ambition: traits.bandOf(PublicDemoTrait.ambition),
        negotiation: traits.bandOf(PublicDemoTrait.negotiation),
        skillTrait: PublicDemoTrait.negotiation,
        skillBand: traits.bandOf(PublicDemoTrait.negotiation),
        expectation: roll < 25
            ? PublicDemoHiringSalaryExpectation.below
            : roll < 75
            ? PublicDemoHiringSalaryExpectation.fair
            : PublicDemoHiringSalaryExpectation.above,
        requestedMonthlySalary: sales.requestedSalary,
        baseOfferPercent: _salesBaseOfferChance,
        reputationNote: _salesLowReputation ? '評判が低く、入社を決めてくれる確率が下がっている' : null,
      );
    }
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return null;
    final traits = traitsOf(applicantId);
    final language = _runtimeForJoined(applicant, runSeed).primaryLanguage;
    final skillTrait = PublicDemoProjectCategory.ofLanguage(language).trait;
    return PublicDemoHiringSubject(
      kind: PublicDemoHiringKind.engineer,
      personId: applicant.id,
      name: applicant.name,
      sociability: traits.bandOf(PublicDemoTrait.sociability),
      patience: traits.bandOf(PublicDemoTrait.patience),
      ambition: traits.bandOf(PublicDemoTrait.ambition),
      negotiation: traits.bandOf(PublicDemoTrait.negotiation),
      skillTrait: skillTrait,
      skillBand: traits.bandOf(skillTrait),
      requestedMonthlySalary: applicant.requestedMonthlySalary,
      baseAcceptanceScore: applicant.acceptanceScore,
      inexperienced: applicant.isInexperienced,
    );
  }

  /// 記録から再現した面談の結果. 記録がなければ null.
  PublicDemoHiringRun? hiringRunFor(String applicantId) {
    final choices = hiringChoicesOf(applicantId);
    final subject = hiringSubjectFor(applicantId);
    if (choices == null || subject == null) return null;
    return PublicDemoHiringInterview.play(subject, choices);
  }

  /// まだ面談を始めていない技術者の応募者を、ミニゲームで面談できるか.
  bool canStartHiringInterview(String applicantId) {
    if (hasHiringInterview(applicantId)) return false;
    if (state.isCloseBlocked || state.salesRemaining <= 0) return false;
    final sales = management.salesApplicant;
    if (sales != null && sales.id == applicantId) return !sales.interviewed;
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    return applicant != null &&
        !applicant.hasBeenInterviewed &&
        applicant.stage != PublicDemoApplicantStage.rejected;
  }

  /// 質問の聞き方 [choice]（0〜2）を選ぶ. 最初の1問で面接（行動1）を使い、
  /// 結果を記録する。2問目以降は行動を使わない。条件を満たさなければ変えない.
  PublicDemoAggregate answerHiringQuestion(String applicantId, int choice) {
    if (choice < 0 || choice > 2) return this;
    final existing = hiringChoicesOf(applicantId) ?? const <int>[];
    if (existing.length >= PublicDemoHiringRun.questionCount) return this;
    var next = this;
    if (existing.isEmpty) {
      if (!canStartHiringInterview(applicantId)) return this;
      if (isSalesApplicantId(applicantId)) {
        next = interviewSalesApplicant();
        if (identical(next, this)) return this;
      } else {
        final result = completeInterview(applicantId, revealTraits: false);
        if (!result.isCompleted) return this;
        next = result.aggregate;
      }
    }
    final choices = [...existing, choice];
    next = next._copyWith(
      state: next.state.withManagement(
        next.management.copyWith(
          hiringInterviews: {
            ...next.management.hiringInterviews,
            applicantId: PublicDemoHiringInterview.encode(choices),
          },
        ),
      ),
    );
    return next._revealFromHiringTurn(applicantId);
  }

  /// 直近の1問で分かった技術力・人柄を、社員パラメータの「分かったこと」へ.
  PublicDemoAggregate _revealFromHiringTurn(String applicantId) {
    if (isSalesApplicantId(applicantId)) return this;
    final run = hiringRunFor(applicantId);
    if (run == null || run.turns.isEmpty) return this;
    final turn = run.turns.last;
    final clarity = switch (turn.clarity) {
      PublicDemoHiringClarity.none => null,
      PublicDemoHiringClarity.faint => PublicDemoTraitClarity.faint,
      PublicDemoHiringClarity.clear => PublicDemoTraitClarity.clear,
    };
    if (clarity == null) return this;
    return switch (turn.topic) {
      PublicDemoHiringTopic.skill => _withKnowledge(applicantId, [
        run.subject.skillTrait,
      ], clarity),
      PublicDemoHiringTopic.character => _withKnowledge(applicantId, [
        PublicDemoTrait.sociability,
        PublicDemoTrait.ambition,
        if (clarity == PublicDemoTraitClarity.clear) PublicDemoTrait.patience,
      ], clarity),
      PublicDemoHiringTopic.salary => this,
    };
  }

  // ---------------------------------------------------------------------
  // 採用の提示
  // ---------------------------------------------------------------------

  /// 手応えの補正を含む、技術者の応募者への提示（提示年収 [annualIncome]、
  /// 円・賞与込み）. 面談の記録がない人（前のセーブ）は従来の評価のまま.
  PublicDemoSalaryOffer? hiringOfferFor(String applicantId, int annualIncome) {
    final applicant = workflow.applicants
        .where((a) => a.id == applicantId)
        .firstOrNull;
    if (applicant == null) return null;
    final base = PublicDemoSalaryOfferEvaluator.evaluateAnnual(
      applicant: applicant,
      annualIncome: annualIncome,
    );
    final run = hiringRunFor(applicantId);
    if (run == null || !run.complete || run.rapportStep == 0) return base;
    return PublicDemoSalaryOffer(
      requestedMonthlySalary: base.requestedMonthlySalary,
      offeredMonthlySalary: base.offeredMonthlySalary,
      offeredAnnualIncome: base.offeredAnnualIncome,
      acceptanceScore:
          (base.acceptanceScore +
                  run.rapportStep * PublicDemoHiringInterview.scorePerStep)
              .clamp(0, 100),
      motivationDelta: base.motivationDelta,
      trustDelta: base.trustDelta,
    );
  }

  /// 提示年収ごとの成功率と理由（技術者）。面談が終わっていなければ空.
  List<PublicDemoHiringOfferView> hiringOfferViews(String applicantId) {
    final run = hiringRunFor(applicantId);
    if (run == null || !run.complete) return const [];
    return PublicDemoHiringInterview.engineerOffers(run);
  }

  /// 営業の応募者への提示年収ごとの成功率と理由。面談が終わっていなければ空.
  List<PublicDemoHiringOfferView> salesHiringOfferViews() {
    final applicant = management.salesApplicant;
    if (applicant == null) return const [];
    final run = hiringRunFor(applicant.id);
    if (run == null || !run.complete) return const [];
    return PublicDemoHiringInterview.salesOffers(run);
  }

  /// 営業の応募者の入社確率の補正（面談の記録があるときだけ）.
  int get _salesHiringPercentDelta {
    final applicant = management.salesApplicant;
    if (applicant == null) return 0;
    final run = hiringRunFor(applicant.id);
    if (run == null || !run.complete) return 0;
    return PublicDemoHiringInterview.salesPercentOf(
          run.subject,
          run.rapportStep,
        ) -
        run.subject.baseOfferPercent;
  }
}
