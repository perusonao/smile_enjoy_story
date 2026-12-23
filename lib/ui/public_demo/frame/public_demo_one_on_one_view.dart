import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_one_on_one_game.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_toast.dart';

/// 1on1ミニゲームの画面（Owner決定 2026-12-19）.
///
/// 採用面談・案件面談と同じ型。社員の顔と一言を見て、聞き方を3択（仕事の
/// 様子／困りごと／将来の希望）で選ぶ。3問で終わり。選ぶたびに本音ゲージ
/// と表情・一言が変わり、ゲージが高いほど本音（パラメータ・不満・希望）が
/// 分かって月末の満足度が上がる。外すと分からないまま、聞きすぎると負担で
/// 満足度が少し下がる。
///
/// 答えるたびに結果をセーブへ渡す（[commit]）ので、途中で閉じても今月中は
/// 続きから再開できる（行動を使うのは最初の1問だけ）.
Future<void> showPublicDemoOneOnOne(
  BuildContext context, {
  required String engineerId,
  required PublicDemoAggregate Function() currentGame,
  required void Function(PublicDemoAggregate) commit,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black54,
  pageBuilder: (dialogContext, _, _) => PublicDemoOneOnOneView(
    engineerId: engineerId,
    game: currentGame(),
    commit: commit,
  ),
);

class PublicDemoOneOnOneView extends StatefulWidget {
  const PublicDemoOneOnOneView({
    super.key,
    required this.engineerId,
    required this.game,
    required this.commit,
  });

  final String engineerId;
  final PublicDemoAggregate game;
  final void Function(PublicDemoAggregate) commit;

  static const Color goodColor = Color(0xFF2E7D32);
  static const Color midColor = Color(0xFFF9A825);
  static const Color badColor = Color(0xFFD32F2F);
  static const Color accent = Color(0xFFFF8F00);

  @override
  State<PublicDemoOneOnOneView> createState() => _PublicDemoOneOnOneViewState();
}

enum _Stage { question, reaction, summary }

class _PublicDemoOneOnOneViewState extends State<PublicDemoOneOnOneView> {
  late PublicDemoAggregate _game;
  late _Stage _stage;

  String get _id => widget.engineerId;

  PublicDemoOneOnOneSubject get _subject => _game.oneOnOneSubjectFor(_id)!;

  PublicDemoOneOnOneRun get _run => _game.oneOnOneRunFor(_id)!;

  @override
  void initState() {
    super.initState();
    _game = widget.game;
    _stage = _game.oneOnOneComplete(_id) ? _Stage.summary : _Stage.question;
  }

  void _choose(int choice) {
    final next = _game.answerOneOnOneQuestion(_id, choice);
    if (identical(next, _game)) {
      ScaffoldMessenger.of(context).showSnackBar(
        publicDemoSnackBar(content: Text('いまは1on1できません（行動が足りません）')),
      );
      return;
    }
    setState(() {
      _game = next;
      _stage = _Stage.reaction;
    });
    widget.commit(next);
  }

  void _endEarly() {
    final next = _game.endOneOnOneEarly(_id);
    if (identical(next, _game)) return;
    setState(() {
      _game = next;
      _stage = _Stage.summary;
    });
    widget.commit(next);
  }

  PublicDemoMouth _mouthOf(PublicDemoOneOnOneMood mood) => switch (mood) {
    PublicDemoOneOnOneMood.smile => PublicDemoMouth.smile,
    PublicDemoOneOnOneMood.upset => PublicDemoMouth.frown,
    _ => PublicDemoMouth.flat,
  };

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    key: const Key('public-demo-oneonone-view'),
    backgroundColor: const Color(0xFFFFF8EE),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_subject.name}さんと1on1',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (_stage != _Stage.summary)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        '${(_stage == _Stage.question ? _run.turns.length + 1 : _run.turns.length).clamp(1, 3)}/3問目',
                        key: const Key('public-demo-oneonone-progress'),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                  TextButton(
                    key: const Key('public-demo-oneonone-close-top'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(_stage == _Stage.summary ? '閉じる' : '中断'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: switch (_stage) {
                _Stage.question => _buildQuestion(),
                _Stage.reaction => _buildReaction(),
                _Stage.summary => _buildSummary(),
              },
            ),
          ],
        ),
      ),
    ),
  );

  Widget _situationStrip() => Container(
    key: const Key('public-demo-oneonone-situation'),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.black12),
    ),
    child: Row(
      children: [
        const Icon(Icons.badge_outlined, size: 18, color: Colors.black54),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${_subject.situation.label}・満足度${_subject.satisfaction}/100',
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
      ],
    ),
  );

  Widget _gauge({required int value, required int from, int? delta}) {
    final color = value >= PublicDemoOneOnOneGame.gainTiers.first.gauge
        ? PublicDemoOneOnOneView.goodColor
        : value >= PublicDemoOneOnOneGame.gainTiers[2].gauge
        ? PublicDemoOneOnOneView.midColor
        : PublicDemoOneOnOneView.badColor;
    return Container(
      key: const Key('public-demo-oneonone-gauge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Row(
        children: [
          const Text(
            '本音',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: from / 100, end: value / 100),
              duration: const Duration(milliseconds: 450),
              builder: (context, t, _) => ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: t,
                  minHeight: 14,
                  color: color,
                  backgroundColor: Colors.black12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$value',
            key: const Key('public-demo-oneonone-gauge-value'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          if (delta != null && delta != 0)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                delta > 0 ? '+$delta' : '$delta',
                key: const Key('public-demo-oneonone-gauge-delta'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: delta > 0
                      ? PublicDemoOneOnOneView.goodColor
                      : PublicDemoOneOnOneView.badColor,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _bubble({required Color color, required Widget child}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.black12),
    ),
    child: child,
  );

  Widget _moodChip(PublicDemoOneOnOneMood mood) {
    final (icon, color) = switch (mood) {
      PublicDemoOneOnOneMood.smile => (
        Icons.sentiment_very_satisfied,
        PublicDemoOneOnOneView.goodColor,
      ),
      PublicDemoOneOnOneMood.calm => (Icons.sentiment_neutral, Colors.black54),
      PublicDemoOneOnOneMood.puzzled => (
        Icons.help_outline,
        const Color(0xFFEF6C00),
      ),
      PublicDemoOneOnOneMood.upset => (
        Icons.sentiment_very_dissatisfied,
        PublicDemoOneOnOneView.badColor,
      ),
    };
    return SizedBox(
      width: 100,
      child: Row(
        key: const Key('public-demo-oneonone-mood'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              mood.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _employeePanel({
    required PublicDemoOneOnOneMood mood,
    required String reply,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Column(
        children: [
          PublicDemoFace(
            key: const Key('public-demo-oneonone-face'),
            personId: _id,
            size: 92,
            mouth: _mouthOf(mood),
            showMoodBand: true,
          ),
          const SizedBox(height: 2),
          _moodChip(mood),
        ],
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _bubble(
          color: Colors.white,
          child: Text(
            reply,
            key: const Key('public-demo-oneonone-reply'),
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
              height: 1.35,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _bigButton({
    required Key key,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) => SizedBox(
    height: 52,
    child: FilledButton(
      key: key,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      onPressed: onTap,
      child: Text(
        label,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
      ),
    ),
  );

  // -------------------------------------------------------------------------
  // 質問
  // -------------------------------------------------------------------------

  Widget _buildQuestion() {
    final run = _run;
    final index = run.turns.length;
    final approaches = PublicDemoOneOnOneGame.approachesAt(index);
    final last = run.turns.isEmpty ? null : run.turns.last;
    return Column(
      key: ValueKey('public-demo-oneonone-question-$index'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _situationStrip(),
        const SizedBox(height: 8),
        _gauge(value: run.gauge, from: last?.gaugeBefore ?? run.gauge),
        const SizedBox(height: 8),
        _employeePanel(
          mood: run.mood,
          reply: last?.reply ?? _subject.openingLine,
        ),
        const Spacer(),
        _guideNote(index),
        const SizedBox(height: 6),
        const Text(
          'どう聞く？',
          key: Key('public-demo-oneonone-heading'),
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < approaches.length; i++) ...[
          _approachButton(i, approaches[i]),
          const SizedBox(height: 6),
        ],
        if (run.turns.isNotEmpty)
          TextButton(
            key: const Key('public-demo-oneonone-end-early'),
            onPressed: _endEarly,
            child: Text('ここで終える（${run.turns.length}問まで・ゲージ${run.gauge}）'),
          ),
      ],
    );
  }

  /// 何問・どの話題で終えればよいかの目安（常に有利な聞き方はない）.
  Widget _guideNote(int index) {
    final tiers = PublicDemoOneOnOneGame.gainTiers;
    return Container(
      key: const Key('public-demo-oneonone-guide'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        index == 0
            ? '話題は「仕事の様子・困りごと・将来の希望」の3つ。最大3問で、同じ話題の聞き直しは負担になります。'
                  '相手の様子に合う話題だと本音ゲージが上がり、${tiers.first.gauge}以上で満足度は満額、'
                  '${tiers.last.gauge}未満だと上がりません。途中で終えても構いません。'
            : 'ゲージ${tiers.first.gauge}以上で満足度は満額、${tiers.last.gauge}未満は上がりません。'
                  '本音が十分に聞けたら、ここで終えても大丈夫です。',
        style: const TextStyle(fontSize: 11.5, height: 1.3),
      ),
    );
  }

  Widget _approachButton(int i, PublicDemoOneOnOneApproach approach) =>
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: Key('public-demo-oneonone-approach-$i'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => _choose(i),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: PublicDemoOneOnOneView.accent,
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '【${approach.topic.label}】${approach.label}',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  approach.question,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black54,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _buildReaction() {
    final run = _run;
    final turn = run.turns.last;
    final facts = run.factsFor(turn.topic);
    final good = facts.isNotEmpty;
    final color = good
        ? PublicDemoOneOnOneView.goodColor
        : PublicDemoOneOnOneView.badColor;
    return Column(
      key: const Key('public-demo-oneonone-reaction'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _situationStrip(),
        const SizedBox(height: 8),
        _gauge(
          value: turn.gaugeAfter,
          from: turn.gaugeBefore,
          delta: turn.delta,
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: _bubble(
              color: const Color(0xFFE3F2FD),
              child: Text(
                turn.approach.question,
                key: const Key('public-demo-oneonone-asked'),
                style: const TextStyle(fontSize: 13.5, height: 1.35),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _employeePanel(mood: turn.mood, reply: turn.reply),
        const SizedBox(height: 10),
        Container(
          key: const Key('public-demo-oneonone-learned'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                !good
                    ? '本音は聞き出せなかった'
                    : turn.clarity == PublicDemoOneOnOneClarity.clear
                    ? '本音を聞けた'
                    : '少しだけ分かった',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              for (final fact in facts)
                Text('・$fact', style: const TextStyle(fontSize: 13.5)),
              if (!good)
                const Text(
                  '聞き方が合わず、この話題は分からないまま',
                  style: TextStyle(fontSize: 12.5, color: Colors.black54),
                ),
              if (turn.repeat)
                const Text(
                  '同じ話題を聞き直して、負担をかけたかもしれない',
                  key: Key('public-demo-oneonone-repeat-note'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: PublicDemoOneOnOneView.badColor,
                  ),
                )
              else if (turn.fit <= -1)
                const Text(
                  '相手に少し負担をかけたかもしれない',
                  key: Key('public-demo-oneonone-strain-note'),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: PublicDemoOneOnOneView.badColor,
                  ),
                ),
            ],
          ),
        ),
        const Spacer(),
        _bigButton(
          key: const Key('public-demo-oneonone-next'),
          label: run.complete ? '1on1を終える' : '次の質問へ',
          color: PublicDemoOneOnOneView.accent,
          onTap: () => setState(
            () => _stage = run.complete ? _Stage.summary : _Stage.question,
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // まとめ
  // -------------------------------------------------------------------------

  Widget _buildSummary() {
    final run = _run;
    final facts = run.revealedFacts();
    final delta = run.satisfactionDelta;
    final good = delta > 0;
    return Column(
      key: const Key('public-demo-oneonone-summary'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        _gauge(value: run.gauge, from: run.gauge),
        const SizedBox(height: 10),
        _employeePanel(
          mood: run.mood,
          reply: run.turns.isEmpty
              ? _subject.openingLine
              : run.turns.last.reply,
        ),
        const SizedBox(height: 12),
        const Text(
          '1on1でわかったこと',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        if (facts.isEmpty)
          const Text(
            '本音はほとんど聞き出せなかった',
            key: Key('public-demo-oneonone-no-facts'),
            style: TextStyle(fontSize: 13.5, color: Colors.black54),
          )
        else
          Wrap(
            key: const Key('public-demo-oneonone-facts'),
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final fact in facts)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: PublicDemoFrameColors.band,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(fact, style: const TextStyle(fontSize: 12.5)),
                ),
            ],
          ),
        if (run.unknownNote case final note?) ...[
          const SizedBox(height: 8),
          Text(
            note,
            key: const Key('public-demo-oneonone-unknown'),
            style: const TextStyle(fontSize: 12.5, color: Colors.black54),
          ),
        ],
        const SizedBox(height: 12),
        Container(
          key: const Key('public-demo-oneonone-delta'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color:
                (good
                        ? PublicDemoOneOnOneView.goodColor
                        : PublicDemoOneOnOneView.badColor)
                    .withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            run.burdened
                ? '聞かれすぎて負担になった。月末の満足度 ${delta >= 0 ? '+$delta' : '$delta'}'
                : delta > 0
                ? '話を聞いてもらえた。月末の満足度 +$delta'
                : '本音までは届かなかった。月末の満足度 ±0',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: good
                  ? PublicDemoOneOnOneView.goodColor
                  : PublicDemoOneOnOneView.badColor,
            ),
          ),
        ),
        const Spacer(),
        _bigButton(
          key: const Key('public-demo-oneonone-close'),
          label: '閉じる',
          color: PublicDemoOneOnOneView.accent,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
