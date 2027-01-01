import 'package:flutter/material.dart';

import '../../../domain/models/settlement_range.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_assignment.dart';
import '../../../game/public_demo/public_demo_assignment_pricing.dart';
import '../../../game/public_demo/public_demo_contract_period.dart';
import '../../../game/public_demo/public_demo_month_label.dart';
import '../../../game/public_demo/public_demo_project_generator.dart';
import '../../../game/public_demo/public_demo_random_event.dart';
import '../../../game/public_demo/public_demo_settlement.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_sales_decisions.dart';
import 'public_demo_person_name.dart';

/// 出向先ボード（Owner決定 2026-12-18、パワプロ・ファイプロ風の第1弾）.
///
/// ホームのオフィスの壁のホワイトボードに、客先へ出ている人（参画中）と
/// 参画が決まった人の札を並べる。押すとモーダルが開き、顔・名前・客先名・
/// 単価・開始月・契約の残り月数が分かる。表示専用で、ゲームの状態は何も
/// 変えない（セーブにも何も増えない）.
class PublicDemoDispatchEntry {
  const PublicDemoDispatchEntry({
    required this.engineerId,
    required this.name,
    required this.clientName,
    required this.pending,
    required this.startLabel,
    required this.remainingLabel,
    this.monthlyRate,
    this.remainingMonths,
    this.mood = PublicDemoMoodLevel.stable,
    this.needsDecision = false,
    this.range,
    this.settlement,
  });

  /// 精算幅（分からなければ null）.
  final SettlementRange? range;

  /// 今月の精算（稼働していて、単価があるときだけ）.
  final PublicDemoSettlementResult? settlement;

  /// 今月この人に請求する額（円）.
  int? get billedAmount => settlement?.amount ?? monthlyRate;

  final String engineerId;
  final String name;

  /// 客先名（客先が分からない古い契約は案件名）.
  final String clientName;

  /// 参画決定（まだ稼働していない）.
  final bool pending;

  /// 月単価（円。分からなければ null）.
  final int? monthlyRate;

  /// 「4月から」「来月（10月）から」.
  final String startLabel;

  /// 契約の残り: 「あと2か月（11月末まで）」「これから決まる」.
  final String remainingLabel;

  /// 契約の残り月数（今月を含む。分からなければ null）.
  final int? remainingMonths;
  final PublicDemoMoodLevel mood;

  /// 判断待ちがある人（札に「！」を付ける）.
  final bool needsDecision;

  /// 契約の期限が近い（今月か来月で終わる）.
  bool get expiringSoon => remainingMonths != null && remainingMonths! <= 2;

  /// 札の文字（姓だけ）.
  String get plate => _surname(name);

  static String _surname(String name) {
    final parts = name.trim().split(RegExp(r'[ 　]+'));
    return parts.isEmpty || parts.first.isEmpty ? name : parts.first;
  }
}

/// ホワイトボードに出す人の一覧（参画中を先、参画決定をあとに並べる）.
class PublicDemoDispatchBoard {
  const PublicDemoDispatchBoard({required this.entries});

  static const PublicDemoDispatchBoard empty = PublicDemoDispatchBoard(
    entries: [],
  );

  final List<PublicDemoDispatchEntry> entries;

  Iterable<PublicDemoDispatchEntry> get working =>
      entries.where((e) => !e.pending);
  Iterable<PublicDemoDispatchEntry> get pending =>
      entries.where((e) => e.pending);
  int get workingCount => working.length;
  int get pendingCount => pending.length;
  bool get isEmpty => entries.isEmpty;

  /// 営業へ配置転換した人は客先に出ていない（オフィスで営業をしている）ので、
  /// ボードには載せない.
  static PublicDemoDispatchBoard of(
    PublicDemoAggregate aggregate, {
    Set<String> decisionIds = const {},
  }) {
    final month = aggregate.state.month;
    final faces = PublicDemoFrameDisplay.facesOf(aggregate);
    final working = <PublicDemoDispatchEntry>[];
    final pending = <PublicDemoDispatchEntry>[];
    for (final face in faces) {
      final isWorking = face.workState == PublicDemoFaceState.working;
      final isPending = face.workState == PublicDemoFaceState.pending;
      if (!isWorking && !isPending) continue;
      if (isWorking &&
          PublicDemoFrameDisplay.isInSales(aggregate, face.engineerId)) {
        continue;
      }
      final assignment = aggregate.workflow.assignments
          .where((a) => a.engineerId == face.engineerId)
          .firstOrNull;
      final entry = isWorking
          ? _workingEntry(aggregate, face, assignment, month)
          : _pendingEntry(aggregate, face, assignment, month);
      (isWorking ? working : pending).add(
        entry.withDecision(decisionIds.contains(face.engineerId)),
      );
    }
    return PublicDemoDispatchBoard(entries: [...working, ...pending]);
  }

  static PublicDemoDispatchEntry _workingEntry(
    PublicDemoAggregate aggregate,
    PublicDemoFaceDisplay face,
    PublicDemoAssignment? assignment,
    int month,
  ) {
    final end = assignment?.contractEndMonth;
    final hasTerm = assignment != null && assignment.hasContractTerm;
    // 開始は、この現場で実際に働いた月数から（全画面で同じ
    // [PublicDemoContractPeriod.startMonth]）。契約の期限と期間からの逆算は、
    // 途中で契約し直した人や欠員に入った人で、実際とずれる.
    final start = hasTerm ? aggregate.contractStartMonthOf(assignment) : null;
    // 残りと期間は今の契約（更新後は更新した期間）.
    final termStart = hasTerm
        ? aggregate.contractTermStartMonthOf(assignment)
        : null;
    final remaining = hasTerm
        ? PublicDemoContractPeriod.remainingMonths(month, end!)
        : null;
    return PublicDemoDispatchEntry(
      engineerId: face.engineerId,
      name: face.name,
      clientName: _clientNameOf(aggregate, assignment),
      pending: false,
      monthlyRate: assignment?.monthlyRate,
      range: _rangeOf(aggregate, assignment, null),
      settlement: assignment == null
          ? null
          : PublicDemoAssignmentPricing.settlementFor(
              runSeed: aggregate.state.runSeed,
              month: month,
              assignment: assignment,
            ),
      startLabel: start == null ? '—' : '${publicDemoMonthLabel(start)}から',
      remainingMonths: remaining,
      remainingLabel: remaining == null
          ? '—'
          : PublicDemoContractPeriod.label(month, termStart!, end!),
      mood: face.mood,
    );
  }

  static PublicDemoDispatchEntry _pendingEntry(
    PublicDemoAggregate aggregate,
    PublicDemoFaceDisplay face,
    PublicDemoAssignment? assignment,
    int month,
  ) {
    if (aggregate.staffRequestCommittedId == face.engineerId) {
      // 増員の要請で決まった人: 客先・単価・期間はもう決まっている.
      final site = aggregate.workflow.assignments
          .where(
            (a) =>
                a.engineerId == aggregate.currentRandomEvent!.clientEngineerId,
          )
          .firstOrNull;
      return PublicDemoDispatchEntry(
        engineerId: face.engineerId,
        name: face.name,
        clientName: _clientNameOf(aggregate, site),
        pending: true,
        monthlyRate: PublicDemoRandomEvent.staffRequestRate(
          runSeed: aggregate.state.runSeed,
          startMonth: month + 1,
          engineerId: face.engineerId,
        ),
        startLabel: '来月（${publicDemoMonthLabel(month + 1)}）から',
        remainingLabel: PublicDemoContractPeriod.label(
          month,
          month + 1,
          month + PublicDemoRandomEvent.staffRequestTermMonths,
        ),
        mood: face.mood,
      );
    }
    final proposal = aggregate.matchingProposalFor(face.engineerId);
    final project = proposal == null
        ? null
        : PublicDemoSalesDecisions.projectById(aggregate, proposal.projectId);
    return PublicDemoDispatchEntry(
      engineerId: face.engineerId,
      name: face.name,
      clientName: project?.clientName ?? _clientNameOf(aggregate, assignment),
      pending: true,
      monthlyRate: assignment?.monthlyRate ?? project?.monthlyRate,
      range: _rangeOf(aggregate, assignment, project),
      // 参画決定の人は来月から稼働する（ホームの「参画決定・来月から稼働」と同じ）.
      startLabel: '来月（${publicDemoMonthLabel(month + 1)}）から',
      remainingLabel: 'これから決まる',
      mood: face.mood,
    );
  }

  static SettlementRange? _rangeOf(
    PublicDemoAggregate aggregate,
    PublicDemoAssignment? assignment,
    PublicDemoProjectCandidate? project,
  ) {
    final caseId = assignment?.projectId ?? assignment?.projectName;
    return caseId == null
        ? project?.project.settlementRange
        : PublicDemoSettlement.rangeFor(
            runSeed: aggregate.state.runSeed,
            caseId: caseId,
          );
  }

  /// 客先名. 案件の候補から引き、引けない古い契約は案件名を出す.
  static String _clientNameOf(
    PublicDemoAggregate aggregate,
    PublicDemoAssignment? assignment,
  ) {
    if (assignment == null) return '—';
    final projectId = assignment.projectId;
    if (projectId != null) {
      final project = PublicDemoSalesDecisions.projectById(
        aggregate,
        projectId,
      );
      if (project != null) return project.clientName;
    }
    return aggregate.clientNameOfAssignment(assignment) ??
        assignment.projectName;
  }
}

extension on PublicDemoDispatchEntry {
  PublicDemoDispatchEntry withDecision(bool value) => !value
      ? this
      : PublicDemoDispatchEntry(
          engineerId: engineerId,
          name: name,
          clientName: clientName,
          pending: pending,
          startLabel: startLabel,
          remainingLabel: remainingLabel,
          monthlyRate: monthlyRate,
          range: range,
          settlement: settlement,
          remainingMonths: remainingMonths,
          mood: mood,
          needsDecision: true,
        );
}

/// ボードの色.
abstract final class PublicDemoBoardColors {
  static const Color frame = Color(0xFF9AA5AE);
  static const Color surface = Color(0xFFFAFCFD);
  static const Color ink = Color(0xFF263238);
  static const Color working = Color(0xFF2E7D32);
  static const Color pending = Color(0xFFEF6C00);
  static const Color soon = Color(0xFFC62828);
}

/// オフィスの壁のホワイトボード（押すとモーダル）.
class PublicDemoWhiteboard extends StatelessWidget {
  const PublicDemoWhiteboard({super.key, required this.board, this.onTap});

  final PublicDemoDispatchBoard board;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final entries = board.entries;
    // 絵の中の固定サイズ部品なので、文字拡大では大きくしない（モーダル側は拡大に追従）.
    return MediaQuery.withNoTextScaling(child: _build(entries));
  }

  Widget _build(List<PublicDemoDispatchEntry> entries) {
    return Semantics(
      button: true,
      label:
          '参画先ボード 参画中${board.workingCount}人'
          '${board.pendingCount > 0 ? '・参画決定${board.pendingCount}人' : ''}',
      excludeSemantics: true,
      child: Material(
        key: const Key('public-demo-dispatch-board'),
        color: PublicDemoBoardColors.surface,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
          side: const BorderSide(color: PublicDemoBoardColors.frame, width: 3),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 3, 6, 3),
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(),
                  if (constraints.maxHeight >= 20) ...[
                    const SizedBox(height: 3),
                    // 絵が小さい（ホームに事業の札が入る）ときは、札を縮めて収める.
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: constraints.maxWidth,
                          child: _plates(entries),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          '参画先',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: PublicDemoBoardColors.ink,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          key: const Key('public-demo-dispatch-board-count'),
          '参画中${board.workingCount}人',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: PublicDemoBoardColors.working,
          ),
        ),
        if (board.pendingCount > 0) ...[
          const SizedBox(width: 5),
          Text(
            '決定${board.pendingCount}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: PublicDemoBoardColors.pending,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _plates(List<PublicDemoDispatchEntry> entries) {
    if (entries.isEmpty) {
      return const Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'まだ誰も出ていません',
          style: TextStyle(fontSize: 11, color: Colors.black45),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // 1行に入る札だけ並べ、残りは「+n」（全員はモーダルで見る）.
        const gap = 3.0;
        const moreWidth = 26.0;
        var used = 0.0;
        var shown = 0;
        for (final entry in entries) {
          final width = plateWidth(entry) + (shown == 0 ? 0 : gap);
          final remaining = entries.length - shown - 1;
          final reserve = remaining > 0 ? moreWidth + gap : 0;
          if (used + width + reserve > constraints.maxWidth) break;
          used += width;
          shown++;
        }
        shown = shown.clamp(1, entries.length);
        final rest = entries.length - shown;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final entry in entries.take(shown)) ...[
              _plate(entry),
              const SizedBox(width: gap),
            ],
            if (rest > 0)
              Text(
                '+$rest',
                key: const Key('public-demo-dispatch-board-more'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  color: Colors.black54,
                ),
              ),
          ],
        );
      },
    );
  }

  /// 札の幅の見積もり（文字11px＋余白）.
  static double plateWidth(PublicDemoDispatchEntry entry) =>
      (entry.plate.runes.length + (entry.needsDecision ? 1 : 0)) * 11.5 + 14;

  /// 札（磁石）: 参画中は緑、参画決定は橙の点線、期限が近いと赤い縁.
  Widget _plate(PublicDemoDispatchEntry entry) {
    final color = entry.pending
        ? PublicDemoBoardColors.pending
        : PublicDemoBoardColors.working;
    return Container(
      key: Key('public-demo-board-plate-${entry.engineerId}'),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: entry.pending ? 0.12 : 0.9),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: entry.expiringSoon ? PublicDemoBoardColors.soon : color,
          width: entry.expiringSoon ? 2 : 1.2,
        ),
      ),
      child: Text(
        '${entry.plate}${entry.needsDecision ? '！' : ''}',
        maxLines: 1,
        style: TextStyle(
          fontSize: 11,
          height: 1.15,
          fontWeight: FontWeight.w800,
          color: entry.pending ? color : Colors.white,
        ),
      ),
    );
  }
}

/// ホワイトボードのモーダルを開く。人の行を押したらその人の id を返す.
Future<String?> showPublicDemoDispatchBoard(
  BuildContext context,
  PublicDemoDispatchBoard board,
) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: false,
  backgroundColor: PublicDemoBoardColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
  ),
  builder: (_) => PublicDemoDispatchBoardSheet(board: board),
);

/// 参画先ボードのモーダル（参画中・参画決定の人を1人1行で）.
class PublicDemoDispatchBoardSheet extends StatelessWidget {
  const PublicDemoDispatchBoardSheet({super.key, required this.board});

  final PublicDemoDispatchBoard board;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height * 0.9),
      child: Padding(
        key: const Key('public-demo-dispatch-board-sheet'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.dashboard_customize,
                  size: 26,
                  color: PublicDemoBoardColors.ink,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    '参画先ボード',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                ),
                _Count(
                  label: '参画中',
                  value: board.workingCount,
                  color: PublicDemoBoardColors.working,
                ),
                if (board.pendingCount > 0) ...[
                  const SizedBox(width: 6),
                  _Count(
                    label: '決定',
                    value: board.pendingCount,
                    color: PublicDemoBoardColors.pending,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            if (board.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'まだ客先に参画している人はいません。\n営業で参画が決まると、ここに札が並びます。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.black54),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  key: const Key('public-demo-dispatch-board-list'),
                  shrinkWrap: true,
                  itemCount: board.entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _Row(
                    entry: board.entries[index],
                    onTap: () => Navigator.of(
                      context,
                    ).pop(board.entries[index].engineerId),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            SizedBox(
              height: 56,
              child: FilledButton(
                key: const Key('public-demo-dispatch-board-close'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  '閉じる',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: color, width: 1.5),
    ),
    child: Text(
      '$label$value人',
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: color),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.onTap});

  final PublicDemoDispatchEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = entry.pending
        ? PublicDemoBoardColors.pending
        : PublicDemoBoardColors.working;
    final rate = entry.monthlyRate;
    final remainingColor = entry.expiringSoon
        ? PublicDemoBoardColors.soon
        : Colors.black87;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('public-demo-dispatch-row-${entry.engineerId}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color, width: 2),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PublicDemoFace(
                personId: entry.engineerId,
                mouth: entry.mood.mouth,
                ring: entry.pending
                    ? PublicDemoFaceRing.pending
                    : PublicDemoFaceRing.working,
                size: 52,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: PublicDemoPersonName(
                            entry.name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            entry.pending ? '参画決定' : '参画中',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (entry.needsDecision) ...[
                          const SizedBox(width: 4),
                          const Text(
                            '！判断待ち',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: PublicDemoBoardColors.pending,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    _Line(label: '客先', value: entry.clientName),
                    _Line(
                      label: '単価',
                      value: rate == null
                          ? '—'
                          : '${publicDemoManYen(rate)}/月'
                                '${switch (entry.range) {
                                  final range? => PublicDemoSettlement.suffix(range),
                                  null => '',
                                }}',
                    ),
                    if (entry.settlement case final s?)
                      _Line(
                        label: '今月',
                        value:
                            '${s.hours}h → ${PublicDemoSettlement.amountLabel(s.amount)}'
                            '${s.adjustment == 0 ? '' : '（${s.adjustment > 0 ? '超過+' : '控除−'}${PublicDemoSettlement.amountLabel(s.adjustment.abs())}）'}',
                      ),
                    // 参画中・期間の決まった人は「契約期間」1行で開始と終了を出す.
                    if (entry.pending)
                      _Line(label: '参画開始', value: entry.startLabel),
                    _Line(
                      label: '期間',
                      value: entry.remainingLabel,
                      color: remainingColor,
                      bold: entry.expiringSoon,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.value,
    this.color = Colors.black87,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool bold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 1),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 34,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Colors.black45),
          ),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}
