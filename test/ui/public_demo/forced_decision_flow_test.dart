// 強制判断（Owner決定 2026-12-19）: 創業融資（5月）・追加融資・来期の方針（3月）は、
// 選ぶまで「月を進める」が月を進めず、判断シートを開く。選んだら次の押下で進む。
// 360×800.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'public_demo_forced_decision_test_helpers.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_first_ask.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => withReturnDayAnswered(aggregate);

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;

  @override
  Future<bool> clear() async => true;
}

const _size = Size(360, 800);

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

PublicDemoAggregate _atMonthStart(int month, {int seed = 3}) {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.standard,
    onMonthStart: (a) {
      if (found == null && a.state.month == month) found = a;
    },
  );
  // 初回だけ強制の取引先拡大・採用活動は、別のテストで見る。ここでは答え済みにして
  // 融資・来期の方針だけを調べる.
  return found!
      .answerFirstAsk(PublicDemoFirstAsk.clients)
      .answerFirstAsk(PublicDemoFirstAsk.recruitment);
}

const _cta = Key('public-demo-monthly-primary-cta');

Finder _sheet(String id) => find.byKey(Key('public-demo-decision-sheet-$id'));

/// 月末の「未対応」確認（推奨の警告）が出ていれば、そのまま進める。
/// この判断は強制判断とは別の仕組み（従来どおり進められる）.
Future<void> _proceedPastRecommendedGuard(WidgetTester tester) async {
  final proceed = find.byKey(
    const Key('public-demo-decision-option-month-guard-proceed'),
  );
  if (proceed.evaluate().isEmpty) return;
  await tester.tap(proceed);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('5月: 融資を選ぶまで月は進まず、選ぶと次の押下で6月へ進む', (tester) async {
    final may = _atMonthStart(5);
    final service = await _pump(tester, may);

    // ホームの警告も「見送り」ではなく「決めてから進める」.
    expect(
      tester
          .widget<Text>(find.byKey(const Key('public-demo-undecided-warning')))
          .data,
      contains('決めてから月を進めます'),
    );

    // 1回目: シートが開き、月は進まない.
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    expect(_sheet('story-foundingLoan'), findsOneWidget);
    expect(service.aggregate.state.month, 5);

    // 選ばずに閉じても、月は進まない（もう一度押すとまた開く）.
    await tester.tapAt(const Offset(180, 20));
    await tester.pumpAndSettle();
    expect(_sheet('story-foundingLoan'), findsNothing);
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    expect(_sheet('story-foundingLoan'), findsOneWidget);
    expect(service.aggregate.state.month, 5);

    // 「借りない」を選ぶ → 記録され、シートが閉じる.
    await tester.tap(find.byKey(const Key('public-demo-decision-option-skip')));
    await tester.pumpAndSettle();
    expect(_sheet('story-foundingLoan'), findsNothing);
    expect(service.aggregate.state.month, 5);
    expect(service.aggregate.state.foundingLoanTaken, isFalse);
    expect(service.aggregate.management.storyChoiceFor('foundingLoan'), 'skip');

    // 次の押下で月が進む.
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    await _proceedPastRecommendedGuard(tester);
    expect(_sheet('story-foundingLoan'), findsNothing);
    expect(service.aggregate.state.month, greaterThan(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('5月: 「借りる」を選んでも同じ流れで進める', (tester) async {
    final service = await _pump(tester, _atMonthStart(5));
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-borrow')),
    );
    await tester.pumpAndSettle();
    expect(service.aggregate.state.foundingLoanTaken, isTrue);
    expect(service.aggregate.state.month, 5);
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    await _proceedPastRecommendedGuard(tester);
    expect(service.aggregate.state.month, greaterThan(5));
  });

  testWidgets('3月: 来期の方針を選ぶまで、年度を締められない', (tester) async {
    final service = await _pump(tester, _atMonthStart(15));
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    expect(_sheet('story-yearEnd'), findsOneWidget);
    expect(service.aggregate.state.month, 15);
    expect(service.aggregate.state.isCloseBlocked, isFalse);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-solidify')),
    );
    await tester.pumpAndSettle();
    expect(service.aggregate.management.storyChoiceFor('yearEnd'), 'solidify');
    expect(service.aggregate.state.month, 15);
  });

  testWidgets('追加融資（ランダムイベント）: 「何もしない」を選ぶまで月は進まない', (tester) async {
    PublicDemoAggregate? found;
    for (var seed = 1; seed <= 200 && found == null; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: (a) {
          // 12月は冬の賞与の強制判断が先に並ぶので、追加融資だけの月を選ぶ.
          if (found == null &&
              a.state.month != 12 &&
              a.randomEventIsOpen &&
              a.currentRandomEvent?.kind ==
                  PublicDemoRandomEventKind.extraLoan) {
            found = a;
          }
        },
      );
    }
    // 初回だけ強制の判断は答え済みにして、追加融資だけを調べる（_atMonthStart と同じ）.
    final service = await _pump(
      tester,
      found!
          .answerFirstAsk(PublicDemoFirstAsk.clients)
          .answerFirstAsk(PublicDemoFirstAsk.recruitment),
    );
    final month = service.aggregate.state.month;

    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    expect(_sheet('event-extraLoan'), findsOneWidget);
    expect(service.aggregate.state.month, month);

    await tester.tap(find.byKey(const Key('public-demo-decision-option-skip')));
    await tester.pumpAndSettle();
    expect(_sheet('event-extraLoan'), findsNothing);
    expect(service.aggregate.state.month, month);
    expect(service.aggregate.state.foundingLoanBalance, greaterThan(0));

    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    await _proceedPastRecommendedGuard(tester);
    expect(_sheet('event-extraLoan'), findsNothing);
    expect(service.aggregate.state.month, greaterThan(month));
    expect(tester.takeException(), isNull);
  });

  testWidgets('強制判断がない月（6月）は、強制の警告も強制シートも出ない', (tester) async {
    final service = await _pump(tester, _atMonthStart(6));
    expect(service.aggregate.state.month, 6);
    expect(
      find
          .byKey(const Key('public-demo-undecided-warning'))
          .evaluate()
          .every(
            (e) => !((e.widget as Text).data ?? '').contains('決めてから月を進めます'),
          ),
      isTrue,
    );
    await tester.tap(find.byKey(_cta));
    await tester.pumpAndSettle();
    expect(_sheet('story-foundingLoan'), findsNothing);
    expect(_sheet('story-yearEnd'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
