import 'public_demo_employee_traits.dart';
import 'public_demo_satisfaction.dart';

/// 1on1ミニゲーム（Owner決定 2026-12-19）.
///
/// 採用面談・案件面談と同じ型。社員の顔と様子（表情・一言）を見て、聞き方を
/// 3択（仕事の様子／困りごと／将来の希望）で選ぶ。3問で終わり。選び方で
/// **本音ゲージ**が増減し、社員の性格・満足度・参画先の状況で正解が変わる
/// （常に有利な聞き方はない）。ゲージが高いほど本音（パラメータ・不満・希望）
/// が分かり、月末の満足度が上がる。外すとその話題は分からないまま、続けて
/// 外したり同じ話題を聞き直したりすると負担になって満足度が少し下がる。
///
/// 行動1は従来どおり（最初の1問に答えたとき1回だけ使う）。
///
/// このファイルは画面にもセーブにも依存しない純粋な計算。セーブに残すのは
/// 聞き方の記録と、そのときの満足度の増減だけ（[PublicDemoOneOnOneRecord]）.
enum PublicDemoOneOnOneTopic {
  work('仕事の様子'),
  trouble('困りごと'),
  future('将来の希望');

  const PublicDemoOneOnOneTopic(this.label);
  final String label;
}

/// 社員の今の状況（参画先の状況）.
enum PublicDemoOneOnOneSituation {
  working('参画中'),
  waiting('待機中'),
  training('研修中'),
  sales('営業として働いている');

  const PublicDemoOneOnOneSituation(this.label);
  final String label;
}

/// いちばん引っかかっていること（本音の不満）.
enum PublicDemoOneOnOneComplaint {
  none('特にない', '特に不満はなさそう'),
  waiting('待機が続いている', '待機が続いていることが気になっている'),
  underpaidRate('単価に不満', '単価のわりに給料が安いと感じている'),
  underused('力を持て余している', '今の現場では力を持て余している'),
  lowSalary('給与が相場より低い', '給与が相場より低いと感じている'),
  clientRelation('客先との関係', '客先との関係がぎくしゃくしている');

  const PublicDemoOneOnOneComplaint(this.label, this.line);
  final String label;

  /// 札に出す一文.
  final String line;
}

/// これからの希望.
enum PublicDemoOneOnOneHope {
  leaveEngineering('エンジニア以外の道（営業など）を考えたい'),
  raise('頑張りが給与や単価で報われたい'),
  grow('もっと難しい案件や研修で力をつけたい'),
  stable('今の現場で、安定して長く働きたい'),
  team('人と関わる、チームで動く仕事がしたい'),
  returnHome('母国に戻って働くことを考えている');

  const PublicDemoOneOnOneHope(this.line);
  final String line;
}

/// 社員の表情.
enum PublicDemoOneOnOneMood {
  smile('にこやか'),
  calm('落ち着いている'),
  puzzled('戸惑っている'),
  upset('つらそう');

  const PublicDemoOneOnOneMood(this.label);
  final String label;
}

/// どこまで分かったか.
enum PublicDemoOneOnOneClarity { none, faint, clear }

/// 聞き方1つ（ボタン）.
class PublicDemoOneOnOneApproach {
  const PublicDemoOneOnOneApproach(this.topic, this.label, this.question);

  final PublicDemoOneOnOneTopic topic;

  /// ボタンの文言.
  final String label;

  /// 実際に口にする質問.
  final String question;
}

/// 1on1の相手（社員）について、聞き方への反応を決める真の値.
class PublicDemoOneOnOneSubject {
  const PublicDemoOneOnOneSubject({
    required this.engineerId,
    required this.name,
    required this.satisfaction,
    required this.situation,
    required this.complaint,
    required this.sociability,
    required this.patience,
    required this.ambition,
    required this.dislikesEngineering,
    this.repeated = false,
    this.homeReturnRisk = false,
  });

  final String engineerId;
  final String name;

  /// 1on1の前の満足度（0〜100）.
  final int satisfaction;
  final PublicDemoOneOnOneSituation situation;
  final PublicDemoOneOnOneComplaint complaint;
  final PublicDemoTraitBand sociability;
  final PublicDemoTraitBand patience;
  final PublicDemoTraitBand ambition;

  /// 本音: 本当はエンジニアを続けたくない.
  final bool dislikesEngineering;

  /// 先月も1on1をした（満足度の伸びが小さくなる）.
  final bool repeated;

  /// 外国籍の人が、母国への帰国・転職を考え始めている（1on1で察知できる）.
  final bool homeReturnRisk;

  /// 最初の表情（満足度が低いほど暗い）.
  PublicDemoOneOnOneMood get firstMood => satisfaction >= 70
      ? PublicDemoOneOnOneMood.smile
      : satisfaction >= 50
      ? PublicDemoOneOnOneMood.calm
      : satisfaction >= 30
      ? PublicDemoOneOnOneMood.puzzled
      : PublicDemoOneOnOneMood.upset;

  /// 最初の一言（様子のヒント。性格や本音までは分からない）.
  String get openingLine {
    if (satisfaction < 30) return '「…あ、お疲れさまです」（うつむいている）';
    return switch (situation) {
      PublicDemoOneOnOneSituation.waiting =>
        satisfaction >= 60 ? '「お疲れさまです。次の案件、いつ頃ですかね」' : '「あの…次の案件は、まだ決まりませんか」',
      PublicDemoOneOnOneSituation.training => '「勉強の時間をもらえて、ありがたいです」',
      PublicDemoOneOnOneSituation.sales =>
        satisfaction >= 60 ? '「営業の仕事にも、だいぶ慣れてきました」' : '「営業のほうは、ぼちぼちです」',
      PublicDemoOneOnOneSituation.working =>
        satisfaction >= 70
            ? '「お疲れさまです。現場、順調ですよ」'
            : satisfaction >= 50
            ? '「お疲れさまです。現場は…まあ、普通です」'
            : '「お疲れさまです…現場は、なんとかやってます」',
    };
  }
}

/// 1問ぶんの結果.
class PublicDemoOneOnOneTurn {
  const PublicDemoOneOnOneTurn({
    required this.approach,
    required this.fit,
    required this.repeat,
    required this.gaugeBefore,
    required this.gaugeAfter,
    required this.mood,
    required this.reply,
    required this.clarity,
  });

  final PublicDemoOneOnOneApproach approach;

  /// 聞き方の合い具合（-2〜+2）.
  final int fit;

  /// 同じ話題を聞き直した（聞きすぎ）.
  final bool repeat;
  final int gaugeBefore;
  final int gaugeAfter;
  final PublicDemoOneOnOneMood mood;
  final String reply;

  /// この問いで、その話題がどこまで分かったか.
  final PublicDemoOneOnOneClarity clarity;

  PublicDemoOneOnOneTopic get topic => approach.topic;

  int get delta => gaugeAfter - gaugeBefore;

  /// この問いは相手の負担になった（外した・聞き直した）.
  bool get strained => fit <= -1 || repeat;

  /// 聞きすぎ: 同じ話題を、強く望まれていないのに聞き直した.
  bool get pestering => repeat && fit <= 0;
}

/// 3問の結果.
class PublicDemoOneOnOneRun {
  const PublicDemoOneOnOneRun({
    required this.subject,
    required this.choices,
    required this.turns,
    required this.gauge,
    this.ended = false,
  });

  final PublicDemoOneOnOneSubject subject;
  final List<int> choices;
  final List<PublicDemoOneOnOneTurn> turns;
  final int gauge;

  /// 3問に満たなくても、プレイヤーがここで終えた（2026-12-20）.
  final bool ended;

  static const int questionCount = 3;

  bool get complete => ended || turns.length >= questionCount;

  PublicDemoOneOnOneMood get mood =>
      turns.isEmpty ? subject.firstMood : turns.last.mood;

  /// 負担になった問いの数.
  int get strainedCount => turns.where((t) => t.strained).length;

  /// 聞きすぎて負担になった（満足度が少し下がる）: 強く望まれていない話題を
  /// 聞き直したか、3問とも相手に負担をかけた.
  bool get burdened =>
      turns.any((t) => t.pestering) ||
      (turns.length >= PublicDemoOneOnOneRun.questionCount &&
          strainedCount >= PublicDemoOneOnOneRun.questionCount);

  /// 話題 [topic] の、いちばんよく分かった結果.
  PublicDemoOneOnOneClarity clarityOf(PublicDemoOneOnOneTopic topic) {
    var best = PublicDemoOneOnOneClarity.none;
    for (final turn in turns) {
      if (turn.topic == topic && turn.clarity.index > best.index) {
        best = turn.clarity;
      }
    }
    return best;
  }

  /// 月末の満足度の増減（従来の1on1の増分に対する割合 − 負担）.
  int get satisfactionDelta => PublicDemoOneOnOneGame.deltaOf(this);

  /// 分かったこと（札）. 分からなかった話題は出さない.
  List<String> revealedFacts() => [
    for (final topic in PublicDemoOneOnOneTopic.values) ...factsFor(topic),
  ];

  List<String> factsFor(PublicDemoOneOnOneTopic topic) {
    final clarity = clarityOf(topic);
    if (clarity == PublicDemoOneOnOneClarity.none) return const [];
    final clear = clarity == PublicDemoOneOnOneClarity.clear;
    switch (topic) {
      case PublicDemoOneOnOneTopic.work:
        return [
          PublicDemoOneOnOneGame.traitLine(
            PublicDemoTrait.patience,
            subject.patience,
            clear,
          ),
        ];
      case PublicDemoOneOnOneTopic.trouble:
        return [
          '不満：${clear ? PublicDemoOneOnOneGame.complaintLine(subject) : '何か引っかかっていることがありそう'}',
        ];
      case PublicDemoOneOnOneTopic.future:
        return [
          PublicDemoOneOnOneGame.traitLine(
            PublicDemoTrait.ambition,
            subject.ambition,
            clear,
          ),
          if (clear) ...[
            '希望：${PublicDemoOneOnOneGame.hopeOf(subject).line}',
            '本音：${PublicDemoTraitWords.feelings(subject.dislikesEngineering)}',
          ],
        ];
    }
  }

  /// 本音（エンジニアを続けたいか）まで聞けたか.
  bool get knowsFeelings =>
      clarityOf(PublicDemoOneOnOneTopic.future) ==
      PublicDemoOneOnOneClarity.clear;

  /// まだ分からないこと（札の下の一行）. 全部分かっていれば null.
  String? get unknownNote {
    final unknown = [
      for (final topic in PublicDemoOneOnOneTopic.values)
        if (clarityOf(topic) != PublicDemoOneOnOneClarity.clear)
          switch (topic) {
            PublicDemoOneOnOneTopic.work => '忍耐力',
            PublicDemoOneOnOneTopic.trouble => '不満',
            PublicDemoOneOnOneTopic.future => '希望・本音',
          },
    ];
    if (unknown.isEmpty) return null;
    return 'まだはっきり分からない：${unknown.join('・')}';
  }
}

/// 保存する記録（月・社員ごと）: 聞き方（0〜2を最大3つ）と、そのときの
/// 月末の満足度の増減.
class PublicDemoOneOnOneRecord {
  const PublicDemoOneOnOneRecord(
    this.choices,
    this.delta, {
    this.ended = false,
  });

  final List<int> choices;
  final int delta;

  /// 3問に満たずに終えた（「012:9」の聞き方のあとに「e」が付く）.
  final bool ended;

  static final RegExp _shape = RegExp(r'^([0-2]{1,3})(e?):(-?\d{1,2})$');

  String encode() => '${choices.join()}${ended ? 'e' : ''}:$delta';

  /// 「012:9」のような記録を戻す. 形が違えば null.
  static PublicDemoOneOnOneRecord? decode(String? raw) {
    if (raw == null) return null;
    final match = _shape.firstMatch(raw);
    if (match == null) return null;
    return PublicDemoOneOnOneRecord(
      [for (final unit in match.group(1)!.codeUnits) unit - 0x30],
      int.parse(match.group(3)!),
      ended: match.group(2) == 'e',
    );
  }

  /// 保存のキー（月:社員id）.
  static String keyOf(int month, String engineerId) => '$month:$engineerId';
}

class PublicDemoOneOnOneGame {
  const PublicDemoOneOnOneGame._();

  /// ゲージの最初の値.
  static const int startGauge = 50;

  /// 聞き方1回あたりのゲージの動き（合い具合×この値）.
  static const int gaugePerFit = 10;

  /// 打ち解けた（この値以上）と、人見知りでも深い話ができる.
  static const int openedGauge = 60;

  /// この値以上のゲージで話した内容は、うっすらでも本音まで届く.
  static const int trustedGauge = 70;

  /// 聞きすぎて負担になったときの満足度の増減（少し下がる）.
  static const int burdenPenalty = 2;

  /// ゲージの段階ごとの満足度の増分の割合（%）。いちばん上が従来の増分と
  /// 同じ（下回ることはあっても、従来を超えることはない）.
  static const List<({int gauge, int percent})> gainTiers = [
    (gauge: 90, percent: 100),
    (gauge: 75, percent: 75),
    (gauge: 60, percent: 50),
    (gauge: 45, percent: 25),
  ];

  static int gainPercentOf(int gauge) {
    for (final tier in gainTiers) {
      if (gauge >= tier.gauge) return tier.percent;
    }
    return 0;
  }

  /// 月末の満足度の増減: 従来の1on1の増分 × ゲージの段階。聞きすぎて
  /// 負担になったときは、増えずに少し下がる.
  static int deltaOf(PublicDemoOneOnOneRun run) {
    if (run.burdened) return -burdenPenalty;
    final base = run.subject.repeated
        ? PublicDemoSatisfaction.repeatedOneOnOneDelta
        : PublicDemoSatisfaction.oneOnOneDelta;
    return (base * gainPercentOf(run.gauge) / 100).round();
  }

  // ---------------------------------------------------------------------
  // 質問と聞き方
  // ---------------------------------------------------------------------

  /// 問いごとの3つの聞き方の並び（ボタンの位置では選べないようにする）.
  static const List<List<PublicDemoOneOnOneTopic>> _order = [
    [
      PublicDemoOneOnOneTopic.work,
      PublicDemoOneOnOneTopic.trouble,
      PublicDemoOneOnOneTopic.future,
    ],
    [
      PublicDemoOneOnOneTopic.future,
      PublicDemoOneOnOneTopic.work,
      PublicDemoOneOnOneTopic.trouble,
    ],
    [
      PublicDemoOneOnOneTopic.trouble,
      PublicDemoOneOnOneTopic.future,
      PublicDemoOneOnOneTopic.work,
    ],
  ];

  static const Map<PublicDemoOneOnOneTopic, List<(String, String)>> _wording = {
    PublicDemoOneOnOneTopic.work: [
      ('最近の仕事の様子を聞く', '「最近の仕事の様子は、どう？」'),
      ('今の仕事のやりがいを聞く', '「今の仕事で、やりがいを感じるところはある？」'),
      ('普段の一日の過ごし方を聞く', '「普段の一日は、どんな感じで過ごしてる？」'),
    ],
    PublicDemoOneOnOneTopic.trouble: [
      ('困っていることはないか聞く', '「何か困っていること、ない？」'),
      ('言いにくいことも遠慮なく、と促す', '「言いにくいことでも、遠慮なく話してほしい」'),
      ('無理していないか気づかう', '「無理してない？ 気になることがあれば聞くよ」'),
    ],
    PublicDemoOneOnOneTopic.future: [
      ('これからの希望を聞く', '「これから、どうなっていきたい？」'),
      ('1年後にやりたい仕事を聞く', '「1年後は、どんな仕事をしていたい？」'),
      ('会社への期待を聞く', '「会社に期待していること、あるかな」'),
    ],
  };

  /// [turn]問目（0〜2）の3つの聞き方.
  static List<PublicDemoOneOnOneApproach> approachesAt(int turn) {
    final index = turn.clamp(0, questionCount - 1);
    return [
      for (final topic in _order[index])
        PublicDemoOneOnOneApproach(
          topic,
          _wording[topic]![index].$1,
          _wording[topic]![index].$2,
        ),
    ];
  }

  static const int questionCount = PublicDemoOneOnOneRun.questionCount;

  // ---------------------------------------------------------------------
  // 反応
  // ---------------------------------------------------------------------

  /// 話題 [topic] を聞くことが、[subject] に合うか（-2〜+2）.
  ///
  /// - 仕事の様子: 働いている人には入りやすい。待機や、満足度が低く
  ///   それどころではない人、エンジニアの仕事が嫌な人には合わない。
  /// - 困りごと: 不満がある人・満足度が低い人は待っていた話。不満がなく
  ///   満足している人には、掘り返されて迷惑。
  /// - 将来の希望: 向上心がある人・エンジニアが嫌な人・余裕のある人は話したい。
  ///   向上心が低い人、満足度が低い人には重い。
  /// - 人見知りは、打ち解ける前（ゲージが低いうち）の深い話が苦手で、
  ///   ゲージが上がれば深い話もできる。同じ話題の聞き直しは負担.
  static int fitOf(
    PublicDemoOneOnOneSubject subject,
    PublicDemoOneOnOneTopic topic, {
    required int turn,
    required int gauge,
    required bool repeat,
  }) {
    final sat = subject.satisfaction;
    final shy = subject.sociability == PublicDemoTraitBand.low;
    var fit = 0;
    switch (topic) {
      case PublicDemoOneOnOneTopic.work:
        fit += switch (subject.situation) {
          PublicDemoOneOnOneSituation.working ||
          PublicDemoOneOnOneSituation.sales => 1,
          PublicDemoOneOnOneSituation.training => 0,
          PublicDemoOneOnOneSituation.waiting => -1,
        };
        if (sat < 40) fit -= 1;
        if (shy && turn == 0) fit += 1;
        if (subject.dislikesEngineering) fit -= 1;
      case PublicDemoOneOnOneTopic.trouble:
        // 理由がはっきりしなくても、満足度が低い人は聞いてほしがっている.
        if (subject.complaint != PublicDemoOneOnOneComplaint.none || sat < 45) {
          fit += 1;
          if (sat < 45) fit += 1;
        } else {
          fit -= 1;
          if (sat >= 70) fit -= 1;
        }
        if (shy && turn == 0 && gauge < openedGauge) fit -= 1;
        if (shy && turn > 0 && gauge >= openedGauge) fit += 1;
      case PublicDemoOneOnOneTopic.future:
        fit += switch (subject.ambition) {
          PublicDemoTraitBand.high => 1,
          PublicDemoTraitBand.medium => 0,
          PublicDemoTraitBand.low => 0,
        };
        if (subject.dislikesEngineering) fit += 1;
        if (subject.situation == PublicDemoOneOnOneSituation.training ||
            subject.situation == PublicDemoOneOnOneSituation.waiting) {
          fit += 1;
        }
        if (sat < 40) fit -= 1;
        if (sat >= 70) fit += 1;
        if (shy && turn == 0 && gauge < openedGauge) fit -= 1;
        if (shy && turn > 0 && gauge >= openedGauge) fit += 1;
    }
    if (repeat) fit -= 1;
    return fit.clamp(-2, 2);
  }

  static PublicDemoOneOnOneMood moodOf(int fit) => switch (fit) {
    2 || 1 => PublicDemoOneOnOneMood.smile,
    0 => PublicDemoOneOnOneMood.calm,
    -1 => PublicDemoOneOnOneMood.puzzled,
    _ => PublicDemoOneOnOneMood.upset,
  };

  /// この問いで分かること. 合い具合が高いほど深く、ゲージが十分に上がって
  /// いればうっすらでもはっきり分かる.
  static PublicDemoOneOnOneClarity clarityOf({
    required int fit,
    required int gaugeAfter,
  }) {
    if (fit >= 2) return PublicDemoOneOnOneClarity.clear;
    if (fit == 1) {
      return gaugeAfter >= trustedGauge
          ? PublicDemoOneOnOneClarity.clear
          : PublicDemoOneOnOneClarity.faint;
    }
    return PublicDemoOneOnOneClarity.none;
  }

  /// 選んだ聞き方（[choices]、0〜2）で1on1を進めた結果. 3問に満たなくてよい.
  static PublicDemoOneOnOneRun play(
    PublicDemoOneOnOneSubject subject,
    List<int> choices, {
    bool ended = false,
  }) {
    final turns = <PublicDemoOneOnOneTurn>[];
    final asked = <PublicDemoOneOnOneTopic>{};
    var gauge = startGauge;
    for (var i = 0; i < choices.length && i < questionCount; i++) {
      final approach = approachesAt(i)[choices[i].clamp(0, 2)];
      final repeat = asked.contains(approach.topic);
      final fit = fitOf(
        subject,
        approach.topic,
        turn: i,
        gauge: gauge,
        repeat: repeat,
      );
      final after = (gauge + fit * gaugePerFit).clamp(0, 100);
      turns.add(
        PublicDemoOneOnOneTurn(
          approach: approach,
          fit: fit,
          repeat: repeat,
          gaugeBefore: gauge,
          gaugeAfter: after,
          mood: moodOf(fit),
          reply: _reply(
            subject,
            approach.topic,
            fit,
            clarityOf(fit: fit, gaugeAfter: after),
            repeat,
          ),
          clarity: clarityOf(fit: fit, gaugeAfter: after),
        ),
      );
      asked.add(approach.topic);
      gauge = after;
    }
    return PublicDemoOneOnOneRun(
      subject: subject,
      choices: List.unmodifiable(choices),
      turns: List.unmodifiable(turns),
      gauge: gauge,
      ended: ended,
    );
  }

  // ---------------------------------------------------------------------
  // 分かったこと
  // ---------------------------------------------------------------------

  static String traitLine(
    PublicDemoTrait trait,
    PublicDemoTraitBand band,
    bool clear,
  ) => clear
      ? '${trait.label} ${band.label}・${PublicDemoTraitWords.phrase(trait, band)}'
      : '${trait.label} ${band.label}そう';

  /// いちばん引っかかっていること（満足度の計算に出てくる理由から決める）.
  static PublicDemoOneOnOneComplaint complaintOf(
    Iterable<String> satisfactionReasons, {
    bool clientRelationLow = false,
  }) {
    final reasons = satisfactionReasons.toSet();
    if (reasons.contains(PublicDemoSatisfaction.reasonWaiting)) {
      return PublicDemoOneOnOneComplaint.waiting;
    }
    if (reasons.contains(PublicDemoSatisfaction.reasonRateUnderpaid)) {
      return PublicDemoOneOnOneComplaint.underpaidRate;
    }
    if (reasons.contains(PublicDemoSatisfaction.reasonUnderused)) {
      return PublicDemoOneOnOneComplaint.underused;
    }
    if (reasons.contains(PublicDemoSatisfaction.reasonBelowMarket)) {
      return PublicDemoOneOnOneComplaint.lowSalary;
    }
    if (clientRelationLow) return PublicDemoOneOnOneComplaint.clientRelation;
    return PublicDemoOneOnOneComplaint.none;
  }

  /// 札に出す不満の一文. 理由がなくても満足度が低い人は、元気がないと出す.
  static String complaintLine(PublicDemoOneOnOneSubject subject) =>
      subject.complaint == PublicDemoOneOnOneComplaint.none &&
          subject.satisfaction < 45
      ? 'はっきりした理由はないが、元気がない'
      : subject.complaint.line;

  /// これからの希望.
  static PublicDemoOneOnOneHope hopeOf(PublicDemoOneOnOneSubject subject) {
    if (subject.homeReturnRisk) return PublicDemoOneOnOneHope.returnHome;
    if (subject.dislikesEngineering) {
      return PublicDemoOneOnOneHope.leaveEngineering;
    }
    if (subject.complaint == PublicDemoOneOnOneComplaint.underpaidRate ||
        subject.complaint == PublicDemoOneOnOneComplaint.lowSalary) {
      return PublicDemoOneOnOneHope.raise;
    }
    if (subject.ambition == PublicDemoTraitBand.high) {
      return PublicDemoOneOnOneHope.grow;
    }
    if (subject.ambition == PublicDemoTraitBand.low) {
      return PublicDemoOneOnOneHope.stable;
    }
    return subject.sociability == PublicDemoTraitBand.high
        ? PublicDemoOneOnOneHope.team
        : PublicDemoOneOnOneHope.stable;
  }

  // ---------------------------------------------------------------------
  // 一言
  // ---------------------------------------------------------------------

  static String _reply(
    PublicDemoOneOnOneSubject subject,
    PublicDemoOneOnOneTopic topic,
    int fit,
    PublicDemoOneOnOneClarity clarity,
    bool repeat,
  ) {
    final clear = clarity == PublicDemoOneOnOneClarity.clear;
    if (repeat && fit <= 0) return '「それは、さっきも話しましたけど…」';
    switch (topic) {
      case PublicDemoOneOnOneTopic.work:
        if (clear) {
          return switch (subject.patience) {
            PublicDemoTraitBand.high => '「地道な作業が続いても、最後までやり切るタイプです」',
            PublicDemoTraitBand.medium => '「忙しい時期もありますけど、なんとかこなしています」',
            PublicDemoTraitBand.low => '「正直、無理が続くとしんどくなってきます」',
          };
        }
        return switch (fit) {
          1 => '「慣れてきたところで、困ってはいないです」',
          0 => '「まあ、普通です」',
          -1 => '「仕事の話…ですか。うーん」',
          _ => '「今は、仕事の話をする気分じゃなくて…」',
        };
      case PublicDemoOneOnOneTopic.trouble:
        if (clear) {
          return switch (subject.complaint) {
            PublicDemoOneOnOneComplaint.none =>
              subject.satisfaction < 45
                  ? '「うまく言えないんですけど、なんとなく調子が出なくて…」'
                  : '「特に困っていることはないです。ありがとうございます」',
            PublicDemoOneOnOneComplaint.waiting => '「実は、待機が長くて焦っています…」',
            PublicDemoOneOnOneComplaint.underpaidRate =>
              '「単価のわりに、給料が見合っていない気がしていて…」',
            PublicDemoOneOnOneComplaint.underused => '「今の現場だと、正直、物足りないんです」',
            PublicDemoOneOnOneComplaint.lowSalary =>
              '「給料が、周りの相場より低いのが気になっていて…」',
            PublicDemoOneOnOneComplaint.clientRelation =>
              '「客先との関係が、ちょっとぎくしゃくしていて…」',
          };
        }
        return switch (fit) {
          1 => '「うーん…ちょっと気になることは、あるかもしれません」',
          0 => '「いえ、大丈夫です」',
          -1 => '「…特に、ないです」',
          _ => '「いきなりそんなこと聞かれても…困ります」',
        };
      case PublicDemoOneOnOneTopic.future:
        if (clear) {
          return switch (hopeOf(subject)) {
            PublicDemoOneOnOneHope.leaveEngineering =>
              '「実は、エンジニア以外の道も考えているんです」',
            PublicDemoOneOnOneHope.raise => '「頑張った分は、お給料や単価で報われたいです」',
            PublicDemoOneOnOneHope.grow => '「もっと難しい案件や研修で、力をつけたいです」',
            PublicDemoOneOnOneHope.stable => '「今の現場で、安定して長く働けたら嬉しいです」',
            PublicDemoOneOnOneHope.team => '「人と関わる、チームで動く仕事がしたいです」',
            PublicDemoOneOnOneHope.returnHome =>
              '「実は、母国に戻って働くことも、考えているんです」',
          };
        }
        return switch (fit) {
          1 => '「そうですね…もう少し成長したい、とは思います」',
          0 => '「まだ、あまり考えたことがなくて」',
          -1 => '「将来…ですか。今はまだ、わからないです」',
          _ => '「そこまで先のことは、今は考えられません」',
        };
    }
  }
}
