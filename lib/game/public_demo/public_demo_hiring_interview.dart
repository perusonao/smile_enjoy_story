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
  const PublicDemoHiringApproach(this.tone, this.label, this.question);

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
    this.fixedMonthlySalary = 0,
    this.baseOfferPercent = 0,
    this.reputationNote,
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

  // --- 営業の応募者（月給は固定） ---
  final PublicDemoHiringSalaryExpectation expectation;
  final int fixedMonthlySalary;

  /// 手応えの補正前の「入社を決めてくれる確率（%）」.
  final int baseOfferPercent;

  /// 評判が低いときの一言（理由に添える）. なければ null.
  final String? reputationNote;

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
    required this.amountDelta,
    required this.monthlySalary,
    required this.band,
    required this.percent,
    required this.estimated,
    required this.reasons,
    required this.accepts,
  });

  /// 希望給与との差（円）. 営業の応募者は 0.
  final int amountDelta;
  final int monthlySalary;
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
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.specific,
          '直近の仕事を具体的に聞く',
          sales ? '「直近の商談で、何を、どう進めましたか？」' : '「直近の現場で、何を担当し、どこまで任されましたか？」',
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.direct,
          sales ? '数字の実績を単刀直入に聞く' : '知識を試す質問をする',
          sales ? '「去年の売上目標と、達成率を教えてください」' : '「この技術の落とし穴を3つ挙げてください」',
        ),
      ]),
      PublicDemoHiringQuestion(PublicDemoHiringTopic.character, [
        PublicDemoHiringApproach(
          PublicDemoHiringTone.specific,
          'チームでの役割を具体的に聞く',
          '「前の職場で、チームの中ではどんな役割でしたか？」',
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.direct,
          'うまくいかなかった経験を聞く',
          '「仕事で一番つらかったことと、どう乗り越えたかを教えてください」',
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.open,
          '休日や趣味から切り出す',
          '「休みの日は、何をして過ごしていますか？」',
        ),
      ]),
      PublicDemoHiringQuestion(PublicDemoHiringTopic.salary, [
        PublicDemoHiringApproach(
          PublicDemoHiringTone.direct,
          sales ? '固定給でも来られるか単刀直入に聞く' : 'いくらなら来るか単刀直入に聞く',
          sales ? '「月給は固定ですが、その条件で来てもらえますか？」' : '「いくらなら、うちに来てもらえますか？」',
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.open,
          '他社の選考状況をそれとなく聞く',
          '「ほかの会社も受けていますか？ 状況を教えてもらえますか」',
        ),
        PublicDemoHiringApproach(
          PublicDemoHiringTone.specific,
          '希望額の理由を聞く',
          sales ? '「前職の給与と、今回の条件への考えを教えてください」' : '「この希望額は、どう考えて決めましたか？」',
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

  /// 技術者の応募者: 承諾の点数（提示額 [delta] 円差、手応えの補正つき）.
  static int scoreAt(PublicDemoHiringSubject subject, int delta, int step) =>
      ((subject.baseAcceptanceScore + delta ~/ 10000 * scorePerStep).clamp(
                0,
                100,
              ) +
              step * scorePerStep)
          .clamp(0, 100);

  /// 技術者の応募者: 希望給与からいくら下げても受けてくれるか（円）. 手応えの補正つき.
  static int salaryRoomOf(PublicDemoHiringSubject subject, int step) {
    for (final lower in const [30000, 20000, 10000]) {
      if (subject.requestedMonthlySalary - lower <= 0) continue;
      if (scoreAt(subject, -lower, step) >= acceptScore) return lower;
    }
    return 0;
  }

  /// 営業の応募者: 入社を決めてくれる確率（%）. 本音と手応えの補正つき.
  static int salesPercentOf(PublicDemoHiringSubject subject, int step) =>
      (subject.baseOfferPercent +
              expectationPercent(subject.expectation) +
              step * percentPerStep)
          .clamp(5, 95);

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
          clear ? '給与 固定の月給で問題なく来てくれそう' : '給与 前向きそう',
        PublicDemoHiringSalaryExpectation.fair =>
          clear ? '給与 固定の月給でも話は進められそう' : '給与 前向きそう',
        PublicDemoHiringSalaryExpectation.above =>
          clear ? '給与 固定の月給だと少し物足りなさそう' : '給与 少し不満がありそう',
      };
    }
    final step = run.rapportStep;
    final accepts = scoreAt(subject, 0, step) >= acceptScore;
    final room = salaryRoomOf(subject, step);
    if (!accepts) {
      return clear ? '給与 希望どおりでも来てくれなさそう' : '給与 希望額でも迷っていそう';
    }
    if (room <= 0) {
      return clear ? '給与 希望どおりでないと難しそう' : '給与 あまり下げられなさそう';
    }
    return clear ? '給与 月${room ~/ 10000}万円までなら下げても来てくれそう' : '給与 少しなら下げられそう';
  }

  // ---------------------------------------------------------------------
  // 採用の提示（提示額ごとの成功率と理由）
  // ---------------------------------------------------------------------

  /// 技術者の提示額の候補（希望給与からの差、円）. 下げる・希望どおり・上乗せ.
  static const List<int> engineerOfferDeltas = [-20000, 0, 20000];

  static List<PublicDemoHiringOfferView> engineerOffers(
    PublicDemoHiringRun run,
  ) {
    final subject = run.subject;
    final clarity = run.clarityOf(PublicDemoHiringTopic.salary);
    final step = run.rapportStep;
    final views = <PublicDemoHiringOfferView>[];
    for (final delta in engineerOfferDeltas) {
      final salary = subject.requestedMonthlySalary + delta;
      if (salary <= 0) continue;
      final truth = scoreAt(subject, delta, step);
      final accepts = truth >= acceptScore;
      // 見立て: 本音が聞けていなければ「ぎりぎり（64点）」と仮定し、うっすら
      // なら本当の点を十の位に丸めた値で見る.
      final int shown = switch (clarity) {
        PublicDemoHiringClarity.clear => truth,
        PublicDemoHiringClarity.faint => scoreAt(
          PublicDemoHiringSubject(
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
            baseAcceptanceScore:
                (subject.baseAcceptanceScore / 10).round() * 10,
          ),
          delta,
          step,
        ),
        PublicDemoHiringClarity.none => scoreAt(
          PublicDemoHiringSubject(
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
            baseAcceptanceScore: 64,
          ),
          delta,
          step,
        ),
      };
      final band = shown >= 70
          ? PublicDemoHiringBand.high
          : shown >= acceptScore
          ? PublicDemoHiringBand.medium
          : PublicDemoHiringBand.low;
      final estimated = clarity != PublicDemoHiringClarity.clear;
      views.add(
        PublicDemoHiringOfferView(
          amountDelta: delta,
          monthlySalary: salary,
          band: band,
          percent: null,
          estimated: estimated,
          reasons: _engineerReasons(
            run: run,
            delta: delta,
            band: band,
            clarity: clarity,
            truth: truth,
          ),
          accepts: accepts,
        ),
      );
    }
    return views;
  }

  static List<String> _engineerReasons({
    required PublicDemoHiringRun run,
    required int delta,
    required PublicDemoHiringBand band,
    required PublicDemoHiringClarity clarity,
    required int truth,
  }) {
    final reasons = <String>[];
    final man = delta.abs() ~/ 10000;
    final deltaLine = delta < 0
        ? '希望より月$man万円低い提示'
        : delta > 0
        ? '希望より月$man万円高い提示'
        : '希望どおりの提示';
    if (clarity == PublicDemoHiringClarity.clear) {
      final subject = run.subject;
      final base = subject.baseAcceptanceScore;
      final lead = switch (band) {
        PublicDemoHiringBand.high => '本人の本音から見て、受けてくれる',
        PublicDemoHiringBand.medium => '本人の本音から見て、ぎりぎり受けてくれる（もう少し下げると断られる）',
        PublicDemoHiringBand.low => '本人の本音から見て、断られる',
      };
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
      reasons.add(
        clarity == PublicDemoHiringClarity.faint
            ? '給与の本音がうっすらしか分からない見立て（外れることがある）'
            : '給与の本音を聞けていない見立て（外れることがある）',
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

  /// 営業の応募者の提示（月給は固定なので1択）.
  static PublicDemoHiringOfferView salesOffer(PublicDemoHiringRun run) {
    final subject = run.subject;
    final clarity = run.clarityOf(PublicDemoHiringTopic.salary);
    final step = run.rapportStep;
    final truth = salesPercentOf(subject, step);
    // 見立て: 本音が聞けていなければ期待は普通と見て、手応えだけを足す.
    final shown = switch (clarity) {
      PublicDemoHiringClarity.clear => truth,
      PublicDemoHiringClarity.faint =>
        ((subject.baseOfferPercent +
                        expectationPercent(subject.expectation) ~/ 2 +
                        step * percentPerStep) /
                    10)
                .round()
                .clamp(1, 9) *
            10,
      PublicDemoHiringClarity.none =>
        (subject.baseOfferPercent + step * percentPerStep).clamp(5, 95),
    };
    final band = PublicDemoHiringBand.ofPercent(shown);
    final reasons = <String>[
      clarity == PublicDemoHiringClarity.clear
          ? '本人の本音も踏まえた確率'
          : clarity == PublicDemoHiringClarity.faint
          ? '給与の本音がうっすらしか分からない見立て（外れることがある）'
          : '給与の本音を聞けていない見立て（外れることがある）',
      '月給は${subject.fixedMonthlySalary ~/ 10000}万円で固定（歩合なし）',
    ];
    if (clarity == PublicDemoHiringClarity.clear) {
      reasons.add(switch (subject.expectation) {
        PublicDemoHiringSalaryExpectation.below => '固定の月給でも不満はない',
        PublicDemoHiringSalaryExpectation.fair => '固定の月給で話は進められる',
        PublicDemoHiringSalaryExpectation.above => '固定の月給だと物足りなく感じている',
      });
    }
    if (step > 0) reasons.add('面接の手応えがよく、入社への気持ちが上がっている');
    if (step < 0) reasons.add('面接の手応えが悪く、入社への気持ちが下がっている');
    if (subject.reputationNote != null) reasons.add(subject.reputationNote!);
    reasons.add('断られると、この人は来ない');
    return PublicDemoHiringOfferView(
      amountDelta: 0,
      monthlySalary: subject.fixedMonthlySalary,
      band: band,
      percent: clarity == PublicDemoHiringClarity.clear ? truth : null,
      estimated: clarity != PublicDemoHiringClarity.clear,
      reasons: reasons,
      accepts: truth >= 50,
    );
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
                '「固定の月給で十分です。安定して働けるほうがありがたいです」',
              PublicDemoHiringSalaryExpectation.fair => '「その条件で、前向きに考えています」',
              PublicDemoHiringSalaryExpectation.above =>
                '「正直に言うと、もう少し欲しいです。歩合がないのが気になります」',
            };
          }
          final step = rapportStepOf(gaugeAfter);
          final accepts = scoreAt(subject, 0, step) >= acceptScore;
          final room = salaryRoomOf(subject, step);
          if (!accepts) return '「正直、その条件だと難しいです。ほかにも話があって…」';
          if (room <= 0) return '「この金額が最低ラインです。下がると厳しいです」';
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
