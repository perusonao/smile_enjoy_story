import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_skill_sheet_padding.dart';
import '../../../game/public_demo/public_demo_interview_game.dart';
import 'public_demo_decisions.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_interview_review_view.dart';
import 'public_demo_interview_game_view.dart'
    show PublicDemoInterviewGameView, PublicDemoInterviewGauge;

/// 上位面談の合格 → 客先面談の結果連絡（Owner決定 2026-12-19）.
///
/// 現実のSESでは、自社の営業が同席できるのは上位会社との面談まで。客先
/// （エンド）の面談には同席できず、結果だけを上位会社の担当から連絡で
/// 受ける。その流れの2場面:
///
/// 1. 合格の演出（[PublicDemoPartnerPassedScene]）: 上位会社の担当の顔と
///    一言、「合格」が一目で分かる。プレイヤーが「客先面談の結果を受ける」
///    を押すまで進まない.
/// 2. 結果連絡（[PublicDemoClientContactScene]）: 上位会社の担当から電話・
///    メッセージで、客先の合否と理由1行が届く.
///
/// 360×800 でスクロールなし。絵と色が中心で、文字は最小限.
Future<PublicDemoDecisionOutcome?> showPublicDemoClientResult(
  BuildContext context, {
  required String engineerId,
  required String engineerName,
  required String interviewerId,
  required PublicDemoDecisionOutcome? Function() onReceive,
  int? gauge,
  String? missedLine,
  bool rateLowered = false,
  String? Function()? clientOutlook,
  VoidCallback? onReview,
}) => showGeneralDialog<PublicDemoDecisionOutcome?>(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black54,
  pageBuilder: (dialogContext, _, _) => PopScope(
    canPop: false,
    child: Dialog.fullscreen(
      key: const Key('public-demo-client-result'),
      backgroundColor: const Color(0xFFFFF8EE),
      child: SafeArea(
        child: PublicDemoClientResultFlow(
          engineerId: engineerId,
          engineerName: engineerName,
          interviewerId: interviewerId,
          gauge: gauge,
          missedLine: missedLine,
          rateLowered: rateLowered,
          clientOutlook: clientOutlook,
          onReceive: onReceive,
          onReview: onReview,
          onDone: (outcome) => Navigator.of(dialogContext).pop(outcome),
        ),
      ),
    ),
  ),
);

/// 合格の演出 → 結果連絡の2場面を続けて出す（面談ミニゲームの画面の中でも、
/// 保存から再開したときの単独の画面でも同じものを使う）.
class PublicDemoClientResultFlow extends StatefulWidget {
  const PublicDemoClientResultFlow({
    super.key,
    required this.engineerId,
    required this.engineerName,
    required this.interviewerId,
    required this.onReceive,
    required this.onDone,
    this.gauge,
    this.breakdownLine,
    this.missedLine,
    this.rateLowered = false,
    this.reasonLines = const [],
    this.clientOutlook,
    this.onReview,
  });

  /// 面談の振り返りを開く（結果を受けたあとの画面に置く。null なら出さない）.
  final VoidCallback? onReview;

  final String engineerId;
  final String engineerName;
  final List<String> reasonLines;

  /// 結果を受ける前に出す、客先の合格率の1行.
  final String? Function()? clientOutlook;

  /// 上位会社の担当（取引先の担当の顔）.
  final String interviewerId;

  /// 上位面談の最終の手応え。保存から再開したときは分からないので null.
  final int? gauge;

  /// 手応えの内訳（受け答えと見込み）。保存から再開したときは null.
  final String? breakdownLine;

  /// 「同席していれば補足できた場面」の1行（同席なしのときだけ）.
  final String? missedLine;
  final bool rateLowered;

  /// 「客先面談の結果を受ける」を押したとき、結果を確定して返す.
  final PublicDemoDecisionOutcome? Function() onReceive;

  /// 結果連絡の場面を閉じる（結果を渡す）.
  final void Function(PublicDemoDecisionOutcome? outcome) onDone;

  @override
  State<PublicDemoClientResultFlow> createState() =>
      _PublicDemoClientResultFlowState();
}

class _PublicDemoClientResultFlowState
    extends State<PublicDemoClientResultFlow> {
  PublicDemoDecisionOutcome? _outcome;
  bool _received = false;

  void _receive() {
    final outcome = widget.onReceive();
    setState(() {
      _outcome = outcome;
      _received = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_received) {
      return PublicDemoPartnerPassedScene(
        engineerId: widget.engineerId,
        engineerName: widget.engineerName,
        interviewerId: widget.interviewerId,
        gauge: widget.gauge,
        breakdownLine: widget.breakdownLine,
        missedLine: widget.missedLine,
        rateLowered: widget.rateLowered,
        reasonLines: widget.reasonLines,
        clientOutlookLine: widget.clientOutlook?.call(),
        onReceive: _receive,
        onReview: widget.onReview,
      );
    }
    return PublicDemoClientContactScene(
      engineerId: widget.engineerId,
      engineerName: widget.engineerName,
      interviewerId: widget.interviewerId,
      outcome: _outcome,
      onClose: () => widget.onDone(_outcome),
      onReview: widget.onReview,
    );
  }
}

/// 上位面談に合格した演出.
class PublicDemoPartnerPassedScene extends StatelessWidget {
  const PublicDemoPartnerPassedScene({
    super.key,
    required this.engineerId,
    required this.engineerName,
    required this.interviewerId,
    required this.onReceive,
    this.gauge,
    this.breakdownLine,
    this.missedLine,
    this.rateLowered = false,
    this.reasonLines = const [],
    this.clientOutlookLine,
    this.onReview,
  });

  final VoidCallback? onReview;

  final String engineerId;
  final String engineerName;
  final String interviewerId;
  final int? gauge;
  final String? breakdownLine;
  final String? clientOutlookLine;
  final String? missedLine;
  final bool rateLowered;
  final VoidCallback onReceive;

  /// 上位面談の合否の理由（同席・本人だけで効いたこと）.
  final List<String> reasonLines;

  static const Color passColor = PublicDemoInterviewGameView.passColor;

  /// 担当の一言（手応えが高いほど前向き）.
  static String lineFor(int? gauge) =>
      (gauge ?? 0) >= 80 ? 'ぜひ客先に推薦したい人材です！' : 'いい面談でした。客先へ推薦します。';

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('public-demo-partner-passed'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          // 合格の札: 緑の帯に大きな「合格」.
          Container(
            key: const Key('public-demo-partner-passed-banner'),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: passColor,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: const Column(
              children: [
                Icon(Icons.verified, size: 44, color: Colors.white),
                SizedBox(height: 2),
                Text(
                  '上位会社面談に合格',
                  key: Key('public-demo-partner-passed-title'),
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          // 担当の顔と一言、本人の顔.
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                children: [
                  PublicDemoFace(
                    key: const Key('public-demo-partner-passed-asker'),
                    personId: interviewerId,
                    size: 104,
                    mouth: PublicDemoMouth.smile,
                    showMoodBand: true,
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    '上位会社の担当',
                    style: TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F2FD),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.black12),
                  ),
                  child: Text(
                    lineFor(gauge),
                    key: const Key('public-demo-partner-passed-line'),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PublicDemoInterviewReviewBeside(
            face: PublicDemoFace(
              key: const Key('public-demo-partner-passed-engineer'),
              personId: engineerId,
              size: 56,
              mouth: PublicDemoMouth.smile,
              showMoodBand: true,
            ),
            onReview: onReview,
          ),
          if (gauge != null) ...[
            const SizedBox(height: 14),
            PublicDemoInterviewGauge(value: gauge!),
            const SizedBox(height: 4),
            if (breakdownLine != null)
              Text(
                breakdownLine!,
                key: const Key('public-demo-partner-passed-breakdown'),
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            Text(
              '合格ライン${PublicDemoInterviewPlan.passLine}を超えた'
              '${reasonLines.isEmpty ? '' : '：${reasonLines.first}'}',
              key: const Key('public-demo-partner-passed-reason'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
          if (rateLowered) ...[
            const SizedBox(height: 10),
            const _Note(
              key: Key('public-demo-partner-passed-rate-lowered'),
              icon: Icons.trending_down,
              color: PublicDemoInterviewGameView.belowColor,
              text: PublicDemoSkillSheetPadding.loweredRateNotice,
            ),
          ],
          if (missedLine != null) ...[
            const SizedBox(height: 10),
            _Note(
              key: const Key('public-demo-partner-passed-missed'),
              icon: Icons.record_voice_over,
              color: const Color(0xFF1565C0),
              text: missedLine!,
            ),
          ],
          const Spacer(flex: 2),
          const Text(
            '客先面談には同席できません。結果は担当から連絡が来ます',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          if (clientOutlookLine != null) ...[
            const SizedBox(height: 2),
            Text(
              clientOutlookLine!,
              key: const Key('public-demo-client-outlook'),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            height: 56,
            child: FilledButton.icon(
              key: const Key('public-demo-receive-client-result'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF8F00),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: onReceive,
              icon: const Icon(Icons.phone_in_talk, size: 26),
              label: const Text(
                '客先面談の結果を受ける',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 上位会社の担当からの連絡（電話・メッセージ風）で、客先の合否と理由1行.
class PublicDemoClientContactScene extends StatefulWidget {
  const PublicDemoClientContactScene({
    super.key,
    required this.engineerId,
    required this.engineerName,
    required this.interviewerId,
    required this.outcome,
    required this.onClose,
    this.onReview,
  });

  final VoidCallback? onReview;

  final String engineerId;
  final String engineerName;
  final String interviewerId;

  /// 客先面談の結果（合格か見送りか、理由1行）.
  final PublicDemoDecisionOutcome? outcome;
  final VoidCallback onClose;

  @override
  State<PublicDemoClientContactScene> createState() =>
      _PublicDemoClientContactSceneState();
}

class _PublicDemoClientContactSceneState
    extends State<PublicDemoClientContactScene>
    with SingleTickerProviderStateMixin {
  /// 着信の演出の長さ（フレームで進めるので、テストは pumpAndSettle で終わる）.
  static const Duration length = Duration(milliseconds: 1600);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: length,
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Animation<double> _step(double begin, double end) => CurvedAnimation(
    parent: _controller,
    curve: Interval(begin, end, curve: Curves.easeOut),
  );

  @override
  Widget build(BuildContext context) {
    final outcome = widget.outcome;
    final success = outcome?.success ?? false;
    final color = success
        ? PublicDemoInterviewGameView.passColor
        : PublicDemoFrameColors.danger;
    final reason = success
        ? (outcome?.detail ?? outcome?.line ?? '')
        : (outcome?.line ?? '');
    return Padding(
      key: const Key('public-demo-client-contact'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 電話の帯（通話中）.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF263238),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.phone_in_talk, color: Color(0xFF69F0AE)),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '上位会社の担当から連絡',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                FadeTransition(
                  opacity: Tween<double>(begin: 1, end: 0.25).animate(
                    CurvedAnimation(
                      parent: _controller,
                      curve: Curves.easeInOut,
                    ),
                  ),
                  child: const Icon(
                    Icons.fiber_manual_record,
                    size: 14,
                    color: Colors.redAccent,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          PublicDemoInterviewReviewBeside(
            face: PublicDemoFace(
              key: const Key('public-demo-client-contact-caller'),
              personId: widget.interviewerId,
              size: 96,
              mouth: success ? PublicDemoMouth.smile : PublicDemoMouth.frown,
              showMoodBand: true,
            ),
            onReview: widget.onReview,
          ),
          const SizedBox(height: 12),
          // メッセージ1: 連絡のはじまり.
          FadeTransition(
            opacity: _step(0.0, 0.3),
            child: const _Message(
              key: Key('public-demo-client-contact-hello'),
              text: 'お疲れさまです。客先面談の結果が出ました。',
            ),
          ),
          const SizedBox(height: 10),
          // メッセージ2: 合否（色と大きな文字）.
          FadeTransition(
            opacity: _step(0.35, 0.7),
            child: Container(
              key: const Key('public-demo-client-contact-verdict'),
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Icon(
                    success ? Icons.check_circle : Icons.cancel,
                    size: 40,
                    color: Colors.white,
                  ),
                  Text(
                    success ? '客先も合格' : '客先は見送り',
                    key: const Key('public-demo-client-contact-verdict-text'),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // メッセージ3: 理由1行.
          FadeTransition(
            opacity: _step(0.7, 1.0),
            child: _Message(
              key: const Key('public-demo-client-contact-reason'),
              text: reason,
              emphasis: true,
            ),
          ),
          // 判定の理由（2026-12-21）: 何が客先の判定に効いたか.
          if (widget.outcome?.basis.isNotEmpty ?? false) ...[
            const SizedBox(height: 10),
            FadeTransition(
              opacity: _step(0.7, 1.0),
              child: Container(
                key: const Key('public-demo-client-contact-basis'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.black12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '判定の理由',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.black54,
                      ),
                    ),
                    for (final line in widget.outcome!.basis.take(3))
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '・$line',
                          style: const TextStyle(fontSize: 12.5, height: 1.25),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const Spacer(flex: 2),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('public-demo-client-contact-close'),
              style: FilledButton.styleFrom(
                backgroundColor: success
                    ? PublicDemoInterviewGameView.passColor
                    : const Color(0xFFFF8F00),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: widget.onClose,
              child: Text(
                success ? '参画先を決める' : '閉じる',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// メッセージの吹き出し（左寄せ）.
class _Message extends StatelessWidget {
  const _Message({super.key, required this.text, this.emphasis = false});

  final String text;
  final bool emphasis;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: emphasis ? const Color(0xFFFFF3E0) : const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: emphasis ? 15 : 14,
          fontWeight: emphasis ? FontWeight.bold : FontWeight.normal,
          height: 1.3,
        ),
      ),
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({
    super.key,
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13, color: color, height: 1.3),
          ),
        ),
      ],
    ),
  );
}
