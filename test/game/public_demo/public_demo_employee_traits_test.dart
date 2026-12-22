// 社員パラメータと配置転換（Owner決定 2026-12-16）: パラメータ11種・判明の
// きっかけ・案件面談の判定と「何が効いたか」・配置転換・既存セーブ互換を
// ゲームの層で確かめる.
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_fiscal_close_id.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary_offer.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';

const _easy = 'project-4-12';

PublicDemoAggregate _closeTo(PublicDemoAggregate a, int month) {
  var next = a;
  while (next.state.month < month) {
    final closed = next.closeMonthAsPlayed();
    if (identical(closed, next)) break;
    next = closed;
  }
  return next;
}

/// [aggregate] の保存データを [edit] で書き換えて読み直す（表示・セーブの確認用）.
PublicDemoAggregate _withManagement(
  PublicDemoAggregate aggregate,
  void Function(Map<String, dynamic> management) edit,
) {
  const codec = PublicDemoSaveCodec();
  final json = (jsonDecode(codec.encode(aggregate)) as Map)
      .cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  final management = (state['management'] as Map? ?? {})
      .cast<String, dynamic>();
  edit(management);
  state['management'] = management;
  (json['aggregate'] as Map)['state'] = state;
  return codec.decode(jsonEncode(json))!;
}

/// 4月に募集して5月に面接・内定し、入社して待機中になった社員を探す.
/// [want] がその人のパラメータを選ぶ。見つからなければ null.
({PublicDemoAggregate aggregate, String id})? _joinedHire(
  bool Function(PublicDemoEmployeeTraits traits) want, {
  int seeds = 400,
}) {
  for (var seed = 1; seed <= seeds; seed++) {
    final recruited = PublicDemoAggregate.initial(
      runSeed: seed,
    ).recruit(PublicDemoRecruitmentMedium.engineer).aggregate;
    if (recruited == null || recruited.workflow.applicants.isEmpty) continue;
    final id = recruited.workflow.applicants.first.id;
    final interviewScore = recruited.workflow.applicants.first.interviewScore;
    final traits = PublicDemoEmployeeTraits.of(
      runSeed: seed,
      engineerId: id,
      interviewScore: interviewScore,
    );
    if (!want(traits)) continue;
    var a = recruited.closeMonthAsPlayed();
    if (a.state.month != 5) continue;
    final interview = a.completeInterview(id);
    if (!interview.isCompleted) continue;
    a = interview.aggregate;
    final applicant = a.workflow.applicants.firstWhere((x) => x.id == id);
    final accepted = a.acceptOffer(
      applicantId: id,
      offer: PublicDemoSalaryOfferEvaluator.evaluate(
        applicant: applicant,
        offeredMonthlySalary: applicant.requestedMonthlySalary,
      ),
      fiscalCloseId: PublicDemoFiscalCloseId.forMonth(a.state.month),
    );
    if (identical(accepted, a)) continue;
    a = accepted;
    for (var i = 0; i < 4; i++) {
      final engineer = a.workflow.engineers
          .where((e) => e.id == id)
          .firstOrNull;
      if (engineer != null &&
          engineer.stage == PublicDemoSalesStage.waiting &&
          a.state.month >= 6 &&
          a.state.month < 14 &&
          !a.state.isCloseBlocked) {
        return (aggregate: a, id: id);
      }
      final closed = a.closeMonthAsPlayed();
      if (identical(closed, a)) break;
      a = closed;
    }
  }
  return null;
}

void main() {
  group('パラメータ11種', () {
    test('there are eleven, and the founders are fixed', () {
      expect(PublicDemoTrait.values, hasLength(11));
      expect(
        PublicDemoTrait.displayOrder.toSet(),
        PublicDemoTrait.values.toSet(),
      );
      expect(
        PublicDemoEmployeeTraits.of(runSeed: 1, engineerId: 'eng-01'),
        same(PublicDemoEmployeeTraits.sato),
      );
      expect(
        PublicDemoEmployeeTraits.of(runSeed: 99, engineerId: 'eng-02'),
        same(PublicDemoEmployeeTraits.suzuki),
      );
    });

    test('a hire\'s values come from (runSeed, id) and never change', () {
      final a = PublicDemoEmployeeTraits.of(runSeed: 7, engineerId: 'x-1');
      final b = PublicDemoEmployeeTraits.of(runSeed: 7, engineerId: 'x-1');
      for (final trait in PublicDemoTrait.values) {
        expect(a.bandOf(trait), b.bandOf(trait));
      }
      expect(a.dislikesEngineering, b.dislikesEngineering);
    });

    test('sociability follows the interview impression when known', () {
      PublicDemoTraitBand band(int score) => PublicDemoEmployeeTraits.of(
        runSeed: 3,
        engineerId: 'x-2',
        interviewScore: score,
      ).bandOf(PublicDemoTrait.sociability);
      expect(band(80), PublicDemoTraitBand.high);
      expect(band(65), PublicDemoTraitBand.medium);
      expect(band(40), PublicDemoTraitBand.low);
    });

    test('roughly 15% do not want to stay engineers', () {
      var dislikes = 0;
      for (var i = 0; i < 2000; i++) {
        if (PublicDemoEmployeeTraits.of(
          runSeed: 11,
          engineerId: 'x-$i',
        ).dislikesEngineering) {
          dislikes++;
        }
      }
      expect(dislikes, inInclusiveRange(220, 380));
    });

    test('a known value is a band and a phrase, never a number', () {
      for (final trait in PublicDemoTrait.values) {
        for (final band in PublicDemoTraitBand.values) {
          final phrase = PublicDemoTraitWords.phrase(trait, band);
          expect(phrase, isNotEmpty);
          expect(RegExp(r'[0-9０-９]').hasMatch(phrase), isFalse);
        }
      }
    });
  });

  group('最初は「？」、きっかけで分かる', () {
    test('nothing is known at the start', () {
      final a = PublicDemoAggregate.initial();
      expect(a.traitKnowledgeOf('eng-01').isEmpty, isTrue);
      expect(a.traitKnowledgeOf('eng-02').isEmpty, isTrue);
    });

    test('a 1on1 tells patience, ambition and true feelings', () {
      final may = _closeTo(PublicDemoAggregate.initial(), 5);
      final talked = may.holdOneOnOne('eng-02');
      final known = talked.traitKnowledgeOf('eng-02');
      expect(known.knowsClearly(PublicDemoTrait.patience), isTrue);
      expect(known.knowsClearly(PublicDemoTrait.ambition), isTrue);
      expect(known.knowsFeelings, isTrue);
      // それ以外はまだ分からない（全部が見えることはない）.
      expect(known.clarityOf(PublicDemoTrait.health), isNull);
      expect(known.clarityOf(PublicDemoTrait.techDev), isNull);
    });

    test('attending the partner interview tells sociability and proposal', () {
      final a = PublicDemoAggregate.initial()
          .startSkillSheetReview('eng-01')
          .beginSelling('eng-01')
          .proposeMatch(engineerId: 'eng-01', projectId: _easy)
          .introduceProject('eng-01')
          .recordEngineerInterviewResult(
            engineerId: 'eng-01',
            type: PublicDemoInterviewType.partner,
          );
      final known = a.traitKnowledgeOf('eng-01');
      expect(known.knowsClearly(PublicDemoTrait.sociability), isTrue);
      expect(known.knowsClearly(PublicDemoTrait.proposal), isTrue);
      expect(known.knowsFeelings, isFalse);
    });

    test('a recruitment interview gives a faint impression of one technical '
        'skill and sociability', () {
      final recruited = PublicDemoAggregate.initial()
          .recruit(PublicDemoRecruitmentMedium.engineer)
          .aggregate!;
      final id = recruited.workflow.applicants.first.id;
      final result = recruited.completeInterview(id);
      expect(result.isCompleted, isTrue);
      final known = result.aggregate.traitKnowledgeOf(id);
      expect(
        known.clarityOf(PublicDemoTrait.sociability),
        PublicDemoTraitClarity.faint,
      );
      expect(
        PublicDemoTrait.values
            .where(
              (t) =>
                  t.isTech &&
                  known.clarityOf(t) == PublicDemoTraitClarity.faint,
            )
            .length,
        1,
      );
    });

    test('a clear value never goes back to faint', () {
      const clear = PublicDemoTraitKnowledge(
        clarity: {PublicDemoTrait.sociability: PublicDemoTraitClarity.clear},
      );
      final again = clear.reveal(const [
        PublicDemoTrait.sociability,
      ], PublicDemoTraitClarity.faint);
      expect(again.knowsClearly(PublicDemoTrait.sociability), isTrue);
    });

    test('a month on a job tells that kind of technical skill', () {
      PublicDemoAggregate? found;
      for (var seed = 1; seed < 60 && found == null; seed++) {
        var a = PublicDemoAggregate.initial(runSeed: seed)
            .startSkillSheetReview('eng-01')
            .beginSelling('eng-01')
            .proposeMatch(engineerId: 'eng-01', projectId: _easy)
            .introduceProject('eng-01')
            .recordEngineerInterviewResult(
              engineerId: 'eng-01',
              type: PublicDemoInterviewType.partner,
            )
            .recordEngineerInterviewResult(
              engineerId: 'eng-01',
              type: PublicDemoInterviewType.client,
            );
        final passed =
            a.workflow.engineers.firstWhere((e) => e.id == 'eng-01').stage ==
            PublicDemoSalesStage.clientInterviewPassed;
        if (!passed) continue;
        a = a.recordOrder('eng-01');
        found = _closeTo(a, 7);
      }
      expect(found, isNotNull, reason: 'Sato passes the easier April job');
      // 4月のもう一つの案件（保守）は運用・保守.
      expect(
        PublicDemoProjectCategory.ofProjectId(_easy),
        PublicDemoProjectCategory.operations,
      );
      final known = found!.traitKnowledgeOf('eng-01');
      expect(
        PublicDemoTrait.values.where((t) => t.isTech && known.knowsClearly(t)),
        isNotEmpty,
      );
      expect(
        found.management.events.any(
          (e) =>
              e.kind == PublicDemoManagementEventKind.traitRevealed &&
              e.engineerId == 'eng-01',
        ),
        isTrue,
      );
    });
  });

  group('案件面談の判定', () {
    test('without traits the old formula is kept (partner = client)', () {
      final a = PublicDemoAggregate.initial();
      final runtime = a.state.runtimeForOrNull('eng-01')!;
      final fit = PublicDemoClientBook.fitFor(
        runtime: runtime,
        humanity: 70,
        clientId: PublicDemoClientBook.firstClientId,
        kind: PublicDemoOfferKind.firstEasy,
        trust: PublicDemoClientTrust.firstDeal,
      );
      expect(fit.partnerChance, fit.clientChance);
      expect(fit.chance, fit.partnerChance);
    });

    PublicDemoOfferFit fitWith(PublicDemoInterviewTraitInput traits) {
      final a = PublicDemoAggregate.initial();
      return PublicDemoClientBook.fitFor(
        // 佐藤（Java 3年）を Java 4年の案件に: 不足1年で、見込みが端に張りつかない.
        runtime: a.state.runtimeForOrNull('eng-01')!,
        humanity: 60,
        clientId: PublicDemoClientBook.firstClientId,
        kind: PublicDemoOfferKind.firstStrict,
        trust: PublicDemoClientTrust.firstDeal,
        traits: traits,
      );
    }

    const base = PublicDemoInterviewTraitInput(
      tech: PublicDemoTraitBand.medium,
      sociability: PublicDemoTraitBand.medium,
    );

    test('the technical skill of the job kind moves the chance', () {
      final high = fitWith(
        const PublicDemoInterviewTraitInput(
          tech: PublicDemoTraitBand.high,
          sociability: PublicDemoTraitBand.medium,
        ),
      );
      final low = fitWith(
        const PublicDemoInterviewTraitInput(
          tech: PublicDemoTraitBand.low,
          sociability: PublicDemoTraitBand.medium,
        ),
      );
      expect(high.chance, greaterThan(fitWith(base).chance));
      expect(low.chance, lessThan(fitWith(base).chance));
      // 表示する経験年数と不足は技術力で変わらない（現行表示を維持）.
      expect(high.conditionLine, fitWith(base).conditionLine);
      expect(high.shortMonths, fitWith(base).shortMonths);
    });

    test('high sociability covers part of a gap; low sociability hurts, and '
        'attending the partner interview covers part of it', () {
      final social = fitWith(
        const PublicDemoInterviewTraitInput(
          tech: PublicDemoTraitBand.medium,
          sociability: PublicDemoTraitBand.high,
        ),
      );
      final shy = fitWith(
        const PublicDemoInterviewTraitInput(
          tech: PublicDemoTraitBand.medium,
          sociability: PublicDemoTraitBand.low,
        ),
      );
      expect(social.chance, greaterThan(fitWith(base).chance));
      expect(shy.chance, lessThan(fitWith(base).chance));
      // 同席する上位会社面談のほうが、同席できない客先面談より下がり方が小さい.
      expect(shy.partnerChance, greaterThan(shy.clientChance));
      expect(
        shy.helped,
        contains(PublicDemoInterviewKeyFactor.attendanceCovered),
      );
    });

    test('satisfaction under 30 and a recent attendance problem lower it', () {
      final sad = fitWith(
        const PublicDemoInterviewTraitInput(
          tech: PublicDemoTraitBand.medium,
          sociability: PublicDemoTraitBand.medium,
          lowSatisfaction: true,
        ),
      );
      final late = fitWith(
        const PublicDemoInterviewTraitInput(
          tech: PublicDemoTraitBand.medium,
          sociability: PublicDemoTraitBand.medium,
          attendanceIssue: true,
        ),
      );
      expect(sad.chance, lessThan(fitWith(base).chance));
      expect(late.chance, lessThan(fitWith(base).chance));
      expect(sad.hurt, contains(PublicDemoInterviewKeyFactor.lowSatisfaction));
      expect(late.hurt, contains(PublicDemoInterviewKeyFactor.attendanceIssue));
    });

    test('the experience gap is the main cause in the one-line result', () {
      final fit = fitWith(base);
      expect(fit.shortMonths, greaterThan(0), reason: 'Sato on the strict job');
      expect(fit.hurt.first, PublicDemoInterviewKeyFactor.experienceShort);
      final failed = fit.keyFactorLine(passed: false);
      expect(failed, startsWith('マイナスだった点：'));
      final passed = fit.keyFactorLine(passed: true);
      expect(passed, startsWith('プラスだった点：'));
      expect(RegExp(r'[0-9]+%').hasMatch(passed + failed), isFalse);
    });

    test('a sales rep\'s negotiation helps the interview, scaled by band', () {
      expect(
        PublicDemoInterviewFactors.salesRepProposalBonus(
          PublicDemoTraitBand.medium,
        ),
        PublicDemoSalesRep.proposalBonus,
      );
      expect(
        PublicDemoInterviewFactors.salesRepNegotiationBonus(
          PublicDemoTraitBand.medium,
        ),
        PublicDemoSalesRep.negotiationBonus,
      );
      expect(
        PublicDemoInterviewFactors.salesRepProposalBonus(
          PublicDemoTraitBand.high,
        ),
        greaterThan(
          PublicDemoInterviewFactors.salesRepProposalBonus(
            PublicDemoTraitBand.low,
          ),
        ),
      );
    });

    test('members\' proposal skill moves a lead/team proposal', () {
      expect(
        PublicDemoInterviewFactors.teamProposalBonus(const [
          PublicDemoTraitBand.high,
          PublicDemoTraitBand.high,
        ]),
        greaterThan(0),
      );
      expect(
        PublicDemoInterviewFactors.teamProposalBonus(const [
          PublicDemoTraitBand.low,
          PublicDemoTraitBand.low,
        ]),
        lessThan(0),
      );
      expect(PublicDemoInterviewFactors.teamProposalBonus(const []), 0);
    });
  });

  group('配置転換（エンジニア→営業）', () {
    test('founders are not suggested for sales at the start', () {
      final may = _closeTo(PublicDemoAggregate.initial(), 5);
      expect(may.salesTransferSuggested('eng-01'), isFalse);
      expect(may.canTransferToSales('eng-02'), isFalse);
      expect(identical(may.transferToSales('eng-02'), may), isTrue);
    });

    test('someone who dislikes engineering, heard in a 1on1, moves to sales '
        'and is glad; the company gains 2 actions with no new salary', () {
      final found = _joinedHire((t) => t.dislikesEngineering);
      expect(found, isNotNull, reason: 'a hire who dislikes engineering');
      final id = found!.id;
      var a = found.aggregate;
      expect(a.salesTransferSuggested(id), isFalse, reason: '本音はまだ分からない');
      a = a.holdOneOnOne(id);
      expect(a.salesTransferSuggested(id), isTrue);
      expect(a.salesTransferBlockReason(id), isNull);
      final before = a.satisfactionByEngineerId[id]!;
      final remaining = a.state.salesRemaining;
      final capacity = a.state.salesCapacity;
      final moved = a.transferToSales(id);
      expect(moved.management.isTransferredToSales(id), isTrue);
      expect(moved.state.salesRemaining, remaining - 1);
      expect(
        moved.satisfactionByEngineerId[id]!,
        greaterThan(before),
        reason: '望んだ転換で満足度が上がる',
      );
      if (!a.management.isWarned(id)) {
        expect(moved.management.isWarned(id), isFalse);
      }
      expect(moved.canProposeEngineer(id), isFalse);
      expect(moved.proposalBlockReason(id, _easy), '営業として働いている');
      // 営業の複数採用（2026-12-20）: 営業は全体で3人まで. 1人いても、もう1人は雇える.
      expect(moved.management.salesStaffCount, 1);
      expect(PublicDemoSalesRep.canHire(moved.state), isTrue);

      final month = moved.state.month;
      final next = moved.closeMonthAsPlayed();
      expect(next.state.month, month + 1);
      expect(
        next.state.salesCapacity,
        // 営業としての行動の増えは、その社員の能力（交渉力・社交性・提案力）しだい.
        capacity + PublicDemoSalesRep.transferProfile(next.state, id).capacity,
      );
      expect(next.management.salesRepActiveIn(next.state.month), isTrue);
      expect(next.management.hiredSalesRepActiveIn(next.state.month), isFalse);
      // 給与はそのまま（雇った営業担当の人件費は足さない）.
      expect(next.managementExpenseAdjustmentFor(next.state.month), 0);
      expect(next.salesStaffName, isNot(PublicDemoSalesRep.candidateName));
      expect(
        next.management.events.any(
          (e) =>
              e.kind == PublicDemoManagementEventKind.salesRepJoined &&
              e.engineerId == id,
        ),
        isTrue,
      );

      // 営業として1か月動くと、交渉力が分かる.
      final later = next.closeMonthAsPlayed();
      if (later.management.departures.every((d) => d.engineerId != id)) {
        expect(
          later.traitKnowledgeOf(id).knowsClearly(PublicDemoTrait.negotiation),
          isTrue,
        );
      }
    });

    test(
      'an unwanted move costs a lot of satisfaction and warns of leaving',
      () {
        final found = _joinedHire(
          (t) =>
              !t.dislikesEngineering &&
              t.bandOf(PublicDemoTrait.sociability) ==
                  PublicDemoTraitBand.high &&
              t.bandOf(PublicDemoTrait.negotiation) ==
                  PublicDemoTraitBand.high &&
              PublicDemoTrait.values.any(
                (trait) =>
                    trait.isTech && t.bandOf(trait) == PublicDemoTraitBand.low,
              ),
          seeds: 1500,
        );
        expect(found, isNotNull, reason: 'a hire suited to sales by skill');
        final id = found!.id;
        final traits = found.aggregate.traitsOf(id);
        final low = PublicDemoTrait.values.firstWhere(
          (trait) =>
              trait.isTech && traits.bandOf(trait) == PublicDemoTraitBand.low,
        );
        // 技術力が伸び悩んでいる（低いと分かった）・社交性が高い（分かった）.
        final a = _withManagement(found.aggregate, (m) {
          m['traitKnowledge'] = {
            id: {low.name: 'clear', 'sociability': 'clear'},
          };
        });
        expect(a.salesTransferSuggested(id), isTrue);
        expect(a.wantsSalesTransfer(id), isFalse);
        final before = a.satisfactionByEngineerId[id]!;
        final moved = a.transferToSales(id);
        expect(moved.management.isTransferredToSales(id), isTrue);
        expect(
          moved.satisfactionByEngineerId[id]!,
          lessThanOrEqualTo(max(0, before - 30)),
        );
        expect(moved.management.isWarned(id), isTrue);
        if (!a.management.isWarned(id)) {
          expect(
            moved.management.events.last.kind,
            PublicDemoManagementEventKind.departureWarning,
          );
        }
      },
    );

    test('when the moved person leaves, the 2 extra actions go too', () {
      final found = _joinedHire((t) => t.dislikesEngineering);
      expect(found, isNotNull);
      final id = found!.id;
      final moved = found.aggregate.holdOneOnOne(id).transferToSales(id);
      final working = moved.closeMonthAsPlayed();
      expect(working.management.salesRepActiveIn(working.state.month), isTrue);
      final m = working.management;
      expect(m.transferActiveIn(working.state.month), isTrue);
      final gone = m.copyWith(
        departures: [
          ...m.departures,
          PublicDemoDeparture(
            engineerId: id,
            name: 'x',
            month: working.state.month,
            monthlySalary: 300000,
            wasFounder: false,
          ),
        ],
      );
      expect(gone.transferActiveIn(working.state.month + 1), isFalse);
      expect(gone.hasSalesStaff, isFalse);
    });
  });

  group('既存セーブ', () {
    test('a fresh game writes none of the new keys', () {
      final json = PublicDemoAggregate.initial().state.management.toJson();
      expect(json.containsKey('traitKnowledge'), isFalse);
      expect(json.containsKey('salesTransfers'), isFalse);
      expect(json.containsKey('attendanceIssueMonths'), isFalse);
    });

    test('a save without the new keys loads with nothing known', () {
      final may = _closeTo(PublicDemoAggregate.initial(), 5);
      final old = _withManagement(may, (m) {
        m.remove('traitKnowledge');
        m.remove('salesTransfers');
        m.remove('attendanceIssueMonths');
      });
      expect(old.state.month, 5);
      expect(old.management.traitKnowledge, isEmpty);
      expect(old.management.salesTransfers, isEmpty);
      expect(old.management.attendanceIssueMonths, isEmpty);
    });

    test('what is known, a move to sales and attendance issues survive a '
        'save round trip', () {
      const codec = PublicDemoSaveCodec();
      final may = _closeTo(PublicDemoAggregate.initial(), 5);
      final talked = may.holdOneOnOne('eng-01');
      final edited = _withManagement(talked, (m) {
        m['salesTransfers'] = {'eng-02': 5};
        m['attendanceIssueMonths'] = {'eng-02': 5};
      });
      final restored = codec.decode(codec.encode(edited))!;
      expect(restored.traitKnowledgeOf('eng-01').knowsFeelings, isTrue);
      expect(
        restored
            .traitKnowledgeOf('eng-01')
            .knowsClearly(PublicDemoTrait.patience),
        isTrue,
      );
      expect(restored.management.salesTransfers, {'eng-02': 5});
      expect(restored.management.attendanceIssueAffects('eng-02', 6), isTrue);
      expect(restored.management.attendanceIssueAffects('eng-02', 8), isFalse);
    });

    test('broken trait knowledge is rejected, not half-read', () {
      expect(
        () => PublicDemoTraitKnowledge.fromJson({'sociability': 'loud'}),
        throwsFormatException,
      );
      expect(
        () => PublicDemoTraitKnowledge.fromJson({'charm': 'clear'}),
        throwsFormatException,
      );
      expect(
        () => PublicDemoManagementState.fromJson({
          'traitKnowledge': [1, 2],
        }),
        throwsFormatException,
      );
    });
  });
}
