import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_privacy_cert.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_reputation.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_welfare.dart';

PublicDemoReputationBreakdown _breakdown({
  int month = 16,
  int departures = 0,
  List<int> satisfaction = const [60, 60],
  int renewals = 0,
  PublicDemoWelfarePackage welfare = PublicDemoWelfarePackage.basic,
  List<PublicDemoCertKind> acquired = const [],
  int bonus = 0,
  int events = 0,
}) => PublicDemoReputation.breakdownFor(
  month: month,
  departures: departures,
  satisfaction: satisfaction,
  renewals: renewals,
  welfare: welfare,
  acquired: acquired,
  bonus: bonus,
  events: events,
);

void main() {
  group('評判の内訳（下がる理由を開示する）', () {
    test('退職・満足度の低い社員の理由と数字が1行ずつ残る', () {
      final b = _breakdown(departures: 1, satisfaction: [30, 35, 80]);
      expect(b.total, -14);
      expect(b.reasonText, contains('退職1人 −10'));
      expect(b.reasonText, contains('満足度の低い社員2人 −4'));
    });

    test('古い計算（退職・満足度・良い月）と、回復なしの内訳の合計は一致する', () {
      for (final departures in [0, 1, 2]) {
        for (final sat in [
          [20, 90],
          [75, 80],
          [10, 15, 20, 25],
        ]) {
          expect(
            _breakdown(departures: departures, satisfaction: sat).total,
            PublicDemoReputation.monthlyDeltaFor(
              departures: departures,
              satisfaction: sat,
            ),
          );
        }
      }
    });
  });

  group('回復手段（小幅）', () {
    test('契約更新が通った月は+1', () {
      final b = _breakdown(renewals: 2);
      expect(b.total, PublicDemoReputation.renewalGain);
      expect(b.reasonText, contains('契約更新 +1'));
    });

    test('福利厚生: 手厚いは毎月+1、充実は3か月に1回+1、基本はなし', () {
      expect(
        _breakdown(welfare: PublicDemoWelfarePackage.generous).total,
        PublicDemoReputation.generousWelfareGain,
      );
      final fulfilling = [
        for (var month = 16; month < 28; month++)
          _breakdown(
            month: month,
            welfare: PublicDemoWelfarePackage.fulfilling,
          ).total,
      ];
      expect(fulfilling.where((v) => v == 1).length, 4);
      expect(_breakdown(welfare: PublicDemoWelfarePackage.basic).total, 0);
    });

    test('認証の取得: Pマーク+5・ISMS+8（1回だけ）', () {
      expect(
        _breakdown(acquired: [PublicDemoCertKind.pmark]).total,
        PublicDemoReputation.pmarkGain,
      );
      expect(
        _breakdown(acquired: [PublicDemoCertKind.isms]).total,
        PublicDemoReputation.ismsGain,
      );
    });

    test('毎月の回復（契約更新＋福利厚生）は上限を超えない', () {
      final b = _breakdown(
        renewals: 5,
        welfare: PublicDemoWelfarePackage.generous,
        satisfaction: [50, 50],
      );
      expect(
        b.total,
        lessThanOrEqualTo(PublicDemoReputation.maxMonthlyRecovery),
      );
    });

    test('回復だけでは退職1人ぶん（−10）を打ち消せない（小幅）', () {
      final recover = _breakdown(
        renewals: 3,
        welfare: PublicDemoWelfarePackage.generous,
        bonus: 3,
        satisfaction: [50, 50],
      );
      expect(recover.total, lessThan(PublicDemoReputation.departurePenalty));
    });
  });

  group('評判0でも応募が止まらない下限', () {
    test('有料求人の応募は、評判0〜100のどこでも1人以上残る', () {
      for (var reputation = 0; reputation <= 100; reputation++) {
        for (var count = 1; count <= 5; count++) {
          expect(
            PublicDemoReputation.paidApplicantsAfter(reputation, count),
            greaterThanOrEqualTo(PublicDemoReputation.guaranteedPaidApplicants),
            reason: '評判$reputation・応募$count人',
          );
        }
        expect(PublicDemoReputation.paidApplicantsAfter(reputation, 0), 0);
      }
    });

    test('評判が低いと1人減る（2人以上のとき）が、0まで下がっても減り方は同じ', () {
      expect(PublicDemoReputation.paidApplicantsAfter(39, 3), 2);
      expect(PublicDemoReputation.paidApplicantsAfter(0, 3), 2);
      expect(PublicDemoReputation.paidApplicantsAfter(50, 3), 3);
      expect(PublicDemoReputation.paidApplicantsAfter(0, 1), 1);
    });

    test('希望給与の上乗せは、評判が下限以下ならそれ以上悪くならない（最大+3万）', () {
      final atFloor = PublicDemoReputation.salaryPremiumFor(
        PublicDemoReputation.effectFloor,
      );
      for (
        var reputation = 0;
        reputation <= PublicDemoReputation.effectFloor;
        reputation++
      ) {
        expect(PublicDemoReputation.salaryPremiumFor(reputation), atFloor);
      }
      expect(atFloor, lessThanOrEqualTo(PublicDemoReputation.salaryStep * 3));
    });
  });
}
