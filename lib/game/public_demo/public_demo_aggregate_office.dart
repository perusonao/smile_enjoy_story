part of 'public_demo_aggregate.dart';

/// オフィス4段階（Owner決定 2026-12-16）: 今のオフィス・人数・移転.
extension PublicDemoOfficeCommands on PublicDemoAggregate {
  /// 今月使っているオフィス（今月移転していれば移転先）.
  PublicDemoOfficeStage get officeStage =>
      PublicDemoOffice.stageIn(management, state.month);

  /// 社員（エンジニア）の人数: 社員タブの「社員N名」・解放条件の「社員N名
  /// 以上」・年度結果の社員数がすべて同じ数（2026-12-22 人数の数え方の統一）.
  /// オフィスの人数 [officeHeadcount] は、これに総務・営業担当・入社予定の
  /// 人を足した数で、「社員」とは別の数え方（定員の判定に使う）.
  int get employeeCount => state.engineerCount;

  /// オフィスにいる人数（社員・総務・営業担当。社長は数えない）.
  int get officeHeadcount => PublicDemoOffice.headcount(
    workflow: workflow,
    management: management,
  );

  /// オフィスにいる人数の内訳（HOME・社員タブ・採用画面で共通）.
  PublicDemoOfficeHeadcountBreakdown get officeBreakdown =>
      PublicDemoOffice.breakdown(workflow: workflow, management: management);

  /// オフィスがいっぱいで、これ以上採用できない.
  bool get officeIsFull => officeHeadcount >= officeStage.capacity;

  /// [to] へ移転するときに払うお金（移転費用−今の敷金）.
  int officeMoveCostTo(PublicDemoOfficeStage to) =>
      PublicDemoOffice.netMoveCost(officeStage, to);

  /// [to] へ移転できない理由（空なら移転できる）.
  List<String> officeMoveBlockers(PublicDemoOfficeStage to) => [
    if (state.isCloseBlocked) '年度が終わっています',
    if (to.level <= officeStage.level) '今より広いオフィスにだけ移れます',
    if (PublicDemoOffice.movedIn(management, state.month)) '今月はもう移転しました',
    if (state.isFinanciallyRestricted) '資金不足のあいだは移転できません',
    if (state.salesRemaining <= 0) '今月の行動は使い切り（来月回復）',
    if (!publicDemoCanAfford(state.cash, officeMoveCostTo(to)))
      publicDemoShortCashReason(officeMoveCostTo(to)),
  ];

  /// [to] へ移転する（行動を1回使う）。家賃は今月の締めから新しい額になり、
  /// 移転費用は今月の締めで払う（前のオフィスの敷金はそのとき戻る）.
  PublicDemoAggregate moveOffice(PublicDemoOfficeStage to) {
    if (officeMoveBlockers(to).isNotEmpty) return this;
    final slotted = state.useSalesSlot();
    return _copyWith(
      state: slotted.withManagement(
        management
            .copyWith(
              officeMoves: {...management.officeMoves, '${state.month}': to.level},
            )
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.officeMove,
                text:
                    '${to.label}に移転した（最大${to.capacity}人・家賃${to.monthlyRent ~/ 10000}万円/月）',
              ),
            ),
      ),
    );
  }
}
