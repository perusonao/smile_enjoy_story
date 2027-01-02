// 初回だけ強制のイベント（Owner決定 2026-12-19）: 取引先拡大（最初の参画が決まったら）と
// 採用活動（2人参画したら）は、最初の1回だけ、選ぶまで「月を進める」が判断シートを
// 開いて止まる。「しない／まだしない」も選べる（強制なのは選ぶこと）。360×800.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_first_ask.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_forced_decision_test_helpers.dart';
import 'public_demo_tab_test_helpers.dart';

import 'queue_test_helpers.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;

  @override
  Future<bool> clear() async => true;
}

const _size = Size(360, 800);
const _cta = Key('public-demo-monthly-primary-cta');

Future<_MemorySaveService> _pump(
  WidgetTester tester,
  PublicDemoAggregate game,
) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  final service = _MemorySaveService(game);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

/// 月の頭の盤面（ボットはドメインを直接叩くので、初回の問いには答えない）.
PublicDemoAggregate _scene(
  bool Function(PublicDemoAggregate a) test, {
  required PublicDemoFirstAsk answered,
}) {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!.answerFirstAsk(answered);
  }
  throw StateError('no scene found');
}

Finder _sheet(String id) => find.byKey(Key('public-demo-decision-sheet-$id'));
Finder _option(String id) => find.byKey(Key('public-demo-decision-option-$id'));

/// 月末の「未対応」確認が出ていれば、そのまま進める（強制判断とは別の仕組み）.
Future<void> _proceedPastRecommendedGuard(WidgetTester tester) async {
  final proceed = _option('month-guard-proceed');
  if (proceed.evaluate().isEmpty) return;
  await tester.tap(proceed);
  await tester.pumpAndSettle();
}

void main() {
  group('取引先拡大: 「取引先を増やしますか？」', () {
    PublicDemoAggregate scene() => _scene(
      (a) =>
          a.canStartProspecting &&
          !a.firstAskAnswered(PublicDemoFirstAsk.clients),
      answered: PublicDemoFirstAsk.recruitment,
    );

    testWidgets('選ぶまで月は進まず、「しない」を選ぶと次の押下で進む', (tester) async {
      final game = scene();
      final month = game.state.month;
      final service = await _pump(tester, game);

      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      expect(_sheet('prospect'), findsOneWidget);
      expect(find.text('取引先を増やしますか？'), findsWidgets);
      expect(service.aggregate.state.month, month);

      // 選ばずに閉じても進まない（押すとまた開く）.
      await tester.tapAt(const Offset(180, 20));
      await tester.pumpAndSettle();
      expect(_sheet('prospect'), findsNothing);
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      expect(_sheet('prospect'), findsOneWidget);
      expect(service.aggregate.state.month, month);

      await tester.tap(_option('prospect:none'));
      await tester.pumpAndSettle();
      expect(_sheet('prospect'), findsNothing);
      expect(service.aggregate.state.month, month);
      expect(service.aggregate.clientBook.prospect, isNull);
      expect(
        service.aggregate.firstAskAnswered(PublicDemoFirstAsk.clients),
        isTrue,
      );

      // 5月は創業融資の強制判断も残るので、残りの強制判断には補助関数で答えて進む.
      // 見送った判断は一覧から外れるので、次の必須判断のカードが続けて開く
      // （2026-12-26）.
      await answerForcedDecisionIfOpen(tester);
      await tapMonthCloseCta(tester, find.byKey(_cta));
      await tester.pumpAndSettle();
      await _proceedPastRecommendedGuard(tester);
      expect(_sheet('prospect'), findsNothing);
      expect(service.aggregate.state.month, greaterThan(month));
      expect(tester.takeException(), isNull);
    });

    testWidgets('「増やす」を選ぶと続けてタイプを選び、開拓が始まる', (tester) async {
      final game = scene();
      final service = await _pump(tester, game);

      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      await tester.tap(_option(PublicDemoSalesDecisions.prospectYesOptionId));
      await tester.pumpAndSettle();
      // 開拓する会社を名前で選ぶシート（具体的な会社名）.
      expect(find.text('Bright Solutions'), findsOneWidget);
      expect(find.text('Future Web'), findsOneWidget);
      expect(find.text('Nova Infra'), findsOneWidget);
      expect(service.aggregate.clientBook.prospect, isNull);
      expect(tester.takeException(), isNull);

      await tester.tap(_option('prospect:client-bright-solutions'));
      await tester.pumpAndSettle();
      expect(
        service.aggregate.clientBook.prospect?.clientId,
        'client-bright-solutions',
      );
      expect(
        service.aggregate.firstAskAnswered(PublicDemoFirstAsk.clients),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('タイプを選ばずに閉じたら何も決まらず、まだ強制のまま', (tester) async {
      final game = scene();
      final month = game.state.month;
      final service = await _pump(tester, game);

      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      await tester.tap(_option(PublicDemoSalesDecisions.prospectYesOptionId));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(180, 20));
      await tester.pumpAndSettle();
      expect(
        service.aggregate.firstAskAnswered(PublicDemoFirstAsk.clients),
        isFalse,
      );
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      expect(_sheet('prospect'), findsOneWidget);
      expect(service.aggregate.state.month, month);
    });

    testWidgets('答えたあとは強制ではない（月末ボタンで判断シートは開かない）', (tester) async {
      final game = scene().answerFirstAsk(PublicDemoFirstAsk.clients);
      final month = game.state.month;
      final service = await _pump(tester, game);
      // 5月は創業融資の強制判断も残るので、残りの強制判断には補助関数で答えて進む.
      // 見送った判断は一覧から外れるので、次の必須判断のカードが続けて開く
      // （2026-12-26）.
      await answerForcedDecisionIfOpen(tester);
      await tapMonthCloseCta(tester, find.byKey(_cta));
      await tester.pumpAndSettle();
      await _proceedPastRecommendedGuard(tester);
      expect(_sheet('prospect'), findsNothing);
      expect(service.aggregate.state.month, greaterThan(month));
    });
  });

  group('採用活動: 「募集を始めますか？」', () {
    PublicDemoAggregate scene() => _scene(
      (a) =>
          // 7月は夏の賞与（必須）が重なるので、この確認は別の月で行う.
          a.state.month != 7 &&
          PublicDemoSalesDecisions.canRecruit(a) &&
          !a.firstAskAnswered(PublicDemoFirstAsk.recruitment),
      answered: PublicDemoFirstAsk.clients,
    );

    testWidgets('選ぶまで月は進まず、「まだしない」を選ぶと次の押下で進む', (tester) async {
      final game = scene();
      final month = game.state.month;
      final cash = game.state.cash;
      final service = await _pump(tester, game);

      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      expect(_sheet('recruit'), findsOneWidget);
      expect(find.text('募集を始めますか？'), findsWidgets);
      expect(service.aggregate.state.month, month);

      await tester.tapAt(const Offset(180, 20));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      expect(_sheet('recruit'), findsOneWidget);

      await tester.tap(_option('recruit:later'));
      await tester.pumpAndSettle();
      expect(_sheet('recruit'), findsNothing);
      expect(service.aggregate.state.cash, cash);
      expect(service.aggregate.state.month, month);

      // 5月は創業融資の強制判断も残るので、残りの強制判断には補助関数で答えて進む.
      // 見送った判断は一覧から外れるので、次の必須判断のカードが続けて開く
      // （2026-12-26）.
      await answerForcedDecisionIfOpen(tester);
      await tapMonthCloseCta(tester, find.byKey(_cta));
      await tester.pumpAndSettle();
      await _proceedPastRecommendedGuard(tester);
      expect(_sheet('recruit'), findsNothing);
      expect(service.aggregate.state.month, greaterThan(month));
      expect(tester.takeException(), isNull);
    });

    testWidgets('「まだしない」を選んだ月も、募集ボタンから求人を出せる', (tester) async {
      final game = scene();
      final month = game.state.month;
      final service = await _pump(tester, game);
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      await tester.tap(_option('recruit:later'));
      await tester.pumpAndSettle();
      // 見送ると次の必須判断（5月の創業融資）が続けて開くことがある。答え切ると
      // 同じ押下で月が締まる（2027-01-02）ので、答えずに閉じて同じ月に留まる.
      await closeQueueCardIfAny(tester);
      expect(service.aggregate.state.month, month);
      // 「まだしない」のトーストが消えてから押す（出ている間は、次の結果の
      // 知らせが順番待ちになる）.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(PublicDemoTab.employees.navKey));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-people-recruit-button')),
      );
      await tester.pumpAndSettle();
      expect(_sheet('recruit'), findsOneWidget);
      // 案内は実際の届き方（出した月に届く）と同じにする.
      expect(find.textContaining('すぐ届く'), findsOneWidget);
      expect(find.textContaining('来月までに届き'), findsNothing);
      await tester.tap(_option('recruit:free'));
      await tester.pumpAndSettle();
      expect(
        service.aggregate.state.recruitmentMediumUsedMonth,
        game.state.month,
      );
      // 何人来たか（来なかったか）をその場で知らせる.
      expect(find.textContaining('応募'), findsWidgets);
      expect(find.textContaining(RegExp('応募は来なかった|人来た')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('「始める」を選ぶと求人が出て、強制は解ける', (tester) async {
      final game = scene();
      final service = await _pump(tester, game);
      await tester.tap(find.byKey(_cta));
      await tester.pumpAndSettle();
      await confirmQueueCard(tester);
      await tester.tap(_option('recruit:free'));
      await tester.pumpAndSettle();
      expect(
        service.aggregate.state.recruitmentMediumUsedMonth,
        game.state.month,
      );
      expect(
        service.aggregate.firstAskAnswered(PublicDemoFirstAsk.recruitment),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
