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
  easy('易しい案件', '本人だけでも通りやすい', -3, 2, 0),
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
  either('どちらでも'),
  alone('本人だけ向き');

  const PublicDemoAttendFit(this.label);

  final String label;
}

/// 同席の向き不向きと、その理由.
class PublicDemoAttendAdvice {
  const PublicDemoAttendAdvice({
    required this.fit,
    required this.type,
    required this.strictness,
    required this.attendFactors,
    required this.aloneFactors,
  });

  final PublicDemoAttendFit fit;
  final PublicDemoInterviewerType type;
  final PublicDemoInterviewStrictness strictness;
  final List<PublicDemoInterviewFactor> attendFactors;
  final List<PublicDemoInterviewFactor> aloneFactors;

  /// 「相手：本人重視型／案件：厳しい案件」.
  String get contextLine => '相手：${type.label}／案件：${strictness.label}';

  /// 選ぶ前に読める1行（向き不向きと主な理由）.
  String get headline {
    // 補足を嫌がる相手には、同席を勧める理由を出さない（相手のタイプと矛盾する）.
    if (type == PublicDemoInterviewerType.handsOn &&
        fit != PublicDemoAttendFit.alone) {
      return '${fit.label}：相手は${type.label}。補足は嫌がります';
    }
    final reason = fit == PublicDemoAttendFit.alone
        ? aloneFactors.where((f) => f.good).firstOrNull
        : attendFactors.where((f) => f.good).firstOrNull;
    return '${fit.label}'
        '${reason == null ? '' : '：${reason.text}'}';
  }

  /// 見込みの傾き（同席 − 本人だけ）から向き不向きを決める境.
  static const int tiltLimit = 3;

  /// 同席が有利な点数（同席 − 本人だけ）.
  static int tiltOf({
    required PublicDemoInterviewerType type,
    required PublicDemoInterviewStrictness strictness,
    required bool prefersAlone,
  }) {
    final strictTilt = switch (strictness) {
      PublicDemoInterviewStrictness.strict => 7,
      PublicDemoInterviewStrictness.easy => -7,
      PublicDemoInterviewStrictness.normal => 0,
    };
    return type.attendAdjust -
        type.aloneAdjust +
        strictTilt -
        (prefersAlone ? 8 : 0);
  }

  static PublicDemoAttendAdvice build({
    required PublicDemoInterviewerType type,
    required PublicDemoInterviewStrictness strictness,
    required bool prefersAlone,
  }) {
    final tilt = tiltOf(
      type: type,
      strictness: strictness,
      prefersAlone: prefersAlone,
    );
    final fit = tilt >= tiltLimit
        ? PublicDemoAttendFit.attend
        : tilt <= -tiltLimit
        ? PublicDemoAttendFit.alone
        : PublicDemoAttendFit.either;
    return PublicDemoAttendAdvice(
      fit: fit,
      type: type,
      strictness: strictness,
      attendFactors: factorsFor(
        type: type,
        strictness: strictness,
        prefersAlone: prefersAlone,
        attended: true,
      ),
      aloneFactors: factorsFor(
        type: type,
        strictness: strictness,
        prefersAlone: prefersAlone,
        attended: false,
      ),
    );
  }

  /// 同席した／本人だけで受けたとき、効く材料（有利・不利）.
  static List<PublicDemoInterviewFactor> factorsFor({
    required PublicDemoInterviewerType type,
    required PublicDemoInterviewStrictness strictness,
    required bool prefersAlone,
    required bool attended,
  }) {
    final out = <PublicDemoInterviewFactor>[];
    final typeDelta = attended
        ? type.attendAdjust + type.supportExtra
        : type.aloneAdjust;
    if (type != PublicDemoInterviewerType.standard && typeDelta.abs() >= 2) {
      out.add(
        PublicDemoInterviewFactor(
          '相手は${type.label}。${type.note}',
          good: typeDelta > 0,
        ),
      );
    }
    switch (strictness) {
      case PublicDemoInterviewStrictness.strict:
        // 本人重視型は補足を嫌がるので、厳しい案件でも補足で支えられるとは書かない.
        final dislikesSupport = type == PublicDemoInterviewerType.handsOn;
        out.add(
          PublicDemoInterviewFactor(
            attended
                ? (dislikesSupport
                      ? '厳しい案件でも、相手は補足を嫌がるので支えにくい'
                      : '厳しい案件なので、詰まる質問を補足で支えられる')
                : (dislikesSupport
                      ? '厳しい案件で、詰まる質問がある（補足は嫌がられる）'
                      : '厳しい案件で、詰まる質問を支えられない'),
            good: attended && !dislikesSupport,
          ),
        );
      case PublicDemoInterviewStrictness.easy:
        out.add(
          PublicDemoInterviewFactor(
            attended ? '易しい案件で同席すると、構えすぎに見える' : '易しい案件なので、本人だけで十分',
            good: !attended,
          ),
        );
      case PublicDemoInterviewStrictness.normal:
        break;
    }
    if (prefersAlone) {
      out.add(
        PublicDemoInterviewFactor(
          attended ? '本人は一人の方が話せるタイプ' : '本人は一人の方が話せるタイプ',
          good: !attended,
        ),
      );
    }
    return out;
  }
}
