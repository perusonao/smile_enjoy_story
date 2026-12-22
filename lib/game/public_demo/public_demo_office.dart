import 'public_demo_management_state.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_workflow_state.dart';

/// オフィス4段階（Owner決定 2026-12-16）.
///
/// 会社は「ワンルーム」で始まり、人数が増えたら移転する。段階ごとに入れる
/// 人数の上限・家賃・移転費用（敷金＋礼金＋引っ越し）が決まっていて、上の
/// 段階ほど応募が増え、満足度が下がりにくく、上位帯の案件に入りやすい.
///
/// - 家賃は月末の締めで払う固定費（従来の固定費5万円の置き換え。二重に
///   数えない）。移転した月の締めから新しい家賃.
/// - 移転費用は移転した月の締めで払う。前のオフィスの敷金はそのとき戻る
///   （AIの判断。PR本文に記載）.
/// - 敷金は年度末評価（企業価値）で資産として数える.
enum PublicDemoOfficeStage {
  oneRoom(1, 'ワンルーム', 5, 80000, 0, 0, 0),
  smallOffice(2, '小さなオフィス', 8, 180000, 360000, 180000, 100000),
  stationOffice(3, '駅前オフィス', 12, 320000, 640000, 320000, 150000),
  buildingFloor(4, 'ビル1フロア', 20, 550000, 1100000, 550000, 250000);

  const PublicDemoOfficeStage(
    this.level,
    this.label,
    this.capacity,
    this.monthlyRent,
    this.deposit,
    this.keyMoney,
    this.movingFee,
  );

  /// 段階（1〜4）.
  final int level;
  final String label;

  /// 入れる人数の上限（社員・総務・営業担当の合計）.
  final int capacity;

  /// 家賃（月額）.
  final int monthlyRent;

  /// 敷金（年度末評価で資産として数える）.
  final int deposit;

  /// 礼金（戻らない）.
  final int keyMoney;

  /// 引っ越し費用.
  final int movingFee;

  /// 移転費用＝敷金＋礼金＋引っ越し.
  int get moveCost => deposit + keyMoney + movingFee;

  /// グレード効果: 応募の多さ（応募数の抽選に足す点。100点満点で、高いほど
  /// 応募が多い）。AIの判断（PR本文に記載）.
  int get applicantRollBonus => (level - 1) * 15;

  /// グレード効果: 満足度の下限（これより下がらない）。AIの判断.
  int get satisfactionFloor => switch (this) {
    oneRoom => 0,
    smallOffice => 15,
    stationOffice => 20,
    buildingFloor => 25,
  };

  /// グレード効果: 上位帯の案件の面談の見込みに足す点（客先からの信頼）。
  /// AIの判断.
  int get upperBandChanceBonus => (level - 1) * 4;

  PublicDemoOfficeStage? get next =>
      level < values.length ? values[level] : null;

  /// これより上の段階（移転先の候補）.
  List<PublicDemoOfficeStage> get higher =>
      values.where((stage) => stage.level > level).toList();

  static PublicDemoOfficeStage? fromLevel(Object? level) =>
      values.where((stage) => stage.level == level).firstOrNull;
}

/// オフィスの状態の読み方（[PublicDemoManagementState.officeMoves] から）.
class PublicDemoOffice {
  const PublicDemoOffice._();

  static const PublicDemoOfficeStage initialStage =
      PublicDemoOfficeStage.oneRoom;

  /// 総務（給与は固定費の中。顔は出さない）.
  static const int generalAffairsHeadcount = 1;

  /// [month] に使っているオフィス（その月に移転していれば移転先）.
  static PublicDemoOfficeStage stageIn(
    PublicDemoManagementState management,
    int month,
  ) {
    var stage = initialStage;
    var latest = -1;
    for (final entry in management.officeMoves.entries) {
      final moved = int.tryParse(entry.key);
      if (moved == null || moved > month || moved < latest) continue;
      final to = PublicDemoOfficeStage.fromLevel(entry.value);
      if (to == null) continue;
      latest = moved;
      stage = to;
    }
    return stage;
  }

  /// [month] より前のオフィス（[month] に移転していなければ同じ）.
  static PublicDemoOfficeStage stageBefore(
    PublicDemoManagementState management,
    int month,
  ) => stageIn(management, month - 1);

  static bool movedIn(PublicDemoManagementState management, int month) =>
      management.officeMoves.containsKey('$month');

  /// [month] の締めで払う家賃.
  static int rentFor(PublicDemoManagementState management, int month) =>
      stageIn(management, month).monthlyRent;

  /// [month] の締めで払う移転のお金（移転費用−戻る敷金）。移転しない月は0.
  static int moveCashFor(PublicDemoManagementState management, int month) {
    if (!movedIn(management, month)) return 0;
    return stageIn(management, month).moveCost -
        stageBefore(management, month).deposit;
  }

  /// 移転した月の見込み（2026-12-22 指摘3）: 家賃は移転した月の締めから新しい
  /// 額になる（[rentFor]）ので、その月の締めで払うのは「新しい家賃＋移転する
  /// お金」. 判断シート・会計の行・お金の見込みが同じ数字になるよう、ここで
  /// 1つに決める.
  static ({int rent, int move, int total}) moveMonthPayment(
    PublicDemoOfficeStage from,
    PublicDemoOfficeStage to,
  ) {
    final move = netMoveCost(from, to);
    return (rent: to.monthlyRent, move: move, total: to.monthlyRent + move);
  }

  /// 移転するときに払うお金（[to] の移転費用−今の敷金）.
  static int netMoveCost(
    PublicDemoOfficeStage from,
    PublicDemoOfficeStage to,
  ) => to.moveCost - from.deposit;

  /// 預けている敷金（年度末評価の資産）。[month] の締めが済んでいない移転は
  /// まだ払っていないので、前のオフィスの敷金.
  static int depositHeld(
    PublicDemoManagementState management, {
    required int month,
    required bool monthClosed,
  }) => monthClosed
      ? stageIn(management, month).deposit
      : stageBefore(management, month).deposit;

  /// オフィスにいる人数（総員）: 名簿の社員（創業メンバー・入社した人）＋
  /// 内定を承諾してまだ入社していない人＋総務＋営業担当.
  static int headcount({
    required PublicDemoWorkflowState workflow,
    required PublicDemoManagementState management,
  }) => breakdown(workflow: workflow, management: management).total;

  /// オフィスにいる人数の内訳（HOME・社員タブ・採用画面で共通の数え方）.
  static PublicDemoOfficeHeadcountBreakdown breakdown({
    required PublicDemoWorkflowState workflow,
    required PublicDemoManagementState management,
  }) {
    final departed = {
      for (final departure in management.departures) departure.engineerId,
    };
    final engineerIds = <String>{
      for (final engineer in workflow.engineers)
        if (!departed.contains(engineer.id)) engineer.id,
      for (final applicant in workflow.applicants)
        if (applicant.hasJoined && !departed.contains(applicant.id))
          applicant.id,
    };
    final joiningIds = <String>{
      for (final applicant in workflow.applicants)
        if (!applicant.hasJoined &&
            isCommitted(applicant) &&
            !departed.contains(applicant.id) &&
            !engineerIds.contains(applicant.id))
          applicant.id,
    };
    final salesStaff =
        (management.salesRepHiredMonth != null ? 1 : 0) +
        management.journey.salesTeam.members.length +
        (management.secondStaffHiredMonth != null ? 1 : 0);
    return PublicDemoOfficeHeadcountBreakdown(
      engineers: engineerIds.length,
      joining: joiningIds.length,
      generalAffairs: generalAffairsHeadcount,
      salesStaff: salesStaff,
    );
  }

  /// 内定を承諾し、入社を待っている（または入社前の営業中の）応募者.
  static bool isCommitted(PublicDemoApplicant applicant) => const {
    PublicDemoApplicantStage.offerAccepted,
    PublicDemoApplicantStage.preEntrySkillSheet,
    PublicDemoApplicantStage.preEntrySelling,
    PublicDemoApplicantStage.preEntryIntroduced,
    PublicDemoApplicantStage.preEntryPartnerPassed,
    PublicDemoApplicantStage.preEntryPartnerFailed,
    PublicDemoApplicantStage.preEntryClientPassed,
    PublicDemoApplicantStage.preEntryClientFailed,
    PublicDemoApplicantStage.juneOrdered,
  }.contains(applicant.stage);
}

/// オフィス人数の内訳（HOME・社員タブ・採用画面で同じ数え方を共有する）.
class PublicDemoOfficeHeadcountBreakdown {
  const PublicDemoOfficeHeadcountBreakdown({
    required this.engineers,
    required this.joining,
    required this.generalAffairs,
    required this.salesStaff,
  });

  /// 在籍エンジニア（退職除く）.
  final int engineers;

  /// 内定承諾済み・入社予定のエンジニア（まだ入社していない人）.
  final int joining;

  /// 総務（ひより）.
  final int generalAffairs;

  /// 営業担当・マネージャー.
  final int salesStaff;

  int get total => engineers + joining + generalAffairs + salesStaff;

  /// 「社員2・ひより1・入社予定1・営業1」のような短い内訳表記.
  String get summary => [
    '社員$engineers',
    if (generalAffairs > 0) 'ひより$generalAffairs',
    if (joining > 0) '入社予定$joining',
    if (salesStaff > 0) '営業$salesStaff',
  ].join('・');
}
