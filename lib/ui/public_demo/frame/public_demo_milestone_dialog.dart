import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_hiyori.dart';
import '../../../game/public_demo/public_demo_milestones.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_value_breakdown.dart';
import '../../theme.dart';

/// 節目演出（Owner決定 2026-12-20）: ひよりの言葉＋社員の顔＋数字の小さな
/// ダイアログ。数字の達成を祝う場で、選ぶことはない（閉じるだけ）.
/// 360×800 でスクロールなしに収まるよう、忘年会は10人まで1人1行で出す.
class PublicDemoMilestoneDialog extends StatelessWidget {
  const PublicDemoMilestoneDialog({
    super.key,
    required this.aggregate,
    required this.scene,
  });

  final PublicDemoAggregate aggregate;
  final PublicDemoScene scene;

  /// いま画面に出している（重ねて開かない）.
  static bool open = false;

  static const int maxParty = 10;
  static const int maxFaces = 6;

  /// ひよりの言葉.
  static String hiyoriWords(
    PublicDemoScene scene, {
    PublicDemoHiyoriPath? path,
  }) => switch (scene.kind) {
    PublicDemoMilestoneKind.personMonths100 =>
      '通算100人月です！ 現場でみんなが積み上げてきた時間の数字ですよ。',
    PublicDemoMilestoneKind.firstAnniversary => '創業から1年。社長ひとりで始めた会社が、ここまで来ました。',
    PublicDemoMilestoneKind.staff10 => '社員が10人になりました！ もう立派な会社です。',
    PublicDemoMilestoneKind.valueReached =>
      '企業価値が${publicDemoManYen(scene.figure)}に届きました。お見事です！',
    PublicDemoMilestoneKind.yearEndParty =>
      '今年もおつかれさまでした！ 数字を肴に、乾杯しましょう。みんなの本音も聞こえてきますよ。',
    PublicDemoMilestoneKind.hiyoriGrowth => PublicDemoHiyoriVoice.growthLine(
      path ?? PublicDemoHiyoriPath.general,
      scene.figure,
    ),
    PublicDemoMilestoneKind.companyTrip =>
      '社員旅行、おつかれさまでした！ 旅先では、普段は聞けない本音や私生活の話もこぼれていましたよ。',
  };

  /// 大きく見せる数字.
  static String figureText(PublicDemoScene scene) => switch (scene.kind) {
    PublicDemoMilestoneKind.personMonths100 => '${scene.figure}人月',
    PublicDemoMilestoneKind.firstAnniversary => '創業${scene.figure}年',
    PublicDemoMilestoneKind.staff10 => '社員${scene.figure}人',
    PublicDemoMilestoneKind.valueReached => publicDemoManYen(scene.figure),
    PublicDemoMilestoneKind.yearEndParty =>
      '企業価値 ${publicDemoManYen(scene.figure)}',
    PublicDemoMilestoneKind.hiyoriGrowth => '成長 ${scene.figure}段階',
    PublicDemoMilestoneKind.companyTrip => '参加 ${scene.figure}人',
  };

  String _nameOf(String id) =>
      aggregate.workflow.engineers.where((e) => e.id == id).firstOrNull?.name ??
      id;

  @override
  Widget build(BuildContext context) {
    final party =
        scene.kind == PublicDemoMilestoneKind.yearEndParty ||
        scene.kind == PublicDemoMilestoneKind.companyTrip;
    final ids = [for (final e in aggregate.workflow.engineers) e.id];
    final lines = scene.lines.take(maxParty).toList();
    final more = scene.lines.length - lines.length;
    return Dialog(
      key: Key('public-demo-milestone-${scene.key}'),
      insetPadding: SesTheme.dialogInset(vertical: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '節目：${scene.kind.title}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 6),
            Text(
              figureText(scene),
              key: const Key('public-demo-milestone-figure'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PublicDemoHiyoriFace(
                  mood: PublicDemoHiyoriMood.joy,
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
                      hiyoriWords(scene, path: aggregate.hiyori.path),
                      key: const Key('public-demo-milestone-hiyori'),
                      style: const TextStyle(fontSize: 13, height: 1.3),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // 企業価値の節目・忘年会: 数字の内訳（純資金・稼ぐ力・待機…）を出す.
            // 年度結果・会計と同じ1か所の計算（2026-12-23）.
            if (scene.kind == PublicDemoMilestoneKind.valueReached ||
                scene.kind == PublicDemoMilestoneKind.yearEndParty) ...[
              Text(
                'いまの企業価値 ${publicDemoManYen(aggregate.enterpriseValue.value)}＝'
                '${PublicDemoValueBreakdownText.line(aggregate.enterpriseValue, publicDemoManYen)}',
                key: const Key('public-demo-milestone-value-breakdown'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.25,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 6),
            ],
            if (party) ...[
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    key: Key('public-demo-milestone-line-${line.engineerId}'),
                    children: [
                      PublicDemoFace(personId: line.engineerId, size: 32),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${_nameOf(line.engineerId)}：',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextSpan(text: line.text),
                            ],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, height: 1.2),
                        ),
                      ),
                    ],
                  ),
                ),
              if (more > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    scene.kind == PublicDemoMilestoneKind.companyTrip
                        ? 'ほか$more人も、それぞれ旅を楽しんだ'
                        : 'ほか$more人も、それぞれ杯を傾けた',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ),
            ] else
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (final id in ids.take(maxFaces))
                    PublicDemoFace(personId: id, size: 44),
                ],
              ),
            const SizedBox(height: 10),
            FilledButton(
              key: const Key('public-demo-milestone-close'),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('ありがとう！'),
            ),
          ],
        ),
      ),
    );
  }
}
