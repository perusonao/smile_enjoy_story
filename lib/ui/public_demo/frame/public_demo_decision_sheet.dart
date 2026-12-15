import 'package:flutter/material.dart';

import 'public_demo_frame_widgets.dart';

/// 再設計 第3段階「見た目と物語」: 判断シート.
///
/// Every decision in the frame opens the same bottom sheet: at most 78% of
/// the screen, at most three options, each with its cost and what happens
/// if the player does not pick it (やめた場合), and — where the outcome is a
/// roll — a 成功率 of 高／中／低 with its reason. ひより (慎重) and 営業
/// (攻め) always give opposite opinions: the sheet never marks one option
/// as the right answer.

/// 成功率の3段表示. Thresholds: 70%以上=高, 40%以上=中, それ未満=低.
enum PublicDemoChance {
  high('高'),
  medium('中'),
  low('低');

  const PublicDemoChance(this.label);
  final String label;

  static PublicDemoChance ofPercent(int percent) {
    if (percent >= 70) return high;
    if (percent >= 40) return medium;
    return low;
  }
}

class PublicDemoDecisionOption {
  const PublicDemoDecisionOption({
    required this.id,
    required this.label,
    required this.cost,
    required this.ifDeclined,
    this.outcome,
    this.chance,
    this.chanceReason,
    this.disabledReason,
  });

  final String id;
  final String label;

  /// What it costs: "手番1", "10万円", "なし", ...
  final String cost;

  /// やめた場合: what happens if the player does not choose this.
  final String ifDeclined;

  /// One line on what choosing it does.
  final String? outcome;
  final PublicDemoChance? chance;
  final String? chanceReason;

  /// Non-null when the option cannot be chosen now (e.g. no 手番 left).
  final String? disabledReason;

  bool get enabled => disabledReason == null;
}

class PublicDemoDecisionSpec {
  const PublicDemoDecisionSpec({
    required this.id,
    required this.title,
    required this.situation,
    required this.hiyoriOpinion,
    required this.salesOpinion,
    required this.options,
    this.salesVoiceName = '営業',
  }) : assert(options.length >= 1 && options.length <= maxOptions);

  static const int maxOptions = 3;

  /// Max share of the screen height the sheet may take.
  static const double maxHeightFactor = 0.78;

  final String id;
  final String title;

  /// Up to two lines on what is at stake.
  final String situation;

  /// ひより（慎重）.
  final String hiyoriOpinion;

  /// 営業（攻め）.
  final String salesOpinion;
  final String salesVoiceName;
  final List<PublicDemoDecisionOption> options;
}

/// Opens [spec] and returns the chosen option's id (null when closed).
Future<String?> showPublicDemoDecisionSheet(
  BuildContext context,
  PublicDemoDecisionSpec spec,
) {
  final height = MediaQuery.sizeOf(context).height;
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxHeight: height * PublicDemoDecisionSpec.maxHeightFactor,
    ),
    builder: (sheetContext) => PublicDemoDecisionSheet(
      spec: spec,
      onChoose: (id) => Navigator.of(sheetContext).pop(id),
    ),
  );
}

class PublicDemoDecisionSheet extends StatelessWidget {
  const PublicDemoDecisionSheet({
    super.key,
    required this.spec,
    required this.onChoose,
  });

  final PublicDemoDecisionSpec spec;
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      key: Key('public-demo-decision-sheet-${spec.id}'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            spec.title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            spec.situation,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 10),
          _Opinion(
            key: const Key('public-demo-decision-opinion-hiyori'),
            speaker: 'ひより（慎重）',
            text: spec.hiyoriOpinion,
            color: PublicDemoFrameColors.hiyori,
            face: const PublicDemoHiyoriFace(size: 32),
          ),
          const SizedBox(height: 6),
          _Opinion(
            key: const Key('public-demo-decision-opinion-sales'),
            speaker: '${spec.salesVoiceName}（攻め）',
            text: spec.salesOpinion,
            color: PublicDemoFrameColors.sales,
            face: const PublicDemoFaceFrame(
              initial: '営',
              color: Color(0xFFE65100),
              size: 32,
            ),
          ),
          const SizedBox(height: 12),
          for (final option in spec.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _OptionCard(
                option: option,
                onTap: option.enabled ? () => onChoose(option.id) : null,
              ),
            ),
        ],
      ),
    ),
  );
}

class _Opinion extends StatelessWidget {
  const _Opinion({
    super.key,
    required this.speaker,
    required this.text,
    required this.color,
    required this.face,
  });

  final String speaker;
  final String text;
  final Color color;
  final Widget face;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        face,
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                speaker,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.option, required this.onTap});

  final PublicDemoDecisionOption option;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    // 結果が運に左右されない択（借りる・見送る等）は「高（確実）」と出す。
    final chance = option.chance ?? PublicDemoChance.high;
    final reason =
        option.chanceReason ??
        (option.chance == null ? '運に左右されない。選べば必ずそうなる' : '');
    return Material(
      color: enabled ? Colors.white : const Color(0xFFF2F2F2),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: enabled ? scheme.primary : Colors.black12),
      ),
      child: InkWell(
        key: Key('public-demo-decision-option-${option.id}'),
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: enabled ? scheme.primary : Colors.black38,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _Chip(
                    key: Key(
                      'public-demo-decision-chance-${option.id}-${chance.name}',
                    ),
                    text: '成功率 ${chance.label}',
                    color: switch (chance) {
                      PublicDemoChance.high => PublicDemoFrameColors.positive,
                      PublicDemoChance.medium => const Color(0xFFEF6C00),
                      PublicDemoChance.low => PublicDemoFrameColors.danger,
                    },
                  ),
                ],
              ),
              const SizedBox(height: 3),
              // コストと結果は1行に並べる（3択でもシートが78%に収まるように）.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Chip(text: 'コスト ${option.cost}'),
                  if (option.outcome case final outcome?) ...[
                    const SizedBox(width: 6),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Text(
                          outcome,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              _Line(text: '理由：$reason'),
              _Line(text: 'やめた場合：${option.ifDeclined}'),
              if (option.disabledReason case final reason?)
                _Line(text: reason, color: PublicDemoFrameColors.danger),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12, color: color ?? Colors.black87),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({super.key, required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: (color ?? Colors.black54).withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.bold,
        color: color ?? Colors.black87,
      ),
    ),
  );
}
