import 'package:flutter/material.dart';

import 'public_demo_ability_widgets.dart';
import '../../../game/public_demo/public_demo_aggregate.dart';
import 'public_demo_face.dart';
import 'public_demo_nurture_card.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_person_profile.dart';

/// 社員詳細シートの「パラメータ」「スキルシート」欄（Owner決定 2026-12-18）.
///
/// 360×800 で1画面に収めるため、シートの本文をタブで切り替える:
/// 「研修・1on1」（今までの意見と選択肢）／「パラメータ」／「スキルシート」.
/// 開いたときは選択肢のタブ（今までどおりすぐ選べる）.
class PublicDemoProfileTabs extends StatefulWidget {
  const PublicDemoProfileTabs({
    super.key,
    required this.profile,
    required this.actionsLabel,
    required this.actions,
    this.aggregate,
    this.onAction,
  });

  final PublicDemoPersonProfile profile;

  /// 育成タブの操作に使う（なければ育成タブは出さない）.
  final PublicDemoAggregate? aggregate;
  final ValueChanged<String>? onAction;

  /// 選択肢タブの名前（「研修・1on1」「1on1・契約」）.
  final String actionsLabel;
  final Widget actions;

  /// パラメータ欄の1行の高さ.
  static const double rowHeight = 19;

  @override
  State<PublicDemoProfileTabs> createState() => _PublicDemoProfileTabsState();
}

enum _ProfileTab { actions, params, nurture, sheet }

class _PublicDemoProfileTabsState extends State<PublicDemoProfileTabs> {
  _ProfileTab _tab = _ProfileTab.actions;

  bool get _hasNurture =>
      widget.profile.nurture != null &&
      widget.aggregate != null &&
      widget.onAction != null;

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final tabs = [
      _ProfileTab.actions,
      _ProfileTab.params,
      if (_hasNurture) _ProfileTab.nurture,
      _ProfileTab.sheet,
    ];
    Widget tab(_ProfileTab value, String key, String label) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: _TabButton(
          key: Key(key),
          label: label,
          selected: _tab == value,
          onTap: () => setState(() => _tab = value),
        ),
      ),
    );
    return Column(
      key: const Key('public-demo-profile-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // 能力ランク（2026-12-18）: ランクと特徴名はどのタブでも常に出す.
        PublicDemoAbilityHeader(summary: profile.ability.summary),
        const SizedBox(height: 4),
        Row(
          children: [
            tab(
              _ProfileTab.actions,
              'public-demo-profile-tab-actions',
              widget.actionsLabel,
            ),
            tab(
              _ProfileTab.params,
              'public-demo-profile-tab-params',
              '能力ランク ${profile.knownCount}/${PublicDemoPersonProfile.itemCount}',
            ),
            if (_hasNurture)
              tab(_ProfileTab.nurture, 'public-demo-profile-tab-nurture', '育成'),
            tab(_ProfileTab.sheet, 'public-demo-profile-tab-sheet', 'スキル'),
          ],
        ),
        const SizedBox(height: 4),
        // Owner実プレイ指摘 2026-12-19: タブを切り替えるたびにシートの高さが
        // 変わって見づらい。全タブを重ねて（IndexedStack）いちばん高いタブに
        // 高さを揃える。見えるのは選択中の1枚だけ（他はタップも読み上げも
        // されない）.
        IndexedStack(
          key: const Key('public-demo-profile-body'),
          alignment: Alignment.topCenter,
          index: tabs.indexOf(_tab),
          children: [
            for (final t in tabs)
              switch (t) {
                _ProfileTab.actions => widget.actions,
                _ProfileTab.params => _Box(
                  child: PublicDemoAbilityGrid(tiles: profile.ability.tiles),
                ),
                _ProfileTab.nurture => PublicDemoNurturePanel(
                  card: profile.nurture!,
                  aggregate: widget.aggregate!,
                  onAction: widget.onAction!,
                ),
                _ProfileTab.sheet => _Box(
                  child: _SkillSheetSection(sheet: profile.sheet),
                ),
              },
          ],
        ),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
    decoration: BoxDecoration(
      color: const Color(0xFFF5F7FA),
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );
}

/// ボタンらしいタブ（Owner実プレイ指摘 2026-12-19）: 選択中は濃い色で塗って
/// ✓を付け、選んでいないタブは枠線つきの白いボタン。色だけに頼らず形でも
/// 区別する.
class _TabButton extends StatelessWidget {
  const _TabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// タップしやすい高さ（48dp 前後）.
  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? scheme.onPrimary : scheme.primary;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? scheme.primary : Colors.white,
        elevation: selected ? 2 : 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: scheme.primary, width: selected ? 0 : 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (selected) ...[
                    Icon(Icons.check, size: 16, color: fg),
                    const SizedBox(width: 2),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SkillSheetSection extends StatelessWidget {
  const _SkillSheetSection({required this.sheet});

  final PublicDemoSkillSheetSummary sheet;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('public-demo-profile-sheet'),
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (sheet.profileLine.isNotEmpty)
        _InfoRow(
          rowKey: const Key('public-demo-sheet-profile'),
          label: '基本情報',
          value: sheet.profileLine,
        ),
      _InfoRow(
        rowKey: const Key('public-demo-sheet-career'),
        label: 'エンジニア歴',
        value: sheet.career,
      ),
      if (sheet.positionLine.isNotEmpty)
        _InfoRow(
          rowKey: const Key('public-demo-sheet-position'),
          label: '格',
          value: sheet.positionLine,
        ),
      _InfoRow(
        rowKey: const Key('public-demo-sheet-skills'),
        label: '使える技術',
        value: sheet.skills.isEmpty ? 'まだ実務の経験なし' : sheet.skills.join('・'),
      ),
      if (sheet.workPreference.isNotEmpty)
        _InfoRow(
          rowKey: const Key('public-demo-sheet-work-preference'),
          label: '勤務の希望',
          value: sheet.workPreference,
        ),
      _InfoRow(
        rowKey: const Key('public-demo-sheet-fields'),
        label: '分野経験',
        value: sheet.fieldLine.isEmpty ? 'まだなし' : sheet.fieldLine,
      ),
      _InfoRow(
        rowKey: const Key('public-demo-sheet-padding'),
        label: '経歴の盛り',
        value: sheet.paddingLine,
        color: sheet.padded ? PublicDemoFrameColors.danger : null,
      ),
      const SizedBox(height: 4),
      _CareerHistory(rows: sheet.history),
    ],
  );
}

/// スキルシートの案件履歴（直近 [PublicDemoCareerRow.maxRows] 件＋残り件数）.
class _CareerHistory extends StatelessWidget {
  const _CareerHistory({required this.rows});

  final List<PublicDemoCareerRow> rows;

  @override
  Widget build(BuildContext context) {
    final shown = rows.take(PublicDemoCareerRow.maxRows).toList();
    final rest = rows.length - shown.length;
    return Column(
      key: const Key('public-demo-career-history'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          rows.isEmpty ? '案件経歴　まだなし' : '案件経歴（${rows.length}件）',
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
        for (final (i, row) in shown.indexed)
          Container(
            key: Key('public-demo-career-row-$i'),
            margin: const EdgeInsets.only(top: 3),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: row.current ? const Color(0xFFE8F5E9) : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.black12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      row.status,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: row.current
                            ? PublicDemoFrameColors.positive
                            : Colors.black54,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        [
                          if (row.clientName.isNotEmpty) row.clientName,
                          row.title,
                        ].join('／'),
                        // 取引先と案件名は切らない（2026-12-27）.
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (row.padded)
                      const Text(
                        '盛り',
                        key: Key('public-demo-career-padded'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: PublicDemoFrameColors.danger,
                        ),
                      ),
                  ],
                ),
                Text(
                  [
                    if (row.position.isNotEmpty) row.position,
                    if (row.rate.isNotEmpty) row.rate,
                    if (row.field.isNotEmpty) row.field,
                    row.period,
                    if (row.workStyle.isNotEmpty) row.workStyle,
                    row.ending,
                  ].join('・'),
                  // 末尾の契約の終わりを「…」で切らない.
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ],
            ),
          ),
        if (rest > 0)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              'ほか$rest件',
              key: const Key('public-demo-career-more'),
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
      ],
    );
  }
}

/// 「エンジニア歴　3年」の1行（ラベルは左、値は大きめ）.
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.rowKey,
    required this.label,
    required this.value,
    this.color,
  });

  final Key rowKey;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 84,
          child: Text(
            label,
            maxLines: 1,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: Colors.black54,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            key: rowKey,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w700,
              color: color ?? Colors.black87,
            ),
          ),
        ),
      ],
    ),
  );
}

/// 履歴書シートの結果.
enum PublicDemoResumeAction { close, interview, moveOffice }

/// 候補者の履歴書シート（Owner決定 2026-12-18）: 顔・名前・エンジニア歴・
/// 使える技術と経験年数・希望給与・人柄の手がかり1行。パラメータ11種は
/// 見せない. シートの中の「面接する」（面接済みなら「採用を決める」）を
/// 押すと [PublicDemoResumeAction.interview]、「移転先を選ぶ」なら
/// [PublicDemoResumeAction.moveOffice] を返す.
Future<PublicDemoResumeAction> showPublicDemoResumeSheet(
  BuildContext context, {
  required PublicDemoResumeData data,
  required String? disabledReason,
  String? officeFullWarning,
  bool canMoveOffice = false,
}) async {
  final picked = await showModalBottomSheet<PublicDemoResumeAction>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(
      maxWidth: PublicDemoSheetMetrics.maxWidth,
    ),
    builder: (sheetContext) => PublicDemoResumeSheet(
      data: data,
      disabledReason: disabledReason,
      officeFullWarning: officeFullWarning,
      onMoveOffice: canMoveOffice
          ? () => Navigator.of(
              sheetContext,
            ).pop(PublicDemoResumeAction.moveOffice)
          : null,
      onInterview: () =>
          Navigator.of(sheetContext).pop(PublicDemoResumeAction.interview),
      onClose: () =>
          Navigator.of(sheetContext).pop(PublicDemoResumeAction.close),
    ),
  );
  return picked ?? PublicDemoResumeAction.close;
}

class PublicDemoResumeSheet extends StatelessWidget {
  const PublicDemoResumeSheet({
    super.key,
    required this.data,
    required this.disabledReason,
    required this.onInterview,
    required this.onClose,
    this.officeFullWarning,
    this.onMoveOffice,
  });

  final PublicDemoResumeData data;

  /// 面接できない理由（行動切れ・オフィス満員など）. null なら押せる.
  final String? disabledReason;

  /// オフィス満員の事前警告（面接前に人数内訳つきで知らせる）.
  final String? officeFullWarning;

  /// 同じ画面から「移転先を選ぶ」を開くコールバック.
  final VoidCallback? onMoveOffice;
  final VoidCallback onInterview;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      key: Key('public-demo-resume-sheet-${data.applicantId}'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PublicDemoFace(
                personId: data.applicantId,
                ring: PublicDemoFaceRing.pending,
                size: 64,
                semanticLabel: '応募者 ${data.name}',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '履歴書',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.black45,
                      ),
                    ),
                    Text(
                      data.name,
                      key: const Key('public-demo-resume-name'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7FA),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _InfoRow(
                  rowKey: const Key('public-demo-resume-profile'),
                  label: '基本情報',
                  value: data.profileLine,
                ),
                _InfoRow(
                  rowKey: const Key('public-demo-resume-reading'),
                  label: '見立て',
                  value: data.reading,
                ),
                _InfoRow(
                  rowKey: const Key('public-demo-resume-career'),
                  label: 'エンジニア歴',
                  value: data.career,
                ),
                _InfoRow(
                  rowKey: const Key('public-demo-resume-skills'),
                  label: '使える技術',
                  value: data.skills.join('・'),
                ),
                _InfoRow(
                  rowKey: const Key('public-demo-resume-work-preference'),
                  label: '勤務の希望',
                  value: data.workPreference,
                ),
                _InfoRow(
                  rowKey: const Key('public-demo-resume-salary'),
                  label: '年収（賞与込み）',
                  value: data.salary,
                ),
                _InfoRow(
                  rowKey: const Key('public-demo-resume-personality'),
                  label: data.interviewed ? '面接の印象' : '人柄',
                  value: data.personality,
                ),
              ],
            ),
          ),
          if (officeFullWarning case final warning?) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('public-demo-resume-office-full-warning'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFEF6C00)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    warning,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: PublicDemoFrameColors.danger,
                    ),
                  ),
                  if (onMoveOffice != null) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 40,
                      child: FilledButton.tonal(
                        key: const Key('public-demo-resume-move-office'),
                        onPressed: onMoveOffice,
                        child: const Text(
                          '移転先を選ぶ',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: FilledButton(
              key: Key('public-demo-resume-interview-${data.applicantId}'),
              onPressed: disabledReason == null ? onInterview : null,
              child: Text(
                data.interviewed ? '採用を決める' : '面接する',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          if (disabledReason case final reason?
              when reason != officeFullWarning)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                reason,
                key: const Key('public-demo-resume-disabled-reason'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: PublicDemoFrameColors.danger,
                ),
              ),
            ),
          const SizedBox(height: 4),
          TextButton(
            key: const Key('public-demo-resume-close'),
            onPressed: onClose,
            child: const Text('閉じる', style: TextStyle(fontSize: 14)),
          ),
        ],
      ),
    ),
  );
}
