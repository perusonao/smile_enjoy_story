import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_settlement.dart';
import '../../../game/public_demo/public_demo_client_book.dart';
import '../../../game/public_demo/public_demo_position.dart';
import '../../../game/public_demo/public_demo_assignment.dart';
import '../../../game/public_demo/public_demo_contract.dart';
import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_founding_loan.dart';
import '../../../game/public_demo/public_demo_management_state.dart';
import '../../../game/public_demo/public_demo_random_event.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_satisfaction.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import '../../../game/public_demo/public_demo_team_project.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_loan_advice.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_office_decisions.dart';
import 'public_demo_hiyori_decisions.dart';
import 'public_demo_foreign_decisions.dart';
import 'public_demo_privacy_decisions.dart';
import 'public_demo_contract_work_decisions.dart';
import 'public_demo_partner_decisions.dart';
import 'public_demo_return_day_decisions.dart';
import 'public_demo_sales_review_decisions.dart';
import 'public_demo_welfare_decisions.dart';
import 'public_demo_random_event_decisions.dart';
import 'public_demo_retirement_decisions.dart';
import 'public_demo_sales_decisions.dart';
import 'public_demo_talk_decisions.dart';
import 'public_demo_contact_decisions.dart';
import 'public_demo_life_decisions.dart';
import 'public_demo_nurture_decisions.dart';
import 'public_demo_trouble_decisions.dart';
import 'public_demo_portraits.dart';

/// 再設計 第3段階「見た目と物語」: 判断待ち.
///
/// The management decisions stage 2 added (契約更新、退職予兆の1on1、
/// リード／チーム案件の提案) and the 山場 of the month, as items the home
/// lists (最大3件、重要度順) and the 判断シート they open. Pure: built from
/// the aggregate, applied through the aggregate's own commands.
enum PublicDemoDecisionKind {
  story,

  /// 再設計 第4段階: 月に1件までのランダムイベント.
  randomEvent,
  departureWarning,
  renewal,
  teamProposal,
  // 第3.5段階（モックv2の遷移）.
  placeIdle,

  /// プレイ検証の指摘3: 待機中だがまだ案件に出せない人（力が足りない）を
  /// 研修で伸ばす.
  trainIdle,
  attendInterview,

  /// 単価交渉（Owner決定 2026-12-18）: 客先面談の合格直後に、提示単価のまま
  /// 受けるか、単価を交渉するか.
  rateOffer,

  /// 合格オファー（Owner決定 2026-12-19）: 客先面談に合格した案件（複数あれば
  /// 比べて）どれに参画するか、または全部断るか。月を進める前に必ず選ぶ.
  joinOffer,
  startWork,
  preEntrySales,
  continuation,
  replacement,
  candidateInterview,
  hireDecision,
  recruit,

  /// 序盤の選択肢を絞る（2026-12-16）: 新しい取引先の開拓（タイプを選ぶ）.
  prospect,
  summerBonus,
  salesRep,

  /// オフィス4段階: オフィスの移転（いっぱいのとき判断待ちに並ぶ）.
  officeMove,

  /// BP人材（2026-12-18）: 協力会社の人材を案件に出す.
  partnerStaff,

  /// 福利厚生パッケージ（2026-12-18）: 2年目以降の4月・10月の見直し.
  welfare,

  /// 帰社日の毎月の決め方（Owner決定 2026-12-20）: 強制イベント.
  returnDay,

  /// 帰社日のやること（2026-12-22）: 前回のやることが自動で続く。新入社員・
  /// 退職者のいる月だけ、変えたい時に選べる任意の判断（見送り可）.
  returnDayActivity,

  /// 営業の評価と給与改定（Owner決定 2026-12-20）: 2月.
  salesReview,

  /// Pマーク／ISMSの取得（2026-12-20）: 取るかどうかの判断（急がない）.
  privacyCert,

  /// 受託案件（Owner決定 2026-12-21）: 取引先からのオファー（その月かぎり）.
  contractOffer,

  /// 受託案件: 進捗が遅れたときの判断（残業・増員・納期交渉）.
  contractDelay,

  /// 外国籍エンジニアの在留資格の更新（2026-12-20）: 期限の月は強制.
  visaRenewal,

  /// ひよりの進路（Owner決定 2026-12-20）: 1年目の途中に出る強制イベント.
  hiyoriPath,

  /// 定年・再雇用: 60歳になった社員の強制判断.
  retirement,

  /// 撤退・契約終了・相談（Owner決定 2026-12-18）: 社員からの「現場を
  /// 抜けたい」「会社を辞めたい」相談.
  consultation,

  /// 同: 即日退職で空いた現場に代わりを当てるか.
  vacancy,

  /// トラブルイベント（Owner決定 2026-12-18）: 社員のトラブルの対応.
  trouble,

  /// 同: セキュリティ研修を受けさせるか.
  securityTraining,

  /// 育成とエピソード（Owner決定 2026-12-18）: 社員の物語（選ばなくても何も
  /// 起きない）.
  episode,

  /// 面白さ追加（2026-12-20）: 社員の私生活エピソード.
  life,

  /// 面白さ追加（2026-12-20）: 客先担当者の接待（任意）.
  contact,
  raise,
  founderFollowUp,

  /// プレイ検証の指摘9: 月末の確認で「未対応」と言われる推奨の行動。
  /// ほかの判断に含まれていないものを、ホームの判断待ちに最初から並べる.
  monthTask,

  /// 案件カード・社員カードから開くシート（ホームには並ばない）.
  proposeProject,
  employee,

  /// 待機中の社員を今月提案できない理由（2026-12-27）. ホームのミッションの
  /// カードだけに出す（判断の一覧・件数には入れない）.
  idleBlocked,
}

/// Owner実プレイ指摘: 「未決定N件」が何なのかを短い名前で示す.
extension PublicDemoDecisionKindShortLabel on PublicDemoDecisionKind {
  String get shortLabel => switch (this) {
    PublicDemoDecisionKind.story => '出来事',
    PublicDemoDecisionKind.randomEvent => '急な出来事',
    PublicDemoDecisionKind.departureWarning => '退職の相談',
    PublicDemoDecisionKind.renewal => '契約更新',
    PublicDemoDecisionKind.teamProposal => 'チーム案件',
    PublicDemoDecisionKind.placeIdle ||
    PublicDemoDecisionKind.proposeProject => '案件への提案',
    PublicDemoDecisionKind.trainIdle => '研修',
    PublicDemoDecisionKind.attendInterview => '面談の同席',
    PublicDemoDecisionKind.rateOffer => '単価の交渉',
    PublicDemoDecisionKind.joinOffer => '参画先の決定',
    PublicDemoDecisionKind.startWork => '参画',
    PublicDemoDecisionKind.preEntrySales => '入社前の営業',
    PublicDemoDecisionKind.continuation => '継続の確認',
    PublicDemoDecisionKind.replacement => '交代',
    PublicDemoDecisionKind.candidateInterview => '採用面接',
    PublicDemoDecisionKind.hireDecision => '採用の決定',
    PublicDemoDecisionKind.recruit => '求人',
    PublicDemoDecisionKind.prospect => '新規開拓',
    PublicDemoDecisionKind.summerBonus => '賞与の査定',
    PublicDemoDecisionKind.salesRep => '営業担当の採用',
    PublicDemoDecisionKind.officeMove => 'オフィスの移転',
    PublicDemoDecisionKind.partnerStaff => '協力会社（BP）の紹介',
    PublicDemoDecisionKind.welfare => '福利厚生の見直し',
    PublicDemoDecisionKind.returnDay => '帰社日',
    PublicDemoDecisionKind.returnDayActivity => '帰社日のやること',
    PublicDemoDecisionKind.salesReview => '営業の評価',
    PublicDemoDecisionKind.privacyCert => 'セキュリティ認証（Pマーク・ISMS）',
    PublicDemoDecisionKind.contractOffer => '受託の依頼',
    PublicDemoDecisionKind.contractDelay => '受託の遅れ',
    PublicDemoDecisionKind.visaRenewal => '在留資格',
    PublicDemoDecisionKind.hiyoriPath => 'ひよりの進路',
    PublicDemoDecisionKind.retirement => '定年',
    PublicDemoDecisionKind.consultation => '社員の相談',
    PublicDemoDecisionKind.vacancy => '代わりの人',
    PublicDemoDecisionKind.trouble => '社員のトラブル',
    PublicDemoDecisionKind.securityTraining => 'セキュリティ研修',
    PublicDemoDecisionKind.episode => '社員の物語',
    PublicDemoDecisionKind.life => '社員の私生活',
    PublicDemoDecisionKind.contact => '客先担当者',
    PublicDemoDecisionKind.raise => '昇給の相談',
    PublicDemoDecisionKind.founderFollowUp => 'フォロー面談',
    PublicDemoDecisionKind.monthTask => '未対応のタスク',
    PublicDemoDecisionKind.employee => '社員の判断',
    PublicDemoDecisionKind.idleBlocked => '待機者の提案',
  };
}

/// What the screen does after a decision (when the choice lives elsewhere).
enum PublicDemoDecisionFollowUp { none, openPeople, openSales }

class PublicDemoPendingDecision {
  const PublicDemoPendingDecision({
    required this.id,
    required this.kind,
    required this.title,
    required this.detail,
    required this.costLabel,
    required this.importance,
    this.engineerId,
    this.teamKind,
    this.storyKind,
    this.personId,
    this.projectId,
    this.applicantId,
    this.buttonLabel = '決める',
    this.forced = false,
    this.rateLine,
    this.ratePriceChanges = false,
  });

  /// 契約更新: 更新前後の単価（「単価74万円→74万円/月」）.
  final String? rateLine;

  /// 契約更新: 交渉しなくても単価が動く（出来事の増減が乗る）.
  final bool ratePriceChanges;

  final String id;
  final PublicDemoDecisionKind kind;

  /// One line: "鈴木 葵の契約更新".
  final String title;

  /// One line under it.
  final String detail;

  /// Cost chip on the row: "行動1" / "なし".
  final String costLabel;

  /// Lower comes first.
  final int importance;
  final String? engineerId;
  final PublicDemoTeamProjectKind? teamKind;
  final PublicDemoStoryEventKind? storyKind;

  /// 顔を出す人（社員・候補者）.
  final String? personId;

  /// 関わる案件（「次にやること」の色ブロック、営業タブのハイライト）.
  final String? projectId;
  final String? applicantId;

  /// 「次にやること」の大きなボタン.
  final String buttonLabel;

  /// 初回だけ強制の問い（取引先拡大・採用活動）。答えると以後は任意の判断.
  final bool forced;

  /// 強制判断（Owner決定 2026-12-19）: 月を進める前に必ず選ばせる判断.
  ///
  /// 基準: 一度きり・今月限りの選択で、月を進めると何も選ばないまま片方に
  /// 確定してしまい、選択肢に「保留」「様子見」「本人に任せる」のような
  /// 後回しそのものが無いもの。5月の創業融資、ランダムイベントの追加融資
  /// （借りる／借りない）、3月の来期の方針（1つ選ぶ）.
  ///
  /// 初回だけ強制（Owner決定 2026-12-19）: 取引先拡大（最初の参画が決まったあと）
  /// と採用活動（2人参画したあと）は、最初の1回だけ [forced] にして選ばせる。
  /// 「しない」も選べる（強制なのは選ぶこと）。2回目以降は任意.
  bool get mustDecide =>
      kind == PublicDemoDecisionKind.joinOffer ||
      kind == PublicDemoDecisionKind.returnDay ||
      // 定年・再雇用は、選ばないと月を進められない.
      kind == PublicDemoDecisionKind.retirement ||
      // 賞与の査定は決めるまで月を締められない（2026-12-23: 「今月見送り」と
      // 食い違わないよう、ほかの強制判断と同じく扱う）.
      kind == PublicDemoDecisionKind.summerBonus ||
      forced ||
      (kind == PublicDemoDecisionKind.story &&
          (storyKind == PublicDemoStoryEventKind.foundingLoan ||
              storyKind == PublicDemoStoryEventKind.yearEnd)) ||
      (kind == PublicDemoDecisionKind.randomEvent &&
          id == 'event-${PublicDemoRandomEventKind.extraLoan.name}');

  /// Rows the home and guard list (sheets opened from cards are not).
  bool get listed =>
      kind != PublicDemoDecisionKind.proposeProject &&
      kind != PublicDemoDecisionKind.employee &&
      kind != PublicDemoDecisionKind.idleBlocked;
}

/// 判断のあとに出す結果（面談の結果など）.
class PublicDemoDecisionOutcome {
  const PublicDemoDecisionOutcome({
    required this.success,
    required this.title,
    required this.line,
    this.personId,
    this.detail,
    this.basis = const [],
    this.needsSheet = false,
  });

  final bool success;
  final String title;
  final String line;
  final String? personId;

  /// 社員パラメータ（2026-12-16）: 「何が効いたか」など、結果の補足1行.
  final String? detail;

  /// 判定の理由（2026-12-21）: 客先判定に効いたこと（短い文を最大3つ）.
  final List<String> basis;

  /// 成功でもトースト（2行まで）にせず、結果シートで出す（2026-12-27）.
  final bool needsSheet;
}

class PublicDemoDecisionResult {
  const PublicDemoDecisionResult(
    this.aggregate, [
    this.followUp = PublicDemoDecisionFollowUp.none,
    this.outcome,
  ]);

  final PublicDemoAggregate aggregate;
  final PublicDemoDecisionFollowUp followUp;
  final PublicDemoDecisionOutcome? outcome;
}

class PublicDemoDecisions {
  const PublicDemoDecisions._();

  /// Home shows at most this many.
  static const int homeLimit = 3;

  static const String _skip = PublicDemoStoryEvent.skipOptionId;

  static String _nameOf(PublicDemoAggregate aggregate, String engineerId) =>
      aggregate.workflow.engineers
          .where((engineer) => engineer.id == engineerId)
          .firstOrNull
          ?.name ??
      engineerId;

  /// 判断シートの営業の吹き出しの名前。営業担当を採用している間だけ出す
  /// （未採用の間はひよりの意見だけ。Owner実プレイ指摘）.
  static String? salesVoiceNameFor(PublicDemoAggregate aggregate) {
    final management = aggregate.management;
    if (!management.salesRepActiveIn(aggregate.state.month)) return null;
    // 配置転換した社員が営業のときは、その人の名前（姓）.
    final name = aggregate.salesStaffName;
    return '営業・${name.split(' ').first}';
  }

  /// 月を進める前に必ず選ばせる、今月まだ決めていない判断（先頭が最優先）.
  static List<PublicDemoPendingDecision> forcedOf(
    PublicDemoAggregate aggregate, {
    Set<String> dismissed = const {},
  }) => [
    for (final decision in of(aggregate, dismissed: dismissed))
      if (decision.mustDecide) decision,
  ];

  /// Every unresolved decision this month, most important first.
  /// [dismissed] holds ids the player passed on this month.
  static List<PublicDemoPendingDecision> of(
    PublicDemoAggregate aggregate, {
    Set<String> dismissed = const {},
  }) {
    final state = aggregate.state;
    if (state.isCloseBlocked) return const [];
    final month = state.month;
    final management = aggregate.management;
    final items = <PublicDemoPendingDecision>[];

    // 山場.
    final story = PublicDemoStoryEvent.kindFor(
      state: state,
      workflow: aggregate.workflow,
    );
    if (story != null &&
        !_storyResolved(aggregate, story) &&
        (story != PublicDemoStoryEventKind.teamProject ||
            teamStoryBlockReason(aggregate) == null)) {
      items.add(
        PublicDemoPendingDecision(
          id: 'story-${story.key}',
          kind: PublicDemoDecisionKind.story,
          title: story.title,
          detail: _storyDetail(aggregate, story),
          costLabel: _storyCost(story),
          importance: 10,
          storyKind: story,
        ),
      );
    }

    // ひよりの進路（2026-12-20）: 1年目の途中の強制イベント.
    if (PublicDemoHiyoriDecisions.pending(aggregate) case final hiyori?) {
      items.add(hiyori);
    }

    // 再設計 第4段階: ランダムイベント.
    if (PublicDemoRandomEventDecisions.pending(aggregate) case final event?) {
      items.add(event);
    }

    // 撤退・契約終了・相談（Owner決定 2026-12-18）: 相談と空いた現場.
    final talks = PublicDemoTalkDecisions.pending(aggregate);
    items.addAll(talks);
    final consulting = {
      for (final item in talks)
        if (item.engineerId != null) item.engineerId!,
    };

    // トラブルイベント（Owner決定 2026-12-18）: 社員のトラブルとセキュリティ研修.
    items.addAll(PublicDemoTroubleDecisions.pending(aggregate));

    // 育成とエピソード（Owner決定 2026-12-18）: 社員の物語.
    items.addAll(PublicDemoNurtureDecisions.pending(aggregate));
    // 私生活エピソード（Owner決定 2026-12-20）.
    items.addAll(PublicDemoLifeDecisions.pending(aggregate));
    // 客先担当者の接待（Owner決定 2026-12-20）.
    items.addAll(PublicDemoContactDecisions.pending(aggregate));

    // 退職予兆 (and anyone below the warning line): 1on1.
    final satisfaction = aggregate.satisfactionByEngineerId;
    final atRisk = [
      for (final engineer in aggregate.workflow.engineers)
        if (satisfaction.containsKey(engineer.id) &&
            (management.isWarned(engineer.id) ||
                satisfaction[engineer.id]! <
                    PublicDemoSatisfaction.warningThreshold +
                        aggregate.hiyoriEarlyMargin) &&
            (!management.hadOneOnOne(engineer.id, month) ||
                aggregate.oneOnOnePending(engineer.id)) &&
            !consulting.contains(engineer.id))
          engineer.id,
    ]..sort((a, b) => satisfaction[a]!.compareTo(satisfaction[b]!));
    for (final id in atRisk) {
      final warnedAt = management.warningMonths[id];
      items.add(
        PublicDemoPendingDecision(
          id: 'warning-$id',
          kind: PublicDemoDecisionKind.departureWarning,
          title: '${_nameOf(aggregate, id)}の様子',
          detail: warnedAt == null
              ? '満足度${satisfaction[id]}/100。${_unwarnedCondition(aggregate, satisfaction[id]!)}'
              : aggregate.departureTermsOf(id)!.sentence,
          costLabel: '行動1',
          importance: 20,
          engineerId: id,
        ),
      );
    }

    // 契約更新.
    for (final assignment in aggregate.contractsEndingThisMonth) {
      if (management.renewalChoices.containsKey(assignment.engineerId) ||
          aggregate.isNonRenewal(assignment.engineerId)) {
        continue;
      }
      final preview = aggregate.renewalRatePreviewOf(assignment);
      final rateLine = PublicDemoContract.rateLine(
        preview.before,
        preview.sameAfter,
      );
      items.add(
        PublicDemoPendingDecision(
          id: 'renewal-${assignment.engineerId}',
          kind: PublicDemoDecisionKind.renewal,
          title: '${assignment.engineerName}の契約更新',
          rateLine: rateLine,
          ratePriceChanges: preview.delta != 0,
          detail:
              '${PublicDemoSalesDecisions.assignmentTitle(aggregate, assignment)}・${aggregate.contractPeriodRangeOf(assignment)}・$rateLine${PublicDemoSettlement.suffix(PublicDemoSettlement.rangeFor(runSeed: aggregate.state.runSeed, caseId: assignment.projectId ?? assignment.projectName))}。今月末で期限',
          costLabel: '交渉は行動1',
          importance: 30,
          engineerId: assignment.engineerId,
        ),
      );
    }

    // リード／チーム案件の提案（そろっていて、今月まだ提案していない）.
    for (final kind in PublicDemoTeamProjectKind.values) {
      if (story == PublicDemoStoryEventKind.teamProject &&
          kind == PublicDemoStoryEvent.octoberTeamKind) {
        continue;
      }
      final members = PublicDemoTeamProject.suggestedMembers(
        state: state,
        workflow: aggregate.workflow,
        kind: kind,
      );
      if (members == null ||
          aggregate.teamProjectBlockers(kind, members).isNotEmpty) {
        continue;
      }
      items.add(
        PublicDemoPendingDecision(
          id: 'team-${kind.key}',
          kind: PublicDemoDecisionKind.teamProposal,
          title: '${kind.label}に提案できる',
          detail:
              '${members.map((id) => _nameOf(aggregate, id)).join('・')}で組める',
          costLabel: '行動1',
          importance: 40,
          teamKind: kind,
        ),
      );
    }

    items.addAll(PublicDemoSalesDecisions.pending(aggregate));

    // オフィス4段階: いっぱいなら移転の判断.
    if (PublicDemoOfficeDecisions.pending(aggregate) case final move?) {
      items.add(move);
    }

    // BP人材（2026-12-18）: 協力会社からの紹介.
    if (PublicDemoPartnerDecisions.pending(aggregate) case final partner?) {
      items.add(partner);
    }

    // 帰社日（Owner決定 2026-12-20）: 毎月の決め方（必須）.
    if (PublicDemoReturnDayDecisions.pending(aggregate) case final day?) {
      items.add(day);
    }

    // 営業の評価と給与改定（Owner決定 2026-12-20）: 2月.
    items.addAll(PublicDemoSalesReviewDecisions.pending(aggregate));

    // 福利厚生パッケージ（2026-12-18）: 2年目以降の4月・10月.
    if (PublicDemoWelfareDecisions.pending(aggregate) case final welfare?) {
      items.add(welfare);
    }

    // Pマーク／ISMSの取得（2026-12-20）: エンジニア3名以上か7月以降に1回.
    if (PublicDemoPrivacyDecisions.pending(aggregate) case final privacy?) {
      items.add(privacy);
    }

    // 受託案件（Owner決定 2026-12-21）: オファーと、遅れの判断.
    items.addAll(PublicDemoContractWorkDecisions.pending(aggregate));

    // 外国籍エンジニアの在留資格の更新（2026-12-20）.
    items.addAll(PublicDemoForeignDecisions.pending(aggregate));
    // 定年・再雇用（60歳になった社員）.
    items.addAll(PublicDemoRetirementDecisions.pending(aggregate));

    final departedIds = {
      for (final d in management.departures) d.engineerId,
      // 定年退職を決めた人は今月で辞めるので、ほかの判断は出さない.
      for (final r in management.retirements.values)
        if (!r.reemployed) r.engineerId,
    };
    final activeEngineerIds = {
      for (final e in aggregate.workflow.engineers)
        if (!departedIds.contains(e.id)) e.id,
    };
    final applicantById = {
      for (final a in aggregate.workflow.applicants) a.id: a,
    };
    bool isExpiredOrInvalid(PublicDemoPendingDecision item) {
      // 退職済み・名簿外の社員に関する判断は自動整理（空いた現場への補充は除く）.
      if (item.engineerId != null &&
          item.kind != PublicDemoDecisionKind.vacancy &&
          !activeEngineerIds.contains(item.engineerId)) {
        return true;
      }
      // 応募者に関する採用判断で、すでに入社・不採用・辞退・応募期限切れになったものは自動整理.
      if (item.applicantId != null &&
          (item.kind == PublicDemoDecisionKind.candidateInterview ||
              item.kind == PublicDemoDecisionKind.hireDecision ||
              item.kind == PublicDemoDecisionKind.preEntrySales)) {
        final applicant = applicantById[item.applicantId];
        if (applicant == null ||
            applicant.hasJoined ||
            applicant.stage == PublicDemoApplicantStage.rejected ||
            applicant.stage == PublicDemoApplicantStage.offerDeclined) {
          return true;
        }
        if (item.kind == PublicDemoDecisionKind.candidateInterview &&
            !aggregate.hiringInterviewPending(applicant.id)) {
          final applied = aggregate.clientBook.appliedMonthOf(applicant.id);
          if (applied != null && applied + 1 < month) return true;
        }
      }
      return false;
    }

    final seenIds = <String>{};
    final open = [
      for (final item in items)
        if (!dismissed.contains(item.id) &&
            !isExpiredOrInvalid(item) &&
            seenIds.add(item.id))
          item,
    ]..sort((a, b) => a.importance.compareTo(b.importance));
    return open;
  }

  /// 10月のチーム案件に今月提案できない理由（提案できるなら null）。
  /// 条件（3名・Lv4のリーダーなど）がそろわない山場は、判断にもミッションにも
  /// 出さない（2027-01-02: 受けられない案件が今月の必須になった）。行動の
  /// 使い切りは来月回復するので、理由に数えない.
  static String? teamStoryBlockReason(PublicDemoAggregate aggregate) {
    const kind = PublicDemoStoryEvent.octoberTeamKind;
    final tier = PublicDemoTeamProject.tierFor(kind);
    final members = PublicDemoTeamProject.suggestedMembers(
      state: aggregate.state,
      workflow: aggregate.workflow,
      kind: kind,
    );
    if (members == null) {
      return 'Lv${tier.requiredLevel}のリーダーを含む'
          '${tier.headcount}名がそろわないので、今回は提案できません';
    }
    final blockers = aggregate
        .teamProjectBlockers(kind, members)
        .where((b) => b != PublicDemoTeamProject.noTurnBlocker);
    return blockers.isEmpty ? null : '今回は提案できません（${blockers.join('、')}）';
  }

  static bool _storyResolved(
    PublicDemoAggregate aggregate,
    PublicDemoStoryEventKind kind,
  ) {
    final state = aggregate.state;
    final management = aggregate.management;
    if (management.storyChoices.containsKey(kind.key)) return true;
    return switch (kind) {
      PublicDemoStoryEventKind.foundingLoan => !state.canTakeFoundingLoan,
      PublicDemoStoryEventKind.firstHire => aggregate.workflow.applicants.any(
        (a) => a.stage.index >= PublicDemoApplicantStage.interviewed.index,
      ),
      PublicDemoStoryEventKind.teamProject =>
        management.hasWon(PublicDemoStoryEvent.octoberTeamKind) ||
            management.proposedIn(
              PublicDemoStoryEvent.octoberTeamKind,
              state.month,
            ),
      PublicDemoStoryEventKind.poaching ||
      PublicDemoStoryEventKind.founderBranch =>
        PublicDemoStoryEvent.targetFor(
              kind: kind,
              state: state,
              workflow: aggregate.workflow,
            ) ==
            null,
      PublicDemoStoryEventKind.yearEnd => false,
    };
  }

  static String _storyCost(PublicDemoStoryEventKind kind) => switch (kind) {
    PublicDemoStoryEventKind.foundingLoan => '借入300万円',
    PublicDemoStoryEventKind.firstHire => '面接は行動1',
    PublicDemoStoryEventKind.teamProject => '行動1',
    PublicDemoStoryEventKind.poaching ||
    PublicDemoStoryEventKind.founderBranch => '行動1か約束',
    PublicDemoStoryEventKind.yearEnd => 'なし',
  };

  static String _storyDetail(
    PublicDemoAggregate aggregate,
    PublicDemoStoryEventKind kind,
  ) {
    final target = PublicDemoStoryEvent.targetFor(
      kind: kind,
      state: aggregate.state,
      workflow: aggregate.workflow,
    );
    return switch (kind) {
      PublicDemoStoryEventKind.foundingLoan => '公庫が300万円を利息なしで貸してくれる。借りるのは今月だけ',
      PublicDemoStoryEventKind.firstHire => '応募者と面接して「この人に賭ける」か決める',
      PublicDemoStoryEventKind.teamProject =>
        '1人${publicDemoManYen(PublicDemoPosition.pl.minRate)}/月以上・'
            '${PublicDemoPosition.pl.headcount}名+Lv${PublicDemoPosition.pl.requiredLevel}のリーダーが条件',
      PublicDemoStoryEventKind.poaching =>
        '${target == null ? '' : _nameOf(aggregate, target)}に他社から声がかかった',
      PublicDemoStoryEventKind.founderBranch => '佐藤 健が「独立したい」と打ち明けた',
      PublicDemoStoryEventKind.yearEnd => '1年の締め。来期の方針を1つ選ぶ',
    };
  }

  /// The 判断シート of [decision].
  static PublicDemoDecisionSpec specFor(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => decision.kind == PublicDemoDecisionKind.randomEvent
      ? PublicDemoRandomEventDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.officeMove
      ? PublicDemoOfficeDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.partnerStaff
      ? PublicDemoPartnerDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.welfare
      ? PublicDemoWelfareDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.returnDay ||
            decision.kind == PublicDemoDecisionKind.returnDayActivity
      ? PublicDemoReturnDayDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.salesReview
      ? PublicDemoSalesReviewDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.privacyCert
      ? PublicDemoPrivacyDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.contractOffer ||
            decision.kind == PublicDemoDecisionKind.contractDelay
      ? PublicDemoContractWorkDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.visaRenewal
      ? PublicDemoForeignDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.hiyoriPath
      ? PublicDemoHiyoriDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.retirement
      ? PublicDemoRetirementDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.consultation ||
            decision.kind == PublicDemoDecisionKind.vacancy
      ? PublicDemoTalkDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.trouble ||
            decision.kind == PublicDemoDecisionKind.securityTraining
      ? PublicDemoTroubleDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.episode
      ? PublicDemoNurtureDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.life
      ? PublicDemoLifeDecisions.specFor(aggregate, decision)
      : decision.kind == PublicDemoDecisionKind.contact
      ? PublicDemoContactDecisions.specFor(aggregate, decision)
      : PublicDemoSalesDecisions.specFor(aggregate, decision) ??
            _managementSpec(aggregate, decision);

  /// Whether [decision] opens a 判断シート (others act directly: 案件へ移動、
  /// 昇給・創業メンバーの会話は専用の小窓).
  static bool hasSheet(PublicDemoPendingDecision decision) =>
      switch (decision.kind) {
        PublicDemoDecisionKind.placeIdle ||
        PublicDemoDecisionKind.raise ||
        PublicDemoDecisionKind.founderFollowUp ||
        // 賞与の査定（2026-12-21）は、判断シートではなく査定画面で決める.
        PublicDemoDecisionKind.summerBonus ||
        PublicDemoDecisionKind.monthTask => false,
        _ => true,
      };

  static PublicDemoDecisionSpec _managementSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => switch (decision.kind) {
    PublicDemoDecisionKind.story => _storySpec(aggregate, decision),
    PublicDemoDecisionKind.departureWarning => _warningSpec(
      aggregate,
      decision,
    ),
    PublicDemoDecisionKind.renewal => _renewalSpec(aggregate, decision),
    PublicDemoDecisionKind.teamProposal => _teamSpec(
      aggregate,
      decision,
      decision.teamKind!,
    ),
    _ => throw StateError('no sheet for ${decision.kind}'),
  };

  static String? _noTurn(PublicDemoAggregate aggregate) =>
      aggregate.state.salesRemaining > 0 ? null : '今月の行動は使い切り（来月回復）';

  static PublicDemoDecisionSpec _warningSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final name = _nameOf(aggregate, id);
    final sat = aggregate.satisfactionByEngineerId[id] ?? 50;
    final repeated = aggregate.management.hadOneOnOne(
      id,
      aggregate.state.month - 1,
    );
    final gain = repeated
        ? PublicDemoSatisfaction.repeatedOneOnOneDelta
        : PublicDemoSatisfaction.oneOnOneDelta;
    final after = sat + gain;
    final warn = PublicDemoSatisfaction.warningThreshold;
    final terms = aggregate.departureTermsOf(id);
    final canTalk = aggregate.canPlayOneOnOne(id);
    final pending = aggregate.oneOnOnePending(id);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '$nameと話すか',
      situation:
          '満足度$sat/100（${PublicDemoMoodLevel.of(satisfaction: sat, warned: aggregate.management.isWarned(id)).label}）。${decision.detail}',
      hiyoriOpinion: '$nameさん、最近お昼を一人で食べています。辞めてしまう前に話を聞きましょう。',
      salesOpinion: '1on1に行動を使うと営業が1件減ります。案件に入れて稼働させる方が早いです。',
      salesVoiceName: salesVoiceNameFor(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'talk',
          label: pending ? '1on1の続き' : '1on1で話す',
          cost: pending ? '行動は使用済み' : '行動1',
          outcome:
              '顔と様子を見て聞き方を選ぶ（途中終了可）。うまく聞けると月末に満足度が最大+$gain（満足度$after/100・${terms == null ? '$warn未満で退職の予兆' : '${terms.keepCondition}で予兆が消える'}）。外すと上がらず、聞きすぎると少し下がる',
          ifDeclined: terms == null
              ? '満足度は下がり続け、予兆から2か月で退職することがある'
              : terms.sentence,
          disabledReason: canTalk
              ? null
              : (aggregate.oneOnOneBlockReason(id) ?? _noTurn(aggregate)),
        ),
        const PublicDemoDecisionOption(
          id: 'wait',
          label: '今月は話さずに様子を見る',
          cost: 'なし',
          outcome: '行動を営業に回せる',
          ifDeclined: '行動を1回使って1on1をすることになる',
        ),
      ],
    );
  }

  /// 予兆が出ていない人の条件. もう30を切っている人には「下回ると」と言わない.
  static String _unwarnedCondition(PublicDemoAggregate aggregate, int value) {
    const line = PublicDemoSatisfaction.warningThreshold;
    return value >= line
        ? '$lineを下回ると退職の予兆が出る'
        : '$lineを下回っているので、今月末に退職の予兆が出ることがある';
  }

  static PublicDemoDecisionSpec _renewalSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final id = decision.engineerId!;
    final assignment = aggregate.contractsEndingThisMonth
        .where((a) => a.engineerId == id)
        .first;
    final relation = assignment.clientRelation ?? 50;
    final sat = aggregate.satisfactionByEngineerId[id] ?? 50;
    final repActive = aggregate.management.salesRepActiveIn(
      aggregate.state.month,
    );
    final same = PublicDemoContract.sameTermsChance(
      clientRelation: relation,
      satisfaction: sat,
      salesRepActive: repActive,
      newsPoints: aggregate.renewalNewsPointsFor(assignment),
    );
    // 単価交渉（Owner決定 2026-12-18）: 交渉の見込みは、営業担当・取引先との
    // 関係（初取引・顔なじみ・信頼）・盛りでも変わる.
    final outlook = aggregate.renewalNegotiationOutlookFor(assignment);
    final negotiate = outlook.chance;
    // 単価交渉が通らなければ同条件の更新にフォールバックするので、終了の
    // 見込みは同条件の更新より高くならない.
    final negotiateEnds = 100 - (negotiate > same ? negotiate : same);
    final sameAfterFail = 100 - negotiate - negotiateEnds;
    final rate = assignment.monthlyRate ?? 0;
    final preview = aggregate.renewalRatePreviewOf(assignment);
    final raised = preview.raisedAfter;
    final sameLine = PublicDemoContract.rateLine(rate, preview.sameAfter);
    final raisedRateLine = PublicDemoContract.rateLine(rate, raised);
    final period = aggregate.contractPeriodRangeOf(assignment)!;
    final nextPeriod = aggregate.renewalPeriodRangeOf(assignment)!;
    final eventNote = preview.delta == 0
        ? ''
        : '（今月の出来事で${publicDemoManYen(preview.delta, signed: true)}）';
    final raiseStep = raised - preview.sameAfter;
    // ポジションと単価を並べる（2026-12-20）.
    final position =
        assignment.priceTier ??
        PublicDemoClientBook.positionFor(assignment.projectId, rate);
    final range = PublicDemoSettlement.rangeFor(
      runSeed: aggregate.state.runSeed,
      caseId: assignment.projectId ?? assignment.projectName,
    );
    final line = PublicDemoPosition.lineFor(
      rate,
      position: position,
      range: range,
    );
    final engineerPosition = PublicDemoEngineerPosition.forEngineer(
      state: aggregate.state,
      workflow: aggregate.workflow,
      engineerId: id,
    );
    final gapNote = engineerPosition == null
        ? ''
        : '（${PublicDemoPositionRules.noteFor(engineerPosition, position)}）';
    final reason =
        '客先との関係${publicDemoRelationLabel(relation)}・満足度$sat/100${repActive ? '・営業担当あり' : ''}';
    return PublicDemoDecisionSpec(
      id: decision.id,
      // 終了の見込みの内訳と高・中・低の境目の両方を、スクロールせずに出す.
      tall: true,
      title: '${assignment.engineerName}の契約をどうするか',
      situation:
          '${PublicDemoSalesDecisions.assignmentTitle(aggregate, assignment)}（$line）今の契約$period${aggregate.joinedNoteOf(assignment)}が今月末で期限$gapNote。決めなければ${preview.delta == 0 ? '同条件で' : ''}更新を申し込む',
      hiyoriOpinion:
          '交渉が通らなくても${preview.delta == 0 ? '同条件で' : ''}更新は申し込めます。ただ、客先との関係は下がります。',
      salesOpinion:
          '+${publicDemoManYen(raiseStep)}は半年で${publicDemoManYen(raiseStep * 6)}の差です。関係が良いうちに単価を上げましょう。',
      salesVoiceName: salesVoiceNameFor(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: PublicDemoRenewalChoice.renewSame.name,
          label: preview.delta == 0 ? '同条件で更新' : '交渉せず更新',
          cost: 'なし',
          outcome: '$sameLine$eventNote・更新後$nextPeriod（終了${100 - same}%）',
          chance: PublicDemoChance.ofPercent(same),
          chanceNote: '$same%',
          chanceReason: reason,
          ifDeclined: '交渉するか、契約を終える',
        ),
        PublicDemoDecisionOption(
          id: PublicDemoRenewalChoice.negotiateRaise.name,
          label: '単価交渉して更新',
          cost: '行動1',
          outcome:
              '通れば$raisedRateLineで更新。だめでも更新を申し込む（$sameLine・$sameAfterFail%、'
              '終了$negotiateEnds%）。通らないと客先との関係が下がる（−${PublicDemoContract.failedNegotiationRelationPenalty}。'
              '会社の信頼度・担当者との関係は下がらない）',
          chance: PublicDemoChance.ofPercent(negotiate),
          chanceNote: '$negotiate%',
          chanceReason: outlook.reason,
          ifDeclined: '単価は上がらないが、関係は守れる',
          disabledReason:
              aggregate.renewalNegotiationBlockReason(assignment) ??
              _noTurn(aggregate),
        ),
        PublicDemoDecisionOption(
          id: PublicDemoRenewalChoice.end.name,
          label: '契約を終える',
          cost: '来月から売上${publicDemoManYen(rate)}がなくなる',
          outcome: '来月は待機。別の案件へ営業できる',
          ifDeclined: '今の案件で稼働を続ける',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _teamSpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
    PublicDemoTeamProjectKind kind,
  ) {
    final state = aggregate.state;
    final members = PublicDemoTeamProject.suggestedMembers(
      state: state,
      workflow: aggregate.workflow,
      kind: kind,
    );
    final blockers = aggregate.teamProjectBlockers(kind, members ?? const []);
    final tier = PublicDemoTeamProject.tierFor(kind);
    final chance = PublicDemoTeamProject.chanceFor(
      state: state,
      kind: kind,
      memberIds: members ?? const [],
    );
    final repActive = aggregate.management.salesRepActiveIn(state.month);
    final disabled = members == null
        ? '${tier.headcount}名（Lv${tier.requiredLevel}のリーダーを含む）がそろっていない'
        : blockers.isNotEmpty
        ? blockers.join('、')
        : _noTurn(aggregate);
    return PublicDemoDecisionSpec(
      id: decision.id,
      title: '${kind.label}に提案するか',
      situation:
          '${tier.short}／1人${publicDemoManYen(tier.minRate)}〜${PublicDemoSettlement.suffix(PublicDemoSettlement.rangeFor(runSeed: state.runSeed, caseId: PublicDemoTeamProject.projectNameFor(kind)))}・${tier.headcount}名で半年。${members == null ? '体制がそろっていない' : '${members.map((id) => _nameOf(aggregate, id)).join('・')}で組める'}',
      hiyoriOpinion: '${tier.headcount}名を半年まとめて出すので、外れると待機が一気に増えます。',
      salesOpinion: 'ここを取れば稼ぐ力が一段上がります。来期の顔ぶれが変わる案件です。',
      salesVoiceName: salesVoiceNameFor(aggregate),
      options: [
        PublicDemoDecisionOption(
          id: 'propose',
          label: '提案する',
          cost: '行動1',
          outcome:
              '受注すれば${PublicDemoContractPeriod.range(aggregate.state.month + 1, aggregate.state.month + PublicDemoTeamProject.termMonths)}の契約',
          chance: PublicDemoChance.ofPercent(chance),
          chanceNote: '$chance%',
          chanceReason: '${kind.label}の基本の見込み${repActive ? '+営業担当' : ''}',
          ifDeclined: '今の案件のまま。来月また提案できる（1月まで）',
          disabledReason: disabled,
        ),
        const PublicDemoDecisionOption(
          id: _skip,
          label: '今月はこの提案を見送る',
          cost: 'なし',
          outcome: '行動を他の営業に回せる',
          ifDeclined: '行動を1回使って提案する',
        ),
      ],
    );
  }

  static PublicDemoDecisionSpec _storySpec(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) => _storySpecBody(
    aggregate,
    decision,
  ).withScene(PublicDemoPortraits.bannerFor(decision.storyKind!));

  static PublicDemoDecisionSpec _storySpecBody(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    final kind = decision.storyKind!;
    final voice = salesVoiceNameFor(aggregate);
    final target = PublicDemoStoryEvent.targetFor(
      kind: kind,
      state: aggregate.state,
      workflow: aggregate.workflow,
    );
    final targetName = target == null ? '' : _nameOf(aggregate, target);
    final sat = target == null
        ? 50
        : aggregate.satisfactionByEngineerId[target] ?? 50;
    PublicDemoDecisionOption storyOption(
      PublicDemoStoryOption option, {
      required String outcome,
      required String ifDeclined,
      PublicDemoChance? chance,
      String? chanceNote,
      String? chanceReason,
    }) => PublicDemoDecisionOption(
      id: option.id,
      label: option.label,
      cost: option.usesTurn ? '行動1' : 'なし',
      outcome: outcome,
      chance: chance,
      chanceNote: chanceNote,
      chanceReason: chanceReason,
      ifDeclined: ifDeclined,
      disabledReason: option.usesTurn ? _noTurn(aggregate) : null,
    );
    switch (kind) {
      case PublicDemoStoryEventKind.foundingLoan:
        final advice = PublicDemoLoanAdvice.founding(aggregate);
        return PublicDemoDecisionSpec(
          id: decision.id,
          title: '創業融資を借りるか',
          situation:
              '${publicDemoManYen(PublicDemoFoundingLoan.principal)}を利息なしで。11月から毎月${publicDemoManYen(PublicDemoFoundingLoan.monthlyRepayment)}返す',
          hiyoriOpinion: advice.hiyori,
          salesOpinion: '借りて今のうちに人を採りましょう。上の単価帯は人数がないと受けられません。',
          salesVoiceName: voice,
          options: [
            PublicDemoDecisionOption(
              id: 'borrow',
              label: '300万円を借りる',
              cost: '借入300万円（11月から月10万円返済）',
              outcome: advice.borrowOutcome,
              ifDeclined: advice.ifNotBorrowed,
            ),
            const PublicDemoDecisionOption(
              id: _skip,
              label: '融資は借りない',
              cost: 'なし',
              outcome: '返済なし。採用は現金の範囲で',
              ifDeclined: '借入残が企業価値から引かれる',
            ),
          ],
        );
      case PublicDemoStoryEventKind.firstHire:
        return PublicDemoDecisionSpec(
          id: decision.id,
          title: 'はじめての採用面接',
          situation: '応募者のスキルシートと面接メモを見て、この人に賭けるかを決める',
          hiyoriOpinion: '最初の1人は慎重に。シートの書き方より、面接で具体例が出るかを見てください。',
          salesOpinion: '今採れば夏から稼げます。待つほど良い人は他社に行きます。',
          salesVoiceName: voice,
          options: const [
            PublicDemoDecisionOption(
              id: 'people',
              label: '応募者を見る（社員タブ）',
              cost: '面接1人につき行動1',
              outcome: '応募者カードから採用面接か見送りを選ぶ',
              ifDeclined: '今月は採用が進まない',
            ),
            PublicDemoDecisionOption(
              id: _skip,
              label: '今月は誰も採用しない',
              cost: 'なし',
              outcome: '人件費は増えない。行動を営業に回せる',
              ifDeclined: '面接に行動を使う',
            ),
          ],
        );
      case PublicDemoStoryEventKind.teamProject:
        return _teamSpec(
          aggregate,
          decision,
          PublicDemoStoryEvent.octoberTeamKind,
        );
      case PublicDemoStoryEventKind.poaching:
        final options = PublicDemoStoryEvent.poachingOptions;
        return PublicDemoDecisionSpec(
          id: decision.id,
          title: '$targetNameを引き留めるか',
          situation: '他社が$targetNameに今より高い給与を提示した。満足度$sat/100',
          hiyoriOpinion: '$targetNameさん、迷っているようです。話を聞くなら今です。',
          salesOpinion: '引き留めに行動を使うより、その分で新しい案件を取りましょう。',
          salesVoiceName: voice,
          options: [
            storyOption(
              options[0],
              outcome: '満足度+${options[0].satisfactionDelta}',
              chance: PublicDemoChance.ofPercent(
                (sat + options[0].satisfactionDelta) >= 50 ? 80 : 45,
              ),
              chanceNote: '満足${sat + options[0].satisfactionDelta}',
              chanceReason:
                  '満足度$sat/100（+${options[0].satisfactionDelta}）。50以上なら気持ちが残る',
              ifDeclined: '話を聞かないまま2月を迎える',
            ),
            storyOption(
              options[1],
              outcome: '満足度+${options[1].satisfactionDelta}。来期の人件費が3万円/月増える',
              ifDeclined: '来期の人件費は増えない',
            ),
            storyOption(
              options[2],
              outcome: '満足度はそのまま',
              // 「任せる」は何もしない側。「選ばないと：引き留める」は逆向き
              // になるので出さない.
              ifDeclined: '',
            ),
          ],
        );
      case PublicDemoStoryEventKind.founderBranch:
        final options = PublicDemoStoryEvent.founderOptions;
        return PublicDemoDecisionSpec(
          id: decision.id,
          title: '佐藤 健にどう応えるか',
          situation: '創業から支えてきた佐藤 健が「独立したい」と打ち明けた。満足度$sat/100',
          hiyoriOpinion: '佐藤さんが抜けると稼ぎ頭がいなくなります。まずは気持ちを受け止めましょう。',
          salesOpinion: 'リーダーを任せれば、チーム案件の芯になります。背中を押しましょう。',
          salesVoiceName: voice,
          options: [
            storyOption(
              options[0],
              outcome: '満足度+${options[0].satisfactionDelta}。来期はリーダーとして残る',
              ifDeclined: '来期の体制にリーダーがいない',
            ),
            storyOption(
              options[1],
              outcome: '満足度+${options[1].satisfactionDelta}。年度末までは今の案件で稼働',
              ifDeclined: '独立の話は宙に浮いたまま',
            ),
            storyOption(
              options[2],
              outcome: '満足度はそのまま',
              ifDeclined: 'どちらかの答えを伝える',
            ),
          ],
        );
      case PublicDemoStoryEventKind.yearEnd:
        final options = PublicDemoStoryEvent.yearEndOptions;
        return PublicDemoDecisionSpec(
          id: decision.id,
          title: '来期の方針を1つ選ぶ',
          situation: '決算の月。選んだ方針は年度末の振り返りに残る',
          hiyoriOpinion: '来期は今の取引先と社員を守るのが安全です。',
          salesOpinion: '称号を上げるなら、採用を増やして上の単価帯を狙いましょう。',
          salesVoiceName: voice,
          options: [
            for (final option in options)
              storyOption(
                option,
                outcome: '${option.result}（振り返りに残るだけ。現金や満足度は変わらない）',
                ifDeclined: '別の方針で来期を始める',
              ),
          ],
        );
    }
  }

  /// Applies [optionId] of [decision] through the aggregate's own commands.
  static PublicDemoDecisionResult apply(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
    String optionId,
  ) {
    if (decision.kind == PublicDemoDecisionKind.randomEvent) {
      return PublicDemoRandomEventDecisions.apply(aggregate, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.officeMove) {
      return PublicDemoOfficeDecisions.apply(aggregate, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.partnerStaff) {
      return PublicDemoPartnerDecisions.apply(aggregate, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.welfare) {
      return PublicDemoWelfareDecisions.apply(aggregate, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.returnDay ||
        decision.kind == PublicDemoDecisionKind.returnDayActivity) {
      return PublicDemoReturnDayDecisions.apply(aggregate, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.salesReview) {
      return PublicDemoSalesReviewDecisions.apply(
        aggregate,
        decision,
        optionId,
      );
    }
    if (decision.kind == PublicDemoDecisionKind.privacyCert) {
      return PublicDemoPrivacyDecisions.apply(aggregate, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.contractOffer ||
        decision.kind == PublicDemoDecisionKind.contractDelay) {
      return PublicDemoContractWorkDecisions.apply(
        aggregate,
        decision,
        optionId,
      );
    }
    if (decision.kind == PublicDemoDecisionKind.visaRenewal) {
      return PublicDemoForeignDecisions.apply(aggregate, decision, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.hiyoriPath) {
      return PublicDemoHiyoriDecisions.apply(aggregate, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.retirement) {
      return PublicDemoRetirementDecisions.apply(aggregate, decision, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.consultation ||
        decision.kind == PublicDemoDecisionKind.vacancy) {
      return PublicDemoTalkDecisions.apply(aggregate, decision, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.trouble ||
        decision.kind == PublicDemoDecisionKind.securityTraining) {
      return PublicDemoTroubleDecisions.apply(aggregate, decision, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.episode) {
      return PublicDemoNurtureDecisions.apply(aggregate, decision, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.life) {
      return PublicDemoLifeDecisions.apply(aggregate, decision, optionId);
    }
    if (decision.kind == PublicDemoDecisionKind.contact) {
      return PublicDemoContactDecisions.apply(aggregate, decision, optionId);
    }
    switch (decision.kind) {
      case PublicDemoDecisionKind.story:
      case PublicDemoDecisionKind.departureWarning:
      case PublicDemoDecisionKind.renewal:
      case PublicDemoDecisionKind.teamProposal:
        break;
      default:
        return PublicDemoSalesDecisions.apply(aggregate, decision, optionId);
    }
    switch (decision.kind) {
      case PublicDemoDecisionKind.departureWarning:
        if (optionId == 'talk') {
          return PublicDemoDecisionResult(
            aggregate.holdOneOnOne(decision.engineerId!),
          );
        }
        return PublicDemoDecisionResult(aggregate);
      case PublicDemoDecisionKind.renewal:
        final choice = PublicDemoRenewalChoice.fromName(optionId);
        if (choice == null) return PublicDemoDecisionResult(aggregate);
        return PublicDemoDecisionResult(
          aggregate.setRenewalChoice(decision.engineerId!, choice),
        );
      case PublicDemoDecisionKind.teamProposal:
        return PublicDemoDecisionResult(
          _propose(aggregate, decision.teamKind!, optionId),
        );
      case PublicDemoDecisionKind.story:
        final kind = decision.storyKind!;
        switch (kind) {
          case PublicDemoStoryEventKind.foundingLoan:
            return PublicDemoDecisionResult(
              optionId == 'borrow'
                  ? aggregate.takeFoundingLoan()
                  : aggregate.chooseStoryOption(kind, _skip),
            );
          case PublicDemoStoryEventKind.firstHire:
            if (optionId == 'people') {
              return PublicDemoDecisionResult(
                aggregate,
                PublicDemoDecisionFollowUp.openPeople,
              );
            }
            return PublicDemoDecisionResult(
              aggregate.chooseStoryOption(kind, _skip),
            );
          case PublicDemoStoryEventKind.teamProject:
            if (optionId == _skip) {
              return PublicDemoDecisionResult(
                aggregate.chooseStoryOption(kind, _skip),
              );
            }
            return PublicDemoDecisionResult(
              _propose(
                aggregate,
                PublicDemoStoryEvent.octoberTeamKind,
                optionId,
              ),
            );
          case PublicDemoStoryEventKind.poaching:
          case PublicDemoStoryEventKind.founderBranch:
          case PublicDemoStoryEventKind.yearEnd:
            return PublicDemoDecisionResult(
              aggregate.chooseStoryOption(kind, optionId),
            );
        }
      default:
        return PublicDemoDecisionResult(aggregate);
    }
  }

  static PublicDemoAggregate _propose(
    PublicDemoAggregate aggregate,
    PublicDemoTeamProjectKind kind,
    String optionId,
  ) {
    if (optionId != 'propose') return aggregate;
    final members = PublicDemoTeamProject.suggestedMembers(
      state: aggregate.state,
      workflow: aggregate.workflow,
      kind: kind,
    );
    if (members == null) return aggregate;
    return aggregate.proposeTeamProject(kind, members);
  }

  /// Whether choosing [optionId] closes [decision] for this month even when
  /// the aggregate did not change (the "見送る／様子を見る" options).
  /// [decision] が、面接の始まっている応募者のもの（面接の途中・採否の判断
  /// 待ち）なら、その人の名前. そうでなければ null.
  static String? openInterviewName(
    PublicDemoAggregate aggregate,
    PublicDemoPendingDecision decision,
  ) {
    String? applicantName(String? id) => aggregate.workflow.applicants
        .where((a) => a.id == id)
        .firstOrNull
        ?.name;
    switch (decision.kind) {
      case PublicDemoDecisionKind.hireDecision:
        return applicantName(decision.applicantId);
      case PublicDemoDecisionKind.candidateInterview:
        final id = decision.applicantId;
        return id != null && aggregate.hiringInterviewPending(id)
            ? applicantName(id)
            : null;
      case PublicDemoDecisionKind.salesRep:
        final applicant = aggregate.management.salesApplicant;
        return decision.id == 'sales-candidate' &&
                applicant != null &&
                applicant.interviewed
            ? applicant.name
            : null;
      default:
        return null;
    }
  }

  static bool dismisses(PublicDemoPendingDecision decision, String optionId) =>
      optionId == _skip || optionId == 'wait' || optionId == 'decline';

  /// Contracts list helper for tests.
  static List<PublicDemoAssignment> endingContracts(
    PublicDemoAggregate aggregate,
  ) => aggregate.contractsEndingThisMonth;
}
