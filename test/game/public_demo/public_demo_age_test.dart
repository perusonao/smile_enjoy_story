import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_age.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_candidate_archetype.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_candidate_generator.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';

void main() {
  test('4月に年が変わると年齢が1つ上がる', () {
    expect(PublicDemoAge.at(inYearOne: 27, month: 4), 27);
    expect(PublicDemoAge.at(inYearOne: 27, month: 15), 27); // 3月
    expect(PublicDemoAge.at(inYearOne: 27, month: 16), 28); // 2年目の4月
  });

  test('固定キャラクターの年齢', () {
    final game = PublicDemoAggregate.initial(runSeed: 1);
    expect(game.ageOfEngineer('eng-01'), 27);
    expect(game.ageOfEngineer('eng-02'), 25);
    expect(game.hiyoriAge, 24);
    expect(game.profileLineOfEngineer('eng-01'), '27歳・男性・日本');
  });

  test('生成した応募者の年齢はエンジニア歴と矛盾せず、セーブを通っても同じ', () {
    for (var seed = 0; seed < 200; seed++) {
      for (final month in [4, 17]) {
        final a = PublicDemoSeededRecruitmentGenerator.generateSlot(
          runSeed: seed,
          month: month,
          medium: PublicDemoRecruitmentMedium.free,
          slot: 0,
        );
        final age = a.ageAt(month);
        expect(age - a.experienceMonths ~/ 12, greaterThanOrEqualTo(18));
        expect(a.ageAt(month + 12), age + 1);
        final restored = PublicDemoApplicant.fromJson(a.toJson());
        expect(restored.ageAt(month), age);
      }
    }
  });

  test('名前つきの候補者は、応募してきた年の年齢が履歴書の年齢と同じ', () {
    for (final archetype in PublicDemoCandidateArchetype.all) {
      final a = archetype.toApplicant(month: 17);
      expect(a.ageAt(17), archetype.age);
      expect(a.ageAt(29), archetype.age + 1);
      expect(
        archetype.age - archetype.experienceMonths ~/ 12,
        greaterThanOrEqualTo(18),
      );
    }
  });

  test('年齢の記録がないセーブの応募者も年齢が出て、セーブの形は変わらない', () {
    final json = PublicDemoCandidateArchetype.all.first.toApplicant().toJson();
    expect(json.containsKey('ageInYearOne'), isFalse);
    final a = PublicDemoApplicant.fromJson(json);
    expect(a.ageAt(4), PublicDemoCandidateArchetype.all.first.age);
  });

  test('見立ては年齢と経歴の組み合わせで変わる', () {
    String read(int age, int months) =>
        PublicDemoCareerReading.resume(age: age, experienceMonths: months);
    expect(read(23, 0), '未経験の若手（育てる前提）');
    expect(read(34, 0), '未経験からの転身（育てる前提）');
    expect(read(27, 60), '即戦力（早くから現場）');
    expect(read(44, 168), '即戦力');
    expect(read(30, 48), 'あと一歩で即戦力');
    expect(read(25, 24), '経験浅めの若手（育てる前提）');
    expect(read(38, 24), '経験浅めの転身組（育てる前提）');
  });
}
