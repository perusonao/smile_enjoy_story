import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_journey.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_applicant.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_team.dart';

import 'test_support/public_demo_sales_rep_test_helpers.dart';
import 'test_support/public_demo_strategy_bot.dart';

/// 営業の複数採用・能力幅（Owner決定 2026-12-20）.
void main() {
  PublicDemoSalesProfile profile(
    PublicDemoTraitBand n,
    PublicDemoTraitBand s,
    PublicDemoTraitBand p,
  ) => PublicDemoSalesProfile(negotiation: n, sociability: s, proposal: p);

  const high = PublicDemoTraitBand.high;
  const mid = PublicDemoTraitBand.medium;
  const low = PublicDemoTraitBand.low;

  PublicDemoAggregate board() {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      0,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null &&
            a.recruitmentUnlocked &&
            a.state.month <= PublicDemoSalesRep.lastHireMonth &&
            a.state.month >= 6 &&
            !a.management.hasSalesStaff &&
            a.management.salesApplicant == null) {
          found = a;
        }
      },
    );
    return found!;
  }

  PublicDemoAggregate withTeam(PublicDemoAggregate a, PublicDemoSalesTeam t) {
    final json = a.toJson();
    final state = Map<String, dynamic>.from(json['state'] as Map);
    final management = Map<String, dynamic>.from(
      (state['management'] as Map?) ?? const {},
    );
    management['journey'] = PublicDemoJourney(salesTeam: t).toJson();
    state['management'] = management;
    return PublicDemoAggregate.fromJson({...json, 'state': state});
  }

  group('能力と月給', () {
    test('希望月給は18万〜40万円の幅で、能力が高いほど高い', () {
      final bySalary = <int, List<int>>{};
      var min = 1 << 30, max = 0;
      for (var seed = 0; seed < 300; seed++) {
        final a = PublicDemoSalesApplicant.nth(
          runSeed: seed,
          met: seed % 4,
          month: 6,
        );
        final salary = a.requestedSalary;
        if (salary < min) min = salary;
        if (salary > max) max = salary;
        (bySalary[a.abilities.score] ??= []).add(salary);
      }
      expect(min, greaterThanOrEqualTo(180000));
      expect(max, lessThanOrEqualTo(400000));
      expect(max - min, greaterThanOrEqualTo(150000));
      double mean(List<int> l) => l.reduce((a, b) => a + b) / l.length;
      final scores = bySalary.keys.toList()..sort();
      expect(scores.length, greaterThan(3));
      for (var i = 1; i < scores.length; i++) {
        expect(
          mean(bySalary[scores[i]]!),
          greaterThan(mean(bySalary[scores[i - 1]]!)),
        );
      }
    });

    test('能力は高・中・低に幅がある（同じ人はいつも同じ）', () {
      final seen = <PublicDemoTraitBand>{};
      for (var seed = 0; seed < 100; seed++) {
        final a = PublicDemoSalesApplicant.nth(runSeed: seed, met: 0, month: 5);
        seen.addAll([
          a.abilities.negotiation,
          a.abilities.sociability,
          a.abilities.proposal,
        ]);
        final again = PublicDemoSalesApplicant.nth(
          runSeed: seed,
          met: 0,
          month: 5,
        );
        expect(again.toJson(), a.toJson());
      }
      expect(seen, PublicDemoTraitBand.values.toSet());
    });

    test('標準的な営業（交渉中・社交高・提案中）は今までと同じ行動+2', () {
      expect(PublicDemoSalesProfile.standard.capacity, 2);
      expect(PublicDemoSalesTeam.empty.rep1Salary, 220000);
    });

    test('応募者の能力は面接まで画面に出さない前提で、セーブに往復する', () {
      final a = PublicDemoSalesApplicant.nth(runSeed: 3, met: 1, month: 6);
      final back = PublicDemoSalesApplicant.fromJson(a.toJson());
      expect(back.requestedSalary, a.requestedSalary);
      expect(back.abilities, a.abilities);
      // 以前のセーブの応募者: 月給22万・標準.
      final legacy = PublicDemoSalesApplicant.fromJson({
        'id': 'sales-applicant-1',
        'name': '早川 誠',
        'background': '法人営業6年',
        'appliedMonth': 5,
      });
      expect(legacy.requestedSalary, 220000);
      expect(legacy.abilities, PublicDemoSalesProfile.standard);
      expect(legacy.toJson().containsKey('salary'), isFalse);
    });
  });

  group('複数採用の効き', () {
    test('行動は人数が増えるほど1人あたり減る（2人目以降は逓減）', () {
      final a = board();
      PublicDemoSalesMember m(String id, PublicDemoSalesProfile p) =>
          PublicDemoSalesMember(
            id: id,
            name: id,
            hiredMonth: 4,
            salary: 230000,
            profile: p,
          );
      final month = a.state.month;
      int cap(List<PublicDemoSalesMember> members) =>
          PublicDemoSalesRep.memberCapacityIn(
            withTeam(a, PublicDemoSalesTeam(members: members)).state,
            month: month,
          );
      final top = profile(high, high, high);
      final std = PublicDemoSalesProfile.standard;
      final weak = profile(low, low, low);
      expect(cap([]), 0);
      expect(cap([m('a', top)]), 3);
      expect(cap([m('a', std)]), 2);
      expect(cap([m('a', weak)]), 1);
      expect(cap([m('a', std), m('b', std)]), 3);
      expect(cap([m('a', std), m('b', std), m('c', std)]), 3);
      expect(cap([m('a', top), m('b', top), m('c', top)]), 6);
      // 弱い2人目は行動を増やさない.
      expect(cap([m('a', std), m('b', weak)]), 2);
    });

    test('単価交渉・提案・新契約の上乗せは能力が高いほど大きく、2人目は小さい', () {
      final a = board();
      PublicDemoSalesMember m(String id, PublicDemoSalesProfile p) =>
          PublicDemoSalesMember(
            id: id,
            name: id,
            hiredMonth: 4,
            salary: 230000,
            profile: p,
          );
      final month = a.state.month;
      PublicDemoAggregate team(List<PublicDemoSalesMember> l) =>
          withTeam(a, PublicDemoSalesTeam(members: l));
      int nego(PublicDemoAggregate x) =>
          PublicDemoSalesRep.negotiationBonusIn(x.state, month: month);
      int prem(PublicDemoAggregate x) =>
          PublicDemoSalesRep.newContractPremiumIn(x.state, month: month);
      final good = profile(high, mid, high);
      final bad = profile(low, mid, low);
      expect(
        nego(team([m('a', good)])),
        greaterThan(nego(team([m('a', bad)]))),
      );
      expect(
        prem(team([m('a', good)])),
        greaterThan(prem(team([m('a', bad)]))),
      );
      final one = nego(team([m('a', good)]));
      final two = nego(team([m('a', good), m('b', good)]));
      expect(two, greaterThan(one));
      expect(two, lessThan(one * 2));
      expect(nego(a), 0);
    });

    test('人件費は月給ぶん（社会保険込み）. 1人目の枠は22万円のまま', () {
      final a = board();
      final month = a.state.month;
      expect(
        PublicDemoSalesRep.hiredLaborIn(a.management, month: month + 1),
        0,
      );
      final legacy = withSalesRepHired(a, month: month - 2);
      expect(
        PublicDemoSalesRep.hiredLaborIn(legacy.management, month: month),
        PublicDemoSalesRep.monthlyLaborCost,
      );
      final two = withTeam(
        legacy,
        PublicDemoSalesTeam(
          members: [
            PublicDemoSalesMember(
              id: 'x',
              name: 'テスト',
              hiredMonth: month - 1,
              salary: 300000,
              profile: profile(high, high, mid),
            ),
          ],
        ),
      );
      expect(
        PublicDemoSalesRep.hiredLaborIn(two.management, month: month),
        PublicDemoSalesRep.monthlyLaborCost +
            PublicDemoSalesRep.hiredLaborIn(
              withTeam(
                a,
                PublicDemoSalesTeam(
                  members: [
                    PublicDemoSalesMember(
                      id: 'x',
                      name: 'テスト',
                      hiredMonth: month - 1,
                      salary: 300000,
                      profile: profile(high, high, mid),
                    ),
                  ],
                ),
              ).management,
              month: month,
            ),
      );
    });

    test('社交性の高い営業ほど、客先担当者との関係が上がりやすい', () {
      final a = board();
      final month = a.state.month;
      int gain(PublicDemoSalesProfile p) =>
          PublicDemoSalesRep.contactGainBonusIn(
            withTeam(
              a,
              PublicDemoSalesTeam(
                members: [
                  PublicDemoSalesMember(
                    id: 'a',
                    name: 'a',
                    hiredMonth: 3,
                    salary: 230000,
                    profile: p,
                  ),
                ],
              ),
            ).state,
            month: month,
          );
      expect(
        gain(profile(mid, high, mid)),
        greaterThan(gain(profile(mid, mid, mid))),
      );
      expect(
        gain(profile(mid, mid, mid)),
        greaterThan(gain(profile(mid, low, mid))),
      );
      expect(PublicDemoSalesRep.contactGainBonusIn(a.state, month: month), 0);
    });
  });

  group('採用と締め', () {
    test('2人目の採用は名簿に入り、翌月から働く', () {
      PublicDemoAggregate? hired;
      for (var seed = 0; seed < 30 && hired == null; seed++) {
        final base = withSalesRepHired(board(), month: 4);
        final applicant = PublicDemoSalesApplicant.nth(
          runSeed: seed,
          met: 1,
          month: base.state.month,
        ).markInterviewed();
        final json = base.toJson();
        final state = Map<String, dynamic>.from(json['state'] as Map);
        final management = Map<String, dynamic>.from(
          (state['management'] as Map?) ?? const {},
        );
        management['salesApplicant'] = applicant.toJson();
        management['salesApplicantsMet'] = 2;
        state['management'] = management;
        final withApp = PublicDemoAggregate.fromJson({...json, 'state': state});
        final next = withApp.offerSalesApplicant();
        if (next.salesTeam.members.isNotEmpty) hired = next;
        if (hired != null) {
          final m = next.salesTeam.members.single;
          expect(m.name, applicant.name);
          expect(m.salary, applicant.requestedSalary);
          expect(m.profile, applicant.abilities);
          expect(next.management.salesStaffCount, 2);
          expect(next.management.salesRepActiveIn(next.state.month), isTrue);
          expect(m.activeIn(next.state.month), isFalse);
          expect(m.activeIn(next.state.month + 1), isTrue);
        }
      }
      expect(hired, isNotNull);
    });

    test('ボットで3人まで採る方針でも、行動の数は能力の合計と毎月ぴったり合う', () {
      for (final style in [
        PublicDemoSalesStyle.all,
        PublicDemoSalesStyle.smart,
      ]) {
        var maxStaff = 0;
        for (var seed = 0; seed < 8; seed++) {
          PublicDemoSalesStyle.using(style, () {
            PublicDemoStrategyBot.run(
              seed,
              PublicDemoStrategyPolicy.growthWithLoan.withSalesRep(5),
              playMode: PublicDemoPlayMode.fixedYears(2),
              onMonthStart: (a) {
                if (a.state.financialStatus.isTerminal) return;
                if (a.management.salesStaffCount > maxStaff) {
                  maxStaff = a.management.salesStaffCount;
                }
                expect(
                  a.state.salesCapacity,
                  PublicDemoSalesRep.salesCapacityFor(
                    a.state,
                    month: a.state.month,
                  ),
                  reason: '${style.name} seed $seed month ${a.state.month}',
                );
                expect(
                  a.management.salesStaffCount,
                  lessThanOrEqualTo(PublicDemoSalesTeam.maxStaff),
                );
              },
            );
          });
        }
        if (style == PublicDemoSalesStyle.all) {
          expect(maxStaff, greaterThanOrEqualTo(2));
        }
      }
    });
  });

  group('セーブ', () {
    test('営業チームが空なら、保存に出ない（以前のセーブと同一）', () {
      expect(PublicDemoSalesTeam.empty.toJson(), isEmpty);
      expect(const PublicDemoJourney().toJson(), isEmpty);
    });

    test('名簿と1人目の月給・能力は往復する', () {
      final team = PublicDemoSalesTeam(
        legacySalary: 195000,
        legacyProfile: profile(low, mid, high),
        recruitedMonths: const [6, 8],
        members: [
          PublicDemoSalesMember(
            id: 'sales-applicant-2',
            name: '吉田 茜',
            hiredMonth: 9,
            salary: 310000,
            profile: profile(high, high, mid),
          ),
        ],
      );
      final back = PublicDemoSalesTeam.fromJson(team.toJson());
      expect(back.toJson(), team.toJson());
      expect(back.rep1Salary, 195000);
      expect(back.members.single.profile, profile(high, high, mid));
      final a = withTeam(board(), team);
      final restored = PublicDemoAggregate.fromJson(a.toJson());
      expect(restored.toJson().toString(), a.toJson().toString());
      expect(restored.salesTeam.members.single.name, '吉田 茜');
    });

    test('壊れた営業チームは読み込みで弾く', () {
      expect(
        () => PublicDemoSalesTeam.fromJson({
          'members': [
            {'id': 'x', 'name': 'y', 'hired': 4, 'salary': -1, 'profile': {}},
          ],
        }),
        throwsFormatException,
      );
    });
  });
}
