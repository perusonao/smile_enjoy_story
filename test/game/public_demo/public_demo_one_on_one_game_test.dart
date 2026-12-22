// 1on1ミニゲーム（Owner決定 2026-12-19）: 社員の顔と様子を見て聞き方を3択で
// 選ぶ3問。選び方で本音ゲージが増減し、社員の性格・満足度・参画先の状況で
// 正解が変わる（常に有利な聞き方はない）。ゲージが高いほど本音が分かって
// 満足度が上がり、外すと分からず、聞きすぎると負担で少し下がる.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_one_on_one_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_satisfaction.dart';

import 'test_support/public_demo_one_on_one_test_helpers.dart';

const _bands = PublicDemoTraitBand.values;

PublicDemoOneOnOneSubject _subject({
  int satisfaction = 55,
  PublicDemoOneOnOneSituation situation = PublicDemoOneOnOneSituation.working,
  PublicDemoOneOnOneComplaint complaint = PublicDemoOneOnOneComplaint.none,
  PublicDemoTraitBand sociability = PublicDemoTraitBand.medium,
  PublicDemoTraitBand patience = PublicDemoTraitBand.medium,
  PublicDemoTraitBand ambition = PublicDemoTraitBand.medium,
  bool dislikes = false,
  bool repeated = false,
}) => PublicDemoOneOnOneSubject(
  engineerId: 'eng-x',
  name: 'テスト',
  satisfaction: satisfaction,
  situation: situation,
  complaint: complaint,
  sociability: sociability,
  patience: patience,
  ambition: ambition,
  dislikesEngineering: dislikes,
  repeated: repeated,
);

/// 性格・満足度・参画先の状況を網羅した社員たち。待機中の人には、満足度の
/// 計算が必ず「待機が続いている」を理由に出すので、不満なしの待機中はない.
List<PublicDemoOneOnOneSubject> _grid() => [
  for (final sat in const [20, 45, 60, 85])
    for (final situation in PublicDemoOneOnOneSituation.values)
      for (final complaint in PublicDemoOneOnOneComplaint.values)
        if (!(situation == PublicDemoOneOnOneSituation.waiting &&
            complaint == PublicDemoOneOnOneComplaint.none))
          for (final soc in _bands)
            for (final amb in _bands)
              for (final dislikes in const [false, true])
                _subject(
                  satisfaction: sat,
                  situation: situation,
                  complaint: complaint,
                  sociability: soc,
                  ambition: amb,
                  dislikes: dislikes,
                ),
];

PublicDemoOneOnOneTopic _topicAt(int turn, int choice) =>
    PublicDemoOneOnOneGame.approachesAt(turn)[choice].topic;

void main() {
  group('ミニゲームの形', () {
    test('3問・各問3択で、3択は仕事の様子／困りごと／将来の希望が1つずつ', () {
      for (var turn = 0; turn < 3; turn++) {
        final approaches = PublicDemoOneOnOneGame.approachesAt(turn);
        expect(approaches, hasLength(3));
        expect(
          {for (final a in approaches) a.topic},
          {
            PublicDemoOneOnOneTopic.work,
            PublicDemoOneOnOneTopic.trouble,
            PublicDemoOneOnOneTopic.future,
          },
        );
      }
    });

    test('3択の並びは問いごとに変わる（ボタンの位置では選べない）', () {
      for (final topic in PublicDemoOneOnOneTopic.values) {
        final positions = {
          for (var turn = 0; turn < 3; turn++)
            PublicDemoOneOnOneGame.approachesAt(
              turn,
            ).indexWhere((a) => a.topic == topic),
        };
        expect(positions, hasLength(3));
      }
    });

    test('同じ聞き方なら毎回同じ結果（セーブには聞き方だけを残せる）', () {
      final subject = _subject(sociability: PublicDemoTraitBand.low);
      final a = PublicDemoOneOnOneGame.play(subject, [1, 0, 2]);
      final b = PublicDemoOneOnOneGame.play(subject, [1, 0, 2]);
      expect(a.gauge, b.gauge);
      expect(a.satisfactionDelta, b.satisfactionDelta);
      expect(
        [for (final t in a.turns) t.reply],
        [for (final t in b.turns) t.reply],
      );
      expect(a.revealedFacts(), b.revealedFacts());
    });

    test('3問に満たなくても結果が出る（途中でやめた1on1）', () {
      final run = PublicDemoOneOnOneGame.play(_subject(), [0]);
      expect(run.complete, isFalse);
      expect(run.turns, hasLength(1));
      expect(run.gauge, inInclusiveRange(0, 100));
    });

    test('顔と様子: 満足度が低いほど暗い表情から始まる', () {
      expect(
        _subject(satisfaction: 85).firstMood,
        PublicDemoOneOnOneMood.smile,
      );
      expect(_subject(satisfaction: 55).firstMood, PublicDemoOneOnOneMood.calm);
      expect(
        _subject(satisfaction: 40).firstMood,
        PublicDemoOneOnOneMood.puzzled,
      );
      expect(
        _subject(satisfaction: 20).firstMood,
        PublicDemoOneOnOneMood.upset,
      );
      expect(_subject(satisfaction: 20).openingLine, contains('うつむいている'));
    });
  });

  group('正解は社員しだいで変わる（常に有利な聞き方はない）', () {
    test('1問目: どの話題も「いちばん合う」社員と「いちばん合わない」社員がいる', () {
      final best = <PublicDemoOneOnOneTopic>{};
      final worst = <PublicDemoOneOnOneTopic>{};
      for (final subject in _grid()) {
        final fits = {
          for (final topic in PublicDemoOneOnOneTopic.values)
            topic: PublicDemoOneOnOneGame.fitOf(
              subject,
              topic,
              turn: 0,
              gauge: PublicDemoOneOnOneGame.startGauge,
              repeat: false,
            ),
        };
        final max = fits.values.reduce((a, b) => a > b ? a : b);
        final min = fits.values.reduce((a, b) => a < b ? a : b);
        if (max == min) continue;
        for (final e in fits.entries) {
          if (e.value == max &&
              fits.values.where((v) => v == max).length == 1) {
            best.add(e.key);
          }
          if (e.value == min &&
              fits.values.where((v) => v == min).length == 1) {
            worst.add(e.key);
          }
        }
      }
      expect(best, PublicDemoOneOnOneTopic.values.toSet());
      expect(worst, PublicDemoOneOnOneTopic.values.toSet());
    });

    test('最善の聞き方の組み合わせは社員ごとにばらける', () {
      final sequences = <String>{};
      final firstTopics = <PublicDemoOneOnOneTopic>{};
      for (final subject in _grid()) {
        final best = bestOneOnOneChoices(subject);
        sequences.add(
          [for (var t = 0; t < 3; t++) _topicAt(t, best[t]).name].join('/'),
        );
        firstTopics.add(_topicAt(0, best[0]));
      }
      expect(firstTopics, PublicDemoOneOnOneTopic.values.toSet());
      expect(sequences.length, greaterThanOrEqualTo(8));
    });

    test('決まった聞き方（毎回同じ話題の順）では、社員に合わせた聞き方に大きく負ける', () {
      final grid = _grid();
      var adaptive = 0;
      for (final subject in grid) {
        adaptive += PublicDemoOneOnOneGame.play(
          subject,
          bestOneOnOneChoices(subject),
        ).satisfactionDelta;
      }
      final adaptiveMean = adaptive / grid.length;
      // 話題の順（仕事→困りごと→希望 など全6通り＋同じ話題の繰り返し）.
      var bestFixedMean = -999.0;
      for (final order in [
        for (final a in PublicDemoOneOnOneTopic.values)
          for (final b in PublicDemoOneOnOneTopic.values)
            for (final c in PublicDemoOneOnOneTopic.values) [a, b, c],
      ]) {
        final choices = [
          for (var t = 0; t < 3; t++)
            PublicDemoOneOnOneGame.approachesAt(
              t,
            ).indexWhere((a) => a.topic == order[t]),
        ];
        var total = 0;
        for (final subject in grid) {
          total += PublicDemoOneOnOneGame.play(
            subject,
            choices,
          ).satisfactionDelta;
        }
        final mean = total / grid.length;
        if (mean > bestFixedMean) bestFixedMean = mean;
      }
      expect(
        adaptiveMean - bestFixedMean,
        greaterThan(2),
        reason: '社員に合わせた聞き方 $adaptiveMean／決まった順の最良 $bestFixedMean',
      );
    });

    test('性格・満足度・参画先の状況で、同じ話題の合い具合が変わる', () {
      int fit(PublicDemoOneOnOneSubject s, PublicDemoOneOnOneTopic t) =>
          PublicDemoOneOnOneGame.fitOf(
            s,
            t,
            turn: 0,
            gauge: PublicDemoOneOnOneGame.startGauge,
            repeat: false,
          );
      // 性格: 人見知りは、最初に深い話をされると固まる.
      expect(
        fit(
          _subject(sociability: PublicDemoTraitBand.low),
          PublicDemoOneOnOneTopic.future,
        ),
        lessThan(
          fit(
            _subject(sociability: PublicDemoTraitBand.high),
            PublicDemoOneOnOneTopic.future,
          ),
        ),
      );
      // 満足度: 不満があって満足度が低いと、困りごとを待っている.
      final unhappy = _subject(
        satisfaction: 25,
        complaint: PublicDemoOneOnOneComplaint.waiting,
        situation: PublicDemoOneOnOneSituation.waiting,
      );
      final happy = _subject(satisfaction: 85);
      expect(
        fit(unhappy, PublicDemoOneOnOneTopic.trouble),
        greaterThan(fit(happy, PublicDemoOneOnOneTopic.trouble)),
      );
      // 参画先の状況: 待機中の人に仕事の様子を聞いても話が弾まない.
      expect(
        fit(
          _subject(situation: PublicDemoOneOnOneSituation.waiting),
          PublicDemoOneOnOneTopic.work,
        ),
        lessThan(
          fit(
            _subject(situation: PublicDemoOneOnOneSituation.working),
            PublicDemoOneOnOneTopic.work,
          ),
        ),
      );
    });

    test('打ち解ける（ゲージが上がる）と、人見知りも深い話ができる', () {
      final shy = _subject(sociability: PublicDemoTraitBand.low);
      final cold = PublicDemoOneOnOneGame.fitOf(
        shy,
        PublicDemoOneOnOneTopic.future,
        turn: 1,
        gauge: 40,
        repeat: false,
      );
      final opened = PublicDemoOneOnOneGame.fitOf(
        shy,
        PublicDemoOneOnOneTopic.future,
        turn: 1,
        gauge: 70,
        repeat: false,
      );
      expect(opened, greaterThan(cold));
    });
  });

  group('ゲージ・本音・満足度', () {
    test('合う聞き方を続けるほどゲージが上がり、満足度の増分が従来と同じ最大になる', () {
      final subject = _subject(
        satisfaction: 25,
        situation: PublicDemoOneOnOneSituation.waiting,
        complaint: PublicDemoOneOnOneComplaint.waiting,
        ambition: PublicDemoTraitBand.high,
        dislikes: true,
      );
      final run = PublicDemoOneOnOneGame.play(
        subject,
        bestOneOnOneChoices(subject),
      );
      expect(run.gauge, greaterThanOrEqualTo(80));
      expect(
        run.satisfactionDelta,
        PublicDemoSatisfaction.oneOnOneDelta,
        reason: '満点でも従来の固定の増分を超えない',
      );
    });

    test('どんな社員・どんな聞き方でも、従来の固定の増分を超えない', () {
      for (final subject in _grid()) {
        for (final repeated in const [false, true]) {
          final s = _subject(
            satisfaction: subject.satisfaction,
            situation: subject.situation,
            complaint: subject.complaint,
            sociability: subject.sociability,
            ambition: subject.ambition,
            dislikes: subject.dislikesEngineering,
            repeated: repeated,
          );
          final max = repeated
              ? PublicDemoSatisfaction.repeatedOneOnOneDelta
              : PublicDemoSatisfaction.oneOnOneDelta;
          expect(
            PublicDemoOneOnOneGame.play(
              s,
              bestOneOnOneChoices(s),
            ).satisfactionDelta,
            lessThanOrEqualTo(max),
          );
        }
      }
    });

    test('ゲージの段階ごとに満足度の増分が増える', () {
      expect(PublicDemoOneOnOneGame.gainPercentOf(100), 100);
      expect(PublicDemoOneOnOneGame.gainPercentOf(90), 100);
      expect(PublicDemoOneOnOneGame.gainPercentOf(80), 75);
      expect(PublicDemoOneOnOneGame.gainPercentOf(65), 50);
      expect(PublicDemoOneOnOneGame.gainPercentOf(50), 25);
      expect(PublicDemoOneOnOneGame.gainPercentOf(40), 0);
      expect(PublicDemoOneOnOneGame.gainPercentOf(10), 0);
    });

    test('ゲージが高いほど、分かる本音（パラメータ・不満・希望）が増える', () {
      final subject = _subject(
        satisfaction: 30,
        complaint: PublicDemoOneOnOneComplaint.underused,
        ambition: PublicDemoTraitBand.high,
        dislikes: true,
      );
      final best = PublicDemoOneOnOneGame.play(
        subject,
        bestOneOnOneChoices(subject),
      );
      final worst = PublicDemoOneOnOneGame.play(
        subject,
        worstOneOnOneChoices(subject),
      );
      expect(best.gauge, greaterThan(worst.gauge));
      expect(
        best.revealedFacts().length,
        greaterThan(worst.revealedFacts().length),
      );
      final facts = best.revealedFacts().join('／');
      expect(facts, contains('向上心'));
      expect(facts, contains('不満：'));
      expect(facts, contains('希望：'));
      expect(facts, contains('本音：'));
      expect(best.knowsFeelings, isTrue);
    });

    test('外すと情報なし（分からないまま）で、満足度は上がらない', () {
      for (final subject in _grid()) {
        final worst = PublicDemoOneOnOneGame.play(
          subject,
          worstOneOnOneChoices(subject),
        );
        expect(worst.satisfactionDelta, lessThanOrEqualTo(0));
      }
      final subject = _subject(
        satisfaction: 85,
        sociability: PublicDemoTraitBand.low,
      );
      final run = PublicDemoOneOnOneGame.play(
        subject,
        leastRevealedOneOnOneChoices(subject),
      );
      expect(run.revealedFacts(), isEmpty);
      expect(run.unknownNote, isNotNull);
      expect(run.satisfactionDelta, lessThanOrEqualTo(0));
    });

    test('聞きすぎる（外す・同じ話題を聞き直す）と負担で、満足度が少し下がる', () {
      final subject = _subject(satisfaction: 85);
      // 同じ話題を3回聞く.
      final work = [
        for (var t = 0; t < 3; t++)
          PublicDemoOneOnOneGame.approachesAt(
            t,
          ).indexWhere((a) => a.topic == PublicDemoOneOnOneTopic.work),
      ];
      final run = PublicDemoOneOnOneGame.play(subject, work);
      expect(run.turns.where((t) => t.repeat), hasLength(2));
      expect(run.burdened, isTrue);
      expect(run.satisfactionDelta, lessThan(0));
      expect(
        run.satisfactionDelta,
        greaterThanOrEqualTo(-PublicDemoOneOnOneGame.burdenPenalty),
        reason: '少し下がるだけ',
      );
      expect(run.turns.last.reply, contains('さっきも'));
    });

    test('どんな社員にも、うまく聞けば満足度が上がる聞き方がある', () {
      for (final subject in _grid()) {
        expect(
          PublicDemoOneOnOneGame.play(
            subject,
            bestOneOnOneChoices(subject),
          ).satisfactionDelta,
          greaterThan(0),
          reason:
              '${subject.situation.name}/${subject.complaint.name}/満足度${subject.satisfaction}',
        );
      }
    });

    test('ちゃんと聞けた1on1は負担にならない', () {
      final subject = _subject(
        satisfaction: 25,
        situation: PublicDemoOneOnOneSituation.waiting,
        complaint: PublicDemoOneOnOneComplaint.waiting,
      );
      final run = PublicDemoOneOnOneGame.play(
        subject,
        bestOneOnOneChoices(subject),
      );
      expect(run.burdened, isFalse);
      expect(run.satisfactionDelta, greaterThan(0));
    });

    test('先月も1on1をした人は、増分が小さい（従来どおり）', () {
      final subject = _subject(
        satisfaction: 25,
        situation: PublicDemoOneOnOneSituation.waiting,
        complaint: PublicDemoOneOnOneComplaint.waiting,
        repeated: true,
      );
      final run = PublicDemoOneOnOneGame.play(
        subject,
        bestOneOnOneChoices(subject),
      );
      expect(
        run.satisfactionDelta,
        lessThanOrEqualTo(PublicDemoSatisfaction.repeatedOneOnOneDelta),
      );
    });

    test('適当に聞くと平均は従来の固定の増分より低い（満足度のインフレなし）', () {
      final grid = _grid();
      var total = 0;
      var count = 0;
      for (final subject in grid) {
        for (var a = 0; a < 3; a++) {
          for (var b = 0; b < 3; b++) {
            for (var c = 0; c < 3; c++) {
              total += PublicDemoOneOnOneGame.play(subject, [
                a,
                b,
                c,
              ]).satisfactionDelta;
              count++;
            }
          }
        }
      }
      expect(total / count, lessThan(PublicDemoSatisfaction.oneOnOneDelta - 3));
    });
  });

  group('不満と希望', () {
    test('不満は満足度の計算の理由から決まる（待機・単価・持て余し・給与・客先）', () {
      PublicDemoOneOnOneComplaint of(List<String> r, {bool client = false}) =>
          PublicDemoOneOnOneGame.complaintOf(r, clientRelationLow: client);
      expect(
        of([PublicDemoSatisfaction.reasonWaiting]),
        PublicDemoOneOnOneComplaint.waiting,
      );
      expect(
        of([PublicDemoSatisfaction.reasonRateUnderpaid]),
        PublicDemoOneOnOneComplaint.underpaidRate,
      );
      expect(
        of([PublicDemoSatisfaction.reasonUnderused]),
        PublicDemoOneOnOneComplaint.underused,
      );
      expect(
        of([PublicDemoSatisfaction.reasonBelowMarket]),
        PublicDemoOneOnOneComplaint.lowSalary,
      );
      expect(
        of(const [], client: true),
        PublicDemoOneOnOneComplaint.clientRelation,
      );
      expect(of(['案件で力を発揮']), PublicDemoOneOnOneComplaint.none);
    });

    test('希望は本音・不満・向上心から決まる', () {
      PublicDemoOneOnOneHope hope(PublicDemoOneOnOneSubject s) =>
          PublicDemoOneOnOneGame.hopeOf(s);
      expect(
        hope(_subject(dislikes: true)),
        PublicDemoOneOnOneHope.leaveEngineering,
      );
      expect(
        hope(_subject(complaint: PublicDemoOneOnOneComplaint.lowSalary)),
        PublicDemoOneOnOneHope.raise,
      );
      expect(
        hope(_subject(ambition: PublicDemoTraitBand.high)),
        PublicDemoOneOnOneHope.grow,
      );
      expect(
        hope(_subject(ambition: PublicDemoTraitBand.low)),
        PublicDemoOneOnOneHope.stable,
      );
    });
  });

  group('保存形式', () {
    test('記録は「聞き方:増減」で往復できる', () {
      const record = PublicDemoOneOnOneRecord([0, 2, 1], -3);
      expect(record.encode(), '021:-3');
      final back = PublicDemoOneOnOneRecord.decode('021:-3')!;
      expect(back.choices, [0, 2, 1]);
      expect(back.delta, -3);
      expect(PublicDemoOneOnOneRecord.decode('9:1'), isNull);
      expect(PublicDemoOneOnOneRecord.decode('0123:1'), isNull);
      expect(PublicDemoOneOnOneRecord.decode('012'), isNull);
      expect(PublicDemoOneOnOneRecord.decode(null), isNull);
    });
  });

  group('集約: 行動1・再開・満足度・セーブ', () {
    PublicDemoAggregate may() => PublicDemoAggregate.initial().closeApril(
      monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
    );

    test('最初の1問で行動を1つ使い、2問目以降は使わない（月1回）', () {
      final start = may();
      final turns = start.state.salesRemaining;
      expect(start.canPlayOneOnOne('eng-01'), isTrue);
      expect(start.oneOnOneStarted('eng-01'), isFalse);
      // 画面を開いただけ（0問）では何も使わない.
      expect(start.state.salesRemaining, turns);

      final one = start.answerOneOnOneQuestion('eng-01', 0);
      expect(one.state.salesRemaining, turns - 1);
      expect(one.management.hadOneOnOne('eng-01', 5), isTrue);
      expect(one.oneOnOnePending('eng-01'), isTrue);

      final two = one.answerOneOnOneQuestion('eng-01', 1);
      final three = two.answerOneOnOneQuestion('eng-01', 2);
      expect(two.state.salesRemaining, turns - 1);
      expect(three.state.salesRemaining, turns - 1);
      expect(three.oneOnOneComplete('eng-01'), isTrue);
      expect(three.oneOnOnePending('eng-01'), isFalse);
      // 4問目と、同じ月の2回目は始められない.
      expect(
        identical(three.answerOneOnOneQuestion('eng-01', 0), three),
        isTrue,
      );
      expect(three.canPlayOneOnOne('eng-01'), isFalse);
    });

    test('行動が残っていないと始められない（途中の続きは行動なしで続けられる）', () {
      final started = may().answerOneOnOneQuestion('eng-01', 0);
      // この月の行動を使い切った盤面.
      final json = started.toJson();
      final stateJson = Map<String, dynamic>.from(json['state'] as Map);
      stateJson['salesUsed'] = started.state.salesCapacity;
      final a = PublicDemoAggregate.fromJson({...json, 'state': stateJson});
      expect(a.state.salesRemaining, 0);
      expect(a.canPlayOneOnOne('eng-02'), isFalse);
      expect(identical(a.answerOneOnOneQuestion('eng-02', 0), a), isTrue);
      // eng-01 は途中なので、行動0でも続きから答えられる.
      expect(a.oneOnOnePending('eng-01'), isTrue);
      final next = a.answerOneOnOneQuestion('eng-01', 1);
      expect(identical(next, a), isFalse);
      expect(next.state.salesRemaining, 0);
    });

    test('4月（満足度の変動が始まる前）は始められない', () {
      final april = PublicDemoAggregate.initial();
      expect(april.canPlayOneOnOne('eng-01'), isFalse);
      expect(
        identical(april.answerOneOnOneQuestion('eng-01', 0), april),
        isTrue,
      );
    });

    test('社員でない id は始められない', () {
      final start = may();
      expect(start.oneOnOneSubjectFor('nobody'), isNull);
      expect(
        identical(start.answerOneOnOneQuestion('nobody', 0), start),
        isTrue,
      );
    });

    test('記録の増減が月末の満足度に入る（固定の増分ではない）', () {
      var a = may();
      final subject = a.oneOnOneSubjectFor('eng-01')!;
      final choices = bestOneOnOneChoices(subject);
      for (final c in choices) {
        a = a.answerOneOnOneQuestion('eng-01', c);
      }
      final expected = PublicDemoOneOnOneGame.play(subject, choices);
      expect(a.oneOnOneRecordOf('eng-01')!.delta, expected.satisfactionDelta);
      final monthly = PublicDemoSatisfaction.monthlyDeltaFor(
        state: a.state,
        workflow: a.workflow,
        engineerId: 'eng-01',
        month: 5,
        summerBonusPaidThisMonth: false,
      );
      final without = PublicDemoSatisfaction.monthlyDeltaFor(
        state: may().state,
        workflow: may().workflow,
        engineerId: 'eng-01',
        month: 5,
        summerBonusPaidThisMonth: false,
      );
      expect(monthly.delta - without.delta, expected.satisfactionDelta);
    });

    test('外した1on1は満足度が上がらない／聞きすぎると少し下がる', () {
      var a = may();
      final subject = a.oneOnOneSubjectFor('eng-01')!;
      for (final c in worstOneOnOneChoices(subject)) {
        a = a.answerOneOnOneQuestion('eng-01', c);
      }
      final record = a.oneOnOneRecordOf('eng-01')!;
      expect(record.delta, lessThanOrEqualTo(0));
      expect(record.delta, greaterThanOrEqualTo(-3));
    });

    test('途中でやめても、そこまでの結果が記録に残り、続きから再開できる', () {
      var a = may();
      a = a.answerOneOnOneQuestion('eng-01', 0);
      final saved = const PublicDemoSaveCodec().decode(
        const PublicDemoSaveCodec().encode(a),
      )!;
      expect(saved.oneOnOnePending('eng-01'), isTrue);
      expect(saved.oneOnOneRecordOf('eng-01')!.choices, [0]);
      final done = saved
          .answerOneOnOneQuestion('eng-01', 1)
          .answerOneOnOneQuestion('eng-01', 2);
      expect(done.oneOnOneComplete('eng-01'), isTrue);
    });

    test('分かったことは社員パラメータの「分かったこと」へ渡る', () {
      var a = may();
      final subject = a.oneOnOneSubjectFor('eng-01')!;
      expect(a.traitKnowledgeOf('eng-01').knowsFeelings, isFalse);
      final choices = bestOneOnOneChoices(subject);
      for (final c in choices) {
        a = a.answerOneOnOneQuestion('eng-01', c);
      }
      final run = PublicDemoOneOnOneGame.play(subject, choices);
      final known = a.traitKnowledgeOf('eng-01');
      expect(
        known.knowsFeelings,
        run.knowsFeelings,
        reason: '将来の希望がはっきり聞けたときだけ、本音が分かる',
      );
      for (final turn in run.turns) {
        if (turn.clarity == PublicDemoOneOnOneClarity.clear &&
            turn.topic == PublicDemoOneOnOneTopic.work) {
          expect(known.knowsClearly(PublicDemoTrait.patience), isTrue);
        }
        if (turn.clarity == PublicDemoOneOnOneClarity.clear &&
            turn.topic == PublicDemoOneOnOneTopic.future) {
          expect(known.knowsClearly(PublicDemoTrait.ambition), isTrue);
        }
      }
    });

    test('外すと、パラメータは分からないまま', () {
      var a = may();
      final subject = a.oneOnOneSubjectFor('eng-01')!;
      for (final c in leastRevealedOneOnOneChoices(subject)) {
        a = a.answerOneOnOneQuestion('eng-01', c);
      }
      expect(a.traitKnowledgeOf('eng-01').knowsFeelings, isFalse);
      expect(
        a.traitKnowledgeOf('eng-01').clarityOf(PublicDemoTrait.ambition),
        isNull,
      );
    });

    test('セーブ: 記録は往復し、何もなければ鍵を書かない', () {
      final empty = may();
      expect(empty.management.toJson().containsKey('oneOnOneGames'), isFalse);
      var a = empty;
      for (final c in const [0, 1, 2]) {
        a = a.answerOneOnOneQuestion('eng-01', c);
      }
      final json = a.management.toJson();
      expect(json['oneOnOneGames'], isA<Map>());
      final back = const PublicDemoSaveCodec().decode(
        const PublicDemoSaveCodec().encode(a),
      )!;
      expect(
        back.oneOnOneRecordOf('eng-01')!.encode(),
        a.oneOnOneRecordOf('eng-01')!.encode(),
      );
      expect(back.oneOnOneComplete('eng-01'), isTrue);
    });

    test('壊れた1on1の記録は読み込みで弾く', () {
      expect(
        () => PublicDemoManagementState.fromJson({
          'oneOnOneGames': {'5:eng-01': 'xyz'},
        }),
        throwsFormatException,
      );
      expect(
        () => PublicDemoManagementState.fromJson({'oneOnOneGames': 3}),
        throwsFormatException,
      );
    });

    test('従来の1on1（固定の増分）は、記録がなければそのまま', () {
      final a = may().holdOneOnOne('eng-01');
      expect(a.management.hadOneOnOne('eng-01', 5), isTrue);
      expect(a.oneOnOneRecordOf('eng-01'), isNull);
      final monthly = PublicDemoSatisfaction.monthlyDeltaFor(
        state: a.state,
        workflow: a.workflow,
        engineerId: 'eng-01',
        month: 5,
        summerBonusPaidThisMonth: false,
      );
      final base = PublicDemoSatisfaction.monthlyDeltaFor(
        state: may().state,
        workflow: may().workflow,
        engineerId: 'eng-01',
        month: 5,
        summerBonusPaidThisMonth: false,
      );
      expect(monthly.delta - base.delta, PublicDemoSatisfaction.oneOnOneDelta);
    });
  });
}
