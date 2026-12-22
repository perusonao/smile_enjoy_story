import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_reputation.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';

/// 公開版4〜9月検証: 評判のバッジを押すと開く説明。何に効くか、何で上下するか、
/// 退職・満足度の低い社員とどうつながるかを1枚で読める.
class PublicDemoReputationExplanation {
  const PublicDemoReputationExplanation._();

  /// 「評判が上下すると何が起きるか」の行.
  static List<String> effects() => [
    '評判が${PublicDemoReputation.fewerApplicantsBelow}未満になると、'
        '有料求人に来る応募者が1人減ります。',
    '新しく来る応募者の希望月給が変わります。評判${PublicDemoReputation.initial}で'
        '±0、10下がるごとに+${publicDemoManYen(PublicDemoReputation.salaryStep)}'
        '（最大+${publicDemoManYen(PublicDemoReputation.salaryStep * 3)}）、'
        '高いと−${publicDemoManYen(PublicDemoReputation.salaryStep)}。'
        'いまいる社員の給与は変わりません。',
  ];

  /// 「回復する方法」の行（小幅。どれも費用か手間がかかる）.
  static List<String> recoveries() => [
    '契約更新が通った月 +${PublicDemoReputation.renewalGain}。賞与の増額は1人 +1（最大+3）。',
    '福利厚生は「手厚い」が毎月 +${PublicDemoReputation.generousWelfareGain}、'
        '「充実」が${PublicDemoReputation.fulfillingWelfareGainEveryMonths}か月に1回 +1。',
    'Pマーク取得で +${PublicDemoReputation.pmarkGain}、'
        'ISMS取得で +${PublicDemoReputation.ismsGain}（1回だけ）。'
        '毎月の回復は最大+${PublicDemoReputation.maxMonthlyRecovery}。費用がかかります。',
  ];

  /// 下限の説明.
  static String floorNote() =>
      '評判が${PublicDemoReputation.effectFloor}以下でも、応募と希望給与への効きはそれ以上悪くなりません。'
      '評判が0でも有料求人の応募は${PublicDemoReputation.guaranteedPaidApplicants}人は来ます。';

  /// 「月末の締めで何によって上下するか」の行.
  static List<String> changes() => [
    '社員が1人退職すると−${PublicDemoReputation.departurePenalty}。'
        '満足度${PublicDemoReputation.lowSatisfactionThreshold}未満の社員1人につき'
        '−${PublicDemoReputation.lowSatisfactionPenalty}'
        '（最大−${PublicDemoReputation.maxLowSatisfactionPenalty}）。',
    '退職がなく平均満足度が${PublicDemoReputation.goodAverageSatisfaction}以上の月は'
        '+${PublicDemoReputation.goodMonthBonus}。月の出来事の判断でも上下します。',
  ];

  /// 退職・満足度の低さとのつながり（1行）.
  static String chain() => '満足度が下がる→評判が下がる→応募が減り、希望月給が上がる。1on1や昇給で守れます。';
}

Future<void> showPublicDemoReputationSheet(
  BuildContext context,
  PublicDemoReputationBadgeData data,
) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxWidth: PublicDemoSheetMetrics.maxWidth,
      maxHeight: height > 0 ? height * 0.92 : double.infinity,
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const Key('public-demo-reputation-sheet'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: '会社の評判　'),
                  TextSpan(
                    text: '${data.label}${data.value}',
                    style: TextStyle(color: data.color),
                  ),
                ],
              ),
              key: const Key('public-demo-reputation-sheet-title'),
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            Text(
              '0〜100で、${PublicDemoReputation.initial}から始まります'
              '（良い65以上・ふつう45以上・下がり気味30以上・それ未満は悪い）。',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 10),
            _section('何に効くか', PublicDemoReputationExplanation.effects()),
            const SizedBox(height: 8),
            if (data.recentLines.isNotEmpty) ...[
              Container(
                key: const Key('public-demo-reputation-sheet-recent'),
                child: _recentMoves(data.recentLines.take(2).toList()),
              ),
              const SizedBox(height: 8),
            ],
            _section('月末に何で上下するか', PublicDemoReputationExplanation.changes()),
            const SizedBox(height: 8),
            Container(
              key: const Key('public-demo-reputation-sheet-recoveries'),
              child: _section('回復する方法', [
                ...PublicDemoReputationExplanation.recoveries(),
                PublicDemoReputationExplanation.floorNote(),
              ]),
            ),
            const SizedBox(height: 8),
            Container(
              key: const Key('public-demo-reputation-sheet-chain'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: PublicDemoFrameColors.hiyori,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '退職・満足度とのつながり：${PublicDemoReputationExplanation.chain()}',
                style: const TextStyle(fontSize: 12, height: 1.35),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _section(String title, List<String> lines) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      title,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
    ),
    for (final line in lines)
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('・', style: TextStyle(fontSize: 12, height: 1.35)),
            Expanded(
              child: Text(
                line,
                style: const TextStyle(fontSize: 12, height: 1.35),
              ),
            ),
          ],
        ),
      ),
  ],
);

/// 最近の動き（2026-12-22）: 直近の月は「何が何点動いたか」を1行ずつの内訳で、
/// その前の月は1行で出す.
Widget _recentMoves(List<String> lines) {
  final first = lines.first;
  final space = first.indexOf(' ');
  final move = space < 0
      ? null
      : PublicDemoReputation.parseMove(first.substring(space + 1));
  if (move == null) return _section('最近の動き（理由つき）', lines);
  final month = first.substring(0, space);
  final sign = move.delta == 0
      ? '±0'
      : PublicDemoReputation.signedText(move.delta);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        '最近の動き（内訳）',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          '$month 評判 ${move.from}→${move.to}（$sign）',
          key: const Key('public-demo-reputation-sheet-latest'),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
      for (final reason in move.reasons)
        Padding(
          padding: const EdgeInsets.only(left: 10, top: 1),
          child: Text(
            '・$reason',
            style: const TextStyle(fontSize: 12, height: 1.3),
          ),
        ),
      for (final line in lines.skip(1))
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            line,
            style: const TextStyle(fontSize: 11.5, color: Colors.black54),
          ),
        ),
    ],
  );
}
