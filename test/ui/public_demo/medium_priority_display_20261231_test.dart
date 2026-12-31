// 優先度「中」の表示3件（2026-12-31）:
// 1. 提案画面に取引先ごとの枠表示
// 2. 判断キューの件数の意味表示
// 3. 客先との関係の数字3種類の整理
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_book.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_client_directory.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_groups.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_queue.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_glossary.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

PublicDemoAggregate _midGame() {
  PublicDemoAggregate? game;
  PublicDemoStrategyBot.run(
    1,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (a) {
      if (a.state.month == 9) game ??= a;
    },
  );
  return game!;
}

void main() {
  test('1. 提案の案件の行に、取引先ごとの枠（今の人数／上限）が出る', () {
    final game = _midGame();
    var booked = 0;
    for (final project in game.projectCandidatesForMonth(game.state.month)) {
      final clientId = PublicDemoClientBook.parseId(project.id)?.clientId;
      final line = PublicDemoSalesDecisions.clientLine(game, project);
      if (clientId == null) {
        expect(line, isNot(contains('取引先枠')));
        continue;
      }
      booked++;
      expect(
        line,
        endsWith(
          '取引先枠 今${game.clientHeadcount(clientId).length}人'
          '／上限${game.clientCapacity(clientId)}人',
        ),
      );
    }
    expect(booked, greaterThan(0));
  });

  testWidgets('2. 判断キューのカードに「枚」と「件」の意味が出る', (tester) async {
    PublicDemoPendingDecision decision(String id) => PublicDemoPendingDecision(
      id: id,
      kind: PublicDemoDecisionKind.contact,
      title: id,
      detail: id,
      costLabel: 'なし',
      importance: 1,
    );
    final group = publicDemoDecisionGroups([
      decision('a'),
      decision('b'),
    ]).single;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PublicDemoDecisionEventCard(
            group: group,
            position: 1,
            total: 3,
            remainingCards: 3,
            remainingDecisions: 5,
          ),
        ),
      ),
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('public-demo-queue-count-meaning')),
          )
          .data,
      'このカードは判断2件。残りは3枚で判断5件',
    );
  });

  test('3. 担当者との関係は接待と同じ値で、客先との関係は社員ごとに分けて出る', () {
    final game = _midGame();
    final entries = PublicDemoUpperClientEntry.of(game);
    expect(entries, isNotEmpty);
    var sites = 0;
    for (final entry in entries) {
      expect(entry.relation, game.contactRelationOf(entry.clientId));
      expect(
        entry.relationLabel,
        '${entry.relation}/100（${game.contactTierOf(entry.clientId).label}）',
      );
      sites += entry.siteRelations.length;
      if (entry.siteRelations.isEmpty) {
        expect(entry.siteRelationLabel, '参画中の人がいないので、まだない');
      }
    }
    expect(sites, greaterThan(0));
    for (final term in ['信頼度', '担当者との関係', '客先との関係']) {
      expect(PublicDemoGlossary.of(term), isNotNull);
    }
  });
}
