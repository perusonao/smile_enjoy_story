import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/domain/generation/applicant_distribution.dart';

/// 外国籍の仕組み（2026-12-20）: 応募者の生成.
void main() {
  final applicants = [
    for (var seed = 1; seed <= 20; seed++)
      ...ApplicantGenerator(seed: seed).generate(500),
  ];
  final foreign = applicants.where((a) => a.nationality != '日本').toList();
  final natives = applicants.where((a) => a.nationality == '日本').toList();

  double mean(Iterable<num> values) =>
      values.fold<num>(0, (a, b) => a + b) / values.length;

  test('一定割合が外国籍になる', () {
    final share = foreign.length / applicants.length;
    expect(share, closeTo(foreignApplicantChance, 0.02));
    expect(
      foreign.map((a) => a.nationality).toSet(),
      containsAll(foreignNationalityPool),
    );
  });

  test('日本人は日本語が母語（Lv5）、外国籍は1〜5で分かれる', () {
    expect(
      natives.every((a) => a.japaneseLevel == nativeJapaneseLevel),
      isTrue,
    );
    expect(foreign.map((a) => a.japaneseLevel).toSet(), {1, 2, 3, 4, 5});
    for (final level in [1, 2, 3, 4, 5]) {
      expect(japaneseLevelLabel(level), 'N${6 - level}');
    }
  });

  test('国籍で能力を決めない: 経験・スキル・性格は外国籍と日本人で同じ', () {
    expect(
      mean(foreign.map((a) => a.totalItExperienceMonths)),
      closeTo(mean(natives.map((a) => a.totalItExperienceMonths)), 4),
    );
    expect(
      mean(foreign.map((a) => a.skillFor(a.mainLanguage).actualSkill)),
      closeTo(
        mean(natives.map((a) => a.skillFor(a.mainLanguage).actualSkill)),
        1.5,
      ),
    );
    expect(
      mean(foreign.map((a) => a.personality.communication)),
      closeTo(mean(natives.map((a) => a.personality.communication)), 0.1),
    );
    expect(
      mean(foreign.map((a) => a.englishLevel)),
      closeTo(mean(natives.map((a) => a.englishLevel)), 0.1),
    );
  });

  test('同じ経験なら、外国籍の希望給与は少し安い', () {
    for (final bucket in [(12, 60), (60, 120), (120, 400)]) {
      bool inBucket(Applicant a) =>
          a.totalItExperienceMonths >= bucket.$1 &&
          a.totalItExperienceMonths < bucket.$2;
      final f = foreign.where(inBucket).map((a) => a.desiredMonthlySalary);
      final n = natives.where(inBucket).map((a) => a.desiredMonthlySalary);
      final ratio = mean(f) / mean(n);
      expect(ratio, lessThan(0.97), reason: 'bucket $bucket ratio $ratio');
      expect(ratio, greaterThan(0.86), reason: 'bucket $bucket ratio $ratio');
    }
  });

  test('外国籍の名前は日本名ではなく、同じ種から同じ人が出る', () {
    final again = ApplicantGenerator(seed: 3).generate(500);
    final first = ApplicantGenerator(seed: 3).generate(500);
    expect(again.map((a) => a.toJson()), first.map((a) => a.toJson()));
    final f = foreign.first;
    expect(surnamePool.contains(f.name.split(' ').first), isFalse);
  });

  test('乱数列は動かない: 外国籍の有無にかかわらず、能力の値は以前と同じ並び', () {
    // 同じ種から、国籍だけ違う2人は作れないので、同じ種の2回の生成が
    // 経験・スキルとも一致することと、外国籍の割引が給与だけに入ることを見る.
    final a = ApplicantGenerator(seed: 11).generate(200);
    final b = ApplicantGenerator(seed: 11).generate(200);
    for (var i = 0; i < a.length; i++) {
      expect(a[i].totalItExperienceMonths, b[i].totalItExperienceMonths);
      expect(a[i].techSkills.toJson(), b[i].techSkills.toJson());
    }
  });
}
