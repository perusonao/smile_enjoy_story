import 'public_demo_age.dart';
import 'public_demo_annual_income.dart';
import '../../domain/domain.dart';
import 'public_demo_engineer_runtime.dart';
import 'public_demo_play_mode.dart';
import 'public_demo_recruitment.dart';
import 'public_demo_recruitment_medium.dart';
import 'public_demo_rng.dart';

/// 再設計 第2段階「判断の密度」: 候補者アーキタイプ（固定12名の前半6名）.
///
/// Fixed, hand-written candidates that appear in their own season when the
/// player posts on the engineer job board ([PublicDemoRecruitmentSeason]).
/// Each has a résumé (skill sheet) and interview notes concrete enough to
/// make hiring a bet on a person: the résumé can overstate
/// ([boaster]) or understate ([craftsman]), and the truth only shows in the
/// pre-entry sales interviews and on the job — the hidden
/// [PublicDemoApplicant.salesSkillFit] is their real capability.
class PublicDemoCandidateArchetype {
  const PublicDemoCandidateArchetype({
    required this.key,
    required this.label,
    required this.name,
    required this.gender,
    required this.age,
    required this.resumeSummary,
    required this.skillSheet,
    required this.interviewNotes,
    required this.firstMonth,
    required this.lastMonth,
    required this.experienceMonths,
    required this.actualCapability,
    required this.requestedMonthlySalary,
    required this.interviewScore,
    required this.acceptanceScore,
    required this.joiningMorale,
    required this.growthPotential,
    required this.retention,
    this.fastLearner = false,
  });

  final String key;

  /// The archetype's own name (for the design doc / reports; the player
  /// sees the candidate's name and their skill sheet).
  final String label;
  final String name;

  /// 性別（顔の絵と同じ）. 能力には使わない.
  final Gender gender;
  final int age;
  final String resumeSummary;

  /// Skill-sheet lines shown before the interview.
  final List<String> skillSheet;

  /// What the recruitment interview reveals (shown once interviewed).
  final List<String> interviewNotes;

  /// Internal months the candidate is on the market in.
  final int firstMonth;
  final int lastMonth;

  /// IT experience the résumé claims.
  final int experienceMonths;

  /// Real capability (hidden; becomes the engineer's skill on joining).
  final int actualCapability;
  final int requestedMonthlySalary;
  final int interviewScore;
  final int acceptanceScore;

  /// Satisfaction on joining.
  final int joiningMorale;
  final int growthPotential;
  final int retention;
  final bool fastLearner;

  static const String idPrefix = 'archetype-';

  String get applicantId => '$idPrefix$key';

  /// 製品版3モード: 出てくる時期は暦の月で読む（2年目以降も同じ季節）.
  bool isOnMarketIn(int month) {
    final inYear = PublicDemoCalendar.monthOfYear(month);
    return inYear >= firstMonth && inYear <= lastMonth;
  }

  static const boaster = PublicDemoCandidateArchetype(
    key: 'boaster',
    label: '盛り癖の自信家',
    name: '黒田 翔',
    gender: Gender.male,
    age: 29,
    resumeSummary: 'Java 5年・29歳 / リーダー経験あり（自己申告）',
    skillSheet: [
      'Java 5年、要件定義〜テストまで一通り（自己申告）',
      '「3名チームのリーダー」と記載。体制図や担当範囲の記載はない',
      '直近2社はいずれも1年半で退職',
    ],
    interviewNotes: [
      '受け答えは早く自信がある。面接官の印象は良い',
      '設計の具体例を聞くと、話が抽象的になって細部が出てこない',
      '「どんな案件でも大丈夫です」と即答',
    ],
    firstMonth: 5,
    lastMonth: 7,
    experienceMonths: 60,
    actualCapability: 62,
    requestedMonthlySalary: 320000,
    interviewScore: 76,
    acceptanceScore: 64,
    joiningMorale: 70,
    growthPotential: 2,
    retention: 2,
  );

  static const craftsman = PublicDemoCandidateArchetype(
    key: 'craftsman',
    label: '謙遜型の職人',
    name: '森下 真琴',
    gender: Gender.female,
    age: 34,
    resumeSummary: 'C# 4年・34歳 / 製造中心（本人談）',
    skillSheet: [
      'C# 4年、製造・単体テスト中心と控えめな記載',
      '前職は業務系パッケージの保守。障害対応の記載が具体的',
      '資格欄は空欄',
    ],
    interviewNotes: [
      '自己PRは短く、面接の印象は地味',
      '障害対応の話になると原因の切り分けが具体的で筋が通っている',
      '「設計もやっていましたが、たいしたことはないです」',
    ],
    firstMonth: 6,
    lastMonth: 8,
    experienceMonths: 96,
    actualCapability: 82,
    requestedMonthlySalary: 330000,
    interviewScore: 50,
    acceptanceScore: 74,
    joiningMorale: 62,
    growthPotential: 3,
    retention: 4,
  );

  static const certHunter = PublicDemoCandidateArchetype(
    key: 'certHunter',
    label: '資格マニア',
    name: '小池 美咲',
    gender: Gender.female,
    age: 26,
    resumeSummary: 'Java 2年・26歳 / 基本・応用情報、AWS SAA',
    skillSheet: [
      'Java 2年、テストと小規模改修が中心',
      '基本情報・応用情報・AWS SAA を2年で取得',
      '学習記録をブログで毎週公開',
    ],
    interviewNotes: [
      '資格の勉強法は熱心に話す',
      '実務での失敗談を聞くと少し詰まる。現場経験はまだ浅い',
      '研修制度について具体的に質問してきた（伸びしろが大きい）',
    ],
    firstMonth: 5,
    lastMonth: 9,
    experienceMonths: 24,
    actualCapability: 60,
    requestedMonthlySalary: 260000,
    interviewScore: 64,
    acceptanceScore: 72,
    joiningMorale: 68,
    growthPotential: 5,
    retention: 3,
    fastLearner: true,
  );

  static const returner = PublicDemoCandidateArchetype(
    key: 'returner',
    label: 'ブランク明け',
    name: '西村 恵',
    gender: Gender.female,
    age: 38,
    resumeSummary: 'Java 6年・38歳 / 介護で2年離職、復職希望',
    skillSheet: ['Java 6年、金融系の開発・保守', '家族の介護で2年間離職。現在は落ち着いている', '希望給与は相場より低め'],
    interviewNotes: [
      'ブランクの事情を正直に説明',
      '「勘を戻すまで研修の時間がほしい」と希望',
      '長く働ける会社を探している（定着しやすい）',
    ],
    firstMonth: 7,
    lastMonth: 10,
    experienceMonths: 72,
    actualCapability: 66,
    requestedMonthlySalary: 250000,
    interviewScore: 58,
    acceptanceScore: 82,
    joiningMorale: 74,
    growthPotential: 4,
    retention: 5,
  );

  static const rateSeeker = PublicDemoCandidateArchetype(
    key: 'rateSeeker',
    label: '単価志向の中堅',
    name: '大野 隆之',
    gender: Gender.male,
    age: 36,
    resumeSummary: 'Java 9年・36歳 / 単価と評価にこだわり',
    skillSheet: ['Java 9年、設計〜リリースまで担当', '直近は単価80万円台の案件と記載', '希望給与38万円'],
    interviewNotes: [
      '「私をいくらの単価で出してもらえますか」と逆質問',
      '技術の説明は的確。実力は確か',
      '単価の低い案件に入れると不満を持ちそう（給与の2倍未満の単価で不満）',
    ],
    firstMonth: 8,
    lastMonth: 11,
    experienceMonths: 108,
    actualCapability: 80,
    requestedMonthlySalary: 380000,
    interviewScore: 70,
    acceptanceScore: 56,
    joiningMorale: 60,
    growthPotential: 2,
    retention: 3,
  );

  static const veteranLead = PublicDemoCandidateArchetype(
    key: 'veteranLead',
    label: 'リーダー候補のベテラン',
    name: '石田 博',
    gender: Gender.male,
    age: 44,
    resumeSummary: 'Java 14年・44歳 / PL経験3件',
    skillSheet: [
      'Java 14年、PLとして5〜8名体制を3件',
      '顧客折衝・見積もり・進捗管理の記載が具体的',
      '希望給与46万円（リーダー給与帯42〜50万円）',
    ],
    interviewNotes: [
      'ホワイトボードに体制図を書いて説明できる',
      '「チーム案件なら力を出せる。単独常駐は気が進まない」',
      'リード案件・チーム案件の入場条件（Lv4）を満たす',
    ],
    firstMonth: 8,
    lastMonth: 10,
    experienceMonths: 168,
    actualCapability: 91,
    requestedMonthlySalary: 460000,
    interviewScore: 76,
    acceptanceScore: 62,
    joiningMorale: 64,
    growthPotential: 2,
    retention: 4,
  );

  /// 前半6名（第2段階から求人の抽選に入っている）.
  static const first = [
    boaster,
    craftsman,
    certHunter,
    returner,
    rateSeeker,
    veteranLead,
  ];

  /// 求人の抽選に出る12名（第4段階で残り6名 [later] も入れた）.
  static const all = [...first, ...later];

  // -------------------------------------------------------------------
  // 再設計 第3段階「見た目と物語」: 残り6名の文面.
  //
  // 見直し案 §4 の残りのタイプ（転職5回・未経験の若手・残業できない事情持ち）
  // と、顔ぶれを12名にそろえる3名。名前・経歴・スキルシート・面接メモ・
  // 口調（面接メモの言い回し）までをここに置く。
  //
  // 第4段階で出現の抽選（[all] / [appearingIn]）に入れた。年齢・性別・
  // 学歴で能力を補正しない方針は前半6名と同じで、能力値は経歴と本人の癖
  // だけから決めている。
  // -------------------------------------------------------------------

  static const jobHopper = PublicDemoCandidateArchetype(
    key: 'jobHopper',
    label: '転職5回',
    name: '高橋 亮',
    gender: Gender.male,
    age: 37,
    resumeSummary: 'Java / Spring 10年・37歳 / 在籍は各社1〜2年',
    skillSheet: [
      '経歴欄が2ページ。5社とも在籍は1〜2年で、退職理由は「キャリアアップ」',
      'どの会社でも設計〜リリースまで担当と、記載は具体的',
      '希望欄に「単価の高い案件を希望」と書いてある',
    ],
    interviewNotes: [
      '自信があり、技術の質問にはよどみなく答える',
      '話の半分は条件（給与・在宅・案件の単価）について',
      '「前の会社は評価が遅かったので」と、辞めた理由をはっきり言う',
    ],
    firstMonth: 9,
    lastMonth: 11,
    experienceMonths: 120,
    actualCapability: 80,
    requestedMonthlySalary: 400000,
    interviewScore: 72,
    acceptanceScore: 55,
    joiningMorale: 58,
    growthPotential: 2,
    retention: 1,
  );

  static const rookie = PublicDemoCandidateArchetype(
    key: 'rookie',
    label: '未経験の若手',
    name: '小西 陽向',
    gender: Gender.female,
    age: 23,
    resumeSummary: 'IT未経験・23歳 / 独学でJavaScriptを半年',
    skillSheet: [
      '職歴欄はほぼ空。前職は飲食店のアルバイトリーダー',
      '独学で作ったToDoアプリのリンクだけが書いてある',
      '資格欄は「基本情報 勉強中」',
    ],
    interviewNotes: [
      '素直で前のめり。分からないことは分からないと言う',
      '作ったアプリの話になると、つまずいた所と直し方を自分の言葉で話す',
      '「何でもやります。早く現場に出たいです」',
    ],
    firstMonth: 6,
    lastMonth: 9,
    experienceMonths: 0,
    actualCapability: 38,
    requestedMonthlySalary: 240000,
    interviewScore: 58,
    acceptanceScore: 82,
    joiningMorale: 76,
    growthPotential: 5,
    retention: 4,
    fastLearner: true,
  );

  static const fixedHours = PublicDemoCandidateArchetype(
    key: 'fixedHours',
    label: '残業できない事情持ち',
    name: '岡本 千尋',
    gender: Gender.female,
    age: 35,
    resumeSummary: 'PHP / Laravel 7年・35歳 / 定時・リモート希望',
    skillSheet: [
      '希望欄に「リモート中心・定時退社（家庭の事情）」と最初に書いてある',
      'EC サイトの改修を7年。テストの書き方とレビューの記載が丁寧',
      '残業時間の欄は「月10時間以内」',
    ],
    interviewNotes: [
      '条件をはっきり言い、そこは譲らない',
      '時間内に終わらせる段取りの話が具体的で、見積もりが現実的',
      '「条件さえ合えば、長く腰を据えたいです」',
    ],
    firstMonth: 7,
    lastMonth: 10,
    experienceMonths: 84,
    actualCapability: 70,
    requestedMonthlySalary: 330000,
    interviewScore: 66,
    acceptanceScore: 70,
    joiningMorale: 74,
    growthPotential: 2,
    retention: 5,
  );

  static const freelancer = PublicDemoCandidateArchetype(
    key: 'freelancer',
    label: 'フリーランス帰り',
    name: '吉田 拓海',
    gender: Gender.male,
    age: 31,
    resumeSummary: 'TypeScript / React 6年・31歳 / 直近3年はフリーランス',
    skillSheet: [
      '直近3年は個人で受託。案件名は守秘で伏せてあり、規模が分かりにくい',
      'ポートフォリオに公開中のWebサービスが2つ',
      '「営業と経理に疲れたので会社員に戻りたい」と備考欄',
    ],
    interviewNotes: [
      '客先とのやりとりに慣れていて、要件の聞き返しがうまい',
      '体制の中で動いた経験は少なく、レビューを受ける話になると歯切れが悪い',
      '「技術以外の雑務から解放されたいです」',
    ],
    firstMonth: 8,
    lastMonth: 11,
    experienceMonths: 72,
    actualCapability: 74,
    requestedMonthlySalary: 360000,
    interviewScore: 70,
    acceptanceScore: 60,
    joiningMorale: 66,
    growthPotential: 3,
    retention: 3,
  );

  static const infraConvert = PublicDemoCandidateArchetype(
    key: 'infraConvert',
    label: 'インフラからの転向組',
    name: '中川 健太',
    gender: Gender.male,
    age: 40,
    resumeSummary: 'サーバー運用12年・40歳 / 開発は Python 1年',
    skillSheet: [
      'データセンターの夜間運用から始めて、構築まで12年',
      '開発欄は「運用スクリプトをPythonで1年」と短い',
      '資格欄に AWS とネットワーク系が並ぶ',
    ],
    interviewNotes: [
      '障害の話になると落ち着いて、手順を順番に話す',
      '開発の質問には「勉強中です」と正直に答える',
      '「現場がつらい時にこそ役に立てると思います」',
    ],
    firstMonth: 9,
    lastMonth: 12,
    experienceMonths: 144,
    actualCapability: 66,
    requestedMonthlySalary: 350000,
    interviewScore: 62,
    acceptanceScore: 72,
    joiningMorale: 68,
    growthPotential: 3,
    retention: 4,
  );

  static const mentor = PublicDemoCandidateArchetype(
    key: 'mentor',
    label: '面倒見のいい教え役',
    name: '松本 由紀',
    gender: Gender.female,
    age: 42,
    resumeSummary: 'Java / COBOL 15年・42歳 / 新人研修の講師経験',
    skillSheet: [
      '大手の子会社で15年。後半5年は新人研修の講師も兼任',
      '担当工程は保守・改修が中心で、新規開発の記載は少ない',
      '「若手の育成に関わりたい」と希望欄',
    ],
    interviewNotes: [
      '説明が分かりやすく、こちらの質問の意図をくみ取って答える',
      '最新の技術の話題には少し距離を置いている',
      '「一人で目立つより、チームで結果を出すのが好きです」',
    ],
    firstMonth: 10,
    lastMonth: 12,
    experienceMonths: 180,
    actualCapability: 72,
    requestedMonthlySalary: 380000,
    interviewScore: 68,
    acceptanceScore: 66,
    joiningMorale: 70,
    growthPotential: 2,
    retention: 4,
  );

  /// 第3段階で文面を足し、第4段階で求人の抽選に入れた6名.
  static const later = [
    jobHopper,
    rookie,
    fixedHours,
    freelancer,
    infraConvert,
    mentor,
  ];

  static PublicDemoCandidateArchetype? forApplicantId(String applicantId) {
    if (!applicantId.startsWith(idPrefix)) return null;
    final key = applicantId.substring(idPrefix.length);
    if (key.startsWith(generatedKeyPrefix)) return generatedFromKey(key);
    return all
        .where((archetype) => archetype.applicantId == applicantId)
        .firstOrNull;
  }

  /// Chance (0–100) that a named candidate is among an engineer
  /// job-board batch, when one is on the market.
  static const int appearanceChancePercent = 50;

  /// The archetype that appears when the engineer job board is used in
  /// [month], given the ones already met: with
  /// [appearanceChancePercent], one of the archetypes on the market that
  /// has not appeared yet (seeded per run and month), or `null`.
  static PublicDemoCandidateArchetype? appearingIn({
    required int runSeed,
    required int month,
    required PublicDemoRecruitmentMedium medium,
    required Iterable<String> alreadyMet,
    bool mixGenerated = false,
  }) {
    if (medium != PublicDemoRecruitmentMedium.engineer) return null;
    if (mixGenerated) {
      return _appearingWithGenerated(
        runSeed: runSeed,
        month: month,
        alreadyMet: alreadyMet,
      );
    }
    final onMarket = [
      for (final archetype in all)
        if (archetype.isOnMarketIn(month) &&
            !alreadyMet.contains(archetype.key))
          archetype,
    ];
    if (onMarket.isEmpty) return null;
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.recruitmentCandidate,
      identifier: 'archetype',
    );
    if (random.nextInt(100) >= appearanceChancePercent) return null;
    return onMarket[random.nextInt(onMarket.length)];
  }

  // -------------------------------------------------------------------
  // 製品版3モード 調整2（Owner決定 2026-12-18）: 2年目以降は、名前つき
  // 候補者の枠に「生成した候補者」を混ぜる. 固定12名は1年目でほぼ出尽くす
  // ので、その季節に出るタイプ（ひな形）を元に、名前と実力・希望給与・
  // 経験を少しずつ変えた人を作る. 中身は id だけから作り直せる
  // （`archetype-gen-<月>-<ひな形>-<番号>`）ので、セーブに足すものはない.

  static const String generatedKeyPrefix = 'gen-';

  /// 生成した候補者が名前つき枠に入る見込み（%）. 残りは固定の候補者
  /// （まだ会っていない人が市場にいれば）.
  static const int generatedSharePercent = 60;

  static const _familyNames = [
    '青木',
    '石川',
    '上田',
    '大野',
    '小川',
    '金子',
    '北村',
    '工藤',
    '小松',
    '坂本',
    '島田',
    '杉山',
    '高木',
    '千葉',
    '土屋',
    '中島',
    '西田',
    '野口',
    '原田',
    '福田',
    '藤井',
    '前田',
    '宮本',
    '村上',
    '山口',
    '横山',
  ];

  static const _givenNames = [
    '亮',
    '大輔',
    '拓也',
    '直樹',
    '翼',
    '悠',
    '彩',
    '美咲',
    '真由',
    '恵',
    '浩二',
    '修',
    '亜希',
    '千尋',
    '颯太',
    '遥',
    '智子',
    '健',
    '圭',
    '友香',
  ];

  /// [key]（`gen-<月>-<ひな形>-<番号>`）から作り直す.
  static PublicDemoCandidateArchetype? generatedFromKey(String key) {
    final parts = key.split('-');
    if (parts.length != 4 || '${parts[0]}-' != generatedKeyPrefix) return null;
    final month = int.tryParse(parts[1]);
    final variant = int.tryParse(parts[3]);
    final template = all.where((a) => a.key == parts[2]).firstOrNull;
    if (month == null || variant == null || template == null) return null;
    int roll(int salt, int range) =>
        ((variant * 7919 + month * 104729 + salt * 15485863) & 0x7fffffff) %
        range;
    final name =
        '${_familyNames[roll(1, _familyNames.length)]} '
        '${_givenNames[roll(2, _givenNames.length)]}';
    return PublicDemoCandidateArchetype(
      key: key,
      label: template.label,
      name: name,
      gender: genderOfPersonName(name),
      age: template.age,
      resumeSummary: template.resumeSummary,
      skillSheet: template.skillSheet,
      interviewNotes: template.interviewNotes,
      firstMonth: template.firstMonth,
      lastMonth: template.lastMonth,
      experienceMonths: template.experienceMonths,
      actualCapability: (template.actualCapability + roll(3, 17) - 8).clamp(
        40,
        92,
      ),
      requestedMonthlySalary:
          template.requestedMonthlySalary + (roll(4, 9) - 4) * 10000,
      interviewScore: (template.interviewScore + roll(5, 11) - 5).clamp(30, 95),
      acceptanceScore: (template.acceptanceScore + roll(6, 11) - 5).clamp(
        30,
        95,
      ),
      joiningMorale: template.joiningMorale,
      growthPotential: template.growthPotential,
      retention: template.retention,
      fastLearner: template.fastLearner,
    );
  }

  static PublicDemoCandidateArchetype? _appearingWithGenerated({
    required int runSeed,
    required int month,
    required Iterable<String> alreadyMet,
  }) {
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.recruitmentCandidate,
      identifier: 'archetype-mixed',
    );
    if (random.nextInt(100) >= appearanceChancePercent) return null;
    final fixed = [
      for (final archetype in all)
        if (archetype.isOnMarketIn(month) &&
            !alreadyMet.contains(archetype.key))
          archetype,
    ];
    final templates = [
      for (final archetype in all)
        if (archetype.isOnMarketIn(month)) archetype,
    ];
    final useGenerated =
        fixed.isEmpty || random.nextInt(100) < generatedSharePercent;
    if (!useGenerated) return fixed[random.nextInt(fixed.length)];
    if (templates.isEmpty) return null;
    final template = templates[random.nextInt(templates.length)];
    return generatedFromKey(
      '$generatedKeyPrefix$month-${template.key}-${random.nextInt(10000)}',
    );
  }

  /// [month] に応募してきた人にする（年齢はその月の時点）.
  PublicDemoApplicant toApplicant({int? month}) => PublicDemoApplicant(
    ageInYearOne: month == null
        ? null
        : PublicDemoAge.inYearOneFrom(age: age, month: month),
    id: applicantId,
    name: name,
    gender: gender,
    resumeSummary: resumeSummary,
    interviewScore: interviewScore,
    acceptanceScore: acceptanceScore,
    salesSkillFit: actualCapability,
    experienceMonths: experienceMonths,
    requestedMonthlySalary: requestedMonthlySalary,
    previousAnnualIncome: PublicDemoAnnualIncome.previousFor(
      requestedMonthlySalary: requestedMonthlySalary,
      key: applicantId,
    ),
  );

  /// The joined engineer's runtime: real capability in their main
  /// language, and their own growth/retention traits.
  PublicDemoEngineerRuntime runtime() {
    final language = key == 'craftsman' || key.contains('-craftsman-')
        ? ProgrammingLanguage.csharp
        : ProgrammingLanguage.java;
    return PublicDemoEngineerRuntime(
      engineerId: applicantId,
      primaryLanguage: language,
      languageSkills: {
        language: LanguageSkill(
          language: language,
          displayedExperienceMonths: experienceMonths,
          actualExperienceMonths: experienceMonths,
          actualSkill: actualCapability,
        ),
      },
      techSkills: const TechSkillLevels.zero(),
      hidden: HiddenParameters(
        growthPotential: growthPotential,
        stressTolerance: 3,
        retention: retention,
        projectInterviewSkill: 3,
        turnoverIntent: 50,
      ),
      abilities: fastLearner ? {EmployeeAbility.fastLearner} : const {},
      confirmedLanguages: {language},
      totalItExperienceMonths: experienceMonths,
    );
  }
}
