// 優先度「中」の表示3件（2026-12-31）:
// 1. 提案画面に取引先ごとの枠表示
// 2. 判断キューの件数の意味表示
// 3. 客先との関係の数字3種類の整理
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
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
  // 体験版を年度末以降も続けるテストプレイ版（SES_TRIAL_UNLIMITED_YEARS=true）の
  // 動きを確かめる. 既定（リリース）は体験版1年.
  setUp(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = true);
  tearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);

  test('1. 提案の案件に、取引先ごとの枠（今の人数／上限）が出る', () {
    final game = _midGame();
    var booked = 0;
    for (final project in game.projectCandidatesForMonth(game.state.month)) {
      final clientId = PublicDemoClientBook.parseId(project.id)?.clientId;
      final note = PublicDemoSalesDecisions.seatNote(game, project.id);
      if (clientId == null) {
        expect(note, isNull);
        continue;
      }
      booked++;
      final taken = game.clientHeadcount(clientId).length;
      final capacity = game.clientCapacity(clientId);
      expect(
        note,
        '枠$taken/$capacity人${taken >= capacity ? '（満員）' : ''}',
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

  testWidgets('3. どの取引先の詳細も360×800で収まる', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final month in [6, 9, 12, 22]) {
      PublicDemoAggregate? game;
      PublicDemoStrategyBot.run(
        1,
        PublicDemoStrategyPolicy.growthWithLoan,
        continueYears: 2,
        onMonthStart: (a) {
          if (a.state.month == month) game ??= a;
        },
      );
      for (final entry in PublicDemoUpperClientEntry.of(game!)) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 800 * 0.92,
                child: PublicDemoClientDirectory(
                  key: ValueKey('$month-${entry.clientId}'),
                  game: game!,
                ),
              ),
            ),
          ),
        );
        await tester.tap(
          find.byKey(Key('public-demo-client-row-${entry.clientId}')),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '$month月 ${entry.name}',
        );
      }
    }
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
