import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_applicant.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_journey.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_team.dart';

import 'test_support/public_demo_sales_rep_test_helpers.dart';
import 'test_support/public_demo_strategy_bot.dart';

/// 営業担当の応募者（2026-12-17 Owner指示）: 初月から雇えない。募集が
/// 開いてから、技術者と同じく 履歴書 → 面接 → 採用の提示（成功率つき）→
/// 翌月入社. 早川 誠は固定の採用カードではなく、応募者の一人.
void main() {
  /// 募集が開いた後の月（ボットの盤面）. 営業の人がいない.
  PublicDemoAggregate openBoard(int seed) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null &&
            a.recruitmentUnlocked &&
            a.state.month <= PublicDemoSalesRep.lastHireMonth &&
            !a.management.hasSalesStaff &&
            a.management.salesApplicant == null &&
            a.state.canUseRecruitmentMediaInMonth(a.state.month) &&
            a.state.salesRemaining > 0) {
          found = a;
        }
      },
    );
    return found!;
  }

  test('4月は営業担当を雇えない（応募者もいない）', () {
    final april = PublicDemoAggregate.initial();
    expect(PublicDemoSalesRep.canHire(april.state), isFalse);
    expect(april.management.salesApplicant, isNull);
    expect(april.canOfferSalesApplicant, isFalse);
  });

  test('求人を出すと、営業の応募が来ることがある（来ない月もある）', () {
    var arrived = 0;
    var none = 0;
    for (var seed = 0; seed < 20; seed++) {
      final board = openBoard(seed);
      final next = board.recruitSalesJob(paid: false);
      final applicant = next.management.salesApplicant;
      if (applicant == null) {
        none++;
        continue;
      }
      arrived++;
      expect(
        PublicDemoSalesApplicant.names,
        contains(applicant.name),
      );
      expect(applicant.interviewed, isFalse);
      expect(
        next.management.events.last.kind,
        PublicDemoManagementEventKind.salesApplicantArrived,
      );
    }
    expect(arrived, greaterThan(0));
    expect(none, greaterThan(0));
  });

  test('早川 誠は応募者の一人として来る（顔は早川 誠の絵）', () {
    final names = {
      for (var seed = 0; seed < 3; seed++)
        PublicDemoSalesApplicant.nth(runSeed: seed, met: 0, month: 5).name,
    };
    expect(names, contains('早川 誠'));
    expect(names.length, greaterThan(1));
    expect(
      PublicDemoSalesApplicant.personIdFor('早川 誠'),
      PublicDemoSalesRep.personId,
    );
    expect(
      PublicDemoSalesApplicant.personIdFor('真田 修'),
      isNot(PublicDemoSalesRep.personId),
    );
  });

  test('面接は行動1。面接の前は採用を提示できない', () {
    final board = withSalesApplicant(openBoard(0));
    expect(board.canOfferSalesApplicant, isFalse);
    expect(identical(board.offerSalesApplicant(), board), isTrue);
    final interviewed = board.interviewSalesApplicant();
    expect(
      interviewed.state.salesRemaining,
      board.state.salesRemaining - 1,
    );
    expect(interviewed.management.salesApplicant!.interviewed, isTrue);
    expect(interviewed.canOfferSalesApplicant, isTrue);
  });

  test('採用の提示は成功率つき: 受ければ翌月入社、断られれば応募者はいなくなる', () {
    var hired = 0;
    var declined = 0;
    for (var seed = 0; seed < 20; seed++) {
      final board = withSalesApplicant(openBoard(seed), interviewed: true);
      expect(board.salesOfferChance, PublicDemoSalesApplicant.baseOfferChance);
      final next = board.offerSalesApplicant();
      expect(next.management.salesApplicant, isNull);
      if (next.management.salesRepHiredMonth == board.state.month) {
        hired++;
        expect(next.salesRepName, '早川 誠');
        expect(next.management.salesRepActiveIn(board.state.month), isFalse);
        expect(next.management.salesRepActiveIn(board.state.month + 1), isTrue);
      } else {
        declined++;
        expect(next.management.salesRepHiredMonth, isNull);
        expect(
          next.management.events.last.kind,
          PublicDemoManagementEventKind.salesOfferDeclined,
        );
      }
    }
    expect(hired, greaterThan(declined));
    expect(declined, greaterThan(0));
  });

  test('見送ると応募者はいなくなり、人件費は増えない', () {
    final board = withSalesApplicant(openBoard(0));
    final next = board.declineSalesApplicant();
    expect(next.management.salesApplicant, isNull);
    expect(next.management.salesRepHiredMonth, isNull);
  });

  test('営業の人が上限（3名）までいると、営業の求人は出せない', () {
    final board = withSalesRepHired(openBoard(0));
    // 1人いても、まだ求人は出せる.
    expect(board.salesRecruitBlockReason(paid: false), isNull);
    final json = board.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    PublicDemoSalesMember member(int i) => PublicDemoSalesMember(
      id: 'm$i',
      name: 'テスト$i',
      hiredMonth: 4,
      salary: 200000,
      profile: PublicDemoSalesProfile.standard,
    );
    management['journey'] = PublicDemoJourney(
      salesTeam: PublicDemoSalesTeam(members: [member(1), member(2)]),
    ).toJson();
    state['management'] = management;
    final full = PublicDemoAggregate.fromJson({...json, 'state': state});
    expect(full.management.salesStaffCount, 3);
    expect(full.salesRecruitBlockReason(paid: false), contains('いっぱい'));
    expect(identical(full.recruitSalesJob(paid: false), full), isTrue);
  });

  test('応募者と雇った人の名前はセーブを往復する', () {
    final board = withSalesApplicant(openBoard(0), interviewed: true);
    final json = board.toJson();
    final restored = PublicDemoAggregate.fromJson(json);
    expect(restored.management.salesApplicant!.name, '早川 誠');
    expect(restored.management.salesApplicant!.interviewed, isTrue);
    expect(restored.toJson().toString(), json.toString());
    // 名前を残していない以前のセーブは早川 誠.
    final legacy = withSalesRepHired(PublicDemoAggregate.initial());
    expect(legacy.salesRepName, '早川 誠');
  });
}
