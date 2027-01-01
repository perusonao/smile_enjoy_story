import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_cash_forecast.dart';
import '../../../game/public_demo/public_demo_founding_loan.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_story_event.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';

/// 序盤の資金繰り（5年・10年テストプレイ 2026-12-21）: 「お金の道」.
///
/// 参画が決まっても、現金が増えるのはずっと先（決定→稼働・売上→入金）。
/// その間は現金が減るので、5月の創業融資の判断の重みが初見では分からない。
/// ホームに1本だけ出す帯で、説明を読まなくても「今は決める月、入金は
/// 再来月末、5月は融資、待機の人は人件費だけ出る」が絵と色で分かるようにする.
///
/// 数字は新しく作らない。月末の現金は今月の見込み（[PublicDemoMoneyOutlook]）と
/// 確定情報だけの [PublicDemoCashForecast] の増減、待機の人件費は
/// [PublicDemoFrameDisplay.laborCostOf]（給与×1.15）をそのまま読む.
enum PublicDemoRoadStep {
  /// 案件への参画を決める（受注）.
  decide('参画決定', Icons.edit_note, Color(0xFF1E88E5)),

  /// 稼働して売上が立つ（請求は月末、現金はまだ入らない）.
  work('稼働・売上', Icons.apartment, PublicDemoFacePalette.working),

  /// 売上が現金で入る（稼働の翌月末）.
  pay('入金', Icons.savings, Color(0xFFF9A825));

  const PublicDemoRoadStep(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

/// 駅の状態: これから（todo）／今ここ（now）／済み（done）.
enum PublicDemoRoadMark { todo, now, done }

/// 5月の創業融資の札.
enum PublicDemoRoadLoan {
  /// まだ決めていない.
  undecided,

  /// 借りた.
  taken,

  /// 見送った.
  skipped,
}

class PublicDemoRoadStation {
  const PublicDemoRoadStation({
    required this.step,
    required this.month,
    required this.mark,
    required this.monthEndCash,
    this.people = 0,
    this.amount,
    this.includesBonus = false,
  });

  final PublicDemoRoadStep step;

  /// 内部の月番号（表示は [publicDemoMonthLabel]）.
  final int month;
  final PublicDemoRoadMark mark;

  /// この月末の現金の見込み.
  final int monthEndCash;

  /// 「決定済み」の駅に出す人数.
  final int people;

  /// 「入金」の駅に、わかっている入金額（なければ null）.
  final int? amount;

  /// この月末の現金から、査定前の賞与の見込みを引いている.
  final bool includesBonus;

  String get monthLabel => publicDemoMonthLabel(month);
}

class PublicDemoCashRoadData {
  const PublicDemoCashRoadData({
    required this.stations,
    required this.cashNow,
    this.loan,
    this.loanMonth,
    this.waitingCount = 0,
    this.waitingLabor = 0,
  });

  /// 3つの駅（今月から3か月）.
  final List<PublicDemoRoadStation> stations;
  final int cashNow;

  /// 創業融資の札（5月まで。それ以外は null）と、その月.
  final PublicDemoRoadLoan? loan;
  final int? loanMonth;

  /// 待機の人数と、その人件費の合計（円）.
  final int waitingCount;
  final int waitingLabor;

  /// 最初の入金（6月末）まで出す.
  static const int lastMonth = 6;

  static PublicDemoCashRoadData? of(PublicDemoAggregate aggregate) {
    final state = aggregate.state;
    final outlook = aggregate.moneyOutlook;
    if (state.isFinanciallyTerminal ||
        state.isCloseBlocked ||
        outlook == null ||
        state.month < 4 ||
        state.month > lastMonth) {
      return null;
    }
    var working = 0, pending = 0, waiting = 0, waitingLabor = 0;
    for (final face in PublicDemoFrameDisplay.facesOf(aggregate)) {
      // 営業へ移った人は案件に出ない（待機にも数えない）.
      if (PublicDemoFrameDisplay.isInSales(aggregate, face.engineerId)) {
        continue;
      }
      switch (face.workState) {
        case PublicDemoFaceState.working:
          working++;
        case PublicDemoFaceState.pending:
          pending++;
        case PublicDemoFaceState.waiting || PublicDemoFaceState.danger:
          waiting++;
          waitingLabor += PublicDemoFrameDisplay.laborCostOf(
            aggregate,
            face.engineerId,
          );
      }
    }

    // 月末の現金: 今月は見込み（上部バーと同じ）、先は確定情報の増減を足す.
    final forecast = aggregate.cashForecast();
    final cash = <int>[outlook.closingCash];
    for (var i = 1; i < 3; i++) {
      final delta = i < forecast.months.length
          ? forecast.months[i].closingCash - forecast.months[i - 1].closingCash
          : 0;
      cash.add(cash.last + delta);
    }

    // 駅の並び. 稼働中の人がいれば今月は稼働・売上（今月すでに入金があれば
    // 入金）、参画決定済みなら決定は済み、誰も決まっていなければ今月決める.
    const decide = PublicDemoRoadStep.decide;
    const work = PublicDemoRoadStep.work;
    const pay = PublicDemoRoadStep.pay;
    final List<PublicDemoRoadStep> steps;
    final PublicDemoRoadMark first;
    if (working > 0) {
      steps = outlook.incomeThisMonth > 0 ? [pay, pay, pay] : [work, pay, pay];
      first = PublicDemoRoadMark.now;
    } else {
      steps = [decide, work, pay];
      first = pending > 0 ? PublicDemoRoadMark.done : PublicDemoRoadMark.now;
    }
    final stations = [
      for (var i = 0; i < 3; i++)
        PublicDemoRoadStation(
          step: steps[i],
          month: state.month + i,
          mark: i == 0 ? first : PublicDemoRoadMark.todo,
          monthEndCash: cash[i],
          people: steps[i] == decide ? pending : 0,
          includesBonus:
              i > 0 &&
              i < forecast.months.length &&
              forecast.months[i].assumedBonus > 0,
          // 入金の駅: その月に確定している入金（なければ0＝「入金なし」）.
          amount: steps[i] != pay
              ? null
              : i == 0
              ? outlook.incomeThisMonth
              : i < forecast.months.length
              ? forecast.months[i].cashReceived
              : null,
        ),
    ];

    // 5月の創業融資（5月だけ・1回だけ）: 5月までのあいだ出す.
    PublicDemoRoadLoan? loan;
    if (state.month <= PublicDemoFoundingLoan.offerMonth) {
      final choice = aggregate.management.storyChoiceFor(
        PublicDemoStoryEventKind.foundingLoan.key,
      );
      // 会計タブの「借りる」ボタンで借りたときは、判断の選択の記録がない.
      // 借りた事実（状態）を先に見て、借りたあとは「決める」の案内を出さない
      // （2026-12-22）.
      loan = state.foundingLoanTaken
          ? PublicDemoRoadLoan.taken
          : choice == null
          ? PublicDemoRoadLoan.undecided
          : choice == PublicDemoStoryEvent.skipOptionId
          ? PublicDemoRoadLoan.skipped
          : PublicDemoRoadLoan.taken;
    }
    return PublicDemoCashRoadData(
      stations: stations,
      cashNow: state.cash,
      loan: loan,
      loanMonth: loan == null ? null : PublicDemoFoundingLoan.offerMonth,
      waitingCount: waiting,
      waitingLabor: waitingLabor,
    );
  }

  /// 駅の見出し. まだ誰も決まっていない今月は「決定」と言わない.
  static String labelOf(PublicDemoRoadStation s) =>
      s.step == PublicDemoRoadStep.decide && s.mark != PublicDemoRoadMark.done
      ? '参画を決める'
      : s.step.label;

  /// 画面を読み上げるときの文.
  String get semanticLabel {
    final parts = [
      for (final s in stations)
        '${s.monthLabel}${s.step == PublicDemoRoadStep.pay ? '末' : ''}'
            '${labelOf(s)}'
            '${s.mark == PublicDemoRoadMark.now
                ? '（今ここ）'
                : s.mark == PublicDemoRoadMark.done
                ? '（済み）'
                : ''}'
            '、月末の現金${publicDemoManYen(s.monthEndCash)}'
            '${s.includesBonus ? '（賞与の見込み込み）' : ''}',
    ];
    return [
      'お金の道。${parts.join('。')}',
      if (loan == PublicDemoRoadLoan.undecided)
        '${publicDemoMonthLabel(loanMonth!)}は創業融資'
            '${publicDemoManYen(PublicDemoFoundingLoan.principal)}を決める月',
      if (waitingCount > 0)
        '待機$waitingCount人、人件費が月に${publicDemoManYen(waitingLabor)}出ていく',
    ].join('。');
  }
}

/// ホームが狭い月に「お金の道」を詰めて出すための指定（2026-12-30）.
class PublicDemoCashRoadDensity extends InheritedWidget {
  const PublicDemoCashRoadDensity({
    super.key,
    required this.compact,
    required super.child,
  });

  final bool compact;

  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<PublicDemoCashRoadDensity>()
          ?.compact ??
      false;

  @override
  bool updateShouldNotify(PublicDemoCashRoadDensity old) =>
      old.compact != compact;
}

/// 「お金の道」の帯: 3つの駅（色つきの丸・月・月末の現金の棒）を矢印でつなぎ、
/// 下に5月の融資と待機の人件費の札を並べる。押すと内訳シートが開く.
class PublicDemoCashRoad extends StatelessWidget {
  const PublicDemoCashRoad({super.key, required this.data, this.onTap});

  final PublicDemoCashRoadData data;
  final VoidCallback? onTap;

  static const Color _drop = Color(0xFFEF6C00);
  static const Color _rise = PublicDemoFacePalette.working;
  static const Color _bank = Color(0xFF3949AB);

  @override
  Widget build(BuildContext context) {
    final compact = PublicDemoCashRoadDensity.of(context);
    final scheme = Theme.of(context).colorScheme;
    final maxCash = [
      data.cashNow,
      for (final s in data.stations) s.monthEndCash,
    ].reduce((a, b) => a > b ? a : b);
    final chips = <Widget>[
      if (data.loan case final loan?) _loanChip(loan, compact),
      if (data.waitingCount > 0) _waitingChip(compact),
    ];
    return Semantics(
      container: true,
      button: onTap != null,
      label: data.semanticLabel,
      excludeSemantics: true,
      child: Material(
        key: const Key('public-demo-cash-road'),
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: 4,
              vertical: compact ? 1 : 4,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < data.stations.length; i++) ...[
                      if (i > 0) _arrow(scheme),
                      Expanded(
                        child: _station(
                          i,
                          data.stations[i],
                          previousCash: i == 0
                              ? data.cashNow
                              : data.stations[i - 1].monthEndCash,
                          maxCash: maxCash,
                          compact: compact,
                        ),
                      ),
                    ],
                  ],
                ),
                if (chips.isNotEmpty) ...[
                  SizedBox(height: compact ? 1 : 3),
                  Row(
                    children: [
                      for (var i = 0; i < chips.length; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(child: chips[i]),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _arrow(ColorScheme scheme) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Icon(Icons.chevron_right, size: 14, color: scheme.outline),
  );

  Widget _station(
    int index,
    PublicDemoRoadStation station, {
    required int previousCash,
    required int maxCash,
    required bool compact,
  }) {
    final color = station.step.color;
    final now = station.mark == PublicDemoRoadMark.now;
    final done = station.mark == PublicDemoRoadMark.done;
    final cash = station.monthEndCash;
    final barColor = cash < 0
        ? PublicDemoFacePalette.danger
        : cash < previousCash
        ? _drop
        : _rise;
    final fraction = cash <= 0 || maxCash <= 0
        ? 0.0
        : (cash / maxCash).clamp(0.0, 1.0);
    final cashText = switch (station.amount) {
      final amount? when amount > 0 =>
        '入金+${(amount / 10000).round()}万 → ${publicDemoManYen(cash)}',
      0 => '入金なし → ${publicDemoManYen(cash)}',
      _ => '月末 ${publicDemoManYen(cash)}',
    };
    return Container(
      key: Key('public-demo-cash-road-step-$index'),
      padding: EdgeInsets.symmetric(horizontal: 3, vertical: compact ? 0 : 2),
      decoration: BoxDecoration(
        color: now ? color.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: now ? color : Colors.transparent,
          width: now ? 2 : 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: done || now ? color : color.withValues(alpha: 0.4),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  done ? Icons.check : station.step.icon,
                  size: 12,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    PublicDemoCashRoadData.labelOf(station),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: now || done ? color : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              [
                '${station.monthLabel}${station.step == PublicDemoRoadStep.pay ? '末' : ''}',
                if (now) '今ここ',
                if (done && station.people > 0) '${station.people}人決定',
              ].join('・'),
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: now ? FontWeight.w800 : FontWeight.w500,
                color: now ? color : null,
              ),
            ),
          ),
          // 詰めるときは棒を省く（月末の現金は下の数字と色で分かる）.
          if (!compact) ...[
            const SizedBox(height: 2),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: Stack(
                children: [
                  Container(height: 5, color: const Color(0x1F000000)),
                  FractionallySizedBox(
                    widthFactor: fraction,
                    child: Container(height: 5, color: barColor),
                  ),
                ],
              ),
            ),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              cashText,
              key: Key('public-demo-cash-road-cash-$index'),
              maxLines: 1,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: cash < 0 ? PublicDemoFacePalette.danger : barColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip({
    required Key key,
    required IconData icon,
    required String text,
    required Color color,
    required bool filled,
    required bool compact,
    Color? iconColor,
  }) => Container(
    key: key,
    padding: EdgeInsets.symmetric(horizontal: 6, vertical: compact ? 0 : 3),
    decoration: BoxDecoration(
      color: filled ? color : color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: color),
    ),
    child: Row(
      children: [
        Icon(
          icon,
          size: 15,
          color: filled ? Colors.white : (iconColor ?? color),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: filled ? Colors.white : (iconColor ?? color),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _loanChip(PublicDemoRoadLoan loan, bool compact) {
    final month = publicDemoMonthLabel(data.loanMonth!);
    final principal = publicDemoManYen(PublicDemoFoundingLoan.principal);
    return switch (loan) {
      PublicDemoRoadLoan.undecided => _chip(
        compact: compact,
        key: const Key('public-demo-cash-road-loan'),
        icon: Icons.account_balance,
        text: '$month 創業融資$principalを決める',
        color: _bank,
        filled: true,
      ),
      PublicDemoRoadLoan.taken => _chip(
        compact: compact,
        key: const Key('public-demo-cash-road-loan'),
        icon: Icons.account_balance,
        text: '創業融資 借りた',
        color: _bank,
        filled: false,
      ),
      PublicDemoRoadLoan.skipped => _chip(
        compact: compact,
        key: const Key('public-demo-cash-road-loan'),
        icon: Icons.account_balance,
        text: '創業融資 見送り',
        color: const Color(0xFF757575),
        filled: false,
      ),
    };
  }

  Widget _waitingChip(bool compact) => _chip(
    compact: compact,
    key: const Key('public-demo-cash-road-waiting'),
    icon: Icons.event_busy,
    text:
        '待機${data.waitingCount}人 人件費−${(data.waitingLabor / 10000).round()}万/月',
    color: PublicDemoFacePalette.waiting,
    iconColor: const Color(0xFF424242),
    filled: false,
  );
}
