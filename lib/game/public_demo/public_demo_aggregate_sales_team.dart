part of 'public_demo_aggregate.dart';

/// 営業の複数採用・能力幅（Owner決定 2026-12-20）の操作.
///
/// 募集で職種（エンジニア／営業）を選ぶ。営業の求人は月1回の求人枠を
/// エンジニアの求人と分け合う。営業の応募者は希望月給（18万〜40万円）と
/// 能力（交渉力・社交性・提案力）に幅があり、履歴書で月給と経歴、面接
/// （行動1）で能力が分かる。雇える営業は全体で3人まで.
extension PublicDemoSalesTeamCommands on PublicDemoAggregate {
  PublicDemoSalesTeam get salesTeam => management.journey.salesTeam;

  PublicDemoRecruitmentMedium _salesPosting(bool paid) => paid
      ? PublicDemoRecruitmentMedium.engineer
      : PublicDemoRecruitmentMedium.free;

  /// 求人の選択肢に営業職を並べるか（募集が開いていて、枠が空いている間）.
  bool get salesRecruitShown =>
      recruitmentUnlocked &&
      management.salesStaffCount < PublicDemoSalesTeam.maxStaff &&
      management.salesApplicant == null &&
      PublicDemoCalendar.monthOfYear(state.month) <=
          PublicDemoSalesRep.lastHireMonth;

  /// 営業の求人を出せない理由（空なら出せる）.
  String? salesRecruitBlockReason({required bool paid}) {
    if (!recruitmentUnlocked) return '募集はまだ始めていない';
    if (state.isCloseBlocked) return '今は出せない';
    if (state.isFinanciallyRestricted) return '資金不足の月は出せない';
    if (management.salesStaffCount >= PublicDemoSalesTeam.maxStaff) {
      return '営業の人はもういっぱい（${PublicDemoSalesTeam.maxStaff}名まで）';
    }
    if (management.salesApplicant != null) return '営業の応募者がまだいる';
    if (PublicDemoCalendar.monthOfYear(state.month) >
        PublicDemoSalesRep.lastHireMonth) {
      return '営業の求人は12月まで';
    }
    // 営業の求人は、エンジニアの求人とは別に月1回まで.
    if (salesTeam.recruitedMonths.contains(state.month)) {
      return '今月はもう営業の求人を出した';
    }
    if (!publicDemoCanAfford(state.cash, _salesPosting(paid).cost))
      return publicDemoShortCashReason(_salesPosting(paid).cost);
    return null;
  }

  /// 営業の求人を出す（求人費はエンジニアの求人媒体と同じ。月に1回まで）.
  /// 応募が来ることも来ないこともある.
  PublicDemoAggregate recruitSalesJob({required bool paid}) {
    if (salesRecruitBlockReason(paid: paid) != null) return this;
    final medium = _salesPosting(paid);
    final arrives = PublicDemoSalesApplicant.arrives(
      runSeed: state.runSeed,
      month: state.month,
      medium: medium,
    );
    var next = state
        .copyWith(cash: state.cash - medium.cost)
        .recordRecruitmentSpend(medium.cost);
    var m = management.copyWith(
      journey: management.journey.copyWith(
        salesTeam: salesTeam.copyWith(
          recruitedMonths: [...salesTeam.recruitedMonths, state.month],
        ),
      ),
    );
    if (arrives) {
      final applicant = PublicDemoSalesApplicant.nth(
        runSeed: state.runSeed,
        met: m.salesApplicantsMet,
        month: state.month,
        takenNames: [
          if (m.salesRepName != null) m.salesRepName!,
          for (final member in m.journey.salesTeam.members) member.name,
        ],
      );
      m = m
          .copyWith(
            salesApplicant: applicant,
            salesApplicantsMet: m.salesApplicantsMet + 1,
          )
          .withEvent(
            PublicDemoManagementEvent(
              month: state.month,
              kind: PublicDemoManagementEventKind.salesApplicantArrived,
              text: '営業の応募が来た：${applicant.name}',
            ),
          );
    } else {
      m = m.withEvent(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.salesApplicantArrived,
          text: '営業の求人に、応募は来なかった',
        ),
      );
    }
    return _copyWith(state: next.withManagement(m));
  }

  /// [engineerId] を営業へ配置転換したとき、月の行動が何回増えるか
  /// （営業の能力は社員のパラメータから。人数が多いほど減る）.
  int transferCapacityGain(String engineerId) =>
      PublicDemoSalesRep.capacityGainFor(
        state,
        PublicDemoSalesRep.transferProfile(state, engineerId),
      );

  /// 営業の人の名前（1人目の枠 → 2人目以降の順）.
  List<({String id, String name})> get salesStaffNames => [
    if (management.salesRepHiredMonth != null)
      (id: salesRepPersonId, name: salesRepName),
    for (final member in salesTeam.members)
      (
        id: PublicDemoSalesApplicant.personIdFor(member.name),
        name: member.name,
      ),
  ];

  /// 営業の人件費の見込み（月・人件費込み）.
  int get salesMonthlyLaborTotal {
    var sum = 0;
    if (management.salesRepHiredMonth != null) {
      sum += PublicDemoSalary.laborCostFor(salesTeam.rep1Salary);
    }
    for (final member in salesTeam.members) {
      sum += PublicDemoSalary.laborCostFor(member.salary);
    }
    return sum;
  }
}
