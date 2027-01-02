import 'public_demo_contract.dart';
import 'public_demo_month_label.dart';
import 'public_demo_play_mode.dart';

/// 契約期間の表示（2026-12-31 朝テストプレイで統一）: どの画面でも
/// **開始月と終了月**を「5月〜9月末」の形で出す. 残りの月数は今月を含めて
/// 数える。開始月は、実際に請求が始まる（始まった）月で、試用期間を含む.
class PublicDemoContractPeriod {
  const PublicDemoContractPeriod._();

  /// [month] を含めた、[endMonth] の末までの残り月数（最小1）.
  static int remainingMonths(int month, int endMonth) {
    final left = endMonth - month + 1;
    return left < 1 ? 1 : left;
  }

  /// 「5月〜9月末」. 1年以上にわたる期間は年目も付ける.
  static String range(int startMonth, int endMonth) {
    if (endMonth - startMonth >= 12) {
      String withYear(int m) =>
          '${PublicDemoCalendar.yearOf(m)}年目${publicDemoMonthLabel(m)}';
      return '${withYear(startMonth)}〜${withYear(endMonth)}末';
    }
    return '${publicDemoMonthLabel(startMonth)}〜'
        '${publicDemoMonthLabel(endMonth)}末';
  }

  /// 6月末までの試用期間に添える注記. 7月より前に始まった契約は、6月の継続の
  /// 確認を通ってから7月以降の期間に入る（2027-01-02 朝テストプレイ: 期間中の
  /// 契約に見えるのに継続を確かめられた）.
  static const String trialNote = '（試用6月末まで）';

  /// [startMonth] から働き始めるオファーに添える短い注記（試用がなければ空）.
  /// オファー比較の期間チップは幅が狭いので、短くする.
  static String offerTrialNote(int startMonth) =>
      startMonth < PublicDemoContract.firstTermMonth ? '・試用' : '';

  /// [month]（今月）から見た期間. 続いている契約は「5月〜9月末（あと3か月）」、
  /// 今月で終わるなら「（今月まで）」、これから始まるなら「（来月から）」、
  /// 終わった契約は期間だけ.
  static String label(int month, int startMonth, int endMonth) {
    final base = range(startMonth, endMonth);
    if (month > endMonth) return base;
    if (month < startMonth) {
      return startMonth - month == 1 ? '$base（来月から）' : base;
    }
    final left = remainingMonths(month, endMonth);
    return left <= 1 ? '$base（今月まで）' : '$base（あと$leftか月）';
  }

  /// 契約の開始月. [monthsCredited] はこれまでに請求した月数、[working] は
  /// 今月が請求の対象か、[monthClosed] は今月の締めが済んでいる（年度末）か.
  static int startMonth({
    required int month,
    required int monthsCredited,
    required bool working,
    bool monthClosed = false,
  }) {
    if (monthsCredited > 0) {
      final start = month - monthsCredited + (monthClosed ? 1 : 0);
      return start < 1 ? 1 : start;
    }
    return working ? month : month + 1;
  }
}
