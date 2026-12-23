import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_emergency_loan.dart';
import '../../../game/public_demo/public_demo_financial_status.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_state.dart';
import '../../theme.dart';
import 'public_demo_decision_sheet.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_value_breakdown.dart';

/// 月末の資金ショート（Owner決定 2026-12-20）: 強制イベントの判断シート.
///
/// 月末の締めで現金がマイナスになったら、月を進める前に必ず
/// 「緊急融資を受ける」か「受けずにゲームオーバー」かを選ぶ. 閉じて先送り
/// することはできない（[showPublicDemoDecisionSheet] の `forced`）.
/// 融資の条件は [PublicDemoEmergencyLoan].
class PublicDemoRescueSheet {
  const PublicDemoRescueSheet._();

  static const String borrowId = 'borrow';
  static const String gameOverId = 'gameover';

  static PublicDemoDecisionSpec spec(PublicDemoAggregate aggregate) {
    final s = aggregate.state;
    final offer = s.emergencyLoanOffer;
    final canBorrow = s.canTakeEmergencyLoan && offer > 0;
    final shortfall = s.cash < 0 ? -s.cash : 0;
    final monthly = PublicDemoEmergencyLoan.monthlyRepaymentFor(offer);
    final interest = PublicDemoEmergencyLoan.interestFor(offer);
    return PublicDemoDecisionSpec(
      id: 'rescue-${s.month}',
      title: '資金がマイナスになりました',
      situation: canBorrow
          ? '月末の現金が${publicDemoManYen(s.cash)}。不足 ${publicDemoManYen(shortfall)}。'
                '銀行が緊急融資 ${publicDemoManYen(offer)} を出せると言っています（1回だけ）'
          : '月末の現金が${publicDemoManYen(s.cash)}。使える緊急融資はもうありません',
      hiyoriOpinion: canBorrow
          ? '借りれば当面は回ります。でも利息と返済が毎月かかります。立て直せる見込みがないと、'
                'もう一度マイナスになって、そこで終わりです。'
          : '融資は1回だけでした。ここで終わりになります。',
      salesOpinion: '借りましょう！ 数か月あれば、案件を決めて取り返せます。ここで終えたら何も残りません。',
      options: [
        if (canBorrow)
          PublicDemoDecisionOption(
            id: borrowId,
            label: '緊急融資を受ける',
            cost: '借入${publicDemoManYen(offer)}（1回だけ）',
            ifDeclined: '',
            outcome: '現金が${publicDemoManYen(s.cash + offer)}になり、続けられる',
            merit: '不足を埋めて、約${PublicDemoEmergencyLoan.coverMonths}か月分の支払いに回せる',
            demerit:
                '毎月 利息${publicDemoManYen(interest)}+返済${publicDemoManYen(monthly)}。'
                '企業価値 −${publicDemoManYen(PublicDemoEmergencyLoan.creditPenalty)}。'
                '次にマイナスになったら終了',
          ),
        const PublicDemoDecisionOption(
          id: gameOverId,
          label: '融資を受けず、ここで終える',
          cost: 'なし',
          ifDeclined: '',
          outcome: 'ゲームオーバーになる',
          destructive: true,
        ),
      ],
    );
  }
}

/// 融資を受けたときの演出（Owner決定 2026-12-20）: 銀行から入金され、
/// 現金がマイナスからプラスへ数えながら戻る。続けて、条件（利息・返済）と
/// 「次にマイナスになったら終わり」を伝える. 閉じるだけで選ぶことはない.
class PublicDemoRescueEffectDialog extends StatelessWidget {
  const PublicDemoRescueEffectDialog({
    super.key,
    required this.cashBefore,
    required this.principal,
    this.duration = const Duration(milliseconds: 1600),
  });

  /// 融資の前の現金（マイナス）.
  final int cashBefore;

  /// 融資額.
  final int principal;

  /// 数えるアニメーションの長さ.
  final Duration duration;

  int get cashAfter => cashBefore + principal;

  @override
  Widget build(BuildContext context) {
    final monthly = PublicDemoEmergencyLoan.monthlyRepaymentFor(principal);
    final interest = PublicDemoEmergencyLoan.interestFor(principal);
    return Dialog(
      key: const Key('public-demo-rescue-effect'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '緊急融資',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: duration,
              curve: Curves.easeOutCubic,
              builder: (context, t, _) {
                final shown = (cashBefore + principal * t).round();
                final recovered = shown >= 0;
                final color = recovered
                    ? const Color(0xFF2E7D32)
                    : const Color(0xFFC62828);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.scale(
                      scale: 0.6 + 0.4 * Curves.elasticOut.transform(t),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.account_balance,
                              size: 20,
                              color: Color(0xFF2E7D32),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${publicDemoManYen(principal, signed: true)} 入金',
                              key: const Key('public-demo-rescue-effect-in'),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2E7D32),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      '現金',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                    Text(
                      publicDemoManYen(shown),
                      key: const Key('public-demo-rescue-effect-cash'),
                      style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PublicDemoHiyoriFace(
                  mood: PublicDemoHiyoriMood.serious,
                  size: 48,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: PublicDemoFrameColors.hiyori,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'なんとか首の皮一枚つながりました。ここからが勝負です。'
                      '返済が始まるので、次にマイナスになったら、もう助けはありません。',
                      key: Key('public-demo-rescue-effect-hiyori'),
                      style: TextStyle(fontSize: 13, height: 1.3),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '毎月の締めで 利息${publicDemoManYen(interest)}'
                    '+返済${publicDemoManYen(monthly)}'
                    '（${PublicDemoEmergencyLoan.repaymentMonths}か月）',
                    key: const Key('public-demo-rescue-effect-terms'),
                    style: const TextStyle(fontSize: 12, height: 1.3),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '企業価値は借入残と −${publicDemoManYen(PublicDemoEmergencyLoan.creditPenalty)}'
                    '（資金ショートの履歴）が引かれます。',
                    style: const TextStyle(fontSize: 12, height: 1.3),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    '次にマイナスになったら、その時点でゲームオーバーです。',
                    key: Key('public-demo-rescue-effect-warning'),
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFC62828),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('public-demo-rescue-effect-close'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('立て直す'),
            ),
          ],
        ),
      ),
    );
  }
}

/// ゲームオーバー画面の結果（どのボタンで閉じたか）.
enum PublicDemoGameOverChoice { restart, review }

/// ゲームオーバー画面（Owner決定 2026-12-20）: 月末の資金ショートで
/// 融資を受けなかった／融資のあとにもう一度マイナスになったときに出す
/// 全画面. 何があったか・どこまで来たかを見せ、やり直すか、会社の様子を
/// 見る（ホームに戻る）かを選ぶ.
class PublicDemoGameOverScreen extends StatelessWidget {
  const PublicDemoGameOverScreen({super.key, required this.aggregate});

  final PublicDemoAggregate aggregate;

  PublicDemoState get _s => aggregate.state;

  /// ゲームオーバーの理由（1〜2行）.
  static String causeOf(PublicDemoState s) {
    if (s.financialStatus ==
        PublicDemoFinancialStatus.marchCashShortageFailure) {
      return '3月末の現金がマイナスになり、緊急融資を受けずに終えました。';
    }
    if (s.emergencyLoanTaken) {
      return '緊急融資を受けたあと、もう一度月末の現金がマイナスになりました。'
          '2回目の救済はありません。';
    }
    return '月末の現金がマイナスになり、緊急融資を受けずに終えました。';
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final lastMonth = s.latestMonthlyCashFlow?.month ?? s.month;
    final value = aggregate.enterpriseValue;
    final headcount = aggregate.workflow.engineers.length;
    return Scaffold(
      key: const Key('public-demo-game-over-screen'),
      backgroundColor: const Color(0xFF1C1B1F),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOut,
                    builder: (context, t, child) => Opacity(
                      opacity: t,
                      child: Transform.scale(
                        scale: 1.15 - 0.15 * t,
                        child: child,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.business_outlined,
                          size: 40,
                          color: Colors.red.shade300,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'GAME OVER',
                          key: Key('public-demo-game-over-title'),
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '資金ショートで、会社は幕を閉じました',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.red.shade200,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2B2930),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      causeOf(s),
                      key: const Key('public-demo-game-over-cause'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _row('終わった月', '${publicDemoMonthLabel(lastMonth)}の月末'),
                  _row('最終の現金', formatYen(s.cash)),
                  _row('社員', '$headcount人'),
                  _row(
                    '借入残',
                    formatYen(s.totalLoanBalance),
                    note: s.emergencyLoanTaken ? '緊急融資あり' : null,
                  ),
                  _row(
                    '企業価値',
                    publicDemoManYen(value.value),
                    note: '称号 ${value.title.label}',
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      PublicDemoValueBreakdownText.line(
                        value,
                        publicDemoManYen,
                      ),
                      key: const Key('public-demo-game-over-value-breakdown'),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                        height: 1.25,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const PublicDemoHiyoriFace(
                        mood: PublicDemoHiyoriMood.trouble,
                        size: 48,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: PublicDemoFrameColors.hiyori,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            s.emergencyLoanTaken
                                ? '返済と固定費に、売上が追いつきませんでした。次は、お金が尽きる前に手を打ちましょう。'
                                : '現金が尽きる前の月に、人数と案件の釣り合いを見直せば、道はあったはずです。もう一度やりましょう。',
                            key: const Key('public-demo-game-over-hiyori'),
                            style: const TextStyle(fontSize: 13, height: 1.3),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const Key('public-demo-game-over-restart'),
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(PublicDemoGameOverChoice.restart),
                    child: const Text('最初からやり直す'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const Key('public-demo-game-over-review'),
                    onPressed: () => Navigator.of(
                      context,
                    ).pop(PublicDemoGameOverChoice.review),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    child: const Text('会社の様子を見る'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {String? note}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              note,
              style: TextStyle(color: Colors.red.shade200, fontSize: 12),
            ),
          ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}
