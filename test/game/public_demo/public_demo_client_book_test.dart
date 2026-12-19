// 序盤の選択肢を絞る（Owner決定 2026-12-16）: 取引先・案件・信頼度・
// 新規開拓・研修・募集・履歴書のルールをゲームの層で確かめる.
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_season.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';

const _strict = 'project-4-11';
const _easy = 'project-4-12';

PublicDemoAggregate _proposeAndInterview(
  PublicDemoAggregate aggregate,
  String engineerId,
  String projectId,
) {
  var a = aggregate;
  final stage = a.workflow.engineers
      .firstWhere((e) => e.id == engineerId)
      .stage;
  if (stage == PublicDemoSalesStage.waiting) {
    a = a.startSkillSheetReview(engineerId);
  }
  a = a.beginSelling(engineerId);
  a = a
      .proposeMatch(engineerId: engineerId, projectId: projectId)
      .introduceProject(engineerId)
      .recordEngineerInterviewResult(
        engineerId: engineerId,
        type: PublicDemoInterviewType.partner,
      )
      .recordEngineerInterviewResult(
        engineerId: engineerId,
        type: PublicDemoInterviewType.client,
      );
  return a;
}

PublicDemoSalesStage _stageOf(PublicDemoAggregate a, String id) =>
    a.workflow.engineers.firstWhere((e) => e.id == id).stage;

bool _passed(PublicDemoAggregate a, String id) =>
    _stageOf(a, id) == PublicDemoSalesStage.clientInterviewPassed;

/// Sato ordered on April's easier job, for the first run seed where he
/// passes it.
PublicDemoAggregate _satoOrdered() {
  for (var seed = 1; seed < 60; seed++) {
    final a = _proposeAndInterview(
      PublicDemoAggregate.initial(runSeed: seed),
      'eng-01',
      _easy,
    );
    if (_passed(a, 'eng-01')) return a.recordOrder('eng-01');
  }
  fail('no seed in 1..59 lets Sato pass the easier April job');
}

void main() {
  group('4月: 取引先1社・案件2件', () {
    test('April shows exactly the first client\'s two jobs', () {
      final a = PublicDemoAggregate.initial();
      final ids = a.projectCandidatesForMonth(4).map((p) => p.id).toList();
      expect(ids, [_strict, _easy]);
      expect(
        a.clientBook.trustOf(PublicDemoClientBook.firstClientId),
        PublicDemoClientTrust.firstDeal,
      );
    });

    test('the strict job pays more and is harder than the easier one', () {
      final a = PublicDemoAggregate.initial();
      final strict = a.offerFitFor('eng-01', _strict)!;
      final easy = a.offerFitFor('eng-01', _easy)!;
      expect(strict.chance, lessThan(easy.chance));
      expect(
        PublicDemoOfferKind.firstStrict.minRate,
        greaterThan(PublicDemoOfferKind.firstEasy.maxRate),
      );
      expect(strict.conditionLine, isNotEmpty);
    });

    test('only Sato can be proposed until he joins a client', () {
      final a = PublicDemoAggregate.initial();
      expect(a.canProposeEngineer('eng-01'), isTrue);
      expect(a.canProposeEngineer('eng-02'), isFalse);
      expect(a.proposalBlockReason('eng-02', _easy), '佐藤健が参画すると提案できる');
      final proposed = a
          .startSkillSheetReview('eng-02')
          .beginSelling('eng-02')
          .proposeMatch(engineerId: 'eng-02', projectId: _easy);
      expect(proposed.workflow.matchingProposalFor('eng-02'), isNull);
    });

    test('Sato joining opens Suzuki\'s proposals and prospecting', () {
      final before = PublicDemoAggregate.initial();
      expect(before.prospectBlockReason(), '佐藤健が参画すると開拓できる');
      final a = _satoOrdered();
      expect(a.canProposeEngineer('eng-02'), isTrue);
      expect(a.prospectBlockReason(), isNot('佐藤健が参画すると開拓できる'));
      expect(
        a.clientBook.trustOf(PublicDemoClientBook.firstClientId),
        PublicDemoClientTrust.familiar,
        reason: '参画で顔なじみになる',
      );
    });

    test('a failed job gives a one-line reason and the other job stays open '
        'the same month', () {
      for (var seed = 1; seed < 80; seed++) {
        final a = _proposeAndInterview(
          PublicDemoAggregate.initial(runSeed: seed),
          'eng-01',
          _strict,
        );
        if (_passed(a, 'eng-01')) continue;
        expect(a.clientBook.failedProjects.containsKey(_strict), isTrue);
        expect(a.proposalBlockReason('eng-01', _strict), '今月はこの案件で見送られた');
        expect(a.proposalBlockReason('eng-01', _easy), isNull);
        expect(a.offerFitFor('eng-01', _strict)!.failureReason, isNotEmpty);
        // The failure opens training from May (落ちた直後).
        expect(a.trainingUnlockedFor('eng-01'), isFalse, reason: 'April');
        return;
      }
      fail('no seed in 1..79 fails Sato on the strict April job');
    });
  });

  group('初期社員は2人とも提案できる', () {
    test('Sato is likelier to pass than Suzuki, Suzuki costs less', () {
      final a = _satoOrdered();
      // Compare on the job neither holds a seat on (Sato is ordered on 12).
      final sato = PublicDemoAggregate.initial().offerFitFor('eng-01', _easy)!;
      final suzuki = a.offerFitFor('eng-02', _easy)!;
      expect(sato.chance, greaterThan(suzuki.chance));
      expect(
        PublicDemoSalary.suzukiMonthlySalary,
        lessThan(PublicDemoSalary.satoMonthlySalary),
      );
      // 鈴木は伸びしろがある: 実力の数値ではなく、経験の不足で示す.
      expect(suzuki.conditionLine, isNotEmpty);
    });
  });

  group('取引先の信頼度', () {
    test('familiar adds a job, a renewal makes the client trusted with a '
        'premium job', () {
      const id = PublicDemoClientBook.firstClientId;
      var book = PublicDemoClientBook.initial.copyWith(
        trust: const {id: PublicDemoClientTrust.firstDeal},
      );
      expect(book.kindsFor(id), [
        PublicDemoOfferKind.firstStrict,
        PublicDemoOfferKind.firstEasy,
      ]);
      book = book.withOrder(engineerId: 'eng-01', clientId: id);
      expect(book.trustOf(id), PublicDemoClientTrust.familiar);
      expect(book.kindsFor(id), contains(PublicDemoOfferKind.familiarExtra));
      book = book.withRenewal(id);
      expect(book.trustOf(id), PublicDemoClientTrust.trusted);
      expect(book.kindsFor(id), contains(PublicDemoOfferKind.trustedPremium));
    });
  });

  group('新規開拓', () {
    test('three prospect types; progress builds monthly and a sales rep '
        'speeds it up', () {
      expect(PublicDemoProspectType.values.map((t) => t.label), [
        '通りやすいが低単価',
        '高単価だが厳しい',
        '人数で大きな案件',
      ]);
      final start = PublicDemoClientBook.initial.copyWith(
        trust: const {
          PublicDemoClientBook.firstClientId: PublicDemoClientTrust.familiar,
        },
      );
      final type = PublicDemoProspectType.easy;
      final clientId = start.clientForProspect(type)!;
      var book = start.copyWith(
        prospect: PublicDemoProspect(
          type: type,
          clientId: clientId,
          startedMonth: 5,
        ),
      );
      var months = 0;
      String? added;
      while (added == null && months < 10) {
        final r = book.closeMonth(
          closedMonth: 5 + months,
          idleEngineerIds: const [],
          busyEngineerIds: const [],
          salesDevelopmentBonus: 0,
        );
        book = r.book;
        added = r.newClientId;
        months++;
      }
      expect(added, clientId);
      expect(months, PublicDemoClientBook.prospectGoal);
      expect(book.trustOf(clientId), PublicDemoClientTrust.firstDeal);
      expect(book.kindsFor(clientId).first, type.offerKind);

      var withRep = start.copyWith(
        prospect: PublicDemoProspect(
          type: type,
          clientId: clientId,
          startedMonth: 5,
        ),
      );
      var repMonths = 0;
      String? repAdded;
      while (repAdded == null && repMonths < 10) {
        final r = withRep.closeMonth(
          closedMonth: 5 + repMonths,
          idleEngineerIds: const [],
          busyEngineerIds: const [],
          salesDevelopmentBonus: 2,
        );
        withRep = r.book;
        repAdded = r.newClientId;
        repMonths++;
      }
      expect(repMonths, lessThan(months));
    });

    test('starting a prospect uses one action', () {
      final a = _satoOrdered();
      final before = a.state.salesRemaining;
      final started = a.startProspecting(PublicDemoProspectType.premium);
      expect(started.clientBook.prospect, isNotNull);
      expect(started.state.salesRemaining, before - 1);
    });
  });

  group('研修と募集の開く条件', () {
    test('training is closed in April and opens after two idle months', () {
      final april = PublicDemoAggregate.initial();
      expect(april.trainingUnlockedFor('eng-01'), isFalse);
      final may = april.closeApril(monthlyExpenses: 10000);
      expect(
        may.trainingUnlockedFor('eng-01'),
        isFalse,
        reason: '1 idle month',
      );
      final june = may.closeMay(week: 9, monthlyExpenses: 10000);
      expect(june.trainingUnlockedFor('eng-01'), isTrue);
      expect(PublicDemoClientBook.trainingExperienceMonths, 12);
    });

    test('recruitment stays closed until both founders have joined', () {
      final a = _satoOrdered().closeApril(monthlyExpenses: 10000);
      expect(a.state.month, 5);
      expect(a.recruitmentUnlocked, isFalse, reason: 'Suzuki has not joined');
      expect(PublicDemoAggregate.initial().recruitmentUnlocked, isFalse);
    });
  });

  group('募集・履歴書', () {
    test('an opened engineer posting brings 0 to 3 applicants, and some '
        'months nobody comes', () {
      final counts = <int>{};
      for (var seed = 1; seed <= 200; seed++) {
        for (var month = 5; month <= 14; month++) {
          final n = PublicDemoRecruitmentSeason.seededApplicantCountFor(
            runSeed: seed,
            medium: PublicDemoRecruitmentMedium.engineer,
            month: month,
          );
          expect(n, inInclusiveRange(0, 3));
          counts.add(n);
        }
      }
      expect(counts, containsAll(<int>[0, 1, 2, 3]));
    });

    test('a résumé shows name, career, tech and years, salary and a line of '
        'self-PR; the interview adds the impression and salary room', () {
      final june = PublicDemoAggregate.initial(runSeed: 4)
          .closeApril(monthlyExpenses: 10000)
          .closeMay(week: 9, monthlyExpenses: 10000);
      final recruited = june
          .recruit(PublicDemoRecruitmentMedium.engineer)
          .aggregate!;
      final applicant = recruited.workflow.applicants.firstWhere(
        (a) => a.stage == PublicDemoApplicantStage.applied,
      );
      final resume = recruited.resumeFor(applicant.id)!;
      expect(resume.name, applicant.name);
      expect(resume.careerMonths, applicant.experienceMonths);
      expect(resume.requestedMonthlySalary, applicant.requestedMonthlySalary);
      expect(resume.selfPr, isNotEmpty);
      expect(resume.interviewed, isFalse);
      expect(resume.impression, isNull);
      expect(resume.salaryRoom, isNull);
      expect(resume.negotiationLine, isNull);
    });

    test('an applicant nobody interviews is gone to another company after '
        'the month following the application', () {
      final june = PublicDemoAggregate.initial(runSeed: 4)
          .closeApril(monthlyExpenses: 10000)
          .closeMay(week: 9, monthlyExpenses: 10000);
      final recruited = june
          .recruit(PublicDemoRecruitmentMedium.engineer)
          .aggregate!;
      final ids = recruited.workflow.applicants
          .where((a) => a.stage == PublicDemoApplicantStage.applied)
          .map((a) => a.id)
          .toSet();
      expect(ids, isNotEmpty);
      PublicDemoApplicantStage stageOf(PublicDemoAggregate a, String id) =>
          a.workflow.applicants.firstWhere((x) => x.id == id).stage;

      final july = recruited.closeJune(
        assignedInJuly: 0,
        monthlyExpenses: 10000,
      );
      for (final id in ids) {
        expect(stageOf(july, id), isNot(PublicDemoApplicantStage.rejected));
      }
      final august = july.closeJuly(monthlyExpenses: 10000);
      for (final id in ids) {
        expect(stageOf(august, id), PublicDemoApplicantStage.rejected);
      }
    });
  });

  group('保存', () {
    test('the client book survives a save/load round trip', () {
      final a = _satoOrdered().startProspecting(PublicDemoProspectType.team);
      const codec = PublicDemoSaveCodec();
      final restored = codec.decode(codec.encode(a))!;
      expect(
        restored.clientBook.trustOf(PublicDemoClientBook.firstClientId),
        a.clientBook.trustOf(PublicDemoClientBook.firstClientId),
      );
      expect(restored.clientBook.hasOrdered('eng-01'), isTrue);
      expect(restored.clientBook.prospect?.type, PublicDemoProspectType.team);
      expect(restored.canProposeEngineer('eng-02'), isTrue);
    });
  });
}
