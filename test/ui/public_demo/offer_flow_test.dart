// 上位会社との面談 → 客先面談の結果連絡 → 合格オファーの比較・断り連絡
// （Owner決定 2026-12-19）の画面. すべて 360×800 でスクロールなし・はみ出し
// なしで収まる.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_client_result_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_join_offer_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

void _size(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _show(WidgetTester tester, Widget child) async {
  _size(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: Scaffold(body: SafeArea(child: child)),
    ),
  );
  await tester.pump();
}

void _expectFits(WidgetTester tester, String reason) {
  expect(tester.takeException(), isNull, reason: reason);
  for (final element in find.byType(Scrollable).evaluate()) {
    final position = ((element as StatefulElement).state as ScrollableState)
        .position;
    if (position.axis != Axis.vertical) continue;
    expect(position.maxScrollExtent, 0, reason: reason);
  }
}

PublicDemoOfferSummary _offer(int i, {int rate = 60}) => PublicDemoOfferSummary(
  projectId: 'project-4-${11 + i}',
  clientId: 'client-$i',
  clientName: 'アクシスソフトウェアサービス$i',
  trustLabel: '初取引',
  title: '基幹システムの保守・改修案件（長いタイトルでも収まる）$i',
  rate: (rate + i) * 10000,
  style: PublicDemoWorkStyle.values[i % 3],
  termMonths: i.isEven ? 3 : 6,
  periodLabel: i.isEven ? '5月〜9月末' : '5月〜12月末',
);

PublicDemoAggregate _holding() {
  // eng-01 が客先面談まで合格している盤面（オファー保持中）.
  for (var seed = 0; seed < 400; seed++) {
    final game = PublicDemoAggregate.initial(runSeed: seed);
    final project = game.projectCandidatesForMonth(4).firstWhere(
      (p) => game.proposalBlockReason('eng-01', p.id) == null,
    );
    final proposed = PublicDemoSalesDecisions.propose(
      game,
      engineerId: 'eng-01',
      projectId: project.id,
    ).aggregate;
    final partner = proposed.interviewPlanFor(
      'eng-01',
      partner: true,
      attended: true,
    )!;
    final step = PublicDemoSalesDecisions.attendPartner(
      proposed,
      'eng-01',
      moves: partner.bestMoves,
    );
    if (step.outcome?.success != true) continue;
    final received = PublicDemoSalesDecisions.receiveClientResult(
      step.aggregate,
      'eng-01',
    );
    if (received.outcome?.success == true) return received.aggregate;
  }
  fail('オファー保持中の盤面が見つからない');
}

void main() {
  group('上位面談の合格 → 結果連絡（360×800）', () {
    testWidgets('合格の演出は、押すまで進まず、押すと担当からの連絡（合格）が出る', (tester) async {
      var received = 0;
      await _show(
        tester,
        PublicDemoClientResultFlow(
          engineerId: 'eng-01',
          engineerName: '佐藤 健',
          interviewerId: 'client-a',
          gauge: 82,
          missedLine: '同席していれば補足できた場面：「経験年数」',
          rateLowered: true,
          onReceive: () {
            received++;
            return const PublicDemoDecisionOutcome(
              success: true,
              title: '客先面談も合格！',
              line: '提示単価は65万円。合格オファーとして月末まで保持される',
            );
          },
          onDone: (_) {},
        ),
      );
      expect(find.text('上位会社面談に合格'), findsOneWidget);
      expect(find.text('客先面談の結果を受ける'), findsOneWidget);
      _expectFits(tester, 'pass scene');
      // 押すまで結果は出ない（勝手に進まない）.
      await tester.pump(const Duration(seconds: 5));
      expect(received, 0);
      expect(
        find.byKey(const Key('public-demo-client-contact-verdict')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(const Key('public-demo-receive-client-result')),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(received, 1);
      expect(
        find.byKey(const Key('public-demo-client-contact-verdict')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-client-contact-close')),
        findsOneWidget,
      );
      _expectFits(tester, 'contact scene (pass)');
    });

    testWidgets('客先が見送りのときの連絡も、理由1行で収まる', (tester) async {
      await _show(
        tester,
        PublicDemoClientContactScene(
          engineerId: 'eng-01',
          engineerName: '佐藤 健',
          interviewerId: 'client-a',
          outcome: const PublicDemoDecisionOutcome(
            success: false,
            title: '客先面談で見送り',
            line: '経験年数が案件の条件に足りなかった。来月また出せる',
          ),
          onClose: () {},
        ),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(
        find.byKey(const Key('public-demo-client-contact-reason')),
        findsOneWidget,
      );
      expect(find.text('閉じる'), findsOneWidget);
      _expectFits(tester, 'contact scene (fail)');
    });
  });

  group('参画先の比較・断りの連絡（360×800）', () {
    for (final count in [1, 2, 3, 4, 5]) {
      testWidgets('合格オファー$count件: 単価・勤務形態・期間・客先が一目で、スクロールなし',
          (tester) async {
        String? picked;
        await _show(
          tester,
          PublicDemoJoinOfferView(
            engineerId: 'eng-01',
            engineerName: '佐藤 健',
            offers: [for (var i = 0; i < count; i++) _offer(i)],
            canProposeMore: true,
            forced: true,
            onPick: (id) => picked = id,
          ),
        );
        for (var i = 0; i < count; i++) {
          final o = _offer(i);
          expect(
            find.byKey(Key('public-demo-join-offer-card-${o.projectId}')),
            findsOneWidget,
          );
          final card = find.byKey(
            Key('public-demo-join-offer-card-${o.projectId}'),
          );
          expect(
            find.descendant(of: card, matching: find.text("${o.rate ~/ 10000}")),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: card,
              matching: find.text(o.periodLabel),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(of: card, matching: find.text(o.style.label)),
            findsOneWidget,
          );
        }
        // 強制のときは「あとで決める」がなく、閉じられない.
        expect(
          find.byKey(const Key('public-demo-join-offer-close')),
          findsNothing,
        );
        _expectFits(tester, 'join offer $count');
        await tester.tap(
          find.byKey(Key('public-demo-join-offer-pick-${_offer(0).projectId}')),
        );
        expect(picked, 'join:${_offer(0).projectId}');
        await tester.tap(
          find.byKey(const Key('public-demo-join-offer-decline-all')),
        );
        expect(picked, 'declineAll');
      });
    }

    testWidgets('断りの連絡: 複数の客先へ、信頼度が下がった知らせつきで収まる', (tester) async {
      await _show(
        tester,
        PublicDemoDeclineNoticeView(
          engineerId: 'eng-01',
          engineerName: '佐藤 健',
          declined: [for (var i = 0; i < 6; i++) _offer(i)],
          trustDropped: true,
          onClose: () {},
        ),
      );
      expect(
        find.byKey(const Key('public-demo-decline-notice-trust-drop')),
        findsOneWidget,
      );
      expect(find.text('ほか2件にも連絡'), findsOneWidget);
      _expectFits(tester, 'decline notice');
    });
  });

  group('月を進める前の強制の選択', () {
    testWidgets('オファー保持中は月を進められず、参画先の比較が閉じられない形で開く', (tester) async {
      final game = _holding();
      final forced = PublicDemoDecisions.forcedOf(game);
      expect(forced.map((d) => d.id), contains('join-offer-eng-01'));
      _size(tester);
      PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: PublicDemo01PlaceholderScreen(
            key: UniqueKey(),
            saveService: _FixedSaveService(game),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('public-demo-monthly-primary-cta')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-join-offer')), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-join-offer-close')),
        findsNothing,
      );
      _expectFits(tester, 'forced join offer');
      // 月は進んでいない.
      expect(tester.takeException(), isNull);
    });
  });
}
