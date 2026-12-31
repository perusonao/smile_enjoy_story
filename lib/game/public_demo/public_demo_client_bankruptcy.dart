import 'public_demo_assignment.dart';
import 'public_demo_assignment_pricing.dart';
import 'public_demo_client_book.dart';
import 'public_demo_client_catalog.dart';
import 'public_demo_numbers.dart';
import 'public_demo_rng.dart';
import 'public_demo_stage4_rules.dart';
import 'public_demo_state.dart';

/// 取引先の倒産（準委任契約は、委任者の破産手続開始で終了する）.
///
/// 流れは必ず3か月の締めをまたぐ。突然は倒れない。
///
/// 1. 兆し1: ある月の締めで、取引先の支払いが遅れ始める（その取引先は、翌月
///    から新しい案件を出さない）.
/// 2. 兆し2: 次の締めで、良くない噂が流れる.
/// 3. 倒産: さらに次の締めで破産手続きが始まり、その取引先に参画している
///    全員（社員・BP人材）の契約が同じ月末で終わる。社員は翌月から待機.
///
/// まれな出来事: 締め1回につき [omenChancePercent]% で兆しが始まり、1年に
/// 1社まで。ほかに案件を出せる取引先がない会社には起きない（倒れたあとに
/// 出せる案件がなくなる行き止まりを避ける）.
class PublicDemoClientBankruptcy {
  const PublicDemoClientBankruptcy._();

  static bool get enabled => PublicDemoStage4Rules.randomEventsEnabled;

  /// 締め1回あたりの、兆しが始まる確率（％）.
  static const int omenChancePercent = 2;

  /// 兆しが始まるのはこの月の締めから（月の出来事が始まる7月と同じ）.
  static const int firstOmenMonth = 7;

  /// 兆しが始まった締めから、倒産する締めまでの月数.
  static const int warningMonths = 2;

  static const String endReason = '取引先の倒産で終了';

  /// 倒産まで終わっていない、兆しの出ている取引先.
  static ({String clientId, int since})? activeOmen(PublicDemoClientBook book) {
    for (final e in book.omenMonths.entries) {
      if (!book.bankruptMonths.containsKey(e.key)) {
        return (clientId: e.key, since: e.value);
      }
    }
    return null;
  }

  /// [month] の締めで倒産する取引先（いなければ null）.
  static String? bankruptAtCloseOf(PublicDemoClientBook book, int month) {
    final omen = activeOmen(book);
    return omen != null && month >= omen.since + warningMonths
        ? omen.clientId
        : null;
  }

  /// [assignment] の参画先の取引先（案件の id か、id のない契約は
  /// [PublicDemoAssignment.clientId]）.
  static String? clientOf(
    PublicDemoState state,
    PublicDemoAssignment assignment,
  ) =>
      assignment.clientId ??
      PublicDemoAssignmentPricing.clientIdFor(state, assignment);

  /// [month] の締めで兆しが始まる取引先（始まらなければ null）.
  /// [workingClientIds] は、締めのあとも参画している人がいる取引先.
  static String? drawOmen({
    required PublicDemoState state,
    required PublicDemoClientBook book,
    required int month,
    required Set<String> workingClientIds,
  }) {
    // 倒産の締めが最後の月（年度末は契約を動かさない）より前に来る月だけ.
    if (!enabled ||
        month < firstOmenMonth ||
        month + warningMonths >= state.runEndMonth ||
        activeOmen(book) != null) {
      return null;
    }
    final year = PublicDemoCalendar.yearOf(month);
    if (book.omenMonths.values.any(
      (m) => PublicDemoCalendar.yearOf(m) == year,
    )) {
      return null;
    }
    bool canOffer(String id) =>
        !book.bankruptMonths.containsKey(id) && book.kindsFor(id).isNotEmpty;
    // 帳簿の順（clientOrder）で並べ、セーブの読み直しで結果が変わらないように.
    final targets = [
      for (final id in book.clientIds)
        if (workingClientIds.contains(id) &&
            !book.bankruptMonths.containsKey(id) &&
            book.clientIds.any((other) => other != id && canOffer(other)))
          id,
    ];
    if (targets.isEmpty) return null;
    final random = PublicDemoRng.random(
      runSeed: state.runSeed,
      month: month,
      namespace: PublicDemoRngNamespace.clientBankruptcy,
      identifier: 'omen',
    );
    if (random.nextInt(100) >= omenChancePercent) return null;
    return targets[random.nextInt(targets.length)];
  }

  /// 兆しの知らせ（最初の知らせから、影響を受ける全員と未入金の内訳を出す）.
  static String paymentDelayText(
    String clientId, {
    required List<String> people,
    required List<({String name, int yen})> unpaid,
  }) =>
      '気になる兆し：${PublicDemoCompanyCatalog.nameOf(clientId)}の支払いが遅れています。'
      '新しい案件の募集も止まりました'
      '${exposureText(people: people, unpaid: unpaid)}';

  static String rumorText(
    String clientId, {
    required List<String> people,
    required List<({String name, int yen})> unpaid,
  }) =>
      '気になる噂：${PublicDemoCompanyCatalog.nameOf(clientId)}は資金繰りが厳しいらしい。'
      '倒産すると参画中の${people.length}人の契約が同時に終わります'
      '${exposureText(people: people, unpaid: unpaid)}';

  /// 影響を受ける全員の名前と、まだ入金されていない今月分の売上の内訳.
  /// このゲームでは締めた月の売上は倒産しても翌月入るので、そう書く.
  static String exposureText({
    required List<String> people,
    required List<({String name, int yen})> unpaid,
  }) {
    // 内訳を足すと合計になるように、1人ずつ万円に丸めてから足す.
    final total = unpaid.fold<int>(
      0,
      (sum, u) => sum + PublicDemoNumbers.man(u.yen),
    );
    return '\n影響を受ける全員（${people.length}人）：'
        '${people.isEmpty ? 'なし' : people.join('・')}'
        '${unpaid.isEmpty ? '' : '\n未入金 $total万円（来月入金予定）＝'
                  '${unpaid.map((u) => '${u.name} ${_man(u.yen)}').join('・')}'
                  '\n※倒産しても、締めた月の分は入金されます'}';
  }

  static String _man(int yen) => '${PublicDemoNumbers.man(yen)}万円';

  static String bankruptcyText(String clientId, List<String> names) =>
      '取引先の倒産：${PublicDemoCompanyCatalog.nameOf(clientId)}の破産手続きが始まりました。'
      '準委任契約は終了し、${names.isEmpty ? '参画中の人はいませんでした' : '${names.join('・')}は来月から待機です'}';
}
