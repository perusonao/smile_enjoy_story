// BP人材（Owner決定 2026-12-18）: 協力会社（BP）の人を取引先の案件へ出す.
// 解放・粗利・面談の見込み・契約の終わり・お金の流れ・セーブ.
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/domain/domain.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_partner_staff.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';

import 'test_support/public_demo_strategy_bot.dart';

/// 2年プレイの [month] の始まり（ボットが standard で遊んだ盤面）.
PublicDemoAggregate _year2Start(int seed, {int month = 17}) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.standard,
    playMode: PublicDemoPlayMode.fixedYears(2),
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) found ??= aggregate;
    },
  );
  return found!;
}

/// [aggregate] で、最初に決まるBPの提案（無ければ null）.
({PublicDemoAggregate before, PublicDemoAggregate after})? _firstWin(
  PublicDemoAggregate aggregate,
) {
  for (final candidate in aggregate.partnerCandidates) {
    for (final projectId in aggregate.partnerProjectIds) {
      if (aggregate.partnerProjectBlockReason(projectId) != null) continue;
      final after = aggregate.proposePartner(candidate.id, projectId);
      if (after.management.partnerContracts.length >
          aggregate.management.partnerContracts.length) {
        return (before: aggregate, after: after);
      }
    }
  }
  return null;
}

/// 2年目に決まるBPの提案を、シードを変えて探す.
({PublicDemoAggregate before, PublicDemoAggregate after}) _someWin() {
  for (var seed = 0; seed < 40; seed++) {
    final aggregate = _year2Start(seed);
    if (aggregate.state.financialStatus.isTerminal) continue;
    final win = _firstWin(aggregate);
    // 粗利を比べるので、自社で採った社員がいる盤面にする.
    if (win != null && win.before.workflow.joinedApplicants.isNotEmpty) {
      return win;
    }
  }
  fail('BPが決まる盤面が見つからない');
}

void main() {
  const codec = PublicDemoSaveCodec();

  group('解放', () {
    test('2年目から、または社員5名以上', () {
      expect(
        PublicDemoPartnerStaff.unlockReason(year: 1, engineerCount: 4),
        '2年目から、または社員5名以上で使える',
      );
      expect(
        PublicDemoPartnerStaff.unlockReason(year: 2, engineerCount: 2),
        isNull,
      );
      expect(
        PublicDemoPartnerStaff.unlockReason(year: 1, engineerCount: 5),
        isNull,
      );
    });

    test('始めたばかりは出せず、候補もない', () {
      final start = PublicDemoAggregate.initial(runSeed: 7);
      expect(start.partnerUnlocked, isFalse);
      expect(start.partnerCandidates, isEmpty);
      expect(start.partnerBlockReason('bp-4-0'), isNotNull);
      expect(identical(start.proposePartner('bp-4-0', 'x'), start), isTrue);
    });

    test('2年目には毎月2人が紹介される', () {
      final aggregate = _year2Start(0);
      expect(aggregate.partnerUnlocked, isTrue);
      expect(
        aggregate.partnerCandidates,
        hasLength(PublicDemoPartnerStaff.candidatesPerMonth),
      );
      for (final c in aggregate.partnerCandidates) {
        expect(c.id, startsWith('bp-17-'));
        expect(c.experienceYears, inInclusiveRange(2, 7));
      }
    });
  });

  group('粗利と見込み', () {
    test('支払いは単価の8割＋経験年数%（1万円単位で切り上げ）、粗利は2割以下', () {
      expect(PublicDemoPartnerStaff.paymentFor(600000, 85), 510000);
      expect(PublicDemoPartnerStaff.paymentFor(555000, 83), 470000);
      for (var years = 2; years <= 7; years++) {
        final share = PublicDemoPartnerStaff.baseSharePercent + years;
        for (final rate in [450000, 620000, 750000]) {
          final gross = rate - PublicDemoPartnerStaff.paymentFor(rate, share);
          expect(gross, greaterThan(0));
          expect(gross, lessThanOrEqualTo(rate * 18 ~/ 100));
        }
      }
    });

    test('自社社員より粗利が薄い（同じ案件の自社社員の給与を引いた額より小さい）', () {
      final win = _someWin();
      final contract = win.after.management.partnerContracts.last;
      final staff = win.before.workflow.joinedApplicants;
      expect(staff, isNotEmpty);
      for (final hire in staff) {
        final salary =
            hire.raisedMonthlySalary ??
            hire.acceptedMonthlySalary ??
            hire.requestedMonthlySalary;
        expect(
          contract.gross,
          lessThan(contract.rate - salary),
          reason: '${hire.name}を同じ単価で出したときの粗利の方が厚い',
        );
      }
    });

    test('面談の見込みは、同じ経験の自社社員の式から12下がる', () {
      const candidate = PublicDemoPartnerCandidate(
        id: 'bp-16-0',
        name: '試験',
        companyName: '試験会社',
        language: ProgrammingLanguage.java,
        experienceYears: 5,
        sharePercent: 85,
      );
      const clientId = PublicDemoClientBook.firstClientId;
      for (final kind in [
        PublicDemoOfferKind.firstEasy,
        PublicDemoOfferKind.firstStrict,
      ]) {
        final language = PublicDemoClientBook.languageFor(clientId, kind);
        final same = PublicDemoPartnerCandidate(
          id: candidate.id,
          name: candidate.name,
          companyName: candidate.companyName,
          language: language,
          experienceYears: 5,
          sharePercent: 85,
        );
        final gap = kind.requiredYears - 5;
        final own =
            kind.baseChance + (gap > 0 ? -16 * gap : 4 * (-gap).clamp(0, 2));
        expect(
          PublicDemoPartnerStaff.chanceFor(
            candidate: same,
            clientId: clientId,
            kind: kind,
            trust: PublicDemoClientTrust.firstDeal,
          ),
          (own - PublicDemoPartnerStaff.interviewPenalty).clamp(5, 95),
        );
      }
    });
  });

  group('提案', () {
    test('行動を1回使い、同じ人は今月もう出せない', () {
      final aggregate = _year2Start(0);
      final candidate = aggregate.partnerCandidates.first;
      final plan = aggregate.bestPartnerPlanFor(candidate);
      expect(plan, isNotNull);
      final after = aggregate.proposePartner(candidate.id, plan!.projectId);
      expect(after.state.salesRemaining, aggregate.state.salesRemaining - 1);
      expect(after.management.partnerAttempts, hasLength(1));
      expect(after.partnerBlockReason(candidate.id), '今月はもう提案した');
      expect(
        after.management.events.last.kind,
        PublicDemoManagementEventKind.partnerStaff,
      );
      // 次の月には試した記録が消える.
      final next = after.closeMonthAsPlayed();
      expect(next.management.partnerAttempts, isEmpty);
    });

    test('決まると翌月から働き、案件の枠と取引先の人数を使う', () {
      final win = _someWin();
      final before = win.before;
      final after = win.after;
      final contract = after.management.partnerContracts.last;
      expect(contract.startMonth, before.state.month + 1);
      expect(contract.endMonth - contract.startMonth + 1, anyOf(3, 6));
      expect(contract.gross, contract.rate - contract.payment);
      expect(
        after.seatsTaken(contract.projectId),
        before.seatsTaken(contract.projectId) + 1,
      );
      expect(
        after.clientHeadcount(contract.clientId),
        contains('partner:${contract.candidateId}'),
      );
      expect(
        after.clientHeadcount(contract.clientId).length,
        before.clientHeadcount(contract.clientId).length + 1,
      );
    });
  });

  group('お金と契約の終わり', () {
    test('働く月の締めで請求し（翌月入金）、同じ締めで協力会社へ払う', () {
      final win = _someWin();
      final contract = win.after.management.partnerContracts.last;
      // 提案した月の締め: まだ働いていないので、お金は同じ.
      var withBp = win.after.closeMonthAsPlayed();
      var without = win.before.closeMonthAsPlayed();
      expect(withBp.state.cash, without.state.cash);
      expect(withBp.state.pendingRevenue, without.state.pendingRevenue);
      // 働き始めた月の締め: 請求は単価分増え、支払いの分だけ現金が減る.
      withBp = withBp.closeMonthAsPlayed();
      without = without.closeMonthAsPlayed();
      expect(
        withBp.state.pendingRevenue - without.state.pendingRevenue,
        contract.rate,
      );
      expect(without.state.cash - withBp.state.cash, contract.payment);
      final paid = withBp.latestMoneyResult!.actual.amountOf(
        PublicDemoMoneyItemKind.partner,
      );
      expect(paid, contract.payment);
    });

    test('契約が終われば支払いも待機もない（退職・満足度・評判にも入らない）', () {
      final win = _someWin();
      final after = win.after;
      final contract = after.management.partnerContracts.last;
      final m = after.management;
      expect(
        PublicDemoPartnerStaff.paymentIn(m, contract.endMonth),
        greaterThanOrEqualTo(contract.payment),
      );
      expect(PublicDemoPartnerStaff.paymentIn(m, contract.endMonth + 1), 0);
      expect(PublicDemoPartnerStaff.billingIn(m, contract.endMonth + 1), 0);
      expect(
        PublicDemoPartnerStaff.earningPower(
          m,
          month: contract.endMonth,
          monthClosed: true,
        ),
        0,
      );
      // 自社社員の記録には入らない.
      expect(m.departures.length, win.before.management.departures.length);
      expect(m.reputation, win.before.management.reputation);
      expect(
        after.workflow.engineers.length,
        win.before.workflow.engineers.length,
      );
      expect(after.state.engineerCount, win.before.state.engineerCount);
      // 待機費用は増えない.
      final ev = after.enterpriseValue;
      final evBefore = win.before.enterpriseValue;
      expect(ev.waitingCost, evBefore.waitingCost);
    });

    test('企業価値には残りの契約月（最大6か月）×粗利が入る', () {
      final win = _someWin();
      final contract = win.after.management.partnerContracts.last;
      final months = contract.endMonth - contract.startMonth + 1;
      final ev = win.after.enterpriseValue;
      final evBefore = win.before.enterpriseValue;
      expect(
        ev.partnerEarningPower - evBefore.partnerEarningPower,
        contract.gross * months,
      );
    });
  });

  group('セーブ', () {
    test('BPの契約と今月の提案がセーブで残る', () {
      final win = _someWin();
      final restored = codec.decode(codec.encode(win.after));
      expect(restored, isNotNull);
      expect(
        restored!.management.partnerContracts.length,
        win.after.management.partnerContracts.length,
      );
      expect(restored.management.partnerAttempts, hasLength(1));
      expect(codec.encode(restored), codec.encode(win.after));
    });

    test('BPを使っていないセーブには何も書かない（既存セーブはそのまま読める）', () {
      final aggregate = _year2Start(0);
      final json = aggregate.management.toJson();
      expect(json.containsKey('partnerContracts'), isFalse);
      expect(json.containsKey('partnerAttempts'), isFalse);
      final restored = codec.decode(codec.encode(aggregate));
      expect(codec.encode(restored!), codec.encode(aggregate));
      expect(restored.management.partnerContracts, isEmpty);
    });

    test('契約の形がおかしいセーブは読まない', () {
      final win = _someWin();
      final json = win.after.management.toJson();
      final contracts = (json['partnerContracts'] as List).cast<Map>();
      final broken = Map<String, dynamic>.from(json)
        ..['partnerContracts'] = [
          {...contracts.first.cast<String, dynamic>(), 'rate': 'x'},
        ];
      expect(
        () => PublicDemoManagementState.fromJson(broken),
        throwsFormatException,
      );
    });
  });
}
