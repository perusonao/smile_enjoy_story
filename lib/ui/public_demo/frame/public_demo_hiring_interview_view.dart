import '../../../game/public_demo/public_demo_numbers.dart';
import 'package:flutter/material.dart';

import '../../../game/public_demo/public_demo_aggregate.dart';
import '../../../game/public_demo/public_demo_fiscal_close_id.dart';
import '../../../game/public_demo/public_demo_annual_income.dart';
import '../../../game/public_demo/public_demo_hiring_interview.dart';
import '../../../game/public_demo/public_demo_hiring_offer_outlook.dart';
import '../../../game/public_demo/public_demo_recruitment.dart';
import '../../../game/public_demo/public_demo_sales_rep.dart';
import 'public_demo_slot_sheet.dart';
import 'public_demo_face.dart';
import 'public_demo_frame_display.dart';
import 'public_demo_frame_widgets.dart';
import 'public_demo_office_decisions.dart';
import 'public_demo_toast.dart';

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

  /// スライダーの位置（提示年収の候補の何番目か）. null は希望年収.
  int? _selectedOffer;
  bool? _resultGood;
  String _resultTitle = '';
  String _resultLine = '';

  /// 入社を断られた理由（断られたときだけ）.
  List<String> _declineReasons = const [];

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
      ).showSnackBar(publicDemoSnackBar(content: Text('いまは面接できません（行動が足りません）')));
      return;
    }
    _apply(next);
    setState(() => _stage = _Stage.reaction);
  }

  void _afterReaction() {
    setState(() => _stage = _run.complete ? _Stage.summary : _Stage.question);
  }

  /// スライダーの位置（候補の番号）。選んでいなければ希望年収の位置.
  int _offerIndexOf(List<PublicDemoHiringOfferView> views) {
    final chosen = _selectedOffer;
    if (chosen != null) return chosen.clamp(0, views.length - 1);
    final at = views.indexWhere((v) => v.annualIncome == v.requestedAnnual);
    return at < 0 ? 0 : at;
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
      final views = _game.salesHiringOfferViews();
      final salesView = views.isEmpty ? null : views[_offerIndexOf(views)];
      // 理由は提示の前の盤面から作る（提示すると応募者がいなくなる）.
      final annual = salesView?.annualIncome ?? applicant.requestedAnnual;
      final reasons = PublicDemoHiringInterview.salesDeclineReasons(
        annual: annual,
        requested: applicant.requestedAnnual,
        chance: _game.salesOfferChanceAt(annual),
        run: _game.hiringRunFor(applicant.id),
      );
      final next = _game.offerSalesApplicant(
        annualIncome: salesView?.annualIncome,
      );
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
            ? '${applicant.name}が来月入社します（毎月の行動回数+$gain・'
                  '年収${PublicDemoAnnualIncome.man(salesView?.annualIncome ?? applicant.requestedAnnual)}）'
            : '${applicant.name}は他の会社に決めた';
        _declineReasons = hired ? const [] : reasons;
      });
      return;
    }
    final views = _game.hiringOfferViews(_id);
    if (views.isEmpty) return;
    final view = views[_offerIndexOf(views)];
    final offer = _game.hiringOfferFor(_id, view.annualIncome);
    if (offer == null) return;
    final run = _run;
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
          ? '来月入社します（${PublicDemoAnnualIncome.breakdownLine(annual: view.annualIncome, monthly: view.monthlySalary)}）'
          : '${applicant.name}さんは、この条件では入社しなかった';
      _declineReasons = hired
          ? const []
          : PublicDemoHiringInterview.engineerDeclineReasons(
              run,
              view.annualIncome,
            );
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
      _resultTitle = '見送って面接終了';
      _resultLine = '面接はこれで終了です。$nameさんの採用は見送りました。人件費は増えません';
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
      final sales = _game.management.salesApplicant;
      line =
          '履歴書：${sales == null ? '' : '${sales.ageAt(_game.state.month)}歳・${sales.gender.label}・日本・${sales.background}'}'
          '・前職年収${PublicDemoAnnualIncome.man(_game.management.salesApplicant?.previousAnnual ?? 0)}'
          '・${PublicDemoAnnualIncome.requestedLabel(subject.requestedMonthlySalary)}';
    } else {
      final resume = _game.resumeFor(_id);
      final applicant = _game.workflow.applicants
          .where((a) => a.id == _id)
          .firstOrNull;
      final profile = applicant == null
          ? null
          : _game.profileLineOfApplicant(applicant);
      line = resume == null
          ? ''
          : '履歴書：${profile == null ? '' : '$profile・'}${resume.careerLine}・${resume.skillLine}・${resume.salaryLine}\n希望：${resume.workPreference.label}・${resume.selfPr}';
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
        const _GaugeLegend(),
        const SizedBox(height: 8),
        _applicantPanel(
          mood: run.mood,
          reply: last?.reply,
          hint: index == 0
              ? '「よろしくお願いします」\n（第一印象：${_subject.firstImpression}）'
              : null,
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
        const _GaugeLegend(),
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
        const _GaugeLegend(),
        const SizedBox(height: 10),
        _applicantPanel(
          mood: run.mood,
          reply: run.turns.isEmpty ? null : run.turns.last.reply,
        ),
        const SizedBox(height: 12),
        if (!_sales)
          if (_game.workflow.applicants.where((a) => a.id == _id).firstOrNull
              case final applicant?) ...[
            Text(
              '年齢と経歴の見立て：${_game.ageOfApplicant(applicant)}歳・'
              '${_game.careerReadingOf(applicant)}',
              key: const Key('public-demo-hiring-reading'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
          ],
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
        const SizedBox(height: 6),
        const Text(
          '決めないまま待たせると、1〜2か月で他社に決まります',
          key: Key('public-demo-hiring-hold-note'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: Colors.black54),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('public-demo-hiring-summary-decline'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: _decline,
                // 見送ると面接が終わることを、押す前に示す.
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('見送る（面接終了）'),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                key: const Key('public-demo-hiring-later'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('あとで決める'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOffer() {
    final run = _run;
    final blocker = _offerBlocker;
    final List<PublicDemoHiringOfferView> views = _sales
        ? _game.salesHiringOfferViews()
        : _game.hiringOfferViews(_id);
    final selected = views.isEmpty ? 0 : _offerIndexOf(views);
    final view = views.isEmpty ? null : views[selected];
    final applicant = _sales
        ? null
        : _game.workflow.applicants.where((a) => a.id == _id).firstOrNull;
    final sales = _sales ? _game.management.salesApplicant : null;
    final previous = applicant?.previousAnnual ?? sales?.previousAnnual ?? 0;
    final outlook = view == null
        ? null
        : PublicDemoHiringOfferOutlook.of(
            annual: view.annualIncome,
            requestedAnnual: view.requestedAnnual,
            requestedMonthlySalary: _subject.requestedMonthlySalary,
            rateRange: applicant == null
                ? null
                : _game.preEntryRateRangeFor(applicant.id),
          );
    // 提示ボタンは画面の下に固定し、内容だけをスクロールにする（2026-12-23:
    // 内容が高さを超えると下のボタンが画面の外へ押し出され、タップ・クリック
    // が届かずキーボードでしか押せなかった）。収まるときはスクロールしない.
    return Column(
      key: const Key('public-demo-hiring-offer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (applicant != null && view != null)
                      _slotNote(applicant, view.monthlySalary),
                    ..._offerContent(
                      run: run,
                      views: views,
                      view: view,
                      outlook: outlook,
                      noRateReason: applicant == null
                          ? null
                          : _game.preEntryUnavailableReason(applicant.id),
                      selected: selected,
                      previous: previous,
                    ),
                    if (blocker != null) _offerBlockerNote(blocker),
                  ],
                ),
              ),
            ),
          ),
        ),
        _BigButton(
          key: const Key('public-demo-hiring-offer-submit'),
          label: view == null
              ? '提示できません'
              : '年収${PublicDemoAnnualIncome.man(view.annualIncome)}で提示する',
          color: blocker == null
              ? PublicDemoHiringInterviewView.goodColor
              : Colors.grey,
          onTap: blocker == null && view != null ? _submitOffer : null,
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('public-demo-hiring-offer-decline'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: _decline,
                // 見送ると面接が終わることを、押す前に示す.
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('見送る（面接終了）'),
                ),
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

  /// 提示の内容（顔・題・前職年収・スライダーと見込み・ひよりの止める一言）.
  List<Widget> _offerContent({
    required PublicDemoHiringRun run,
    required List<PublicDemoHiringOfferView> views,
    required PublicDemoHiringOfferView? view,
    required PublicDemoHiringOfferOutlook? outlook,
    required String? noRateReason,
    required int selected,
    required int previous,
  }) {
    final salaryFacts = run.factsFor(PublicDemoHiringTopic.salary);
    final salaryNote = salaryFacts.isEmpty
        ? '面接で給与の本音（下限）は聞けていません'
        : '面接でわかった本音：${salaryFacts.join('・').replaceFirst('給与 ', '')}';
    return [
      Row(
        children: [
          PublicDemoFace(
            personId: _subject.personId,
            size: 44,
            mouth: _mouthOf(run.mood),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              '採用の提示（年収）',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      if (view != null && outlook != null) ...[
        Text(
          '前職の年収 ${PublicDemoAnnualIncome.man(previous)}'
          '　希望年収 ${PublicDemoAnnualIncome.man(view.requestedAnnual)}'
          '（月給${PublicDemoAnnualIncome.monthlyMan(view.requestedAnnual ~/ PublicDemoAnnualIncome.totalMonths)}）',
          key: const Key('public-demo-hiring-offer-previous'),
          style: const TextStyle(fontSize: 12.5, color: Colors.black54),
        ),
        // 面接で聞けた給与の本音（下限）を、提示の画面でも見られる（2026-12-23）.
        Text(
          salaryNote,
          key: const Key('public-demo-hiring-offer-salary-note'),
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        _OfferPanel(
          view: view,
          outlook: outlook,
          noRateReason: noRateReason,
          sales: _sales,
          index: selected,
          count: views.length,
          onChanged: (i) => setState(() => _selectedOffer = i),
        ),
        if (outlook.rude) ...[
          const SizedBox(height: 6),
          _HiyoriStop(key: const Key('public-demo-hiring-hiyori-stop')),
        ],
      ] else
        const Text('提示できません'),
    ];
  }

  /// 提示できない理由（現金不足・オフィス満員）と、移転先を選ぶボタン.
  /// 取引先枠が足りないとき、採用すると待機になる見込みを提示の前に出す.
  Widget _slotNote(PublicDemoApplicant applicant, int monthlySalary) {
    final forecast = _game.hireSlotForecast(
      inexperienced: !applicant.canEnterPreJoinSales,
      monthlySalary: monthlySalary,
    );
    // 空きがあるときは何も足さない（360×800に収める）.
    if (!forecast.warns) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: PublicDemoHireSlotNote(
        warns: forecast.warns,
        lines: forecast.lines,
      ),
    );
  }

  Widget _offerBlockerNote(String blocker) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 6),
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
  );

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
        if (_declineReasons.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('public-demo-hiring-decline-reasons'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.black12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '断られた理由',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                for (final reason in _declineReasons)
                  Text(
                    '・$reason',
                    style: const TextStyle(fontSize: 13, height: 1.4),
                  ),
              ],
            ),
          ),
        ],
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

/// 手応えゲージの黒い2本の線が何の境目か.
class _GaugeLegend extends StatelessWidget {
  const _GaugeLegend();

  @override
  Widget build(BuildContext context) => const FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      '手応えの黒線：${PublicDemoHiringInterview.goodGauge}以上で入社の見込み↑・'
      '${PublicDemoHiringInterview.badGauge}以下で↓',
      key: Key('public-demo-hiring-gauge-legend'),
      maxLines: 1,
      style: TextStyle(fontSize: 10.5, color: Colors.black54),
    ),
  );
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
            const SizedBox(height: 2),
            Text(
              '性格のヒント：${approach.hint}',
              key: const Key('public-demo-hiring-approach-hint'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF8D5A00),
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

/// スライダーと、動かすたびに変わる見込み（年収の内訳・成功率・粗利目安・
/// 入社時の満足度）.
class _OfferPanel extends StatelessWidget {
  const _OfferPanel({
    required this.view,
    required this.outlook,
    required this.noRateReason,
    required this.sales,
    required this.index,
    required this.count,
    required this.onChanged,
  });

  final PublicDemoHiringOfferView view;
  final PublicDemoHiringOfferOutlook outlook;

  /// 入社前提案で出せる案件がないときの理由（単価の目安を出せない理由）.
  final String? noRateReason;
  final bool sales;
  final int index;
  final int count;
  final ValueChanged<int> onChanged;

  static String _signedMan(int yen) {
    final man = PublicDemoNumbers.man(yen);
    return man >= 0 ? '+$man' : '−${-man}';
  }

  /// 粗利の目安. 単価は入社前提案で実際に出せる案件の幅（Owner決定
  /// 2026-12-27）. 出せる案件がなければ、そう書いて人件費だけを出す.
  String _grossLine() {
    // 単価と同じ万円単位（下の粗利は、この2つの引き算と一致する）.
    final labor = publicDemoManYen(outlook.monthlyLaborCost);
    final low = outlook.rateLow;
    final high = outlook.rateHigh;
    if (low == null || high == null) {
      final cost = '人件費の目安 月$labor（賞与込み: 年収÷12×1.15）';
      return noRateReason == null
          ? cost
          : '入社前提案で狙える単価の目安は出せません（$noRateReason）\n$cost';
    }
    final rate = low == high
        ? publicDemoManYen(low)
        : '${PublicDemoNumbers.man(low)}〜${publicDemoManYen(high)}';
    final grossLow = _signedMan(outlook.grossLow!);
    final gross = low == high
        ? grossLow
        : '$grossLow〜${_signedMan(outlook.grossHigh!)}';
    return '入社前提案で狙える単価の目安 $rate\n'
        '粗利の目安（賞与込み）月$gross万円（人件費$labor）';
  }

  @override
  Widget build(BuildContext context) {
    final color = PublicDemoHiringInterviewView.bandColor(view.band);
    final percent = outlook.percent;
    final diff = percent == 100 ? '希望どおり' : '希望の$percent%';
    final gross = _grossLine();
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '年収${PublicDemoAnnualIncome.man(view.annualIncome)}（$diff）',
                  key: const Key('public-demo-hiring-offer-annual'),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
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
          Text(
            sales
                ? '成功率の目安：高=70%以上・中=40〜69%・低=39%以下'
                : '高=受けてくれそう・中=迷いながら受けそう・低=断られそう',
            key: const Key('public-demo-hiring-offer-chance-legend'),
            style: const TextStyle(fontSize: 10.5, color: Colors.black54),
          ),
          Text(
            '＝月給${PublicDemoAnnualIncome.monthlyMan(outlook.monthly)}'
            '+賞与年${PublicDemoAnnualIncome.bonusPayments}回'
            '・各${PublicDemoAnnualIncome.monthlyMan(outlook.bonusEach)}',
            key: const Key('public-demo-hiring-offer-breakdown'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          // つまみを大きくし、左右の −／＋ で1段ずつ動かせる（指では
          // 1段ぶん＝年収10万円を狙いにくかった）.
          Row(
            children: [
              _StepButton(
                key: const Key('public-demo-hiring-offer-step-down'),
                icon: Icons.remove_circle_outline,
                tooltip: '提示年収を1段下げる',
                onPressed: index > 0 ? () => onChanged(index - 1) : null,
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 6,
                    activeTrackColor: const Color(0xFFFF8F00),
                    thumbColor: const Color(0xFFFF8F00),
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 13,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 22,
                    ),
                  ),
                  child: Slider(
                    key: const Key('public-demo-hiring-offer-slider'),
                    value: index.toDouble(),
                    min: 0,
                    max: (count - 1).clamp(1, 1000).toDouble(),
                    divisions: (count - 1).clamp(1, 1000),
                    label: PublicDemoAnnualIncome.man(view.annualIncome),
                    onChanged: (v) => onChanged(v.round()),
                  ),
                ),
              ),
              _StepButton(
                key: const Key('public-demo-hiring-offer-step-up'),
                icon: Icons.add_circle_outline,
                tooltip: '提示年収を1段上げる',
                onPressed: index < count - 1
                    ? () => onChanged(index + 1)
                    : null,
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '希望の${PublicDemoAnnualIncome.minPercent}%',
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),
              Text(
                '希望の${PublicDemoAnnualIncome.maxPercent}%',
                style: const TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '・${view.reasons.first}',
            key: const Key('public-demo-hiring-offer-reason'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, height: 1.25),
          ),
          Text(
            '・$gross',
            key: const Key('public-demo-hiring-offer-gross'),
            // 単価の目安と人件費は別の行. 切らない（2026-12-27）.
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, height: 1.25),
          ),
          if (outlook.billedGrossLow case final low?)
            Text(
              '　参画中の画面の粗利（賞与を含まない）は月${_signedMan(low)}'
              '${low == outlook.billedGrossHigh ? '' : '〜${_signedMan(outlook.billedGrossHigh!)}'}'
              '万円。賞与は別に支払う',
              key: const Key('public-demo-hiring-offer-billed-gross'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                height: 1.25,
                color: Colors.black54,
              ),
            ),
          Text(
            '・入社時の満足度の見込み ${outlook.joiningSatisfaction}'
            '（${outlook.satisfactionLabel}）。${outlook.retentionLine}',
            key: const Key('public-demo-hiring-offer-satisfaction'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, height: 1.25),
          ),
        ],
      ),
    );
  }
}

/// スライダーを1段ずつ動かすボタン.
class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(icon, size: 30),
    tooltip: tooltip,
    color: const Color(0xFFEF6C00),
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    onPressed: onPressed,
  );
}

/// 希望の8割未満のときの、ひよりの止める一言（止めはしない）.
class _HiyoriStop extends StatelessWidget {
  const _HiyoriStop({super.key});

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      const PublicDemoHiyoriFace(mood: PublicDemoHiyoriMood.trouble, size: 36),
      const SizedBox(width: 8),
      Expanded(
        child: _Bubble(
          color: const Color(0xFFFFEBEE),
          child: const Text(
            PublicDemoHiringOfferOutlook.hiyoriLine,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    ],
  );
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
