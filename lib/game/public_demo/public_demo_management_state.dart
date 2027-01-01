import 'public_demo_bonus.dart';
import 'public_demo_client_book.dart';
import 'public_demo_contract.dart';
import 'public_demo_contract_talks.dart';
import 'public_demo_editor.dart';
import 'public_demo_event_arc.dart';
import 'public_demo_first_ask.dart';
import 'public_demo_journey.dart';
import 'public_demo_nurture.dart';
import 'public_demo_one_on_one_game.dart';
import 'public_demo_troubles.dart';
import 'public_demo_partner_staff.dart';
import 'public_demo_employee_traits.dart';
import 'public_demo_play_mode.dart';
import 'public_demo_industry_news.dart';
import 'public_demo_in_house.dart';
import 'public_demo_contract_work.dart';
import 'public_demo_privacy_cert.dart';
import 'public_demo_random_event.dart';
import 'public_demo_referral.dart';
import 'public_demo_retirement.dart';
import 'public_demo_reputation.dart';
import 'public_demo_return_day.dart';
import 'public_demo_sales_applicant.dart';

/// 再設計 第2段階「判断の密度」: lead or team project (Owner決定の9月リード
/// 案件・10月チーム案件).
enum PublicDemoTeamProjectKind {
  lead('リード案件', 'lead'),
  team('チーム案件', 'team');

  const PublicDemoTeamProjectKind(this.label, this.key);

  final String label;
  final String key;

  static PublicDemoTeamProjectKind? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// One thing that happened at a month's close or by a management command —
/// what the player reads as 「今月の出来事」.
enum PublicDemoManagementEventKind {
  renewal,
  departureWarning,
  warningCleared,
  departure,
  oneOnOne,
  salesRepHired,
  salesRepJoined,
  teamProjectWon,
  teamProjectRejected,
  teamProjectStarted,

  /// 再設計 第3段階: a 山場 decision the player made.
  story,

  /// 再設計 第4段階: a random event and how it turned out.
  randomEvent,

  /// 再設計 第4段階: the company's reputation moved at a close.
  reputation,

  /// 取引先の倒産: 兆し（支払いの遅れ・噂）と倒産.
  clientBankruptcy,

  /// オフィス4段階: the company moved to a bigger office.
  officeMove,

  /// 社員パラメータと配置転換（2026-12-16）: 健康・勤怠・素行の問題.
  employeeProblem,

  /// 社員パラメータと配置転換: 社員のパラメータが分かった.
  traitRevealed,

  /// 社員パラメータと配置転換: エンジニアから営業へ配置転換した.
  salesTransfer,

  /// スキルシートの「盛り」（2026-12-17）: 盛ったことがばれて契約が終わった.
  paddingExposed,

  /// 営業担当の応募者（2026-12-17）: 営業の応募が来た.
  salesApplicantArrived,

  /// 営業担当の応募者: 採用を提示したが、入社を断られた.
  salesOfferDeclined,

  /// 帰社日（2026-12-17）: その月の帰社日の結果.
  returnDay,

  /// BP人材（2026-12-18）: 協力会社の人材の受注・見送り・契約終了.
  partnerStaff,

  /// 福利厚生パッケージ（2026-12-18）: 福利厚生の段階を変えた.
  welfareChange,

  /// 紹介手当（2026-12-27）: 手当の変更・紹介・支払い.
  referral,

  /// 撤退・契約終了・相談（2026-12-18）: 社員からの相談と、その答え.
  consultation,

  /// 撤退・契約終了・相談: 契約の途中で現場から引き上げた.
  withdrawal,

  /// 撤退・契約終了・相談: 即日退職・退職代行.
  suddenQuit,

  /// 撤退・契約終了・相談: 代わりの人を当てたか、契約が終わったか.
  vacancy,

  /// 定年・再雇用: 判断と、定年・再雇用の満了による退職.
  retirement,

  /// トラブルイベント（2026-12-18）: 社員のトラブルと、その対応の結果.
  trouble,

  /// トラブルイベント: セキュリティ研修を受けた.
  securityTraining,

  /// 育成とエピソード（2026-12-18）: 特訓・社員の物語・成長・教育・BP試用の記録.
  nurture,

  /// 面白さ追加（2026-12-20）: 私生活エピソード・客先担当者・節目の記録.
  journey,

  /// Pマーク／ISMS（2026-12-20）: 申請・取得・維持費.
  privacyCert,

  /// 外国籍エンジニアの仕組み（2026-12-20）: 日本語研修・在留資格の更新・
  /// 期限切れ・帰国の予兆.
  foreign,

  /// 組織編成（2026-12-20）: グループ・リーダー・昇進・降格・休職の記録.
  organization,

  /// 業界ニュース（2026-12-20）: 悪いニュースへの対応の記録.
  industryNews,

  /// 自社開発（2026-12-21）: 開始・毎月の手応え・リリース・撤退の記録.
  inHouse,

  /// 受託案件（2026-12-21）: 受注・遅れの判断・納品・失敗の記録.
  contractWork,

  /// 単価の変更: 参画中の契約の単価が動いた理由と金額（2027-01-01）.
  rateChange;

  static PublicDemoManagementEventKind? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

class PublicDemoManagementEvent {
  const PublicDemoManagementEvent({
    required this.month,
    required this.kind,
    required this.text,
    this.engineerId,
  });

  /// Internal month the event belongs to (the month that was closed, or
  /// the month a command was taken in).
  final int month;
  final PublicDemoManagementEventKind kind;
  final String? engineerId;

  /// Player-facing one-line description (Japanese).
  final String text;

  Map<String, dynamic> toJson() => {
    'month': month,
    'kind': kind.name,
    if (engineerId != null) 'engineerId': engineerId,
    'text': text,
  };

  factory PublicDemoManagementEvent.fromJson(Map<String, dynamic> json) {
    final kind = PublicDemoManagementEventKind.fromName(json['kind']);
    final month = json['month'];
    final text = json['text'];
    final engineerId = json['engineerId'];
    if (kind == null ||
        month is! int ||
        text is! String ||
        (engineerId != null && engineerId is! String)) {
      throw const FormatException('Invalid management event');
    }
    return PublicDemoManagementEvent(
      month: month,
      kind: kind,
      text: text,
      engineerId: engineerId as String?,
    );
  }
}

/// 退職の記録（2026-12-21）: 退職した理由の分類. 1行で読める文は [label].
///
/// 退職の処理（月末）が決めた経路そのものを残す。あとから推測した理由は
/// 入れない（古いセーブには理由が無く、[PublicDemoDeparture.reason] が
/// null のまま）.
enum PublicDemoDepartureReason {
  /// 満足度が下がり続けた（ほかの理由が目立たないとき）.
  lowSatisfaction('満足度の低下'),

  /// 待機が長く続いて満足度が下がった.
  waiting('待機が長く続き、満足度が低下'),

  /// 給与が相場より低くて満足度が下がった.
  salary('給与への不満（相場より低い給与）'),

  /// 単価に見合わない働きで満足度が下がった.
  rate('単価への不満'),

  /// 力を持て余して満足度が下がった.
  underused('力を持て余し、満足度が低下'),

  /// 勤務形態が希望と合わなくて満足度が下がった.
  workStyle('勤務形態が希望と合わず、満足度が低下'),

  /// 母国へ帰る（外国籍の人）.
  returnHome('帰国（母国で働くことを選んだ）'),

  /// 相談を受け入れて、本人の希望どおり退職した.
  consultation('本人の希望（相談で退職を受け入れた）'),

  /// 相談を放っておいた・無理を続けさせたために、即日退職した.
  suddenQuit('即日退職（相談を放置・無理が続いた）'),

  /// 上と同じ理由で、退職代行から連絡が来た.
  agency('退職代行（相談を放置・無理が続いた）'),

  /// 定年退職（60歳で再雇用しなかった）.
  retirement('定年退職'),

  /// 再雇用の期間が終わった（65歳）.
  reemploymentEnd('再雇用の満了（65歳）');

  const PublicDemoDepartureReason(this.label);

  final String label;

  static PublicDemoDepartureReason? fromName(Object? name) {
    for (final reason in values) {
      if (reason.name == name) return reason;
    }
    return null;
  }
}

/// An engineer who left the company (満足度→退職予兆→退職).
class PublicDemoDeparture {
  const PublicDemoDeparture({
    required this.engineerId,
    required this.name,
    required this.month,
    required this.monthlySalary,
    required this.wasFounder,
    this.reason,
    this.joinedMonth,
  });

  final String engineerId;
  final String name;

  /// The month whose close the engineer left at.
  final int month;
  final int monthlySalary;

  /// A founding member (佐藤・鈴木): their salary sits in the baseline
  /// expenses, so it is taken back out of the monthly expenses from the
  /// next month on.
  final bool wasFounder;

  /// 退職の記録（2026-12-21）: 退職した理由. 以前のセーブの記録には無く
  /// （null）、そのときは理由を出さない（書かれるのは値があるときだけ）.
  final PublicDemoDepartureReason? reason;

  /// 退職の記録（2026-12-21）: 働き始めた月（内部の月）. 以前のセーブの
  /// 記録には無い（null）。創業メンバーは [PublicDemoCalendar.firstMonth]
  /// から数える（[tenureStartMonth]）.
  final int? joinedMonth;

  /// 定年・再雇用の満了による退職か。会社の都合・不満の退職ではないので、
  /// 評判・同僚の満足度・退職の上限・企業価値の退職の損失に数えない.
  bool get isRetirement =>
      reason == PublicDemoDepartureReason.retirement ||
      reason == PublicDemoDepartureReason.reemploymentEnd;

  /// 在籍期間の数え始めの月. 分からない人は null.
  int? get tenureStartMonth =>
      joinedMonth ?? (wasFounder ? PublicDemoCalendar.firstMonth : null);

  /// 在籍した月数（入社した月と退職した月を含む）. 分からないときは null.
  int? get tenureMonths {
    final start = tenureStartMonth;
    if (start == null || month < start) return null;
    return month - start + 1;
  }

  Map<String, dynamic> toJson() => {
    'engineerId': engineerId,
    'name': name,
    'month': month,
    'monthlySalary': monthlySalary,
    'wasFounder': wasFounder,
    // 退職の記録（2026-12-21）: 値があるときだけ書く（以前のセーブは同じ形
    // のまま読み書きできる）.
    if (reason != null) 'reason': reason!.name,
    if (joinedMonth != null) 'joinedMonth': joinedMonth,
  };

  factory PublicDemoDeparture.fromJson(Map<String, dynamic> json) {
    final id = json['engineerId'];
    final name = json['name'];
    final month = json['month'];
    final salary = json['monthlySalary'];
    final founder = json['wasFounder'];
    final joined = json['joinedMonth'];
    if (id is! String ||
        name is! String ||
        month is! int ||
        salary is! int ||
        salary < 0 ||
        founder is! bool ||
        (joined != null && joined is! int)) {
      throw const FormatException('Invalid departure');
    }
    return PublicDemoDeparture(
      engineerId: id,
      name: name,
      month: month,
      monthlySalary: salary,
      wasFounder: founder,
      // 知らない理由の名前（新しい版のセーブ）は、理由なしとして読む.
      reason: PublicDemoDepartureReason.fromName(json['reason']),
      joinedMonth: joined as int?,
    );
  }
}

/// A lead/team project the client accepted, waiting to start next month.
class PublicDemoPendingTeamContract {
  const PublicDemoPendingTeamContract({
    required this.kind,
    required this.memberIds,
    required this.wonMonth,
    required this.projectName,
  });

  final PublicDemoTeamProjectKind kind;
  final List<String> memberIds;
  final int wonMonth;
  final String projectName;

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'memberIds': memberIds,
    'wonMonth': wonMonth,
    'projectName': projectName,
  };

  factory PublicDemoPendingTeamContract.fromJson(Map<String, dynamic> json) {
    final kind = PublicDemoTeamProjectKind.fromName(json['kind']);
    final members = json['memberIds'];
    final month = json['wonMonth'];
    final name = json['projectName'];
    if (kind == null ||
        members is! List ||
        members.any((id) => id is! String) ||
        month is! int ||
        name is! String) {
      throw const FormatException('Invalid pending team contract');
    }
    return PublicDemoPendingTeamContract(
      kind: kind,
      memberIds: List.unmodifiable(members.cast<String>()),
      wonMonth: month,
      projectName: name,
    );
  }
}

/// 再設計 第2段階: the management facts stage 2 adds — satisfaction
/// changes, departure warnings, 1on1s, renewal choices, departures, the
/// sales rep, lead/team projects and which archetype candidates already
/// appeared. Lives on [PublicDemoState] (additive JSON: a stage-1 save
/// loads as [PublicDemoManagementState.initial]).
class PublicDemoManagementState {
  const PublicDemoManagementState({
    this.satisfactionDeltas = const {},
    this.warningMonths = const {},
    this.oneOnOneMonths = const {},
    this.renewalChoices = const {},
    this.departures = const [],
    this.salesRepHiredMonth,
    this.teamProposalMonths = const {},
    this.wonTeamProjects = const [],
    this.pendingTeamContract,
    this.metArchetypes = const [],
    this.events = const [],
    this.storyChoices = const {},
    this.cashHistory = const {},
    this.reputationValue,
    this.randomEvents = const {},
    this.randomEventChoices = const {},
    this.eventCash = const {},
    this.eventSigns = const {},
    this.salaryPremiums = const {},
    this.clientBookValue,
    this.receivableShares = const {},
    this.monthPlans = const {},
    this.officeMoves = const {},
    this.traitKnowledge = const {},
    this.salesTransfers = const {},
    this.attendanceIssueMonths = const {},
    this.joinMonths = const {},
    this.salesApplicant,
    this.salesRepName,
    this.salesApplicantsMet = 0,
    this.returnDayChoices = const {},
    this.returnDayCosts = const {},
    this.returnDayActivities = const {},
    this.returnDayIntroduced = const [],
    this.salesRecords = const {},
    this.salesReviews = const {},
    this.salesUnhappy = const {},
    this.secondStaffKind,
    this.secondStaffHiredMonth,
    this.partnerContracts = const [],
    this.partnerAttempts = const [],
    this.welfareChanges = const {},
    this.welfareCosts = const {},
    this.referralAllowanceAmount = 0,
    this.referrals = const [],
    this.retirements = const {},
    this.contractTalksValue,
    this.hiringInterviews = const {},
    this.oneOnOneGames = const {},
    this.troublesValue,
    this.nurtureValue,
    this.editorValue,
    this.firstAsks = const [],
    this.journeyValue,
    this.bonusValue,
    this.privacyValue,
    this.industryNewsValue,
    this.inHouseValue,
    this.contractWorkValue,
  });

  static const initial = PublicDemoManagementState();

  /// Accumulated satisfaction change per engineer on top of their base
  /// (founder morale / hire's joining morale): see [PublicDemoSatisfaction].
  final Map<String, int> satisfactionDeltas;

  /// Engineers under a departure warning (退職予兆) → the month whose close
  /// raised it. The decision falls two months later.
  final Map<String, int> warningMonths;

  /// Months each engineer had a 1on1 in.
  final Map<String, List<int>> oneOnOneMonths;

  /// This month's renewal choice per engineer whose contract ends this
  /// month. Cleared at every close.
  final Map<String, PublicDemoRenewalChoice> renewalChoices;

  /// 定年・再雇用の判断（社員id → 記録. 1人1回）.
  final Map<String, PublicDemoRetirement> retirements;

  final List<PublicDemoDeparture> departures;

  /// 退職の記録（2026-12-21）: [departure] の理由. 記録に理由があればそれを、
  /// 古いセーブの記録（理由なし）は、その月に残っている退職の出来事の文面
  /// から読む. どちらにも無ければ null（理由は出さない）.
  PublicDemoDepartureReason? departureReasonOf(PublicDemoDeparture departure) {
    final recorded = departure.reason;
    if (recorded != null) return recorded;
    for (final event in events) {
      if (event.engineerId != departure.engineerId ||
          event.month != departure.month) {
        continue;
      }
      if (event.kind == PublicDemoManagementEventKind.suddenQuit) {
        return event.text.contains('退職代行')
            ? PublicDemoDepartureReason.agency
            : PublicDemoDepartureReason.suddenQuit;
      }
      if (event.kind != PublicDemoManagementEventKind.departure) continue;
      if (event.text.contains('帰国した')) {
        return PublicDemoDepartureReason.returnHome;
      }
      if (event.text.contains('退職を受け入れた')) {
        return PublicDemoDepartureReason.consultation;
      }
      if (event.text.contains('が退職した')) {
        return PublicDemoDepartureReason.lowSatisfaction;
      }
    }
    return null;
  }

  /// 退職の記録（2026-12-21）: 退職した人を、新しい順に.
  List<PublicDemoDeparture> get departuresNewestFirst {
    final indexed = [
      for (var i = 0; i < departures.length; i++) (i, departures[i]),
    ];
    // 同じ月は、あとから記録した人を先に（並べ替えの順序に頼らない）.
    indexed.sort((a, b) {
      final byMonth = b.$2.month.compareTo(a.$2.month);
      return byMonth != 0 ? byMonth : b.$1.compareTo(a.$1);
    });
    return [for (final e in indexed) e.$2];
  }

  /// 製品版3モード: [month] と同じ年度の退職者数（体験版は1年なので全員）.
  int departuresInYearOf(int month) {
    final year = PublicDemoCalendar.yearOf(month);
    return departures
        .where(
          (d) => !d.isRetirement && PublicDemoCalendar.yearOf(d.month) == year,
        )
        .length;
  }

  /// Month the sales rep was hired in (joins the next month), or `null`.
  final int? salesRepHiredMonth;

  /// 営業担当の応募者（来ていなければ null）. 一度に一人まで.
  final PublicDemoSalesApplicant? salesApplicant;

  /// 雇った営業担当の名前（以前のセーブでは null ＝ 早川 誠）.
  final String? salesRepName;

  /// これまでに来た営業の応募者の数（次に来る人を決める）.
  final int salesApplicantsMet;

  /// 製品版 調整4: 2年目から雇える2人目（営業2人目かマネージャー）.
  /// 雇っていなければ null.
  final PublicDemoSecondStaffKind? secondStaffKind;

  /// 2人目を雇った月（翌月から働く）.
  final int? secondStaffHiredMonth;

  /// BP人材（2026-12-18）: 受注した協力会社の人材の契約（終わったものも残す）.
  final List<PublicDemoPartnerContract> partnerContracts;

  /// 福利厚生パッケージ（2026-12-18）: 段階を変えた月 → 変えた後の段階
  /// （1〜3）。ないあいだは基本.
  final Map<String, int> welfareChanges;

  /// 福利厚生パッケージ: 締めで払った福利厚生の費用（月 → 円。0の月は残さない）.
  final Map<String, int> welfareCosts;

  int welfareCostPaidIn(int month) => welfareCosts['$month'] ?? 0;

  /// 紹介手当（2026-12-27）: 今の額（円。0は制度なし）と、紹介の記録.
  final int referralAllowanceAmount;
  final List<PublicDemoReferral> referrals;

  /// 撤退・契約終了・相談（2026-12-18）: null は何もない（セーブに書かない）.
  final PublicDemoContractTalks? contractTalksValue;

  PublicDemoContractTalks get contractTalks =>
      contractTalksValue ?? PublicDemoContractTalks.empty;

  /// トラブルイベント（2026-12-18）: null は何もない（セーブに書かない）.
  final PublicDemoTroubles? troublesValue;

  /// 育成とエピソード（Owner決定 2026-12-18）: 成長ポイント・社員の物語・
  /// 教育方針・隠れステータスの発覚・BP試用。空なら null（セーブに書かない）.
  final PublicDemoNurture? nurtureValue;

  PublicDemoNurture get nurture => nurtureValue ?? PublicDemoNurture.empty;

  /// 社員エディット（Owner決定 2026-12-18、第3弾）: 顔・性格・決めた能力。
  /// 空なら null（セーブに書かない）.
  final PublicDemoEditor? editorValue;

  PublicDemoEditor get editor => editorValue ?? PublicDemoEditor.empty;

  /// 初回だけ強制のイベント（Owner決定 2026-12-19）: もう答えた問い（
  /// [PublicDemoFirstAsk.name]）。「しない」と答えた場合も入る。空ならセーブに
  /// 書かない（既存セーブはそのまま読め、再保存でバイト一致する）.
  final List<String> firstAsks;

  /// 人・物語・節目（Owner決定 2026-12-20）: 空なら null（セーブに書かない）.
  final PublicDemoJourney? journeyValue;

  /// 賞与の査定（Owner決定 2026-12-21）. 何もなければ null（セーブに書かない）.
  final PublicDemoBonusState? bonusValue;

  PublicDemoBonusState get bonus => bonusValue ?? PublicDemoBonusState.empty;

  PublicDemoJourney get journey => journeyValue ?? PublicDemoJourney.empty;

  bool hasAnswered(PublicDemoFirstAsk ask) => firstAsks.contains(ask.name);

  /// Pマーク／ISMSの取得（Owner決定 2026-12-20）: 申請した月と、判断イベントに
  /// 答えたか。空なら null（セーブに書かない）.
  final PublicDemoPrivacyCert? privacyValue;

  PublicDemoPrivacyCert get privacy =>
      privacyValue ?? PublicDemoPrivacyCert.empty;

  /// 業界ニュース（2026-12-20）: 対応した月の記録。空なら null（セーブに書かない）.
  final PublicDemoNewsLog? industryNewsValue;

  /// 自社開発（2026-12-21）: 開発の記録。空なら null（セーブに書かない）.
  final PublicDemoInHouseLog? inHouseValue;

  PublicDemoInHouseLog get inHouse =>
      inHouseValue ?? PublicDemoInHouseLog.empty;

  PublicDemoNewsLog get industryNews =>
      industryNewsValue ?? PublicDemoNewsLog.empty;

  /// 受託案件（Owner決定 2026-12-21）: 何もなければ null（セーブに書かない）.
  final PublicDemoContractWork? contractWorkValue;

  PublicDemoContractWork get contractWork =>
      contractWorkValue ?? PublicDemoContractWork.empty;

  PublicDemoTroubles get troubles => troublesValue ?? PublicDemoTroubles.empty;

  /// BP人材: 今月のBPの提案（締めで消す）.
  final List<PublicDemoPartnerAttempt> partnerAttempts;

  /// 2人目が [month] に働いているか.
  bool secondStaffActiveIn(int month) =>
      secondStaffHiredMonth != null && month > secondStaffHiredMonth!;

  /// マネージャーが [month] に働いているか.
  bool managerActiveIn(int month) =>
      secondStaffKind == PublicDemoSecondStaffKind.manager &&
      secondStaffActiveIn(month);

  /// Kind key → months a proposal of that kind was made in.
  final Map<String, List<int>> teamProposalMonths;

  /// Kinds already won this fiscal year (each kind is won at most once).
  final List<PublicDemoTeamProjectKind> wonTeamProjects;

  final PublicDemoPendingTeamContract? pendingTeamContract;

  /// Archetype keys that already appeared as applicants
  /// ([PublicDemoCandidateArchetype]).
  final List<String> metArchetypes;

  final List<PublicDemoManagementEvent> events;

  /// 再設計 第3段階: 山場の判断 → the option the player chose
  /// ([PublicDemoStoryEvent]). Only what the player chose is recorded; an
  /// event left alone has no effect.
  final Map<String, String> storyChoices;

  /// 再設計 第3段階: cash after each month-end close (month as a string
  /// key → yen), for the 会計 cash chart's past line.
  final Map<String, int> cashHistory;

  /// 再設計 第4段階: the reputation as saved (`null` until it first
  /// moves). Read [reputation].
  final int? reputationValue;

  /// 再設計 第4段階: the random event of each month (month as a string key).
  final Map<String, PublicDemoRandomEventInstance> randomEvents;

  /// 再設計 第4段階: month → the option chosen for that month's random event
  /// (`'<option>'`, or `'<option>:fail'` when it did not work).
  final Map<String, String> randomEventChoices;

  /// 再設計 第4段階: month → money the random events settle at that
  /// month's close (positive = paid, negative = received).
  final Map<String, int> eventCash;

  /// 兆候のある出来事（2027-01-01）: 兆候の月 → 翌月の出来事の予告
  /// （[PublicDemoEventArc]）. 今年もう出た種類の判定にも使う.
  final Map<String, PublicDemoEventSign> eventSigns;

  /// 再設計 第4段階: applicant id → the extra requested salary the company's
  /// reputation added when they applied ([PublicDemoReputation]).
  final Map<String, int> salaryPremiums;

  /// 序盤の選択肢を絞る（2026-12-16）: 取引先の帳簿（`null` は4月の初期状態）.
  final PublicDemoClientBook? clientBookValue;

  /// お金の見込み統一（2026-12-17）: engineer id → their part of
  /// [PublicDemoState.pendingRevenue] (the billing of the month just
  /// closed, paid in at the next close). Written at every close; ids are
  /// only the engineers the close billed by name.
  final Map<String, int> receivableShares;

  /// お金の見込み統一（2026-12-17）: the money outlook each month started
  /// with, as `'<month>:<item>'` → yen (see `PublicDemoMoneyPlan`). The
  /// month-end result compares it with what actually happened.
  final Map<String, int> monthPlans;

  /// オフィス4段階（Owner決定 2026-12-16）: 移転した月（文字列のキー）→
  /// 移転先の段階（`PublicDemoOfficeStage.level`）。空ならワンルームのまま.
  final Map<String, int> officeMoves;

  /// 社員パラメータと配置転換（Owner決定 2026-12-16）: 社員 id → その人に
  /// ついて分かったパラメータ。値そのものはセーブせず (runSeed, id) から
  /// 決まる（[PublicDemoEmployeeTraits.of]）.
  final Map<String, PublicDemoTraitKnowledge> traitKnowledge;

  /// 社員パラメータと配置転換: 営業へ配置転換した社員 id → 転換した月
  /// （翌月から営業担当として行動+2）.
  final Map<String, int> salesTransfers;

  /// 社員パラメータと配置転換: 社員 id → 最後に勤怠の問題が起きた月
  /// （翌月から2か月、案件面談に響く）.
  final Map<String, int> attendanceIssueMonths;

  /// 退職の記録（2026-12-21）: 社員が働き始めた月（社員id → 内部の月）.
  /// 月末に初めて名簿で見た月を残す（入社は翌月からなので、その月が
  /// 働き始めた月）。退職の記録の在籍期間がこれを読む。創業メンバーは
  /// 持たない（[PublicDemoDeparture.tenureStartMonth] が 4 月から数える）.
  final Map<String, int> joinMonths;

  /// 帰社日（2026-12-17）: 決めた月（文字列のキー）→ 方針
  /// （[PublicDemoReturnDayPolicy.name]）. 決めなかった月は前の方針が続く.
  final Map<String, String> returnDayChoices;

  /// 帰社日: 締めで払った交通費・会場費（月の文字列のキー → 円）.
  final Map<String, int> returnDayCosts;

  /// 帰社日のやること（Owner決定 2026-12-20）: 月 → [PublicDemoReturnDayActivity]
  /// の名前（「やらない」は 'none'）。その月だけの選択で、翌月へは続かない.
  final Map<String, String> returnDayActivities;

  /// 帰社日で紹介し終えた新入社員の id.
  final List<String> returnDayIntroduced;

  /// 営業の成績（Owner決定 2026-12-20）: 営業の人の id → [新規開拓, 提案・面談の
  /// 通過, 単価交渉の成功, 客先担当者との関係構築]（評価のたびに0へ戻す）.
  final Map<String, List<int>> salesRecords;

  /// 営業の評価の答え: '月:営業の id' → 'raise'（上げる）／'hold'（据え置き）.
  final Map<String, String> salesReviews;

  /// 成績がよいのに据え置かれて不満の営業（id → 据え置いた月）. 退職予兆につながる.
  final Map<String, int> salesUnhappy;

  /// [month] のやること（決めていなければ null、「やらない」も null）.
  PublicDemoReturnDayActivity? returnDayActivityIn(int month) =>
      PublicDemoReturnDayActivity.fromName(returnDayActivities['$month']);

  /// [month] にやることを決めたか（「やらない」を含む）.
  bool returnDayActivityChosenIn(int month) =>
      returnDayActivities.containsKey('$month');

  /// 採用面談ミニゲーム（Owner決定 2026-12-18）: 応募者 id → 3問それぞれで
  /// 選んだ聞き方（「012」のように0〜2を3つ）. 分かったことと手応えは、ここ
  /// から毎回同じ結果が決まる（セーブには聞き方だけを残す）。この記録がない
  /// 面談済みの人（前のセーブ）は、従来どおり面談で全部分かった扱い.
  final Map<String, String> hiringInterviews;

  /// 1on1ミニゲーム（Owner決定 2026-12-19）: 「月:社員id」→ 3問それぞれで
  /// 選んだ聞き方（0〜2）と、そのときの月末の満足度の増減（「012:9」）。
  /// 記録のない1on1（前のセーブ・戦略ボット）は従来の固定の増分。
  final Map<String, String> oneOnOneGames;

  /// [month] に [engineerId] と行った1on1ミニゲームの記録（なければ null）.
  PublicDemoOneOnOneRecord? oneOnOneGameOf(String engineerId, int month) =>
      PublicDemoOneOnOneRecord.decode(
        oneOnOneGames[PublicDemoOneOnOneRecord.keyOf(month, engineerId)],
      );

  /// [month] の帰社日の方針（その月までに最後に決めたもの）。一度も
  /// 決めていなければ null（帰社日はまだ開いていない。前のセーブと同じ）.
  PublicDemoReturnDayPolicy? returnDayPolicyIn(int month) {
    for (var m = month; m >= 1; m--) {
      final policy = PublicDemoReturnDayPolicy.fromName(returnDayChoices['$m']);
      if (policy != null) return policy;
    }
    return null;
  }

  /// [month] に帰社日の方針を決めたか.
  bool returnDayChosenIn(int month) => returnDayChoices.containsKey('$month');

  /// [month] の前に、強制かオンライン併用が続いた月の数.
  int returnDayPressureStreakBefore(int month) {
    var streak = 0;
    for (
      var m = month - 1;
      PublicDemoReturnDay.activeIn(m, runEndMonth: month);
      m--
    ) {
      final policy = returnDayPolicyIn(m);
      if (policy != PublicDemoReturnDayPolicy.forced &&
          policy != PublicDemoReturnDayPolicy.onlineHybrid) {
        break;
      }
      streak++;
    }
    return streak;
  }

  int returnDayCostFor(int month) => returnDayCosts['$month'] ?? 0;

  PublicDemoTraitKnowledge knowledgeOf(String engineerId) =>
      traitKnowledge[engineerId] ?? PublicDemoTraitKnowledge.none;

  /// [engineerId] の分かったことを [update] で書き換える.
  PublicDemoManagementState withKnowledge(
    String engineerId,
    PublicDemoTraitKnowledge Function(PublicDemoTraitKnowledge) update,
  ) {
    final next = update(knowledgeOf(engineerId));
    if (next.isEmpty) return this;
    return copyWith(traitKnowledge: {...traitKnowledge, engineerId: next});
  }

  bool isTransferredToSales(String engineerId) =>
      salesTransfers.containsKey(engineerId);

  /// 営業へ配置転換した社員（去った人を除く）が [month] に営業として動くか.
  bool transferActiveIn(int month) => salesTransfers.entries.any(
    (entry) =>
        month > entry.value &&
        !departures.any((d) => d.engineerId == entry.key),
  );

  /// [month] に営業として動いている、配置転換した社員の id.
  String? activeTransferIdIn(int month) {
    for (final entry in salesTransfers.entries) {
      if (month > entry.value &&
          !departures.any((d) => d.engineerId == entry.key)) {
        return entry.key;
      }
    }
    return null;
  }

  /// 営業の人（雇った営業担当か、配置転換した社員）がいる、またはもう決まっている.
  bool get hasSalesStaff => salesStaffCount > 0;

  /// 営業の人（雇った人・配置転換した社員）の人数. 入社待ちの人も数える.
  int get salesStaffCount =>
      (salesRepHiredMonth != null ? 1 : 0) +
      salesTransfers.keys
          .where((id) => !departures.any((d) => d.engineerId == id))
          .length +
      journey.salesTeam.members.length;

  /// 勤怠の問題が起きた月の翌月から [PublicDemoInterviewFactors
  /// .attendanceIssueMonths] か月、案件面談に響く.
  bool attendanceIssueAffects(String engineerId, int month) {
    final issued = attendanceIssueMonths[engineerId];
    return issued != null &&
        month > issued &&
        month <= issued + PublicDemoInterviewFactors.attendanceIssueMonths;
  }

  PublicDemoClientBook get clientBook =>
      clientBookValue ?? PublicDemoClientBook.initial;

  int get reputation => reputationValue ?? PublicDemoReputation.initial;

  PublicDemoRandomEventInstance? randomEventFor(int month) =>
      randomEvents['$month'];

  String? randomEventChoiceFor(int month) => randomEventChoices['$month'];

  /// [month] の増員の要請で、出すことが決まった社員（いなければ null）.
  /// 契約はその月の締めでできるが、決めた時点から「参画決定」として扱う.
  String? staffRequestCommittedIdIn(int month) {
    final event = randomEventFor(month);
    return event?.kind == PublicDemoRandomEventKind.staffRequest &&
            randomEventChoiceFor(month) == 'send'
        ? event!.targetId
        : null;
  }

  int eventCashFor(int month) => eventCash['$month'] ?? 0;

  String? storyChoiceFor(String eventKey) => storyChoices[eventKey];

  int satisfactionDeltaFor(String engineerId) =>
      satisfactionDeltas[engineerId] ?? 0;

  bool hadOneOnOne(String engineerId, int month) =>
      oneOnOneMonths[engineerId]?.contains(month) ?? false;

  bool isWarned(String engineerId) => warningMonths.containsKey(engineerId);

  /// 再雇用中（定年のあと給与を下げて雇っている）か.
  bool isReemployed(String engineerId) =>
      retirements[engineerId]?.reemployed ?? false;

  /// [base]（定年前の決まりの月給）を、再雇用なら再雇用の月給に置き換える.
  int salaryAfterRetirement(String engineerId, int base, int month) {
    final r = retirements[engineerId];
    return r != null && r.reemployed && month >= r.decidedMonth
        ? r.salaryAfter
        : base;
  }

  /// 営業担当（雇った人か、配置転換した社員）が [month] に動いているか.
  /// 行動+2・面談・単価交渉の効きに使う。給与の計算は
  /// [hiredSalesRepActiveIn]（配置転換した社員の給与はもとのまま）.
  bool salesRepActiveIn(int month) =>
      hiredSalesRepActiveIn(month) ||
      transferActiveIn(month) ||
      journey.salesTeam.activeIn(month).isNotEmpty;

  /// 雇った営業担当（早川）が [month] に動いているか.
  bool hiredSalesRepActiveIn(int month) =>
      salesRepHiredMonth != null && month > salesRepHiredMonth!;

  bool proposedIn(PublicDemoTeamProjectKind kind, int month) =>
      teamProposalMonths[kind.key]?.contains(month) ?? false;

  bool hasWon(PublicDemoTeamProjectKind kind) => wonTeamProjects.contains(kind);

  Iterable<PublicDemoManagementEvent> eventsFor(int month) =>
      events.where((event) => event.month == month);

  PublicDemoManagementState copyWith({
    Map<String, int>? satisfactionDeltas,
    Map<String, int>? warningMonths,
    Map<String, List<int>>? oneOnOneMonths,
    Map<String, PublicDemoRenewalChoice>? renewalChoices,
    List<PublicDemoDeparture>? departures,
    int? salesRepHiredMonth,
    Map<String, List<int>>? teamProposalMonths,
    List<PublicDemoTeamProjectKind>? wonTeamProjects,
    PublicDemoPendingTeamContract? pendingTeamContract,
    bool clearPendingTeamContract = false,
    List<String>? metArchetypes,
    List<PublicDemoManagementEvent>? events,
    Map<String, String>? storyChoices,
    Map<String, int>? cashHistory,
    int? reputationValue,
    Map<String, PublicDemoRandomEventInstance>? randomEvents,
    Map<String, String>? randomEventChoices,
    Map<String, int>? eventCash,
    Map<String, PublicDemoEventSign>? eventSigns,
    Map<String, int>? salaryPremiums,
    PublicDemoClientBook? clientBook,
    Map<String, int>? receivableShares,
    Map<String, int>? monthPlans,
    Map<String, int>? officeMoves,
    Map<String, PublicDemoTraitKnowledge>? traitKnowledge,
    Map<String, int>? salesTransfers,
    Map<String, int>? attendanceIssueMonths,
    Map<String, int>? joinMonths,
    PublicDemoSalesApplicant? salesApplicant,
    bool clearSalesApplicant = false,
    String? salesRepName,
    int? salesApplicantsMet,
    Map<String, String>? returnDayChoices,
    Map<String, int>? returnDayCosts,
    Map<String, String>? returnDayActivities,
    List<String>? returnDayIntroduced,
    Map<String, List<int>>? salesRecords,
    Map<String, String>? salesReviews,
    Map<String, int>? salesUnhappy,
    PublicDemoSecondStaffKind? secondStaffKind,
    int? secondStaffHiredMonth,
    List<PublicDemoPartnerContract>? partnerContracts,
    List<PublicDemoPartnerAttempt>? partnerAttempts,
    Map<String, int>? welfareChanges,
    Map<String, int>? welfareCosts,
    int? referralAllowanceAmount,
    List<PublicDemoReferral>? referrals,
    Map<String, PublicDemoRetirement>? retirements,
    PublicDemoContractTalks? contractTalks,
    Map<String, String>? hiringInterviews,
    Map<String, String>? oneOnOneGames,
    PublicDemoTroubles? troubles,
    PublicDemoNurture? nurture,
    PublicDemoEditor? editor,
    List<String>? firstAsks,
    PublicDemoJourney? journey,
    PublicDemoBonusState? bonus,
    PublicDemoPrivacyCert? privacy,
    PublicDemoNewsLog? industryNews,
    PublicDemoInHouseLog? inHouse,
    PublicDemoContractWork? contractWork,
  }) => PublicDemoManagementState(
    satisfactionDeltas: Map.unmodifiable(
      satisfactionDeltas ?? this.satisfactionDeltas,
    ),
    warningMonths: Map.unmodifiable(warningMonths ?? this.warningMonths),
    oneOnOneMonths: Map.unmodifiable(oneOnOneMonths ?? this.oneOnOneMonths),
    renewalChoices: Map.unmodifiable(renewalChoices ?? this.renewalChoices),
    departures: List.unmodifiable(departures ?? this.departures),
    salesRepHiredMonth: salesRepHiredMonth ?? this.salesRepHiredMonth,
    teamProposalMonths: Map.unmodifiable(
      teamProposalMonths ?? this.teamProposalMonths,
    ),
    wonTeamProjects: List.unmodifiable(wonTeamProjects ?? this.wonTeamProjects),
    pendingTeamContract: clearPendingTeamContract
        ? null
        : (pendingTeamContract ?? this.pendingTeamContract),
    metArchetypes: List.unmodifiable(metArchetypes ?? this.metArchetypes),
    events: List.unmodifiable(events ?? this.events),
    storyChoices: Map.unmodifiable(storyChoices ?? this.storyChoices),
    cashHistory: Map.unmodifiable(cashHistory ?? this.cashHistory),
    reputationValue: reputationValue ?? this.reputationValue,
    randomEvents: Map.unmodifiable(randomEvents ?? this.randomEvents),
    randomEventChoices: Map.unmodifiable(
      randomEventChoices ?? this.randomEventChoices,
    ),
    eventCash: Map.unmodifiable(eventCash ?? this.eventCash),
    eventSigns: Map.unmodifiable(eventSigns ?? this.eventSigns),
    salaryPremiums: Map.unmodifiable(salaryPremiums ?? this.salaryPremiums),
    clientBookValue: clientBook ?? clientBookValue,
    receivableShares: Map.unmodifiable(
      receivableShares ?? this.receivableShares,
    ),
    monthPlans: Map.unmodifiable(monthPlans ?? this.monthPlans),
    officeMoves: Map.unmodifiable(officeMoves ?? this.officeMoves),
    traitKnowledge: Map.unmodifiable(traitKnowledge ?? this.traitKnowledge),
    salesTransfers: Map.unmodifiable(salesTransfers ?? this.salesTransfers),
    attendanceIssueMonths: Map.unmodifiable(
      attendanceIssueMonths ?? this.attendanceIssueMonths,
    ),
    joinMonths: Map.unmodifiable(joinMonths ?? this.joinMonths),
    salesApplicant: clearSalesApplicant
        ? null
        : (salesApplicant ?? this.salesApplicant),
    salesRepName: salesRepName ?? this.salesRepName,
    salesApplicantsMet: salesApplicantsMet ?? this.salesApplicantsMet,
    returnDayChoices: Map.unmodifiable(
      returnDayChoices ?? this.returnDayChoices,
    ),
    returnDayCosts: Map.unmodifiable(returnDayCosts ?? this.returnDayCosts),
    returnDayActivities: Map.unmodifiable(
      returnDayActivities ?? this.returnDayActivities,
    ),
    returnDayIntroduced: List.unmodifiable(
      returnDayIntroduced ?? this.returnDayIntroduced,
    ),
    salesRecords: Map.unmodifiable(salesRecords ?? this.salesRecords),
    salesReviews: Map.unmodifiable(salesReviews ?? this.salesReviews),
    salesUnhappy: Map.unmodifiable(salesUnhappy ?? this.salesUnhappy),
    secondStaffKind: secondStaffKind ?? this.secondStaffKind,
    secondStaffHiredMonth: secondStaffHiredMonth ?? this.secondStaffHiredMonth,
    partnerContracts: List.unmodifiable(
      partnerContracts ?? this.partnerContracts,
    ),
    partnerAttempts: List.unmodifiable(partnerAttempts ?? this.partnerAttempts),
    welfareChanges: Map.unmodifiable(welfareChanges ?? this.welfareChanges),
    welfareCosts: Map.unmodifiable(welfareCosts ?? this.welfareCosts),
    referralAllowanceAmount:
        referralAllowanceAmount ?? this.referralAllowanceAmount,
    referrals: List.unmodifiable(referrals ?? this.referrals),
    retirements: Map.unmodifiable(retirements ?? this.retirements),
    contractTalksValue: contractTalks == null
        ? contractTalksValue
        : (contractTalks.isEmpty ? null : contractTalks),
    hiringInterviews: Map.unmodifiable(
      hiringInterviews ?? this.hiringInterviews,
    ),
    oneOnOneGames: Map.unmodifiable(oneOnOneGames ?? this.oneOnOneGames),
    journeyValue: journey == null
        ? journeyValue
        : (journey.isEmpty ? null : journey),
    bonusValue: bonus == null ? bonusValue : (bonus.isEmpty ? null : bonus),
    troublesValue: troubles == null
        ? troublesValue
        : (troubles.isEmpty ? null : troubles),
    nurtureValue: nurture == null
        ? nurtureValue
        : (nurture.isEmpty ? null : nurture),
    editorValue: editor == null
        ? editorValue
        : (editor.isEmpty ? null : editor),
    firstAsks: List.unmodifiable(firstAsks ?? this.firstAsks),
    privacyValue: privacy == null
        ? privacyValue
        : (privacy.isEmpty ? null : privacy),
    industryNewsValue: industryNews == null
        ? industryNewsValue
        : (industryNews.isEmpty ? null : industryNews),
    inHouseValue: inHouse == null
        ? inHouseValue
        : (inHouse.isEmpty ? null : inHouse),
    contractWorkValue: contractWork == null
        ? contractWorkValue
        : (contractWork.isEmpty ? null : contractWork),
  );

  /// Adds [amount] to the money settled at [month]'s close.
  PublicDemoManagementState withEventCash(int month, int amount) => amount == 0
      ? this
      : copyWith(
          eventCash: {...eventCash, '$month': eventCashFor(month) + amount},
        );

  PublicDemoManagementState withEvent(PublicDemoManagementEvent event) =>
      copyWith(events: [...events, event]);

  bool get isInitial =>
      satisfactionDeltas.isEmpty &&
      warningMonths.isEmpty &&
      oneOnOneMonths.isEmpty &&
      renewalChoices.isEmpty &&
      departures.isEmpty &&
      salesRepHiredMonth == null &&
      teamProposalMonths.isEmpty &&
      wonTeamProjects.isEmpty &&
      pendingTeamContract == null &&
      metArchetypes.isEmpty &&
      events.isEmpty &&
      storyChoices.isEmpty &&
      cashHistory.isEmpty &&
      reputationValue == null &&
      randomEvents.isEmpty &&
      randomEventChoices.isEmpty &&
      eventCash.isEmpty &&
      eventSigns.isEmpty &&
      salaryPremiums.isEmpty &&
      clientBookValue == null &&
      receivableShares.isEmpty &&
      monthPlans.isEmpty &&
      officeMoves.isEmpty &&
      traitKnowledge.isEmpty &&
      salesTransfers.isEmpty &&
      attendanceIssueMonths.isEmpty &&
      joinMonths.isEmpty &&
      salesApplicant == null &&
      salesRepName == null &&
      salesApplicantsMet == 0 &&
      returnDayChoices.isEmpty &&
      returnDayCosts.isEmpty &&
      returnDayActivities.isEmpty &&
      returnDayIntroduced.isEmpty &&
      salesRecords.isEmpty &&
      salesReviews.isEmpty &&
      salesUnhappy.isEmpty &&
      secondStaffKind == null &&
      secondStaffHiredMonth == null &&
      partnerContracts.isEmpty &&
      partnerAttempts.isEmpty &&
      welfareChanges.isEmpty &&
      welfareCosts.isEmpty &&
      referralAllowanceAmount == 0 &&
      referrals.isEmpty &&
      retirements.isEmpty &&
      contractTalksValue == null &&
      hiringInterviews.isEmpty &&
      oneOnOneGames.isEmpty &&
      troublesValue == null &&
      nurtureValue == null &&
      editorValue == null &&
      journeyValue == null &&
      bonusValue == null &&
      firstAsks.isEmpty &&
      privacyValue == null &&
      industryNewsValue == null &&
      inHouseValue == null &&
      contractWorkValue == null;

  Map<String, dynamic> toJson() => {
    'satisfactionDeltas': satisfactionDeltas,
    'warningMonths': warningMonths,
    'oneOnOneMonths': oneOnOneMonths,
    'renewalChoices': {
      for (final entry in renewalChoices.entries) entry.key: entry.value.name,
    },
    'departures': [for (final d in departures) d.toJson()],
    if (salesRepHiredMonth != null) 'salesRepHiredMonth': salesRepHiredMonth,
    'teamProposalMonths': teamProposalMonths,
    'wonTeamProjects': [for (final k in wonTeamProjects) k.name],
    if (pendingTeamContract != null)
      'pendingTeamContract': pendingTeamContract!.toJson(),
    'metArchetypes': metArchetypes,
    'events': [for (final e in events) e.toJson()],
    // 第3段階: written only when present, so stage-2 saves read back
    // byte-for-byte.
    if (storyChoices.isNotEmpty) 'storyChoices': storyChoices,
    if (cashHistory.isNotEmpty) 'cashHistory': cashHistory,
    // 第4段階: same rule — only when present.
    if (reputationValue != null) 'reputation': reputationValue,
    if (randomEvents.isNotEmpty)
      'randomEvents': {
        for (final entry in randomEvents.entries)
          entry.key: entry.value.toJson(),
      },
    if (randomEventChoices.isNotEmpty) 'randomEventChoices': randomEventChoices,
    if (eventCash.isNotEmpty) 'eventCash': eventCash,
    if (eventSigns.isNotEmpty)
      'eventSigns': {
        for (final entry in eventSigns.entries)
          entry.key: entry.value.toJson(),
      },
    if (salaryPremiums.isNotEmpty) 'salaryPremiums': salaryPremiums,
    // 2026-12-16: same rule — only when present.
    if (clientBookValue != null) 'clientBook': clientBookValue!.toJson(),
    // お金の見込み統一（2026-12-17）: same rule — only when present.
    if (receivableShares.isNotEmpty) 'receivableShares': receivableShares,
    if (monthPlans.isNotEmpty) 'monthPlans': monthPlans,
    // オフィス4段階（2026-12-16）: same rule — only when present.
    if (officeMoves.isNotEmpty) 'officeMoves': officeMoves,
    // 社員パラメータと配置転換（2026-12-16）: same rule — only when present.
    if (traitKnowledge.isNotEmpty)
      'traitKnowledge': {
        for (final entry in traitKnowledge.entries)
          entry.key: entry.value.toJson(),
      },
    if (salesTransfers.isNotEmpty) 'salesTransfers': salesTransfers,
    if (attendanceIssueMonths.isNotEmpty)
      'attendanceIssueMonths': attendanceIssueMonths,
    // 退職の記録（2026-12-21）: same rule — only when present.
    if (joinMonths.isNotEmpty) 'joinMonths': joinMonths,
    // 営業担当の応募者（2026-12-17）: same rule — only when present.
    if (salesApplicant != null) 'salesApplicant': salesApplicant!.toJson(),
    if (salesRepName != null) 'salesRepName': salesRepName,
    if (salesApplicantsMet != 0) 'salesApplicantsMet': salesApplicantsMet,
    // 帰社日（2026-12-17）: same rule — only when present.
    if (returnDayChoices.isNotEmpty) 'returnDayChoices': returnDayChoices,
    if (returnDayCosts.isNotEmpty) 'returnDayCosts': returnDayCosts,
    if (returnDayActivities.isNotEmpty)
      'returnDayActivities': returnDayActivities,
    if (returnDayIntroduced.isNotEmpty)
      'returnDayIntroduced': returnDayIntroduced,
    if (salesRecords.isNotEmpty) 'salesRecords': salesRecords,
    if (salesReviews.isNotEmpty) 'salesReviews': salesReviews,
    if (salesUnhappy.isNotEmpty) 'salesUnhappy': salesUnhappy,
    // 製品版 調整4: same rule — only when present.
    if (secondStaffKind != null) 'secondStaffKind': secondStaffKind!.name,
    if (secondStaffHiredMonth != null)
      'secondStaffHiredMonth': secondStaffHiredMonth,
    // BP人材（2026-12-18）: same rule — only when present.
    if (partnerContracts.isNotEmpty)
      'partnerContracts': [for (final c in partnerContracts) c.toJson()],
    if (partnerAttempts.isNotEmpty)
      'partnerAttempts': [for (final a in partnerAttempts) a.toJson()],
    // 福利厚生パッケージ（2026-12-18）: same rule — only when present, so a
    // save that never changed the package stays byte-identical.
    if (welfareChanges.isNotEmpty) 'welfareChanges': welfareChanges,
    if (welfareCosts.isNotEmpty) 'welfareCosts': welfareCosts,
    // 紹介手当（2026-12-27）: same rule — only when present.
    if (referralAllowanceAmount != 0)
      'referralAllowance': referralAllowanceAmount,
    if (referrals.isNotEmpty)
      'referrals': [for (final r in referrals) r.toJson()],
    // 定年・再雇用: same rule — only when present.
    if (retirements.isNotEmpty)
      'retirements': {
        for (final entry in retirements.entries)
          entry.key: entry.value.toJson(),
      },
    // 撤退・契約終了・相談（2026-12-18）: same rule — only when present.
    if (contractTalksValue != null)
      'contractTalks': contractTalksValue!.toJson(),
    // 採用面談ミニゲーム（2026-12-18）: same rule — only when present.
    if (hiringInterviews.isNotEmpty) 'hiringInterviews': hiringInterviews,
    // 1on1ミニゲーム（2026-12-19）: same rule — only when present.
    if (oneOnOneGames.isNotEmpty) 'oneOnOneGames': oneOnOneGames,
    // トラブルイベント（2026-12-18）: same rule — only when present.
    if (troublesValue != null) 'troubles': troublesValue!.toJson(),
    // 育成とエピソード（2026-12-18）: same rule — only when present.
    if (nurtureValue != null) 'nurture': nurtureValue!.toJson(),
    // 社員エディット（2026-12-18）: same rule — only when present.
    if (editorValue != null) 'editor': editorValue!.toJson(),
    // 人・物語・節目（2026-12-20）: same rule — only when present.
    if (journeyValue != null) 'journey': journeyValue!.toJson(),
    if (bonusValue != null) 'bonus': bonusValue!.toJson(),
    // 初回だけ強制のイベント（2026-12-19）: same rule — only when present.
    if (firstAsks.isNotEmpty) 'firstAsks': firstAsks,
    // Pマーク／ISMS（2026-12-20）: same rule — only when present.
    if (privacyValue != null) 'privacy': privacyValue!.toJson(),
    // 業界ニュース（2026-12-20）: same rule — only when present.
    if (industryNewsValue != null) 'industryNews': industryNewsValue!.toJson(),
    // 自社開発（2026-12-21）: same rule — only when present.
    if (inHouseValue != null) 'inHouse': inHouseValue!.toJson(),
    if (contractWorkValue != null) 'contractWork': contractWorkValue!.toJson(),
  };

  /// 福利厚生パッケージ: 変えた月が数字で、段階が1〜3のときだけ読む.
  static Map<String, int> _validWelfareChanges(Map<String, int> raw) {
    for (final entry in raw.entries) {
      if (int.tryParse(entry.key) == null ||
          entry.value < 1 ||
          entry.value > 3) {
        throw const FormatException('Invalid welfare change');
      }
    }
    return raw;
  }

  factory PublicDemoManagementState.fromJson(Map<String, dynamic> json) {
    Map<String, int> intMap(Object? raw) {
      if (raw == null) return const {};
      if (raw is! Map) throw const FormatException('Invalid management map');
      final result = <String, int>{};
      for (final entry in raw.entries) {
        if (entry.key is! String || entry.value is! int) {
          throw const FormatException('Invalid management map entry');
        }
        result[entry.key as String] = entry.value as int;
      }
      return result;
    }

    Map<String, List<int>> intListMap(Object? raw) {
      if (raw == null) return const {};
      if (raw is! Map) throw const FormatException('Invalid management map');
      final result = <String, List<int>>{};
      for (final entry in raw.entries) {
        final value = entry.value;
        if (entry.key is! String ||
            value is! List ||
            value.any((v) => v is! int)) {
          throw const FormatException('Invalid management list entry');
        }
        result[entry.key as String] = List<int>.unmodifiable(value.cast<int>());
      }
      return result;
    }

    List<Map<String, dynamic>> maps(Object? raw) {
      if (raw == null) return const [];
      if (raw is! List || raw.any((v) => v is! Map)) {
        throw const FormatException('Invalid management list');
      }
      return [for (final v in raw) (v as Map).cast<String, dynamic>()];
    }

    final choicesRaw = json['renewalChoices'] ?? const {};
    if (choicesRaw is! Map) {
      throw const FormatException('Invalid renewal choices');
    }
    final choices = <String, PublicDemoRenewalChoice>{};
    for (final entry in choicesRaw.entries) {
      final choice = PublicDemoRenewalChoice.fromName(entry.value);
      if (entry.key is! String || choice == null) {
        throw const FormatException('Invalid renewal choice');
      }
      choices[entry.key as String] = choice;
    }
    final repMonth = json['salesRepHiredMonth'];
    if (repMonth != null && repMonth is! int) {
      throw const FormatException('Invalid sales rep month');
    }
    final wonRaw = json['wonTeamProjects'] ?? const [];
    if (wonRaw is! List) throw const FormatException('Invalid won projects');
    final won = [
      for (final name in wonRaw)
        PublicDemoTeamProjectKind.fromName(name) ??
            (throw const FormatException('Invalid won project')),
    ];
    final archetypes = json['metArchetypes'] ?? const [];
    if (archetypes is! List || archetypes.any((v) => v is! String)) {
      throw const FormatException('Invalid archetypes');
    }
    final storyRaw = json['storyChoices'] ?? const {};
    if (storyRaw is! Map ||
        storyRaw.entries.any((e) => e.key is! String || e.value is! String)) {
      throw const FormatException('Invalid story choices');
    }
    final reputationRaw = json['reputation'];
    if (reputationRaw != null && reputationRaw is! int) {
      throw const FormatException('Invalid reputation');
    }
    final eventsRaw = json['randomEvents'] ?? const {};
    if (eventsRaw is! Map ||
        eventsRaw.entries.any((e) => e.key is! String || e.value is! Map)) {
      throw const FormatException('Invalid random events');
    }
    final eventChoicesRaw = json['randomEventChoices'] ?? const {};
    if (eventChoicesRaw is! Map ||
        eventChoicesRaw.entries.any(
          (e) => e.key is! String || e.value is! String,
        )) {
      throw const FormatException('Invalid random event choices');
    }
    final signsRaw = json['eventSigns'] ?? const {};
    if (signsRaw is! Map ||
        signsRaw.entries.any((e) => e.key is! String || e.value is! Map)) {
      throw const FormatException('Invalid event signs');
    }
    Map<String, String> returnDayChoicesOf(Object? raw) {
      if (raw == null) return const {};
      if (raw is! Map) {
        throw const FormatException('Invalid return day choices');
      }
      final result = <String, String>{};
      for (final entry in raw.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String ||
            value is! String ||
            PublicDemoReturnDayPolicy.fromName(value) == null) {
          throw const FormatException('Invalid return day choice');
        }
        result[key] = value;
      }
      return result;
    }

    Map<String, String> hiringInterviewsOf(Object? raw) {
      if (raw == null) return const {};
      if (raw is! Map) {
        throw const FormatException('Invalid hiring interviews');
      }
      final result = <String, String>{};
      for (final entry in raw.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String ||
            value is! String ||
            !RegExp(r'^[0-2]{1,3}$').hasMatch(value)) {
          throw const FormatException('Invalid hiring interview');
        }
        result[key] = value;
      }
      return result;
    }

    Map<String, String> oneOnOneGamesOf(Object? raw) {
      if (raw == null) return const {};
      if (raw is! Map) throw const FormatException('Invalid one-on-one games');
      final result = <String, String>{};
      for (final entry in raw.entries) {
        final key = entry.key;
        final value = entry.value;
        if (key is! String ||
            !RegExp(r'^\d+:.+$').hasMatch(key) ||
            value is! String ||
            PublicDemoOneOnOneRecord.decode(value) == null) {
          throw const FormatException('Invalid one-on-one game');
        }
        result[key] = value;
      }
      return result;
    }

    final pendingRaw = json['pendingTeamContract'];
    if (pendingRaw != null && pendingRaw is! Map) {
      throw const FormatException('Invalid pending team contract');
    }
    return PublicDemoManagementState(
      satisfactionDeltas: Map.unmodifiable(intMap(json['satisfactionDeltas'])),
      warningMonths: Map.unmodifiable(intMap(json['warningMonths'])),
      oneOnOneMonths: Map.unmodifiable(intListMap(json['oneOnOneMonths'])),
      renewalChoices: Map.unmodifiable(choices),
      departures: List.unmodifiable(
        maps(json['departures']).map(PublicDemoDeparture.fromJson),
      ),
      salesRepHiredMonth: repMonth as int?,
      teamProposalMonths: Map.unmodifiable(
        intListMap(json['teamProposalMonths']),
      ),
      wonTeamProjects: List.unmodifiable(won),
      pendingTeamContract: pendingRaw == null
          ? null
          : PublicDemoPendingTeamContract.fromJson(
              (pendingRaw as Map).cast<String, dynamic>(),
            ),
      metArchetypes: List.unmodifiable(archetypes.cast<String>()),
      events: List.unmodifiable(
        maps(json['events']).map(PublicDemoManagementEvent.fromJson),
      ),
      storyChoices: Map.unmodifiable(storyRaw.cast<String, String>()),
      cashHistory: Map.unmodifiable(intMap(json['cashHistory'])),
      reputationValue: reputationRaw as int?,
      randomEvents: Map.unmodifiable({
        for (final entry in eventsRaw.entries)
          entry.key as String: PublicDemoRandomEventInstance.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          ),
      }),
      randomEventChoices: Map.unmodifiable(
        eventChoicesRaw.cast<String, String>(),
      ),
      eventCash: Map.unmodifiable(intMap(json['eventCash'])),
      eventSigns: Map.unmodifiable({
        for (final entry in signsRaw.entries)
          entry.key as String: PublicDemoEventSign.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          ),
      }),
      salaryPremiums: Map.unmodifiable(intMap(json['salaryPremiums'])),
      clientBookValue: switch (json['clientBook']) {
        null => null,
        final Map raw => PublicDemoClientBook.fromJson(
          raw.cast<String, dynamic>(),
        ),
        _ => throw const FormatException('Invalid client book'),
      },
      receivableShares: Map.unmodifiable(intMap(json['receivableShares'])),
      monthPlans: Map.unmodifiable(intMap(json['monthPlans'])),
      officeMoves: Map.unmodifiable(intMap(json['officeMoves'])),
      traitKnowledge: switch (json['traitKnowledge']) {
        null => const {},
        final Map raw => Map.unmodifiable({
          for (final entry in raw.entries)
            (entry.key is String
                ? entry.key as String
                : throw const FormatException(
                    'Invalid trait knowledge id',
                  )): PublicDemoTraitKnowledge.fromJson(
              entry.value,
            ),
        }),
        _ => throw const FormatException('Invalid trait knowledge'),
      },
      salesTransfers: Map.unmodifiable(intMap(json['salesTransfers'])),
      attendanceIssueMonths: Map.unmodifiable(
        intMap(json['attendanceIssueMonths']),
      ),
      joinMonths: Map.unmodifiable(intMap(json['joinMonths'])),
      salesApplicant: json['salesApplicant'] == null
          ? null
          : PublicDemoSalesApplicant.fromJson(json['salesApplicant']),
      salesRepName: switch (json['salesRepName']) {
        null => null,
        final String name => name,
        _ => throw const FormatException('Invalid sales rep name'),
      },
      salesApplicantsMet: switch (json['salesApplicantsMet']) {
        null => 0,
        final int met when met >= 0 => met,
        _ => throw const FormatException('Invalid sales applicants met'),
      },
      returnDayChoices: Map.unmodifiable(
        returnDayChoicesOf(json['returnDayChoices']),
      ),
      returnDayCosts: Map.unmodifiable(intMap(json['returnDayCosts'])),
      // 帰社日のやること（任意）: 古いセーブには無い。読めない値は捨てる.
      returnDayActivities: switch (json['returnDayActivities']) {
        final Map raw => {
          for (final e in raw.entries)
            if (e.key is String &&
                e.value is String &&
                (e.value == 'none' ||
                    PublicDemoReturnDayActivity.fromName(e.value) != null))
              e.key as String: e.value as String,
        },
        _ => const <String, String>{},
      },
      // 営業の成績・評価（任意）: 古いセーブには無い。読めない値は捨てる.
      salesRecords: switch (json['salesRecords']) {
        final Map raw => {
          for (final e in raw.entries)
            if (e.key is String &&
                e.value is List &&
                (e.value as List).length == 4 &&
                (e.value as List).every((v) => v is int && v >= 0))
              e.key as String: [for (final v in e.value as List) v as int],
        },
        _ => const <String, List<int>>{},
      },
      salesReviews: switch (json['salesReviews']) {
        final Map raw => {
          for (final e in raw.entries)
            if (e.key is String && (e.value == 'raise' || e.value == 'hold'))
              e.key as String: e.value as String,
        },
        _ => const <String, String>{},
      },
      salesUnhappy: switch (json['salesUnhappy']) {
        final Map raw => {
          for (final e in raw.entries)
            if (e.key is String && e.value is int)
              e.key as String: e.value as int,
        },
        _ => const <String, int>{},
      },
      returnDayIntroduced: switch (json['returnDayIntroduced']) {
        final List raw => [
          for (final v in raw)
            if (v is String) v,
        ],
        _ => const <String>[],
      },
      secondStaffKind: switch (json['secondStaffKind']) {
        null => null,
        final String name =>
          PublicDemoSecondStaffKind.values
                  .where((k) => k.name == name)
                  .firstOrNull ??
              (throw const FormatException('Invalid second staff kind')),
        _ => throw const FormatException('Invalid second staff kind'),
      },
      secondStaffHiredMonth: switch (json['secondStaffHiredMonth']) {
        null => null,
        final int month when month >= 4 => month,
        _ => throw const FormatException('Invalid second staff month'),
      },
      partnerContracts: switch (json['partnerContracts']) {
        null => const [],
        final List raw => List.unmodifiable(
          raw.map(PublicDemoPartnerContract.fromJson),
        ),
        _ => throw const FormatException('Invalid partner contracts'),
      },
      partnerAttempts: switch (json['partnerAttempts']) {
        null => const [],
        final List raw => List.unmodifiable(
          raw.map(PublicDemoPartnerAttempt.fromJson),
        ),
        _ => throw const FormatException('Invalid partner attempts'),
      },
      welfareChanges: Map.unmodifiable(
        _validWelfareChanges(intMap(json['welfareChanges'])),
      ),
      welfareCosts: Map.unmodifiable(intMap(json['welfareCosts'])),
      referralAllowanceAmount: switch (json['referralAllowance']) {
        null => 0,
        final int amount
            when PublicDemoReferralAllowance.fromAmount(amount) != null =>
          amount,
        _ => throw const FormatException('Invalid referral allowance'),
      },
      // 定年・再雇用: 以前のセーブには無い（＝だれも判断していない）.
      retirements: switch (json['retirements']) {
        null => const {},
        final Map raw => Map.unmodifiable({
          for (final entry in raw.entries)
            (entry.key is String
                    ? entry.key as String
                    : throw const FormatException('Invalid retirement id')):
                PublicDemoRetirement.fromJson(entry.value),
        }),
        _ => throw const FormatException('Invalid retirements'),
      },
      referrals: switch (json['referrals']) {
        null => const [],
        final List raw => List.unmodifiable(
          raw.map(PublicDemoReferral.fromJson),
        ),
        _ => throw const FormatException('Invalid referrals'),
      },
      contractTalksValue: switch (json['contractTalks']) {
        null => null,
        final Map raw => () {
          final talks = PublicDemoContractTalks.fromJson(raw);
          return talks.isEmpty ? null : talks;
        }(),
        _ => throw const FormatException('Invalid contract talks'),
      },
      hiringInterviews: Map.unmodifiable(
        hiringInterviewsOf(json['hiringInterviews']),
      ),
      oneOnOneGames: Map.unmodifiable(oneOnOneGamesOf(json['oneOnOneGames'])),
      troublesValue: switch (json['troubles']) {
        null => null,
        final Map raw => () {
          final troubles = PublicDemoTroubles.fromJson(raw);
          return troubles.isEmpty ? null : troubles;
        }(),
        _ => throw const FormatException('Invalid troubles'),
      },
      journeyValue: switch (json['journey']) {
        null => null,
        final Map raw => () {
          final journey = PublicDemoJourney.fromJson(raw);
          return journey.isEmpty ? null : journey;
        }(),
        _ => throw const FormatException('Invalid journey'),
      },
      bonusValue: switch (json['bonus']) {
        null => null,
        final Map raw => () {
          final bonus = PublicDemoBonusState.fromJson(
            raw.cast<String, dynamic>(),
          );
          return bonus.isEmpty ? null : bonus;
        }(),
        _ => throw const FormatException('Invalid bonus'),
      },
      nurtureValue: switch (json['nurture']) {
        null => null,
        final Map raw => () {
          final nurture = PublicDemoNurture.fromJson(raw);
          return nurture.isEmpty ? null : nurture;
        }(),
        _ => throw const FormatException('Invalid nurture'),
      },
      editorValue: switch (json['editor']) {
        null => null,
        final Map raw => () {
          final editor = PublicDemoEditor.fromJson(raw);
          return editor.isEmpty ? null : editor;
        }(),
        _ => throw const FormatException('Invalid editor'),
      },
      firstAsks: switch (json['firstAsks']) {
        null => const [],
        final List raw => [
          for (final name in raw)
            if (name is String && PublicDemoFirstAsk.fromName(name) != null)
              name,
        ],
        _ => throw const FormatException('Invalid firstAsks'),
      },
      privacyValue: switch (json['privacy']) {
        null => null,
        final Map raw => () {
          final privacy = PublicDemoPrivacyCert.fromJson(raw);
          return privacy.isEmpty ? null : privacy;
        }(),
        _ => throw const FormatException('Invalid privacy cert'),
      },
      industryNewsValue: switch (json['industryNews']) {
        null => null,
        final Map raw => () {
          final log = PublicDemoNewsLog.fromJson(raw);
          return log.isEmpty ? null : log;
        }(),
        _ => throw const FormatException('Invalid industry news'),
      },
      inHouseValue: switch (json['inHouse']) {
        null => null,
        final Map raw => () {
          final log = PublicDemoInHouseLog.fromJson(raw);
          return log.isEmpty ? null : log;
        }(),
        _ => throw const FormatException('Invalid in-house log'),
      },
      contractWorkValue: switch (json['contractWork']) {
        null => null,
        final Map raw => () {
          final work = PublicDemoContractWork.fromJson(raw);
          return work.isEmpty ? null : work;
        }(),
        _ => throw const FormatException('Invalid contract work'),
      },
    );
  }
}

/// 製品版 調整4: 2年目から雇える2人目の種類.
enum PublicDemoSecondStaffKind {
  /// 営業2人目: 行動+2. 人件費は1人目の営業と同じ.
  sales('営業2人目', 220000),

  /// マネージャー: 行動+2. 人件費は高いが、毎月みんなの満足度が少し上がる.
  manager('マネージャー', 300000);

  const PublicDemoSecondStaffKind(this.label, this.monthlySalary);

  final String label;
  final int monthlySalary;
}
