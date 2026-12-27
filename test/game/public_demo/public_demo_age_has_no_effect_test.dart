// 年齢は合否・能力・給与に直接影響しない（Owner指示）: Public Demo の採用を
// 年齢だけ変えて通し、結果が同じで、伸びしろの表示は残ることを固定する.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_candidate_generator.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_work_style.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 5月に求人を出して応募者がいる盤面.
PublicDemoAggregate _board(int seed, PublicDemoRecruitmentMedium medium) =>
    PublicDemoAggregate.initial(runSeed: seed)
        .closeApril(monthlyExpenses: 800000)
        .recruit(medium)
        .aggregate!;

/// 応募者の年齢だけを [years] 年ずらした盤面.
PublicDemoAggregate _aged(PublicDemoAggregate a, int years) {
  Object? walk(Object? json) => switch (json) {
    Map() => <String, dynamic>{
      for (final e in json.entries)
        e.key as String: e.key == 'ageInYearOne'
            ? (e.value as int) + years
            : walk(e.value),
    },
    List() => [for (final v in json) walk(v)],
    _ => json,
  };
  return PublicDemoAggregate.fromJson(walk(a.toJson()) as Map<String, dynamic>);
}

Object? _withoutAge(Object? json) => switch (json) {
  Map() => {
    for (final e in json.entries)
      if (e.key != 'ageInYearOne') e.key: _withoutAge(e.value),
  },
  List() => [for (final v in json) _withoutAge(v)],
  _ => json,
};

PublicDemoApplicant _applicant(PublicDemoAggregate a, String id) =>
    a.workflow.applicants.firstWhere((x) => x.id == id);

void main() {
  test('年齢だけ違っても、面談・提示の合否・給与・入社後の能力は同じ', () {
    var accepted = 0;
    var declined = 0;
    for (var seed = 0; seed < 40; seed++) {
      for (final medium in PublicDemoRecruitmentMedium.values) {
        final board = _board(seed, medium);
        if (board.workflow.applicants.isEmpty) continue;
        final id = board.workflow.applicants.first.id;

        PublicDemoAggregate hire(PublicDemoAggregate a) {
          var next = a.completeInterview(id).aggregate;
          return next.acceptOffer(
            applicantId: id,
            offer: PublicDemoSalaryOfferEvaluator.evaluate(
              applicant: _applicant(next, id),
              offeredMonthlySalary: _applicant(next, id).requestedMonthlySalary,
            ),
            fiscalCloseId: PublicDemoFiscalCloseId.forMonth(next.state.month),
          );
        }

        final older = _aged(board, 20);
        expect(
          older.ageOfApplicant(_applicant(older, id)),
          board.ageOfApplicant(_applicant(board, id)) + 20,
        );
        final a = hire(board);
        final b = hire(older);
        expect(
          _withoutAge(b.toJson()),
          _withoutAge(a.toJson()),
          reason: 'seed $seed $medium',
        );
        final stage = _applicant(a, id).stage;
        stage == PublicDemoApplicantStage.offerAccepted
            ? accepted++
            : declined++;

        final closedA = a.closeMonthAsPlayed();
        final closedB = b.closeMonthAsPlayed();
        expect(
          _withoutAge(closedB.toJson()),
          _withoutAge(closedA.toJson()),
          reason: '入社後 seed $seed $medium',
        );
      }
    }
    expect(accepted, greaterThan(0));
    expect(declined, greaterThan(0));
  });

  test('面談の後の伸びしろは表示され、年齢を変えても同じ', () {
    final growth = RegExp('伸びしろ(大|普通|小)');
    var shown = 0;
    for (var seed = 0; seed < 20; seed++) {
      final board = _board(seed, PublicDemoRecruitmentMedium.engineer);
      if (board.workflow.applicants.isEmpty) continue;
      final id = board.workflow.applicants.first.id;
      final a = board.completeInterview(id).aggregate;
      final b = _aged(a, 20);
      final readA = a.careerReadingOf(_applicant(a, id));
      final readB = b.careerReadingOf(_applicant(b, id));
      expect(growth.firstMatch(readA), isNotNull, reason: readA);
      expect(
        growth.firstMatch(readB)!.group(0),
        growth.firstMatch(readA)!.group(0),
      );
      // 履歴書の行には年齢が出る.
      expect(
        b.profileLineOfApplicant(_applicant(b, id)),
        startsWith('${b.ageOfApplicant(_applicant(b, id))}歳・'),
      );
      shown++;
    }
    expect(shown, greaterThan(0));
  });

  test('以前の規則で作られたセーブの応募者は、同じ人のまま扱う', () {
    var checked = 0;
    for (var seed = 0; seed < 100; seed++) {
      const id = 'recruitment-5-engineer-1';
      final old = PublicDemoSeededRecruitmentGenerator
          .regenerateProjectedApplicant(
            runSeed: seed,
            applicantId: id,
            legacyAgeCappedExperience: true,
          )!;
      final now = PublicDemoSeededRecruitmentGenerator
          .regenerateProjectedApplicant(runSeed: seed, applicantId: id)!;
      if (old.experienceMonths == now.experienceMonths) continue;
      checked++;
      final source = PublicDemoSeededRecruitmentGenerator
          .regenerateDomainApplicant(
            runSeed: seed,
            applicantId: id,
            legacyAgeCappedExperience: true,
          )!;

      final verified = PublicDemoSeededRecruitmentGenerator
          .verifiedSourceApplicantFor(runSeed: seed, applicant: old);
      expect(verified?.toJson(), source.toJson(), reason: 'seed $seed');
      expect(
        PublicDemoRecruitmentInterview.domainApplicantFor(
          runSeed: seed,
          applicant: old,
        ).totalItExperienceMonths,
        old.experienceMonths,
      );
      final preference = PublicDemoWorkPreference.of(
        runSeed: seed,
        personId: id,
        stored: old,
      );
      expect(preference, switch (source.desiredWorkStyle.name) {
        'fullRemote' => PublicDemoWorkPreference.remoteWish,
        'hybrid' => PublicDemoWorkPreference.officeOk,
        _ => PublicDemoWorkPreference.any,
      });
      // 今の規則で作られた応募者は、以前の規則にしない.
      expect(
        PublicDemoSeededRecruitmentGenerator.usesLegacyAgeCap(
          runSeed: seed,
          stored: now,
        ),
        isFalse,
      );
    }
    expect(checked, greaterThan(0));
  });
}
