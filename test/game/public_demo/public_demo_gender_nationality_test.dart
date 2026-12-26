import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_candidate_archetype.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_candidate_generator.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_applicant.dart';
import 'package:smile_enjoy_story/ui/asset_paths.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_portraits.dart';

/// 性別と国籍（Owner決定 2026-12-26）.
void main() {
  setUp(PublicDemoPortraits.forgetNamesForTesting);

  final female = {
    for (final key in PublicDemoPortraits.femaleCandidateKeys)
      AssetPaths.candidatePortraits[key],
  };
  final male = {
    for (final key in PublicDemoPortraits.maleCandidateKeys)
      AssetPaths.candidatePortraits[key],
  };

  test('名前の一覧の下の名前は、男性か女性のどちらか一方にある', () {
    final pools = [
      ...givenNamePool,
      for (final pool in foreignNamePools.values) ...pool.givenNames,
      for (final name in PublicDemoSalesApplicant.names) name.split(' ').last,
    ];
    for (final given in pools) {
      expect(
        femaleGivenNamesAll.contains(given) ^ maleGivenNamesAll.contains(given),
        isTrue,
        reason: given,
      );
    }
  });

  test('生成応募者: 性別と名前と顔の絵がそろう', () {
    for (var seed = 0; seed < 100; seed++) {
      for (final a in PublicDemoSeededRecruitmentGenerator.generate(
        runSeed: seed,
        month: 5,
        medium: PublicDemoRecruitmentMedium.engineer,
        count: 3,
      )) {
        expect(a.gender, genderOfPersonName(a.name), reason: a.name);
        PublicDemoPortraits.rememberNames({a.id: a.name});
        PublicDemoPortraits.rememberGenders({a.id: a.effectiveGender});
        expect(
          a.gender == Gender.female ? female : male,
          contains(PublicDemoPortraits.forPersonId(a.id)),
          reason: a.name,
        );
      }
    }
  });

  test('名前つき候補者: 性別と専用の絵がそろう', () {
    for (final a in PublicDemoCandidateArchetype.all) {
      final portrait = AssetPaths.candidatePortraits[a.key];
      expect(
        a.gender == Gender.female ? female : male,
        contains(portrait),
        reason: a.name,
      );
      expect(a.toApplicant().effectiveGender, a.gender);
    }
  });

  test('生成した名前つき枠にも、性別に合う顔の絵がある', () {
    for (var variant = 0; variant < 40; variant++) {
      final a = PublicDemoCandidateArchetype.generatedFromKey(
        'gen-5-boaster-$variant',
      )!;
      PublicDemoPortraits.rememberNames({a.applicantId: a.name});
      expect(a.gender, genderOfPersonName(a.name));
      expect(
        a.gender == Gender.female ? female : male,
        contains(PublicDemoPortraits.forPersonId(a.applicantId)),
      );
    }
  });

  test('固定キャラ: 佐藤 健は男性、鈴木 葵は女性、国籍は日本', () {
    final game = PublicDemoAggregate.initial();
    expect(game.profileLineOfEngineer('eng-01'), '27歳・男性・日本');
    expect(game.profileLineOfEngineer('eng-02'), '25歳・女性・日本');
  });

  test('性別は保存して読める。前のセーブ（性別・国籍なし）も読める', () {
    final a = PublicDemoSeededRecruitmentGenerator.generate(
      runSeed: 1,
      month: 5,
      medium: PublicDemoRecruitmentMedium.engineer,
      count: 1,
    ).single;
    final json = a.toJson();
    expect(json['gender'], a.gender!.jsonValue);
    expect(PublicDemoApplicant.fromJson(json).gender, a.gender);

    final old = Map<String, dynamic>.of(json)
      ..remove('gender')
      ..remove('nationality')
      ..remove('japaneseLevel')
      ..remove('englishLevel');
    final restored = PublicDemoApplicant.fromJson(old);
    expect(restored.gender, isNull);
    expect(restored.effectiveGender, a.gender);
    expect(restored.effectiveNationality, '日本');
    expect(restored.toJson().containsKey('gender'), isFalse);
  });

  test('前のセーブの「森下 誠」も、顔の絵と同じ女性になる', () {
    const old = PublicDemoApplicant(
      id: 'archetype-craftsman',
      name: '森下 誠',
      resumeSummary: '',
      interviewScore: 50,
      acceptanceScore: 50,
      salesSkillFit: 50,
    );
    expect(old.effectiveGender, Gender.female);
  });

  test('外国籍は国籍と日本語レベルが一行に出る', () {
    const a = PublicDemoApplicant(
      id: 'x',
      name: 'グエン ティ・ラン',
      resumeSummary: '',
      interviewScore: 50,
      acceptanceScore: 50,
      salesSkillFit: 50,
      nationality: 'ベトナム',
      japaneseLevel: 3,
    );
    expect(a.profileLine, '女性・ベトナム（日本語N3）');
  });
}
