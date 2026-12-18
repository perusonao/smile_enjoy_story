import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_employee_traits.dart';
import 'public_demo_face.dart';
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
  });

  final PublicDemoPersonProfile profile;

  /// 選択肢タブの名前（「研修・1on1」「1on1・契約」）.
  final String actionsLabel;
  final Widget actions;

  /// パラメータ欄の1行の高さ.
  static const double rowHeight = 19;

  @override
  State<PublicDemoProfileTabs> createState() => _PublicDemoProfileTabsState();
}

enum _ProfileTab { actions, params, sheet }

class _PublicDemoProfileTabsState extends State<PublicDemoProfileTabs> {
  _ProfileTab _tab = _ProfileTab.actions;

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    Widget tab(_ProfileTab value, String key, String label) => Expanded(
      child: _TabButton(
        key: Key(key),
        label: label,
        selected: _tab == value,
        onTap: () => setState(() => _tab = value),
      ),
    );
    return Column(
      key: const Key('public-demo-profile-panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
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
              'パラメータ ${profile.knownCount}/${PublicDemoPersonProfile.itemCount}',
            ),
            tab(_ProfileTab.sheet, 'public-demo-profile-tab-sheet', 'スキルシート'),
          ],
        ),
        const SizedBox(height: 6),
        switch (_tab) {
          _ProfileTab.actions => widget.actions,
          _ProfileTab.params => _Box(
            child: _ParamSection(rows: profile.params),
          ),
          _ProfileTab.sheet => _Box(
            child: _SkillSheetSection(sheet: profile.sheet),
          ),
        },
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? scheme.primary : Colors.black12,
                  width: selected ? 3 : 1,
                ),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: selected ? scheme.primary : Colors.black45,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _markColor(PublicDemoParamRow row) {
  final band = row.band;
  if (band == null) return const Color(0xFFBDBDBD);
  final color = switch (band) {
    PublicDemoTraitBand.high => PublicDemoFrameColors.positive,
    PublicDemoTraitBand.medium => const Color(0xFF1E88E5),
    PublicDemoTraitBand.low => PublicDemoFrameColors.danger,
  };
  return row.faint ? color.withValues(alpha: 0.5) : color;
}

class _ParamSection extends StatelessWidget {
  const _ParamSection({required this.rows});

  final List<PublicDemoParamRow> rows;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('public-demo-profile-params'),
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (index, row) in rows.indexed)
        SizedBox(
          key: Key('public-demo-param-row-$index'),
          height: PublicDemoProfileTabs.rowHeight,
          child: Row(
            children: [
              SizedBox(
                width: 104,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    row.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: row.known ? Colors.black87 : Colors.black45,
                    ),
                  ),
                ),
              ),
              Container(
                width: 30,
                height: 16,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _markColor(row),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  row.mark,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    row.line,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: row.known ? Colors.black87 : Colors.black45,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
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
      _InfoRow(
        rowKey: const Key('public-demo-sheet-career'),
        label: 'エンジニア歴',
        value: sheet.career,
      ),
      _InfoRow(
        rowKey: const Key('public-demo-sheet-skills'),
        label: '使える技術',
        value: sheet.skills.isEmpty ? 'まだ実務の経験なし' : sheet.skills.join('・'),
      ),
      _InfoRow(
        rowKey: const Key('public-demo-sheet-padding'),
        label: '盛り',
        value: sheet.paddingLine,
        color: sheet.padded ? PublicDemoFrameColors.danger : null,
      ),
    ],
  );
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

/// 候補者の履歴書シート（Owner決定 2026-12-18）: 顔・名前・エンジニア歴・
/// 使える技術と経験年数・希望給与・人柄の手がかり1行。パラメータ11種は
/// 見せない. シートの中の「面接する」（面接済みなら「採用を決める」）を
/// 押すと true を返す.
Future<bool> showPublicDemoResumeSheet(
  BuildContext context, {
  required PublicDemoResumeData data,
  required String? disabledReason,
}) async {
  final picked = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(
      maxWidth: PublicDemoSheetMetrics.maxWidth,
    ),
    builder: (sheetContext) => PublicDemoResumeSheet(
      data: data,
      disabledReason: disabledReason,
      onInterview: () => Navigator.of(sheetContext).pop(true),
      onClose: () => Navigator.of(sheetContext).pop(false),
    ),
  );
  return picked ?? false;
}

class PublicDemoResumeSheet extends StatelessWidget {
  const PublicDemoResumeSheet({
    super.key,
    required this.data,
    required this.disabledReason,
    required this.onInterview,
    required this.onClose,
  });

  final PublicDemoResumeData data;

  /// 面接できない理由（行動切れなど）. null なら押せる.
  final String? disabledReason;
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
                semanticLabel: '候補者 ${data.name}',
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
                  rowKey: const Key('public-demo-resume-salary'),
                  label: '希望給与',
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
          const SizedBox(height: 12),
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
          if (disabledReason case final reason?)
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
