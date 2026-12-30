// 定期テストプレイ夜の回（2026-12-23）の高優先度の指摘の再現テスト.
// 1. 稼ぐ力・企業価値の内訳と表示が1〜3万円ずれる
// 3. 同席の助言とカードの文言・成功率が逆向き
// 4. 提案前の助言が待機者の経験と合わない
// （2. 採用の提示の文言は public_demo_hiring_interview_test.dart）
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_enterprise_value.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview_judgement.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_numbers.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_partner_staff.dart';
import 'package:smile_enjoy_story/domain/models/programming_language.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_sheet.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_value_breakdown.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

const _policies = [
  PublicDemoStrategyPolicy.conservative,
  PublicDemoStrategyPolicy.balanced,
  PublicDemoStrategyPolicy.growth,
  PublicDemoStrategyPolicy.poorDecisions,
  PublicDemoStrategyPolicy.growthWithLoan,
];

/// 通しプレイの各月の盤面.
List<PublicDemoAggregate> _boards() {
  final boards = <PublicDemoAggregate>[];
  for (final policy in _policies) {
    for (var seed = 1; seed <= 4; seed++) {
      PublicDemoStrategyBot.run(seed, policy, onMonthStart: boards.add);
    }
  }
  return boards;
}

/// 画面の万円の整数（「−380万円」→ -380）.
int _man(int yen) => PublicDemoNumbers.man(yen);

void main() {
  group('1. 稼ぐ力・企業価値の内訳と表示が一致する', () {
    test('端数があっても、万円の内訳を足し引きすると表示の企業価値になる', () {
      // 会計の4月: 純資金400万円＋稼ぐ力0−待機380万円が「21万円」だった
      // 形（端数つきの現金と待機）.
      const v = PublicDemoEnterpriseValueBreakdown(
        cash: 4004999,
        pendingRevenue: 0,
        loanBalance: 0,
        monthlyGrossProfit: 0,
        monthlyWaitingCost: 633000,
        averageSatisfaction: 80,
        retentionCoefficient: 1.0,
      );
      expect(_man(v.netCash), 400);
      expect(_man(v.value), _man(v.netCash) - _man(v.waitingCost));
      // 敷金・売掛金・借入の端数も、項目ごとに丸めてから足す.
      const w = PublicDemoEnterpriseValueBreakdown(
        cash: 2154000,
        pendingRevenue: 4000,
        loanBalance: 0,
        officeDeposit: 4000,
        monthlyGrossProfit: 1000000,
        monthlyWaitingCost: 0,
        averageSatisfaction: 80,
        retentionCoefficient: 1.0,
      );
      expect(_man(w.value), _man(w.netCash) + _man(w.earningPower));
      expect(
        _man(w.netCash),
        _man(w.cash) + _man(w.pendingRevenue) + _man(w.officeDeposit),
      );
    });

    test('社員カード（とBP）の粗利の合計 ＝ 上部の稼ぐ力。内訳の文も合う', () {
      var checked = 0;
      var withGross = 0;
      for (final policy in _policies) {
        for (var seed = 1; seed <= 6; seed++) {
          void check(PublicDemoAggregate a) {
            final reason = '$policy seed $seed month ${a.state.month}';
            final display = PublicDemoFrameDisplay.of(a);
            var sum = 0;
            for (final card in PublicDemoEmployeeCardData.ofAll(a)) {
              if (card.working && card.rate != null) sum += card.grossProfit;
            }
            for (final c in PublicDemoPartnerStaff.activeIn(
              a.management,
              a.state.month,
            )) {
              sum += PublicDemoNumbers.grossYen(c.rate, c.payment);
            }
            expect(_man(display.earningPower), _man(sum), reason: reason);
            if (sum != 0) withGross++;

            final v = a.enterpriseValue;
            // 表示する万円どうしの足し引き ＝ 表示する企業価値.
            expect(
              _man(v.value),
              _man(v.netCash) +
                  _man(v.earningPower) -
                  _man(v.unprovenDiscount) -
                  _man(v.retentionDiscount) -
                  _man(v.partnerShortfall) +
                  _man(v.inHouseValue) -
                  _man(v.waitingCost) -
                  _man(v.fixedCost) -
                  _man(v.bonusReserve) -
                  _man(v.departureLoss) -
                  _man(v.creditPenalty),
              reason: reason,
            );
            expect(
              _man(v.netCash),
              _man(v.cash) +
                  _man(v.pendingRevenue) -
                  _man(v.loanBalance) +
                  _man(v.officeDeposit),
              reason: reason,
            );
            expect(
              PublicDemoValueBreakdownText.line(v, publicDemoManYen),
              contains('稼ぐ力 ${publicDemoManYen(v.earningPower)}'),
              reason: reason,
            );
            checked++;
          }

          PublicDemoStrategyBot.run(seed, policy, onMonthStart: check);
        }
      }
      expect(checked, greaterThan(200));
      expect(withGross, greaterThan(100));
    });
  });

  group('3. 同席の助言・カード文言・成功率が同じ向き', () {
    test('どの向きでも、反対の材料はカードに出ず、成功率も逆転しない', () {
      final fits = <PublicDemoAttendFit>{};
      var checked = 0;
      for (final a in _boards()) {
        for (final project in a.projectCandidatesForMonth(a.state.month)) {
          for (final engineer in PublicDemoSalesDecisions.idleEngineers(a)) {
            if (a.proposalBlockReason(engineer.id, project.id) != null) {
              continue;
            }
            final game = PublicDemoSalesDecisions.propose(
              a,
              engineerId: engineer.id,
              projectId: project.id,
            ).aggregate;
            final plan = game.interviewPlanFor(engineer.id, partner: true);
            if (plan == null) continue;
            final spec = PublicDemoDecisions.specFor(
              game,
              PublicDemoPendingDecision(
                id: 'attend-${engineer.id}',
                kind: PublicDemoDecisionKind.attendInterview,
                title: '',
                detail: '',
                costLabel: '',
                importance: 0,
                engineerId: engineer.id,
              ),
            );
            final attend = spec.options
                .where((o) => o.id == 'attend')
                .firstOrNull;
            final alone = spec.options
                .where((o) => o.id == 'alone')
                .firstOrNull;
            if (attend == null || alone == null) continue;
            final advice = plan.advice;
            fits.add(advice.fit);
            checked++;
            final reason = '${engineer.id} ${project.id} ${advice.headline}';
            // index は 高=0・中=1・低=2.
            switch (advice.fit) {
              case PublicDemoAttendFit.attend:
                expect(attend.merit, advice.reason, reason: reason);
                expect(attend.demerit, '行動を1回使う', reason: reason);
                expect(alone.merit, isNull, reason: reason);
                expect(
                  attend.chance!.index,
                  lessThanOrEqualTo(alone.chance!.index),
                  reason: reason,
                );
              case PublicDemoAttendFit.alone:
                expect(attend.merit, isNull, reason: reason);
                expect(attend.demerit, contains(advice.reason), reason: reason);
                expect(alone.merit, advice.reason, reason: reason);
                expect(alone.demerit, isNull, reason: reason);
                expect(
                  alone.chance!.index,
                  lessThanOrEqualTo(attend.chance!.index),
                  reason: reason,
                );
              case PublicDemoAttendFit.either:
                expect(spec.hiyoriOpinion, contains('どちらでも同じ'), reason: reason);
                expect(attend.merit, contains('どちらでも同じ'), reason: reason);
                expect(alone.merit, contains('どちらでも同じ'), reason: reason);
                // 成功率は判定の計算の値をそのまま出す（2026-12-24 夜）。差は
                // 「どちらでも同じ」の幅の中.
                int percent(PublicDemoDecisionOption o) =>
                    int.parse(o.chanceNote!.replaceAll('%', ''));
                expect(
                  (percent(attend) - percent(alone)).abs(),
                  lessThanOrEqualTo(PublicDemoAttendAdvice.tiltLimit),
                  reason: reason,
                );
            }
          }
        }
      }
      expect(checked, greaterThan(100));
      expect(fits, containsAll(PublicDemoAttendFit.values));
    });
  });

  group('4. 提案前の助言は、待機者の経験と案件の条件に合う', () {
    PublicDemoOfferFit fit({
      required bool holds,
      required int months,
      required int chance,
    }) => PublicDemoOfferFit(
      language: ProgrammingLanguage.php,
      relevantMonths: months,
      holdsLanguage: holds,
      requiredYears: 2,
      chance: chance,
    );

    test('条件に届く案件がなければ、届かないこと・出せること・見込みを言う', () {
      final text = PublicDemoSalesDecisions.proposalProjectsOpinion([
        fit(holds: false, months: 12, chance: 80),
      ], whenReachable: '経験が条件に届く案件を選びましょう。');
      expect(text, contains('届く案件はありません'));
      expect(text, contains('出せます'));
      expect(text, contains('「高」'));
      expect(
        PublicDemoSalesDecisions.proposalProjectsOpinion([
          fit(holds: true, months: 36, chance: 80),
        ], whenReachable: '経験が条件に届く案件を選びましょう。'),
        '経験が条件に届く案件を選びましょう。',
      );
    });

    test('どの案件の判断でも、「届く人」と言うのは届く人がいるときだけ', () {
      var reachable = 0;
      var unreachable = 0;
      for (final a in _boards()) {
        for (final project in a.projectCandidatesForMonth(a.state.month)) {
          final spec = PublicDemoDecisions.specFor(
            a,
            PublicDemoPendingDecision(
              id: 'project-${project.id}',
              kind: PublicDemoDecisionKind.proposeProject,
              title: project.title,
              detail: '',
              costLabel: '',
              importance: 0,
              projectId: project.id,
            ),
          );
          final fits = [
            for (final o in spec.options)
              if (o.personId != null && o.disabledReason == null)
                a.offerFitFor(o.personId!, project.id),
          ];
          if (fits.isEmpty || fits.any((f) => f == null)) continue;
          final reason = '${a.state.month} ${spec.hiyoriOpinion}';
          if (fits.any((f) => PublicDemoSalesDecisions.meetsRequirement(f!))) {
            expect(spec.hiyoriOpinion, contains('条件に届くのは'), reason: reason);
            reachable++;
          } else {
            expect(spec.hiyoriOpinion, contains('条件に届く人はいません'), reason: reason);
            expect(spec.hiyoriOpinion, contains('出せます'));
            expect(spec.hiyoriOpinion, contains('見込みは「'));
            unreachable++;
          }
        }
      }
      expect(reachable, greaterThan(0));
      expect(unreachable, greaterThan(0));
    });
  });
}
