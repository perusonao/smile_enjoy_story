// 年齢は合否・能力・給与に直接影響しない（Owner指示）: 年齢だけを変えても
// 結果が変わらないことを固定する（生成器と本編の採用）.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/game/game.dart';

/// [a] の年齢だけを [age] にした同じ人.
Applicant _aged(Applicant a, int age) =>
    Applicant.fromJson({...a.toJson(), 'age': age});

Map<String, dynamic> _withoutAge(Applicant a) => a.toJson()..remove('age');

/// JSON のどこにある年齢も取り除く.
Object? _stripAge(Object? json) => switch (json) {
  Map() => {
    for (final e in json.entries)
      if (e.key != 'age') e.key: _stripAge(e.value),
  },
  List() => [for (final v in json) _stripAge(v)],
  _ => json,
};

Map<ApplicantType, IntRange> _shifted(int years) => {
  for (final e in ageRangeByType.entries)
    e.key: IntRange(e.value.min + years, e.value.max + years),
};

void main() {
  test('年齢の抽選だけをずらしても、能力・経歴・希望給与は同じ', () {
    final base = ApplicantGenerator(seed: 42).generate(3000);
    for (final years in [-4, 10, 25]) {
      final other = ApplicantGenerator(
        seed: 42,
        ageRanges: _shifted(years),
      ).generate(3000);
      for (var i = 0; i < base.length; i++) {
        expect(
          _withoutAge(other[i]),
          _withoutAge(base[i]),
          reason: '$years年ずらした ${base[i].id}',
        );
      }
    }
  });

  test('エンジニア歴は年齢で打ち切らず、表示する年齢を経歴に合わせる', () {
    final applicants = ApplicantGenerator(seed: 42).generate(3000);
    var beyondTheOldCap = 0;
    for (var i = 0; i < applicants.length; i++) {
      final a = applicants[i];
      expect(
        a.age,
        greaterThanOrEqualTo(20 + (a.totalItExperienceMonths / 12).ceil()),
      );
      expect(a.age, lessThanOrEqualTo(ageRangeByType[a.type]!.max));
    }
    // 以前の規則なら打ち切られていた経歴（抽選した年齢−20年超）も出る.
    final legacy = ApplicantGenerator(
      seed: 42,
      legacyAgeCappedExperience: true,
    ).generate(3000);
    for (var i = 0; i < applicants.length; i++) {
      if (applicants[i].totalItExperienceMonths >
          (legacy[i].age - 20) * 12) {
        beyondTheOldCap++;
      }
    }
    expect(beyondTheOldCap, greaterThan(0));
  });

  test('どの求人媒体でも、年齢を入れ替えて選ばれる人は変わらない', () {
    final batch = ApplicantGenerator(seed: 9).generate(16);
    final swapped = [
      for (var i = 0; i < batch.length; i++)
        _aged(batch[i], batch[batch.length - 1 - i].age),
    ];
    for (final media in RecruitmentMediaType.values) {
      expect(
        RecruitmentEngine.rankForMedia(media, swapped).map((a) => a.id),
        RecruitmentEngine.rankForMedia(media, batch).map((a) => a.id),
        reason: media.name,
      );
    }
  });

  test('本編の面接・内定・入社は、年齢だけ違っても同じ結果', () {
    var joined = 0;
    var declined = 0;
    for (var seed = 0; seed < 30; seed++) {
      final applicant = ApplicantGenerator(seed: seed).generate(1).single;

      GameState play(int age) {
        final start = GameEngine.newGame(seed: seed);
        var s = start.copyWith(
          applicants: [
            ApplicantEntry(
              applicant: _aged(applicant, age),
              appearedWeek: start.week,
              source: RecruitmentMediaType.freeWork,
            ),
          ],
        );
        s = GameEngine.interviewApplicant(s, applicant.id);
        for (final q in InterviewQuestionCategory.values.take(3)) {
          s = GameEngine.askRecruitmentQuestion(s, applicant.id, q);
        }
        s = GameEngine.answerRecruitmentReverseQuestion(s, applicant.id, 0);
        s = GameEngine.completeRecruitmentInterview(
          s,
          applicant.id,
          InterviewOutcome.hired,
        );
        return GameEngine.hireApplicant(s, applicant.id);
      }

      final young = play(22);
      final old = play(60);
      expect(
        _stripAge(old.toJson()),
        _stripAge(young.toJson()),
        reason: 'seed $seed',
      );
      young.pendingHires.isEmpty ? declined++ : joined++;
    }
    expect(joined, greaterThan(0));
    expect(declined, greaterThan(0));
  });
}
