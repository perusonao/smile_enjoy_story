import 'public_demo_month_label.dart';
import 'dart:math';

import 'public_demo_employee_traits.dart';
import 'public_demo_rng.dart';

/// 育成とエピソード（Owner決定 2026-12-18、パワプロ・ファイプロ風の第2弾）.
///
/// 社員のパラメータは (runSeed, 社員id) から決まる「元の帯」に、育成で貯めた
/// **成長ポイント**を足して見る。ポイントはパラメータごとに100で1段（低→中→高）。
/// セーブに残すのは成長ポイント・出来事・方針だけで、**空なら何も書かない**
/// （前のセーブはそのまま読め、再保存してもバイト一致）。
///
/// ボット（経済検証）は何も選ばないので、育成を始めない限りゲームの数字は
/// 変わらない。

/// 1段に要る成長ポイント.
const int publicDemoGrowthStepPoints = 100;

/// 帯 → 0（低）・1（中）・2（高）.
int publicDemoBandIndex(PublicDemoTraitBand band) => switch (band) {
  PublicDemoTraitBand.low => 0,
  PublicDemoTraitBand.medium => 1,
  PublicDemoTraitBand.high => 2,
};

PublicDemoTraitBand publicDemoBandOfIndex(int index) =>
    PublicDemoTraitBand.values.firstWhere(
      (band) => publicDemoBandIndex(band) == index.clamp(0, 2),
    );

/// 帯 → ランク（高=A・中=B・低=C）.
String publicDemoBandLetter(PublicDemoTraitBand band) => switch (band) {
  PublicDemoTraitBand.high => 'A',
  PublicDemoTraitBand.medium => 'B',
  PublicDemoTraitBand.low => 'C',
};

/// 成長ポイントを足した後の帯と、次の段までの進み具合.
class PublicDemoGrowthView {
  const PublicDemoGrowthView({
    required this.base,
    required this.points,
    required this.band,
    required this.progress,
    required this.maxed,
  });

  /// 元の帯（採用時に決まっていた値）.
  final PublicDemoTraitBand base;

  /// 貯めた成長ポイント（元の帯の範囲に収めた値）.
  final int points;

  /// 今の帯.
  final PublicDemoTraitBand band;

  /// 次の段までの進み（0〜99）。最上段なら0.
  final int progress;

  /// これ以上は伸びない（高に届いている）.
  final bool maxed;

  /// 元より上がった段数（下がったときは負）.
  int get steps => publicDemoBandIndex(band) - publicDemoBandIndex(base);

  /// 次の段まであと何ポイントか（最上段は0）.
  int get toNext => maxed ? 0 : publicDemoGrowthStepPoints - progress;
}

class PublicDemoGrowth {
  const PublicDemoGrowth._();

  /// [base] の人が持てる成長ポイントの下限（低より下へは落ちない）.
  static int minPointsFor(PublicDemoTraitBand base) =>
      -publicDemoBandIndex(base) * publicDemoGrowthStepPoints;

  /// 同じく上限（高に届いたところが上限）.
  static int maxPointsFor(PublicDemoTraitBand base) =>
      (2 - publicDemoBandIndex(base)) * publicDemoGrowthStepPoints;

  static int clampPoints(PublicDemoTraitBand base, int points) =>
      points.clamp(minPointsFor(base), maxPointsFor(base));

  static PublicDemoGrowthView view(PublicDemoTraitBand base, int points) {
    final clamped = clampPoints(base, points);
    final steps = (clamped / publicDemoGrowthStepPoints).floor();
    final band = publicDemoBandOfIndex(publicDemoBandIndex(base) + steps);
    final maxed = band == PublicDemoTraitBand.high;
    return PublicDemoGrowthView(
      base: base,
      points: clamped,
      band: band,
      progress: maxed ? 0 : clamped - steps * publicDemoGrowthStepPoints,
      maxed: maxed,
    );
  }
}

/// 元の帯に成長ポイントを足した「今の帯」のパラメータ.
extension PublicDemoGrownTraits on PublicDemoEmployeeTraits {
  PublicDemoEmployeeTraits grown(Map<PublicDemoTrait, int>? points) {
    if (points == null || points.isEmpty) return this;
    final next = {...bands};
    for (final entry in points.entries) {
      next[entry.key] = PublicDemoGrowth.view(
        bandOf(entry.key),
        entry.value,
      ).band;
    }
    return PublicDemoEmployeeTraits(
      bands: Map.unmodifiable(next),
      dislikesEngineering: dislikesEngineering,
    );
  }
}

/// 隠れステータス（ゲーム発展国++風）: 本人にも会社にも見えない素質.
/// 育成を重ねたり、出来事で素顔が出たりすると分かる.
enum PublicDemoHiddenStat {
  talent('素質'),
  mentoring('指導力');

  const PublicDemoHiddenStat(this.label);

  final String label;

  static PublicDemoHiddenStat? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

enum PublicDemoHiddenLevel { high, normal, low }

class PublicDemoHidden {
  const PublicDemoHidden._();

  /// (runSeed, 社員id) から決まる値。創業メンバーは固定.
  static PublicDemoHiddenLevel levelOf({
    required int runSeed,
    required String engineerId,
    required PublicDemoHiddenStat stat,
  }) {
    if (engineerId == 'eng-01') {
      return stat == PublicDemoHiddenStat.mentoring
          ? PublicDemoHiddenLevel.high
          : PublicDemoHiddenLevel.normal;
    }
    if (engineerId == 'eng-02') {
      return stat == PublicDemoHiddenStat.talent
          ? PublicDemoHiddenLevel.high
          : PublicDemoHiddenLevel.normal;
    }
    final roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: 0,
      namespace: PublicDemoRngNamespace.nurture,
      identifier: 'hidden:${stat.name}:$engineerId',
    ).nextInt(100);
    return roll < 20
        ? PublicDemoHiddenLevel.high
        : roll < 80
        ? PublicDemoHiddenLevel.normal
        : PublicDemoHiddenLevel.low;
  }

  static String phrase(PublicDemoHiddenStat stat, PublicDemoHiddenLevel level) =>
      switch ((stat, level)) {
        (PublicDemoHiddenStat.talent, PublicDemoHiddenLevel.high) =>
          '大器の素質（伸びが速い）',
        (PublicDemoHiddenStat.talent, PublicDemoHiddenLevel.normal) =>
          'ふつうの素質',
        (PublicDemoHiddenStat.talent, PublicDemoHiddenLevel.low) =>
          'コツコツ型（伸びはゆっくり）',
        (PublicDemoHiddenStat.mentoring, PublicDemoHiddenLevel.high) =>
          '教え上手（教わる人が伸びる）',
        (PublicDemoHiddenStat.mentoring, PublicDemoHiddenLevel.normal) =>
          '人並みに教えられる',
        (PublicDemoHiddenStat.mentoring, PublicDemoHiddenLevel.low) =>
          '教えるのは苦手',
      };

  /// 成長ポイントにかかる倍率（素質）.
  static double talentFactor(PublicDemoHiddenLevel level) => switch (level) {
    PublicDemoHiddenLevel.high => 1.35,
    PublicDemoHiddenLevel.normal => 1.0,
    PublicDemoHiddenLevel.low => 0.75,
  };

  /// 教わる人の成長にかかる倍率（教える人の指導力）.
  static double mentoringFactor(PublicDemoHiddenLevel level) => switch (level) {
    PublicDemoHiddenLevel.high => 1.25,
    PublicDemoHiddenLevel.normal => 1.0,
    PublicDemoHiddenLevel.low => 0.8,
  };
}

/// 相性（二人の組み合わせ）: 教える・教わるときの伸びと、衝突に効く.
enum PublicDemoCompat {
  good('相性◎', 1.4),
  normal('相性○', 1.0),
  bad('相性△', 0.6);

  const PublicDemoCompat(this.label, this.factor);

  final String label;
  final double factor;

  /// 社交性・忍耐力の高低と、素行のずれから決める.
  static PublicDemoCompat of(
    PublicDemoEmployeeTraits a,
    PublicDemoEmployeeTraits b,
  ) {
    int score(PublicDemoTraitBand band) => switch (band) {
      PublicDemoTraitBand.high => 1,
      PublicDemoTraitBand.medium => 0,
      PublicDemoTraitBand.low => -1,
    };
    var total =
        score(a.bandOf(PublicDemoTrait.sociability)) +
        score(b.bandOf(PublicDemoTrait.sociability)) +
        score(a.bandOf(PublicDemoTrait.patience)) +
        score(b.bandOf(PublicDemoTrait.patience));
    final conductGap =
        (publicDemoBandIndex(a.bandOf(PublicDemoTrait.conduct)) -
                publicDemoBandIndex(b.bandOf(PublicDemoTrait.conduct)))
            .abs();
    if (conductGap >= 2) total -= 1;
    return total >= 2
        ? good
        : total <= -2
        ? bad
        : normal;
  }
}

/// 特訓（会社が決めて受けさせる育成）.
enum PublicDemoTrainingMode {
  /// 特訓: 行動1・費用あり・大きく伸びる（指導役を付けられる）.
  intensive('特訓', 50, 50000, true),

  /// 自習支援: 行動なし・安い・少し伸びる.
  study('自習支援', 20, 20000, false);

  const PublicDemoTrainingMode(
    this.label,
    this.basePoints,
    this.cost,
    this.usesAction,
  );

  final String label;
  final int basePoints;
  final int cost;
  final bool usesAction;

  static PublicDemoTrainingMode? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 教育方針（会社として毎月かける教育。ゲーム発展国++の「教育」）.
enum PublicDemoEducationPolicy {
  tech('技術研修', '専門の技術が毎月じわじわ伸びる'),
  people('人間力研修', '社交性・忍耐力・提案力・交渉力のうち一番低いものが毎月伸びる');

  const PublicDemoEducationPolicy(this.label, this.effect);

  final String label;
  final String effect;

  /// 毎月の費用（締めで払う）.
  static const int monthlyCost = 30000;

  /// 毎月の成長ポイント.
  int get monthlyPoints => this == tech ? 12 : 10;

  static PublicDemoEducationPolicy? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// 社員の物語（エピソード）の種類.
enum PublicDemoEpisodeKind {
  certification('資格に挑戦したい', 'certification'),
  mentorRequest('詳しい人に教わりたい', 'mentor'),
  clientPraise('客先で褒められた', 'praise'),
  slump('スランプ', 'slump'),
  sideProject('個人開発を見てほしい', 'side'),
  rivalry('同僚との衝突', 'rivalry'),
  payTalk('待遇の相談', 'pay'),
  careerChange('職種を変えたい', 'career'),
  studyGroup('社内勉強会をやりたい', 'study');

  const PublicDemoEpisodeKind(this.label, this.slug);

  final String label;
  final String slug;

  static PublicDemoEpisodeKind? fromName(Object? name) =>
      values.where((value) => value.name == name).firstOrNull;
}

/// エピソードの選択肢と、その効果.
class PublicDemoEpisodeOption {
  const PublicDemoEpisodeOption({
    required this.id,
    required this.label,
    required this.result,
    this.cost = 0,
    this.usesAction = false,
    this.satisfaction = 0,
    this.specialty = 0,
    this.growth = const {},
    this.jobChange = false,
    this.mentor = false,
    this.leave = false,
  });

  final String id;
  final String label;

  /// 記録に残す一行.
  final String result;

  /// 払うお金（円、基準額。今月の締めで精算）.
  final int cost;
  final bool usesAction;
  final int satisfaction;

  /// 専門の技術に足す成長ポイント.
  final int specialty;
  final Map<PublicDemoTrait, int> growth;

  /// 職種変更（専門を別の技術へ）.
  final bool jobChange;

  /// 指導役（相性のよい先輩）を付ける: 相手の伸びに相性が効く.
  final bool mentor;

  /// 何もしない（見送る）選択肢.
  final bool leave;
}

/// エピソードの物語文と選択肢. 本文の {n} は社員名.
class PublicDemoEpisodeScript {
  const PublicDemoEpisodeScript({
    required this.story,
    required this.hiyori,
    required this.options,
  });

  final String story;
  final String hiyori;
  final List<PublicDemoEpisodeOption> options;
}

/// 起きたエピソード（セーブに残る）.
class PublicDemoEpisode {
  const PublicDemoEpisode({
    required this.engineerId,
    required this.kind,
    required this.month,
    this.optionId,
    this.targetTrait,
    this.partnerId,
  });

  final String engineerId;
  final PublicDemoEpisodeKind kind;

  /// 起きた月（この月のうちに選ぶ。過ぎると流れる）.
  final int month;

  /// 選んだ選択肢（null＝まだ）.
  final String? optionId;

  /// 職種変更の行き先・指導する技術.
  final PublicDemoTrait? targetTrait;

  /// 指導役・衝突の相手.
  final String? partnerId;

  bool get answered => optionId != null;

  PublicDemoEpisode answeredWith(String id) => PublicDemoEpisode(
    engineerId: engineerId,
    kind: kind,
    month: month,
    optionId: id,
    targetTrait: targetTrait,
    partnerId: partnerId,
  );

  Map<String, dynamic> toJson() => {
    'engineerId': engineerId,
    'kind': kind.name,
    'month': month,
    if (optionId != null) 'optionId': optionId,
    if (targetTrait != null) 'targetTrait': targetTrait!.name,
    if (partnerId != null) 'partnerId': partnerId,
  };

  factory PublicDemoEpisode.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid episode');
    final engineerId = raw['engineerId'];
    final kind = PublicDemoEpisodeKind.fromName(raw['kind']);
    final month = raw['month'];
    final optionId = raw['optionId'];
    final target = raw['targetTrait'];
    final partner = raw['partnerId'];
    if (engineerId is! String ||
        kind == null ||
        month is! int ||
        month < 4 ||
        (optionId != null && optionId is! String) ||
        (target != null && PublicDemoTrait.fromName(target) == null) ||
        (partner != null && partner is! String)) {
      throw const FormatException('Invalid episode');
    }
    return PublicDemoEpisode(
      engineerId: engineerId,
      kind: kind,
      month: month,
      optionId: optionId as String?,
      targetTrait: PublicDemoTrait.fromName(target),
      partnerId: partner as String?,
    );
  }
}

/// エピソードの台本（種類ごとの選択肢）.
class PublicDemoEpisodes {
  const PublicDemoEpisodes._();

  /// 月に1件まで、同じ人は4か月に1回まで.
  static const int cooldownMonths = 4;

  /// 条件に合う人が1か月に物語を持つ確率（%）.
  static const int chancePercent = 12;

  /// 覚えておく履歴の数（古いものから捨てる）.
  static const int keepCount = 24;

  static const _leave = PublicDemoEpisodeOption(
    id: 'leave',
    label: '今回は見送る',
    result: '今回は見送った',
    leave: true,
  );

  static PublicDemoEpisodeScript scriptOf(PublicDemoEpisodeKind kind) =>
      switch (kind) {
        PublicDemoEpisodeKind.certification => const PublicDemoEpisodeScript(
          story: '{n}が「専門の資格に挑戦したい」と言ってきた。',
          hiyori: '挑戦したい気持ちは伸びるチャンスです。応えると本人の力になります。',
          options: [
            PublicDemoEpisodeOption(
              id: 'pay',
              label: '受験費用を出す',
              cost: 30000,
              satisfaction: 4,
              specialty: 40,
              result: '資格の受験費用を出した。専門の技術が伸びた',
            ),
            PublicDemoEpisodeOption(
              id: 'time',
              label: '勉強の時間をつくる',
              usesAction: true,
              satisfaction: 6,
              specialty: 60,
              result: '勉強の時間をつくった。専門の技術が大きく伸びた',
            ),
            PublicDemoEpisodeOption(
              id: 'leave',
              label: '今は仕事に集中させる',
              result: '資格の話は今は見送った',
              leave: true,
            ),
          ],
        ),
        PublicDemoEpisodeKind.mentorRequest => const PublicDemoEpisodeScript(
          story: '{n}が「{m}さんに教わりたい」と言ってきた。',
          hiyori: '教わる相手との相性で、伸び方が変わります。',
          options: [
            PublicDemoEpisodeOption(
              id: 'pair',
              label: '指導役につける',
              usesAction: true,
              satisfaction: 3,
              mentor: true,
              result: '{m}さんを指導役につけた',
            ),
            PublicDemoEpisodeOption(
              id: 'book',
              label: '本を買って渡す',
              cost: 10000,
              specialty: 20,
              result: '参考書を買って渡した',
            ),
            _leave,
          ],
        ),
        PublicDemoEpisodeKind.clientPraise => const PublicDemoEpisodeScript(
          story: '{n}が客先で「助かった」と褒められた。',
          hiyori: '褒められた直後は、自信がつく時期です。',
          options: [
            PublicDemoEpisodeOption(
              id: 'bonus',
              label: '臨時の賞与を出す',
              cost: 50000,
              satisfaction: 8,
              growth: {PublicDemoTrait.ambition: 30},
              result: '臨時の賞与を出した。満足度と成長意欲が上がった',
            ),
            PublicDemoEpisodeOption(
              id: 'praise',
              label: '朝礼でみんなの前で褒める',
              satisfaction: 4,
              growth: {PublicDemoTrait.sociability: 20},
              result: 'みんなの前で褒めた',
            ),
            PublicDemoEpisodeOption(
              id: 'leave',
              label: '当然のこととして受け止める',
              result: '特に何も言わなかった',
              leave: true,
            ),
          ],
        ),
        PublicDemoEpisodeKind.slump => const PublicDemoEpisodeScript(
          story: '{n}の元気がない。現場で思うようにいかず、スランプのようだ。',
          hiyori: '無理をさせると折れます。向き合うほど、粘り強くなります。',
          options: [
            PublicDemoEpisodeOption(
              id: 'rest',
              label: '休みをとらせて話を聞く',
              usesAction: true,
              satisfaction: 8,
              growth: {PublicDemoTrait.patience: 30},
              result: '休みをとらせて話を聞いた。気持ちが立て直った',
            ),
            PublicDemoEpisodeOption(
              id: 'cheer',
              label: '食事に連れて行って励ます',
              cost: 20000,
              satisfaction: 5,
              growth: {PublicDemoTrait.patience: 10},
              result: '食事に連れて行って励ました',
            ),
            PublicDemoEpisodeOption(
              id: 'leave',
              label: '様子を見る',
              result: '様子を見ることにした',
              leave: true,
            ),
          ],
        ),
        PublicDemoEpisodeKind.sideProject => const PublicDemoEpisodeScript(
          story: '{n}が個人で作ったアプリを「見てほしい」と持ってきた。',
          hiyori: '自分から作る人は伸びます。見せる場があれば、提案力も付きます。',
          options: [
            PublicDemoEpisodeOption(
              id: 'show',
              label: '社内で発表の場をつくる',
              usesAction: true,
              satisfaction: 5,
              growth: {PublicDemoTrait.proposal: 40, PublicDemoTrait.sociability: 20},
              result: '社内で発表の場をつくった。提案力が付いた',
            ),
            PublicDemoEpisodeOption(
              id: 'fund',
              label: '開発費を少し出す',
              cost: 50000,
              satisfaction: 3,
              specialty: 40,
              result: '開発費を出した。専門の技術が伸びた',
            ),
            PublicDemoEpisodeOption(
              id: 'leave',
              label: '本業に専念させる',
              result: '本業に専念するよう伝えた',
              leave: true,
            ),
          ],
        ),
        PublicDemoEpisodeKind.rivalry => const PublicDemoEpisodeScript(
          story: '{n}と{m}さんの折り合いが悪い。言い合いになった。',
          hiyori: '放っておくと、現場の空気が悪くなります。',
          options: [
            PublicDemoEpisodeOption(
              id: 'mediate',
              label: '間に入って話し合わせる',
              usesAction: true,
              satisfaction: 4,
              growth: {PublicDemoTrait.sociability: 30},
              result: '間に入って話し合わせた。お互いの見方が変わった',
            ),
            PublicDemoEpisodeOption(
              id: 'separate',
              label: '席と担当を分ける',
              satisfaction: 2,
              result: '席と担当を分けた',
            ),
            PublicDemoEpisodeOption(
              id: 'leave',
              label: '放っておく',
              result: '放っておいた',
              leave: true,
            ),
          ],
        ),
        PublicDemoEpisodeKind.payTalk => const PublicDemoEpisodeScript(
          story: '{n}が「ここまで成長したので、待遇を見直してほしい」と言ってきた。',
          hiyori: '成長したぶんの見返りがないと、他社に目が向きます。',
          options: [
            PublicDemoEpisodeOption(
              id: 'bonus',
              label: '成果賞与を出す（一時金）',
              cost: 100000,
              satisfaction: 10,
              result: '成果賞与を出した。固定費は増やしていない',
            ),
            PublicDemoEpisodeOption(
              id: 'later',
              label: '次の契約更新で見直すと約束する',
              satisfaction: 3,
              result: '次の契約更新で見直すと約束した',
            ),
            PublicDemoEpisodeOption(
              id: 'leave',
              label: '今は難しいと断る',
              result: '待遇の見直しは断った',
              leave: true,
            ),
          ],
        ),
        PublicDemoEpisodeKind.careerChange => const PublicDemoEpisodeScript(
          story: '{n}が「今の専門より、{t}の仕事をやってみたい」と相談してきた。',
          hiyori: '向いている職種に移ると伸びますが、慣れるまでは元の専門が少し鈍ります。',
          options: [
            PublicDemoEpisodeOption(
              id: 'change',
              label: '職種変更を認める',
              cost: 100000,
              usesAction: true,
              satisfaction: 8,
              jobChange: true,
              result: '職種変更を認めた',
            ),
            PublicDemoEpisodeOption(
              id: 'hold',
              label: '半年後にもう一度話す',
              satisfaction: 0,
              result: '半年後にもう一度話すことにした',
            ),
            PublicDemoEpisodeOption(
              id: 'leave',
              label: '今の専門を続けさせる',
              result: '今の専門を続けるよう伝えた',
              leave: true,
            ),
          ],
        ),
        PublicDemoEpisodeKind.studyGroup => const PublicDemoEpisodeScript(
          story: '{n}が「社内で勉強会を開きたい」と言ってきた。',
          hiyori: '教えることは、教える本人の力にもなります。',
          options: [
            PublicDemoEpisodeOption(
              id: 'host',
              label: '勉強会を開かせる',
              cost: 20000,
              satisfaction: 4,
              growth: {PublicDemoTrait.sociability: 30, PublicDemoTrait.proposal: 20},
              result: '勉強会を開かせた。教える側も力が付いた',
            ),
            PublicDemoEpisodeOption(
              id: 'invite',
              label: '全員参加で開く（行動1回）',
              usesAction: true,
              satisfaction: 3,
              specialty: 30,
              growth: {PublicDemoTrait.sociability: 20},
              result: '全員参加で勉強会を開いた',
            ),
            PublicDemoEpisodeOption(
              id: 'leave',
              label: '今回は見送る',
              result: '勉強会は見送った',
              leave: true,
            ),
          ],
        ),
      };

  static PublicDemoEpisodeOption? optionOf(
    PublicDemoEpisodeKind kind,
    String optionId,
  ) => scriptOf(kind).options.where((o) => o.id == optionId).firstOrNull;

  /// 本文の {n}（本人）・{m}（相手）・{t}（行き先の技術）を埋める.
  static String fill(
    String text, {
    required String name,
    String? partner,
    String? target,
  }) => text
      .replaceAll('{n}', name)
      .replaceAll('{m}', partner ?? '詳しい人')
      .replaceAll('{t}', target ?? '別の技術');

  /// その人にこの物語が起きうるか（条件）.
  static bool eligible({
    required PublicDemoEpisodeKind kind,
    required PublicDemoEmployeeTraits traits,
    required bool onSite,
    required int satisfaction,
    required int growthSteps,
    required bool hasPartner,
    required bool hasMentor,
    required bool hasBetterOtherTech,
  }) {
    final ambition = traits.bandOf(PublicDemoTrait.ambition);
    return switch (kind) {
      PublicDemoEpisodeKind.certification =>
        ambition != PublicDemoTraitBand.low,
      PublicDemoEpisodeKind.mentorRequest => hasMentor,
      PublicDemoEpisodeKind.clientPraise =>
        onSite && satisfaction >= 40,
      PublicDemoEpisodeKind.slump =>
        onSite &&
            (traits.bandOf(PublicDemoTrait.patience) ==
                    PublicDemoTraitBand.low ||
                satisfaction < 45),
      PublicDemoEpisodeKind.sideProject => ambition == PublicDemoTraitBand.high,
      PublicDemoEpisodeKind.rivalry => hasPartner,
      PublicDemoEpisodeKind.payTalk =>
        growthSteps >= 1 && satisfaction < 80,
      PublicDemoEpisodeKind.careerChange => hasBetterOtherTech && !onSite,
      PublicDemoEpisodeKind.studyGroup =>
        traits.bandOf(PublicDemoTrait.sociability) ==
                PublicDemoTraitBand.high &&
            traits.bandOf(PublicDemoTrait.patience) != PublicDemoTraitBand.low,
    };
  }

  /// その月、その人に物語が起きるか（(runSeed, 月, 人) で決まる）.
  static bool roll({
    required int runSeed,
    required int month,
    required String engineerId,
  }) =>
      PublicDemoRng.random(
        runSeed: runSeed,
        month: month,
        namespace: PublicDemoRngNamespace.nurture,
        identifier: 'episode:$engineerId',
      ).nextInt(100) <
      chancePercent;

  /// 条件に合う種類から1つ選ぶ（(runSeed, 月, 人) で決まる）.
  static PublicDemoEpisodeKind pick({
    required int runSeed,
    required int month,
    required String engineerId,
    required List<PublicDemoEpisodeKind> kinds,
  }) {
    final random = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.nurture,
      identifier: 'kind:$engineerId',
    );
    return kinds[random.nextInt(kinds.length)];
  }

  /// 月に1件にしぼるときの並び順（小さいほうが先）.
  static int pickOrder({
    required int runSeed,
    required int month,
    required String engineerId,
  }) => PublicDemoRng.random(
    runSeed: runSeed,
    month: month,
    namespace: PublicDemoRngNamespace.nurture,
    identifier: 'order:$engineerId',
  ).nextInt(1 << 30);
}

/// 契約の質（Software Inc. 風）: 専門との相性・単価・取引先との関係・本人の
/// 気持ちから、その契約がどれだけ「いい契約」かを4段階で見せる.
enum PublicDemoContractGrade {
  s('S'),
  a('A'),
  b('B'),
  c('C');

  const PublicDemoContractGrade(this.label);

  final String label;

  /// 専門適性（◎・○・△）: 案件の種類に対する技術力の帯.
  static String fitMark(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => '◎',
    PublicDemoTraitBand.medium => '○',
    PublicDemoTraitBand.low => '△',
  };

  /// 点数（0〜100）: 専門適性・単価・信頼・気持ち・期間.
  static int scoreOf({
    required PublicDemoTraitBand fit,
    required int rate,
    required int salary,
    required int trustIndex,
    required int satisfaction,
    required int termMonths,
  }) {
    var score = 40;
    score += switch (fit) {
      PublicDemoTraitBand.high => 22,
      PublicDemoTraitBand.medium => 10,
      PublicDemoTraitBand.low => -8,
    };
    // 単価が給与の何倍か（1.5倍で満点近く）.
    final ratio = salary <= 0 ? 1.5 : rate / salary;
    score += ((ratio - 1.0) * 24).round().clamp(-10, 14);
    score += trustIndex.clamp(0, 2) * 5;
    score += satisfaction >= 60
        ? 8
        : satisfaction < 30
        ? -10
        : 0;
    score += termMonths >= 6
        ? 6
        : termMonths >= 3
        ? 3
        : 0;
    return score.clamp(0, 100);
  }

  static PublicDemoContractGrade ofScore(int score) => score >= 82
      ? s
      : score >= 68
      ? a
      : score >= 52
      ? b
      : c;
}

/// 待遇要求（Software Inc. 風）: 成長と給与のズレから、今どれくらい
/// 見直しを望んでいるか.
enum PublicDemoPayDemand {
  content('満足'),
  watching('様子見'),
  wants('見直しを望んでいる');

  const PublicDemoPayDemand(this.label);

  final String label;

  static PublicDemoPayDemand of({
    required int growthSteps,
    required int satisfaction,
    required PublicDemoTraitBand ambition,
  }) {
    var pressure = growthSteps * 2;
    if (ambition == PublicDemoTraitBand.high) pressure += 1;
    if (ambition == PublicDemoTraitBand.low) pressure -= 1;
    if (satisfaction < 45) pressure += 1;
    if (satisfaction >= 75) pressure -= 1;
    return pressure >= 3
        ? wants
        : pressure >= 1
        ? watching
        : content;
  }
}

/// 契約延長の時期（Football Manager 風）: 契約が終わる何か月前から話すか.
class PublicDemoExtensionTiming {
  const PublicDemoExtensionTiming._();

  /// 契約の終わりまで何か月以内なら「今が話し合いの時期」か.
  static const int talkWindowMonths = 2;

  /// [endMonth] まであと何か月（今月を含めず）.
  static int monthsLeft(int month, int endMonth) => endMonth - month;

  /// [month]（今月）を渡すと、期限は「あと3か月（9月末まで）」の形で出す
  /// （開始月を含む期間は、呼ぶ側が並べて出す）.
  static String label(int monthsLeft, {int? month}) {
    // 表示の残りは今月を含めて数える（参画中のボードと同じ）.
    final remaining = month == null
        ? (monthsLeft <= 0 ? '今月末まで' : 'あと${monthsLeft + 1}か月')
        : monthsLeft <= 0
        ? '今月末まで'
        : 'あと${monthsLeft + 1}か月（${publicDemoMonthLabel(month + monthsLeft)}末まで）';
    return monthsLeft <= 0
        ? '契約は$remaining'
        : monthsLeft <= talkWindowMonths
        ? '今が延長の話し合いの時期・$remaining'
        : '延長の話はあと${monthsLeft - talkWindowMonths}か月後から';
  }
}

/// 育成の記録（セーブに残る）. 何も育てていなければ空.
class PublicDemoNurture {
  const PublicDemoNurture({
    this.growth = const {},
    this.trainedMonths = const {},
    this.trainCounts = const {},
    this.episodes = const [],
    this.education,
    this.specialties = const {},
    this.jobChangeMonths = const {},
    this.hiddenRevealed = const {},
    this.bpFavorites = const [],
    this.scouted = const [],
  });

  static const PublicDemoNurture empty = PublicDemoNurture();

  /// 社員id → パラメータ → 成長ポイント.
  final Map<String, Map<PublicDemoTrait, int>> growth;

  /// 社員id → 最後に特訓／自習支援を受けた月（1か月に1回まで）.
  final Map<String, int> trainedMonths;

  /// 社員id → 特訓を受けた回数（素質が分かる目安）.
  final Map<String, int> trainCounts;

  /// 起きた物語（新しいものが後ろ）.
  final List<PublicDemoEpisode> episodes;

  /// 会社の教育方針（null＝なし）.
  final PublicDemoEducationPolicy? education;

  /// 社員id → 専門として名乗る技術（職種変更で決まる）.
  final Map<String, PublicDemoTrait> specialties;

  /// 社員id → 職種変更をした月（半年に1回まで）.
  final Map<String, int> jobChangeMonths;

  /// 社員id → 分かった隠れステータス.
  final Map<String, List<PublicDemoHiddenStat>> hiddenRevealed;

  /// 「また頼みたい」と記録した協力会社（BP試用）.
  final List<String> bpFavorites;

  /// スカウトした応募者の id.
  final List<String> scouted;

  bool get isEmpty =>
      growth.isEmpty &&
      trainedMonths.isEmpty &&
      trainCounts.isEmpty &&
      episodes.isEmpty &&
      education == null &&
      specialties.isEmpty &&
      jobChangeMonths.isEmpty &&
      hiddenRevealed.isEmpty &&
      bpFavorites.isEmpty &&
      scouted.isEmpty;

  int pointsOf(String engineerId, PublicDemoTrait trait) =>
      growth[engineerId]?[trait] ?? 0;

  /// 元の帯からの成長（段数）の合計.
  int stepsOf(String engineerId, PublicDemoEmployeeTraits base) {
    var total = 0;
    final map = growth[engineerId];
    if (map == null) return 0;
    for (final entry in map.entries) {
      total += PublicDemoGrowth.view(
        base.bandOf(entry.key),
        entry.value,
      ).steps;
    }
    return total;
  }

  bool knowsHidden(String engineerId, PublicDemoHiddenStat stat) =>
      hiddenRevealed[engineerId]?.contains(stat) ?? false;

  PublicDemoEpisode? openEpisodeOf(String engineerId, int month) =>
      episodes
          .where(
            (e) => e.engineerId == engineerId && e.month == month && !e.answered,
          )
          .firstOrNull;

  List<PublicDemoEpisode> storyOf(String engineerId) => [
    for (final e in episodes)
      if (e.engineerId == engineerId && e.answered) e,
  ];

  PublicDemoNurture withPoints(
    String engineerId,
    PublicDemoTrait trait,
    PublicDemoTraitBand base,
    int delta,
  ) {
    final next = PublicDemoGrowth.clampPoints(
      base,
      pointsOf(engineerId, trait) + delta,
    );
    final map = {...?growth[engineerId], trait: next}
      ..removeWhere((_, value) => value == 0);
    final all = {...growth};
    if (map.isEmpty) {
      all.remove(engineerId);
    } else {
      all[engineerId] = Map.unmodifiable(map);
    }
    return copyWith(growth: all);
  }

  PublicDemoNurture withHidden(String engineerId, PublicDemoHiddenStat stat) {
    if (knowsHidden(engineerId, stat)) return this;
    return copyWith(
      hiddenRevealed: {
        ...hiddenRevealed,
        engineerId: [...?hiddenRevealed[engineerId], stat],
      },
    );
  }

  PublicDemoNurture copyWith({
    Map<String, Map<PublicDemoTrait, int>>? growth,
    Map<String, int>? trainedMonths,
    Map<String, int>? trainCounts,
    List<PublicDemoEpisode>? episodes,
    PublicDemoEducationPolicy? education,
    bool clearEducation = false,
    Map<String, PublicDemoTrait>? specialties,
    Map<String, int>? jobChangeMonths,
    Map<String, List<PublicDemoHiddenStat>>? hiddenRevealed,
    List<String>? bpFavorites,
    List<String>? scouted,
  }) => PublicDemoNurture(
    growth: Map.unmodifiable(growth ?? this.growth),
    trainedMonths: Map.unmodifiable(trainedMonths ?? this.trainedMonths),
    trainCounts: Map.unmodifiable(trainCounts ?? this.trainCounts),
    episodes: List.unmodifiable(episodes ?? this.episodes),
    education: clearEducation ? null : (education ?? this.education),
    specialties: Map.unmodifiable(specialties ?? this.specialties),
    jobChangeMonths: Map.unmodifiable(jobChangeMonths ?? this.jobChangeMonths),
    hiddenRevealed: Map.unmodifiable(hiddenRevealed ?? this.hiddenRevealed),
    bpFavorites: List.unmodifiable(bpFavorites ?? this.bpFavorites),
    scouted: List.unmodifiable(scouted ?? this.scouted),
  );

  Map<String, dynamic> toJson() => {
    if (growth.isNotEmpty)
      'growth': {
        for (final entry in growth.entries)
          entry.key: {
            for (final point in entry.value.entries)
              point.key.name: point.value,
          },
      },
    if (trainedMonths.isNotEmpty) 'trainedMonths': trainedMonths,
    if (trainCounts.isNotEmpty) 'trainCounts': trainCounts,
    if (episodes.isNotEmpty) 'episodes': [for (final e in episodes) e.toJson()],
    if (education != null) 'education': education!.name,
    if (specialties.isNotEmpty)
      'specialties': {
        for (final entry in specialties.entries) entry.key: entry.value.name,
      },
    if (jobChangeMonths.isNotEmpty) 'jobChangeMonths': jobChangeMonths,
    if (hiddenRevealed.isNotEmpty)
      'hiddenRevealed': {
        for (final entry in hiddenRevealed.entries)
          entry.key: [for (final stat in entry.value) stat.name],
      },
    if (bpFavorites.isNotEmpty) 'bpFavorites': bpFavorites,
    if (scouted.isNotEmpty) 'scouted': scouted,
  };

  factory PublicDemoNurture.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid nurture');
    Map<String, int> intMap(Object? value) {
      if (value == null) return const {};
      if (value is! Map) throw const FormatException('Invalid nurture map');
      final result = <String, int>{};
      for (final entry in value.entries) {
        final key = entry.key;
        final number = entry.value;
        if (key is! String || number is! int) {
          throw const FormatException('Invalid nurture map');
        }
        result[key] = number;
      }
      return result;
    }

    List<String> stringList(Object? value) {
      if (value == null) return const [];
      if (value is! List || value.any((e) => e is! String)) {
        throw const FormatException('Invalid nurture list');
      }
      return [for (final e in value) e as String];
    }

    final growth = <String, Map<PublicDemoTrait, int>>{};
    final rawGrowth = raw['growth'];
    if (rawGrowth != null) {
      if (rawGrowth is! Map) throw const FormatException('Invalid growth');
      for (final entry in rawGrowth.entries) {
        final inner = entry.value;
        if (entry.key is! String || inner is! Map) {
          throw const FormatException('Invalid growth');
        }
        final points = <PublicDemoTrait, int>{};
        for (final point in inner.entries) {
          final trait = PublicDemoTrait.fromName(point.key);
          final value = point.value;
          if (trait == null ||
              value is! int ||
              value < -2 * publicDemoGrowthStepPoints ||
              value > 2 * publicDemoGrowthStepPoints) {
            throw const FormatException('Invalid growth');
          }
          points[trait] = value;
        }
        growth[entry.key as String] = Map.unmodifiable(points);
      }
    }
    final rawEpisodes = raw['episodes'];
    if (rawEpisodes != null && rawEpisodes is! List) {
      throw const FormatException('Invalid episodes');
    }
    final educationRaw = raw['education'];
    final education = PublicDemoEducationPolicy.fromName(educationRaw);
    if (educationRaw != null && education == null) {
      throw const FormatException('Invalid education');
    }
    final specialties = <String, PublicDemoTrait>{};
    final rawSpecialties = raw['specialties'];
    if (rawSpecialties != null) {
      if (rawSpecialties is! Map) {
        throw const FormatException('Invalid specialties');
      }
      for (final entry in rawSpecialties.entries) {
        final trait = PublicDemoTrait.fromName(entry.value);
        if (entry.key is! String || trait == null || !trait.isTech) {
          throw const FormatException('Invalid specialties');
        }
        specialties[entry.key as String] = trait;
      }
    }
    final hidden = <String, List<PublicDemoHiddenStat>>{};
    final rawHidden = raw['hiddenRevealed'];
    if (rawHidden != null) {
      if (rawHidden is! Map) throw const FormatException('Invalid hidden');
      for (final entry in rawHidden.entries) {
        final list = entry.value;
        if (entry.key is! String || list is! List) {
          throw const FormatException('Invalid hidden');
        }
        hidden[entry.key as String] = [
          for (final name in list)
            PublicDemoHiddenStat.fromName(name) ??
                (throw const FormatException('Invalid hidden')),
        ];
      }
    }
    return PublicDemoNurture(
      growth: Map.unmodifiable(growth),
      trainedMonths: Map.unmodifiable(intMap(raw['trainedMonths'])),
      trainCounts: Map.unmodifiable(intMap(raw['trainCounts'])),
      episodes: List.unmodifiable([
        for (final e in (rawEpisodes as List?) ?? const [])
          PublicDemoEpisode.fromJson(e),
      ]),
      education: education,
      specialties: Map.unmodifiable(specialties),
      jobChangeMonths: Map.unmodifiable(intMap(raw['jobChangeMonths'])),
      hiddenRevealed: Map.unmodifiable(hidden),
      bpFavorites: List.unmodifiable(stringList(raw['bpFavorites'])),
      scouted: List.unmodifiable(stringList(raw['scouted'])),
    );
  }
}

/// 育成の式（特訓の伸び）.
class PublicDemoTrainingMath {
  const PublicDemoTrainingMath._();

  static double ambitionFactor(PublicDemoTraitBand band) => switch (band) {
    PublicDemoTraitBand.high => 1.25,
    PublicDemoTraitBand.medium => 1.0,
    PublicDemoTraitBand.low => 0.8,
  };

  /// 成長ポイント（5〜120）. [compat]・[mentoring] は指導役がいるときだけ.
  static int gain({
    required PublicDemoTrainingMode mode,
    required PublicDemoTraitBand ambition,
    required PublicDemoHiddenLevel talent,
    PublicDemoCompat? compat,
    PublicDemoHiddenLevel? mentoring,
    bool educationMatches = false,
  }) {
    var factor =
        ambitionFactor(ambition) * PublicDemoHidden.talentFactor(talent);
    if (compat != null) factor *= compat.factor;
    if (mentoring != null) factor *= PublicDemoHidden.mentoringFactor(mentoring);
    if (educationMatches) factor *= 1.2;
    return max(5, min(120, (mode.basePoints * factor).round()));
  }
}
