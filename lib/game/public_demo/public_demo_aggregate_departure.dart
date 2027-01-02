part of 'public_demo_aggregate.dart';

/// 退職の予兆が出ている人の、残るための条件（2027-01-02 昼テストプレイ:
/// 画面の「満足度35以上」と、実際の判定が違う人がいた）.
///
/// 判定（締め）と画面の文は、必ずこの1か所から出す:
/// - 帰国の予兆（外国籍）: 55以上。1on1で話していれば45以上.
/// - それ以外の退職の予兆: 35以上.
/// 期限は予兆の2か月後の締め。過ぎても退職していない人（年度の退職の上限）は、
/// 今月の締めが次の判定になる.
class PublicDemoDepartureTerms {
  const PublicDemoDepartureTerms({
    required this.homeReturn,
    required this.deadlineMonth,
    required this.capped,
  });

  final bool homeReturn;

  /// 次に判定される月（この月の締め）.
  final int deadlineMonth;

  /// 今年度の退職者が上限に達していて、この期限では退職しない.
  final bool capped;

  static int keepThresholdFor({required bool homeReturn}) => homeReturn
      ? PublicDemoForeign.homeReturnKeepSatisfaction
      : PublicDemoSatisfaction.departureThreshold;

  /// [satisfaction] で残るか（締めの判定そのもの）. [talked] は今月か先月に
  /// 1on1で話したか.
  static bool keeps({
    required bool homeReturn,
    required int satisfaction,
    required bool talked,
  }) =>
      satisfaction >= keepThresholdFor(homeReturn: homeReturn) ||
      (homeReturn &&
          talked &&
          satisfaction >= PublicDemoForeign.homeReturnKeepTalkedSatisfaction);

  /// 「満足度35以上」「満足度55以上（1on1で話せば45以上）」.
  static String keepConditionFor({required bool homeReturn}) => homeReturn
      ? '満足度${PublicDemoForeign.homeReturnKeepSatisfaction}以上'
            '（1on1で話せば${PublicDemoForeign.homeReturnKeepTalkedSatisfaction}以上）'
      : '満足度${PublicDemoSatisfaction.departureThreshold}以上';

  String get keepCondition => keepConditionFor(homeReturn: homeReturn);

  int get keepThreshold => keepThresholdFor(homeReturn: homeReturn);

  String get outcome => homeReturn ? '帰国' : '退職';

  /// 「退職の予兆。7月末までに満足度35以上へ戻さないと退職」.
  String get sentence {
    final head = homeReturn ? '帰国の予兆' : '退職の予兆';
    final deadline = publicDemoMonthLabel(deadlineMonth);
    return capped
        ? '$head。今年度はもう退職者がいるので$deadline末には$outcomeしない'
              '（$keepConditionで予兆が消える）'
        : '$head。$deadline末までに$keepConditionへ戻さないと$outcome';
  }
}

extension PublicDemoDepartureConditions on PublicDemoAggregate {
  /// [engineerId] の予兆が帰国の予兆か.
  bool isHomeReturnWarning(String engineerId) {
    final warnedAt = management.warningMonths[engineerId];
    final language = state.runtimeForOrNull(engineerId)?.language;
    return warnedAt != null &&
        language != null &&
        language.isForeign &&
        !PublicDemoSatisfaction.isFounder(engineerId) &&
        language.homeReturnSignalMonth == warnedAt;
  }

  /// 予兆が出ていない人は null.
  PublicDemoDepartureTerms? departureTermsOf(String engineerId) {
    final warnedAt = management.warningMonths[engineerId];
    if (warnedAt == null) return null;
    final due = warnedAt + PublicDemoSatisfaction.graceMonths;
    final deadline = due > state.month ? due : state.month;
    return PublicDemoDepartureTerms(
      homeReturn: isHomeReturnWarning(engineerId),
      deadlineMonth: deadline,
      capped:
          PublicDemoCalendar.yearOf(deadline) ==
              PublicDemoCalendar.yearOf(state.month) &&
          PublicDemoSatisfaction.departureCapReached(
            state: state,
            departures: management.departures,
            month: state.month,
          ),
    );
  }

  /// 今月の締めで退職・帰国する（残る条件を満たさない）予兆の人.
  bool leavesAtThisClose(String engineerId) {
    final terms = departureTermsOf(engineerId);
    if (terms == null ||
        terms.capped ||
        terms.deadlineMonth != state.month) {
      return false;
    }
    return !PublicDemoDepartureTerms.keeps(
      homeReturn: terms.homeReturn,
      satisfaction: satisfactionByEngineerId[engineerId] ?? 50,
      talked:
          management.hadOneOnOne(engineerId, state.month) ||
          management.hadOneOnOne(engineerId, state.month - 1),
    );
  }
}
