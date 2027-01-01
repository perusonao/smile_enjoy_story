import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_bonus.dart';
import '../../game/public_demo/public_demo_state.dart';
import '../../game/public_demo/public_demo_summer_bonus_payment.dart';
import '../../game/public_demo/public_demo_summer_bonus_plan.dart';
import '../theme.dart';
import 'frame/public_demo_face.dart';
import 'frame/public_demo_person_name.dart';

/// 賞与の査定画面（Owner決定 2026-12-21）: 夏（7月）と冬（12月）に、月を進める
/// 前に必ず開く。まず会社の業績と総額の目安を見て、メンバーごとに期内の活躍を
/// 読みながら 増額1.5か月分／標準1か月分／減額0.5か月分／なし を付ける。
/// 総額と支払い後の現金見込みはその場で変わる。決めた査定（メンバーid → 段階）
/// を返す。閉じたら null（まだ決まっていない）.
class PublicDemoBonusAssessmentSheet extends StatefulWidget {
  const PublicDemoBonusAssessmentSheet({super.key, required this.game});

  final PublicDemoAggregate game;

  @override
  State<PublicDemoBonusAssessmentSheet> createState() =>
      _PublicDemoBonusAssessmentSheetState();
}

class _PublicDemoBonusAssessmentSheetState
    extends State<PublicDemoBonusAssessmentSheet> {
  late final List<PublicDemoBonusMember> _members = widget.game.bonusMembers;
  late Map<String, PublicDemoSummerBonusPlan> _plans =
      widget.game.suggestedBonusPlans;

  static const _planColors = {
    PublicDemoSummerBonusPlan.oneAndHalf: Color(0xFF2E7D32),
    PublicDemoSummerBonusPlan.one: Color(0xFF1565C0),
    PublicDemoSummerBonusPlan.half: Color(0xFFEF6C00),
    PublicDemoSummerBonusPlan.none: Color(0xFFC62828),
  };

  @override
  void initState() {
    super.initState();
    // 直前の操作のスナックバーが決定ボタンに重ならないようにする.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ScaffoldMessenger.of(context).clearSnackBars();
    });
  }

  PublicDemoSummerBonusSettlementPreview get _preview =>
      widget.game.previewBonus(_plans);

  /// この段階にしたあとの総額が今以下（出費が増えない）か、払える.
  bool _selectable(String id, PublicDemoSummerBonusPlan plan) {
    final game = widget.game;
    if (plan != PublicDemoSummerBonusPlan.none && game.bonusRestricted) {
      return false;
    }
    final next = {..._plans, id: plan};
    if (game.bonusTotalOf(next) <= game.bonusTotalOf(_plans)) return true;
    return game.previewBonus(next).isEligible;
  }

  void _set(String id, PublicDemoSummerBonusPlan plan) {
    if (!_selectable(id, plan)) return;
    setState(() => _plans = {..._plans, id: plan});
  }

  void _setAll(PublicDemoSummerBonusPlan plan) {
    setState(() => _plans = {for (final m in _members) m.id: plan});
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final month = game.state.month;
    final season = PublicDemoBonus.seasonLabel(month);
    final preview = _preview;
    final total = game.bonusTotalOf(_plans);
    final standardTotal = game.bonusTotalOf({
      for (final m in _members) m.id: PublicDemoSummerBonusPlan.one,
    });
    final fortune = game.bonusFortune;
    final profit = game.bonusPeriodProfit;
    final canConfirm = preview.isEligible;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      key: const Key('public-demo-bonus-sheet'),
      appBar: AppBar(
        title: Text('$seasonの賞与（査定）'),
        toolbarHeight: 44,
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        key: const Key('public-demo-bonus-fortune'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: fortune.isProfit
                              ? const Color(0xFFE8F5E9)
                              : const Color(0xFFFFEBEE),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '期内の業績 ${fortune.label}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: fortune.isProfit
                                ? const Color(0xFF2E7D32)
                                : const Color(0xFFC62828),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '利益 ${formatYen(profit)}',
                          key: const Key('public-demo-bonus-profit'),
                          style: const TextStyle(fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '現金 ${formatYen(game.state.cash)} ／ 全員標準なら総額 ${formatYen(standardTotal)}',
                    key: const Key('public-demo-bonus-guide'),
                    style: const TextStyle(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    fortune.isProfit
                        ? '業績が良いのに減らすと満足度が大きく下がり、評判（応募）にも響きます。'
                        : '業績が悪い期は減額の下がりが小さめ。評判（応募）には響きます。',
                    style: TextStyle(fontSize: 11, color: scheme.outline),
                    maxLines: 2,
                  ),
                  Row(
                    children: [
                      TextButton(
                        key: const Key('public-demo-bonus-all-standard'),
                        style: _smallButton,
                        onPressed: game.bonusRestricted
                            ? null
                            : () => _setAll(PublicDemoSummerBonusPlan.one),
                        child: const Text('全員 標準'),
                      ),
                      TextButton(
                        key: const Key('public-demo-bonus-all-none'),
                        style: _smallButton,
                        onPressed: () =>
                            _setAll(PublicDemoSummerBonusPlan.none),
                        child: const Text('全員 出さない'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                key: const Key('public-demo-bonus-list'),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _members.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) => _row(_members[index]),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '対象 ${_members.length}人 ／ 総額 ${formatYen(total)}（月末に支払い）',
                    key: const Key('public-demo-bonus-total'),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const Text(
                    'ひよりは対象外（給与は2月の評価で見直します）',
                    key: Key('public-demo-bonus-hiyori-excluded'),
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  Text(
                    '月末の支払い後の現金見込み ${formatYen(preview.projectedCash)}',
                    key: const Key('public-demo-bonus-projected-cash'),
                    style: TextStyle(
                      color: preview.projectedCash < 0
                          ? const Color(0xFFC62828)
                          : null,
                    ),
                  ),
                  Text(
                    _projectedCashNote(game.state),
                    key: const Key('public-demo-bonus-projected-cash-note'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                  if (!canConfirm)
                    const Text(
                      '現金が足りません。減額か出さないにしてください。',
                      key: Key('public-demo-bonus-short'),
                      style: TextStyle(fontSize: 12, color: Color(0xFFC62828)),
                    ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('public-demo-bonus-confirm'),
                      onPressed: canConfirm
                          ? () => Navigator.pop(context, _plans)
                          : null,
                      child: Text('この査定で$seasonの賞与を決める'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 「支払い後の現金見込み」に何を足し引きしたか（計算は
  /// [PublicDemoAggregate.previewBonus]）. 借入の返済・利息は、ある月だけ書く.
  static String _projectedCashNote(PublicDemoState state) {
    final loanDue =
        state.foundingLoanRepaymentDue +
        state.emergencyLoanInterestDue +
        state.emergencyLoanRepaymentDue;
    return '今の現金+今月の入金（前月の売上）−今月の支出（給与・固定費など）'
        '${loanDue > 0 ? '−借入の返済・利息' : ''}−この賞与';
  }

  static final ButtonStyle _smallButton = TextButton.styleFrom(
    minimumSize: const Size(0, 28),
    padding: const EdgeInsets.symmetric(horizontal: 8),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: const TextStyle(
      fontFamily: SesTheme.fontFamily,
      fontSize: 12,
    ),
  );

  Widget _row(PublicDemoBonusMember member) {
    final plan = _plans[member.id] ?? PublicDemoSummerBonusPlan.one;
    final standingLabel = switch (member.standing) {
      PublicDemoBonusStanding.standout => '活躍',
      PublicDemoBonusStanding.steady => '安定',
      PublicDemoBonusStanding.weak => '伸び悩み',
    };
    return Padding(
      key: Key('public-demo-bonus-row-${member.id}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PublicDemoFace(personId: member.id, size: 30),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: PublicDemoPersonName(
                            member.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          standingLabel,
                          key: Key('public-demo-bonus-standing-${member.id}'),
                          style: const TextStyle(fontSize: 11),
                        ),
                        const Spacer(),
                        Text(
                          '¥${_yen(member.amountFor(plan))}',
                          key: Key('public-demo-bonus-amount-${member.id}'),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    if (!member.tenure.isFull)
                      Text(
                        '${member.tenure.label}で按分',
                        key: Key('public-demo-bonus-tenure-${member.id}'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    Text(
                      member.line,
                      key: Key('public-demo-bonus-line-${member.id}'),
                      style: const TextStyle(fontSize: 12),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final choice in PublicDemoBonus.choices)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: _choice(member, choice, plan),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _choice(
    PublicDemoBonusMember member,
    PublicDemoSummerBonusPlan choice,
    PublicDemoSummerBonusPlan current,
  ) {
    final selected = choice == current;
    final enabled = _selectable(member.id, choice);
    final color = _planColors[choice]!;
    final months = switch (choice) {
      PublicDemoSummerBonusPlan.oneAndHalf => '1.5か月',
      PublicDemoSummerBonusPlan.one => '1か月',
      PublicDemoSummerBonusPlan.half => '0.5か月',
      PublicDemoSummerBonusPlan.none => '0円',
    };
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: '${member.name} ${choice.monthsLabel}',
      excludeSemantics: true,
      child: Material(
        color: selected ? color : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: enabled ? color : Colors.grey.shade400,
            width: 1,
          ),
        ),
        child: InkWell(
          key: Key('public-demo-bonus-${member.id}-${choice.name}'),
          borderRadius: BorderRadius.circular(8),
          onTap: enabled ? () => _set(member.id, choice) : null,
          child: SizedBox(
            height: 40,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  choice.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: selected
                        ? Colors.white
                        : (enabled ? color : Colors.grey),
                  ),
                ),
                Text(
                  months,
                  style: TextStyle(
                    fontSize: 10,
                    color: selected
                        ? Colors.white
                        : (enabled ? color : Colors.grey),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _yen(int amount) => formatYen(amount).substring(1);
}
