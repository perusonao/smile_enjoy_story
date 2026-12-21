import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_fiscal_close_id.dart';
import '../../../game/public_demo/public_demo_hiring_interview.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_sales_rep.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_office_decisions.dart';

/// 採用面談ミニゲームの画面（Owner決定 2026-12-18）.
///
/// 履歴書を見て面接（行動1）を始めると、応募者の顔と質問が出る。3問それぞれ
/// 聞き方を選ぶたびに、手応えゲージと応募者の表情・一言が変わる。最後に
/// 採用の提示へ進み、提示額ごとに成功率（高／中／低）とその理由が出る。
/// 聞き方を間違えると本音を聞けず、情報が少ないまま提示になる。
///
/// 答えるたびに結果をセーブへ渡す（[commit]）ので、途中で閉じても続きから
/// 再開できる（行動を使うのは最初の1問だけ）.
Future<void> showPublicDemoHiringInterview(
  BuildContext context, {
  required String applicantId,
  required PublicDemoAggregate Function() currentGame,
  required void Function(PublicDemoAggregate) commit,
  Future<PublicDemoAggregate?> Function(BuildContext)? onMoveOffice,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black54,
  pageBuilder: (dialogContext, _, _) => PublicDemoHiringInterviewView(
    applicantId: applicantId,
    game: currentGame(),
    commit: commit,
    onMoveOffice: onMoveOffice,
  ),
);

class PublicDemoHiringInterviewView extends StatefulWidget {
  const PublicDemoHiringInterviewView({
    super.key,
    required this.applicantId,
    required this.game,
    required this.commit,
    this.onMoveOffice,
  });

  final String applicantId;
  final PublicDemoAggregate game;
  final void Function(PublicDemoAggregate) commit;
  final Future<PublicDemoAggregate?> Function(BuildContext)? onMoveOffice;

  static const Color goodColor = Color(0xFF2E7D32);
  static const Color midColor = Color(0xFFF9A825);
  static const Color badColor = Color(0xFFD32F2F);

  static Color bandColor(PublicDemoHiringBand band) => switch (band) {
    PublicDemoHiringBand.high => goodColor,
    PublicDemoHiringBand.medium => const Color(0xFFEF6C00),
    PublicDemoHiringBand.low => badColor,
  };

  @override
  State<PublicDemoHiringInterviewView> createState() =>
      _PublicDemoHiringInterviewViewState();
}

enum _Stage { question, reaction, summary, offer, result }

class _PublicDemoHiringInterviewViewState
    extends State<PublicDemoHiringInterviewView> {
  late PublicDemoAggregate _game;
  late _Stage _stage;
  int _selectedOffer = 1;
  bool? _resultGood;
  String _resultTitle = '';
  String _resultLine = '';

  String get _id => widget.applicantId;

  /// 面接している人（営業の応募者は、採否を決めると記録から消える。結果の
  /// 画面でも名前と職種が要るので、決める前の分を覚えておく）.
  late PublicDemoHiringSubject _lastSubject;

  PublicDemoHiringSubject get _subject {
    final live = _game.hiringSubjectFor(_id);
    if (live != null) _lastSubject = live;
    return _lastSubject;
  }

  PublicDemoHiringRun get _run =>
      _game.hiringRunFor(_id) ??
      PublicDemoHiringInterview.play(_subject, const []);

  bool get _sales => _subject.kind == PublicDemoHiringKind.sales;

  @override
  void initState() {
    super.initState();
    _game = widget.game;
    _lastSubject = _game.hiringSubjectFor(_id)!;
    _stage = _game.hiringInterviewComplete(_id)
        ? _Stage.summary
        : _Stage.question;
    if (_stage == _Stage.summary && _game.hiringOfferViews(_id).isNotEmpty) {
      _selectedOffer = 1.clamp(0, _game.hiringOfferViews(_id).length - 1);
    }
  }

  void _apply(PublicDemoAggregate next) {
    setState(() => _game = next);
    widget.commit(next);
  }

  void _choose(int choice) {
    final next = _game.answerHiringQuestion(_id, choice);
    if (identical(next, _game)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('いまは面接できません（行動が足りません）')));
      return;
    }
    _apply(next);
    setState(() => _stage = _Stage.reaction);
  }

  void _afterReaction() {
    setState(() => _stage = _run.complete ? _Stage.summary : _Stage.question);
  }

  String? get _offerBlocker {
    if (_game.state.isFinanciallyRestricted) {
      return '現金が足りないため、いまは採用の提示ができません';
    }
    if (_game.officeIsFull) {
      return PublicDemoOfficeDecisions.fullWarning(_game);
    }
    return null;
  }

  Future<void> _moveOffice() async {
    final move = widget.onMoveOffice;
    if (move == null) return;
    final next = await move(context);
    if (!mounted || next == null || identical(next, _game)) return;
    _apply(next);
  }

  void _submitOffer() {
    if (_offerBlocker != null) return;
    if (_sales) {
      final applicant = _game.management.salesApplicant!;
      final next = _game.offerSalesApplicant();
      if (identical(next, _game)) return;
      final hired =
          next.management.salesStaffCount > _game.management.salesStaffCount;
      final gain = PublicDemoSalesRep.capacityGainFor(
        _game.state,
        applicant.abilities,
      );
      _apply(next);
      setState(() {
        _stage = _Stage.result;
        _resultGood = hired;
        _resultTitle = hired ? '採用決定' : '入社を断られた';
        _resultLine = hired
            ? '${applicant.name}が来月入社します（毎月の行動回数+$gain）'
            : '${applicant.name}は他の会社に決めた';
      });
      return;
    }
    final views = _game.hiringOfferViews(_id);
    if (_selectedOffer >= views.length) return;
    final view = views[_selectedOffer];
    final offer = _game.hiringOfferFor(_id, view.amountDelta);
    if (offer == null) return;
    final next = _game.acceptOffer(
      applicantId: _id,
      offer: offer,
      fiscalCloseId: PublicDemoFiscalCloseId.forMonth(_game.state.month),
    );
    if (identical(next, _game)) return;
    final applicant = next.workflow.applicants.firstWhere((a) => a.id == _id);
    final hired = applicant.stage == PublicDemoApplicantStage.offerAccepted;
    _apply(next);
    setState(() {
      _stage = _Stage.result;
      _resultGood = hired;
      _resultTitle = hired ? '採用決定' : '入社を断られた';
      _resultLine = hired
          ? '来月入社します（月給${view.monthlySalary ~/ 10000}万円）'
          : '${applicant.name}さんは、この条件では入社しなかった';
    });
  }

  void _decline() {
    final name = _subject.name;
    final next = _sales
        ? _game.declineSalesApplicant()
        : _game.rejectApplicant(_id);
    if (!identical(next, _game)) _apply(next);
    setState(() {
      _stage = _Stage.result;
      _resultGood = null;
      _resultTitle = '見送りました';
      _resultLine = '$nameさんの採用は見送りました。人件費は増えません';
    });
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    key: const Key('public-demo-hiring-view'),
    backgroundColor: const Color(0xFFFFF8EE),
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TopBar(
              title: '${_subject.name}さんの面接',
              trailing: _stage == _Stage.question || _stage == _Stage.reaction
                  ? '${(_stage == _Stage.question ? _run.turns.length + 1 : _run.turns.length).clamp(1, 3)}/3問目'
                  : null,
              closeLabel: _stage == _Stage.result ? '閉じる' : '中断',
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    ),
  );

  Widget _body() => switch (_stage) {
    _Stage.question => _buildQuestion(),
    _Stage.reaction => _buildReaction(),
    _Stage.summary => _buildSummary(),
    _Stage.offer => _buildOffer(),
    _Stage.result => _buildResult(),
  };

  // -------------------------------------------------------------------------
  // 質問
  // -------------------------------------------------------------------------

  Widget _resumeStrip() {
    final subject = _subject;
    final String line;
    if (_sales) {
      line =
          '履歴書：${_game.management.salesApplicant?.background ?? ''}'
          '（月給${subject.fixedMonthlySalary ~/ 10000}万円・固定）';
    } else {
      final resume = _game.resumeFor(_id);
      line = resume == null
          ? ''
          : '履歴書：${resume.careerLine}・${resume.skillLine}・${resume.salaryLine}\n${resume.selfPr}';
    }
    return Container(
      key: const Key('public-demo-hiring-resume'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.description_outlined,
            size: 18,
            color: Colors.black54,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              line,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  PublicDemoMouth _mouthOf(PublicDemoHiringMood mood) => switch (mood) {
    PublicDemoHiringMood.smile => PublicDemoMouth.smile,
    PublicDemoHiringMood.upset => PublicDemoMouth.frown,
    _ => PublicDemoMouth.flat,
  };

  Widget _applicantPanel({
    required PublicDemoHiringMood mood,
    required String? reply,
    String? hint,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Column(
        children: [
          PublicDemoFace(
            key: const Key('public-demo-hiring-face'),
            personId: _subject.personId,
            size: 92,
            mouth: _mouthOf(mood),
            showMoodBand: true,
          ),
          const SizedBox(height: 2),
          _MoodChip(mood: mood),
        ],
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _Bubble(
          color: Colors.white,
          child: Text(
            reply ?? hint ?? '…',
            key: const Key('public-demo-hiring-reply'),
            style: TextStyle(
              fontSize: reply == null ? 14 : 15.5,
              fontWeight: reply == null ? FontWeight.normal : FontWeight.bold,
              color: reply == null ? Colors.black54 : Colors.black87,
              height: 1.35,
            ),
          ),
        ),
      ),
    ],
  );

  Widget _buildQuestion() {
    final run = _run;
    final index = run.turns.length;
    final question = PublicDemoHiringInterview.questions(
      _subject.kind,
    )[index.clamp(0, 2)];
    final last = run.turns.isEmpty ? null : run.turns.last;
    return Column(
      key: ValueKey('public-demo-hiring-question-$index'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _resumeStrip(),
        const SizedBox(height: 8),
        _Gauge(value: run.gauge, from: last?.gaugeBefore ?? run.gauge),
        const SizedBox(height: 8),
        _applicantPanel(
          mood: run.mood,
          reply: last?.reply,
          hint: index == 0 ? '「よろしくお願いします」' : null,
        ),
        const Spacer(),
        Text(
          '${question.topic.headingFor(_subject.kind)}：どう聞く？',
          key: const Key('public-demo-hiring-heading'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < question.approaches.length; i++) ...[
          _ApproachButton(
            key: Key('public-demo-hiring-approach-$i'),
            approach: question.approaches[i],
            onTap: () => _choose(i),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }

  Widget _buildReaction() {
    final run = _run;
    final turn = run.turns.last;
    final facts = run.factsFor(turn.topic);
    final delta = turn.delta;
    return Column(
      key: const Key('public-demo-hiring-reaction'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _resumeStrip(),
        const SizedBox(height: 8),
        _Gauge(value: turn.gaugeAfter, from: turn.gaugeBefore, delta: delta),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: _Bubble(
              color: const Color(0xFFE3F2FD),
              child: Text(
                turn.approach.question,
                key: const Key('public-demo-hiring-asked'),
                style: const TextStyle(fontSize: 13.5, height: 1.35),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _applicantPanel(mood: turn.mood, reply: turn.reply),
        const SizedBox(height: 10),
        Container(
          key: const Key('public-demo-hiring-learned'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color:
                (facts.isEmpty
                        ? PublicDemoHiringInterviewView.badColor
                        : PublicDemoHiringInterviewView.goodColor)
                    .withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                facts.isEmpty
                    ? '本音は聞き出せなかった'
                    : turn.clarity == PublicDemoHiringClarity.clear
                    ? '本音を聞けた'
                    : '少しだけ分かった',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: facts.isEmpty
                      ? PublicDemoHiringInterviewView.badColor
                      : PublicDemoHiringInterviewView.goodColor,
                ),
              ),
              for (final fact in facts)
                Text('・$fact', style: const TextStyle(fontSize: 13.5)),
              if (facts.isEmpty)
                const Text(
                  '聞き方が合わず、この話題は分からないまま',
                  style: TextStyle(fontSize: 12.5, color: Colors.black54),
                ),
            ],
          ),
        ),
        const Spacer(),
        _BigButton(
          key: const Key('public-demo-hiring-next'),
          label: run.complete ? '面接を終える' : '次の質問へ',
          color: const Color(0xFFFF8F00),
          onTap: _afterReaction,
        ),
      ],
    );
  }

  // -------------------------------------------------------------------------
  // まとめ・提示・結果
  // -------------------------------------------------------------------------

  Widget _buildSummary() {
    final run = _run;
    final facts = run.revealedFacts();
    return Column(
      key: const Key('public-demo-hiring-summary'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        _Gauge(value: run.gauge, from: run.gauge),
        const SizedBox(height: 10),
        _applicantPanel(
          mood: run.mood,
          reply: run.turns.isEmpty ? null : run.turns.last.reply,
        ),
        const SizedBox(height: 12),
        const Text(
          '面接でわかったこと',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        if (facts.isEmpty)
          const Text(
            '本音はほとんど聞き出せなかった。情報が少ないまま、提示を決めることになる',
            key: Key('public-demo-hiring-no-facts'),
            style: TextStyle(fontSize: 13.5, color: Colors.black54),
          )
        else
          Wrap(
            key: const Key('public-demo-hiring-facts'),
            spacing: 6,
            runSpacing: 6,
            children: [for (final fact in facts) _FactChip(text: fact)],
          ),
        if (run.unknownNote case final note?) ...[
          const SizedBox(height: 8),
          Text(
            note,
            key: const Key('public-demo-hiring-unknown'),
            style: const TextStyle(fontSize: 12.5, color: Colors.black54),
          ),
        ],
        const Spacer(),
        _BigButton(
          key: const Key('public-demo-hiring-to-offer'),
          label: '採用の提示へ進む',
          color: PublicDemoHiringInterviewView.goodColor,
          onTap: () => setState(() => _stage = _Stage.offer),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('public-demo-hiring-later'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('あとで決める（閉じる）'),
        ),
      ],
    );
  }

  Widget _buildOffer() {
    final run = _run;
    final blocker = _offerBlocker;
    final List<PublicDemoHiringOfferView> views = _sales
        ? [?_game.salesHiringOfferView()]
        : _game.hiringOfferViews(_id);
    final selected = _selectedOffer.clamp(
      0,
      views.isEmpty ? 0 : views.length - 1,
    );
    return Column(
      key: const Key('public-demo-hiring-offer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PublicDemoFace(
              personId: _subject.personId,
              size: 48,
              mouth: _mouthOf(run.mood),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                '採用の提示',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          _sales
              ? '月給は固定。提示すると、入社するか決まります'
              : '提示する月給を選んでください。受けても、低い条件だと満足度は低めから始まります',
          style: const TextStyle(fontSize: 12.5, color: Colors.black54),
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < views.length; i++) ...[
          _OfferCard(
            key: Key('public-demo-hiring-offer-$i'),
            view: views[i],
            sales: _sales,
            selected: i == selected,
            onTap: () => setState(() => _selectedOffer = i),
          ),
          const SizedBox(height: 6),
        ],
        const Spacer(),
        if (blocker != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  blocker,
                  key: const Key('public-demo-hiring-blocker'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: PublicDemoHiringInterviewView.badColor,
                  ),
                ),
                if (_game.officeIsFull &&
                    _game.officeStage.next != null &&
                    widget.onMoveOffice != null) ...[
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 40,
                    child: FilledButton.tonal(
                      key: const Key('public-demo-hiring-move-office'),
                      onPressed: _moveOffice,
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
        _BigButton(
          key: const Key('public-demo-hiring-offer-submit'),
          label: views.isEmpty
              ? '提示できません'
              : '月給${views[selected].monthlySalary ~/ 10000}万円で提示する',
          color: blocker == null
              ? PublicDemoHiringInterviewView.goodColor
              : Colors.grey,
          onTap: blocker == null && views.isNotEmpty ? _submitOffer : null,
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('public-demo-hiring-offer-decline'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: _decline,
                child: const Text('見送る'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                key: const Key('public-demo-hiring-offer-back'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => setState(() => _stage = _Stage.summary),
                child: const Text('戻る'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResult() {
    final good = _resultGood;
    final color = good == null
        ? Colors.black54
        : good
        ? PublicDemoHiringInterviewView.goodColor
        : PublicDemoFrameColors.danger;
    return Column(
      key: const Key('public-demo-hiring-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Center(
          child: PublicDemoFace(
            personId: _subject.personId,
            size: 120,
            mouth: good == true
                ? PublicDemoMouth.smile
                : good == false
                ? PublicDemoMouth.frown
                : PublicDemoMouth.flat,
            showMoodBand: true,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _resultTitle,
          key: const Key('public-demo-hiring-result-title'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _resultLine,
          key: const Key('public-demo-hiring-result-line'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14.5, height: 1.4),
        ),
        const Spacer(flex: 2),
        _BigButton(
          key: const Key('public-demo-hiring-close'),
          label: '閉じる',
          color: const Color(0xFFFF8F00),
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, this.trailing, required this.closeLabel});

  final String title;
  final String? trailing;
  final String closeLabel;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        if (trailing != null)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Text(
              trailing!,
              key: const Key('public-demo-hiring-progress'),
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
          ),
        TextButton(
          key: const Key('public-demo-hiring-close-top'),
          onPressed: () => Navigator.of(context).pop(),
          child: Text(closeLabel),
        ),
      ],
    ),
  );
}

/// 手応えゲージ（数字は大きく1つ）. 入社の見込みが上がる／下がる線を示す.
class _Gauge extends StatelessWidget {
  const _Gauge({required this.value, required this.from, this.delta});

  final int value;
  final int from;
  final int? delta;

  @override
  Widget build(BuildContext context) {
    final color = value >= PublicDemoHiringInterview.goodGauge
        ? PublicDemoHiringInterviewView.goodColor
        : value <= PublicDemoHiringInterview.badGauge
        ? PublicDemoHiringInterviewView.badColor
        : PublicDemoHiringInterviewView.midColor;
    return Container(
      key: const Key('public-demo-hiring-gauge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: Row(
        children: [
          const Text(
            '手応え',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: from / 100, end: value / 100),
              duration: const Duration(milliseconds: 450),
              builder: (context, t, _) => Stack(
                alignment: Alignment.centerLeft,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: t,
                      minHeight: 14,
                      color: color,
                      backgroundColor: Colors.black12,
                    ),
                  ),
                  // 入社の見込みが上がる／下がる線.
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: Alignment(
                        PublicDemoHiringInterview.goodGauge / 50 - 1,
                        0,
                      ),
                      widthFactor: 0.004,
                      child: const ColoredBox(color: Colors.black38),
                    ),
                  ),
                  Positioned.fill(
                    child: FractionallySizedBox(
                      alignment: Alignment(
                        PublicDemoHiringInterview.badGauge / 50 - 1,
                        0,
                      ),
                      widthFactor: 0.004,
                      child: const ColoredBox(color: Colors.black38),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$value',
            key: const Key('public-demo-hiring-gauge-value'),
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
                delta! > 0 ? '+$delta' : '$delta',
                key: const Key('public-demo-hiring-gauge-delta'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: delta! > 0
                      ? PublicDemoHiringInterviewView.goodColor
                      : PublicDemoHiringInterviewView.badColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({required this.mood});

  final PublicDemoHiringMood mood;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (mood) {
      PublicDemoHiringMood.smile => (
        Icons.sentiment_very_satisfied,
        PublicDemoHiringInterviewView.goodColor,
      ),
      PublicDemoHiringMood.calm => (Icons.sentiment_neutral, Colors.black54),
      PublicDemoHiringMood.puzzled => (
        Icons.help_outline,
        const Color(0xFFEF6C00),
      ),
      PublicDemoHiringMood.upset => (
        Icons.sentiment_very_dissatisfied,
        PublicDemoHiringInterviewView.badColor,
      ),
    };
    return SizedBox(
      width: 100,
      child: Row(
        key: const Key('public-demo-hiring-mood'),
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

class _ApproachButton extends StatelessWidget {
  const _ApproachButton({
    super.key,
    required this.approach,
    required this.onTap,
  });

  final PublicDemoHiringApproach approach;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFF8F00), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              approach.label,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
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
}

class _FactChip extends StatelessWidget {
  const _FactChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: PublicDemoFrameColors.band,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(text, style: const TextStyle(fontSize: 12.5)),
  );
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({
    super.key,
    required this.view,
    required this.sales,
    required this.selected,
    required this.onTap,
  });

  final PublicDemoHiringOfferView view;
  final bool sales;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = PublicDemoHiringInterviewView.bandColor(view.band);
    final man = view.amountDelta.abs() ~/ 10000;
    final diff = sales
        ? '固定'
        : view.amountDelta < 0
        ? '希望より$man万円低い'
        : view.amountDelta > 0
        ? '希望より$man万円高い'
        : '希望どおり';
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? const Color(0xFFFF8F00) : Colors.black12,
              width: selected ? 2.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    size: 20,
                    color: const Color(0xFFFF8F00),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '月給${view.monthlySalary ~/ 10000}万円（$diff）',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    key: Key('public-demo-hiring-chance-${view.band.name}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '成功率 ${view.band.label}${view.estimated ? '(見立て)' : ''}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              for (final reason in view.reasons.take(selected ? 5 : 2))
                Text(
                  '・$reason',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.black87,
                    height: 1.25,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    super.key,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: FilledButton(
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
}
