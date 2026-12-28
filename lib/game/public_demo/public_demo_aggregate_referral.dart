part of 'public_demo_aggregate.dart';

/// 紹介手当（社員紹介制度）: 額の変更・紹介の応募者・支払い.
extension PublicDemoReferralCommands on PublicDemoAggregate {
  /// 今の紹介手当.
  PublicDemoReferralAllowance get referralAllowance =>
      PublicDemoReferralAllowance.fromAmount(
        management.referralAllowanceAmount,
      ) ??
      PublicDemoReferralAllowance.none;

  /// [to] に変えられない理由（空なら変えられる）.
  List<String> referralAllowanceBlockers(PublicDemoReferralAllowance to) => [
    if (state.isCloseBlocked) '年度が終わっています',
    if (to == referralAllowance) '今と同じ額です',
    if (to.amount > referralAllowance.amount && state.isFinanciallyRestricted)
      '資金不足のあいだは上げられません',
  ];

  /// 紹介手当を [to] に変える（行動は使わない）。紹介済みの人の手当は、
  /// 紹介のときの額のまま.
  PublicDemoAggregate changeReferralAllowance(PublicDemoReferralAllowance to) {
    if (referralAllowanceBlockers(to).isNotEmpty) return this;
    return _copyWith(
      state: state.withManagement(
        management
            .copyWith(referralAllowanceAmount: to.amount)
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.referral,
                text: '紹介手当を${to.label}にした',
              ),
            ),
      ),
    );
  }

  /// [applicantId] を紹介した社員の名前（紹介でなければ null）.
  String? referrerNameOf(String applicantId) => management.referrals
      .where((r) => r.applicantId == applicantId)
      .firstOrNull
      ?.referrerName;

  /// [month] の締めで払う紹介手当（資金の見込みにも使う）.
  int referralCostFor(int month) =>
      PublicDemoReferralCost.of(management, workflow, month);

  /// [closedMonth] の締めのあと: 払った分の満足度を上げ、入社した人の
  /// 支払い月を決め、新しい紹介を受ける.
  PublicDemoAggregate _afterReferralClose({required int closedMonth}) {
    var m = management;
    if (m.referralAllowanceAmount == 0 && m.referrals.isEmpty) return this;

    // 1. この締めで払った手当の記録。紹介者の満足度が上がるのは1回目だけ.
    final paid = PublicDemoReferralCost.paymentsIn(m, workflow, closedMonth);
    if (paid.isNotEmpty) {
      final deltas = {...m.satisfactionDeltas};
      for (final p in paid) {
        final r = p.referral;
        if (!p.isSecond) {
          deltas[r.referrerId] =
              (deltas[r.referrerId] ?? 0) +
              PublicDemoReferralRules.referrerSatisfaction;
        }
        m = m.withEvent(
          PublicDemoManagementEvent(
            month: closedMonth,
            kind: PublicDemoManagementEventKind.referral,
            engineerId: r.referrerId,
            text:
                '${r.referrerName}さんに紹介手当${p.amount ~/ 10000}万円を払った'
                '（${p.isSecond ? '6か月後' : '入社時'}）',
          ),
        );
      }
      m = m.copyWith(satisfactionDeltas: deltas);
    }

    // 2. この締めで入社した人は、働き始める月の締めで1回目を払う.
    final joined = {for (final a in workflow.joinedApplicants) a.id};
    if (m.referrals.any(
      (r) => r.payMonth == null && joined.contains(r.applicantId),
    )) {
      m = m.copyWith(
        referrals: [
          for (final r in m.referrals)
            r.payMonth == null && joined.contains(r.applicantId)
                ? r.payingAt(closedMonth + 1)
                : r,
        ],
      );
    }

    var next = _copyWith(state: state.withManagement(m));
    return next._withNewReferral();
  }

  /// 今月（締めたあとの月）の紹介を受ける.
  PublicDemoAggregate _withNewReferral() {
    final allowance = referralAllowance;
    final month = state.month;
    if (allowance == PublicDemoReferralAllowance.none ||
        state.isCloseBlocked ||
        month < PublicDemoReferralRules.firstMonth ||
        officeIsFull) {
      return this;
    }
    final last = management.referrals.lastOrNull;
    if (last != null &&
        month - last.month < PublicDemoReferralRules.cooldownMonths) {
      return this;
    }
    // 前の紹介の人がまだ選考中なら、次は来ない.
    if (workflow.applicants.any(
      (a) =>
          referrerNameOf(a.id) != null &&
          !a.hasJoined &&
          a.stage != PublicDemoApplicantStage.rejected,
    )) {
      return this;
    }
    final referrerId = PublicDemoReferralRules.rollReferrer(
      runSeed: state.runSeed,
      month: month,
      allowance: allowance,
      candidates: [
        for (final engineer in workflow.engineers)
          if (PublicDemoSatisfaction.of(
                state: state,
                workflow: workflow,
                engineerId: engineer.id,
              ) >=
              PublicDemoReferralRules.minimumSatisfaction)
            engineer.id,
      ],
    );
    if (referrerId == null) return this;
    final applicant = PublicDemoSeededRecruitmentGenerator.generateSlot(
      runSeed: state.runSeed,
      month: month,
      medium: PublicDemoRecruitmentMedium.engineer,
      slot: PublicDemoReferralRules.applicantSlot,
    );
    final referrerName = _engineerName(referrerId);
    final book = management.clientBook;
    return _copyWith(
      state: state.withManagement(
        management
            .copyWith(
              referrals: [
                ...management.referrals,
                PublicDemoReferral(
                  applicantId: applicant.id,
                  referrerId: referrerId,
                  referrerName: referrerName,
                  month: month,
                  allowance: allowance.amount,
                ),
              ],
              clientBook: book.copyWith(
                appliedMonths: {...book.appliedMonths, applicant.id: month},
              ),
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: month,
                kind: PublicDemoManagementEventKind.referral,
                engineerId: referrerId,
                text:
                    '$referrerNameさんが知り合いの${applicant.name}さんを紹介してくれた'
                    '（入社したら紹介手当${allowance.splitLabel}）',
              ),
            ),
      ),
      workflow: workflow.withGeneratedApplicants([applicant]),
    );
  }
}
