import 'public_demo_enterprise_value.dart';
import 'public_demo_state.dart';

/// 製品版3モード: 画面に出す「遊び方ごとの結果」の1行.
///
/// 体験版（1年目）は何も返さない（今までの画面のまま）.
class PublicDemoPlayModeResult {
  const PublicDemoPlayModeResult._();

  static String _man(int yen) {
    final man = (yen / 10000).round();
    final digits = man.abs().toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '${man < 0 ? '−' : ''}$digits万円';
  }

  /// 遊んでいる途中の1行（会計タブ）. [value] は今の企業価値.
  static String? progressLine(PublicDemoState state, int value) {
    final mode = state.playMode;
    if (!mode.isProduct) return null;
    final year = state.year;
    final top = PublicDemoCompanyTitle.sThresholdForYear(year);
    return switch (mode.kind) {
      PublicDemoPlayModeKind.goal => () {
        final target = mode.goal!.targetValue;
        final left = target - value;
        return left > 0
            ? '${mode.label}：あと${_man(left)}（$year/${PublicDemoPlayMode.goalMaxYears}年目）'
            : '${mode.label}：企業価値は目標に届いています。3月の決算で達成が確定します';
      }(),
      PublicDemoPlayModeKind.untilBankruptcy =>
        '${mode.label}：$year年目（最長${PublicDemoPlayMode.untilBankruptcyMaxYears}年）・'
            '企業価値${_man(top)}以上で今年の称号S',
      _ => '${mode.label}：$year/${mode.years}年目・企業価値${_man(top)}以上で今年の称号S',
    };
  }

  /// 年度の途中の締め（最後の年でない3月）の結果1行（月末の報告）.
  /// [closedMonth] が年度末でなければ null.
  static String? yearEndLine(PublicDemoState state, int closedMonth) {
    final mode = state.playMode;
    if (!mode.isProduct ||
        !PublicDemoCalendar.isFiscalYearEnd(closedMonth) ||
        closedMonth >= state.runEndMonth ||
        state.financialStatus.isTerminal) {
      return null;
    }
    final year = PublicDemoCalendar.yearOf(closedMonth);
    if (mode.yearValues.length < year) return null;
    final value = mode.yearValues[year - 1];
    final title = PublicDemoCompanyTitle.forYearValue(value, year: year);
    final goalPart = switch (mode.goal) {
      final goal? =>
        '目標${_man(goal.targetValue)}まであと${_man(goal.targetValue - value)}。',
      null => '',
    };
    // 前年比（Owner決定 2026-12-21）.
    final previous = year >= 2 && mode.yearValues.length >= year - 1
        ? mode.yearValues[year - 2]
        : 0;
    final yoy = previous > 0
        ? '（前年比${value >= previous ? '+' : '−'}${_man((value - previous).abs())}）'
        : '';
    return '$year年目の結果：企業価値${_man(value)}$yoy・称号${title.label}。'
        '$goalPart${year + 1}年目へ進みます';
  }

  /// 遊び方が終わったときの結果1行（月末の報告・会計タブ）.
  /// まだ終わっていなければ null. [value] は終わったときの企業価値.
  static String? finalLine(PublicDemoState state, int value) {
    final mode = state.playMode;
    if (!mode.isProduct) return null;
    final ended = state.fiscalYearCompleted || state.financialStatus.isTerminal;
    if (!ended) return null;
    final year = state.year;
    if (state.financialStatus.isTerminal) {
      final survived = year - 1;
      return switch (mode.kind) {
        PublicDemoPlayModeKind.untilBankruptcy =>
          '${mode.label}：$year年目で資金が尽きた。'
              '${survived > 0 ? '$survived年もちこたえた' : '1年目を越えられなかった'}',
        PublicDemoPlayModeKind.goal =>
          '${mode.label}：$year年目で資金が尽き、目標に届かなかった（称号D）',
        _ => '${mode.label}：$year年目で資金が尽きた（称号D）',
      };
    }
    return switch (mode.kind) {
      PublicDemoPlayModeKind.goal =>
        value >= mode.goal!.targetValue
            ? '${mode.label}：$year年で目標に届いた。称号'
                  '${PublicDemoCompanyTitle.forGoalYears(year).label}'
            : '${mode.label}：${PublicDemoPlayMode.goalMaxYears}年で目標に届かなかった。'
                  '企業価値${_man(value)}（称号D）',
      PublicDemoPlayModeKind.untilBankruptcy =>
        '${mode.label}：最長の${PublicDemoPlayMode.untilBankruptcyMaxYears}年をもちこたえた。'
            '企業価値${_man(value)}・称号'
            '${PublicDemoCompanyTitle.forYearValue(value, year: year).label}',
      _ =>
        '${mode.label}の結果：企業価値${_man(value)}・称号'
            '${PublicDemoCompanyTitle.forYearValue(value, year: year).label}',
    };
  }

  /// 遊び方が終わったときの称号（体験版は年の称号のまま）.
  static PublicDemoCompanyTitle finalTitle(PublicDemoState state, int value) {
    final mode = state.playMode;
    if (state.financialStatus.isTerminal && mode.isProduct) {
      return PublicDemoCompanyTitle.d;
    }
    if (mode.isGoal) {
      return value >= mode.goal!.targetValue
          ? PublicDemoCompanyTitle.forGoalYears(state.year)
          : PublicDemoCompanyTitle.d;
    }
    return PublicDemoCompanyTitle.forYearValue(value, year: state.year);
  }
}
