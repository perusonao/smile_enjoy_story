// Dev-only reporting script — NOT part of the shipped app.
//
// 精算幅（2026-12-27）のシード検証: 生成される案件の精算幅の割合と、
// 超過・控除が出る月の割合、単価に対する請求額の増減を出す.
//
//   dart run tool/report_public_demo_settlement.dart [seedCount]
//
// ignore_for_file: avoid_print
import 'package:smile_enjoy_story/game/public_demo/public_demo_project_generator.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_settlement.dart';

void main(List<String> args) {
  final seeds = args.isNotEmpty ? int.parse(args.first) : 1000;
  const price = 700000;
  final offers = <String, int>{};
  var offerTotal = 0;
  var months = 0, over = 0, under = 0, billed = 0, inStandard = 0;
  for (var seed = 0; seed < seeds; seed++) {
    for (var month = 4; month <= 15; month++) {
      final candidates = PublicDemoSeededProjectGenerator.forMonth(
        runSeed: seed,
        month: month,
      );
      for (final c in candidates) {
        final range = c.project.settlementRange;
        offers[range.label] = (offers[range.label] ?? 0) + 1;
        offerTotal++;
      }
      // その月の1件目の案件に入った場合の精算.
      final project = candidates.first.project;
      final hours = PublicDemoSettlement.hoursFor(
        runSeed: seed,
        month: month,
        engineerId: 'eng-01',
        caseId: project.id,
      );
      final range = project.settlementRange;
      months++;
      if (hours > range.upperHours) over++;
      if (hours < range.lowerHours) under++;
      if (hours >= 140 && hours <= 180) inStandard++;
      billed += range.settle(price, hours);
    }
  }
  String pct(int n, int total) => '${(n * 100 / total).toStringAsFixed(1)}%';
  print('seeds 0..${seeds - 1}');
  print('精算幅（案件 $offerTotal件）:');
  for (final e
      in offers.entries.toList()..sort((a, b) => b.value.compareTo(a.value))) {
    print('  ${e.key}: ${pct(e.value, offerTotal)}');
  }
  print('稼働月 $months件: 超過 ${pct(over, months)} / 控除 ${pct(under, months)}');
  print('稼働時間が140〜180hの月: ${pct(inStandard, months)}');
  print(
    '請求額の平均（単価比）: '
    '${(billed * 100 / (months * price)).toStringAsFixed(2)}%',
  );
}
