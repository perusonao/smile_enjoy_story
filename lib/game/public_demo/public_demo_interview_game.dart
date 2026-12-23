import 'public_demo_client_book.dart';
import 'public_demo_employee_traits.dart';
import 'public_demo_interview_judgement.dart';
import 'public_demo_return_day.dart';
import 'public_demo_rng.dart';

/// 面談ミニゲーム（Owner決定 2026-12-17）: 3問を繰り返す.
///
/// 1. 相手の担当が質問する（上位会社面談は経歴・人柄、客先面談は現場寄り）.
/// 2. 同席していれば、営業としての振る舞いを選ぶ（補足する／期待値を調整する
///    ／本人に任せる）。同席していなければ、本人がそのまま答える.
/// 3. 社員が答える。選んだ振る舞いで手応えゲージが上下し、担当の表情と
///    一言で反応する。3問目のあと、ゲージが合否ライン以上なら合格.
///
/// 合否は (runSeed, 月, 社員, 案件, 面談の段階) と選んだ振る舞いだけで決まる.
/// 選び方を誤らなければ、これまでの見込み（[PublicDemoOfferFit.stepRate] など）
/// と同じ確率で通る。誤ると見込みが下がる.
enum PublicDemoInterviewMove {
  support('補足する', '詰まる質問向け（答えられる質問は減点）'),
  adjust('期待値を調整する', '無難に通す。2回目から単価が下がる'),
  leave('本人に任せる', '答えられる質問向け（詰まる質問は減点）');

  const PublicDemoInterviewMove(this.label, this.hint);

  final String label;

  /// 選ぶ前に読める、使いどころと代償の1行.
  final String hint;
}

/// 担当の表情.
enum PublicDemoInterviewMood { pleased, neutral, doubtful }

/// 面談の質問1つ.
class PublicDemoInterviewQuestion {
  const PublicDemoInterviewQuestion({
    required this.id,
    required this.text,
    required this.trait,
    required this.strongAnswer,
    required this.weakAnswer,
  });

  final String id;
  final String text;

  /// 答えやすさを決めるパラメータ（高なら答えられる、低なら詰まる）.
  final PublicDemoTrait trait;
  final String strongAnswer;
  final String weakAnswer;
}

/// 1問の結果（画面で順に見せる）.
class PublicDemoInterviewTurn {
  const PublicDemoInterviewTurn({
    required this.question,
    required this.strong,
    required this.move,
    required this.presidentLine,
    required this.answer,
    required this.gaugeBefore,
    required this.gaugeAfter,
    required this.mood,
    required this.reaction,
  });

  final PublicDemoInterviewQuestion question;

  /// 本人が答えられる質問か（顔つきで分かる）.
  final bool strong;
  final PublicDemoInterviewMove move;

  /// 社長（営業）のひとこと。本人に任せたときは null.
  final String? presidentLine;

  /// 社員の答え.
  final String answer;
  final int gaugeBefore;
  final int gaugeAfter;
  final PublicDemoInterviewMood mood;

  /// 担当の一言.
  final String reaction;

  int get delta => gaugeAfter - gaugeBefore;
}

/// ここまでの経過（[PublicDemoInterviewPlan.play] の結果）.
class PublicDemoInterviewRun {
  const PublicDemoInterviewRun({
    required this.plan,
    required this.turns,
    required this.gauge,
    required this.effectiveRate,
    required this.rateLowered,
  });

  final PublicDemoInterviewPlan plan;
  final List<PublicDemoInterviewTurn> turns;

  /// 今の手応え（0〜100）.
  final int gauge;

  /// 振る舞いを反映した合格率（%）.
  final int effectiveRate;

  /// 期待値を下げすぎた（受注すると単価が1段下がる）.
  final bool rateLowered;

  bool get finished => turns.length >= plan.questions.length;

  /// 合否（3問目まで終わっていなければ null）.
  bool? get passed =>
      finished ? !plan.probed && effectiveRate > plan.roll : null;

  /// 同席していれば補足できた場面（同席なしのとき、本人が詰まった最初の質問）.
  ///
  /// 本人重視型の相手は補足を嫌がるので、不合格のときも同席を勧めない
  /// （助言を相手のタイプと矛盾させない。2026-12-22）。同席を勧めた面談
  /// （[PublicDemoAttendFit.attend]）でだけ出す.
  PublicDemoInterviewQuestion? get missedSupport {
    if (plan.attended || !plan.partner) return null;
    if (plan.interviewerType == PublicDemoInterviewerType.handsOn) return null;
    // 同席を勧めた面談でだけ「同席していれば」と言う。本人だけ向き・
    // どちらでもの面談で言うと、勧めの1行（同席の有無で差はない等）と
    // 食い違う（2026-12-23）.
    if (plan.advice.fit != PublicDemoAttendFit.attend) return null;
    for (var i = 0; i < plan.questions.length; i++) {
      if (!plan.strong[i]) return plan.questions[i];
    }
    return null;
  }
}

/// 1回の面談（上位会社面談または客先面談）の組み立て.
class PublicDemoInterviewPlan {
  const PublicDemoInterviewPlan({
    required this.engineerName,
    required this.partner,
    required this.attended,
    required this.questions,
    required this.strong,
    required this.baseRate,
    required this.roll,
    required this.probed,
    required this.prefersAlone,
    this.weakCount = 0,
    this.formatAloneAdjust = 0,
    this.attendTilt = 0,
    this.interviewerType = PublicDemoInterviewerType.standard,
    this.strictness = PublicDemoInterviewStrictness.normal,
    this.interviewerId = clientInterviewerId,
    this.format = PublicDemoInterviewFormat.inPerson,
  });

  /// 客先の現場リーダー（絵のない顔で、口の形で表情を見せる）.
  static const String clientInterviewerId = 'interviewer-end-client';

  /// 質問する人（上位会社面談は取引先の担当の顔、客先面談は現場リーダー）.
  final String interviewerId;

  /// 帰社日（2026-12-17）: 面談の形式（案件の勤務形態で決まる）。上位会社
  /// 面談では、同席の補足の効き方と、本人だけのときの表情の伝わり方が変わる.
  final PublicDemoInterviewFormat format;

  /// 同席判断（2026-12-21）: 上位会社の担当のタイプと、案件の厳しさ.
  final PublicDemoInterviewerType interviewerType;
  final PublicDemoInterviewStrictness strictness;

  /// 詰まる質問の数（本人だけで受けるとき、1問ごとに合格率が下がる）.
  final int weakCount;

  /// 本人だけで受けるときの、面談形式による合格率の増減（%）.
  final int formatAloneAdjust;

  /// 同席が有利な点数: 同席して最善の振る舞いをしたときの合格率 − 本人だけで
  /// 受けたときの合格率（上位会社面談。[build] が判定と同じ計算で求める）.
  final int attendTilt;

  /// 同席の向き不向きと、有利・不利の材料（同席シートと結果で開示する）.
  /// 勧めは判定と同じ合格率の差（[attendTilt]）から決める.
  PublicDemoAttendAdvice get advice => PublicDemoAttendAdvice.build(
    type: interviewerType,
    strictness: strictness,
    prefersAlone: prefersAlone,
    tilt: attendTilt,
    weakCount: weakCount,
    formatAloneAdjust: formatAloneAdjust,
  );

  /// 合否の理由（結果で開示）: 勧めた理由と同じ1行. 勧め（同席／本人だけ）に
  /// 沿った受け方なら有利、逆なら不利として出す.
  List<PublicDemoInterviewFactor> get reasonFactors {
    if (!partner) {
      return [
        if (strictness != PublicDemoInterviewStrictness.normal)
          PublicDemoInterviewFactor(
            '客先の現場は${strictness.label}。${strictness.note}',
            good: strictness == PublicDemoInterviewStrictness.easy,
          ),
      ];
    }
    final advice = this.advice;
    return [
      PublicDemoInterviewFactor(
        advice.headline,
        good:
            advice.fit == PublicDemoAttendFit.either ||
            (advice.fit == PublicDemoAttendFit.attend) == attended,
      ),
    ];
  }

  String get interviewerLabel => partner ? '上位会社の担当' : '客先の現場リーダー';

  /// 合否ライン（手応え）.
  static const int passLine = 60;

  /// 始まりの手応え.
  static const int startGauge = 50;

  /// 答えられる質問に口を挟む（本人が答えられないと見られる）.
  static const int strongSupportPenalty = 6;

  /// 答えられる質問で期待値を下げる.
  static const int strongAdjustPenalty = 4;

  /// 詰まる質問を本人に任せきる.
  static const int weakLeavePenalty = 10;

  /// 2回目からの補足（補足しすぎ）.
  static const int overSupportPenalty = 6;

  /// 本人だけで受ける方が向いている人に同席すると下がる分.
  static const int preferAloneAttendPenalty = 4;

  /// 本人だけで受ける方が向いている人が一人で受けると上がる分（同席の見込み
  /// からの差）.
  static const int preferAloneBonus = 4;

  /// 本人だけで受けるとき、詰まる質問1問ごとに下がる分（補足がないため）.
  /// 2026-12-17: 一律の減点（見込み−18）をやめ、その人が詰まる質問の数で
  /// 決める。詰まる質問がない人は、同席しなくても下がらない.
  static const int aloneWeakPenalty = 5;

  /// 期待値の調整は1回まで。2回目からは、受注すると単価が1段下がる.
  static const int freeAdjustments = 1;

  final String engineerName;

  /// 上位会社面談（false なら客先面談）.
  final bool partner;

  /// 社長が同席して振る舞いを選ぶ.
  final bool attended;
  final List<PublicDemoInterviewQuestion> questions;
  final List<bool> strong;

  /// 振る舞いを入れる前の合格率（%）.
  final int baseRate;

  /// 運（0〜99）。合格率がこれより大きければ合格.
  final int roll;

  /// 盛った経歴を突っ込まれる（1問目で必ず見送りになる）.
  final bool probed;

  /// 本人だけで受ける方が向いている（社交性・提案力・交渉力のうち2つ以上が高）.
  final bool prefersAlone;

  /// 社交性・提案力・交渉力のうち2つ以上が高い人は、本人だけで受ける方が
  /// 向いている.
  static bool prefersAloneFor(PublicDemoEmployeeTraits traits) =>
      [
        PublicDemoTrait.sociability,
        PublicDemoTrait.proposal,
        PublicDemoTrait.negotiation,
      ].where((t) => traits.bandOf(t) == PublicDemoTraitBand.high).length >=
      2;

  /// 上位会社面談の運（0〜99）。客先とは別の運.
  static int partnerRollFor({
    required int runSeed,
    required int month,
    required String engineerId,
    required String projectId,
  }) => PublicDemoRng.random(
    runSeed: runSeed,
    month: month,
    namespace: PublicDemoRngNamespace.clientBook,
    identifier: 'interview:$engineerId:$projectId:partner',
  ).nextInt(100);

  /// 上位会社面談のあとの手応え（0〜100）を、最終の合格率 [partnerScore] と
  /// 運 [roll] から戻す（[play] の最終の手応えと一致する）。セーブには手応え
  /// そのものを持たず、保存済みの点から求める.
  static int partnerGaugeFromScore({
    required int partnerScore,
    required int roll,
  }) => (passLine + (partnerScore - roll - 0.5) / 2).clamp(0, 100).floor();

  /// 客先面談の合格率の補正（%）。上位面談の手応えが [clientBonusPivot] を
  /// 超えた分だけ通りやすく、下回る（ぎりぎり合格）と通りにくい。合格した
  /// 手応えの平均が基準なので、全体の合格率は大きく動かない.
  static int clientBonusFor(int gauge) =>
      ((gauge - clientBonusPivot) / clientBonusDivisor).round().clamp(
        -clientBonusLimit,
        clientBonusLimit,
      );

  static const int clientBonusPivot = 78;
  static const int clientBonusDivisor = 3;
  static const int clientBonusLimit = 8;

  /// 帳簿の案件の面談を組み立てる。上位会社面談は、同席の最善と本人だけの
  /// 合格率を同じ計算で求めて、勧め（[advice]）の傾きにする.
  factory PublicDemoInterviewPlan.build({
    required int runSeed,
    required int month,
    required String engineerId,
    required String engineerName,
    required String projectId,
    required PublicDemoOfferFit fit,
    required PublicDemoEmployeeTraits traits,
    required bool partner,
    required bool attended,
    required bool probed,
    PublicDemoInterviewFormat? format,
    int? partnerScore,
  }) {
    PublicDemoInterviewPlan one(bool withAttended) =>
        PublicDemoInterviewPlan._build(
          runSeed: runSeed,
          month: month,
          engineerId: engineerId,
          engineerName: engineerName,
          projectId: projectId,
          fit: fit,
          traits: traits,
          partner: partner,
          attended: withAttended,
          probed: probed,
          format: format,
          partnerScore: partnerScore,
        );
    final plan = one(attended);
    if (!partner) return plan;
    final attendedPlan = attended ? plan : one(true);
    final alonePlan = attended ? one(false) : plan;
    final attendRate = attendedPlan.play(attendedPlan.bestMoves).effectiveRate;
    final aloneRate = alonePlan.play(alonePlan.autoMoves).effectiveRate;
    return plan._withAdvice(
      attendTilt: attendRate - aloneRate,
      weakCount: plan.strong.where((s) => !s).length,
      formatAloneAdjust: plan.format.aloneAdjustment(
        traits.bandOf(PublicDemoTrait.sociability),
      ),
    );
  }

  PublicDemoInterviewPlan _withAdvice({
    required int attendTilt,
    required int weakCount,
    required int formatAloneAdjust,
  }) => PublicDemoInterviewPlan(
    engineerName: engineerName,
    partner: partner,
    attended: attended,
    questions: questions,
    strong: strong,
    baseRate: baseRate,
    roll: roll,
    probed: probed,
    prefersAlone: prefersAlone,
    weakCount: weakCount,
    formatAloneAdjust: formatAloneAdjust,
    attendTilt: attendTilt,
    interviewerType: interviewerType,
    strictness: strictness,
    interviewerId: interviewerId,
    format: format,
  );

  factory PublicDemoInterviewPlan._build({
    required int runSeed,
    required int month,
    required String engineerId,
    required String engineerName,
    required String projectId,
    required PublicDemoOfferFit fit,
    required PublicDemoEmployeeTraits traits,
    required bool partner,
    required bool attended,
    required bool probed,
    PublicDemoInterviewFormat? format,
    int? partnerScore,
  }) {
    final aloneSuited = prefersAloneFor(traits);
    final type = PublicDemoInterviewerType.forClient(
      PublicDemoClientBook.parseId(projectId)?.clientId,
    );
    final strict = PublicDemoInterviewStrictness.of(fit.stepRate);
    final shape =
        format ??
        PublicDemoInterviewFormat.forProject(
          runSeed: runSeed,
          projectId: projectId,
        );
    final withPresident = partner && attended;
    final step = partner ? 'partner' : 'client';
    // 合否の運は、これまでの面談（[PublicDemoClientBook.rollStep]）と同じ.
    final roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.clientBook,
      identifier: 'interview:$engineerId:$projectId:$step',
    ).nextInt(100);
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.clientBook,
      identifier: 'interview-game:$engineerId:$projectId:$step',
    );
    final language = PublicDemoClientBook.languageLabel(fit.language);
    final pool = [
      ...(partner ? _partnerPool(language) : _clientPool(language)),
    ];
    final picked = <PublicDemoInterviewQuestion>[];
    if (partner && probed) picked.add(_probeQuestion);
    while (picked.length < 3 && pool.isNotEmpty) {
      picked.add(pool.removeAt(random.nextInt(pool.length)));
    }
    final strong = [
      for (final q in picked)
        if (identical(q, _probeQuestion))
          false
        else
          switch (traits.bandOf(q.trait)) {
            PublicDemoTraitBand.high => true,
            PublicDemoTraitBand.low => false,
            PublicDemoTraitBand.medium => random.nextInt(100) < 50,
          },
    ];
    final int base;
    if (!partner) {
      // 客先面談は社長が同席できない場。上位会社面談に同席したかどうかで
      // 変わらない.
      // 2026-12-19: 客先の結果は、上位会社面談の手応えが高いほど通りやすい
      // （[partnerScore] は上位面談の最終の合格率。セーブ済みの点から戻せる）.
      // 客先の合格率は5〜95%（セーブが受け付ける範囲）に収める.
      base =
          (fit.clientStepRate +
                  (partnerScore == null
                      ? 0
                      : clientBonusFor(
                          partnerGaugeFromScore(
                            partnerScore: partnerScore,
                            roll: partnerRollFor(
                              runSeed: runSeed,
                              month: month,
                              engineerId: engineerId,
                              projectId: projectId,
                            ),
                          ),
                        )))
              .clamp(5, 95);
    } else if (withPresident) {
      base =
          (aloneSuited
              ? fit.stepRate - preferAloneAttendPenalty
              : fit.stepRate) +
          type.attendAdjust +
          strict.attendAdjust;
    } else {
      base =
          (aloneSuited
              ? fit.stepRate + preferAloneBonus
              : fit.stepRate -
                    strict.aloneWeakPenalty * strong.where((s) => !s).length) +
          type.aloneAdjust +
          shape.aloneAdjustment(traits.bandOf(PublicDemoTrait.sociability));
    }
    return PublicDemoInterviewPlan(
      engineerName: engineerName,
      partner: partner,
      attended: withPresident,
      questions: List.unmodifiable(picked),
      strong: List.unmodifiable(strong),
      baseRate: base.clamp(1, 99),
      roll: roll,
      probed: partner && probed,
      prefersAlone: aloneSuited,
      interviewerType: partner ? type : PublicDemoInterviewerType.standard,
      strictness: strict,
      format: shape,
      interviewerId: partner
          ? PublicDemoClientBook.parseId(projectId)?.clientId ??
                clientInterviewerId
          : clientInterviewerId,
    );
  }

  /// 同席しないときの流れ（本人がそのまま答える）.
  List<PublicDemoInterviewMove> get autoMoves => [
    for (final _ in questions) PublicDemoInterviewMove.leave,
  ];

  /// 一番よい振る舞い（答えられる質問は任せる、詰まる質問は補足→期待値調整→
  /// 補足）。ボットと検証に使う.
  List<PublicDemoInterviewMove> get bestMoves {
    var weakSeen = 0;
    return [
      for (var i = 0; i < questions.length; i++)
        if (strong[i])
          PublicDemoInterviewMove.leave
        else
          switch (weakSeen++) {
            1 => PublicDemoInterviewMove.adjust,
            _ => PublicDemoInterviewMove.support,
          },
    ];
  }

  /// [moves]（途中まででもよい）を選んだときの経過. 同席していなければ
  /// 中身は見ず、長さの分だけ本人がそのまま答える.
  PublicDemoInterviewRun play(List<PublicDemoInterviewMove> moves) {
    final used = attended ? moves : autoMoves;
    final count = moves.length.clamp(0, questions.length);
    // 運の分（振る舞いを入れない最終の手応え − 始まり）を3問に配る。
    // よい答えの問いは上がり、詰まった問いは下がる。最後の問いで残りを
    // 合わせるので、3問目のあとの手応えは必ず合否と一致する.
    final luck = (passLine - startGauge) + (baseRate - roll - 0.5) / 2;
    final n = questions.length;
    var luckUsed = 0.0;
    // 盛った経歴を突っ込まれたら、1問目で大きく下がる（必ず見送り）.
    final probeDrop = probed ? (luck - 2).clamp(0, 200) + 8 : 0.0;
    var gauge = startGauge.toDouble();
    var choiceTotal = 0;
    var supports = 0;
    var adjusts = 0;
    var rateLowered = false;
    final turns = <PublicDemoInterviewTurn>[];
    for (var i = 0; i < count; i++) {
      final question = questions[i];
      final isStrong = strong[i];
      final move = used[i];
      var choice = 0;
      var overSupport = false;
      var overAdjust = false;
      if (attended) {
        switch (move) {
          case PublicDemoInterviewMove.support:
            if (isStrong) choice -= strongSupportPenalty;
            // 帰社日（2026-12-17）: 補足はオンラインだと伝わりにくく、
            // 対面だと表情ごと伝わる（上位会社面談だけ）.
            if (partner) {
              choice += format.supportEffect;
              // 同席判断（2026-12-21）: 担当のタイプと案件の厳しさで、補足の
              // 効き方が変わる.
              choice += interviewerType.supportExtra + strictness.supportBonus;
            }
            if (supports > 0) {
              choice -= overSupportPenalty;
              overSupport = true;
            }
            supports++;
          case PublicDemoInterviewMove.adjust:
            if (isStrong) choice -= strongAdjustPenalty;
            if (adjusts >= freeAdjustments) {
              rateLowered = true;
              overAdjust = true;
            }
            adjusts++;
          case PublicDemoInterviewMove.leave:
            if (!isStrong) choice -= weakLeavePenalty;
        }
      }
      choiceTotal += choice;
      final before = gauge;
      final isProbe = probed && i == 0;
      // 社員がよい答えを返せたか（答えられる質問を任せた、詰まる質問を
      // 補足・調整で支えた）.
      final good =
          !isProbe &&
          (attended
              ? switch (move) {
                  PublicDemoInterviewMove.leave => isStrong,
                  PublicDemoInterviewMove.support => !isStrong,
                  PublicDemoInterviewMove.adjust => true,
                }
              : isStrong);
      final share = i == n - 1 ? luck - luckUsed : luck / n + (good ? 4 : -4);
      luckUsed += share;
      gauge += share + choice / 2 - (isProbe ? probeDrop : 0);
      final shownBefore = before.clamp(0, 100).floor();
      final shownAfter = gauge.clamp(0, 100).floor();
      final delta = gauge - before;
      final mood = isProbe || overSupport
          ? PublicDemoInterviewMood.doubtful
          : good
          ? (delta >= 2
                ? PublicDemoInterviewMood.pleased
                : PublicDemoInterviewMood.neutral)
          : (delta <= -2
                ? PublicDemoInterviewMood.doubtful
                : PublicDemoInterviewMood.neutral);
      turns.add(
        PublicDemoInterviewTurn(
          question: question,
          strong: isStrong,
          move: move,
          presidentLine: attended ? _presidentLine(move, isStrong) : null,
          answer: _answer(question, move, isStrong, attended: attended),
          gaugeBefore: shownBefore,
          gaugeAfter: shownAfter,
          mood: mood,
          reaction: isProbe
              ? 'スキルシートの内容と、少し合わないですね…。'
              : overSupport
              ? '社長さんではなく、ご本人に伺っています。'
              : overAdjust
              ? 'その条件なら、単価は少し下げさせてください。'
              : _reaction(mood, partner: partner, index: i),
        ),
      );
    }
    return PublicDemoInterviewRun(
      plan: this,
      turns: List.unmodifiable(turns),
      gauge: gauge.clamp(0, 100).floor(),
      effectiveRate: (baseRate + choiceTotal).clamp(0, 99),
      rateLowered: rateLowered,
    );
  }

  String? _presidentLine(PublicDemoInterviewMove move, bool strong) =>
      switch (move) {
        PublicDemoInterviewMove.support =>
          strong
              ? '補足しますと、$engineerNameはそこが得意でして…'
              : '補足します。前の現場でも、そこは任されていました',
        PublicDemoInterviewMove.adjust => '最初は先輩の方と組ませていただければ、すぐ慣れます',
        PublicDemoInterviewMove.leave => null,
      };

  String _answer(
    PublicDemoInterviewQuestion question,
    PublicDemoInterviewMove move,
    bool strong, {
    required bool attended,
  }) {
    if (!attended) return strong ? question.strongAnswer : question.weakAnswer;
    return switch (move) {
      PublicDemoInterviewMove.leave =>
        strong ? question.strongAnswer : question.weakAnswer,
      PublicDemoInterviewMove.support =>
        strong ? 'はい…社長の言ったとおりです。' : question.strongAnswer,
      PublicDemoInterviewMove.adjust =>
        strong ? question.strongAnswer : '分からない所は、早めに相談して進めます。',
    };
  }

  static String _reaction(
    PublicDemoInterviewMood mood, {
    required bool partner,
    required int index,
  }) {
    final lines = switch (mood) {
      PublicDemoInterviewMood.pleased =>
        partner
            ? const ['なるほど、頼もしいですね。', '話が分かりやすいです。', 'それなら安心して出せます。']
            : const ['現場でも任せられそうです。', 'うちのチームに合いそうです。', 'いいですね、助かります。'],
      PublicDemoInterviewMood.neutral => const [
        'ふむ、分かりました。',
        'なるほど。',
        '承知しました。',
      ],
      PublicDemoInterviewMood.doubtful =>
        partner
            ? const ['うーん、少し不安ですね。', 'もう少し具体的に聞きたいです。', '経験が足りないかもしれません。']
            : const ['現場だと、少し厳しいかも…。', 'それだと困る場面がありそうです。', 'うーん、どうでしょう。'],
    };
    return lines[index % lines.length];
  }

  static const PublicDemoInterviewQuestion _probeQuestion =
      PublicDemoInterviewQuestion(
        id: 'probe',
        text: 'スキルシートの最初の案件、具体的に何をされていましたか？',
        trait: PublicDemoTrait.techDev,
        strongAnswer: 'その…そこは、ええと…。',
        weakAnswer: 'その…そこは、ええと…。',
      );

  /// 上位会社の担当の質問（経歴・人柄）.
  static List<PublicDemoInterviewQuestion> _partnerPool(String language) => [
    PublicDemoInterviewQuestion(
      id: 'career',
      text: 'これまで一番長く担当した仕事は？',
      trait: PublicDemoTrait.techDev,
      strongAnswer: '$languageの業務システムを、設計からテストまで担当しました。',
      weakAnswer: 'ええと…いろいろ担当しましたが、一番長いのは…。',
    ),
    const PublicDemoInterviewQuestion(
      id: 'team',
      text: 'チームでは、どんな役割が多いですか？',
      trait: PublicDemoTrait.sociability,
      strongAnswer: '周りに声をかけて、進み具合をまとめる役が多いです。',
      weakAnswer: '言われたことを、黙々と進めることが多いです…。',
    ),
    const PublicDemoInterviewQuestion(
      id: 'learn',
      text: '経験のない技術が出てきたら、どうしますか？',
      trait: PublicDemoTrait.ambition,
      strongAnswer: '自分で調べて小さく試し、分からない所は早めに聞きます。',
      weakAnswer: 'その時は…教えてもらいながら、やると思います。',
    ),
    const PublicDemoInterviewQuestion(
      id: 'pitch',
      text: 'ご自身の強みを、一言でお願いします。',
      trait: PublicDemoTrait.proposal,
      strongAnswer: '手を動かしながら、改善の提案もできるところです。',
      weakAnswer: '強み、ですか…。真面目なところ、でしょうか。',
    ),
    const PublicDemoInterviewQuestion(
      id: 'term',
      text: '長く腰を据えて入れそうですか？',
      trait: PublicDemoTrait.patience,
      strongAnswer: 'はい。一つの現場で、じっくりやりたいです。',
      weakAnswer: '期間は…まだ、考え中です。',
    ),
  ];

  /// 客先の現場リーダーの質問（現場寄り）.
  static List<PublicDemoInterviewQuestion> _clientPool(String language) => [
    const PublicDemoInterviewQuestion(
      id: 'trouble',
      text: '本番で障害が起きたら、まず何をしますか？',
      trait: PublicDemoTrait.techOps,
      strongAnswer: 'まず影響の範囲を確かめて、すぐ報告します。',
      weakAnswer: 'まずは…原因を探します。たぶん。',
    ),
    PublicDemoInterviewQuestion(
      id: 'review',
      text: '$languageのレビューで指摘されたら、どう直しますか？',
      trait: PublicDemoTrait.techDev,
      strongAnswer: '意図を確かめてから直し、同じ指摘が出ないようメモします。',
      weakAnswer: '言われたとおりに、直します…。',
    ),
    const PublicDemoInterviewQuestion(
      id: 'infra',
      text: 'サーバーやクラウドの作業もできますか？',
      trait: PublicDemoTrait.techInfra,
      strongAnswer: '環境作りも、ひととおりできます。',
      weakAnswer: 'そこは、あまり触ったことがなくて…。',
    ),
    const PublicDemoInterviewQuestion(
      id: 'deadline',
      text: '締め切り前に作業があふれたら、どうしますか？',
      trait: PublicDemoTrait.patience,
      strongAnswer: '優先順位を相談して、落ち着いて片付けます。',
      weakAnswer: '…頑張ります、としか。',
    ),
    const PublicDemoInterviewQuestion(
      id: 'standup',
      text: '朝会では、進み具合をどう伝えますか？',
      trait: PublicDemoTrait.sociability,
      strongAnswer: '昨日の結果、今日やること、困っている点を短く伝えます。',
      weakAnswer: 'えっと、やったことを順番に話します。',
    ),
  ];
}
