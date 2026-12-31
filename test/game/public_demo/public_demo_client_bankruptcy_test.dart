import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_bankruptcy.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_management_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_partner_staff.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';

import 'test_support/client_bankruptcy_boards.dart';
import 'test_support/public_demo_strategy_bot.dart';

/// 取引先の倒産（準委任契約は、委任者の破産手続開始で終了する）.
void main() {
  const codec = PublicDemoSaveCodec();

  List<String> notices(PublicDemoAggregate a, int month) => [
    for (final e in a.management.eventsFor(month))
      if (e.kind == PublicDemoManagementEventKind.clientBankruptcy) e.text,
  ];

  PublicDemoState withSeed(PublicDemoState state, int seed) =>
      PublicDemoState.fromJson({...state.toJson(), 'runSeed': seed});

  /// A month start with two or more engineers at one client, given a second
  /// client to sell to (the bot rarely opens one).
  PublicDemoAggregate sharedClientBoard() {
    for (final a in botMonthStarts()) {
      if (a.state.month < 8 || a.state.month > 12) continue;
      if (!billingByClient(a).values.any((ids) => ids.length >= 2)) continue;
      return editManagement(a, (m) {
        final book = (m['clientBook'] ??= <String, dynamic>{}) as Map;
        final trust = (book['trust'] ??= <String, dynamic>{}) as Map;
        trust['client-nova-infra'] ??= 'firstDeal';
        trust['client-bright-solutions'] ??= 'firstDeal';
      });
    }
    fail('no board with two engineers at one client');
  }

  test('the warnings come first, over two month closes, and only then does '
      'the client go bankrupt (a naturally drawn case)', () {
    PublicDemoAggregate? first;
    for (final a in botMonthStarts(
      seeds: 600,
      policies: [PublicDemoStrategyPolicy.growthWithLoan],
    )) {
      if (a.state.month < 7) continue;
      final next = a.closeMonthAsPlayed();
      if (next.state.month == a.state.month + 1 &&
          next.clientBook.omenMonths.length > a.clientBook.omenMonths.length) {
        first = next;
        break;
      }
    }
    expect(first, isNotNull, reason: 'no omen drawn in 600 seeds');
    final omen = PublicDemoClientBankruptcy.activeOmen(first!.clientBook)!;

    // 兆し1: 支払いの遅れ。まだ倒れていない.
    expect(omen.since, first.state.month - 1);
    final firstNotice = notices(first, omen.since).single;
    expect(firstNotice, contains('支払いが遅れています'));
    // 最初の知らせから、影響を受ける全員の名前と未入金の内訳を出す.
    final names = first.peopleAtClient(omen.clientId);
    expect(names, isNotEmpty);
    expect(firstNotice, contains('影響を受ける全員（${names.length}人）'));
    for (final name in names) {
      expect(firstNotice, contains(name));
    }
    final total = RegExp(r'未入金 (\d+)万円').firstMatch(firstNotice);
    expect(total, isNotNull);
    final parts = [
      for (final m in RegExp(
        r' (\d+)万円',
      ).allMatches(firstNotice.split('＝').last))
        int.parse(m.group(1)!),
    ];
    expect(int.parse(total!.group(1)!), parts.fold(0, (a, b) => a + b));
    // 未入金は、締めた月の請求（翌月入金）の一部.
    expect(
      int.parse(total.group(1)!) * 10000,
      lessThanOrEqualTo(first.state.pendingRevenue + parts.length * 5000),
    );
    expect(first.clientBook.bankruptMonths, isEmpty);
    // 兆しの出た取引先は、新しい案件を出さない.
    expect(
      first
          .projectCandidatesForMonth(first.state.month)
          .map((c) => c.client.id),
      isNot(contains(omen.clientId)),
    );
    expect(
      PublicDemoHiyoriLines.of(first, const []).join(),
      contains('支払いが遅れています'),
    );

    // 兆し2: 噂。まだ倒れていない.
    final second = first.closeMonthAsPlayed();
    expect(notices(second, omen.since + 1).single, contains('噂'));
    expect(second.clientBook.bankruptMonths, isEmpty);

    // 倒産.
    final third = second.closeMonthAsPlayed();
    expect(third.clientBook.bankruptMonths, {omen.clientId: omen.since + 2});
    expect(notices(third, omen.since + 2).single, contains('取引先の倒産'));
    expect(billingByClient(third)[omen.clientId], isNull);
  });

  test('nothing happens to the client before the second warning month', () {
    final board = sharedClientBoard();
    final month = board.state.month;
    final client = billingByClient(
      board,
    ).entries.firstWhere((e) => e.value.length >= 2).key;
    for (final since in [month, month - 1]) {
      final closed = editManagement(board, (m) {
        (m['clientBook'] as Map)['omenMonths'] = {client: since};
      }).closeMonthAsPlayed();
      expect(closed.clientBook.bankruptMonths, isEmpty, reason: '$since');
    }
  });

  test('every employee assigned to the client loses the contract at the '
      'same close and waits; people elsewhere are untouched; billing and '
      'cash of the closing month do not change', () {
    final board = sharedClientBoard();
    final month = board.state.month;
    final entry = billingByClient(
      board,
    ).entries.firstWhere((e) => e.value.length >= 2);
    final ids = entry.value;
    final control = board.closeMonthAsPlayed();
    final closed = editManagement(board, (m) {
      (m['clientBook'] as Map)['omenMonths'] = {entry.key: month - 2};
    }).closeMonthAsPlayed();

    expect(closed.clientBook.bankruptMonths, {entry.key: month});
    final billing = closed.workflow.assignedEngineerIds(
      month: closed.state.month,
    );
    for (final id in ids) {
      expect(billing, isNot(contains(id)), reason: id);
      expect(
        closed.workflow.assignments.where((a) => a.engineerId == id),
        isEmpty,
        reason: id,
      );
      expect(
        closed.workflow.engineers.singleWhere((e) => e.id == id).stage,
        PublicDemoSalesStage.waiting,
        reason: id,
      );
      expect(
        closed.state.runtimeForOrNull(id)!.careerHistory.last.endReason,
        PublicDemoClientBankruptcy.endReason,
        reason: id,
      );
    }
    for (final other in billing) {
      expect(ids, isNot(contains(other)));
    }
    expect(closed.state.engineersAssigned, billing.length);
    expect(
      closed.state.engineersWaiting,
      closed.state.engineerCount - billing.length,
    );
    // The month that was worked is billed as usual.
    expect(closed.state.cash, control.state.cash);
    expect(closed.state.pendingRevenue, control.state.pendingRevenue);
    // And the company can go on: the save round-trips and the next month
    // still offers work from the other clients.
    expect(
      codec.encode(codec.decode(codec.encode(closed))!),
      codec.encode(closed),
    );
    final offers = closed.projectCandidatesForMonth(closed.state.month);
    expect(offers, isNotEmpty);
    expect(offers.map((c) => c.client.id), isNot(contains(entry.key)));
    expect(closed.closeMonthAsPlayed().state.month, closed.state.month + 1);
  });

  test('BP staff working at the client end at the same close', () {
    final board = sharedClientBoard();
    final month = board.state.month;
    final client = billingByClient(
      board,
    ).entries.firstWhere((e) => e.value.length >= 2).key;
    final closed = editManagement(board, (m) {
      (m['clientBook'] as Map)['omenMonths'] = {client: month - 2};
      m['partnerContracts'] = [
        PublicDemoPartnerContract(
          candidateId: 'bp-test',
          name: '協力 太郎',
          companyName: '協力会社',
          projectId: PublicDemoClientBook.idFor(
            month - 1,
            client,
            PublicDemoOfferKind.values.first,
          ),
          projectName: '保守',
          clientId: client,
          rate: 600000,
          payment: 500000,
          startMonth: month,
          endMonth: month + 3,
        ).toJson(),
      ];
    }).closeMonthAsPlayed();
    expect(
      closed.management.partnerContracts.where(
        (c) => c.clientId == client && c.endMonth > month,
      ),
      isEmpty,
    );
    expect(notices(closed, month).single, contains('BP協力 太郎'));
  });

  test('a contract without a project id still ends with its client', () {
    final board = sharedClientBoard();
    final entry = billingByClient(
      board,
    ).entries.firstWhere((e) => e.value.length >= 2);
    final json = board.toJson();
    final workflow = json['workflow'] as Map<String, dynamic>;
    final row = (workflow['assignments'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((a) => a['engineerId'] == entry.value.first);
    final linked = PublicDemoAggregate.fromJson({
      ...json,
      'workflow': {
        ...workflow,
        'assignments': [
          for (final a in (workflow['assignments'] as List))
            identical(a, row)
                ? {...row, 'projectId': null, 'clientId': entry.key}
                : a,
        ],
      },
    });
    final assignment = linked.workflow.assignments.firstWhere(
      (a) => a.engineerId == entry.value.first,
    );
    expect(assignment.projectId, isNull);
    expect(assignment.clientId, entry.key);
    expect(
      PublicDemoClientBankruptcy.clientOf(linked.state, assignment),
      entry.key,
    );
  });

  test('the client book keeps the warning and the bankruptcy through a save, '
      'and a save without them loads with none', () {
    final book = PublicDemoClientBook.initial.copyWith(
      omenMonths: {'client-axis-soft': 9},
      bankruptMonths: {'client-axis-soft': 11},
    );
    final restored = PublicDemoClientBook.fromJson(book.toJson());
    expect(restored.omenMonths, book.omenMonths);
    expect(restored.bankruptMonths, book.bankruptMonths);
    final old = PublicDemoClientBook.fromJson(
      PublicDemoClientBook.initial.toJson(),
    );
    expect(old.omenMonths, isEmpty);
    expect(old.bankruptMonths, isEmpty);
  });

  test('a company with only one client is never chosen', () {
    final board = sharedClientBoard();
    final state = board.state;
    const only = PublicDemoClientBook.initial;
    for (var month = 7; month <= 12; month++) {
      for (var seed = 0; seed < 500; seed++) {
        expect(
          PublicDemoClientBankruptcy.drawOmen(
            state: withSeed(state, seed),
            book: only,
            month: month,
            workingClientIds: {PublicDemoClientBook.firstClientId},
          ),
          isNull,
        );
      }
    }
  });

  test('rare: about 2% per eligible close, only from July, never so late '
      'that it would fall in the year-end close, at most one a year', () {
    final state = sharedClientBoard().state;
    final book = PublicDemoClientBook.initial.copyWith(
      trust: {
        ...PublicDemoClientBook.initial.trust,
        'client-nova-infra': PublicDemoClientTrust.firstDeal,
      },
    );
    int hits(int month, PublicDemoClientBook b) => [
      for (var seed = 0; seed < 5000; seed++)
        ?PublicDemoClientBankruptcy.drawOmen(
          state: withSeed(state, seed),
          book: b,
          month: month,
          workingClientIds: {PublicDemoClientBook.firstClientId},
        ),
    ].length;

    for (var month = 7; month <= 12; month++) {
      expect(hits(month, book) / 5000, inInclusiveRange(0.012, 0.028));
    }
    expect(hits(6, book), 0);
    expect(hits(13, book), 0);
    expect(hits(14, book), 0);
    expect(
      hits(
        11,
        book.copyWith(
          omenMonths: {'client-nova-infra': 8},
          bankruptMonths: {'client-nova-infra': 10},
        ),
      ),
      0,
    );

    // Whole playthroughs: a rare sight, and never without its warnings.
    var runs = 0, withBankruptcy = 0;
    for (var seed = 0; seed < 300; seed++) {
      final book = PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
      ).finalAggregate.clientBook;
      runs++;
      expect(book.omenMonths.length, lessThanOrEqualTo(1), reason: '$seed');
      for (final e in book.bankruptMonths.entries) {
        withBankruptcy++;
        expect(e.value, book.omenMonths[e.key]! + 2, reason: '$seed');
      }
    }
    expect(withBankruptcy / runs, lessThan(0.15));
  });
}
