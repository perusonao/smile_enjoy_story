part of 'public_demo_aggregate.dart';

/// 営業の成績と評価（Owner決定 2026-12-20）.
///
/// 年度末（2月）に営業ごとの評価を出し、給与改定（上げる／据え置き）を
/// 判断する. エンジニアの給与改定と同じく、満足度に響く:
/// 成績がよいのに据え置くと本人の退職予兆、成績が悪いのに上げると
/// ほかの社員の満足度が下がる.
extension PublicDemoSalesReviewCommands on PublicDemoAggregate {
  /// 今月評価を受ける営業（まだ答えていない人）.
  List<PublicDemoSalesPerson> get salesReviewPending {
    if (!PublicDemoSalesReview.isReviewMonth(state.month)) return const [];
    if (state.isCloseBlocked || state.financialStatus.isTerminal) {
      return const [];
    }
    return [
      for (final person in PublicDemoSalesReview.peopleIn(
        management,
        state.month,
      ))
        if (!management.salesReviews.containsKey(
          PublicDemoSalesReview.reviewKey(state.month, person.id),
        ))
          person,
    ];
  }

  PublicDemoSalesPerson? salesPersonById(String id) =>
      PublicDemoSalesReview.peopleIn(
        management,
        state.month,
      ).where((p) => p.id == id).firstOrNull;

  List<int> salesRecordOf(String id) =>
      PublicDemoSalesReview.recordOf(management, id);

  PublicDemoSalesGrade salesGradeOf(String id) {
    // ひより: 営業へ進んだときは営業の成績、総務・マネージャーは満足度と退職.
    if (id == PublicDemoHiyori.personId &&
        hiyori.path != PublicDemoHiyoriPath.sales) {
      return PublicDemoSalesGrade
          .values[PublicDemoHiyoriRules.gradeIndexOfPoints(hiyoriReviewPoints)];
    }
    return PublicDemoSalesReview.gradeOf(salesRecordOf(id));
  }

  /// 評価の画面に出す成績の1行（ひよりが総務・マネージャーのときは満足度と退職）.
  String salesRecordLineOf(String id, String Function(List<int>) salesLine) {
    if (id == PublicDemoHiyori.personId &&
        hiyori.path != PublicDemoHiyoriPath.sales) {
      final avg = PublicDemoSatisfaction.averageOf(satisfactionByEngineerId);
      final dep = management.departures
          .where(
            (d) =>
                PublicDemoCalendar.yearOf(d.month) ==
                PublicDemoCalendar.yearOf(state.month),
          )
          .length;
      return '社員の満足度の平均${avg.round()}・今年の退職$dep人'
          '・退職の予兆${management.warningMonths.length}人（$hiyoriReviewPoints点）';
    }
    return salesLine(salesRecordOf(id));
  }

  /// 営業の人 [id] の給与改定の答え（上げる＝true／据え置き＝false）.
  /// 成績は評価のあとに0へ戻る.
  PublicDemoAggregate answerSalesReview(String id, {required bool raise}) {
    final person = salesPersonById(id);
    final key = PublicDemoSalesReview.reviewKey(state.month, id);
    if (person == null || management.salesReviews.containsKey(key)) {
      return this;
    }
    final grade = salesGradeOf(id);
    var m = management;
    var next = this;
    final events = <PublicDemoManagementEvent>[];
    final isHiyori = id == PublicDemoHiyori.personId;
    if (raise) {
      final amount = PublicDemoSalesReview.raiseAmountFor(grade);
      final team = m.journey.salesTeam;
      if (isHiyori) {
        m = m.copyWith(
          journey: m.journey.copyWith(
            hiyori: hiyori.copyWith(reviewRaise: hiyori.reviewRaise + amount),
          ),
        );
      } else if (person.memberId == null) {
        m = m.copyWith(
          journey: m.journey.copyWith(
            salesTeam: team.copyWith(legacySalary: person.salary + amount),
          ),
        );
      } else {
        m = m.copyWith(
          journey: m.journey.copyWith(
            salesTeam: team.copyWith(
              members: [
                for (final member in team.members)
                  if (member.id == person.memberId)
                    PublicDemoSalesMember(
                      id: member.id,
                      name: member.name,
                      hiredMonth: member.hiredMonth,
                      salary: member.salary + amount,
                      profile: member.profile,
                    )
                  else
                    member,
              ],
            ),
          ),
        );
      }
      events.add(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.journey,
          text:
              '${person.name}（評価${grade.label}）の月給を'
              '${publicDemoExactManYen(amount)}上げた',
        ),
      );
      if (grade.isPoor) {
        // 成績が悪いのに上げた: ほかの社員が不公平に感じる.
        final deltas = {...m.satisfactionDeltas};
        for (final e in workflow.engineers) {
          deltas[e.id] =
              (deltas[e.id] ?? 0) + PublicDemoSalesReview.unfairRaiseDelta;
        }
        m = m.copyWith(satisfactionDeltas: deltas);
        events.add(
          PublicDemoManagementEvent(
            month: state.month,
            kind: PublicDemoManagementEventKind.journey,
            text: '成績の悪い営業を昇給させ、ほかの社員の満足度が下がった',
          ),
        );
      }
      m = m.copyWith(salesUnhappy: {...m.salesUnhappy}..remove(id));
    } else if (grade.isGood && isHiyori) {
      // ひよりは退職しない. 代わりに、半年のあいだ効きがひと段階弱まる.
      m = m.copyWith(
        journey: m.journey.copyWith(
          hiyori: hiyori.copyWith(sulkUntil: state.month + 7),
        ),
      );
      events.add(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.journey,
          text: 'ひよりは成績がよいのに据え置かれて、少しむくれている（半年、効きがひと段階弱まる）',
        ),
      );
    } else if (grade.isGood) {
      // 成績がよいのに据え置いた: 本人の不満（退職予兆）.
      m = m.copyWith(salesUnhappy: {...m.salesUnhappy, id: state.month});
      events.add(
        PublicDemoManagementEvent(
          month: state.month,
          kind: PublicDemoManagementEventKind.departureWarning,
          text: '${person.name}は成績がよいのに据え置かれ、不満がたまっている（退職の予兆）',
        ),
      );
    }
    m = m.copyWith(
      salesReviews: {...m.salesReviews, key: raise ? 'raise' : 'hold'},
      salesRecords: {
        ...m.salesRecords,
        id: const [0, 0, 0, 0],
      },
    );
    if (isHiyori && raise) {
      m = m.copyWith(
        journey: m.journey.copyWith(
          hiyori: m.journey.hiyori.copyWith(clearSulk: true),
        ),
      );
    }
    for (final event in events) {
      m = m.withEvent(event);
    }
    next = next._copyWith(state: state.withManagement(m));
    return next;
  }

  /// 営業の人 [id] が、成績がよいのに据え置かれて不満をためているか.
  bool salesIsUnhappy(String id) => management.salesUnhappy.containsKey(id);
}
