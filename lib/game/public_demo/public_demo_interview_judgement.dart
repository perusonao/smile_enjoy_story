/// 面談の同席判断に意味を持たせる材料（Owner決定 2026-12-21）.
///
/// 同席は必ず有利ではない。上位会社の担当のタイプと、案件の厳しさで、
/// 同席した方がいい場面と、本人だけの方が伸びる場面が分かれる。判断の前に
/// 見える（同席シート）ほか、合格ラインと判定の理由は面談の結果で開示する.
///
/// 数値はこのファイルにまとめる（仕様外で決めた値。PR本文に書く）.
library;

/// 上位会社の担当のタイプ（取引先ごとに決まっている）.
enum PublicDemoInterviewerType {
  /// 話し好き（窓口会社）: 補足を歓迎する.
  talker('話好き型', '補足を歓迎する', 1, 0, 2),

  /// 本人重視（中堅SIerのPM）: 本人の言葉だけを聞く。補足は嫌がる.
  handsOn('本人重視型', '本人の言葉だけを聞く。補足は嫌がる', -2, 3, -3),

  /// 体制重視（大手SIer）: 会社として同席して語ると評価する.
  structure('体制重視型', '会社の体制を見る。同席して語ると評価する', 4, -3, 0),

  /// 技術重視（スタートアップ）: 答えられる質問だけを見る。補足は効きにくい.
  technical('技術重視型', '答えられる質問を見る。補足は効きにくい', 0, 2, -2),

  /// 上記以外.
  standard('標準型', 'とくに偏りはない', 0, 0, 0);

  const PublicDemoInterviewerType(
    this.label,
    this.note,
    this.attendAdjust,
    this.aloneAdjust,
    this.supportExtra,
  );

  final String label;
  final String note;

  /// 補足を嫌がる相手か。同席の向き不向き・補足の手応え・成功率は、すべて
  /// この値から決める（2026-12-24: 本人重視型なのに「同席向き」と出て、
  /// 補足すると減点された）。嫌がる相手には、同席で詰まる質問を補えないので、
  /// 同席向きにはならない.
  bool get refusesSupport => this == handsOn;

  /// 同席したときの見込みの増減（%）.
  final int attendAdjust;

  /// 本人だけで受けたときの見込みの増減（%）.
  final int aloneAdjust;

  /// 同席して補足1回ごとの増減（手応えの点）.
  final int supportExtra;

  /// 取引先 [clientId] の担当のタイプ.
  static PublicDemoInterviewerType forClient(String? clientId) =>
      switch (clientId) {
        'client-bright-solutions' => talker,
        'client-axis-soft' => handsOn,
        'client-nova-infra' => structure,
        'client-future-web' => technical,
        _ => standard,
      };
}

/// 案件の厳しさ（合格の見込みから決まる）.
enum PublicDemoInterviewStrictness {
  easy('易しい案件', '受け答えが通りやすい', -3, 2, 0),
  normal('標準の案件', '', 0, 5, 0),
  strict('厳しい案件', '詰まる質問が命取り。補足が効く', 0, 8, 2);

  const PublicDemoInterviewStrictness(
    this.label,
    this.note,
    this.attendAdjust,
    this.aloneWeakPenalty,
    this.supportBonus,
  );

  final String label;
  final String note;

  /// 同席したときの見込みの増減（易しい案件で構えすぎる分）.
  final int attendAdjust;

  /// 本人だけで受けるとき、詰まる質問1問ごとに下がる分.
  final int aloneWeakPenalty;

  /// 同席して補足1回ごとの増減.
  final int supportBonus;

  /// 上位面談の合格率 [stepRate]（%）から決める.
  static PublicDemoInterviewStrictness of(int stepRate) {
    if (stepRate >= easyFrom) return easy;
    if (stepRate < strictBelow) return strict;
    return normal;
  }

  static const int easyFrom = 88;
  static const int strictBelow = 60;
}

/// 判断の材料1つ（有利か不利か、短い文）.
class PublicDemoInterviewFactor {
  const PublicDemoInterviewFactor(this.text, {required this.good});

  final String text;
  final bool good;
}

/// 同席の向き不向き.
enum PublicDemoAttendFit {
  attend('同席向き'),
  either('どちらでも同じ'),
  alone('本人だけ向き');

  const PublicDemoAttendFit(this.label);

  final String label;
}

/// 同席の向き不向きと、その理由.
///
/// 勧め（向き不向き）は、判定に使う合格率と同じ計算でそろえる（2026-12-22
/// 再テストプレイ）。「同席して最善の振る舞いをしたときの合格率 − 本人だけで
/// 受けたときの合格率」を傾き [tilt] とし、勧めた理由1行 [reason] は、傾きを
/// 作っている内訳（相手のタイプ・案件の厳しさ・詰まる質問の数・本人の向き・
/// 面談形式・補足の効き方）のうち、勧めの向きに一番効いたもの。面談の結果にも
/// 同じ1行を出すので、勧めと結果の理由が食い違わない.
class PublicDemoAttendAdvice {
  const PublicDemoAttendAdvice({
    required this.fit,
    required this.type,
    required this.strictness,
    required this.attendFactors,
    required this.aloneFactors,
    required this.tilt,
    required this.reason,
  });

  final PublicDemoAttendFit fit;
  final PublicDemoInterviewerType type;
  final PublicDemoInterviewStrictness strictness;
  final List<PublicDemoInterviewFactor> attendFactors;
  final List<PublicDemoInterviewFactor> aloneFactors;

  /// 同席が有利な点数（同席して最善 − 本人だけ。合格率の%）.
  final int tilt;

  /// 勧めた理由1行（どちらでもなら null）.
  final String? reason;

  /// 「相手：本人重視型／案件：厳しい案件」.
  String get contextLine => '相手：${type.label}／案件：${strictness.label}';

  /// ひよりの助言として読む1行（相手・案件＋[headline]）. 向き不向きが
  /// どれでも（どちらでも含む）、カードと結果と同じ計算から作る.
  String get hiyoriLine => '$contextLine。$headline';

  /// 選ぶ前に読める1行（向き不向きと主な理由）. 面談の結果にも同じ行を出す.
  String get headline => '${fit.label}：${reason ?? '同席の有無で合格率に大きな差はない'}';

  /// 見込みの傾き（同席 − 本人だけ）から向き不向きを決める境.
  static const int tiltLimit = 3;

  /// 傾き [tilt] から向き不向きを決める.
  static PublicDemoAttendFit fitOfTilt(int tilt) => tilt >= tiltLimit
      ? PublicDemoAttendFit.attend
      : tilt <= -tiltLimit
      ? PublicDemoAttendFit.alone
      : PublicDemoAttendFit.either;

  /// [tilt] は、判定と同じ計算（同席して最善の合格率 − 本人だけの合格率）.
  /// [weakCount] は詰まる質問の数、[formatAloneAdjust] は本人だけのときの
  /// 面談形式による増減（%）.
  static PublicDemoAttendAdvice build({
    required PublicDemoInterviewerType type,
    required PublicDemoInterviewStrictness strictness,
    required bool prefersAlone,
    required int tilt,
    int weakCount = 0,
    int formatAloneAdjust = 0,
  }) {
    final fit = fitOfTilt(tilt);
    // 効きの大きい順（同席シートの「よい点・悪い点」の1行目が、一番効いた材料）.
    final parts = _partsOf(
      type: type,
      strictness: strictness,
      prefersAlone: prefersAlone,
      tilt: tilt,
      weakCount: weakCount,
      formatAloneAdjust: formatAloneAdjust,
    )..sort((a, b) => b.delta.abs().compareTo(a.delta.abs()));
    // 勧めの向きに一番効いた内訳が、勧めた理由.
    _AdvicePart? top;
    for (final part in parts) {
      final sameSide = fit == PublicDemoAttendFit.attend
          ? part.delta > 0
          : fit == PublicDemoAttendFit.alone
          ? part.delta < 0
          : false;
      if (sameSide && (top == null || part.delta.abs() > top.delta.abs())) {
        top = part;
      }
    }
    return PublicDemoAttendAdvice(
      fit: fit,
      type: type,
      strictness: strictness,
      tilt: tilt,
      reason: top == null
          ? null
          : (fit == PublicDemoAttendFit.attend
                ? top.attendText
                : top.aloneText),
      attendFactors: [
        for (final part in parts)
          PublicDemoInterviewFactor(part.attendText, good: part.delta > 0),
      ],
      aloneFactors: [
        for (final part in parts)
          PublicDemoInterviewFactor(part.aloneText, good: part.delta < 0),
      ],
    );
  }

  /// 傾きの内訳（0でないものだけ。同席が有利なら正）. 合計は [tilt] と一致する.
  static List<_AdvicePart> _partsOf({
    required PublicDemoInterviewerType type,
    required PublicDemoInterviewStrictness strictness,
    required bool prefersAlone,
    required int tilt,
    required int weakCount,
    required int formatAloneAdjust,
  }) {
    final out = <_AdvicePart>[];
    var known = 0;
    void add(int delta, String attendText, [String? aloneText]) {
      if (delta == 0) return;
      known += delta;
      out.add(_AdvicePart(delta, attendText, aloneText ?? attendText));
    }

    if (type != PublicDemoInterviewerType.standard) {
      add(
        type.attendAdjust - type.aloneAdjust,
        '相手は${type.label}。${type.note}',
      );
    }
    add(
      strictness.attendAdjust,
      '易しい案件で同席すると、構えすぎに見える',
      '易しい案件なので、同席する必要は薄い',
    );
    if (prefersAlone) {
      add(-(PublicDemoAttendAdvice.preferAloneGap), '本人は一人の方が話せるタイプ');
    } else if (weakCount > 0) {
      add(
        strictness.aloneWeakPenalty * weakCount,
        '詰まる質問が$weakCount問あり、同席すると下がりにくい',
        '詰まる質問が$weakCount問あり、本人だけだと下がる',
      );
    }
    add(
      -formatAloneAdjust,
      formatAloneAdjust > 0 ? '対面で、社交的な本人の表情がそのまま伝わる' : '対面で、本人だけだと表情が硬く見える',
    );
    // 残りは、同席の振る舞い（補足・期待値の調整）の効き方.
    final rest = tilt - known;
    // 下げる向きの残りを「上げられる」と言わない（同席で下がる理由に出る）.
    add(
      rest,
      rest > 0 ? '同席の補足で手応えを上げられる' : '同席しても、補足の上積みは小さい',
      '同席しても、補足の上積みは小さい',
    );
    return out;
  }

  /// 本人だけで受ける方が向いている人の、同席と本人だけの差（%）.
  /// 同席は-4、本人だけは+4（[PublicDemoInterviewPlan.preferAloneAttendPenalty]
  /// と同じ値. このファイルは game 側を読まないので値を持つ）.
  static const int preferAloneGap = 8;
}

class _AdvicePart {
  const _AdvicePart(this.delta, this.attendText, this.aloneText);

  /// 同席が有利なら正、本人だけが有利なら負（合格率の%）.
  final int delta;
  final String attendText;
  final String aloneText;
}
