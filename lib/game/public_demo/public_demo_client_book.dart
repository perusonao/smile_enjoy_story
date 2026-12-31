import 'public_demo_annual_income.dart';
import 'dart:math';

import '../../domain/domain.dart';
import 'public_demo_client_catalog.dart';
import 'public_demo_employee_traits.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_foreign.dart';
import 'public_demo_industry_news.dart';
import 'public_demo_position.dart';
import 'public_demo_rng.dart';
import 'public_demo_work_style.dart';
import 'public_demo_skill_sheet_padding.dart';

/// 序盤の選択肢を絞る（Owner決定 2026-12-16）: 取引先との関係.
///
/// 初取引 → 顔なじみ（参画で。案件が1件増える）→ 信頼（契約更新で。高単価
/// 案件が開く）の3段階.
enum PublicDemoClientTrust {
  firstDeal('初取引'),
  familiar('顔なじみ'),
  trusted('信頼');

  const PublicDemoClientTrust(this.label);

  final String label;

  /// 合格見込みへの上乗せ（関係が深いほど通りやすい）.
  /// この関係で同時に参画できる人数（人数で大きな案件の会社は+1）.
  int headcountFor(PublicDemoProspectType? type) =>
      switch (this) {
        PublicDemoClientTrust.firstDeal => 1,
        PublicDemoClientTrust.familiar => 2,
        PublicDemoClientTrust.trusted => 3,
      } +
      (type == PublicDemoProspectType.team ? 1 : 0);

  int get chanceBonus => switch (this) {
    PublicDemoClientTrust.firstDeal => 0,
    PublicDemoClientTrust.familiar => 4,
    PublicDemoClientTrust.trusted => 8,
  };

  /// 信頼度（0〜100）のうち、この段階が受け持つ範囲（Owner決定 2026-12-20:
  /// 3段階は数値と連動する。数値が正で、段階はその帯の名前）.
  int get minPoints => switch (this) {
    PublicDemoClientTrust.firstDeal => 0,
    PublicDemoClientTrust.familiar => 40,
    PublicDemoClientTrust.trusted => 70,
  };

  int get maxPoints => switch (this) {
    PublicDemoClientTrust.firstDeal => 39,
    PublicDemoClientTrust.familiar => 69,
    PublicDemoClientTrust.trusted => 100,
  };

  /// その段階に入った直後の数値.
  int get basePoints => switch (this) {
    PublicDemoClientTrust.firstDeal => 20,
    PublicDemoClientTrust.familiar => 40,
    PublicDemoClientTrust.trusted => 70,
  };

  /// 次の段階が開く数値（信頼は最後なので null）.
  int? get nextAt => switch (this) {
    PublicDemoClientTrust.firstDeal => 40,
    PublicDemoClientTrust.familiar => 70,
    PublicDemoClientTrust.trusted => null,
  };

  static PublicDemoClientTrust? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 新規開拓で選ぶ取引先のタイプ.
enum PublicDemoProspectType {
  easy('通りやすいが低単価'),
  premium('高単価だが厳しい'),
  team('人数で大きな案件');

  const PublicDemoProspectType(this.label);

  final String label;

  PublicDemoOfferKind get offerKind => switch (this) {
    PublicDemoProspectType.easy => PublicDemoOfferKind.prospectEasy,
    PublicDemoProspectType.premium => PublicDemoOfferKind.prospectPremium,
    PublicDemoProspectType.team => PublicDemoOfferKind.prospectTeam,
  };

  /// このタイプで開拓される取引先（残っていなければ別の取引先）.
  String get preferredClientId => switch (this) {
    PublicDemoProspectType.easy => 'client-bright-solutions',
    PublicDemoProspectType.premium => 'client-future-web',
    PublicDemoProspectType.team => 'client-nova-infra',
  };

  static PublicDemoProspectType? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 取引先が出す案件の種類（条件・単価・通りやすさ）.
enum PublicDemoOfferKind {
  firstStrict(1, '基幹システムの刷新', 4, 620000, 700000, 60, 1, false),
  firstEasy(2, '業務システムの保守', 2, 450000, 510000, 78, 1, false),
  familiarExtra(3, '画面まわりの改修', 3, 500000, 550000, 70, 1, true),
  trustedPremium(4, '新規開発の中心メンバー', 3, 680000, 750000, 62, 1, false),
  prospectEasy(5, 'テストと運用', 1, 450000, 490000, 80, 1, false),
  prospectPremium(6, '新サービスの立ち上げ', 4, 660000, 750000, 48, 1, false),
  prospectTeam(7, '大きな開発チーム', 2, 520000, 550000, 66, 2, false),

  /// 製品版 調整1: 直契約のプライム案件（PMの帯 100〜110万円、Lv4の人だけ）.
  directPrime(8, '直契約のプライム案件', 4, 1000000, 1100000, 58, 1, false),

  /// 信頼度90以上の会社だけが出す、リードを任される案件（Owner決定 2026-12-20）.
  trustedLead(9, 'リードを任される案件', 4, 740000, 820000, 60, 1, false);

  const PublicDemoOfferKind(
    this.code,
    this.title,
    this.requiredYears,
    this.minRate,
    this.maxRate,
    this.baseChance,
    this.seats,
    this.usesSecondaryLanguage,
  );

  /// 案件 id の下1桁.
  final int code;
  final String title;

  /// 求める経験（年）.
  final int requiredYears;
  final int minRate;
  final int maxRate;

  /// 経験がちょうど足りるときの合格見込み（%）.
  final int baseChance;

  /// 同じ月に入れる人数.
  final int seats;
  final bool usesSecondaryLanguage;

  static PublicDemoOfferKind? fromCode(int code) =>
      values.where((value) => value.code == code).firstOrNull;

  /// 募集ポジション（2026-12-20）: 案件の単価帯の主軸。単価は、このポジションの
  /// 帯（[PublicDemoPosition.minRate]〜[PublicDemoPosition.maxRate]）の中にある.
  PublicDemoPosition get position => switch (this) {
    firstEasy ||
    familiarExtra ||
    prospectEasy ||
    prospectTeam => PublicDemoPosition.pg,
    firstStrict || trustedPremium || prospectPremium => PublicDemoPosition.se,
    trustedLead => PublicDemoPosition.sl,
    directPrime => PublicDemoPosition.pm,
  };

  /// 上位帯（単価の高い案件）。オフィス4段階のグレード効果（客先からの信頼）
  /// で通りやすくなる.
  bool get isUpperBand => switch (this) {
    firstStrict ||
    trustedPremium ||
    prospectPremium ||
    directPrime ||
    trustedLead => true,
    firstEasy || familiarExtra || prospectEasy || prospectTeam => false,
  };
}

/// 進行中の新規開拓.
class PublicDemoProspect {
  const PublicDemoProspect({
    required this.type,
    required this.clientId,
    required this.startedMonth,
    this.progress = 0,
  });

  final PublicDemoProspectType type;
  final String clientId;
  final int startedMonth;
  final int progress;

  PublicDemoProspect withProgress(int value) => PublicDemoProspect(
    type: type,
    clientId: clientId,
    startedMonth: startedMonth,
    progress: value,
  );

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'clientId': clientId,
    'startedMonth': startedMonth,
    'progress': progress,
  };

  factory PublicDemoProspect.fromJson(Map<String, dynamic> json) {
    final type = PublicDemoProspectType.fromName(json['type']);
    final clientId = json['clientId'];
    final started = json['startedMonth'];
    final progress = json['progress'];
    if (type == null ||
        clientId is! String ||
        started is! int ||
        progress is! int ||
        progress < 0) {
      throw const FormatException('Invalid prospect');
    }
    return PublicDemoProspect(
      type: type,
      clientId: clientId,
      startedMonth: started,
      progress: progress,
    );
  }
}

/// 今月の案件の合格見込み.
enum PublicDemoOfferOutlook {
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoOfferOutlook(this.label);

  final String label;

  static PublicDemoOfferOutlook of(int chance) => chance >= 70
      ? PublicDemoOfferOutlook.high
      : chance >= 45
      ? PublicDemoOfferOutlook.medium
      : PublicDemoOfferOutlook.low;
}

/// 一人を一件に出したときの見込み（経験と条件の差で決まる）.
class PublicDemoOfferFit {
  const PublicDemoOfferFit({
    required this.language,
    required this.relevantMonths,
    required this.holdsLanguage,
    bool? hasLanguageExperience,
    required this.requiredYears,
    required this.chance,
    int? partnerChance,
    int? clientChance,
    this.helped = const [],
    this.hurt = const [],
    this.padded = false,
    this.fieldLabel = '',
    this.projectPosition,
    this.engineerPosition,
    this.japaneseLevel,
    this.requiredJapaneseLevel,
    this.japaneseShort = 0,
    this.globalProject = false,
    this.englishNote = '',
    this.workStyle,
    this.workPreference,
  }) : hasLanguageExperience = hasLanguageExperience ?? holdsLanguage,
       partnerChance = partnerChance ?? chance,
       clientChance = clientChance ?? chance;

  /// 案件の言語の実務経験が本当にあるか（スキルシートの「盛り」は数えない）.
  final bool hasLanguageExperience;

  /// 案件の言語が実務未経験の人の見込みの上限（%）。[PublicDemoOfferOutlook]
  /// の「高」（70以上）には届かない（2026-12-27: PHP未経験でも見込み「高」に
  /// なっていた。IT経験の長さ・信頼度・営業などの加点が積み上がるため）.
  static const int noExperienceChanceCap = 69;

  /// スキルシートの「盛り」（2026-12-17）: 経験を1年盛って出しているか.
  final bool padded;

  /// [noExperienceChanceCap] に対応する、面談1回あたりの合格率の上限
  /// （二つ続けて69%）.
  static const int unexperiencedStepCap = 83;

  /// 分野（2026-12-20）: 案件の分野の表示名（「金融」など。分からなければ空）.
  final String fieldLabel;

  /// 募集ポジションと、技術者の格（2026-12-20）.
  final PublicDemoPosition? projectPosition;
  final PublicDemoPosition? engineerPosition;

  /// 外国籍の仕組み（2026-12-20）: 本人の日本語レベル（日本語が母語でない人
  /// だけ。日本人は null）と、案件が求める水準・足りない段階の数。
  /// グローバル案件か（英語が効く）と、そのときの英語の一言.
  final int? japaneseLevel;
  final int? requiredJapaneseLevel;
  final int japaneseShort;
  final bool globalProject;
  final String englishNote;

  /// 市場の常駐化（2026-12-24）: 案件の勤務形態と本人の希望（分からなければ null）.
  final PublicDemoWorkStyle? workStyle;
  final PublicDemoWorkPreference? workPreference;

  PublicDemoWorkFit? get workFit => workStyle == null
      ? null
      : workPreference?.fitFor(workStyle!);

  /// 「希望○合う」「希望✕合わない（満足度 毎月−4）」.
  String? get workMatchShort => switch (workFit) {
    null => null,
    PublicDemoWorkFit.ok => '希望○合う',
    final fit =>
      '希望${fit == PublicDemoWorkFit.mild ? '△' : '✕'}合わない'
          '（満足度 毎月−${-fit.satisfactionDelta}）',
  };

  /// 提案の画面の1行: 条件と、本人の希望との合否.
  String get proposalLine {
    final match = workMatchShort;
    return match == null ? conditionLine : '$conditionLine・$match';
  }

  /// 「日本語N3（求めるN2）」（日本語が母語でない人だけ）.
  String? get japaneseConditionLine {
    final have = japaneseLevel;
    final need = requiredJapaneseLevel;
    if (have == null || need == null) return null;
    return '日本語${PublicDemoForeign.label(have)}'
        '（求める${PublicDemoForeign.label(need)}）';
  }

  /// 日本語が足りないときの、面談の見込みの減点（%）.
  int get japanesePenalty => PublicDemoForeign.penaltyForShort(japaneseShort);

  /// 社員パラメータ（2026-12-16）: 上位会社面談（社長が同席する）と客先面談
  /// （同席できない）の見込み（%）。社交性が低い人は、同席で一部補える.
  final int partnerChance;
  final int clientChance;

  /// 通ったときに「何が効いたか」の候補（効いた順）.
  final List<PublicDemoInterviewKeyFactor> helped;

  /// 落ちたときに「何が響いたか」の候補（響いた順）.
  final List<PublicDemoInterviewKeyFactor> hurt;

  final ProgrammingLanguage language;

  /// 見られる経験（その技術の経験。なければIT経験の半分）.
  final int relevantMonths;
  final bool holdsLanguage;
  final int requiredYears;

  /// 合格見込み（%、5〜95）。画面には数値を出さず、高・中・低で示す.
  final int chance;

  PublicDemoOfferOutlook get outlook => PublicDemoOfferOutlook.of(chance);

  int get shortMonths {
    final short = requiredYears * 12 - relevantMonths;
    return short > 0 ? short : 0;
  }

  /// 上位会社面談・客先面談それぞれの合格率（%）。二つ続けて通る確率が
  /// [chance] になる.
  int get stepRate => (sqrt(partnerChance / 100) * 100).round().clamp(5, 95);

  /// 客先面談の合格率（%）。社長が同席できないぶん、社交性が低いと下がる.
  int get clientStepRate =>
      (sqrt(clientChance / 100) * 100).round().clamp(5, 95);

  /// 結果で開示する「何が効いたか」（1行）.
  String keyFactorLine({required bool passed, String repName = '営業担当'}) {
    final factor = passed
        ? (helped.isEmpty
              ? (shortMonths > 0
                    ? PublicDemoInterviewKeyFactor.passedDespiteGap
                    : holdsLanguage
                    ? PublicDemoInterviewKeyFactor.experienceEnough
                    : PublicDemoInterviewKeyFactor.itExperienceCovered)
              : helped.first)
        : (hurt.isEmpty
              ? (shortMonths > 0
                    ? PublicDemoInterviewKeyFactor.experienceShort
                    : PublicDemoInterviewKeyFactor.otherCandidate)
              : hurt.first);
    return factor.line(
      languageLabel: PublicDemoClientBook.languageLabel(language),
      repName: repName,
      fieldLabel: fieldLabel,
      positionLabel: projectPosition?.short ?? '',
      japaneseNote: _japaneseNoteFor(factor),
    );
  }

  String _japaneseNoteFor(PublicDemoInterviewKeyFactor factor) =>
      switch (factor) {
        PublicDemoInterviewKeyFactor.japaneseShort =>
          '日本語${PublicDemoForeign.label(japaneseLevel ?? 5)}では、'
              '案件が求める${PublicDemoForeign.label(requiredJapaneseLevel ?? 5)}に'
              '届かなかった',
        PublicDemoInterviewKeyFactor.englishGlobal => englishNote,
        _ => '',
      };

  /// 「Java 3年（求める経験4年）」. 盛っていれば盛った後の年数.
  String get conditionLine {
    final have = holdsLanguage
        ? '${PublicDemoClientBook.languageLabel(language)} ${PublicDemoClientBook.yearsLabel(relevantMonths)}'
        : '${PublicDemoClientBook.languageLabel(language)}は未経験';
    final japanese = japaneseConditionLine;
    return '$have（求める経験$requiredYears年）'
        '${japanese == null ? '' : '・$japanese'}';
  }

  /// 面談の前に分かる不安材料（1つ）。見送りの理由（[failureReason]）に
  /// 出るものは、ここで先に出す。なければ null.
  String? get riskLine {
    final risk = switch (hurt.firstOrNull) {
      PublicDemoInterviewKeyFactor.lowSatisfaction => '気持ちが沈んでいる',
      PublicDemoInterviewKeyFactor.attendanceIssue => '遅刻・欠勤が不安',
      PublicDemoInterviewKeyFactor.sociabilityHurt => '受け答えが硬い',
      PublicDemoInterviewKeyFactor.techShort => '経験の割に腕が不足',
      PublicDemoInterviewKeyFactor.declinedBefore => '前の辞退が響く',
      PublicDemoInterviewKeyFactor.positionShort => '格が募集に届かない',
      PublicDemoInterviewKeyFactor.workStyleMismatch => '勤務形態が希望と違う',
      PublicDemoInterviewKeyFactor.fieldStrict => '$fieldLabelが未経験',
      PublicDemoInterviewKeyFactor.japaneseShort => '日本語が不足',
      _ => null,
    };
    if (!holdsLanguage) return risk ?? '技術が未経験';
    if (shortMonths > 0) {
      final short = '経験が${PublicDemoClientBook.yearsLabel(shortMonths)}不足';
      return risk == null ? short : '$short・$risk';
    }
    return risk;
  }

  /// 落ちたときの理由（1行）。何が一番響いたかを言う（経験の差が主因）.
  String get failureReason {
    switch (hurt.firstOrNull) {
      case PublicDemoInterviewKeyFactor.lowSatisfaction:
        return '本人の気持ちが沈んでいて覇気がなく、見送られた';
      case PublicDemoInterviewKeyFactor.attendanceIssue:
        return '最近の遅刻・欠勤が客先に伝わり、見送られた';
      case PublicDemoInterviewKeyFactor.sociabilityHurt:
        return '受け答えが硬く、見送られた';
      case PublicDemoInterviewKeyFactor.techShort:
        return '経験年数ほど腕が伸びておらず、見送られた';
      case PublicDemoInterviewKeyFactor.declinedBefore:
        return '前にオファーを断った件が響き、見送られた';
      case PublicDemoInterviewKeyFactor.positionShort:
        return '格が募集の${projectPosition?.short ?? 'ポジション'}に届かず、見送られた';
      case PublicDemoInterviewKeyFactor.workStyleMismatch:
        return '勤務形態が本人の希望と合わず、熱意が伝わらずに見送られた';
      case PublicDemoInterviewKeyFactor.fieldStrict:
        return '$fieldLabelの経験がなく、見られ方が厳しかった';
      case PublicDemoInterviewKeyFactor.japaneseShort:
        return '日本語${PublicDemoForeign.label(japaneseLevel ?? 5)}では、'
            '先方が求める${PublicDemoForeign.label(requiredJapaneseLevel ?? 5)}に'
            '届かず、見送られた';
      default:
        break;
    }
    if (!holdsLanguage) {
      return '${PublicDemoClientBook.languageLabel(language)}の経験がなく、見送られた';
    }
    if (shortMonths > 0) {
      return '${PublicDemoClientBook.languageLabel(language)}の経験が'
          '${PublicDemoClientBook.yearsLabel(shortMonths)}足りなかった';
    }
    return '経験は足りていたが、他社の候補者に決まった';
  }
}

/// 取引先の帳簿: どの会社と、どの関係にあるか（セーブに残す）.
///
/// 案件そのものは保存しない。id `project-<月>-<取引先番号><種類>` から
/// いつでも同じ案件を作り直せる（[PublicDemoClientBook.offerFor]）.
class PublicDemoClientBook {
  const PublicDemoClientBook({
    this.trust = const {firstClientId: PublicDemoClientTrust.firstDeal},
    this.clientTypes = const {},
    this.prospect,
    this.orderedEngineerIds = const [],
    this.failedProjects = const {},
    this.lastFailMonth = const {},
    this.idleMonths = const {},
    this.trainingLanguages = const {},
    this.appliedMonths = const {},
    this.paddedSkillSheets = const {},
    this.loweredRates = const {},
    this.negotiatedRates = const {},
    this.failedNegotiations = const {},
    this.declinedMonths = const {},
    this.trustPoints = const {},
    this.omenMonths = const {},
    this.bankruptMonths = const {},
  });

  static const PublicDemoClientBook initial = PublicDemoClientBook();

  /// 最初の取引先（4月から付き合いのある1社）.
  static const String firstClientId = 'client-axis-soft';

  /// 最初に案件を出せる社員（佐藤健）.
  static const String firstEngineerId = 'eng-01';

  /// 新規開拓が終わるまでの進み.
  static const int prospectGoal = 4;

  /// 研修で埋まる経験（月）.
  static const int trainingExperienceMonths = 12;

  /// 研修で上がる満足度.
  static const int trainingSatisfaction = 3;

  /// 取引先の得意分野（2026-12-20）: その会社が出す案件の分野. 同じ会社に
  /// 通い続けると、その分野の経験が積み上がって面談に効く（新規開拓で開く
  /// 会社を選ぶことが、育てたい分野を選ぶことにもなる）.
  static Industry specialtyFieldFor(String clientId) => switch (clientId) {
    // 最初の取引先と入り口の会社は、経験がなくても厳しくない分野にする.
    // 金融・官公庁（経験がないと少し厳しい）は、高単価の会社と直契約だけ.
    'client-axis-soft' => Industry.manufacturing,
    'client-future-web' => Industry.finance,
    'client-nova-infra' => Industry.telecom,
    'client-bright-solutions' => Industry.ecommerce,
    directClientId => Industry.publicSector,
    _ => PublicDemoCompanyCatalog.byId(clientId)?.field ?? Industry.other,
  };

  /// 取引先の順番（id の十の位）.
  static const List<String> clientOrder = [
    'client-axis-soft',
    'client-future-web',
    'client-nova-infra',
    'client-bright-solutions',
    // 具体的な会社の開拓（2026-12-20）: 追加分は末尾（古い案件 id を変えない）.
    'client-orbit-retail',
    'client-crest-bank',
    'client-delta-logistics',
    'client-maple-health',
  ];

  /// 製品版 調整1: 直契約の相手（帳簿の取引先には入らない）.
  static const String directClientId = 'client-direct-prime';

  /// 直契約の案件 id の下2桁（取引先の十の位は使わない9）.
  static const int directSlot = 98;

  static const Map<String, (ProgrammingLanguage, ProgrammingLanguage)>
  clientLanguages = {
    directClientId: (ProgrammingLanguage.java, ProgrammingLanguage.typescript),
    'client-axis-soft': (
      ProgrammingLanguage.java,
      ProgrammingLanguage.javascript,
    ),
    'client-future-web': (
      ProgrammingLanguage.javascript,
      ProgrammingLanguage.typescript,
    ),
    'client-nova-infra': (ProgrammingLanguage.python, ProgrammingLanguage.java),
    'client-bright-solutions': (
      ProgrammingLanguage.php,
      ProgrammingLanguage.java,
    ),
  };

  final Map<String, PublicDemoClientTrust> trust;

  /// 信頼度の数値（0〜100。2026-12-20）. 段階（[trust]）の範囲に収まり、
  /// 段階に入った直後の値（[PublicDemoClientTrust.basePoints]）のときは
  /// 持たない（古いセーブは空のまま、二重管理にならない）。BP協力会社
  /// （`partner:` で始まる id）は段階を持たず、数値だけを持つ.
  final Map<String, int> trustPoints;

  /// 取引先の倒産: 取引先 → 兆し（支払いの遅れ）が始まった締めの月.
  /// この翌月から、その取引先は新しい案件を出さない.
  final Map<String, int> omenMonths;

  /// 取引先の倒産: 取引先 → 倒産した締めの月.
  final Map<String, int> bankruptMonths;

  /// [month] に [clientId] の案件が出るか（兆し・倒産のあとは出ない）.
  bool offersIn(String clientId, int month) {
    final since = omenMonths[clientId];
    return since == null || month <= since;
  }

  /// 新規開拓で加わった取引先 → 選んだタイプ.
  final Map<String, PublicDemoProspectType> clientTypes;
  final PublicDemoProspect? prospect;

  /// 一度でも参画（受注）した社員.
  final List<String> orderedEngineerIds;

  /// 今月落ちた案件（id → 月）。同じ月にはもう出せない.
  final Map<String, int> failedProjects;

  /// 社員 → 最後に面談で落ちた月（研修が開く）.
  final Map<String, int> lastFailMonth;

  /// 社員 → 続けて待機した月数（研修が開く）.
  final Map<String, int> idleMonths;

  /// 今月の研修で経験を埋める技術（社員 → 言語名）.
  final Map<String, String> trainingLanguages;

  /// 応募者 → 応募した月（面接しなければ翌月末で他社に決まる）.
  final Map<String, int> appliedMonths;

  /// 応募者が他社に決まった月の通知1行（2026-12-22 再テストプレイ: 流れた
  /// 月に知らせ、求人の判断ができるようにする）. 営業職の応募者は [sales].
  static String lostToOtherLine(String name, {bool sales = false}) =>
      '${sales ? '営業の' : ''}$name$lostToOtherSuffix';

  static const String lostToOtherSuffix = 'さんは他社に決まりました';

  /// [text]（出来事の文）が、応募者が他社に決まった通知か.
  static bool isLostToOtherLine(String text) =>
      text.endsWith(lostToOtherSuffix);

  /// 面接を受けて返事を保留した応募者が、他社に決まる月数（応募から数える.
  /// 応募の月末を0として2か月目の月末. Owner決定 2026-12-21）.
  static const int heldApplicantMonths = 2;

  /// スキルシートの「盛り」（2026-12-17）: 経験を1年盛って出した社員 →
  /// その案件. 提案中から参画中まで残り、契約が終わるか、盛らずに出し直すと
  /// 消える.
  final Map<String, String> paddedSkillSheets;

  /// [engineerId] が [projectId] に盛ったスキルシートで出ているか.
  bool isPadded(String engineerId, String projectId) =>
      paddedSkillSheets[engineerId] == projectId;

  /// 面談ミニゲーム（2026-12-17）: 期待値を下げすぎた社員 → その案件.
  /// 受注すると単価が1段（5万円）下がる。契約が終わるか、見送られると消える.
  final Map<String, String> loweredRates;

  /// [engineerId] が [projectId] で期待値を下げすぎたか.
  bool isRateLowered(String engineerId, String projectId) =>
      loweredRates[engineerId] == projectId;

  /// 単価交渉（2026-12-18）: 面談合格の直後に単価交渉が通った社員 → その案件.
  /// 受注すると単価が+5万円（単価帯の上限+5万円まで）。契約が終わるか、
  /// 出し直すと消える.
  final Map<String, String> negotiatedRates;

  /// 単価交渉（2026-12-18）: 面談合格の直後に単価交渉が通らなかった社員 →
  /// その案件. 契約が始まるとき、客先との関係が少し低い.
  final Map<String, String> failedNegotiations;

  /// 合格オファーの断り（Owner決定 2026-12-19）: 取引先 → 断った月（直近
  /// [declineWindow] か月ぶんだけ残す）。次の面談が少し厳しくなり、短期間に
  /// 2回断ると信頼度が1段階下がる.
  final Map<String, List<int>> declinedMonths;

  /// 断りが響く（次の面談の合格率が下がる／2回目で信頼度が下がる）月数の目安.
  static const int declineWindow = 3;

  /// 直近の断り1回につき、その取引先の面談の合格率が下がる分（%）.
  static const int declineStrainPoints = 3;

  /// [clientId] の面談に響く、直近の断りの数.
  int recentDeclines(String clientId, int month) =>
      (declinedMonths[clientId] ?? const <int>[])
          .where((m) => month - m >= 0 && month - m <= declineWindow)
          .length;

  /// [clientId] の面談の合格率の下げ幅（%）.
  int declineStrain(String clientId, int month) =>
      recentDeclines(clientId, month) * declineStrainPoints;

  /// [clientId] の合格オファーを [month] に断った.
  /// 直近 [declineWindow] か月以内にも断っていたら、信頼度が1段階下がる
  /// （底の初取引はそのまま）。下げたら断りの記録は空にする.
  PublicDemoClientBook withDecline(String clientId, int month) {
    if (clientId == directClientId) return this;
    final recent = (declinedMonths[clientId] ?? const <int>[])
        .where((m) => month - m >= 0 && month - m <= declineWindow)
        .toList();
    if (recent.isEmpty) {
      return copyWith(
        declinedMonths: {
          ...declinedMonths,
          clientId: [month],
        },
      );
    }
    // まだ取引のない客先（信頼度の記録がない）は初取引のまま、これ以上は下がらない.
    final level = trust[clientId] ?? PublicDemoClientTrust.firstDeal;
    final lowered = level.index == 0
        ? level
        : PublicDemoClientTrust.values[level.index - 1];
    final next = {...declinedMonths}..remove(clientId);
    return copyWith(
      trust: trust.containsKey(clientId)
          ? {...trust, clientId: lowered}
          : trust,
      declinedMonths: next,
    );
  }

  /// [engineerId] が [projectId] で面談直後の単価交渉をもう済ませたか.
  bool hasNegotiated(String engineerId, String projectId) =>
      negotiatedRates[engineerId] == projectId ||
      failedNegotiations[engineerId] == projectId;

  bool isRateNegotiated(String engineerId, String projectId) =>
      negotiatedRates[engineerId] == projectId;

  bool isNegotiationFailed(String engineerId, String projectId) =>
      failedNegotiations[engineerId] == projectId;

  /// [engineerId] の面談直後の交渉の結果を残す（[projectId] が null なら
  /// 消す）.
  PublicDemoClientBook withNegotiation(
    String engineerId,
    String? projectId, {
    bool won = false,
  }) {
    if (projectId == null &&
        !negotiatedRates.containsKey(engineerId) &&
        !failedNegotiations.containsKey(engineerId)) {
      return this;
    }
    final wonNext = {...negotiatedRates}..remove(engineerId);
    final lostNext = {...failedNegotiations}..remove(engineerId);
    if (projectId != null) (won ? wonNext : lostNext)[engineerId] = projectId;
    return copyWith(negotiatedRates: wonNext, failedNegotiations: lostNext);
  }

  /// [engineerId] の「期待値を下げすぎた」印を付ける（null なら外す）.
  PublicDemoClientBook withLoweredRate(String engineerId, String? projectId) {
    if (projectId == null && !loweredRates.containsKey(engineerId)) {
      return this;
    }
    final next = {...loweredRates}..remove(engineerId);
    if (projectId != null) next[engineerId] = projectId;
    return copyWith(loweredRates: next);
  }

  /// [engineerId] の盛りの印を付ける（[projectId] が null なら外す）.
  PublicDemoClientBook withPadding(String engineerId, String? projectId) {
    final next = {...paddedSkillSheets}..remove(engineerId);
    if (projectId != null) next[engineerId] = projectId;
    return copyWith(paddedSkillSheets: next);
  }

  /// 応募した月（記録がなければ id `recruitment-<月>-…` から読む）.
  int? appliedMonthOf(String applicantId) {
    final recorded = appliedMonths[applicantId];
    if (recorded != null) return recorded;
    final parts = applicantId.split('-');
    if (parts.length >= 2 && parts[0] == 'recruitment') {
      return int.tryParse(parts[1]);
    }
    return null;
  }

  bool get isInitial =>
      trust.length == 1 &&
      trust[firstClientId] == PublicDemoClientTrust.firstDeal &&
      clientTypes.isEmpty &&
      prospect == null &&
      orderedEngineerIds.isEmpty &&
      failedProjects.isEmpty &&
      lastFailMonth.isEmpty &&
      idleMonths.isEmpty &&
      trainingLanguages.isEmpty &&
      appliedMonths.isEmpty &&
      paddedSkillSheets.isEmpty &&
      loweredRates.isEmpty &&
      negotiatedRates.isEmpty &&
      failedNegotiations.isEmpty &&
      declinedMonths.isEmpty &&
      trustPoints.isEmpty &&
      omenMonths.isEmpty &&
      bankruptMonths.isEmpty;

  bool hasOrdered(String engineerId) => orderedEngineerIds.contains(engineerId);

  PublicDemoClientTrust? trustOf(String clientId) => trust[clientId];

  /// BP協力会社の、取引前の信頼度（ふつう）.
  static const int partnerStartPoints = 20;

  /// 信頼度の数値（0〜100）. まだ取引のない上位会社は 0.
  int pointsOf(String clientId) {
    if (PublicDemoCompanyCatalog.isPartnerId(clientId)) {
      return (trustPoints[clientId] ?? partnerStartPoints).clamp(0, 100);
    }
    final level = trust[clientId];
    if (level == null) return 0;
    return (trustPoints[clientId] ?? level.basePoints).clamp(
      level.minPoints,
      level.maxPoints,
    );
  }

  /// 信頼度による合格見込みへの上乗せ（20で0、40で+3、70で+8、100で+13）.
  static int chanceBonusForPoints(int points) =>
      ((points - 20) * 8 / 50).round();

  /// 信頼度を [points] にする（段階の範囲に収める。基準値なら持たない）.
  PublicDemoClientBook withPoints(String clientId, int points) {
    final next = {...trustPoints};
    if (PublicDemoCompanyCatalog.isPartnerId(clientId)) {
      final value = points.clamp(0, 100);
      if (value == partnerStartPoints) {
        next.remove(clientId);
      } else {
        next[clientId] = value;
      }
      return copyWith(trustPoints: next);
    }
    final level = trust[clientId];
    if (level == null) return this;
    final value = points.clamp(level.minPoints, level.maxPoints);
    if (value == level.basePoints) {
      next.remove(clientId);
    } else {
      next[clientId] = value;
    }
    return copyWith(trustPoints: next);
  }

  PublicDemoClientBook withPointsAdded(String clientId, int delta) =>
      withPoints(clientId, pointsOf(clientId) + delta);

  /// 次に何が開くか（画面の1行）.
  String nextUnlockLine(String clientId) {
    final points = pointsOf(clientId);
    if (PublicDemoCompanyCatalog.isPartnerId(clientId)) {
      if (points >= 80) return 'いちばんよい人材を、安い取り分で出してくれる';
      if (points >= 50) return '信頼度80で、経験の長い人を安く出してくれる';
      return '信頼度50で、経験のある人を紹介してくれる';
    }
    final level = trust[clientId];
    if (level == null) return 'まだ取引がない';
    return switch (level) {
      PublicDemoClientTrust.firstDeal => '信頼度40で「顔なじみ」: 案件が1件増える（あと${40 - points}点）',
      PublicDemoClientTrust.familiar => '信頼度70で「信頼」: 高単価の案件が開く（あと${70 - points}点）',
      PublicDemoClientTrust.trusted =>
        points >= leadPoints
            ? 'リードを任される案件も出る'
            : '信頼度$leadPointsで、リードを任される案件が開く（あと${leadPoints - points}点）',
    };
  }

  /// リードを任される案件が開く信頼度.
  static const int leadPoints = 90;

  List<String> get clientIds => [
    for (final id in clientOrder)
      if (trust.containsKey(id)) id,
  ];

  /// まだ取引のない取引先が残っているか.
  bool get hasUnmetClient => clientOrder.any((id) => !trust.containsKey(id));

  /// [type] を選んだときに開拓される取引先.
  String? clientForProspect(PublicDemoProspectType type) {
    if (!trust.containsKey(type.preferredClientId)) {
      return type.preferredClientId;
    }
    return clientOrder.where((id) => !trust.containsKey(id)).firstOrNull;
  }

  PublicDemoClientBook copyWith({
    Map<String, PublicDemoClientTrust>? trust,
    Map<String, PublicDemoProspectType>? clientTypes,
    PublicDemoProspect? prospect,
    bool clearProspect = false,
    List<String>? orderedEngineerIds,
    Map<String, int>? failedProjects,
    Map<String, int>? lastFailMonth,
    Map<String, int>? idleMonths,
    Map<String, String>? trainingLanguages,
    Map<String, int>? appliedMonths,
    Map<String, String>? paddedSkillSheets,
    Map<String, String>? loweredRates,
    Map<String, String>? negotiatedRates,
    Map<String, String>? failedNegotiations,
    Map<String, List<int>>? declinedMonths,
    Map<String, int>? trustPoints,
    Map<String, int>? omenMonths,
    Map<String, int>? bankruptMonths,
  }) => PublicDemoClientBook(
    omenMonths: Map.unmodifiable(omenMonths ?? this.omenMonths),
    bankruptMonths: Map.unmodifiable(bankruptMonths ?? this.bankruptMonths),
    trust: Map.unmodifiable(trust ?? this.trust),
    clientTypes: Map.unmodifiable(clientTypes ?? this.clientTypes),
    prospect: clearProspect ? null : (prospect ?? this.prospect),
    orderedEngineerIds: List.unmodifiable(
      orderedEngineerIds ?? this.orderedEngineerIds,
    ),
    failedProjects: Map.unmodifiable(failedProjects ?? this.failedProjects),
    lastFailMonth: Map.unmodifiable(lastFailMonth ?? this.lastFailMonth),
    idleMonths: Map.unmodifiable(idleMonths ?? this.idleMonths),
    trainingLanguages: Map.unmodifiable(
      trainingLanguages ?? this.trainingLanguages,
    ),
    appliedMonths: Map.unmodifiable(appliedMonths ?? this.appliedMonths),
    paddedSkillSheets: Map.unmodifiable(
      paddedSkillSheets ?? this.paddedSkillSheets,
    ),
    loweredRates: Map.unmodifiable(loweredRates ?? this.loweredRates),
    negotiatedRates: Map.unmodifiable(negotiatedRates ?? this.negotiatedRates),
    failedNegotiations: Map.unmodifiable(
      failedNegotiations ?? this.failedNegotiations,
    ),
    declinedMonths: Map.unmodifiable(declinedMonths ?? this.declinedMonths),
    trustPoints: Map.unmodifiable(trustPoints ?? this.trustPoints),
  );

  /// 参画（受注）: その取引先は顔なじみになる（信頼ならそのまま）.
  PublicDemoClientBook withOrder({
    required String engineerId,
    required String clientId,
  }) {
    // 直契約の相手は帳簿の取引先ではない（関係は持たない）.
    if (clientId == directClientId) {
      return orderedEngineerIds.contains(engineerId)
          ? this
          : copyWith(orderedEngineerIds: [...orderedEngineerIds, engineerId]);
    }
    final current = trust[clientId];
    final promoted =
        current == null || current == PublicDemoClientTrust.firstDeal;
    final ordered = copyWith(
      trust: {
        ...trust,
        clientId: promoted ? PublicDemoClientTrust.familiar : current,
      },
      orderedEngineerIds: orderedEngineerIds.contains(engineerId)
          ? orderedEngineerIds
          : [...orderedEngineerIds, engineerId],
    );
    // 参画で数値も上がる（顔なじみの入り口は40、その後は1件ごとに+4）.
    return promoted
        ? ordered.withPoints(
            clientId,
            PublicDemoClientTrust.familiar.basePoints,
          )
        : ordered.withPointsAdded(clientId, 4);
  }

  /// 契約更新: その取引先は信頼になる.
  PublicDemoClientBook withRenewal(String clientId) {
    if (!trust.containsKey(clientId)) return this;
    final already = trust[clientId] == PublicDemoClientTrust.trusted;
    final renewed = copyWith(
      trust: {...trust, clientId: PublicDemoClientTrust.trusted},
    );
    // 更新で信頼（70）。すでに信頼なら、更新のたびに+8（上限100）.
    return already
        ? renewed.withPointsAdded(clientId, 8)
        : renewed.withPoints(
            clientId,
            PublicDemoClientTrust.trusted.basePoints,
          );
  }

  PublicDemoClientBook withFailure({
    required String engineerId,
    required String projectId,
    required int month,
  }) => copyWith(
    failedProjects: {...failedProjects, projectId: month},
    lastFailMonth: {...lastFailMonth, engineerId: month},
  );

  /// 月末: 開拓を進め、待機の月数を数え、その月だけの記録を消す.
  ({PublicDemoClientBook book, String? newClientId}) closeMonth({
    required int closedMonth,
    required Iterable<String> idleEngineerIds,
    required Iterable<String> busyEngineerIds,
    required int salesDevelopmentBonus,
  }) {
    final idle = <String, int>{...idleMonths};
    for (final id in busyEngineerIds) {
      idle.remove(id);
    }
    for (final id in idleEngineerIds) {
      idle[id] = (idle[id] ?? 0) + 1;
    }
    var next = copyWith(
      failedProjects: const {},
      idleMonths: idle,
      trainingLanguages: const {},
    );
    String? added;
    final current = prospect;
    if (current != null && current.startedMonth <= closedMonth) {
      final progress = current.progress + 1 + salesDevelopmentBonus;
      if (progress >= prospectGoal) {
        added = current.clientId;
        if (PublicDemoCompanyCatalog.isPartnerId(current.clientId)) {
          // BP協力会社: 取引先の帳簿には入らず、信頼度だけが上がる.
          next = next
              .copyWith(clearProspect: true)
              .withPointsAdded(
                current.clientId,
                partnerProspectGain + 4 * salesDevelopmentBonus,
              );
        } else {
          next = next
              .copyWith(
                trust: {
                  ...trust,
                  current.clientId: PublicDemoClientTrust.firstDeal,
                },
                clientTypes: {...clientTypes, current.clientId: current.type},
                clearProspect: true,
              )
              // 営業の力が高いほど、取引の入り口の信頼度が高い（20〜32）.
              .withPoints(
                current.clientId,
                PublicDemoClientTrust.firstDeal.basePoints +
                    4 * salesDevelopmentBonus.clamp(0, 3),
              );
        }
      } else {
        next = next.copyWith(prospect: current.withProgress(progress));
      }
    }
    return (book: next, newClientId: added);
  }

  // -------------------------------------------------------------------------
  // 案件（今月の一覧と、id からの作り直し）
  // -------------------------------------------------------------------------

  /// [clientId] が今の関係で出す案件の種類.
  List<PublicDemoOfferKind> kindsFor(String clientId) {
    final level = trust[clientId];
    if (level == null) return const [];
    final type = clientTypes[clientId];
    return [
      if (clientId == firstClientId) ...[
        PublicDemoOfferKind.firstStrict,
        PublicDemoOfferKind.firstEasy,
      ] else if (type != null)
        type.offerKind
      else
        PublicDemoOfferKind.prospectEasy,
      if (level != PublicDemoClientTrust.firstDeal)
        PublicDemoOfferKind.familiarExtra,
      if (level == PublicDemoClientTrust.trusted)
        PublicDemoOfferKind.trustedPremium,
      // 信頼度90以上: リードを任される案件が加わる（2026-12-20）.
      if (level == PublicDemoClientTrust.trusted &&
          pointsOf(clientId) >= leadPoints)
        PublicDemoOfferKind.trustedLead,
    ];
  }

  /// BP協力会社の開拓が終わったときに上がる信頼度.
  static const int partnerProspectGain = 30;

  /// 今の帳簿で [month] に出ている案件の id.
  ///
  /// 業界ニュース（2026-12-20）: [runSeed] を渡すと、その月のニュースで取引先
  /// ごとの案件が1件増える／減る（[log] の対応済みの悪いニュースは外す）.
  List<String> projectIdsFor(
    int month, {
    int? runSeed,
    PublicDemoNewsLog log = PublicDemoNewsLog.empty,
  }) => [
    for (final clientId in clientIds)
      if (offersIn(clientId, month))
        for (final kind in kindsWithNews(clientId, month, runSeed, log))
          idFor(month, clientId, kind),
  ];

  /// [kindsFor] に、[month] の業界ニュースの案件数の増減を重ねたもの.
  ///
  /// 減るときは一番通りにくい案件を外す（一番通りやすい案件は残すので、
  /// 案件が全部なくなって行き詰まることはない）。増えるときは、まだない
  /// 易しめの案件（画面まわりの改修・テストと運用）を足す.
  List<PublicDemoOfferKind> kindsWithNews(
    String clientId,
    int month,
    int? runSeed,
    PublicDemoNewsLog log,
  ) {
    final kinds = kindsFor(clientId);
    if (runSeed == null || kinds.isEmpty) return kinds;
    final delta = PublicDemoIndustryNews.offerDeltaFor(
      runSeed: runSeed,
      month: month,
      field: specialtyFieldFor(clientId),
      log: log,
    );
    if (delta < 0 && kinds.length > 1) {
      final easiest = kinds.reduce(
        (a, b) => b.baseChance > a.baseChance ? b : a,
      );
      final hardest = kinds
          .where((k) => k != easiest)
          .reduce((a, b) => b.baseChance < a.baseChance ? b : a);
      return [
        for (final k in kinds)
          if (k != hardest) k,
      ];
    }
    if (delta > 0) {
      final extra = [
        PublicDemoOfferKind.familiarExtra,
        PublicDemoOfferKind.prospectEasy,
      ].where((k) => !kinds.contains(k)).firstOrNull;
      if (extra != null) return [...kinds, extra];
    }
    return kinds;
  }

  static String idFor(int month, String clientId, PublicDemoOfferKind kind) =>
      kind == PublicDemoOfferKind.directPrime
      ? 'project-$month-$directSlot'
      : 'project-$month-${(clientOrder.indexOf(clientId) + 1) * 10 + kind.code}';

  /// `project-<月>-<十の位=取引先><一の位=種類>` を読む（帳簿の案件でなければ null）.
  static ({int month, String clientId, PublicDemoOfferKind kind})? parseId(
    String projectId,
  ) {
    final parts = projectId.split('-');
    if (parts.length != 3 || parts[0] != 'project') return null;
    final month = int.tryParse(parts[1]);
    final slot = int.tryParse(parts[2]);
    if (month == null || slot == null || slot < 11 || slot > 99) return null;
    if (slot == directSlot) {
      return (
        month: month,
        clientId: directClientId,
        kind: PublicDemoOfferKind.directPrime,
      );
    }
    final clientIndex = slot ~/ 10 - 1;
    final kind = PublicDemoOfferKind.fromCode(slot % 10);
    if (clientIndex < 0 || clientIndex >= clientOrder.length || kind == null) {
      return null;
    }
    return (month: month, clientId: clientOrder[clientIndex], kind: kind);
  }

  static bool isBookProjectId(String projectId) => parseId(projectId) != null;

  /// 案件の募集ポジション: 帳簿の案件は種類のポジション、それ以外は単価から.
  static PublicDemoPosition positionFor(String? projectId, int rate) =>
      (projectId == null ? null : parseId(projectId)?.kind.position) ??
      PublicDemoPosition.forRate(rate);

  static ProgrammingLanguage languageFor(
    String clientId,
    PublicDemoOfferKind kind,
  ) {
    final pair =
        clientLanguages[clientId] ??
        PublicDemoCompanyCatalog.byId(clientId)?.languages ??
        (ProgrammingLanguage.java, ProgrammingLanguage.javascript);
    return kind.usesSecondaryLanguage ? pair.$2 : pair.$1;
  }

  /// 単価は (runSeed, 月, 取引先, 種類) で決まる（1万円単位）.
  static int rateFor({
    required int runSeed,
    required int month,
    required String clientId,
    required PublicDemoOfferKind kind,
    bool withNews = true,
  }) {
    // 同じ取引先の同じ種類の案件は、月が変わっても同じ案件（テストプレイ
    // 2026-12-24 夜: 理由なく月ごとに単価が動いた）。元の単価は月で引き直さず、
    // 動くのは理由を出せる業界ニュースの分だけ.
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: 0,
      namespace: PublicDemoRngNamespace.clientBook,
      identifier: 'rate:$clientId:${kind.name}',
    );
    final steps = (kind.maxRate - kind.minRate) ~/ 10000;
    final base = kind.minRate + random.nextInt(steps + 1) * 10000;
    // 会社ごとの単価傾向（2026-12-20）: 会社のカタログの%を、ポジションの帯の
    // 中で掛ける（最初の4社は0%で、これまでの単価のまま）.
    final percent = PublicDemoCompanyCatalog.byId(clientId)?.ratePercent ?? 0;
    // 業界ニュース（2026-12-20）: 月・分野の市況で、新しく出る案件の単価が動く
    // （ニュースがない月は0%で、これまでの単価のまま）.
    final newsPercent = !withNews
        ? 0
        : PublicDemoIndustryNews.ratePercentFor(
            runSeed: runSeed,
            month: month,
            field: specialtyFieldFor(clientId),
          );
    // 市場の常駐化（2026-12-24）: 完全常駐は+5万、フルリモートは−5万。常駐
    // 案件増加のニュースの月は、完全常駐がさらに上がる。どれも帯の中で動かす.
    final style = PublicDemoWorkStyle.draw(
      runSeed: runSeed,
      projectId: idFor(month, clientId, kind),
    );
    final onsitePercent = withNews && style == PublicDemoWorkStyle.onsite
        ? PublicDemoIndustryNews.onsiteRatePercentFor(
            runSeed: runSeed,
            month: month,
          )
        : 0;
    if (percent == 0 &&
        newsPercent == 0 &&
        onsitePercent == 0 &&
        style.rateAdjustment == 0) {
      return base;
    }
    final shifted =
        PublicDemoIndustryNews.adjustRate(
          PublicDemoIndustryNews.adjustRate(base, percent),
          newsPercent + onsitePercent,
        ) +
        style.rateAdjustment;
    final position = kind.position;
    return shifted.clamp(position.minRate, position.maxRate);
  }

  /// 求める経験（年）に近い案件ランク（旧画面の表示用）.
  static ProjectRank rankFor(PublicDemoOfferKind kind) =>
      switch (kind.requiredYears) {
        <= 1 => ProjectRank.entry,
        2 => ProjectRank.junior,
        _ => ProjectRank.middle,
      };

  /// [kind] の求める経験に対する [runtime] の見込み.
  static PublicDemoOfferFit fitFor({
    required PublicDemoEngineerRuntime runtime,
    required int humanity,
    required String clientId,
    required PublicDemoOfferKind kind,
    required PublicDemoClientTrust trust,
    int? trustPoints,
    int salesRepBonus = 0,
    int officeUpperBandBonus = 0,
    int certTrustBonus = 0,
    int certUpperBandBonus = 0,
    int newsChanceBonus = 0,
    PublicDemoInterviewTraitInput? traits,
    bool padded = false,
    int declineStrain = 0,
    int contactBonus = 0,
    PublicDemoPosition? projectPosition,
    PublicDemoPosition? engineerPosition,
    Industry? industry,
    int industryMonths = 0,
    int? requiredJapaneseLevel,
    bool globalProject = false,
    PublicDemoWorkStyle? workStyle,
    PublicDemoWorkPreference? workPreference,
  }) {
    final language = languageFor(clientId, kind);
    final skill = runtime.languageSkills[language];
    final actuallyHolds = skill != null && skill.actualExperienceMonths > 0;
    // スキルシートの「盛り」（2026-12-17）: 見せる経験を1年足す.
    final holds = actuallyHolds || padded;
    // スキルシートに書く経験（画面に出す年数・理由文の元）: その技術の実際の
    // 経験 + 盛った分。その技術が未経験なら 0 から数える（2026-12-25: IT経験の
    // 一部を足した「PHP 3年3か月」のような、元の年数と合わない表示をしない）.
    final relevant =
        (actuallyHolds ? skill.actualExperienceMonths : 0) +
        (padded ? PublicDemoSkillSheetPadding.paddedMonths : 0);
    // 見込みの計算が見る経験: 未経験の技術は、IT経験の一部を見られる（従来どおり）.
    final judged =
        (actuallyHolds
            ? skill.actualExperienceMonths
            : runtime.totalItExperienceMonths ~/ 3) +
        (padded ? PublicDemoSkillSheetPadding.paddedMonths : 0);
    // 社員パラメータ（2026-12-16）: 案件の種類の技術力で、見られる経験が
    // 動く（表示する経験年数と不足はスキルシートの [relevant] のまま）.
    final shift = traits == null
        ? 0
        : PublicDemoInterviewFactors.techShiftMonths(traits.tech);
    final years = max(0, judged + shift) / 12;
    final gap = kind.requiredYears - years;
    var chance = kind.baseChance.toDouble();
    if (gap > 0) {
      chance -= 16 * gap;
    } else {
      chance += 4 * min(-gap, 2);
    }
    // 信頼度の数値で連続的に（2026-12-20）. 会社ごとの厳しさも加わる.
    chance += trustPoints == null
        ? trust.chanceBonus
        : chanceBonusForPoints(trustPoints);
    chance += PublicDemoCompanyCatalog.byId(clientId)?.strictness ?? 0;
    chance += salesRepBonus;
    // 客先担当者（2026-12-20）: 関係が深い担当者は優先して紹介してくれる.
    chance += contactBonus;
    // 合格オファーを断った取引先は、しばらく面談が少し厳しい（2026-12-19）.
    chance -= declineStrain;
    // オフィス4段階: 広いオフィスほど客先の信頼が上がり、上位帯に入りやすい.
    if (kind.isUpperBand) chance += officeUpperBandBonus;
    // Pマーク／ISMS（2026-12-20）: 取得していると客先の信頼が厚く、上位の帯は
    // さらに通りやすい.
    final certBonus =
        certTrustBonus + (kind.isUpperBand ? certUpperBandBonus : 0);
    chance += certBonus;
    // 業界ニュース（2026-12-20）: 分野の需要で、客先の面談の通りやすさが動く.
    chance += newsChanceBonus;
    final helped = <(PublicDemoInterviewKeyFactor, double)>[];
    final hurt = <(PublicDemoInterviewKeyFactor, double)>[];
    // スキルシートに書いた経験（技術力で動かす前）が条件に届いているか.
    final shownEnough = relevant >= kind.requiredYears * 12;
    if (gap <= 0) {
      helped.add((
        shownEnough
            ? PublicDemoInterviewKeyFactor.experienceEnough
            : !actuallyHolds
            ? PublicDemoInterviewKeyFactor.itExperienceCovered
            : PublicDemoInterviewKeyFactor.techCovered,
        6,
      ));
    } else {
      hurt.add((
        !holds
            ? PublicDemoInterviewKeyFactor.noLanguage
            : shownEnough
            ? PublicDemoInterviewKeyFactor.techShort
            : PublicDemoInterviewKeyFactor.experienceShort,
        16 * gap,
      ));
    }
    if (declineStrain > 0) {
      hurt.add((
        PublicDemoInterviewKeyFactor.declinedBefore,
        declineStrain.toDouble(),
      ));
    }
    if (certBonus > 0) {
      helped.add((
        PublicDemoInterviewKeyFactor.certification,
        certBonus.toDouble(),
      ));
    }
    if (salesRepBonus > 0) {
      helped.add((
        PublicDemoInterviewKeyFactor.salesRepNegotiation,
        salesRepBonus.toDouble(),
      ));
    }
    // 格（2026-12-20）: 募集ポジションより格が低いと面談で不利. 格が上でも有利には
    // しない（持て余しは満足度で表す）.
    if (projectPosition != null && engineerPosition != null) {
      final below = projectPosition.rank - engineerPosition.rank;
      if (below > 0) {
        final penalty = PublicDemoPositionRules.shortPenaltyPerRank * below;
        chance -= penalty;
        hurt.add((PublicDemoInterviewKeyFactor.positionShort, penalty + 0.0));
      }
    }
    // 分野（2026-12-20）: 同じ分野の経験は有利（上限あり）。違う分野でも不利には
    // しない。官公庁・金融は、経験がないと少し厳しい.
    if (industry != null) {
      final bonus = PublicDemoField.bonusFor(industryMonths);
      if (bonus > 0) {
        chance += bonus;
        helped.add((PublicDemoInterviewKeyFactor.fieldExperience, bonus + 0.0));
      } else if (PublicDemoField.strict.contains(industry)) {
        chance -= PublicDemoField.strictPenalty;
        hurt.add((
          PublicDemoInterviewKeyFactor.fieldStrict,
          PublicDemoField.strictPenalty + 0.0,
        ));
      }
    }
    // 外国籍の仕組み（2026-12-20）: 日本語が案件の求める水準に届かないと面談で
    // 不利（日本語が母語の人は届くので関係ない）。英語が使える人は、外資系・
    // グローバル案件で有利（国籍は関係ない）。英語で話せる人は、グローバル
    // 案件の日本語の水準が1段階下がる.
    final english = runtime.language?.englishLevel;
    var englishNote = '';
    if (globalProject) {
      final bonus = PublicDemoForeign.englishBonus(english);
      if (bonus > 0) {
        chance += bonus;
        englishNote = '英語Lv.$englishで話せて、外資・グローバル案件で評価された';
        helped.add((PublicDemoInterviewKeyFactor.englishGlobal, bonus + 0.0));
      }
    }
    // 市場の常駐化（2026-12-24）: 希望と合わない勤務形態は、本人の気が進まず
    // 面談が少し不利になる.
    if (workStyle != null && workPreference != null) {
      final penalty = workPreference.fitFor(workStyle).interviewPenalty;
      if (penalty > 0) {
        chance -= penalty;
        hurt.add((
          PublicDemoInterviewKeyFactor.workStyleMismatch,
          penalty.toDouble(),
        ));
      }
    }
    final ownJapanese = runtime.language?.japaneseLevel;
    var japaneseShort = 0;
    if (ownJapanese != null &&
        requiredJapaneseLevel != null &&
        ownJapanese < 5) {
      final need =
          requiredJapaneseLevel -
          (globalProject && PublicDemoForeign.englishCoversJapanese(english)
              ? 1
              : 0);
      japaneseShort = (need - ownJapanese).clamp(0, 4);
      if (japaneseShort > 0) {
        final penalty = PublicDemoForeign.penaltyForShort(japaneseShort);
        chance -= penalty;
        hurt.add((PublicDemoInterviewKeyFactor.japaneseShort, penalty + 0.0));
      }
    }
    var partner = chance;
    var client = chance;
    if (traits == null) {
      final person = (humanity - 60) / 4;
      partner += person;
      client += person;
    } else {
      final alone = PublicDemoInterviewFactors.sociabilityBonus(
        traits.sociability,
        gapYears: gap,
        attending: false,
      );
      final attended = PublicDemoInterviewFactors.sociabilityBonus(
        traits.sociability,
        gapYears: gap,
        attending: true,
      );
      partner += attended;
      client += alone;
      if (alone > 0) {
        helped.add((
          gap > 0
              ? PublicDemoInterviewKeyFactor.sociabilityCovered
              : PublicDemoInterviewKeyFactor.sociabilityGood,
          alone,
        ));
      } else if (alone < 0) {
        hurt.add((PublicDemoInterviewKeyFactor.sociabilityHurt, -alone));
        helped.add((
          PublicDemoInterviewKeyFactor.attendanceCovered,
          attended - alone,
        ));
      }
      if (traits.lowSatisfaction) {
        const penalty = PublicDemoInterviewFactors.lowSatisfactionPenalty;
        partner -= penalty;
        client -= penalty;
        hurt.add((PublicDemoInterviewKeyFactor.lowSatisfaction, penalty + 0.0));
      }
      if (traits.orgBonus != 0) {
        partner += traits.orgBonus;
        client += traits.orgBonus;
      }
      if (traits.attendanceIssue) {
        const penalty = PublicDemoInterviewFactors.attendancePenalty;
        partner -= penalty;
        client -= penalty;
        hurt.add((PublicDemoInterviewKeyFactor.attendanceIssue, penalty + 0.0));
      }
    }
    // 案件の言語が未経験なら、加点がいくら積み上がっても「高」にしない.
    final cap = actuallyHolds ? 95 : PublicDemoOfferFit.noExperienceChanceCap;
    final partnerChance = partner.round().clamp(5, cap);
    final clientChance = client.round().clamp(5, cap);
    List<PublicDemoInterviewKeyFactor> ordered(
      List<(PublicDemoInterviewKeyFactor, double)> list,
    ) {
      final sorted = [...list]..sort((a, b) => b.$2.compareTo(a.$2));
      return List.unmodifiable(sorted.map((e) => e.$1));
    }

    return PublicDemoOfferFit(
      language: language,
      relevantMonths: relevant,
      holdsLanguage: holds,
      hasLanguageExperience: actuallyHolds,
      requiredYears: kind.requiredYears,
      padded: padded,
      chance: sqrt(partnerChance * clientChance).round().clamp(5, cap),
      partnerChance: partnerChance,
      clientChance: clientChance,
      helped: ordered(helped),
      hurt: ordered(hurt),
      fieldLabel: industry == null ? '' : PublicDemoField.label(industry),
      projectPosition: projectPosition,
      engineerPosition: engineerPosition,
      japaneseLevel: ownJapanese != null && ownJapanese < 5
          ? ownJapanese
          : null,
      requiredJapaneseLevel: ownJapanese != null && ownJapanese < 5
          ? requiredJapaneseLevel
          : null,
      japaneseShort: japaneseShort,
      globalProject: globalProject,
      englishNote: englishNote,
      workStyle: workStyle,
      workPreference: workPreference,
    );
  }

  /// 面談（上位会社 or 客先）の結果。合否は (runSeed, 月, 社員, 案件, 段階)
  /// で決まり、やり直しても変わらない.
  static bool rollStep({
    required int runSeed,
    required int month,
    required String engineerId,
    required String projectId,
    required String step,
    required int rate,
  }) {
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.clientBook,
      identifier: 'interview:$engineerId:$projectId:$step',
    );
    return random.nextInt(100) < rate;
  }

  static String languageLabel(ProgrammingLanguage language) =>
      switch (language) {
        ProgrammingLanguage.java => 'Java',
        ProgrammingLanguage.csharp => 'C#',
        ProgrammingLanguage.php => 'PHP',
        ProgrammingLanguage.python => 'Python',
        ProgrammingLanguage.javascript => 'JavaScript',
        ProgrammingLanguage.typescript => 'TypeScript',
      };

  /// 経験の月数を「3年」「1年6か月」「7か月」で言う（画面ごとに言い方が
  /// 変わらないよう、半年刻みに丸めず月まで正確に出す）.
  static String yearsLabel(int months) {
    final years = months ~/ 12;
    final rest = months % 12;
    if (years == 0) return '$restか月';
    return rest == 0 ? '$years年' : '$years年$restか月';
  }

  // -------------------------------------------------------------------------
  // JSON
  // -------------------------------------------------------------------------

  Map<String, dynamic> toJson() => {
    'trust': {for (final e in trust.entries) e.key: e.value.name},
    if (clientTypes.isNotEmpty)
      'clientTypes': {for (final e in clientTypes.entries) e.key: e.value.name},
    if (prospect != null) 'prospect': prospect!.toJson(),
    if (orderedEngineerIds.isNotEmpty) 'orderedEngineerIds': orderedEngineerIds,
    if (failedProjects.isNotEmpty) 'failedProjects': failedProjects,
    if (lastFailMonth.isNotEmpty) 'lastFailMonth': lastFailMonth,
    if (idleMonths.isNotEmpty) 'idleMonths': idleMonths,
    if (trainingLanguages.isNotEmpty) 'trainingLanguages': trainingLanguages,
    if (appliedMonths.isNotEmpty) 'appliedMonths': appliedMonths,
    if (paddedSkillSheets.isNotEmpty) 'paddedSkillSheets': paddedSkillSheets,
    if (loweredRates.isNotEmpty) 'loweredRates': loweredRates,
    if (negotiatedRates.isNotEmpty) 'negotiatedRates': negotiatedRates,
    if (failedNegotiations.isNotEmpty) 'failedNegotiations': failedNegotiations,
    // 合格オファーの断り（2026-12-19）: これより前のセーブにはない（空のまま）.
    if (declinedMonths.isNotEmpty) 'declinedMonths': declinedMonths,
    // 信頼度の数値（2026-12-20）: これより前のセーブにはない（空のまま）.
    if (trustPoints.isNotEmpty) 'trustPoints': trustPoints,
    // 取引先の倒産: これより前のセーブにはない（空のまま）.
    if (omenMonths.isNotEmpty) 'omenMonths': omenMonths,
    if (bankruptMonths.isNotEmpty) 'bankruptMonths': bankruptMonths,
  };

  factory PublicDemoClientBook.fromJson(Map<String, dynamic> json) {
    Map<String, int> intMap(Object? raw) {
      if (raw == null) return const {};
      if (raw is! Map) throw const FormatException('Invalid client book map');
      final result = <String, int>{};
      for (final e in raw.entries) {
        if (e.key is! String || e.value is! int) {
          throw const FormatException('Invalid client book entry');
        }
        result[e.key as String] = e.value as int;
      }
      return result;
    }

    final trustRaw = json['trust'];
    if (trustRaw is! Map) throw const FormatException('Invalid client trust');
    final trust = <String, PublicDemoClientTrust>{};
    for (final e in trustRaw.entries) {
      final level = PublicDemoClientTrust.fromName(e.value);
      if (e.key is! String || level == null || !clientOrder.contains(e.key)) {
        throw const FormatException('Invalid client trust entry');
      }
      trust[e.key as String] = level;
    }
    final typesRaw = json['clientTypes'] ?? const {};
    if (typesRaw is! Map) throw const FormatException('Invalid client types');
    final types = <String, PublicDemoProspectType>{};
    for (final e in typesRaw.entries) {
      final type = PublicDemoProspectType.fromName(e.value);
      if (e.key is! String || type == null) {
        throw const FormatException('Invalid client type entry');
      }
      types[e.key as String] = type;
    }
    final prospectRaw = json['prospect'];
    if (prospectRaw != null && prospectRaw is! Map) {
      throw const FormatException('Invalid prospect');
    }
    final ordered = json['orderedEngineerIds'] ?? const [];
    if (ordered is! List || ordered.any((v) => v is! String)) {
      throw const FormatException('Invalid ordered engineers');
    }
    final languagesRaw = json['trainingLanguages'] ?? const {};
    if (languagesRaw is! Map ||
        languagesRaw.entries.any(
          (e) =>
              e.key is! String ||
              e.value is! String ||
              ProgrammingLanguage.values.every((l) => l.name != e.value),
        )) {
      throw const FormatException('Invalid training languages');
    }
    final paddedRaw = json['paddedSkillSheets'] ?? const {};
    if (paddedRaw is! Map ||
        paddedRaw.entries.any((e) => e.key is! String || e.value is! String)) {
      throw const FormatException('Invalid padded skill sheets');
    }
    final loweredRaw = json['loweredRates'] ?? const {};
    if (loweredRaw is! Map ||
        loweredRaw.entries.any((e) => e.key is! String || e.value is! String)) {
      throw const FormatException('Invalid lowered rates');
    }
    // 単価交渉（2026-12-18）: これより前のセーブにはない（空のまま）.
    Map<String, String> stringMap(String key) {
      final raw = json[key] ?? const {};
      if (raw is! Map ||
          raw.entries.any((e) => e.key is! String || e.value is! String)) {
        throw FormatException('Invalid $key');
      }
      return Map.unmodifiable(raw.cast<String, String>());
    }

    final declinedRaw = json['declinedMonths'] ?? const {};
    if (declinedRaw is! Map ||
        declinedRaw.entries.any(
          (e) =>
              e.key is! String ||
              e.value is! List ||
              (e.value as List).any((v) => v is! int),
        )) {
      throw const FormatException('Invalid declined months');
    }
    return PublicDemoClientBook(
      declinedMonths: Map.unmodifiable({
        for (final e in declinedRaw.entries)
          e.key as String: List<int>.unmodifiable(
            (e.value as List).cast<int>(),
          ),
      }),
      trust: Map.unmodifiable(trust),
      trustPoints: Map.unmodifiable(intMap(json['trustPoints'])),
      omenMonths: Map.unmodifiable(intMap(json['omenMonths'])),
      bankruptMonths: Map.unmodifiable(intMap(json['bankruptMonths'])),
      clientTypes: Map.unmodifiable(types),
      prospect: prospectRaw == null
          ? null
          : PublicDemoProspect.fromJson(
              (prospectRaw as Map).cast<String, dynamic>(),
            ),
      orderedEngineerIds: List.unmodifiable(ordered.cast<String>()),
      failedProjects: Map.unmodifiable(intMap(json['failedProjects'])),
      lastFailMonth: Map.unmodifiable(intMap(json['lastFailMonth'])),
      idleMonths: Map.unmodifiable(intMap(json['idleMonths'])),
      trainingLanguages: Map.unmodifiable(languagesRaw.cast<String, String>()),
      appliedMonths: Map.unmodifiable(intMap(json['appliedMonths'])),
      paddedSkillSheets: Map.unmodifiable(paddedRaw.cast<String, String>()),
      loweredRates: Map.unmodifiable(loweredRaw.cast<String, String>()),
      negotiatedRates: stringMap('negotiatedRates'),
      failedNegotiations: stringMap('failedNegotiations'),
    );
  }
}

/// 応募者の履歴書（画面に出す内容）.
///
/// 「力」の数値は持たない。経験と技術の年数、希望給与、人柄の1行だけ。
/// 面談（行動1）の後は [impression] と [salaryRoom] も分かる.
class PublicDemoApplicantResume {
  const PublicDemoApplicantResume({
    required this.applicantId,
    required this.name,
    required this.careerMonths,
    required this.language,
    required this.languageMonths,
    required this.requestedMonthlySalary,
    required this.previousAnnualIncome,
    required this.selfPr,
    required this.interviewed,
    this.impression,
    this.salaryRoom,
    this.acceptsRequested = true,
    this.salaryHint,
    this.workPreference = PublicDemoWorkPreference.any,
  });

  /// 市場の常駐化（2026-12-24）: 勤務形態の希望（履歴書・面接で見える）.
  final PublicDemoWorkPreference workPreference;

  final String applicantId;
  final String name;

  /// エンジニア歴（月）.
  final int careerMonths;
  final ProgrammingLanguage language;

  /// [language] の経験（月）.
  final int languageMonths;
  final int requestedMonthlySalary;

  /// 前職の年収（円・賞与込み）.
  final int previousAnnualIncome;

  /// 人柄（履歴書の自己PRの1行）.
  final String selfPr;
  final bool interviewed;

  /// 面談で分かった人柄. 面談前は null.
  final String? impression;

  /// 希望給与からいくら下げても受けてくれそうか（円）。0 なら下げられない.
  /// 面談前は null.
  final int? salaryRoom;

  /// 面談後に分かる。希望どおりの給与なら入社してくれるか.
  final bool acceptsRequested;

  String get careerLine => careerMonths <= 0
      ? 'エンジニア歴なし'
      : 'エンジニア歴${PublicDemoClientBook.yearsLabel(careerMonths)}';

  String get skillLine =>
      '${PublicDemoClientBook.languageLabel(language)} '
      '${PublicDemoClientBook.yearsLabel(languageMonths)}';

  /// 希望年収（円・賞与込み）.
  int get requestedAnnualIncome =>
      PublicDemoAnnualIncome.requestedAnnualOf(requestedMonthlySalary);

  String get salaryLine =>
      '前職年収${PublicDemoAnnualIncome.man(previousAnnualIncome)}'
      '・${PublicDemoAnnualIncome.requestedLabel(requestedMonthlySalary)}';

  /// 採用面談ミニゲーム: 給与の本音がうっすらしか分からなかったときの一言.
  final String? salaryHint;

  String? get negotiationLine {
    final room = salaryRoom;
    if (room == null) return salaryHint;
    if (!acceptsRequested) return '希望どおりの給与でも来てくれなさそう';
    if (room <= 0) return '給与は希望どおりでないと難しそう';
    final lowestAnnual =
        requestedAnnualIncome - room * PublicDemoAnnualIncome.totalMonths;
    return '年収${PublicDemoAnnualIncome.man(lowestAnnual)}までなら下げても来てくれそう';
  }
}
