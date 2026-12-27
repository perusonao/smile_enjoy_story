import '../../domain/domain.dart';
import 'public_demo_client_book.dart';
import 'public_demo_play_mode.dart';
import 'public_demo_rng.dart';

/// 精算幅（超過・控除精算）の、公開版のルール.
///
/// 精算幅の分布: 株式会社Ouverの集計
/// （https://ouver.co.jp/column/1070/, 2026年9〜12月、精算幅の記載があった
/// 案件紹介メール3,727件）で約74%が140〜180時間。残りの約26%の内訳はこの
/// 出典からは取れていないので、ゲーム側で決めた値（[distribution]）.
/// 根拠と設計: `docs/decisions/SES_SETTLEMENT-RANGE_2026-12-27.md`.
///
/// 精算幅も稼働時間も `(runSeed, 案件, 月)` から毎回同じ値が出るので、
/// セーブには書かない.
abstract final class PublicDemoSettlement {
  /// (精算幅, 出る割合%). 合計100.
  static const List<(SettlementRange, int)> distribution = [
    (SettlementRange.standard, 74),
    (SettlementRange(150, 180), 8),
    (SettlementRange(150, 200), 7),
    (SettlementRange(140, 160), 6),
    (SettlementRange(160, 200), 5),
  ];

  /// 画面で「繁忙月なら」「閑散月なら」の受取額を見せるときの稼働時間.
  static const int busyHours = 190;
  static const int quietHours = 135;

  /// 暦の月ごとの標準的な稼働時間（8時間×営業日のおおよその値）.
  static const Map<int, int> baseHoursByCalendarMonth = {
    1: 152,
    2: 144,
    3: 176,
    4: 168,
    5: 144,
    6: 168,
    7: 168,
    8: 152,
    9: 168,
    10: 176,
    11: 160,
    12: 168,
  };

  /// 現場・月ごとのぶれ（時間）。`(値, 割合%)`, 合計100.
  static const List<(int, int)> hoursVariation = [
    (-8, 15),
    (-4, 20),
    (0, 25),
    (4, 15),
    (8, 15),
    (24, 10), // 納期前などの繁忙
  ];

  /// 単価の横に並べる精算幅（「・精算140-180h」）.
  static String suffix(SettlementRange range) => '・精算${range.label}';

  /// 「繁忙190h 74万円・閑散135h 67万円」: 同じ単価でも精算幅で受取が変わる.
  static String scenarioLine(int price, SettlementRange range) =>
      '繁忙${busyHours}h ${amountLabel(range.settle(price, busyHours))}・'
      '閑散${quietHours}h ${amountLabel(range.settle(price, quietHours))}';

  /// 万円（小数第1位まで。ちょうどなら整数）.
  static String amountLabel(int yen) {
    final text = (yen / 10000).toStringAsFixed(1);
    return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}万円';
  }

  /// 案件の精算幅の鍵。帳簿の案件は月が変わっても同じ幅にする.
  static String caseKeyFor(String caseId) {
    final offer = PublicDemoClientBook.parseId(caseId);
    return offer == null ? caseId : 'book:${offer.clientId}:${offer.kind.name}';
  }

  /// [caseId]（案件id。案件idのない契約は案件名）の精算幅.
  static SettlementRange rangeFor({
    required int runSeed,
    required String caseId,
  }) {
    var roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: 4,
      namespace: PublicDemoRngNamespace.settlementRange,
      identifier: caseKeyFor(caseId),
    ).nextInt(100);
    for (final (range, percent) in distribution) {
      if (roll < percent) return range;
      roll -= percent;
    }
    return SettlementRange.standard;
  }

  /// [month]（内部の月）に、[engineerId] が [caseId] の現場で働く時間.
  static int hoursFor({
    required int runSeed,
    required int month,
    required String engineerId,
    required String caseId,
  }) {
    var roll = PublicDemoRng.random(
      runSeed: runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.workHours,
      identifier: '$engineerId:${caseKeyFor(caseId)}',
    ).nextInt(100);
    var variation = 0;
    for (final (hours, percent) in hoursVariation) {
      if (roll < percent) {
        variation = hours;
        break;
      }
      roll -= percent;
    }
    return baseHoursByCalendarMonth[PublicDemoCalendar.calendarMonth(month)]! +
        variation;
  }
}

/// 1人の1か月の精算の結果.
class PublicDemoSettlementResult {
  const PublicDemoSettlementResult({
    required this.price,
    required this.range,
    required this.hours,
  });

  /// 契約の単価（円/月）.
  final int price;
  final SettlementRange range;
  final int hours;

  /// この月に請求する額（円）.
  int get amount => range.settle(price, hours);

  /// 単価との差（超過は正、控除は負）.
  int get adjustment => amount - price;
}
