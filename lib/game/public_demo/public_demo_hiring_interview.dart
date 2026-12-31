import 'public_demo_annual_income.dart';
import 'public_demo_employee_traits.dart';

/// 採用面談ミニゲーム（Owner決定 2026-12-18）.
///
/// 履歴書を見て面接（行動1）を始めると、応募者の顔と質問が出る。質問は
/// 3問（①技術の確認 ②人柄や働き方 ③給与の希望）。それぞれ3つの聞き方から
/// 選び、選んだ聞き方が応募者に合うかで **手応えゲージ**・**表情と一言**・
/// **何が分かるか** が変わる。聞き方を間違えると本音を聞き出せず、情報が
/// 少ないまま採用の提示になる。営業の応募者も同じ形（①は営業の経験）.
///
/// このファイルは画面にもセーブにも依存しない純粋な計算。セーブに残すのは
/// 聞き方の記録（[PublicDemoHiringInterview.encode]）だけで、手応え・表情・
/// 分かったことは (応募者の人柄, 聞き方) から毎回同じ結果が決まる.
enum PublicDemoHiringKind { engineer, sales }

enum PublicDemoHiringTopic {
  skill,
  character,
  salary;

  String headingFor(PublicDemoHiringKind kind) => switch (this) {
    skill => kind == PublicDemoHiringKind.sales ? '①営業経験の確認' : '①技術の確認',
    character => '②人柄・働き方',
    salary => '③給与の希望',
  };
}

/// 聞き方の型. 応募者の話しやすさに合うかどうかで反応が変わる.
enum PublicDemoHiringTone { open, specific, direct }

/// 応募者の表情（顔の口の形と、ひとこと）.
enum PublicDemoHiringMood {
  smile('にこやか'),
  calm('落ち着いている'),
  puzzled('戸惑っている'),
  upset('不満そう');

  const PublicDemoHiringMood(this.label);
  final String label;
}

/// どこまで分かったか.
enum PublicDemoHiringClarity { none, faint, clear }

/// 成功率の3段（画面側で 高／中／低 の色に対応させる）.
enum PublicDemoHiringBand {
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoHiringBand(this.label);
  final String label;

  /// 判断シートの成功率（70%以上=高、40%以上=中）と同じ区切り.
  static PublicDemoHiringBand ofPercent(int percent) => percent >= 70
      ? high
      : percent >= 40
      ? medium
      : low;
}

/// 給与への期待（営業の応募者。月給は固定なので、固定で来てくれるか）.
enum PublicDemoHiringSalaryExpectation { below, fair, above }

/// 選べる聞き方1つ.
class PublicDemoHiringApproach {
  const PublicDemoHiringApproach(
    this.tone,
    this.label,
    this.question, [
    this.topic,
  ]);

  /// どの問いの聞き方か（性格ヒントの出し分けに使う）.
  final PublicDemoHiringTopic? topic;

  /// 性格ヒント（2026-12-22 指摘6）: どんな人に合う聞き方か。応募者の
  /// 第一印象（[PublicDemoHiringSubject.firstImpression]）と見比べて、初見でも
  /// 推測できるようにする。当たりを教えるのではなく、向き不向きの傾向だけ.
  String get hint => switch (tone) {
    PublicDemoHiringTone.open => '話し好き・社交的な人が乗りやすい。人見知りは固まる',
    PublicDemoHiringTone.specific => '人見知りでも答えやすい。誰にでも無難',
    PublicDemoHiringTone.direct => switch (topic) {
      PublicDemoHiringTopic.salary => '交渉に強い人には通じる。弱い人・せっかちな人は固まる',
      PublicDemoHiringTopic.character => '向上心の高い人は燃える。人見知り・せっかちな人は苦手',
      _ => '気が長く自信のある人向き。人見知り・せっかちな人は苦手',
    },
  };

  final PublicDemoHiringTone tone;

  /// ボタンの文言（聞き方）.
  final String label;

  /// 実際に口にする質問.
  final String question;
}

class PublicDemoHiringQuestion {
  const PublicDemoHiringQuestion(this.topic, this.approaches);

  final PublicDemoHiringTopic topic;
  final List<PublicDemoHiringApproach> approaches;
}

/// 面談の相手（応募者）について、聞き方への反応を決める真の値.
class PublicDemoHiringSubject {
  const PublicDemoHiringSubject({
    required this.kind,
    required this.personId,
    required this.name,
    required this.sociability,
    required this.patience,
    required this.ambition,
    required this.negotiation,
    required this.skillTrait,
    required this.skillBand,
    this.requestedMonthlySalary = 0,
    this.baseAcceptanceScore = 0,
    this.expectation = PublicDemoHiringSalaryExpectation.fair,
    this.baseOfferPercent = 0,
    this.reputationNote,
    this.inexperienced = false,
  });

  final PublicDemoHiringKind kind;
  final String personId;
  final String name;
  final PublicDemoTraitBand sociability;
  final PublicDemoTraitBand patience;
  final PublicDemoTraitBand ambition;
  final PublicDemoTraitBand negotiation;

  /// ①で分かる技術力（営業の応募者は交渉力）.
  final PublicDemoTrait skillTrait;
  final PublicDemoTraitBand skillBand;

  // --- 技術者の応募者 ---
  final int requestedMonthlySalary;

  /// 希望給与を提示したときの承諾の点数（手応えの補正前）.
  final int baseAcceptanceScore;

  // --- 営業の応募者（希望月給は [requestedMonthlySalary]） ---
  final PublicDemoHiringSalaryExpectation expectation;

  /// 手応えの補正前の「入社を決めてくれる確率（%）」.
  final int baseOfferPercent;

  /// 評判が低いときの一言（理由に添える）. なければ null.
  final String? reputationNote;

  /// 実務未経験の技術者の応募者。仕事の経験があるようには答えない.
  final bool inexperienced;

  /// 第一印象の一言（表情から社交性を推し量れるように。性格ヒントと見比べる）.
  String get firstImpression => switch (sociability) {
    PublicDemoTraitBand.high => 'にこやかで、話し好きそうだ',
    PublicDemoTraitBand.medium => '落ち着いていて、受け答えは丁寧そうだ',
    PublicDemoTraitBand.low => '緊張した様子で、人見知りかもしれない',
  };

  /// 最初の表情（人見知りは戸惑い気味、社交的はにこやか）.
  PublicDemoHiringMood get firstMood => switch (sociability) {
    PublicDemoTraitBand.high => PublicDemoHiringMood.smile,
    PublicDemoTraitBand.medium => PublicDemoHiringMood.calm,
    PublicDemoTraitBand.low => PublicDemoHiringMood.puzzled,
  };
}

/// 1問ぶんの結果.
class PublicDemoHiringTurn {
  const PublicDemoHiringTurn({
    required this.question,
    required this.approach,
    required this.fit,
    required this.gaugeBefore,
    required this.gaugeAfter,
    required this.mood,
    required this.reply,
    required this.clarity,
  });

  final PublicDemoHiringQuestion question;
  final PublicDemoHiringApproach approach;

  /// 聞き方の合い具合（-2〜+2）.
  final int fit;
  final int gaugeBefore;
  final int gaugeAfter;
  final PublicDemoHiringMood mood;

  /// 応募者の一言.
  final String reply;

  /// この問いで、その話題がどこまで分かったか.
  final PublicDemoHiringClarity clarity;

  PublicDemoHiringTopic get topic => question.topic;

  int get delta => gaugeAfter - gaugeBefore;
}

/// 採用の提示の1択（提示額と成功率）.
class PublicDemoHiringOfferView {
  const PublicDemoHiringOfferView({
    required this.annualIncome,
    required this.requestedAnnual,
    required this.monthlySalary,
    required this.band,
    required this.percent,
    required this.estimated,
    required this.reasons,
    required this.accepts,
  });

  /// 提示する年収（円・賞与込み）.
  final int annualIncome;

  /// 希望年収（円・賞与込み）.
  final int requestedAnnual;

  /// 年収から逆算した月給（円）.
  final int monthlySalary;

  /// 希望年収に対する提示年収の割合（%）.
  double get percentOfRequest =>
      PublicDemoAnnualIncome.percentOf(annualIncome, requestedAnnual);

  /// 賞与の1回分（円）.
  int get bonusEach => PublicDemoAnnualIncome.bonusEachFor(
    annual: annualIncome,
    monthly: monthlySalary,
  );

  /// 希望年収との差（円）.
  int get amountDelta => annualIncome - requestedAnnual;
  final PublicDemoHiringBand band;

  /// 本当の確率（営業の応募者）. 技術者の承諾は決まった判定なので null.
  final int? percent;

  /// 本音を聞けていないため、見立て（外れることがある）か.
  final bool estimated;

  /// 成功率の理由（先頭が一番大事）.
  final List<String> reasons;

  /// 技術者の応募者は、この額で本当に受けてくれるか（成功率の元になる真の判定）.
  final bool accepts;
}

/// 3問の結果.
class PublicDemoHiringRun {
  const PublicDemoHiringRun({
    required this.subject,
    required this.choices,
    required this.turns,
    required this.gauge,
  });

  final PublicDemoHiringSubject subject;
  final List<int> choices;
  final List<PublicDemoHiringTurn> turns;
  final int gauge;

  static const int questionCount = 3;

  bool get complete => turns.length >= questionCount;

  /// 手応えによる補正の段階（+1／0／-1）.
  int get rapportStep => PublicDemoHiringInterview.rapportStepOf(gauge);

  PublicDemoHiringMood get mood =>
      turns.isEmpty ? subject.firstMood : turns.last.mood;

  PublicDemoHiringClarity clarityOf(PublicDemoHiringTopic topic) {
    for (final turn in turns) {
      if (turn.topic == topic) return turn.clarity;
    }
    return PublicDemoHiringClarity.none;
  }

  /// 面談で分かったこと（画面の札）. 分からなかった話題は出さない.
  List<String> revealedFacts() => [
    for (final topic in PublicDemoHiringTopic.values) ...factsFor(topic),
  ];

  /// 話題 [topic] で分かったこと（分からなければ空）.
  List<String> factsFor(PublicDemoHiringTopic topic) {
    final clarity = clarityOf(topic);
    if (clarity == PublicDemoHiringClarity.none) return const [];
    return switch (topic) {
      PublicDemoHiringTopic.skill => [
        PublicDemoHiringInterview.traitLine(
          subject.skillTrait,
          subject.skillBand,
          clarity,
        ),
      ],
      PublicDemoHiringTopic.character => [
        PublicDemoHiringInterview.traitLine(
          PublicDemoTrait.sociability,
          subject.sociability,
          clarity,
        ),
        PublicDemoHiringInterview.traitLine(
          PublicDemoTrait.ambition,
          subject.ambition,
          clarity,
        ),
        if (clarity == PublicDemoHiringClarity.clear)
          PublicDemoHiringInterview.traitLine(
            PublicDemoTrait.patience,
            subject.patience,
            clarity,
          ),
      ],
      PublicDemoHiringTopic.salary => [
        ?PublicDemoHiringInterview.salaryLine(this, clarity),
      ],
    };
  }

  /// まだ分からないこと（札の下の一行）. 全部分かっていれば null.
  String? get unknownNote {
    final unknown = [
      for (final topic in PublicDemoHiringTopic.values)
        if (clarityOf(topic) != PublicDemoHiringClarity.clear)
          topic == PublicDemoHiringTopic.skill
              ? (subject.kind == PublicDemoHiringKind.sales ? '営業の腕' : '技術力')
              : topic == PublicDemoHiringTopic.character
              ? '人柄'
              : '給与の本音',
    ];
    if (unknown.isEmpty) return null;
    return 'まだはっきり分からない：${unknown.join('・')}';
  }
}

class PublicDemoHiringInterview {
  const PublicDemoHiringInterview._();

  /// 手応えの最初の値.
  static const int startGauge = 50;

  /// 手応えがこの値以上なら入社の見込みが上がる（以下なら下がる）.
  static const int goodGauge = 70;
  static const int badGauge = 30;

  /// 手応え1段あたりの補正: 技術者の承諾の点数（約1万円ぶん）.
  static const int scorePerStep = 4;

  /// 提示年収が希望年収より1%高い（低い）ときの、承諾の点数の補正.
  static const double scorePerPercent = 0.8;

  /// 手応え1段あたりの補正: 営業の応募者の入社確率（%）.
  static const int percentPerStep = 10;

  /// 技術者の応募者が受けてくれる点数（[PublicDemoSalaryOffer.accepted] と同じ）.
  static const int acceptScore = 60;

  static int rapportStepOf(int gauge) => gauge >= goodGauge
      ? 1
      : gauge <= badGauge
      ? -1
      : 0;

  // ---------------------------------------------------------------------
  // 質問と聞き方
  // ---------------------------------------------------------------------

  /// 3問. 3つの聞き方の並びは問いごとに変える（ボタンの位置では選べない）.
  static List<PublicDemoHiringQuestion> questions(PublicDemoHiringKind kind) {
    final sales = kind == PublicDemoHiringKind.sales;
    return [
      PublicDemoHiringQuestion(PublicDemoHiringTopic.skill, [
        PublicDemoHiringApproach(
          PublicDemoHiringTone.open,
          '得意なことを自由に話してもらう',
          sales ? '「これまでの営業で、手応えがあった仕事を聞かせてください」' : '「得意な分野について、自由に話してください」',
          PublicDemoHiringTopic.skill,
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.specific,
          '直近の仕事を具体的に聞く',
          sales ? '「直近の商談で、何を、どう進めましたか？」' : '「直近の現場で、何を担当し、どこまで任されましたか？」',
          PublicDemoHiringTopic.skill,
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.direct,
          sales ? '数字の実績を単刀直入に聞く' : '知識を試す質問をする',
          sales ? '「去年の売上目標と、達成率を教えてください」' : '「この技術の落とし穴を3つ挙げてください」',
          PublicDemoHiringTopic.skill,
        ),
      ]),
      PublicDemoHiringQuestion(PublicDemoHiringTopic.character, [
        PublicDemoHiringApproach(
          PublicDemoHiringTone.specific,
          'チームでの役割を具体的に聞く',
          '「前の職場で、チームの中ではどんな役割でしたか？」',
          PublicDemoHiringTopic.character,
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.direct,
          'うまくいかなかった経験を聞く',
          '「仕事で一番つらかったことと、どう乗り越えたかを教えてください」',
          PublicDemoHiringTopic.character,
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.open,
          '休日や趣味から切り出す',
          '「休みの日は、何をして過ごしていますか？」',
          PublicDemoHiringTopic.character,
        ),
      ]),
      PublicDemoHiringQuestion(PublicDemoHiringTopic.salary, [
        PublicDemoHiringApproach(
          PublicDemoHiringTone.direct,
          sales ? '固定給でも来られるか単刀直入に聞く' : 'いくらなら来るか単刀直入に聞く',
          sales ? '「月給は固定ですが、その条件で来てもらえますか？」' : '「いくらなら、うちに来てもらえますか？」',
          PublicDemoHiringTopic.salary,
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.open,
          '他社の選考状況をそれとなく聞く',
          '「ほかの会社も受けていますか？ 状況を教えてもらえますか」',
          PublicDemoHiringTopic.salary,
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.specific,
          '希望額の理由を聞く',
          sales ? '「前職の給与と、今回の条件への考えを教えてください」' : '「この希望額は、どう考えて決めましたか？」',
          PublicDemoHiringTopic.salary,
        ),
      ]),
    ];
  }

  // ---------------------------------------------------------------------
  // 反応
  // ---------------------------------------------------------------------

  /// 聞き方 [tone] が [subject] に合うか（-2〜+2）.
  ///
  /// - 社交的な人は自由に話させると乗り、具体的に聞かれても答える.
  /// - 人見知りは具体的な質問なら話せるが、自由に話してと言われたり
  ///   いきなり突っ込まれたりすると固まる.
  /// - 忍耐力が低い人は、単刀直入に詰められると嫌がる. 向上心が高い人は人柄の
  ///   話題で突っ込まれると意欲を見せる.
  /// - 給与の話は、交渉力が高い人は単刀直入が通じ、低い人は固まる.
  static int fitOf(
    PublicDemoHiringSubject subject,
    PublicDemoHiringTopic topic,
    PublicDemoHiringTone tone,
  ) {
    var fit = switch ((subject.sociability, tone)) {
      (PublicDemoTraitBand.high, PublicDemoHiringTone.open) => 2,
      (PublicDemoTraitBand.high, PublicDemoHiringTone.specific) => 1,
      (PublicDemoTraitBand.high, PublicDemoHiringTone.direct) => 0,
      (PublicDemoTraitBand.medium, PublicDemoHiringTone.open) => 1,
      (PublicDemoTraitBand.medium, PublicDemoHiringTone.specific) => 2,
      (PublicDemoTraitBand.medium, PublicDemoHiringTone.direct) => 0,
      (PublicDemoTraitBand.low, PublicDemoHiringTone.open) => -1,
      (PublicDemoTraitBand.low, PublicDemoHiringTone.specific) => 2,
      (PublicDemoTraitBand.low, PublicDemoHiringTone.direct) => -2,
    };
    if (tone == PublicDemoHiringTone.direct) {
      if (subject.patience == PublicDemoTraitBand.low) fit -= 1;
      if (topic == PublicDemoHiringTopic.character &&
          subject.ambition == PublicDemoTraitBand.high) {
        fit += 1;
      }
      if (topic == PublicDemoHiringTopic.salary) {
        if (subject.negotiation == PublicDemoTraitBand.high) fit += 1;
        if (subject.negotiation == PublicDemoTraitBand.low) fit -= 1;
      }
    }
    return fit.clamp(-2, 2);
  }

  static PublicDemoHiringMood moodOf(int fit) => switch (fit) {
    2 => PublicDemoHiringMood.smile,
    1 => PublicDemoHiringMood.smile,
    0 => PublicDemoHiringMood.calm,
    -1 => PublicDemoHiringMood.puzzled,
    _ => PublicDemoHiringMood.upset,
  };

  static PublicDemoHiringClarity clarityOfFit(int fit) => fit >= 2
      ? PublicDemoHiringClarity.clear
      : fit == 1
      ? PublicDemoHiringClarity.faint
      : PublicDemoHiringClarity.none;

  /// 選んだ聞き方（[choices]、0〜2）で面談を進めた結果. 3問に満たなくてよい.
  static PublicDemoHiringRun play(
    PublicDemoHiringSubject subject,
    List<int> choices,
  ) {
    final questions = PublicDemoHiringInterview.questions(subject.kind);
    final turns = <PublicDemoHiringTurn>[];
    var gauge = startGauge;
    for (var i = 0; i < choices.length && i < questions.length; i++) {
      final question = questions[i];
      final approach = question.approaches[choices[i].clamp(0, 2)];
      final fit = fitOf(subject, question.topic, approach.tone);
      final after = (gauge + fit * 10).clamp(0, 100);
      final clarity = clarityOfFit(fit);
      turns.add(
        PublicDemoHiringTurn(
          question: question,
          approach: approach,
          fit: fit,
          gaugeBefore: gauge,
          gaugeAfter: after,
          mood: moodOf(fit),
          reply: _reply(subject, question.topic, fit, after),
          clarity: clarity,
        ),
      );
      gauge = after;
    }
    return PublicDemoHiringRun(
      subject: subject,
      choices: List.unmodifiable(choices),
      turns: List.unmodifiable(turns),
      gauge: gauge,
    );
  }

  // ---------------------------------------------------------------------
  // 保存形式（聞き方の記録）
  // ---------------------------------------------------------------------

  static String encode(List<int> choices) => choices.join();

  /// 「012」のような記録を戻す. 形が違えば null.
  static List<int>? decode(String? raw) {
    if (raw == null || !RegExp(r'^[0-2]{1,3}$').hasMatch(raw)) return null;
    return [for (final unit in raw.codeUnits) unit - 0x30];
  }

  // ---------------------------------------------------------------------
  // 分かったこと（札）
  // ---------------------------------------------------------------------

  static String traitLine(
    PublicDemoTrait trait,
    PublicDemoTraitBand band,
    PublicDemoHiringClarity clarity,
  ) => clarity == PublicDemoHiringClarity.faint
      ? '${trait.label} ${band.label}そう'
      : '${trait.label} ${band.label}・${PublicDemoTraitWords.phrase(trait, band)}';

  /// 提示年収 [annual] への承諾の点数への補正（希望年収を100%として、
  /// 1%あたり0.8点。年収の差が大きいほど動く）.
  static int scoreShiftOf(int annual, int requestedAnnual) =>
      ((PublicDemoAnnualIncome.percentOf(annual, requestedAnnual) - 100) *
              scorePerPercent)
          .round();

  /// 技術者の応募者: 提示年収 [annual]（円）での承諾の点数（手応えの補正つき）.
  static int scoreAtAnnual(
    PublicDemoHiringSubject subject,
    int annual,
    int step,
  ) =>
      ((subject.baseAcceptanceScore +
                      scoreShiftOf(
                        annual,
                        PublicDemoAnnualIncome.requestedAnnualOf(
                          subject.requestedMonthlySalary,
                        ),
                      ))
                  .clamp(0, 100) +
              step * scorePerStep)
          .clamp(0, 100);

  /// 技術者の応募者: 受けてくれる一番低い提示年収（円）. 手応えの補正つき.
  /// 希望年収の7割でも受けてくれるなら、その額. どの額でも受けなければ null.
  static int? lowestAcceptingAnnual(PublicDemoHiringSubject subject, int step) {
    final requested = PublicDemoAnnualIncome.requestedAnnualOf(
      subject.requestedMonthlySalary,
    );
    for (final annual in PublicDemoAnnualIncome.choices(requested)) {
      if (scoreAtAnnual(subject, annual, step) >= acceptScore) return annual;
    }
    return null;
  }

  /// 営業の応募者: 入社を決めてくれる確率（%）. 本音と手応えの補正つき.
  static int salesPercentOf(
    PublicDemoHiringSubject subject,
    int step, {
    int? annual,
  }) =>
      (subject.baseOfferPercent +
              expectationPercent(subject.expectation) +
              step * percentPerStep +
              salesShiftOf(subject, annual))
          .clamp(5, 95);

  /// 営業の応募者: 提示年収 [annual] による入社確率（%）の補正（1%あたり1）.
  /// 希望どおり（または null）は 0.
  static int salesShiftOf(PublicDemoHiringSubject subject, int? annual) {
    if (annual == null) return 0;
    final requested = PublicDemoAnnualIncome.requestedAnnualOf(
      subject.requestedMonthlySalary,
    );
    return (PublicDemoAnnualIncome.percentOf(annual, requested) - 100).round();
  }

  static int expectationPercent(PublicDemoHiringSalaryExpectation e) =>
      switch (e) {
        PublicDemoHiringSalaryExpectation.below => 10,
        PublicDemoHiringSalaryExpectation.fair => 0,
        PublicDemoHiringSalaryExpectation.above => -15,
      };

  /// ③で分かった給与の札. 分からなければ null.
  static String? salaryLine(
    PublicDemoHiringRun run,
    PublicDemoHiringClarity clarity,
  ) {
    if (clarity == PublicDemoHiringClarity.none) return null;
    final subject = run.subject;
    final clear = clarity == PublicDemoHiringClarity.clear;
    if (subject.kind == PublicDemoHiringKind.sales) {
      return switch (subject.expectation) {
        PublicDemoHiringSalaryExpectation.below =>
          clear ? '給与 希望より少し低くても来てくれそう' : '給与 前向きそう',
        PublicDemoHiringSalaryExpectation.fair =>
          clear ? '給与 希望どおりなら話は進められそう' : '給与 前向きそう',
        PublicDemoHiringSalaryExpectation.above =>
          clear ? '給与 希望どおりでは少し物足りなさそう' : '給与 少し不満がありそう',
      };
    }
    final step = run.rapportStep;
    final requested = PublicDemoAnnualIncome.requestedAnnualOf(
      subject.requestedMonthlySalary,
    );
    final accepts = scoreAtAnnual(subject, requested, step) >= acceptScore;
    final lowest = lowestAcceptingAnnual(subject, step);
    if (!accepts || lowest == null) {
      return clear ? '給与 希望どおりでも来てくれなさそう' : '給与 希望額でも迷っていそう';
    }
    if (lowest >= requested) {
      return clear ? '給与 希望どおりでないと難しそう' : '給与 あまり下げられなさそう';
    }
    return clear
        ? '給与 年収${PublicDemoAnnualIncome.man(lowest)}までなら下げても来てくれそう'
        : '給与 少しなら下げられそう';
  }

  // ---------------------------------------------------------------------
  // 採用の提示（提示額ごとの成功率と理由）
  // ---------------------------------------------------------------------

  /// 技術者の提示の全候補（希望年収の7割〜13割・10万円刻み）ごとの成功率と理由.
  static List<PublicDemoHiringOfferView> engineerOffers(
    PublicDemoHiringRun run,
  ) {
    final requested = PublicDemoAnnualIncome.requestedAnnualOf(
      run.subject.requestedMonthlySalary,
    );
    return [
      for (final annual in PublicDemoAnnualIncome.choices(requested))
        engineerOfferAt(run, annual),
    ];
  }

  static PublicDemoHiringSubject _withBaseScore(
    PublicDemoHiringSubject subject,
    int base,
  ) => PublicDemoHiringSubject(
    kind: subject.kind,
    personId: subject.personId,
    name: subject.name,
    sociability: subject.sociability,
    patience: subject.patience,
    ambition: subject.ambition,
    negotiation: subject.negotiation,
    skillTrait: subject.skillTrait,
    skillBand: subject.skillBand,
    requestedMonthlySalary: subject.requestedMonthlySalary,
    baseAcceptanceScore: base,
    inexperienced: subject.inexperienced,
  );

  /// 技術者への提示年収 [annual]（円・賞与込み）の成功率と理由.
  static PublicDemoHiringOfferView engineerOfferAt(
    PublicDemoHiringRun run,
    int annual,
  ) {
    final subject = run.subject;
    final clarity = run.clarityOf(PublicDemoHiringTopic.salary);
    final step = run.rapportStep;
    final requested = PublicDemoAnnualIncome.requestedAnnualOf(
      subject.requestedMonthlySalary,
    );
    final monthly = PublicDemoAnnualIncome.monthlyFor(
      annual: annual,
      requestedAnnual: requested,
      requestedMonthlySalary: subject.requestedMonthlySalary,
    );
    final truth = scoreAtAnnual(subject, annual, step);
    final accepts = truth >= acceptScore;
    // 見立て: 本音が聞けていなければ「ぎりぎり（64点）」と仮定し、うっすら
    // なら本当の点を十の位に丸めた値で見る.
    final int shown = switch (clarity) {
      PublicDemoHiringClarity.clear => truth,
      PublicDemoHiringClarity.faint => scoreAtAnnual(
        _withBaseScore(
          subject,
          (subject.baseAcceptanceScore / 10).round() * 10,
        ),
        annual,
        step,
      ),
      PublicDemoHiringClarity.none => scoreAtAnnual(
        _withBaseScore(subject, 64),
        annual,
        step,
      ),
    };
    // 本音が聞けていれば下限が分かる（手応えの補正つき）. 希望どおり以上を
    // 出せば確実に受けるので「高」、下限ぎりぎりは「中」（2026-12-23）.
    final lowest = clarity == PublicDemoHiringClarity.clear
        ? lowestAcceptingAnnual(subject, step)
        : null;
    final band =
        shown >= 70 ||
            (clarity == PublicDemoHiringClarity.clear &&
                accepts &&
                annual >= requested)
        ? PublicDemoHiringBand.high
        : shown >= acceptScore
        ? PublicDemoHiringBand.medium
        : PublicDemoHiringBand.low;
    return PublicDemoHiringOfferView(
      annualIncome: annual,
      requestedAnnual: requested,
      monthlySalary: monthly,
      band: band,
      percent: null,
      estimated: clarity != PublicDemoHiringClarity.clear,
      reasons: _engineerReasons(
        run: run,
        annual: annual,
        requested: requested,
        band: band,
        clarity: clarity,
        accepts: accepts,
        lowest: lowest,
      ),
      accepts: accepts,
    );
  }

  static List<String> _engineerReasons({
    required PublicDemoHiringRun run,
    required int annual,
    required int requested,
    required PublicDemoHiringBand band,
    required PublicDemoHiringClarity clarity,
    required bool accepts,
    required int? lowest,
  }) {
    final reasons = <String>[];
    final delta = annual - requested;
    final man = PublicDemoAnnualIncome.man(delta.abs());
    final percent = PublicDemoAnnualIncome.percentOf(annual, requested).round();
    final deltaLine = delta < 0
        ? '希望より年収$man低い提示（希望の$percent%）'
        : delta > 0
        ? '希望より年収$man高い提示（希望の$percent%）'
        : '希望どおりの提示';
    if (clarity == PublicDemoHiringClarity.clear) {
      final subject = run.subject;
      final base = subject.baseAcceptanceScore;
      final lead = _clearOfferLead(
        annual: annual,
        requested: requested,
        accepts: accepts,
        lowest: lowest,
      );
      reasons.add(lead);
      reasons.add(deltaLine);
      reasons.add(
        base >= 70
            ? 'もともと入社に前向き'
            : base >= acceptScore
            ? '入社には乗り気だが、条件は気にしている'
            : '他社とも迷っていて、条件が合わないと動かない',
      );
    } else {
      final likely = switch (band) {
        PublicDemoHiringBand.high => '受けてくれそう',
        PublicDemoHiringBand.medium => '迷いながら受けてくれそう',
        PublicDemoHiringBand.low => '断られそう',
      };
      reasons.add(
        clarity == PublicDemoHiringClarity.faint
            ? '$likely（本音はうっすら。外れることがある）'
            : '$likely（本音は聞けていない。外れることがある）',
      );
      reasons.add(deltaLine);
    }
    final step = run.rapportStep;
    if (step > 0) reasons.add('面接の手応えがよく、入社への気持ちが上がっている');
    if (step < 0) reasons.add('面接の手応えが悪く、入社への気持ちが下がっている');
    if (delta < 0) reasons.add('受けても、入社後の満足度は低めから始まる');
    if (delta > 0) reasons.add('受けると、入社後の満足度は少し高めから始まる');
    return reasons;
  }

  /// 本音が聞けているときの一言. 提示額と下限の関係で段階が変わる.
  static String _clearOfferLead({
    required int annual,
    required int requested,
    required bool accepts,
    required int? lowest,
  }) {
    if (lowest == null) return '本人の本音から見て、どの額でも断られる';
    if (!accepts) {
      return '本人の本音から見て、断られる（下限は年収'
          '${PublicDemoAnnualIncome.man(lowest)}）';
    }
    if (annual > requested) return '本人の本音から見て、大喜びで受けてくれる';
    if (annual == requested) return '本人の本音から見て、喜んで受けてくれる';
    final room = annual - lowest;
    if (room <= 0) {
      return '本人の本音から見て、ぎりぎり受けてくれる（これより下げると断られる）';
    }
    return '本人の本音から見て、受けてくれる（下限まであと'
        '${PublicDemoAnnualIncome.man(room)}）';
  }

  /// 営業の応募者への提示の全候補（希望年収の7割〜13割・10万円刻み）.
  static List<PublicDemoHiringOfferView> salesOffers(PublicDemoHiringRun run) {
    final requested = PublicDemoAnnualIncome.requestedAnnualOf(
      run.subject.requestedMonthlySalary,
    );
    return [
      for (final annual in PublicDemoAnnualIncome.choices(requested))
        salesOfferAt(run, annual),
    ];
  }

  /// 営業の応募者への提示年収 [annual]（円・賞与込み）の成功率と理由.
  static PublicDemoHiringOfferView salesOfferAt(
    PublicDemoHiringRun run,
    int annual,
  ) {
    final subject = run.subject;
    final clarity = run.clarityOf(PublicDemoHiringTopic.salary);
    final step = run.rapportStep;
    final requested = PublicDemoAnnualIncome.requestedAnnualOf(
      subject.requestedMonthlySalary,
    );
    final monthly = PublicDemoAnnualIncome.monthlyFor(
      annual: annual,
      requestedAnnual: requested,
      requestedMonthlySalary: subject.requestedMonthlySalary,
    );
    final shift = salesShiftOf(subject, annual);
    final truth = salesPercentOf(subject, step, annual: annual);
    // 見立て: 本音が聞けていなければ期待は普通と見て、手応えだけを足す.
    final shown = switch (clarity) {
      PublicDemoHiringClarity.clear => truth,
      PublicDemoHiringClarity.faint =>
        (((subject.baseOfferPercent +
                            expectationPercent(subject.expectation) ~/ 2 +
                            step * percentPerStep +
                            shift)
                        .clamp(5, 95) /
                    10)
                .round()
                .clamp(1, 9)) *
            10,
      PublicDemoHiringClarity.none =>
        (subject.baseOfferPercent + step * percentPerStep + shift).clamp(5, 95),
    };
    final band = PublicDemoHiringBand.ofPercent(shown);
    final delta = annual - requested;
    final percent = PublicDemoAnnualIncome.percentOf(annual, requested).round();
    final reasons = <String>[
      delta < 0
          ? '希望より年収${PublicDemoAnnualIncome.man(-delta)}低い提示（希望の$percent%）'
          : delta > 0
          ? '希望より年収${PublicDemoAnnualIncome.man(delta)}高い提示（希望の$percent%）'
          : '希望どおりの提示',
      clarity == PublicDemoHiringClarity.clear
          ? '本人の本音も踏まえた確率'
          : clarity == PublicDemoHiringClarity.faint
          ? '給与の本音がうっすらしか分からない見立て（外れることがある）'
          : '給与の本音を聞けていない見立て（外れることがある）',
    ];
    if (clarity == PublicDemoHiringClarity.clear) {
      reasons.add(switch (subject.expectation) {
        PublicDemoHiringSalaryExpectation.below => '希望より少し低くても不満はない',
        PublicDemoHiringSalaryExpectation.fair => '希望どおりなら話は進められる',
        PublicDemoHiringSalaryExpectation.above => '希望どおりだと物足りなく感じている',
      });
    }
    if (step > 0) reasons.add('面接の手応えがよく、入社への気持ちが上がっている');
    if (step < 0) reasons.add('面接の手応えが悪く、入社への気持ちが下がっている');
    if (delta < 0) reasons.add('受けても、入社後の満足度は低めから始まる');
    if (delta > 0) reasons.add('受けると、入社後の満足度は少し高めから始まる');
    if (subject.reputationNote != null) reasons.add(subject.reputationNote!);
    reasons.add('断られると、この人は来ない');
    return PublicDemoHiringOfferView(
      annualIncome: annual,
      requestedAnnual: requested,
      monthlySalary: monthly,
      band: band,
      percent: clarity == PublicDemoHiringClarity.clear ? truth : null,
      estimated: clarity != PublicDemoHiringClarity.clear,
      reasons: reasons,
      accepts: truth >= 50,
    );
  }

  // ---------------------------------------------------------------------
  // 断られた理由（2026-12-27 テストプレイ:「面接で働きたいと言っていたのに
  // 辞退される理由が分からない」）. 表示だけで、合否の判定は変えない.
  // ---------------------------------------------------------------------

  /// 技術者の応募者が提示年収 [annual] を断った理由（大事な順）.
  static List<String> engineerDeclineReasons(
    PublicDemoHiringRun run,
    int annual,
  ) {
    final subject = run.subject;
    final step = run.rapportStep;
    final requested = PublicDemoAnnualIncome.requestedAnnualOf(
      subject.requestedMonthlySalary,
    );
    final lowest = lowestAcceptingAnnual(subject, step);
    String man(int yen) => PublicDemoAnnualIncome.man(yen);
    return [
      if (lowest == null)
        'どの提示額でも、入社を決めきれない状態だった'
      else if (annual < lowest)
        '提示の年収${man(annual)}が、本人の下限の年収${man(lowest)}に届かなかった',
      if (annual < requested)
        '希望の年収${man(requested)}より${man(requested - annual)}低い提示だった'
      else if (lowest == null || lowest > requested)
        '希望どおりの年収${man(requested)}でも足りなかった',
      if (subject.baseAcceptanceScore < acceptScore)
        '他社とも迷っていて、条件がよくないと決めない人だった',
      if (step < 0) '面接の手応えが悪く、入社の気持ちが下がっていた',
      if (step > 0) '面接の手応えはよかったが、条件が届かなかった',
    ];
  }

  /// 営業の応募者が提示年収 [annual] を断った理由。[chance] は提示したときの
  /// 入社の確率（%）. 合否はこの確率の抽選で決まる.
  static List<String> salesDeclineReasons({
    required int annual,
    required int requested,
    required int chance,
    PublicDemoHiringRun? run,
  }) {
    String man(int yen) => PublicDemoAnnualIncome.man(yen);
    final subject = run?.subject;
    final step = run?.rapportStep ?? 0;
    return [
      if (annual < requested)
        '希望の年収${man(requested)}より${man(requested - annual)}低い提示だった',
      if (subject?.expectation == PublicDemoHiringSalaryExpectation.above)
        '希望どおりの年収では物足りないと感じていた',
      if (step < 0) '面接の手応えが悪く、入社の気持ちが下がっていた',
      ?subject?.reputationNote,
      'この提示で入社する確率は$chance%で、今回は他社を選んだ',
    ];
  }

  // ---------------------------------------------------------------------
  // 一言
  // ---------------------------------------------------------------------

  static String _reply(
    PublicDemoHiringSubject subject,
    PublicDemoHiringTopic topic,
    int fit,
    int gaugeAfter,
  ) {
    final sales = subject.kind == PublicDemoHiringKind.sales;
    switch (topic) {
      case PublicDemoHiringTopic.skill:
        if (subject.inexperienced && !sales && fit >= 0) {
          return switch (fit) {
            2 => '「実務はこれからですが、勉強した内容は細かいところまで説明できます」',
            1 => '「実務の経験はありませんが、勉強した範囲の基本は分かります」',
            _ => '「えっと…勉強は、一通りやってきました」',
          };
        }
        return switch (fit) {
          2 =>
            sales
                ? '「先方の課題から聞いて、提案を組み立てるのが得意です。数字も説明できます」'
                : '「前の現場では設計から手を動かしていました。細かいところまで説明できます」',
          1 =>
            sales
                ? '「基本的な営業の流れは問題ありません。慣れた分野なら自信があります」'
                : '「基本的なところは問題ないと思います。慣れた分野なら大丈夫です」',
          0 => '「えっと…一通りは、やってきました」',
          -1 => '「その聞かれ方だと、うまくまとめられなくて…」',
          _ => '「試されているみたいで…ちょっと答えづらいです」',
        };
      case PublicDemoHiringTopic.character:
        if (fit >= 2) {
          return switch (subject.sociability) {
            PublicDemoTraitBand.high => '「人と話すのが好きです。初対面でもすぐ打ち解けられます」',
            PublicDemoTraitBand.medium => '「人並みに話せます。落ち着いて、周りを見るほうです」',
            PublicDemoTraitBand.low => '「実は人見知りで…でも、任された仕事は最後までやります」',
          };
        }
        return switch (fit) {
          1 => '「周りとはうまくやってきたと思います。勉強も続けています」',
          0 => '「普通…だと思います。特に変わったことはなくて」',
          -1 => '「うーん、どう話せばいいのか…」',
          _ => '「そこまで話さないといけませんか…」',
        };
      case PublicDemoHiringTopic.salary:
        if (fit >= 2) {
          if (sales) {
            return switch (subject.expectation) {
              PublicDemoHiringSalaryExpectation.below =>
                '「希望より少し低くても大丈夫です。安定して働けるほうがありがたいです」',
              PublicDemoHiringSalaryExpectation.fair => '「その条件で、前向きに考えています」',
              PublicDemoHiringSalaryExpectation.above =>
                '「正直に言うと、もう少し欲しいです。希望より上だと嬉しいです」',
            };
          }
          final step = rapportStepOf(gaugeAfter);
          final requested = PublicDemoAnnualIncome.requestedAnnualOf(
            subject.requestedMonthlySalary,
          );
          final accepts =
              scoreAtAnnual(subject, requested, step) >= acceptScore;
          final lowest = lowestAcceptingAnnual(subject, step);
          if (!accepts || lowest == null) {
            return '「正直、その条件だと難しいです。ほかにも話があって…」';
          }
          if (lowest >= requested) return '「この金額が最低ラインです。下がると厳しいです」';
          return '「希望はこの額ですが、条件次第で少し相談に乗れます」';
        }
        return switch (fit) {
          1 => '「できれば、希望に近いと嬉しいです」',
          0 => '「そうですね…まだ、考え中です」',
          -1 => '「いきなりお金の話ですか…」',
          _ => '「今日は、その話は控えさせてください」',
        };
    }
  }
}
