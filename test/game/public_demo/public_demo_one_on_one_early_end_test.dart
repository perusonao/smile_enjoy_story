// 2026-12-20 テストプレイ: 1on1は途中で終えられる。常に有利な終え方はなく、
// 古いセーブの記録（「012:9」）もそのまま読める.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_one_on_one_game.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';

PublicDemoOneOnOneSubject _subject({
  int satisfaction = 55,
  PublicDemoOneOnOneSituation situation = PublicDemoOneOnOneSituation.working,
  PublicDemoOneOnOneComplaint complaint = PublicDemoOneOnOneComplaint.none,
  PublicDemoTraitBand ambition = PublicDemoTraitBand.medium,
  bool dislikes = false,
}) => PublicDemoOneOnOneSubject(
  engineerId: 'eng-x',
  name: 'テスト',
  satisfaction: satisfaction,
  situation: situation,
  complaint: complaint,
  sociability: PublicDemoTraitBand.medium,
  patience: PublicDemoTraitBand.medium,
  ambition: ambition,
  dislikesEngineering: dislikes,
);

void main() {
  group('記録の保存形式（古いセーブとの互換）', () {
    test('古い記録「012:9」はそのまま読める（終えていない）', () {
      final old = PublicDemoOneOnOneRecord.decode('012:9')!;
      expect(old.choices, [0, 1, 2]);
      expect(old.delta, 9);
      expect(old.ended, isFalse);
      expect(old.encode(), '012:9');
    });

    test('途中で終えた記録は「01e:3」で往復できる', () {
      const record = PublicDemoOneOnOneRecord([0, 1], 3, ended: true);
      expect(record.encode(), '01e:3');
      final back = PublicDemoOneOnOneRecord.decode('01e:3')!;
      expect(back.choices, [0, 1]);
      expect(back.delta, 3);
      expect(back.ended, isTrue);
      expect(PublicDemoOneOnOneRecord.decode('e:3'), isNull);
    });
  });

  group('常に有利な終え方はない', () {
    test('1問で終えたほうが良い人も、続けたほうが良い人もいる', () {
      var endBetter = false;
      var continueBetter = false;
      for (final sat in const [20, 45, 60, 85]) {
        for (final situation in PublicDemoOneOnOneSituation.values) {
          for (final complaint in PublicDemoOneOnOneComplaint.values) {
            for (final dislikes in const [false, true]) {
              final subject = _subject(
                satisfaction: sat,
                situation: situation,
                complaint: complaint,
                dislikes: dislikes,
              );
              for (var first = 0; first < 3; first++) {
                final ended = PublicDemoOneOnOneGame.play(subject, [
                  first,
                ], ended: true);
                for (var second = 0; second < 3; second++) {
                  for (var third = 0; third < 3; third++) {
                    final full = PublicDemoOneOnOneGame.play(subject, [
                      first,
                      second,
                      third,
                    ]);
                    if (ended.satisfactionDelta > full.satisfactionDelta) {
                      endBetter = true;
                    }
                    if (full.satisfactionDelta > ended.satisfactionDelta) {
                      continueBetter = true;
                    }
                  }
                }
              }
            }
          }
        }
      }
      expect(endBetter, isTrue);
      expect(continueBetter, isTrue);
    });

    test('途中で終えても、従来の固定の増分は超えない', () {
      final subject = _subject();
      for (var a = 0; a < 3; a++) {
        final run = PublicDemoOneOnOneGame.play(subject, [a], ended: true);
        expect(run.complete, isTrue);
        expect(run.satisfactionDelta, lessThanOrEqualTo(10));
      }
    });
  });

  group('集約: 途中で終える', () {
    PublicDemoAggregate may() => PublicDemoAggregate.initial().closeApril(
      monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
    );

    test('1問聞いたあとなら終えられ、行動は増えず、再開もできない', () {
      final started = may().answerOneOnOneQuestion('eng-01', 0);
      final remaining = started.state.salesRemaining;
      expect(started.oneOnOnePending('eng-01'), isTrue);
      final ended = started.endOneOnOneEarly('eng-01');
      expect(ended.state.salesRemaining, remaining);
      expect(ended.oneOnOneComplete('eng-01'), isTrue);
      expect(ended.oneOnOnePending('eng-01'), isFalse);
      expect(ended.oneOnOneRecordOf('eng-01')!.ended, isTrue);
      expect(
        identical(ended.answerOneOnOneQuestion('eng-01', 1), ended),
        isTrue,
      );
      expect(identical(ended.endOneOnOneEarly('eng-01'), ended), isTrue);
    });

    test('0問では終えられない', () {
      final start = may();
      expect(identical(start.endOneOnOneEarly('eng-01'), start), isTrue);
    });

    test('終えた記録の増減が月末の満足度に入り、セーブを往復できる', () {
      final ended = may()
          .answerOneOnOneQuestion('eng-01', 0)
          .endOneOnOneEarly('eng-01');
      final saved = const PublicDemoSaveCodec().decode(
        const PublicDemoSaveCodec().encode(ended),
      )!;
      expect(saved.oneOnOneRecordOf('eng-01')!.ended, isTrue);
      expect(saved.oneOnOneRecordOf('eng-01')!.choices.length, 1);
      expect(saved.oneOnOneComplete('eng-01'), isTrue);
    });
  });

  group('1on1できない理由', () {
    PublicDemoAggregate may() => PublicDemoAggregate.initial().closeApril(
      monthlyExpenses: PublicDemoSalary.baselineMonthlyExpenses,
    );

    test('話していなければ「今月はもう話した」とは言わない', () {
      expect(
        PublicDemoAggregate.initial().oneOnOneBlockReason('eng-01'),
        '1on1は5月から',
      );
      expect(may().oneOnOneBlockReason('eng-01'), isNull);
      expect(may().oneOnOneBlockReason('nobody'), contains('入社前'));
    });

    test('話したあとだけ「今月はもう話した」', () {
      var a = may();
      for (var i = 0; i < 3; i++) {
        a = a.answerOneOnOneQuestion('eng-01', i);
      }
      expect(a.oneOnOneBlockReason('eng-01'), '今月はもう話した');
      // 同席（面談）は1on1の記録に入らない.
      expect(may().management.hadOneOnOne('eng-01', 5), isFalse);
    });
  });
}
