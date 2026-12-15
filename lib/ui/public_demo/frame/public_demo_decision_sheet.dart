import 'package:flutter/material.dart';

import 'public_demo_face.dart';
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
    this.personId,
  });

  /// 選択肢が人なら、その人の顔を出す.
  final String? personId;

  final String id;
  final String label;

  /// What it costs: "行動1", "10万円", "なし", ...
  final String cost;

  /// やめた場合: what happens if the player does not choose this.
  final String ifDeclined;

  /// One line on what choosing it does.
  final String? outcome;
  final PublicDemoChance? chance;
  final String? chanceReason;

  /// Non-null when the option cannot be chosen now (e.g. no 行動 left).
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

Color publicDemoChanceColor(PublicDemoChance chance) => switch (chance) {
  PublicDemoChance.high => PublicDemoFacePalette.working,
  PublicDemoChance.medium => const Color(0xFFEF6C00),
  PublicDemoChance.low => PublicDemoFacePalette.danger,
};

/// 第3.5段階（モックv3）: 大きな選択肢ボタン、成功率は色付きの大きな円、理由1行。
/// ひよりと営業の意見は顔＋吹き出しの一言.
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          Text(
            spec.situation,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Opinion(
                  key: const Key('public-demo-decision-opinion-hiyori'),
                  speaker: 'ひより',
                  text: spec.hiyoriOpinion,
                  color: PublicDemoFrameColors.hiyori,
                  face: const PublicDemoHiyoriFace(size: 30),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Opinion(
                  key: const Key('public-demo-decision-opinion-sales'),
                  speaker: spec.salesVoiceName,
                  text: spec.salesOpinion,
                  color: PublicDemoFrameColors.sales,
                  face: const PublicDemoFace(
                    personId: 'sales-voice',
                    hairColor: Color(0xFFE65100),
                    ring: PublicDemoFaceRing.staff,
                    size: 30,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final option in spec.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _OptionButton(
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
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Column(
        children: [
          face,
          Text(
            speaker,
            maxLines: 1,
            style: const TextStyle(fontSize: 10, color: Colors.black54),
          ),
        ],
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.only(
              topRight: Radius.circular(12),
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(12),
              topLeft: Radius.circular(3),
            ),
          ),
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, height: 1.3),
          ),
        ),
      ),
    ],
  );
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({required this.option, required this.onTap});

  final PublicDemoDecisionOption option;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    // 結果が運に左右されない択（借りる・見送る等）は「高（確実）」と出す。
    final chance = option.chance ?? PublicDemoChance.high;
    final reason =
        option.disabledReason ??
        option.chanceReason ??
        (option.chance == null ? '運に左右されない' : '');
    final color = publicDemoChanceColor(chance);
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: enabled ? Colors.white : const Color(0xFFF2F2F2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: enabled ? scheme.primary : Colors.black12,
            width: enabled ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: Key('public-demo-decision-option-${option.id}'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Row(
              children: [
                if (option.personId case final personId?) ...[
                  PublicDemoFace(personId: personId, size: 40),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        option.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: enabled ? scheme.primary : Colors.black38,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          _Chip(text: option.cost),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              reason,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: option.disabledReason != null
                                    ? PublicDemoFrameColors.danger
                                    : Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'やめると：${option.ifDeclined}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  label: '成功率 ${chance.label}',
                  child: Container(
                    key: Key(
                      'public-demo-decision-chance-${option.id}-${chance.name}',
                    ),
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: enabled ? color : color.withValues(alpha: 0.35),
                    ),
                    child: Text(
                      chance.label,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
    ),
  );
}

/// 判断の結果（面談の結果など）を大きく出すシート.
Future<void> showPublicDemoOutcomeSheet(
  BuildContext context, {
  required bool success,
  required String title,
  required String line,
  String? personId,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  builder: (sheetContext) => SafeArea(
    top: false,
    child: Padding(
      key: const Key('public-demo-outcome-sheet'),
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (personId != null)
            PublicDemoFace(
              personId: personId,
              size: 72,
              mouth: success ? PublicDemoMouth.smile : PublicDemoMouth.flat,
              ring: success
                  ? PublicDemoFaceRing.working
                  : PublicDemoFaceRing.waiting,
            ),
          const SizedBox(height: 8),
          Text(
            title,
            key: const Key('public-demo-outcome-title'),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: success
                  ? PublicDemoFacePalette.working
                  : PublicDemoFacePalette.danger,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            line,
            key: const Key('public-demo-outcome-line'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('public-demo-outcome-close'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: const Text('OK', style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    ),
  ),
);
