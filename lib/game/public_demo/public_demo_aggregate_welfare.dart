part of 'public_demo_aggregate.dart';

/// 福利厚生パッケージ3段階（Owner決定 2026-12-18）: 今の段階・費用・変更.
extension PublicDemoWelfareCommands on PublicDemoAggregate {
  /// 今月の福利厚生（今月変えていれば変えた後）.
  PublicDemoWelfarePackage get welfarePackage =>
      PublicDemoWelfare.packageIn(management, state.month);

  /// 福利厚生の費用がかかる人数（名簿のエンジニア。営業へ配置転換した人も
  /// 社員なので数える。総務・雇った営業担当・マネージャーは数えない）.
  int get welfareHeadcount => workflow.engineers.length;

  /// [package] にしたときの月の費用（今の人数で）.
  int welfareMonthlyCostOf(PublicDemoWelfarePackage package) =>
      package.monthlyCostPerPerson * welfareHeadcount;

  /// [month] の締めで払う福利厚生の費用.
  int welfareCostFor(int month) =>
      PublicDemoWelfare.costFor(management, month, headcount: welfareHeadcount);

  /// 今月、福利厚生を見直せるか（2年目以降の4月・10月、年度が続いている）.
  bool get canReviewWelfare =>
      !state.isCloseBlocked && PublicDemoWelfare.isChangeMonth(state.month);

  /// [to] に変えられない理由（空なら変えられる）.
  List<String> welfareChangeBlockers(PublicDemoWelfarePackage to) => [
    if (state.isCloseBlocked) '年度が終わっています',
    if (!PublicDemoWelfare.isChangeMonth(state.month))
      state.year < PublicDemoWelfare.firstChangeYear
          ? '1年目は基本のままです'
          : '変えられるのは4月と10月だけです',
    if (to == welfarePackage) '今と同じ段階です',
    if (to.level > welfarePackage.level && state.isFinanciallyRestricted)
      '資金が足りないあいだは上げられません',
  ];

  /// 福利厚生を [to] に変える（行動は使わない）。今月の締めから新しい費用に
  /// なり、満足度の下限・応募・希望給与・退職予兆も今月から変わる.
  PublicDemoAggregate changeWelfare(PublicDemoWelfarePackage to) {
    if (welfareChangeBlockers(to).isNotEmpty) return this;
    final before = welfarePackage;
    final changes = {...management.welfareChanges};
    // 同じ月のうちに元へ戻したら、変えなかったことにする.
    if (PublicDemoWelfare.packageBefore(management, state.month) == to) {
      changes.remove('${state.month}');
    } else {
      changes['${state.month}'] = to.level;
    }
    final lowered = to.level < before.level;
    return _copyWith(
      state: state.withManagement(
        management
            .copyWith(welfareChanges: changes)
            .withEvent(
              PublicDemoManagementEvent(
                month: state.month,
                kind: PublicDemoManagementEventKind.welfareChange,
                text:
                    '福利厚生を${before.label}から${to.label}に${lowered ? '下げた（満足度が一時的に下がる）' : '変えた'}',
              ),
            ),
      ),
    );
  }

  /// 締めで払った福利厚生の費用を残す（会計・月末の結果の内訳に使う）.
  PublicDemoAggregate _withWelfareCost(PublicDemoAggregate closed) {
    if (identical(closed, this)) return closed;
    final cost = welfareCostFor(state.month);
    if (cost == 0) return closed;
    final m = closed.management;
    return closed._copyWith(
      state: closed.state.withManagement(
        m.copyWith(welfareCosts: {...m.welfareCosts, '${state.month}': cost}),
      ),
    );
  }
}
