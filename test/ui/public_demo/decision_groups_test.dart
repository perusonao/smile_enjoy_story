// 判断キューの圧縮（5年・10年テストプレイ 2026-12-21 改善案2）:
// 同じ区分の判断を1件のキュー項目に束ね、常時は5件以下を目標にする。
// 強制イベントと期限つき契約更新は束ねず、月を進める前に処理する既存仕様を保つ。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_groups.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decision_queue.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

PublicDemoPendingDecision _d(
  String id,
  PublicDemoDecisionKind kind, {
  int importance = 50,
  bool forced = false,
}) => PublicDemoPendingDecision(
  id: id,
  kind: kind,
  title: '$idの判断',
  detail: '詳細',
  costLabel: 'なし',
  importance: importance,
  forced: forced,
);

void main() {
  group('束ね方', () {
    test('期限つき契約更新は更新どうしで1件に束ね、先頭に出る', () {
      final groups = publicDemoDecisionGroups([
        _d('raise-a', PublicDemoDecisionKind.raise, importance: 55),
        _d('renewal-a', PublicDemoDecisionKind.renewal, importance: 30),
        _d('renewal-b', PublicDemoDecisionKind.renewal, importance: 30),
        _d('renewal-c', PublicDemoDecisionKind.renewal, importance: 30),
      ]);
      expect(groups.first.isRenewalBundle, isTrue);
      expect(groups.first.count, 3);
      expect(groups.first.title, '契約更新（3件）');
      expect(groups.first.canDismissAll, isFalse);
    });

    test('必須の判断と月を締められない判断は束ねず、1件ずつ出る', () {
      final groups = publicDemoDecisionGroups([
        _d('return-day-monthly', PublicDemoDecisionKind.returnDay),
        _d('summer-bonus', PublicDemoDecisionKind.summerBonus, importance: 5),
        _d('join-a', PublicDemoDecisionKind.joinOffer),
        _d('join-b', PublicDemoDecisionKind.joinOffer),
        _d('recruit', PublicDemoDecisionKind.recruit, forced: true),
        _d('raise-a', PublicDemoDecisionKind.raise),
      ]);
      final singles = groups.where((g) => g.isSingle).map((g) => g.id);
      expect(
        singles,
        containsAll([
          'return-day-monthly',
          'summer-bonus',
          'join-a',
          'join-b',
          'recruit',
        ]),
      );
      // 必須を含む束はない.
      for (final g in groups.where((g) => !g.isSingle)) {
        expect(g.hasMust, isFalse);
      }
    });

    test('任意の判断は種類をまたいで1件に、重要な判断も1件に束ねる', () {
      final groups = publicDemoDecisionGroups([
        _d('hire-a', PublicDemoDecisionKind.hireDecision, importance: 22),
        _d('hire-b', PublicDemoDecisionKind.hireDecision, importance: 22),
        _d('raise-a', PublicDemoDecisionKind.raise, importance: 55),
        _d('recruit', PublicDemoDecisionKind.recruit, importance: 45),
        _d('prospect', PublicDemoDecisionKind.prospect, importance: 40),
        _d('privacy', PublicDemoDecisionKind.privacyCert, importance: 60),
      ]);
      expect(groups.length, 2);
      final important = groups.firstWhere(
        (g) => g.bundle == PublicDemoDecisionBundle.important,
      );
      final optional = groups.firstWhere(
        (g) => g.bundle == PublicDemoDecisionBundle.optional,
      );
      expect(important.count, 3);
      expect(optional.count, 3);
      expect(optional.title, '任意の判断（3件・見送り可）');
      expect(optional.canDismissAll, isTrue);
      expect(important.detail, contains('採用の決定×2'));
      expect(important.buttonLabel, '1件ずつ決める');
      // 重要は任意より先.
      expect(groups.first.id, important.id);
    });

    test('同じ区分の継続の確認は1件に束ね、まとめて確かめられる（2026-12-22）', () {
      final groups = publicDemoDecisionGroups([
        _d(
          'continue-sato',
          PublicDemoDecisionKind.continuation,
          importance: 12,
        ),
        _d(
          'continue-suzuki',
          PublicDemoDecisionKind.continuation,
          importance: 12,
        ),
        _d('raise-a', PublicDemoDecisionKind.raise, importance: 55),
      ]);
      final kindGroup = groups.firstWhere((g) => g.isSameKindBundle);
      expect(kindGroup.count, 2);
      expect(kindGroup.title, '継続の確認（2件）');
      expect(kindGroup.canConfirmAll, isTrue);
      expect(kindGroup.canDismissAll, isFalse);
      expect(kindGroup.buttonLabel, '1件ずつ決める');
      // 束の外の判断は、そのまま1件.
      expect(groups.length, 2);
    });

    test('継続の確認が1件だけなら束にしない', () {
      final groups = publicDemoDecisionGroups([
        _d('continue-sato', PublicDemoDecisionKind.continuation),
        _d('privacy', PublicDemoDecisionKind.privacyCert),
      ]);
      expect(groups.every((g) => g.isSingle), isTrue);
    });

    test('束の中身が1件なら、束にせずその判断のまま出る', () {
      final groups = publicDemoDecisionGroups([
        _d('raise-a', PublicDemoDecisionKind.raise),
        _d('privacy', PublicDemoDecisionKind.privacyCert),
      ]);
      expect(groups.length, 2);
      expect(groups.every((g) => g.isSingle), isTrue);
      expect(groups.first.buttonLabel, groups.first.focus.buttonLabel);
    });

    test('「あとで」で送った判断は束から外れ、束が空なら消える', () {
      final listed = [
        _d('raise-a', PublicDemoDecisionKind.raise),
        _d('raise-b', PublicDemoDecisionKind.raise),
        _d('privacy', PublicDemoDecisionKind.privacyCert),
      ];
      final after = publicDemoDecisionGroups(
        listed,
        deferred: {'raise-a', 'raise-b'},
      );
      expect(after.map((g) => g.id), ['privacy']);
    });

    test('月を進める前の確認（mustOnly）は必須だけを1件ずつ出す', () {
      final groups = publicDemoDecisionGroups([
        _d('return-day-monthly', PublicDemoDecisionKind.returnDay),
        _d('join-a', PublicDemoDecisionKind.joinOffer),
        _d('raise-a', PublicDemoDecisionKind.raise),
        _d('raise-b', PublicDemoDecisionKind.raise),
      ], mustOnly: true);
      expect(groups.length, 2);
      expect(groups.every((g) => g.isSingle && g.hasMust), isTrue);
    });
  });

  group('常時は5件以下（5年のシミュレーション）', () {
    test('月初の判断キューは、ほとんどの月で5件以下・最大でも7件以下', () {
      final raw = <int>[];
      final grouped = <int>[];
      var mustInBundle = 0;
      for (final policy in [
        PublicDemoStrategyPolicy.standard,
        PublicDemoStrategyPolicy.growthWithLoan,
        PublicDemoStrategyPolicy.conservative,
      ]) {
        for (var seed = 0; seed < 4; seed++) {
          PublicDemoStrategyBot.run(
            seed,
            policy,
            continueYears: 5,
            onMonthStart: (a) {
              final list = PublicDemoDecisions.of(
                a,
              ).where((d) => d.listed).toList();
              final groups = publicDemoDecisionGroups(list);
              raw.add(list.length);
              grouped.add(groups.length);
              for (final g in groups.where((g) => !g.isSingle)) {
                if (g.hasMust) mustInBundle++;
              }
              // 強制イベントは束に入らず、そのまま先頭側に残る.
              for (final d in list.where((d) => d.mustDecide)) {
                expect(
                  groups.any((g) => g.isSingle && g.id == d.id),
                  isTrue,
                  reason: '必須の判断 ${d.id} は1件ずつ出る',
                );
              }
            },
          );
        }
      }
      grouped.sort();
      raw.sort();
      final within5 = grouped.where((n) => n <= 5).length / grouped.length;
      expect(mustInBundle, 0);
      expect(
        grouped[grouped.length ~/ 2],
        lessThanOrEqualTo(5),
        reason: '中央値は5件以下',
      );
      expect(within5, greaterThanOrEqualTo(0.9), reason: '9割以上の月で5件以下');
      expect(grouped.last, lessThanOrEqualTo(7));
      // 圧縮の前は、中央値が10件を超えていた.
      expect(raw[raw.length ~/ 2], greaterThan(grouped[grouped.length ~/ 2]));
    });
  });

  group('キューのカード: ボタンの位置と意味が変わらない', () {
    Future<void> show(
      WidgetTester tester,
      PublicDemoDecisionGroup group, {
      bool canDefer = true,
    }) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PublicDemoDecisionEventCard(
            group: group,
            position: 1,
            total: 3,
            canDefer: canDefer,
            canPickFromList: true,
          ),
        ),
      ),
    );

    double top(WidgetTester tester, String key) =>
        tester.getTopLeft(find.byKey(Key(key))).dy;

    testWidgets('いつも ①決める → ②あとで → ③まとめて の順で、種類が変わっても同じ', (tester) async {
      final renewal = publicDemoDecisionGroups([
        _d('renewal-a', PublicDemoDecisionKind.renewal),
        _d('renewal-b', PublicDemoDecisionKind.renewal),
      ]).single;
      final optional = publicDemoDecisionGroups([
        _d('prospect', PublicDemoDecisionKind.prospect),
        _d('recruit', PublicDemoDecisionKind.recruit),
      ]).single;
      final single = PublicDemoDecisionGroup.single(
        _d('raise-a', PublicDemoDecisionKind.raise),
      );
      for (final entry in {
        'renewal': (renewal, 'public-demo-queue-batch-renew'),
        'optional': (optional, 'public-demo-queue-batch-dismiss'),
      }.entries) {
        await show(tester, entry.value.$1);
        expect(
          top(tester, 'public-demo-queue-decide'),
          lessThan(top(tester, 'public-demo-queue-later')),
          reason: '${entry.key}: ①決める が ②あとで より上',
        );
        expect(
          top(tester, 'public-demo-queue-later'),
          lessThan(top(tester, entry.value.$2)),
          reason: '${entry.key}: ②あとで が ③まとめて より上',
        );
      }
      // 1件だけの判断には ③ がなく、②は同じ「あとで」のまま.
      await show(tester, single);
      expect(find.byKey(const Key('public-demo-queue-later')), findsOneWidget);
      expect(find.text('あとで'), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-queue-batch-renew')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('public-demo-queue-batch-dismiss')),
        findsNothing,
      );
    });

    testWidgets('③のラベルは件数と何をするかを必ず書く', (tester) async {
      final optional = publicDemoDecisionGroups([
        _d('prospect', PublicDemoDecisionKind.prospect),
        _d('recruit', PublicDemoDecisionKind.recruit),
        _d('privacy', PublicDemoDecisionKind.privacyCert),
      ]).single;
      await show(tester, optional);
      expect(find.text('まとめて今月は見送る（3件）'), findsOneWidget);
      final renewal = publicDemoDecisionGroups([
        _d('renewal-a', PublicDemoDecisionKind.renewal),
        _d('renewal-b', PublicDemoDecisionKind.renewal),
      ]).single;
      await show(tester, renewal);
      expect(find.text('まとめて同条件で更新（2件）'), findsOneWidget);
    });

    testWidgets('同条件でまとめて更新は、確認を1回挟んでから答えを返す', (tester) async {
      final renewal = publicDemoDecisionGroups([
        _d('renewal-a', PublicDemoDecisionKind.renewal),
        _d('renewal-b', PublicDemoDecisionKind.renewal),
      ]).single;
      PublicDemoQueueAnswer? answer;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const Key('open'),
                onPressed: () async =>
                    answer = await showPublicDemoDecisionEventCard(
                      context,
                      group: renewal,
                      position: 1,
                      total: 1,
                    ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('public-demo-queue-batch-renew')));
      await tester.pumpAndSettle();
      // 確認でやめると、何も起きずカードに戻る.
      await tester.tap(
        find.byKey(const Key('public-demo-queue-batch-renew-cancel')),
      );
      await tester.pumpAndSettle();
      expect(answer, isNull);
      expect(find.byKey(const Key('public-demo-queue-decide')), findsOneWidget);
      await tester.tap(find.byKey(const Key('public-demo-queue-batch-renew')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-queue-batch-renew-ok')),
      );
      await tester.pumpAndSettle();
      expect(answer, PublicDemoQueueAnswer.batchRenew);
    });

    testWidgets('必須の判断のカードには ③ も「あとで」もなく、先にほかを見る', (tester) async {
      final must = PublicDemoDecisionGroup.single(
        _d('return-day-monthly', PublicDemoDecisionKind.returnDay),
      );
      await show(tester, must);
      expect(find.byKey(const Key('public-demo-queue-must')), findsOneWidget);
      expect(find.text('あとで'), findsNothing);
      expect(find.textContaining('先にほかを見る'), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-queue-batch-dismiss')),
        findsNothing,
      );
    });
  });
}
