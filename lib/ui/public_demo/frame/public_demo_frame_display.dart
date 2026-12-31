import '../../../game/public_demo/public_demo_exact_man.dart';
import '../../../game/public_demo/public_demo_numbers.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_assignment.dart';
import '../../../game/public_demo/public_demo_sales.dart';
import '../../../game/public_demo/public_demo_enterprise_value.dart';
import '../../../game/public_demo/public_demo_money_outlook.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_play_mode.dart';
import '../../../game/public_demo/public_demo_salary.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import 'public_demo_face.dart';

/// 再設計 第3段階「見た目と物語」: what the resident frame shows.
///
/// Pure projections of the aggregate — the frame never computes a number of
/// its own. The 稼ぐ力 is the enterprise value's own 参画粗利 (単価 − 人件費 of
/// every billing engineer, [PublicDemoEnterpriseValueBreakdown
/// .monthlyGrossProfit]); the 月末の見込み is the money outlook, a trial run
/// of this month's own close ([PublicDemoMoneyCommands.moneyOutlook]).

/// A face in the 稼ぐ力帯: 稼働 (colour), 待機 (grey) or 危険 (red: a
/// departure warning, or satisfaction under the warning line).
enum PublicDemoFaceState {
  working,
  waiting,
  danger,

  /// 受注済み・来月（または今月中）から稼働.
  pending,
}

/// 満足度の3段表示（安定／様子見／危険）.
enum PublicDemoMoodLevel {
  stable('安定'),
  watch('様子見'),
  danger('危険');

  const PublicDemoMoodLevel(this.label);
  final String label;

  /// 口の形（笑顔／真一文字／への字）.
  PublicDemoMouth get mouth => switch (this) {
    PublicDemoMoodLevel.stable => PublicDemoMouth.smile,
    PublicDemoMoodLevel.watch => PublicDemoMouth.flat,
    PublicDemoMoodLevel.danger => PublicDemoMouth.frown,
  };

  static PublicDemoMoodLevel of({
    required int satisfaction,
    required bool warned,
    int earlyMargin = 0,
  }) {
    if (warned ||
        satisfaction < PublicDemoSatisfaction.warningThreshold + earlyMargin) {
      return danger;
    }
    if (satisfaction < 50) return watch;
    return stable;
  }
}

class PublicDemoFaceDisplay {
  const PublicDemoFaceDisplay({
    required this.engineerId,
    required this.name,
    required this.state,
    this.mood = PublicDemoMoodLevel.stable,
    PublicDemoFaceState? workState,
  }) : _workState = workState;

  final String engineerId;
  final String name;
  final PublicDemoFaceState state;
  final PublicDemoFaceState? _workState;

  /// 仕事の状態（稼働／受注済み／待機）. Same as [state] unless the face is
  /// drawn as danger, which hides where the person works.
  PublicDemoFaceState get workState => _workState ?? state;
  final PublicDemoMoodLevel mood;

  PublicDemoFaceRing get ring => publicDemoRingOf(state);

  /// The one or two characters the face frame shows (the family name's
  /// first character; 絵は顔枠のみ).
  String get initial =>
      name.isEmpty ? '?' : String.fromCharCode(name.runes.first);
}

class PublicDemoFrameDisplay {
  const PublicDemoFrameDisplay({
    required this.monthLabel,
    required this.cash,
    required this.monthEndCash,
    required this.turnsRemaining,
    required this.turnCapacity,
    required this.earningPower,
    required this.faces,
    this.outlook,
    this.monthNumber,
    this.yearNumber,
  });

  /// 製品版3モード: 何年目か（体験版は null で、今までどおり年を出さない）.
  final int? yearNumber;

  /// 年度の何か月目か（4月＝1〜3月＝12）。範囲外なら null.
  final int? monthNumber;

  /// 「1/12か月目」（上部バーの月の下）.
  String? get monthProgressLabel => monthNumber == null
      ? null
      : yearNumber == null
      ? '$monthNumber/12か月目'
      : '$yearNumber年目・$monthNumber/12か月目';

  /// Max faces the band draws before "+n".
  static const int maxFaces = 8;

  final String monthLabel;
  final int cash;

  /// Projected cash at this month's close (null once no close is ahead:
  /// the year is complete or the run has ended). お金の見込み統一: it used to
  /// be labelled 来月末 though it was always this month's close.
  final int? monthEndCash;

  /// This month's money outlook behind [monthEndCash] (the 内訳シート).
  final PublicDemoMoneyOutlook? outlook;

  /// 「9月末」: the month [monthEndCash] is for.
  String get monthEndLabel => outlook == null
      ? '$monthLabel末'
      : '${publicDemoMonthLabel(outlook!.monthNumber)}末';
  final int turnsRemaining;
  final int turnCapacity;

  /// 今月の稼ぐ力 (月額の参画粗利).
  final int earningPower;
  final List<PublicDemoFaceDisplay> faces;

  /// 画面の現金と月末の現金の差（それぞれ万円に丸めてから引く）.
  int? get monthEndDelta => monthEndCash == null
      ? null
      : PublicDemoNumbers.diffYen(monthEndCash!, cash);

  List<PublicDemoFaceDisplay> get visibleFaces =>
      faces.length <= maxFaces ? faces : faces.sublist(0, maxFaces);

  int get hiddenFaceCount =>
      faces.length <= maxFaces ? 0 : faces.length - maxFaces;

  int get waitingCount =>
      faces.where((face) => face.state == PublicDemoFaceState.waiting).length;

  int get dangerCount =>
      faces.where((face) => face.state == PublicDemoFaceState.danger).length;

  static PublicDemoFrameDisplay of(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    final outlook = aggregate.moneyOutlook;
    final value = aggregate.enterpriseValue;
    return PublicDemoFrameDisplay(
      monthLabel: publicDemoMonthLabel(state.month),
      monthNumber: state.month >= 4 && state.month <= state.runEndMonth
          ? PublicDemoCalendar.monthOfYear(state.month) - 3
          : null,
      yearNumber: state.playMode.isProduct ? state.year : null,
      cash: state.cash,
      monthEndCash: outlook?.closingCash,
      outlook: outlook,
      turnsRemaining: state.salesRemaining,
      turnCapacity: state.salesCapacity,
      earningPower: value.monthlyEarningPower,
      faces: facesOf(aggregate),
    );
  }

  /// 稼働中（社員タブの「参画中」と同じ判定）: 今月の参画名簿に入っていて、受注済み、
  /// または入社前の受注を持ったまま待機段階で入った人（次の契約を断られて
  /// 抜けた人は含めない）。
  static bool isWorking(PublicDemoAggregate aggregate, String engineerId) {
    // 社員パラメータと配置転換（2026-12-16）: 営業へ配置転換した社員は
    // 営業として働いている（待機に数えず、案件にも出さない）.
    if (isInSales(aggregate, engineerId)) return true;
    // 受託案件（2026-12-21）: 担当のあいだは働いている（待機に数えず、SESの
    // 案件にも出さない）.
    if (aggregate.management.contractWork.isStaffed(
      engineerId,
      aggregate.state.month,
    )) {
      return true;
    }
    final workflow = aggregate.workflow;
    if (!workflow
        .assignedEngineerIds(month: aggregate.state.month)
        .contains(engineerId)) {
      return false;
    }
    final engineer = workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return false;
    if (engineer.stage == PublicDemoSalesStage.ordered) return true;
    if (engineer.stage != PublicDemoSalesStage.waiting) return false;
    final assignment = workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    return assignment != null &&
        assignment.nextOrderStatus != PublicDemoNextOrderStatus.notOffered;
  }

  /// 営業へ配置転換した社員か.
  static bool isInSales(PublicDemoAggregate aggregate, String engineerId) =>
      aggregate.management.isTransferredToSales(engineerId);

  /// 社員カード・進行中の行に出す「営業」の言い方.
  static String salesPlaceOf(PublicDemoAggregate aggregate, String engineerId) {
    final month = aggregate.management.salesTransfers[engineerId];
    return month != null && month >= aggregate.state.month
        ? '営業へ配置転換（来月から）'
        : '営業';
  }

  /// Every engineer on the roster, in roster order, danger first so a face
  /// that needs the player is never hidden behind "+n".
  /// 契約が7月以降に続かず、もう稼働していない（営業に出し直せる）.
  static bool isReleased(PublicDemoAggregate aggregate, String engineerId) {
    if (isWorking(aggregate, engineerId) ||
        aggregate.staffRequestCommittedId == engineerId) {
      return false;
    }
    final assignment = aggregate.workflow.assignments
        .where((a) => a.engineerId == engineerId)
        .firstOrNull;
    return assignment != null &&
        assignment.nextOrderStatus == PublicDemoNextOrderStatus.notOffered &&
        assignment.replacementStage != PublicDemoReplacementStage.ordered;
  }

  /// 受注が決まり、稼働を待っている（来月から／今月中に稼働）.
  static bool isPending(PublicDemoAggregate aggregate, String engineerId) {
    if (isWorking(aggregate, engineerId)) return false;
    if (isReleased(aggregate, engineerId)) return false;
    final engineer = aggregate.workflow.engineers
        .where((e) => e.id == engineerId)
        .firstOrNull;
    if (engineer == null) return false;
    // 増員の要請に出すと決まった人（契約は今月の締めでできる）.
    if (aggregate.staffRequestCommittedId == engineerId) return true;
    if (engineer.stage == PublicDemoSalesStage.ordered ||
        engineer.stage == PublicDemoSalesStage.clientInterviewPassed) {
      return true;
    }
    // 6月: 7月からの切替が決まった.
    return aggregate.workflow.assignments.any(
      (a) =>
          a.engineerId == engineerId &&
          a.replacementStage == PublicDemoReplacementStage.ordered,
    );
  }

  static List<PublicDemoFaceDisplay> facesOf(PublicDemoAggregate aggregate) {
    final workflow = aggregate.workflow;
    final satisfaction = aggregate.satisfactionByEngineerId;
    final warnings = aggregate.management.warningMonths;
    final faces = <PublicDemoFaceDisplay>[
      for (final engineer in workflow.engineers)
        if (satisfaction.containsKey(engineer.id))
          () {
            final mood = PublicDemoMoodLevel.of(
              satisfaction: satisfaction[engineer.id]!,
              warned: warnings.containsKey(engineer.id),
              earlyMargin: aggregate.hiyoriEarlyMargin,
            );
            final work = isWorking(aggregate, engineer.id)
                ? PublicDemoFaceState.working
                : isPending(aggregate, engineer.id)
                ? PublicDemoFaceState.pending
                : PublicDemoFaceState.waiting;
            return PublicDemoFaceDisplay(
              engineerId: engineer.id,
              name: engineer.name,
              mood: mood,
              workState: work,
              state: mood == PublicDemoMoodLevel.danger
                  ? PublicDemoFaceState.danger
                  : work,
            );
          }(),
    ];
    int rank(PublicDemoFaceState state) => switch (state) {
      PublicDemoFaceState.danger => 0,
      PublicDemoFaceState.waiting => 1,
      PublicDemoFaceState.pending => 2,
      PublicDemoFaceState.working => 3,
    };
    final indexed = faces.asMap().entries.toList()
      ..sort((a, b) {
        final byState = rank(a.value.state).compareTo(rank(b.value.state));
        return byState != 0 ? byState : a.key.compareTo(b.key);
      });
    return [for (final entry in indexed) entry.value];
  }

  /// Monthly labour cost of [engineerId] at [month] (給与 × 1.15).
  /// 今月の請求がなく、待機している社員の人件費の合計（円）. 参画決定・営業へ
  /// の配置転換・自社開発の担当は「待機」に数えない.
  static int waitingLaborOf(PublicDemoAggregate aggregate) => [
    for (final face in facesOf(aggregate))
      if ((face.workState == PublicDemoFaceState.waiting ||
              face.workState == PublicDemoFaceState.danger) &&
          !isInSales(aggregate, face.engineerId) &&
          !aggregate.isInHouseDeveloper(face.engineerId))
        laborCostOf(aggregate, face.engineerId),
  ].fold(0, (sum, labor) => sum + labor);

  static int laborCostOf(PublicDemoAggregate aggregate, String engineerId) =>
      PublicDemoSalary.laborCostFor(monthlySalaryOf(aggregate, engineerId));

  /// Monthly salary of [engineerId] at the current month (0 if not on payroll).
  static int monthlySalaryOf(
    PublicDemoAggregate aggregate,
    String engineerId,
  ) => aggregate.management.salaryAfterRetirement(
    engineerId,
    PublicDemoSalary.currentMonthlySalaryFor(
          engineerId,
          applicants: aggregate.workflow.joinedApplicants.toList(),
          month: aggregate.state.month,
        ) ??
        0,
    aggregate.state.month,
  );
}

/// 万円 text for the frame: "543万円", "−37万円", "＋45万円".
PublicDemoFaceRing publicDemoRingOf(PublicDemoFaceState state) =>
    switch (state) {
      PublicDemoFaceState.working => PublicDemoFaceRing.working,
      PublicDemoFaceState.waiting => PublicDemoFaceRing.waiting,
      PublicDemoFaceState.danger => PublicDemoFaceRing.danger,
      PublicDemoFaceState.pending => PublicDemoFaceRing.pending,
    };

String publicDemoManYen(int yen, {bool signed = false}) {
  final man = (yen.abs() / 10000).round();
  final sign = yen < 0 ? '−' : (signed ? '+' : '');
  return '$sign$man万円';
}

/// 選択肢・判断一覧の「費用」チップの表示用の言い換え.
/// 元の文字列（`行動1`・`なし`）はそのまま持ち、画面に出すときだけ、
/// 「何が減るのか」「何もかからないのか」が単体で読める形にする.
/// ホームの判断一覧は幅に余裕があるので「行動・費用なし」「行動1回使う」と
/// 長めに書く。判断シートの選択肢は360×800ぎりぎりで、チップが1文字伸びる
/// だけで説明が折り返す（contract_talks_flow_test等が検知する）ため、
/// チップの文字は変えず、長押し・読み上げでこの言い換えを出す.
String publicDemoCostChipText(String raw) {
  if (raw == 'なし' || raw == '行動なし') return '行動・費用なし';
  if (raw == '行動1') return '行動1回使う';
  return raw.replaceAll(RegExp(r'行動1(?![0-9回])'), '行動1回');
}

/// 粗利がマイナスになる参画の赤字警告（黒字なら null）.
String? publicDemoDeficitWarning({
  required int monthlyRate,
  required int laborCost,
}) => monthlyRate >= laborCost
    ? null
    : '赤字：粗利${publicDemoExactManYen(monthlyRate - laborCost)}/月'
          '（単価${publicDemoExactManYen(monthlyRate)}＜'
          '人件費${publicDemoExactManYen(laborCost)}）';
