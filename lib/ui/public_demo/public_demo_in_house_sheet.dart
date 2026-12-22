import 'package:flutter/material.dart';

import '../../game/public_demo/public_demo_aggregate.dart';
import '../../game/public_demo/public_demo_employee_traits.dart';
import '../../game/public_demo/public_demo_in_house.dart';
import '../../game/public_demo/public_demo_month_label.dart';
import 'frame/public_demo_face.dart';
import 'frame/public_demo_frame_display.dart';

/// 自社開発の画面（Owner決定 2026-12-21）: 開発テーマを3つから選び、担当を
/// 1〜3名割り当てて始める。開発中は、毎月の手応えと撤退の判断。リリースの
/// 結果（大ヒット／そこそこ／不発）も、ここに残る.
///
/// 担当は開発の6か月、参画に出せない。成功率は 高／中／低＋理由1行（分かって
/// いるパラメータだけで見積もる）。参画に出せば確実に稼げる人を回すかどうかが、
/// いちばんの判断になる.
class PublicDemoInHouseSheet extends StatefulWidget {
  const PublicDemoInHouseSheet({
    super.key,
    required this.game,
    required this.onCommit,
  });

  final PublicDemoAggregate game;

  /// 始める・撤退するたびに、新しい盤面を親へ渡す.
  final void Function(PublicDemoAggregate next) onCommit;

  @override
  State<PublicDemoInHouseSheet> createState() => _PublicDemoInHouseSheetState();
}

class _PublicDemoInHouseSheetState extends State<PublicDemoInHouseSheet> {
  late PublicDemoAggregate _game = widget.game;
  PublicDemoInHouseTheme _theme = PublicDemoInHouseTheme.businessTool;
  final List<String> _picked = [];

  static const _oddsColors = {
    PublicDemoInHouseOdds.high: Color(0xFF2E7D32),
    PublicDemoInHouseOdds.medium: Color(0xFFEF6C00),
    PublicDemoInHouseOdds.low: Color(0xFFC62828),
  };

  void _commit(PublicDemoAggregate next) {
    if (identical(next, _game)) return;
    widget.onCommit(next);
    setState(() {
      _game = next;
      _picked.removeWhere((id) => _game.inHouseCandidateBlocker(id) != null);
    });
  }

  void _toggle(String id) {
    setState(() {
      if (_picked.contains(id)) {
        _picked.remove(id);
      } else if (_picked.length < PublicDemoInHouse.maxTeam) {
        _picked.add(id);
      }
    });
  }

  Future<void> _confirmWithdraw() async {
    final current = _game.inHouseCurrent;
    if (current == null) return;
    final paid = _game.inHouseLog.totalFeeThrough(_game.state.month - 1);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('public-demo-in-house-withdraw-dialog'),
        title: const Text('開発から撤退しますか'),
        content: Text(
          'ここまでにかかった開発費${publicDemoManYen(paid)}は戻りません。'
          '担当はすぐ待機に戻り、営業を始められます。'
          '撤退すると、担当の満足度が少し下がります（向上心が高い人ほど大きく）。',
        ),
        actions: [
          TextButton(
            key: const Key('public-demo-in-house-withdraw-cancel'),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('続ける'),
          ),
          FilledButton(
            key: const Key('public-demo-in-house-withdraw-ok'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('撤退する'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) _commit(_game.withdrawInHouse());
  }

  @override
  Widget build(BuildContext context) {
    final current = _game.inHouseCurrent;
    final lock = _game.inHouseLockReason;
    return Scaffold(
      key: const Key('public-demo-in-house-sheet'),
      appBar: AppBar(
        title: const Text('自社開発（ハイリスク・ハイリターン）'),
        toolbarHeight: 44,
        titleTextStyle: Theme.of(context).textTheme.titleMedium,
      ),
      body: SafeArea(
        child: current != null
            ? _progressView(current)
            : lock != null
            ? _lockedView(lock)
            : _startView(),
      ),
    );
  }

  Widget _lockedView(String reason) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      reason,
      key: const Key('public-demo-in-house-lock'),
      style: const TextStyle(fontSize: 14),
    ),
  );

  // ---- 開発中 ----------------------------------------------------------

  Widget _progressView(PublicDemoInHouseProject p) {
    final month = _game.state.month;
    final done = month - p.startMonth; // 締め済みの月数
    final feels = p.feelsThrough(month - 1);
    final names = p.engineerIds.map(_nameOf).join('・');
    final releaseMonth = p.lastDevMonth;
    final blocker = _game.inHouseWithdrawBlocker;
    final paid = _game.inHouseLog.totalFeeThrough(month - 1);
    final fee = p.theme.monthlyFeePerPerson * p.teamSize;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '『${p.theme.label}』を開発中',
            key: const Key('public-demo-in-house-title'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final id in p.engineerIds) ...[
                PublicDemoFace(personId: id, size: 30),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  '担当: $names（参画に出せません）',
                  style: const TextStyle(fontSize: 12),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '開発 $done / ${PublicDemoInHouse.devMonths} か月　'
            '${publicDemoMonthLabel(releaseMonth)}の締めでリリース',
            key: const Key('public-demo-in-house-progress'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(value: done / PublicDemoInHouse.devMonths),
          const SizedBox(height: 10),
          const Text('毎月の手応え', style: TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Row(
            key: const Key('public-demo-in-house-feels'),
            children: [
              for (var i = 0; i < PublicDemoInHouse.devMonths; i++)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(right: 4),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i < feels.length
                          ? _feelColor(feels[i]).withValues(alpha: 0.15)
                          : Colors.black12,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: i < feels.length
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                feels[i].mark,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: _feelColor(feels[i]),
                                ),
                              ),
                              Text(
                                feels[i].label,
                                style: const TextStyle(fontSize: 8),
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                              ),
                            ],
                          )
                        : const Text('・', style: TextStyle(fontSize: 16)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            feels.isEmpty
                ? '最初の手応えは、来月の頭に分かります。'
                : '◎○が続けば当たりの兆し。△×が続くなら、撤退も考えどころです'
                      '（手応えはゆらぐので、1回では決めきれません）。',
            key: const Key('public-demo-in-house-feel-hint'),
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 10),
          Text(
            '開発費は毎月 ${publicDemoManYen(fee)}（ここまで ${publicDemoManYen(paid)}）。'
            '撤退しても、かかった分は戻りません。',
            key: const Key('public-demo-in-house-cost'),
            style: const TextStyle(fontSize: 12),
          ),
          const Spacer(),
          if (blocker != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                blocker,
                key: const Key('public-demo-in-house-withdraw-blocker'),
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              key: const Key('public-demo-in-house-withdraw'),
              onPressed: blocker == null ? _confirmWithdraw : null,
              child: const Text('撤退する'),
            ),
          ),
        ],
      ),
    );
  }

  Color _feelColor(PublicDemoInHouseFeel f) => switch (f) {
    PublicDemoInHouseFeel.great => const Color(0xFF2E7D32),
    PublicDemoInHouseFeel.good => const Color(0xFF1565C0),
    PublicDemoInHouseFeel.soso => const Color(0xFFEF6C00),
    PublicDemoInHouseFeel.bad => const Color(0xFFC62828),
  };

  String _nameOf(String id) =>
      _game.workflow.engineers.where((e) => e.id == id).firstOrNull?.name ?? id;

  // ---- 始める ----------------------------------------------------------

  Widget _startView() {
    final candidates = _game.inHouseCandidateIds;
    final latest = _game.inHouseLatest;
    final outlook = _picked.isEmpty
        ? null
        : _game.inHouseOutlookFor(_theme, _picked);
    final blockers = _game.inHouseStartBlockers(_theme, _picked);
    final fee = _theme.monthlyFeePerPerson * _picked.length;
    final totalFee = fee * PublicDemoInHouse.devMonths;
    final lostRate = [
      for (final id in _picked) _game.inHouseRecentRateOf(id) ?? 0,
    ].fold<int>(0, (a, b) => a + b);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (latest != null && !latest.developingIn(_game.state.month))
                _latestCard(latest),
              const Text(
                '開発テーマ',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              for (final theme in PublicDemoInHouseTheme.values)
                _themeTile(theme),
              Container(
                key: const Key('public-demo-in-house-outlook'),
                width: double.infinity,
                margin: const EdgeInsets.only(top: 2),
                child: Text(
                  outlook == null
                      ? '担当を選ぶと、成功率の見込みが出ます。'
                      : '成功率 ${outlook.odds.label}：${outlook.reason}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: outlook == null
                        ? Colors.black54
                        : _oddsColors[outlook.odds],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '担当（待機中の人から ${PublicDemoInHouse.minTeam}〜${PublicDemoInHouse.maxTeam}名）'
                '　${_picked.length}名選択中',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: candidates.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    '待機中のエンジニアがいません。参画が終わった人から回せます。',
                    key: Key('public-demo-in-house-no-candidates'),
                    style: TextStyle(fontSize: 12),
                  ),
                )
              : ListView.separated(
                  key: const Key('public-demo-in-house-candidates'),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: candidates.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) =>
                      _candidateRow(candidates[index]),
                ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _picked.isEmpty
                    ? '開発費は毎月、人数×${publicDemoManYen(_theme.monthlyFeePerPerson)}。開発は${PublicDemoInHouse.devMonths}か月'
                    : '開発費 毎月${publicDemoManYen(fee)}×${PublicDemoInHouse.devMonths}か月＝${publicDemoManYen(totalFee)}'
                          '${lostRate > 0 ? '　参画に出せば、6か月で売上${publicDemoManYen(lostRate * PublicDemoInHouse.devMonths)}（目安）' : ''}',
                key: const Key('public-demo-in-house-summary'),
                style: const TextStyle(fontSize: 12),
              ),
              const Text(
                '担当は6か月、参画に出せません。途中で撤退できますが、費用は戻りません。',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
              if (blockers.isNotEmpty && _picked.isNotEmpty)
                Text(
                  blockers.first,
                  key: const Key('public-demo-in-house-blocker'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFC62828),
                  ),
                ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('public-demo-in-house-start'),
                  onPressed: blockers.isEmpty
                      ? () => _commit(_game.startInHouse(_theme, [..._picked]))
                      : null,
                  child: Text('『${_theme.label}』の開発を始める'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _latestCard(PublicDemoInHouseProject p) {
    final outcome = p.outcome;
    final text = p.isWithdrawn
        ? '前回: 『${p.theme.label}』は撤退'
        : switch (outcome!) {
            PublicDemoInHouseOutcome.hit =>
              '前回: 『${p.theme.label}』大ヒット！ 毎月${publicDemoManYen(p.monthlyRevenue)}の収益',
            PublicDemoInHouseOutcome.modest =>
              '前回: 『${p.theme.label}』そこそこ。毎月${publicDemoManYen(p.monthlyRevenue)}の収益',
            PublicDemoInHouseOutcome.flop =>
              '前回: 『${p.theme.label}』は不発。開発費${publicDemoManYen(p.totalFee)}が消えた',
          };
    return Container(
      key: const Key('public-demo-in-house-latest'),
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F3F3),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _themeTile(PublicDemoInHouseTheme theme) {
    final selected = theme == _theme;
    final outlook = _picked.isEmpty
        ? null
        : _game.inHouseOutlookFor(theme, _picked);
    return InkWell(
      key: Key('public-demo-in-house-theme-${theme.name}'),
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _theme = theme),
      child: Container(
        margin: const EdgeInsets.only(top: 3),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? const Color(0xFF1565C0) : Colors.black26,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 18,
              color: selected ? const Color(0xFF1565C0) : Colors.black45,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${theme.label}　${theme.riskLabel}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    theme.pitch,
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (outlook != null)
              Container(
                key: Key('public-demo-in-house-odds-${theme.name}'),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: _oddsColors[outlook.odds]!.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '成功率 ${outlook.odds.label}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _oddsColors[outlook.odds],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _candidateRow(String id) {
    final picked = _picked.contains(id);
    final full = !picked && _picked.length >= PublicDemoInHouse.maxTeam;
    final rate = _game.inHouseRecentRateOf(id);
    final member = _game.inHouseMemberOf(id);
    String bandLabel(PublicDemoTrait t) => member.known.contains(t)
        ? '${t.label}${member.bandOf(t).label}'
        : '${t.label}？';
    final traits = [
      bandLabel(_theme.primary),
      bandLabel(_theme.secondary),
      bandLabel(PublicDemoTrait.ambition),
    ].join(' ');
    return InkWell(
      key: Key('public-demo-in-house-candidate-$id'),
      onTap: full ? null : () => _toggle(id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Checkbox(
              value: picked,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              onChanged: full ? null : (_) => _toggle(id),
            ),
            PublicDemoFace(personId: id, size: 30),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _nameOf(id),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    rate == null
                        ? '参画の実績なし　$traits'
                        : '参画に出せば 月${publicDemoManYen(rate)}　$traits',
                    key: Key('public-demo-in-house-candidate-line-$id'),
                    style: const TextStyle(fontSize: 11, color: Colors.black87),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
