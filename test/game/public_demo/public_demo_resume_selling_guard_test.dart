import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_offer_candidate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_project_interview.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';

/// Owner実プレイ指摘 2026-12-19: 参画が決まった後も「{name}を別案件へ再営業／
/// 再営業する」が出続け、押すと再提案できてしまった.
///
/// 原因: 再営業の案内・ボタン・`beginSelling` はどれも社員の段階（不合格）だけを
/// 見ていた。並行提案では、ある案件の不合格で段階が不合格のまま、別の案件が
/// 客先面談に合格して受注待ち（参画決定）になる。その人にも再営業が出ていた.
void main() {
  PublicDemoEngineerSales engineer(PublicDemoAggregate a, String id) =>
      a.workflow.engineers.firstWhere((e) => e.id == id);

  PublicDemoAggregate interviewToConclusion(
    PublicDemoAggregate aggregate,
    String id, {
    required bool partner,
  }) {
    aggregate = partner
        ? aggregate.startPartnerInterview(id)
        : aggregate.startProjectInterview(id);
    var session = aggregate.projectInterviewSessionFor(id)!;
    while (session.playerFollowUps.length < session.questions.length) {
      final choice = PublicDemoProjectInterview.choicesFor(session).first;
      aggregate = aggregate.chooseProjectInterviewFollowUp(
        id,
        session.currentQuestionIndex,
        choice,
      );
      session = aggregate.projectInterviewSessionFor(id)!;
    }
    return partner
        ? aggregate.concludePartnerInterview(id)
        : aggregate.concludeProjectInterview(id);
  }

  /// eng-01 が最初の案件の面談で不合格（段階 = 上位会社／客先面談の不合格）.
  ({PublicDemoAggregate aggregate, String failedProjectId}) failedPrimary() {
    for (var seed = 0; seed < 200; seed++) {
      var a = PublicDemoAggregate.initial(runSeed: seed);
      final project = a.projectCandidatesForMonth(4).first;
      a = a.proposeMatch(engineerId: 'eng-01', projectId: project.id);
      a = a
          .startSkillSheetReview('eng-01')
          .beginSelling('eng-01')
          .introduceProject('eng-01');
      a = interviewToConclusion(a, 'eng-01', partner: true);
      var stage = engineer(a, 'eng-01').stage;
      if (stage == PublicDemoSalesStage.partnerInterviewPassed) {
        a = interviewToConclusion(a, 'eng-01', partner: false);
        stage = engineer(a, 'eng-01').stage;
      }
      if (stage == PublicDemoSalesStage.partnerInterviewFailed ||
          stage == PublicDemoSalesStage.clientInterviewFailed) {
        return (aggregate: a, failedProjectId: project.id);
      }
    }
    fail('an interview failure is not reachable in 200 seeds');
  }

  /// 失敗した人に、並行で別の案件を出し、客先面談まで合格させる.
  PublicDemoAggregate withSecondCandidatePassed(
    PublicDemoAggregate base,
    String failedProjectId,
  ) {
    for (final p in base.projectCandidatesForMonth(4, count: 8)) {
      if (p.id == failedProjectId) continue;
      final a = base
          .proposeAdditionalOfferCandidate(
            engineerId: 'eng-01',
            projectId: p.id,
          )
          .evaluatePartnerInterviewForCandidate(
            engineerId: 'eng-01',
            projectId: p.id,
          )
          .evaluateClientInterviewForCandidate(
            engineerId: 'eng-01',
            projectId: p.id,
          );
      if (a.offerCandidateFor('eng-01', p.id)?.stage ==
          PublicDemoOfferCandidateStage.clientInterviewPassed) {
        return a;
      }
    }
    fail('no second candidate passed the client interview');
  }

  test('不合格だけの人は、これまでどおり再営業できる', () {
    final f = failedPrimary();
    expect(f.aggregate.hasSecuredPlacement('eng-01'), isFalse);
    expect(f.aggregate.canResumeSelling('eng-01'), isTrue);
    final after = f.aggregate.beginSelling('eng-01');
    expect(engineer(after, 'eng-01').stage, PublicDemoSalesStage.selling);
  });

  test('並行提案の別案件が客先面談に合格した人は、再営業を案内せず、実行もできない', () {
    final f = failedPrimary();
    final a = withSecondCandidatePassed(f.aggregate, f.failedProjectId);
    // 段階は不合格のまま（旧実装はこの段階だけを見て「再営業」を出していた）.
    final failedStage = engineer(f.aggregate, 'eng-01').stage;
    expect(engineer(a, 'eng-01').stage, failedStage);
    expect(a.hasSecuredPlacement('eng-01'), isTrue);
    expect(a.canResumeSelling('eng-01'), isFalse);
    // 押しても営業をやり直さない（受注待ちの案件を手放さない）.
    final after = a.beginSelling('eng-01');
    expect(engineer(after, 'eng-01').stage, failedStage);
    expect(
      after.offerCandidatesForEngineer('eng-01').map((c) => c.stage),
      contains(PublicDemoOfferCandidateStage.clientInterviewPassed),
    );
  });

  test('受注すれば（参画決定）、再営業は出ない', () {
    final f = failedPrimary();
    var a = withSecondCandidatePassed(f.aggregate, f.failedProjectId);
    final passed = a
        .offerCandidatesForEngineer('eng-01')
        .firstWhere(
          (c) => c.stage == PublicDemoOfferCandidateStage.clientInterviewPassed,
        );
    a = a.recordOfferCandidateOrder(
      engineerId: 'eng-01',
      projectId: passed.projectId,
    );
    expect(engineer(a, 'eng-01').stage, PublicDemoSalesStage.ordered);
    expect(a.hasSecuredPlacement('eng-01'), isTrue);
    expect(a.canResumeSelling('eng-01'), isFalse);
  });

  test('契約が終わって待機に戻った人の古い受注候補は、再営業を止めない', () {
    // 新しい営業で不合格になった人は、過去の ordered 候補があっても再営業できる.
    final f = failedPrimary();
    expect(f.aggregate.canResumeSelling('eng-01'), isTrue);
  });
}
