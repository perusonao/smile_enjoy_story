import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_interview_game.dart';
import '../../../game/public_demo/public_demo_interview_judgement.dart';
import '../../../game/public_demo/public_demo_interview_review.dart';
import '../../../game/public_demo/public_demo_return_day.dart';
import '../../../game/public_demo/public_demo_skill_sheet_padding.dart';
import 'public_demo_client_result_view.dart';
import 'public_demo_decisions.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_interview_review_view.dart';
import 'public_demo_return_day_view.dart' show PublicDemoInterviewFormatBadge;
import 'public_demo_person_name.dart';

/// 面談ミニゲームの画面（Owner決定 2026-12-17）.
///
/// 顔が主役: 相手の担当（質問する人）と社員（答える人）を大きな顔で並べ、
/// 吹き出しで質問と答えを見せる。数字は手応えの1つだけ、大きく出す.
/// 同席していれば、下の大きなボタンで振る舞いを選ぶ。同席していない面談
/// （本人だけの上位会社面談）も、自動では進まない。「答えを聞く」「次の
/// 質問へ」「結果を見る」を押したときだけ進む（2026-12-20 テストプレイ）.
///
/// Owner決定 2026-12-19: この面談は「上位会社との面談」。客先（エンド）の
/// 面談には同席できないので、客先の結果は、上位面談に合格したあと
/// 「客先面談の結果を受ける」を押すと、上位会社の担当からの連絡で分かる.
///
/// [onPartnerFinished] は上位会社面談の3問目のあとに一度だけ呼ばれ、
/// 上位面談の結果（合格か見送りか。ここで保存される）を返す。合格なら
/// 合格の演出が出て、[onReceiveClientResult] が呼ばれるのはプレイヤーが
/// 「客先面談の結果を受ける」を押したときだけ。閉じたとき、客先の結果を
/// 受けていればその結果を返す.
Future<PublicDemoDecisionOutcome?> showPublicDemoInterviewGame(
  BuildContext context, {
  required String engineerId,
  required PublicDemoInterviewPlan partner,
  required PublicDemoDecisionOutcome? Function(
    List<PublicDemoInterviewMove> partnerMoves,
  )
  onPartnerFinished,
  required PublicDemoDecisionOutcome? Function() onReceiveClientResult,
  String? Function()? clientOutlook,
  required String decisiveWorkLine,
  PublicDemoInterviewPayNote? payNote,
  bool padded = false,
  PublicDemoInterviewRun? Function()? clientRun,
}) => showGeneralDialog<PublicDemoDecisionOutcome?>(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black54,
  pageBuilder: (dialogContext, _, _) => PublicDemoInterviewGameView(
    engineerId: engineerId,
    partner: partner,
    onPartnerFinished: onPartnerFinished,
    onReceiveClientResult: onReceiveClientResult,
    clientOutlook: clientOutlook,
    decisiveWorkLine: decisiveWorkLine,
    payNote: payNote,
    padded: padded,
    clientRun: clientRun,
  ),
);

/// 面談ミニゲームの画面本体.
class PublicDemoInterviewGameView extends StatefulWidget {
  const PublicDemoInterviewGameView({
    super.key,
    required this.engineerId,
    required this.partner,
    required this.onPartnerFinished,
    required this.onReceiveClientResult,
    required this.decisiveWorkLine,
    this.clientOutlook,
    this.payNote,
    this.padded = false,
    this.clientRun,
  });

  /// 振り返りの一番上の1行（[PublicDemoDecisiveWork.lineFor]。面談の前に作る）.
  final String decisiveWorkLine;

  /// 振り返り（2026-12-30）: 単価と月給の注意（出さないなら null）.
  final PublicDemoInterviewPayNote? payNote;

  /// スキルシートを盛って出したか.
  final bool padded;

  /// 客先面談の結果を受けたあとの、客先の進行（受ける前は null）.
  final PublicDemoInterviewRun? Function()? clientRun;

  final String engineerId;
  final PublicDemoInterviewPlan partner;
  final PublicDemoDecisionOutcome? Function(List<PublicDemoInterviewMove>)
  onPartnerFinished;
  final PublicDemoDecisionOutcome? Function() onReceiveClientResult;
  final String? Function()? clientOutlook;

  /// 手応えの色: 合否ライン以上は緑、未満は橙.
  static const Color passColor = Color(0xFF2E7D32);
  static const Color belowColor = Color(0xFFEF6C00);

  @override
  State<PublicDemoInterviewGameView> createState() =>
      _PublicDemoInterviewGameViewState();
}

enum _Phase { asking, answered, result, passed }

class _PublicDemoInterviewGameViewState
    extends State<PublicDemoInterviewGameView> {
  int _index = 0;
  _Phase _phase = _Phase.asking;
  final List<PublicDemoInterviewMove> _partnerMoves = [];
  PublicDemoDecisionOutcome? _outcome;
  PublicDemoInterviewRun? _partnerRun;

  PublicDemoInterviewPlan get _plan => widget.partner;

  bool get _interactive => widget.partner.attended;

  PublicDemoInterviewRun get _run => widget.partner.play(_partnerMoves);

  void _choose(PublicDemoInterviewMove move) {
    if (_phase != _Phase.asking || !_interactive) return;
    setState(() {
      _partnerMoves.add(move);
      _phase = _Phase.answered;
    });
  }

  void _advance() {
    if (!mounted) return;
    if (_phase == _Phase.answered && _index + 1 >= _plan.questions.length) {
      // 3問目のあと: 上位面談の結果を確定して保存する（合格なら、客先の結果を
      // 受ける前の段階で保存される）。setState の外で呼ぶ.
      final run = widget.partner.play(_partnerMoves);
      final outcome = widget.onPartnerFinished(
        List.unmodifiable(_partnerMoves),
      );
      setState(() {
        _partnerRun = run;
        _outcome = outcome;
        _phase = run.passed == true && outcome != null
            ? _Phase.passed
            : _Phase.result;
      });
      return;
    }
    setState(() {
      if (_phase == _Phase.asking) {
        if (!_interactive) {
          _partnerMoves.add(PublicDemoInterviewMove.leave);
        }
        _phase = _Phase.answered;
        return;
      }
      if (_phase != _Phase.answered) return;
      _index++;
      _phase = _Phase.asking;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase == _Phase.result,
      child: Dialog.fullscreen(
        key: const Key('public-demo-interview-game'),
        backgroundColor: const Color(0xFFFFF8EE),
        child: SafeArea(
          child: switch (_phase) {
            _Phase.result => _buildResult(),
            _Phase.passed => _buildPassed(),
            _ => _buildRound(),
          },
        ),
      ),
    );
  }

  Widget _buildRound() {
    final plan = _plan;
    final run = _run;
    final turn = _phase == _Phase.answered && run.turns.length > _index
        ? run.turns[_index]
        : null;
    final question = plan.questions[_index];
    final strong = plan.strong[_index];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            title: '上位会社面談',
            withPresident: plan.attended,
            format: plan.format,
            index: _index,
            total: plan.questions.length,
          ),
          const SizedBox(height: 8),
          // 3問の途中の値は受け答えの分だけで、合否を決める手応えではない.
          // 合格ラインの色を付けない（途中で緑でも、調整で不合格になる）.
          PublicDemoInterviewGauge(
            value: turn?.gaugeAfter ?? run.gauge,
            provisional: true,
          ),
          const SizedBox(height: 4),
          // 合格ラインの開示（2026-12-21）: 線の意味と、相手・案件の傾向.
          // バーは成功率（％）ではないことと、下がった理由も同じ場所に出す.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${_gaugeNote(turn)}'
              '\n${plan.advice.contextLine}',
              key: const Key('public-demo-interview-pass-line-note'),
              maxLines: 2,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                color: turn?.penaltyNote == null
                    ? Colors.black54
                    : PublicDemoInterviewGameView.belowColor,
              ),
            ),
          ),
          const Spacer(),
          _Speaker(
            key: const Key('public-demo-interview-asker'),
            personId: plan.interviewerId,
            name: plan.interviewerLabel,
            mouth: switch (turn?.mood) {
              PublicDemoInterviewMood.pleased => PublicDemoMouth.smile,
              PublicDemoInterviewMood.doubtful => PublicDemoMouth.frown,
              _ => PublicDemoMouth.flat,
            },
            bubbleColor: const Color(0xFFE3F2FD),
            text: question.text,
            textKey: const Key('public-demo-interview-question'),
            reply: turn?.reaction,
            replyKey: const Key('public-demo-interview-reaction'),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 58,
            child: turn?.presidentLine != null
                ? _PresidentLine(text: turn!.presidentLine!)
                // 面談形式（2026-12-17）: 同席中は、補足の伝わり方を添える.
                : turn == null && _interactive
                ? Center(
                    child: Row(
                      key: const Key('public-demo-interview-format-note'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          PublicDemoInterviewFormatBadge.iconOf(plan.format),
                          size: 18,
                          color: PublicDemoInterviewFormatBadge.colorOf(
                            plan.format,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            plan.format.attendNote,
                            maxLines: 2,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black54,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 10),
          _Speaker(
            key: const Key('public-demo-interview-answerer'),
            personId: widget.engineerId,
            name: plan.engineerName,
            // 本人の顔は、担当の反応と同じ向きにする（手応えの増減には運の
            // 分が混じり、減点された答えでも増えることがある）.
            mouth: switch (turn?.mood) {
              null => strong ? PublicDemoMouth.smile : PublicDemoMouth.flat,
              PublicDemoInterviewMood.pleased => PublicDemoMouth.smile,
              PublicDemoInterviewMood.neutral => PublicDemoMouth.flat,
              PublicDemoInterviewMood.doubtful => PublicDemoMouth.frown,
            },
            bubbleColor: Colors.white,
            text: turn?.answer,
            textKey: const Key('public-demo-interview-answer'),
            // 本人の顔の下は、担当の反応（好感触など）とは別の言葉にする:
            // 答える前は自信の有無、答えた後は出来.
            caption:
                '様子：${switch (turn?.mood) {
                  null => strong ? '自信あり' : '不安そう',
                  PublicDemoInterviewMood.pleased => '手応えあり',
                  PublicDemoInterviewMood.neutral => '落ち着いている',
                  PublicDemoInterviewMood.doubtful => '苦しそう',
                }}',
            hint: turn == null && _interactive ? strong : null,
            // 本人重視型の相手は補足を嫌がる。助言は相手のタイプと食い違わせない.
            supportHint:
                plan.interviewerType != PublicDemoInterviewerType.handsOn,
            rightSide: true,
          ),
          const Spacer(flex: 2),
          if (_phase == _Phase.asking && _interactive)
            for (final move in PublicDemoInterviewMove.values) ...[
              _MoveButton(move: move, onTap: () => _choose(move)),
              const SizedBox(height: 8),
            ]
          else
            _BigButton(
              key: const Key('public-demo-interview-next'),
              label: _phase == _Phase.asking
                  ? '答えを聞く'
                  : _index + 1 < plan.questions.length
                  ? '次の質問へ'
                  : '結果を見る',
              color: const Color(0xFFFF8F00),
              onTap: _advance,
            ),
        ],
      ),
    );
  }

  /// ゲージの下の1行: 答える前は合格の条件、答えた後は上げ下げとその理由.
  static String _gaugeNote(PublicDemoInterviewTurn? turn) {
    if (turn == null) {
      return '受け答え（始まり${PublicDemoInterviewPlan.startGauge}）に、'
          '3問の後で案件と経験・運を足した'
          '「手応え」が${PublicDemoInterviewPlan.passLine}以上で合格';
    }
    final change = _signed(turn.delta);
    if (turn.penaltyNote case final note?) return '減点（$change）：$note';
    if (turn.delta < 0) return '受け答え$change：答えに詰まった';
    if (turn.move == PublicDemoInterviewMove.support && turn.delta > 0) {
      return '受け答え$change：補足が効いた';
    }
    if (turn.delta > 0) return '受け答え$change：よい受け答え';
    return turn.handled ? '受け答え±0：よい受け答え（点はそのまま）' : '受け答え±0：点は変わらない';
  }

  static String _signed(int value) => value < 0 ? '−${-value}' : '+$value';

  /// 上位面談に合格 → 「客先面談の結果を受ける」→ 担当からの連絡.
  Widget _buildPassed() {
    final run = _partnerRun!;
    return PublicDemoClientResultFlow(
      engineerId: widget.engineerId,
      engineerName: widget.partner.engineerName,
      interviewerId: widget.partner.interviewerId,
      gauge: run.gauge,
      breakdownLine: _breakdown(run),
      missedLine: run.missedSupport == null
          ? null
          : '同席していれば補足できた場面：「${run.missedSupport!.text}」',
      rateLowered: run.rateLowered,
      reasonLines: [for (final f in run.reasonFactors) f.text],
      clientOutlook: widget.clientOutlook,
      onReceive: widget.onReceiveClientResult,
      onDone: (outcome) => Navigator.of(context).pop(outcome),
      onReview: () => _openReview(run),
    );
  }

  /// 「始まり50・受け答え−3・案件と経験＋18・運−5」. 足すと手応えになる.
  static String _breakdown(PublicDemoInterviewRun run) => [
    '始まり${PublicDemoInterviewPlan.startGauge}',
    '受け答え${_signed(run.answerGauge - PublicDemoInterviewPlan.startGauge)}',
    if (run.plan.probed)
      '盛った経歴の影響${_signed(run.outlookDelta)}'
    else ...[
      '案件と経験${_signed(run.fitDelta)}',
      '運${_signed(run.luckDelta)}',
    ],
  ].join('・');

  /// 面談の振り返り（2026-12-30）。客先の結果を受けたあとは客先の分も出す.
  void _openReview(PublicDemoInterviewRun run) {
    final client = widget.clientRun?.call();
    final note = widget.payNote;
    showPublicDemoInterviewReview(
      context,
      decisiveWorkLine: widget.decisiveWorkLine,
      sections: [
        PublicDemoInterviewReviewSection.of(run, padded: widget.padded),
        if (client != null)
          PublicDemoInterviewReviewSection.of(
            client,
            padded: widget.padded,
            partnerGauge: run.gauge,
          ),
      ],
      payNote: note == null || !run.rateLowered
          ? note
          : note.withRate(
              note.monthlyRate - PublicDemoSkillSheetPadding.rateBump,
            ),
    );
  }

  Widget _buildResult() {
    final outcome = _outcome;
    final partnerRun = _partnerRun ?? widget.partner.play(_partnerMoves);
    final success = outcome?.success ?? (partnerRun.passed ?? false);
    final missed = partnerRun.missedSupport;
    final color = success
        ? PublicDemoInterviewGameView.passColor
        : PublicDemoFrameColors.danger;
    return Padding(
      key: const Key('public-demo-interview-result'),
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          PublicDemoInterviewReviewBeside(
            face: PublicDemoFace(
              personId: widget.engineerId,
              size: 100,
              mouth: success ? PublicDemoMouth.smile : PublicDemoMouth.frown,
              showMoodBand: true,
            ),
            onReview: () => _openReview(partnerRun),
          ),
          const SizedBox(height: 12),
          Text(
            success ? '合格！' : '不合格',
            key: const Key('public-demo-interview-verdict'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          if (outcome != null) ...[
            const SizedBox(height: 6),
            Text(
              outcome.title,
              key: const Key('public-demo-outcome-title'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              outcome.line,
              key: const Key('public-demo-outcome-line'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Colors.black87),
            ),
          ],
          if (success && partnerRun.rateLowered) ...[
            const SizedBox(height: 10),
            const _NoteLine(
              key: Key('public-demo-interview-rate-lowered'),
              icon: Icons.trending_down,
              color: PublicDemoInterviewGameView.belowColor,
              text: PublicDemoSkillSheetPadding.loweredRateNotice,
            ),
          ],
          if (missed != null) ...[
            const SizedBox(height: 10),
            _NoteLine(
              key: const Key('public-demo-interview-missed'),
              icon: Icons.record_voice_over,
              color: const Color(0xFF1565C0),
              text: '同席していれば補足できた場面：「${missed.text}」',
            ),
          ],
          // 合否の理由（2026-12-21）: 手応えの内訳と、効いたこと.
          const SizedBox(height: 6),
          if (!success)
            const Text(
              '不合格の理由',
              key: Key('public-demo-interview-fail-heading'),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
            ),
          _NoteLine(
            key: const Key('public-demo-interview-reason'),
            icon: Icons.fact_check,
            color: Colors.black87,
            text:
                '${_breakdown(partnerRun)}＝手応え${partnerRun.gauge}'
                '（合格ライン${PublicDemoInterviewPlan.passLine}に'
                '${partnerRun.gauge >= PublicDemoInterviewPlan.passLine ? '届いた' : '届かず'}）。'
                '${partnerRun.plan.advice.contextLine}',
          ),
          // 見送りの1行（outcome.line）が同じ理由を言っていれば、繰り返さない.
          for (final (i, f)
              in partnerRun.reasonFactors
                  .where((f) => !(outcome?.line ?? '').contains(f.text))
                  .take(success ? 1 : 2)
                  .indexed) ...[
            const SizedBox(height: 6),
            _NoteLine(
              key: Key(
                'public-demo-interview-advice-reason${i == 0 ? '' : '-$i'}',
              ),
              icon: f.good ? Icons.thumb_up : Icons.thumb_down,
              color: f.good
                  ? PublicDemoInterviewGameView.passColor
                  : PublicDemoInterviewGameView.belowColor,
              text: f.text,
            ),
          ],
          const Spacer(),
          _BigButton(
            key: const Key('public-demo-interview-close'),
            label: '閉じる',
            color: const Color(0xFFFF8F00),
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.withPresident,
    required this.format,
    required this.index,
    required this.total,
  });

  final String title;
  final bool withPresident;

  /// 面談形式（オンライン／対面）. 案件の勤務形態で決まる.
  final PublicDemoInterviewFormat format;
  final int index;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  key: const Key('public-demo-interview-title'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Text(
                '質問 ${index + 1}/$total',
                key: const Key('public-demo-interview-progress'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.black54,
                ),
              ),
            ),
            for (var i = 0; i < total; i++)
              Container(
                width: 14,
                height: 14,
                margin: const EdgeInsets.only(left: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= index
                      ? const Color(0xFFFF8F00)
                      : const Color(0xFFFFE0B2),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        // 面談形式（2026-12-17）: 案件の勤務形態で、オンラインか対面か.
        Row(
          children: [
            PublicDemoInterviewFormatBadge(
              key: const Key('public-demo-interview-format'),
              format: format,
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: withPresident
                    ? const Color(0xFFFFE0B2)
                    : const Color(0xFFE0E0E0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                withPresident ? '同席中' : '本人だけ',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 手応えゲージ（合否ラインで色が変わる）.
/// 結果連絡の画面（public_demo_client_result_view.dart）でも使う.
class PublicDemoInterviewGauge extends StatelessWidget {
  const PublicDemoInterviewGauge({
    super.key,
    required this.value,
    this.provisional = false,
  });

  final int value;

  /// 面談の途中の「受け答え」の点（合否を決める手応えではない）. 合否の色を
  /// 付けず、名前も変える.
  final bool provisional;

  @override
  Widget build(BuildContext context) {
    const line = PublicDemoInterviewPlan.passLine;
    final above = value >= line;
    final color = provisional
        ? const Color(0xFF1565C0)
        : above
        ? PublicDemoInterviewGameView.passColor
        : PublicDemoInterviewGameView.belowColor;
    final name = provisional ? '受け答え' : '手応え';
    return Semantics(
      label: '$name $value（合格ライン $line）',
      child: Row(
        children: [
          Text(
            name,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 26,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEEEEE),
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      AnimatedContainer(
                        key: const Key('public-demo-interview-gauge'),
                        duration: const Duration(milliseconds: 400),
                        width: width * value.clamp(0, 100) / 100,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      // 途中の点に合格ラインは引かない（合否はこの点では決まらない）.
                      if (!provisional)
                        Positioned(
                          left: width * line / 100 - 1.5,
                          top: -4,
                          bottom: -4,
                          child: Container(
                            key: const Key('public-demo-interview-pass-line'),
                            width: 3,
                            color: Colors.black87,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          // 「100」が44幅で「10」「0」に折り返して見切れた（Owner実プレイ指摘
          // 2026-12-19）。3桁が1行で収まる幅にし、端末の文字拡大で足りない
          // ときも折り返さず縮めて1行に収める.
          SizedBox(
            width: 60,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '$value',
                key: const Key('public-demo-interview-gauge-value'),
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 大きな顔と吹き出し（質問する人・答える人）.
class _Speaker extends StatefulWidget {
  const _Speaker({
    super.key,
    required this.personId,
    required this.name,
    required this.mouth,
    required this.bubbleColor,
    required this.text,
    required this.textKey,
    this.reply,
    this.replyKey,
    this.hint,
    this.supportHint = true,
    this.rightSide = false,
    this.caption,
  });

  /// 顔の下の言葉（null なら口の形から「反応：…」）.
  final String? caption;

  /// 「詰まりそう」の説明に「同席すると補足できる」を添えるか（補足を嫌がる
  /// 相手では添えない）.
  final bool supportHint;

  final String personId;
  final String name;
  final PublicDemoMouth mouth;
  final Color bubbleColor;
  final String? text;
  final Key textKey;
  final String? reply;
  final Key? replyKey;

  /// 答える前の顔つき（true＝自信あり、false＝詰まりそう）.
  final bool? hint;
  final bool rightSide;

  @override
  State<_Speaker> createState() => _SpeakerState();
}

class _SpeakerState extends State<_Speaker> {
  bool _hintOpen = false;

  String get _moodWord => switch (widget.mouth) {
    PublicDemoMouth.smile => '好感触',
    PublicDemoMouth.flat => 'ふつう',
    PublicDemoMouth.frown => 'いまいち',
  };

  @override
  Widget build(BuildContext context) {
    final personId = widget.personId;
    final name = widget.name;
    final mouth = widget.mouth;
    final text = widget.text;
    final textKey = widget.textKey;
    final reply = widget.reply;
    final replyKey = widget.replyKey;
    final hint = widget.hint;
    final rightSide = widget.rightSide;
    final bubbleColor = widget.bubbleColor;
    final face = Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            PublicDemoFace(
              personId: personId,
              size: 100,
              mouth: mouth,
              showMoodBand: true,
            ),
            if (hint case final confident?)
              Positioned(
                right: -6,
                top: -4,
                child: GestureDetector(
                  key: const Key('public-demo-interview-hint-tap'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _hintOpen = !_hintOpen),
                  child: Container(
                    key: const Key('public-demo-interview-hint'),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: confident
                            ? PublicDemoInterviewGameView.passColor
                            : PublicDemoInterviewGameView.belowColor,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      confident ? Icons.thumb_up : Icons.help,
                      size: 20,
                      color: confident
                          ? PublicDemoInterviewGameView.passColor
                          : PublicDemoInterviewGameView.belowColor,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        SizedBox(
          width: 104,
          child: PublicDemoPersonName(
            name.isEmpty ? '担当者' : name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ),
        // 顔の下の色帯が何かを言葉で添える（緑＝よい／黄＝ふつう・不安／赤＝悪い）.
        // 顔の絵は1枚なので、絵の「表情」とは言わない.
        Text(
          widget.caption ?? '反応：$_moodWord',
          key: const Key('public-demo-interview-mood-caption'),
          style: const TextStyle(fontSize: 11, color: Colors.black45),
        ),
        if (hint != null && _hintOpen)
          SizedBox(
            width: 104,
            child: Text(
              hint
                  ? '親指＝この質問は答えられそう'
                  : widget.supportHint
                  ? '？＝この質問は詰まりそう（同席すると補足できる）'
                  : '？＝この質問は詰まりそう',
              key: const Key('public-demo-interview-hint-note'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10.5, color: Colors.black54),
            ),
          ),
      ],
    );
    final bubbles = Expanded(
      child: Column(
        crossAxisAlignment: rightSide
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          _Bubble(
            color: bubbleColor,
            child: Text(
              text ?? '…',
              key: textKey,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                height: 1.3,
              ),
            ),
          ),
          if (reply case final line?) ...[
            const SizedBox(height: 4),
            _Bubble(
              color: const Color(0xFFFFF3E0),
              child: Text(
                line,
                key: replyKey,
                style: const TextStyle(fontSize: 14, height: 1.3),
              ),
            ),
          ],
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rightSide
          ? [bubbles, const SizedBox(width: 8), face]
          : [face, const SizedBox(width: 8), bubbles],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.black12),
    ),
    child: child,
  );
}

/// 社長（営業）のひとこと.
class _PresidentLine extends StatelessWidget {
  const _PresidentLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    key: const Key('public-demo-interview-president'),
    children: [
      const PublicDemoFace(personId: 'president', size: 40),
      const SizedBox(width: 6),
      Expanded(
        child: _Bubble(
          color: const Color(0xFFFFE0B2),
          child: Text(
            '社長：$text',
            style: const TextStyle(fontSize: 13, height: 1.3),
          ),
        ),
      ),
    ],
  );
}

class _MoveButton extends StatelessWidget {
  const _MoveButton({required this.move, required this.onTap});

  final PublicDemoInterviewMove move;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (move) {
      PublicDemoInterviewMove.support => (
        Icons.campaign,
        const Color(0xFF1565C0),
      ),
      PublicDemoInterviewMove.adjust => (Icons.tune, const Color(0xFF6A1B9A)),
      PublicDemoInterviewMove.leave => (
        Icons.front_hand,
        const Color(0xFF2E7D32),
      ),
    };
    return _BigButton(
      key: Key('public-demo-interview-move-${move.name}'),
      label: move.label,
      hint: move.hint,
      icon: icon,
      color: color,
      onTap: onTap,
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
    this.icon,
    this.hint,
  });

  final String label;
  final String? hint;
  final Color color;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 54,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon case final icon?) ...[
            Icon(icon, size: 24),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: hint == null ? 18 : 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (hint case final hint?)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      hint,
                      maxLines: 1,
                      style: const TextStyle(fontSize: 11, height: 1.15),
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

class _NoteLine extends StatelessWidget {
  const _NoteLine({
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
