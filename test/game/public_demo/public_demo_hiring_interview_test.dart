// 採用面談ミニゲーム（Owner決定 2026-12-18）: 履歴書を見て面接（行動1）を
// 始めると、聞き方（3問×3択）しだいで手応え・表情・分かることが変わり、
// 最後の採用の提示で提示額ごとの成功率（高／中／低）と理由が出る.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_annual_income.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_hiring_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';

import 'test_support/public_demo_sales_rep_test_helpers.dart';
import 'test_support/public_demo_strategy_bot.dart';

PublicDemoHiringSubject _subject({
  PublicDemoHiringKind kind = PublicDemoHiringKind.engineer,
  PublicDemoTraitBand sociability = PublicDemoTraitBand.medium,
  PublicDemoTraitBand patience = PublicDemoTraitBand.medium,
  PublicDemoTraitBand ambition = PublicDemoTraitBand.medium,
  PublicDemoTraitBand negotiation = PublicDemoTraitBand.medium,
  int baseScore = 70,
  PublicDemoHiringSalaryExpectation expectation =
      PublicDemoHiringSalaryExpectation.fair,
}) => PublicDemoHiringSubject(
  kind: kind,
  personId: 'p',
  name: 'テスト',
  sociability: sociability,
  patience: patience,
  ambition: ambition,
  negotiation: negotiation,
  skillTrait: PublicDemoTrait.techDev,
  skillBand: PublicDemoTraitBand.high,
  requestedMonthlySalary: 320000,
  baseAcceptanceScore: baseScore,
  expectation: expectation,
  baseOfferPercent: 70,
);

/// 3問それぞれで、応募者に一番合う／一番合わない聞き方の番号.
List<int> _picks(PublicDemoHiringSubject subject, {required bool best}) {
  final questions = PublicDemoHiringInterview.questions(subject.kind);
  return [
    for (final q in questions)
      () {
        var pick = 0;
        for (var i = 1; i < q.approaches.length; i++) {
          final a = PublicDemoHiringInterview.fitOf(
            subject,
            q.topic,
            q.approaches[i].tone,
          );
          final b = PublicDemoHiringInterview.fitOf(
            subject,
            q.topic,
            q.approaches[pick].tone,
          );
          if (best ? a > b : a < b) pick = i;
        }
        return pick;
      }(),
  ];
}

/// 技術者の応募者（応募を受け付けたばかり）がいて、行動が残っている盤面.
/// 求人を出すと応募者はその場で届く.
PublicDemoAggregate _applicantBoard({int from = 0}) {
  for (var seed = from; seed < from + 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found != null ||
            !a.recruitmentUnlocked ||
            a.state.salesRemaining < 2 ||
            a.officeIsFull) {
          return;
        }
        final next = a.recruit(PublicDemoRecruitmentMedium.engineer).aggregate;
        if (next != null &&
            next.workflow.applicants.any(
              (x) =>
                  !x.hasBeenInterviewed &&
                  x.stage != PublicDemoApplicantStage.rejected &&
                  !x.hasJoined,
            )) {
          found = next;
        }
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no board with an uninterviewed applicant');
}

PublicDemoApplicant _firstOpen(PublicDemoAggregate a) => a.workflow.applicants
    .firstWhere((x) => !x.hasBeenInterviewed && !x.hasJoined);

PublicDemoAggregate _answerAll(
  PublicDemoAggregate game,
  String id,
  List<int> picks,
) {
  var next = game;
  for (final pick in picks) {
    next = next.answerHiringQuestion(id, pick);
  }
  return next;
}

void main() {
  group('断られた理由', () {
    PublicDemoHiringRun run(PublicDemoHiringSubject subject, bool best) =>
        PublicDemoHiringInterview.play(subject, _picks(subject, best: best));

    test('下限に届かない提示は、下限の年収と希望との差を示す', () {
      final r = run(_subject(baseScore: 62), true);
      final lowest = PublicDemoHiringInterview.lowestAcceptingAnnual(
        r.subject,
        r.rapportStep,
      )!;
      final offer = PublicDemoHiringInterview.engineerOffers(r).first;
      expect(offer.accepts, isFalse);
      final reasons = PublicDemoHiringInterview.engineerDeclineReasons(
        r,
        offer.annualIncome,
      );
      expect(
        reasons.first,
        contains('下限の年収${PublicDemoAnnualIncome.man(lowest)}に届かなかった'),
      );
      expect(reasons[1], contains('低い提示'));
    });

    test('希望どおりでも断る人は、迷いと手応えの悪さを示す', () {
      final r = run(_subject(baseScore: 40), false);
      final requested = PublicDemoAnnualIncome.requestedAnnualOf(320000);
      final reasons = PublicDemoHiringInterview.engineerDeclineReasons(
        r,
        requested,
      );
      expect(reasons.join(), contains('でも足りなかった'));
      expect(reasons.join(), contains('他社とも迷っていて'));
      expect(
        reasons.any((t) => t.contains('手応えが悪く')),
        r.rapportStep < 0,
      );
    });

    test('営業の応募者は、提示の差と確率を示す', () {
      final reasons = PublicDemoHiringInterview.salesDeclineReasons(
        annual: 4000000,
        requested: 4500000,
        chance: 40,
      );
      expect(reasons.first, contains('低い提示'));
      expect(reasons.last, contains('40%'));
    });
  });

  group('聞き方と応募者の相性', () {
    test('人見知りは具体的に聞くと話し、自由に話してと言うと戸惑い、詰めると嫌がる', () {
      final shy = _subject(sociability: PublicDemoTraitBand.low);
      const topic = PublicDemoHiringTopic.skill;
      expect(
        PublicDemoHiringInterview.fitOf(
          shy,
          topic,
          PublicDemoHiringTone.specific,
        ),
        2,
      );
      expect(
        PublicDemoHiringInterview.fitOf(shy, topic, PublicDemoHiringTone.open),
        -1,
      );
      expect(
        PublicDemoHiringInterview.fitOf(
          shy,
          topic,
          PublicDemoHiringTone.direct,
        ),
        -2,
      );
    });

    test('社交的な人は自由に話させると乗る', () {
      final talker = _subject(sociability: PublicDemoTraitBand.high);
      expect(
        PublicDemoHiringInterview.fitOf(
          talker,
          PublicDemoHiringTopic.character,
          PublicDemoHiringTone.open,
        ),
        2,
      );
    });

    test('給与は、交渉力の高い人には単刀直入が通じ、低い人は固まる', () {
      final strong = _subject(negotiation: PublicDemoTraitBand.high);
      final weak = _subject(negotiation: PublicDemoTraitBand.low);
      const topic = PublicDemoHiringTopic.salary;
      expect(
        PublicDemoHiringInterview.fitOf(
          strong,
          topic,
          PublicDemoHiringTone.direct,
        ),
        greaterThan(
          PublicDemoHiringInterview.fitOf(
            weak,
            topic,
            PublicDemoHiringTone.direct,
          ),
        ),
      );
    });

    test('3つの聞き方の並びは問いごとに違う（ボタンの位置では選べない）', () {
      for (final kind in PublicDemoHiringKind.values) {
        final orders = {
          for (final q in PublicDemoHiringInterview.questions(kind))
            q.approaches.map((a) => a.tone).join(','),
        };
        expect(orders.length, 3);
      }
    });
  });

  group('手応えゲージ・表情・分かること', () {
    test('手応えは50から始まり、聞き方の合い具合×10ずつ動き、0〜100に収まる', () {
      final subject = _subject(sociability: PublicDemoTraitBand.low);
      final worst = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: false),
      );
      final best = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: true),
      );
      expect(PublicDemoHiringInterview.startGauge, 50);
      expect(best.turns.first.gaugeBefore, 50);
      expect(best.gauge, greaterThan(50));
      expect(worst.gauge, lessThan(50));
      for (final run in [best, worst]) {
        for (final turn in run.turns) {
          expect(turn.gaugeAfter, inInclusiveRange(0, 100));
          expect(
            turn.gaugeAfter,
            (turn.gaugeBefore + turn.fit * 10).clamp(0, 100),
          );
        }
      }
    });

    test('合う聞き方なら表情が明るく本音が聞け、合わない聞き方だと不満顔で何も分からない', () {
      final subject = _subject(sociability: PublicDemoTraitBand.low);
      final best = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: true),
      );
      final worst = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: false),
      );
      expect(best.turns.first.mood, PublicDemoHiringMood.smile);
      expect(best.turns.first.clarity, PublicDemoHiringClarity.clear);
      expect(worst.turns.first.mood, PublicDemoHiringMood.upset);
      expect(worst.turns.first.clarity, PublicDemoHiringClarity.none);
      expect(
        best.revealedFacts().length,
        greaterThan(worst.revealedFacts().length),
      );
      expect(worst.revealedFacts(), isEmpty);
      expect(best.turns.first.reply, isNot(worst.turns.first.reply));
    });

    test('社交性・向上心・技術力・給与の本音が、聞けたぶんだけ札になる', () {
      final subject = _subject(sociability: PublicDemoTraitBand.medium);
      final run = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: true),
      );
      final facts = run.revealedFacts().join('\n');
      expect(facts, contains('開発'));
      expect(facts, contains('社交性'));
      expect(facts, contains('向上心'));
      expect(facts, contains('給与'));
    });

    test('営業の応募者も同じ形（①は営業経験、技術力ではなく交渉力が分かる）', () {
      final subject = PublicDemoHiringSubject(
        kind: PublicDemoHiringKind.sales,
        personId: 's',
        name: '営業',
        sociability: PublicDemoTraitBand.high,
        patience: PublicDemoTraitBand.medium,
        ambition: PublicDemoTraitBand.medium,
        negotiation: PublicDemoTraitBand.high,
        skillTrait: PublicDemoTrait.negotiation,
        skillBand: PublicDemoTraitBand.high,
        requestedMonthlySalary: 220000,
        baseOfferPercent: 70,
      );
      final questions = PublicDemoHiringInterview.questions(subject.kind);
      expect(questions.length, 3);
      expect(questions.first.topic.headingFor(subject.kind), contains('営業'));
      final run = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: true),
      );
      expect(run.revealedFacts().join(), contains('交渉力'));
    });

    test('聞き方の記録は「012」の形で保存し、壊れた記録は読まない', () {
      expect(PublicDemoHiringInterview.encode([0, 2, 1]), '021');
      expect(PublicDemoHiringInterview.decode('021'), [0, 2, 1]);
      expect(PublicDemoHiringInterview.decode('0'), [0]);
      expect(PublicDemoHiringInterview.decode('0213'), isNull);
      expect(PublicDemoHiringInterview.decode('abc'), isNull);
      expect(PublicDemoHiringInterview.decode(null), isNull);
    });
  });

  group('採用の提示（提示額ごとの成功率と理由）', () {
    test('本音が聞けていれば、成功率の高／中／低は本当の承諾判定と合う', () {
      for (final base in [48, 56, 62, 66, 72, 80]) {
        final subject = _subject(
          sociability: PublicDemoTraitBand.medium,
          baseScore: base,
        );
        final run = PublicDemoHiringInterview.play(
          subject,
          _picks(subject, best: true),
        );
        expect(
          run.clarityOf(PublicDemoHiringTopic.salary),
          PublicDemoHiringClarity.clear,
        );
        final views = PublicDemoHiringInterview.engineerOffers(run);
        // 希望年収の7割〜13割・10万円刻み（希望年収ちょうども含む）.
        final requested = PublicDemoAnnualIncome.requestedAnnualOf(320000);
        expect(views.length, greaterThan(10));
        expect(
          views.first.annualIncome,
          greaterThanOrEqualTo(requested * 70 ~/ 100),
        );
        expect(
          views.last.annualIncome,
          lessThanOrEqualTo(requested * 130 ~/ 100),
        );
        expect(views.map((v) => v.annualIncome), contains(requested));
        for (final view in views) {
          expect(view.estimated, isFalse);
          final score = PublicDemoHiringInterview.scoreAtAnnual(
            subject,
            view.annualIncome,
            run.rapportStep,
          );
          expect(view.accepts, score >= 60);
          expect(
            view.band,
            score >= 70 || (score >= 60 && view.annualIncome >= requested)
                ? PublicDemoHiringBand.high
                : score >= 60
                ? PublicDemoHiringBand.medium
                : PublicDemoHiringBand.low,
          );
          expect(view.reasons, isNotEmpty);
        }
        // 高く提示するほど、成功率は下がらない.
        expect(
          views.last.band.index <= views.first.band.index,
          isTrue,
          reason: 'base $base',
        );
      }
    });

    test('文言と成功率は、提示額と下限に連動する（定期テストプレイ 2026-12-23: '
        '希望448万円・下限410万円で448でも420でも同じ「ぎりぎり」「中」だった）', () {
      PublicDemoHiringRun? found;
      for (var base = 40; base <= 90 && found == null; base++) {
        final subject = _subject(baseScore: base);
        final run = PublicDemoHiringInterview.play(
          subject,
          _picks(subject, best: true),
        );
        if (PublicDemoHiringInterview.lowestAcceptingAnnual(
              subject,
              run.rapportStep,
            ) ==
            4100000) {
          found = run;
        }
      }
      final run = found!;
      expect(
        run.clarityOf(PublicDemoHiringTopic.salary),
        PublicDemoHiringClarity.clear,
      );
      final at = {
        for (final annual in [4480000, 4200000, 4100000, 4000000])
          annual: PublicDemoHiringInterview.engineerOfferAt(run, annual),
      };
      expect(at[4480000]!.reasons.first, contains('喜んで受けてくれる'));
      expect(at[4480000]!.band, PublicDemoHiringBand.high);
      expect(at[4200000]!.reasons.first, contains('下限まであと10万円'));
      expect(at[4200000]!.band, PublicDemoHiringBand.medium);
      expect(at[4100000]!.reasons.first, contains('ぎりぎり'));
      expect(at[4000000]!.reasons.first, contains('断られる（下限は年収410万円）'));
      expect(at[4000000]!.band, PublicDemoHiringBand.low);
      expect({for (final v in at.values) v.reasons.first}, hasLength(4));
      expect(
        PublicDemoHiringInterview.salaryLine(
          run,
          PublicDemoHiringClarity.clear,
        ),
        contains('410万円'),
      );
    });

    test('本音を聞けていないと「見立て」になり、理由にもそう書く', () {
      final subject = _subject(sociability: PublicDemoTraitBand.low);
      final run = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: false),
      );
      expect(
        run.clarityOf(PublicDemoHiringTopic.salary),
        PublicDemoHiringClarity.none,
      );
      for (final view in PublicDemoHiringInterview.engineerOffers(run)) {
        expect(view.estimated, isTrue);
        expect(view.reasons.first, contains('聞けていない'));
      }
    });

    test('聞き出せなかった人は、本当は下げても受ける人でも「見立て」が外れうる', () {
      // 承諾の点数が高い人（希望の9割でも受ける）でも、本音を聞けて
      // いなければ、下げた提示は「低」の見立てになる＝情報が少ないまま損をする.
      final subject = _subject(
        sociability: PublicDemoTraitBand.low,
        baseScore: 85,
      );
      final blind = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: false),
      );
      final informed = PublicDemoHiringInterview.play(
        subject,
        _picks(subject, best: true),
      );
      final nineTenths =
          PublicDemoAnnualIncome.requestedAnnualOf(320000) * 9 ~/ 10;
      final blindLow = PublicDemoHiringInterview.engineerOfferAt(
        blind,
        nineTenths,
      );
      final informedLow = PublicDemoHiringInterview.engineerOfferAt(
        informed,
        nineTenths,
      );
      expect(blindLow.accepts, isTrue, reason: '本当は受けてくれる');
      expect(blindLow.band, PublicDemoHiringBand.low, reason: '見立ては外れる');
      expect(informedLow.band, isNot(PublicDemoHiringBand.low));
    });

    test('営業の応募者も年収スライダーで、本音を聞けると確率に本人の期待が入る', () {
      PublicDemoHiringRun runOf(
        PublicDemoHiringSalaryExpectation e, {
        required bool best,
      }) {
        final subject = _subject(
          kind: PublicDemoHiringKind.sales,
          sociability: PublicDemoTraitBand.medium,
          expectation: e,
        );
        return PublicDemoHiringInterview.play(
          subject,
          _picks(subject, best: best),
        );
      }

      final below = PublicDemoHiringInterview.salesOfferAt(
        runOf(PublicDemoHiringSalaryExpectation.below, best: true),
        PublicDemoAnnualIncome.requestedAnnualOf(320000),
      );
      final above = PublicDemoHiringInterview.salesOfferAt(
        runOf(PublicDemoHiringSalaryExpectation.above, best: true),
        PublicDemoAnnualIncome.requestedAnnualOf(320000),
      );
      expect(below.percent, greaterThan(above.percent!));
      expect(below.estimated, isFalse);
      expect(below.monthlySalary, 320000);
      final blind = PublicDemoHiringInterview.salesOfferAt(
        runOf(PublicDemoHiringSalaryExpectation.above, best: false),
        PublicDemoAnnualIncome.requestedAnnualOf(320000),
      );
      expect(blind.estimated, isTrue);
      expect(blind.percent, isNull);
    });
  });

  group('集約コマンド（行動1・記録・セーブ）', () {
    test('面接は行動1のまま: 最初の1問で1つ使い、2〜3問目は使わない', () {
      final board = _applicantBoard();
      final applicant = _firstOpen(board);
      final subject = board.hiringSubjectFor(applicant.id)!;
      final picks = _picks(subject, best: true);
      final before = board.state.salesRemaining;

      final first = board.answerHiringQuestion(applicant.id, picks[0]);
      expect(first.state.salesRemaining, before - 1);
      expect(
        first.workflow.applicants
            .firstWhere((a) => a.id == applicant.id)
            .hasBeenInterviewed,
        isTrue,
      );
      expect(first.hiringInterviewPending(applicant.id), isTrue);

      final second = first.answerHiringQuestion(applicant.id, picks[1]);
      final third = second.answerHiringQuestion(applicant.id, picks[2]);
      expect(second.state.salesRemaining, before - 1);
      expect(third.state.salesRemaining, before - 1);
      expect(third.hiringInterviewComplete(applicant.id), isTrue);

      // 4問目はない.
      expect(
        identical(third.answerHiringQuestion(applicant.id, 0), third),
        isTrue,
      );
    });

    test('聞き方しだいで、社員パラメータの「分かったこと」が変わる', () {
      final board = _applicantBoard();
      final applicant = _firstOpen(board);
      final subject = board.hiringSubjectFor(applicant.id)!;

      final good = _answerAll(board, applicant.id, _picks(subject, best: true));
      final bad = _answerAll(board, applicant.id, _picks(subject, best: false));
      final goodKnown = good.traitKnowledgeOf(applicant.id).clarity;
      final badKnown = bad.traitKnowledgeOf(applicant.id).clarity;
      expect(goodKnown.length, greaterThan(badKnown.length));
      expect(
        goodKnown[PublicDemoTrait.sociability],
        PublicDemoTraitClarity.clear,
      );
      // 従来の面接のように、面接しただけで技術力と社交性がうっすら分かる
      // ことはない（聞き方しだい）.
      expect(
        bad
            .traitKnowledgeOf(applicant.id)
            .clarityOf(PublicDemoTrait.sociability),
        isNull,
      );
    });

    test('履歴書の「人柄」「給与の余地」は、聞けたことだけ出る', () {
      final board = _applicantBoard();
      final applicant = _firstOpen(board);
      final subject = board.hiringSubjectFor(applicant.id)!;
      final good = _answerAll(board, applicant.id, _picks(subject, best: true));
      final bad = _answerAll(board, applicant.id, _picks(subject, best: false));
      final goodResume = good.resumeFor(applicant.id)!;
      final badResume = bad.resumeFor(applicant.id)!;
      final goodRun = good.hiringRunFor(applicant.id)!;
      final badRun = bad.hiringRunFor(applicant.id)!;
      // 人柄: 聞けた（ふつう以上）ときだけ一言が出る.
      expect(
        goodResume.impression == null,
        goodRun.clarityOf(PublicDemoHiringTopic.character) ==
            PublicDemoHiringClarity.none,
      );
      expect(
        badResume.impression == null,
        badRun.clarityOf(PublicDemoHiringTopic.character) ==
            PublicDemoHiringClarity.none,
      );
      // 給与の余地（円）は、本音を聞けたときだけ出る.
      expect(goodResume.salaryRoom, isNotNull);
      expect(badResume.salaryRoom, isNull);
      expect(goodResume.negotiationLine, isNotNull);
    });

    test('3問が終わるまで採用の提示はできない', () {
      final board = _applicantBoard();
      final applicant = _firstOpen(board);
      final subject = board.hiringSubjectFor(applicant.id)!;
      final picks = _picks(subject, best: true);
      final partial = board.answerHiringQuestion(applicant.id, picks[0]);
      final offer = partial.hiringOfferFor(
        applicant.id,
        applicant.requestedAnnual,
      )!;
      final blocked = partial.acceptOffer(
        applicantId: applicant.id,
        offer: offer,
        fiscalCloseId: PublicDemoFiscalCloseId.forMonth(partial.state.month),
      );
      expect(identical(blocked, partial), isTrue);

      final done = _answerAll(partial, applicant.id, picks.sublist(1));
      expect(done.hiringOfferViews(applicant.id), isNotEmpty);
    });

    test('提示額の成功率と、実際の承諾が一致する（本音を聞けたとき）', () {
      final board = _applicantBoard();
      final applicant = _firstOpen(board);
      final subject = board.hiringSubjectFor(applicant.id)!;
      final done = _answerAll(board, applicant.id, _picks(subject, best: true));
      for (final view in done.hiringOfferViews(applicant.id)) {
        final offer = done.hiringOfferFor(applicant.id, view.annualIncome)!;
        expect(offer.accepted, view.accepts);
      }
    });

    test('手応えがよいと承諾の点数が上がり、悪いと下がる（記録がなければ従来どおり）', () {
      final board = _applicantBoard();
      final applicant = _firstOpen(board);
      final subject = board.hiringSubjectFor(applicant.id)!;
      final plain = PublicDemoSalaryOfferEvaluator.evaluate(
        applicant: applicant,
        offeredMonthlySalary: applicant.requestedMonthlySalary,
      );
      // 記録なし（面談前）は従来の評価そのもの.
      expect(
        board
            .hiringOfferFor(applicant.id, applicant.requestedAnnual)!
            .acceptanceScore,
        plain.acceptanceScore,
      );
      final good = _answerAll(board, applicant.id, _picks(subject, best: true));
      final bad = _answerAll(board, applicant.id, _picks(subject, best: false));
      final goodScore = good
          .hiringOfferFor(applicant.id, applicant.requestedAnnual)!
          .acceptanceScore;
      final badScore = bad
          .hiringOfferFor(applicant.id, applicant.requestedAnnual)!
          .acceptanceScore;
      expect(goodScore, greaterThanOrEqualTo(plain.acceptanceScore));
      expect(badScore, lessThanOrEqualTo(plain.acceptanceScore));
      expect(goodScore, greaterThan(badScore));
    });

    test('聞き方の記録はセーブに残り、読み直しても同じ結果になる', () {
      final board = _applicantBoard();
      final applicant = _firstOpen(board);
      final subject = board.hiringSubjectFor(applicant.id)!;
      final picks = _picks(subject, best: true);
      final partial = board.answerHiringQuestion(applicant.id, picks[0]);
      final reloadedPartial = PublicDemoAggregate.fromJson(partial.toJson());
      expect(reloadedPartial.hiringChoicesOf(applicant.id), [picks[0]]);
      expect(reloadedPartial.hiringInterviewPending(applicant.id), isTrue);

      // 実際のセーブ（コーデック）の経路でも、途中・完了どちらも読み書きできる.
      const codec = PublicDemoSaveCodec();
      final viaCodecPartial = codec.decode(codec.encode(partial));
      expect(viaCodecPartial, isNotNull);
      expect(viaCodecPartial!.hiringChoicesOf(applicant.id), [picks[0]]);

      final done = _answerAll(partial, applicant.id, picks.sublist(1));
      final viaCodec = codec.decode(codec.encode(done));
      expect(viaCodec, isNotNull);
      expect(viaCodec!.hiringChoicesOf(applicant.id), picks);
      expect(codec.encode(viaCodec), codec.encode(done));
      final reloaded = PublicDemoAggregate.fromJson(done.toJson());
      expect(reloaded.hiringChoicesOf(applicant.id), picks);
      expect(
        reloaded.hiringRunFor(applicant.id)!.revealedFacts(),
        done.hiringRunFor(applicant.id)!.revealedFacts(),
      );
      expect(
        reloaded.resumeFor(applicant.id)!.negotiationLine,
        done.resumeFor(applicant.id)!.negotiationLine,
      );
    });

    test('前のセーブ（記録なし）はそのまま読め、面談済みの人は従来どおり全部分かる', () {
      final board = _applicantBoard();
      final applicant = _firstOpen(board);
      // 従来の面接（行動1）だけで面談を済ませた人.
      final legacy = board.completeInterview(applicant.id).aggregate;
      final json = legacy.toJson();
      expect(
        ((json['state'] as Map)['management'] as Map?)?.containsKey(
              'hiringInterviews',
            ) ??
            false,
        isFalse,
        reason: '記録がなければ、キー自体を書かない（前のセーブと同じ形）',
      );
      final reloaded = PublicDemoAggregate.fromJson(json);
      expect(reloaded.hasHiringInterview(applicant.id), isFalse);
      final resume = reloaded.resumeFor(applicant.id)!;
      expect(resume.impression, isNotNull);
      expect(resume.salaryRoom, isNotNull);
      // 面談の続きにもならず、そのまま採否へ.
      expect(reloaded.hiringInterviewPending(applicant.id), isFalse);
    });

    test('壊れた聞き方の記録のセーブは読まない', () {
      final board = _applicantBoard();
      final json = board.toJson();
      final state = Map<String, dynamic>.from(json['state'] as Map);
      final management = Map<String, dynamic>.from(
        (state['management'] as Map?) ?? const {},
      );
      management['hiringInterviews'] = {'x': '9'};
      state['management'] = management;
      expect(
        () => PublicDemoAggregate.fromJson({...json, 'state': state}),
        throwsA(anything),
      );
    });
  });

  group('営業の応募者', () {
    PublicDemoAggregate salesBoard() {
      for (var seed = 0; seed < 30; seed++) {
        PublicDemoAggregate? found;
        PublicDemoStrategyBot.run(
          seed,
          PublicDemoStrategyPolicy.standard,
          onMonthStart: (a) {
            if (found == null &&
                a.recruitmentUnlocked &&
                a.state.month <= PublicDemoSalesRep.lastHireMonth &&
                !a.management.hasSalesStaff &&
                a.management.salesApplicant == null &&
                a.state.salesRemaining > 1 &&
                !a.officeIsFull) {
              found = a;
            }
          },
        );
        if (found != null) return withSalesApplicant(found!);
      }
      throw StateError('no sales board');
    }

    test('面接は行動1のまま。記録のない営業の応募者の入社確率は従来どおり（70%／評判が低いと55%）', () {
      final board = salesBoard();
      final id = board.management.salesApplicant!.id;
      expect([70, 55], contains(board.salesOfferChance));
      final subject = board.hiringSubjectFor(id)!;
      final picks = _picks(subject, best: true);
      final before = board.state.salesRemaining;
      final first = board.answerHiringQuestion(id, picks[0]);
      expect(first.state.salesRemaining, before - 1);
      expect(first.management.salesApplicant!.interviewed, isTrue);
      expect(first.canOfferSalesApplicant, isFalse, reason: '3問が終わるまで提示できない');
      final done = _answerAll(first, id, picks.sublist(1));
      expect(done.state.salesRemaining, before - 1);
      expect(done.canOfferSalesApplicant, isTrue);
      final views = done.salesHiringOfferViews();
      final view = views.firstWhere((v) => v.annualIncome == v.requestedAnnual);
      expect(
        view.monthlySalary,
        done.management.salesApplicant!.requestedSalary,
      );
      expect(view.percent, done.salesOfferChance);
      // 年収を上げる（下げる）ほど入社確率が上がる（下がる）.
      expect(
        views.last.percent ?? 0,
        greaterThanOrEqualTo(views.first.percent ?? 0),
      );
    });

    test('聞き方がよいと入社確率が上がり、悪いと下がる', () {
      final board = salesBoard();
      final id = board.management.salesApplicant!.id;
      final subject = board.hiringSubjectFor(id)!;
      final good = _answerAll(board, id, _picks(subject, best: true));
      final bad = _answerAll(board, id, _picks(subject, best: false));
      expect(good.salesOfferChance, greaterThan(bad.salesOfferChance));
      expect(good.salesOfferChance, inInclusiveRange(5, 95));
      expect(bad.salesOfferChance, inInclusiveRange(5, 95));
    });

    test('営業も年収スライダー: 安いほど入社確率が下がり、入社すれば月給は年収から逆算される', () {
      final board = salesBoard();
      final id = board.management.salesApplicant!.id;
      final subject = board.hiringSubjectFor(id)!;
      final done = _answerAll(board, id, _picks(subject, best: true));
      final applicant = done.management.salesApplicant!;
      final requested = applicant.requestedAnnual;
      final choices = PublicDemoAnnualIncome.choices(requested);
      var last = -1;
      for (final annual in choices) {
        final chance = done.salesOfferChanceAt(annual);
        expect(chance, greaterThanOrEqualTo(last));
        expect(chance, inInclusiveRange(5, 95));
        last = chance;
      }
      expect(
        done.salesOfferChanceAt(choices.last),
        greaterThan(done.salesOfferChanceAt(choices.first)),
      );
      expect(done.salesOfferChanceAt(requested), done.salesOfferChance);
      // 入社が決まる年収を探して、月給が年収÷14を千円に丸めた額になる.
      for (final annual in choices.reversed) {
        final hired = done.offerSalesApplicant(annualIncome: annual);
        if (hired.management.salesApplicant != null) continue;
        final team = hired.management.journey.salesTeam;
        final salary = team.members.isNotEmpty
            ? team.members.last.salary
            : team.legacySalary;
        if (salary == null) continue;
        expect(
          salary,
          PublicDemoAnnualIncome.monthlyFor(
            annual: annual,
            requestedAnnual: requested,
            requestedMonthlySalary: applicant.requestedSalary,
          ),
        );
        return;
      }
    });

    test('営業の応募者の聞き方もセーブから戻る', () {
      final board = salesBoard();
      final id = board.management.salesApplicant!.id;
      final subject = board.hiringSubjectFor(id)!;
      final done = _answerAll(board, id, _picks(subject, best: true));
      final reloaded = PublicDemoAggregate.fromJson(done.toJson());
      expect(reloaded.hiringChoicesOf(id), done.hiringChoicesOf(id));
      expect(reloaded.salesOfferChance, done.salesOfferChance);
    });
  });

  test('main の既存セーブ10件はそのまま読め、1バイトも変えずに書き戻せる（面談の記録なし）', () {
    const codec = PublicDemoSaveCodec();
    final dir = Directory('test/game/public_demo/fixtures');
    final names = [
      for (final f in dir.listSync())
        if (f is File && f.path.contains('save_main_')) f.path,
    ];
    expect(names.length, greaterThanOrEqualTo(10));
    for (final path in names) {
      final raw = File(path).readAsStringSync();
      expect(raw.contains('hiringInterviews'), isFalse, reason: path);
      final loaded = codec.decode(raw);
      expect(loaded, isNotNull, reason: path);
      expect(codec.encode(loaded!), raw, reason: path);
      expect(loaded.management.hiringInterviews, isEmpty, reason: path);
      // 面談済みの人は従来どおり全部分かる（聞き方の記録がないため）.
      for (final applicant in loaded.workflow.applicants) {
        if (!applicant.hasBeenInterviewed) continue;
        expect(loaded.hiringInterviewPending(applicant.id), isFalse);
        expect(loaded.resumeFor(applicant.id)!.salaryRoom, isNotNull);
      }
    }
  });

  test('求人から来た応募者を3問で面談し、提示で採用までつながる', () {
    // 本音を聞けた応募者なら、成功率が「高」か「中」の提示で入社が決まる.
    for (var from = 0; from < 120; from += 60) {
      final board = _applicantBoard(from: from);
      final applicant = _firstOpen(board);
      final subject = board.hiringSubjectFor(applicant.id)!;
      final done = _answerAll(board, applicant.id, _picks(subject, best: true));
      final views = done.hiringOfferViews(applicant.id);
      final view = views.firstWhere(
        (v) => v.band != PublicDemoHiringBand.low,
        orElse: () => views.last,
      );
      if (view.band == PublicDemoHiringBand.low || done.officeIsFull) continue;
      final hired = done.acceptOffer(
        applicantId: applicant.id,
        offer: done.hiringOfferFor(applicant.id, view.annualIncome)!,
        fiscalCloseId: PublicDemoFiscalCloseId.forMonth(done.state.month),
      );
      expect(
        hired.workflow.applicants.firstWhere((a) => a.id == applicant.id).stage,
        PublicDemoApplicantStage.offerAccepted,
      );
      return;
    }
  });

  // 求人の応募者生成の副作用がないこと（記録がない応募者は従来のまま）.
  test('面談していない応募者は、聞き方の記録も分かったことも持たない', () {
    final board = _applicantBoard();
    final result = board.recruit(PublicDemoRecruitmentMedium.free);
    final next = result.aggregate ?? board;
    expect(next.management.hiringInterviews, isEmpty);
  });
}
