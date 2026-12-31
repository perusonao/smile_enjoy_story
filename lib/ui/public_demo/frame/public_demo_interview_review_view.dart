import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_interview_game.dart';
import '../../../game/public_demo/public_demo_interview_review.dart';
import 'public_demo_frame_display.dart' show publicDemoManYen;
import 'public_demo_frame_widgets.dart';

/// 面談の振り返り画面（Owner指示 2026-12-30）. スクロールして読む.
Future<void> showPublicDemoInterviewReview(
  BuildContext context, {
  required String decisiveWorkLine,
  required List<PublicDemoInterviewReviewSection> sections,
  PublicDemoInterviewPayNote? payNote,
}) => showDialog<void>(
  context: context,
  builder: (context) => PublicDemoInterviewReviewView(
    decisiveWorkLine: decisiveWorkLine,
    sections: sections,
    payNote: payNote,
  ),
);

/// 結果の画面の顔の横に置く「振り返り」ボタン。顔の行に並べて、結果の画面の
/// 高さは増やさない（360×800 や低い画面ではみ出さないように）.
class PublicDemoInterviewReviewBeside extends StatelessWidget {
  const PublicDemoInterviewReviewBeside({
    super.key,
    required this.face,
    required this.onReview,
  });

  final Widget face;

  /// null ならボタンを出さず、顔だけ中央に置く.
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: SizedBox.shrink()),
      face,
      Expanded(
        child: onReview == null
            ? const SizedBox.shrink()
            : Align(
                alignment: Alignment.centerRight,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: OutlinedButton.icon(
                    key: const Key('public-demo-interview-review-open'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: onReview,
                    icon: const Icon(Icons.fact_check_outlined, size: 18),
                    label: const Text('振り返り'),
                  ),
                ),
              ),
      ),
    ],
  );
}

class PublicDemoInterviewReviewView extends StatelessWidget {
  const PublicDemoInterviewReviewView({
    super.key,
    required this.decisiveWorkLine,
    required this.sections,
    this.payNote,
  });

  /// 振り返りの一番上に出す「決め手の仕事」の1行。下のゲージはその裏付け.
  final String decisiveWorkLine;
  final List<PublicDemoInterviewReviewSection> sections;
  final PublicDemoInterviewPayNote? payNote;

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    key: const Key('public-demo-interview-review'),
    backgroundColor: const Color(0xFFFFF8EE),
    child: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '面談の振り返り',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                ),
                IconButton(
                  key: const Key('public-demo-interview-review-close'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 長い案件名でも1行に収める.
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        decisiveWorkLine,
                        key: const Key(
                          'public-demo-interview-review-decisive-work',
                        ),
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                  for (final section in sections) _Section(section: section),
                  const Text(
                    'ゲージは受け答えの内訳の目安です。合否は手応え'
                    '（合格ライン${PublicDemoInterviewPlan.passLine}）で決まり、'
                    '案件の難しさや運も含まれます。',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  if (payNote case final note?) ...[
                    const SizedBox(height: 12),
                    _PayNote(note: note),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.section});

  final PublicDemoInterviewReviewSection section;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${section.title}：${section.passed ? '合格' : '見送り'}',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: section.passed
                ? const Color(0xFF2E7D32)
                : PublicDemoFrameColors.danger,
          ),
        ),
        if (section.mainReason case final reason?)
          Text('理由：$reason', style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 8),
        const Text(
          '裏付け',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        for (final gauge in section.gauges) _Gauge(gauge: gauge),
        const SizedBox(height: 4),
        const Text(
          '聞かれたこと',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
        for (final (index, item) in section.items.indexed)
          _Item(number: index + 1, item: item),
      ],
    ),
  );
}

class _Gauge extends StatelessWidget {
  const _Gauge({required this.gauge});

  final PublicDemoReviewGauge gauge;

  @override
  Widget build(BuildContext context) {
    final color = gauge.value >= 60
        ? const Color(0xFF2E7D32)
        : const Color(0xFFEF6C00);
    return Semantics(
      label: '${gauge.label} ${gauge.value}。${gauge.reason}',
      excludeSemantics: true,
      child: Padding(
        key: Key('public-demo-interview-review-gauge-${gauge.label}'),
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 80,
                  child: Text(
                    gauge.label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    value: gauge.value / 100,
                    minHeight: 12,
                    borderRadius: BorderRadius.circular(6),
                    color: color,
                    backgroundColor: const Color(0xFFEEEEEE),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${gauge.value}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
            Text(
              gauge.reason,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.number, required this.item});

  final int number;
  final PublicDemoReviewItem item;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (item.result) {
      PublicDemoReviewResult.cleared => (
        Icons.check_circle,
        const Color(0xFF2E7D32),
      ),
      PublicDemoReviewResult.clearedWithCost => (
        Icons.error,
        const Color(0xFFEF6C00),
      ),
      PublicDemoReviewResult.stumbled => (
        Icons.cancel,
        PublicDemoFrameColors.danger,
      ),
    };
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 4),
              Text(
                item.result.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          Text(
            'Q$number ${item.question}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          Text('「${item.answer}」', style: const TextStyle(fontSize: 13)),
          if (item.note case final note?)
            Text(
              note,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
        ],
      ),
    );
  }
}

class _PayNote extends StatelessWidget {
  const _PayNote({required this.note});

  final PublicDemoInterviewPayNote note;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('public-demo-interview-review-pay-note'),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3E0),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFEF6C00)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '注意：単価は給料ではありません',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          '単価 月${publicDemoManYen(note.monthlyRate)}は、客先が会社に払うお金です。'
          '${note.engineerName}さんの月給は${publicDemoManYen(note.monthlySalary)}'
          '（社会保険などを含む会社の負担は月${publicDemoManYen(note.monthlyLaborCost)}）。',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
      ],
    ),
  );
}
