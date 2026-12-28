// Dev-only reporting script — NOT part of the shipped app.
//
// 案件の働き方比率の実測。取引先の帳簿の案件（取引先×種類）をシードごとに引き、
// 勤務形態の割合と、単価・希望との合否（満足度・面談の減点）への影響を出す。
//
// Run with:
//   dart run tool/report_public_demo_work_style_ratio.dart [seedCount] [seedOffset]
//
// ignore_for_file: avoid_print

import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_work_style.dart';

void main(List<String> args) {
  final seedCount = args.isNotEmpty ? int.parse(args[0]) : 1000;
  final seedOffset = args.length > 1 ? int.parse(args[1]) : 0;
  final counts = {for (final s in PublicDemoWorkStyle.values) s: 0};
  var total = 0;
  var rateSum = 0;
  for (var seed = seedOffset; seed < seedOffset + seedCount; seed++) {
    for (final clientId in PublicDemoClientBook.clientOrder) {
      for (final kind in PublicDemoOfferKind.values) {
        final style = PublicDemoWorkStyle.draw(
          runSeed: seed,
          projectId: PublicDemoClientBook.idFor(4, clientId, kind),
        );
        counts[style] = counts[style]! + 1;
        total++;
        rateSum += PublicDemoClientBook.rateFor(
          runSeed: seed,
          month: 4,
          clientId: clientId,
          kind: kind,
        );
      }
    }
  }
  double share(PublicDemoWorkStyle s) => counts[s]! / total;
  String pct(double v) => '${(v * 100).toStringAsFixed(2)}%';

  print('seeds $seedOffset..${seedOffset + seedCount - 1}, 案件 $total件');
  for (final s in PublicDemoWorkStyle.values) {
    print('${s.label}: ${pct(share(s))}（設定 ${s.weight}%）');
  }
  print(
    '一部リモート（週3出社＋ハイブリッド）: '
    '${pct(share(PublicDemoWorkStyle.weeklyThree) + share(PublicDemoWorkStyle.hybrid))}',
  );
  print('4月の平均単価: ${(rateSum / total).toStringAsFixed(0)}円');
  for (final preference in PublicDemoWorkPreference.values) {
    var satisfaction = 0.0;
    var penalty = 0.0;
    var mismatch = 0.0;
    for (final s in PublicDemoWorkStyle.values) {
      final fit = preference.fitFor(s);
      satisfaction += share(s) * fit.satisfactionDelta;
      penalty += share(s) * fit.interviewPenalty;
      if (fit != PublicDemoWorkFit.ok) mismatch += share(s);
    }
    print(
      '希望「${preference.label}」: 合わない案件 ${pct(mismatch)} / '
      '満足度の期待値 毎月${satisfaction.toStringAsFixed(3)} / '
      '面談の減点の期待値 ${penalty.toStringAsFixed(3)}',
    );
  }
}
