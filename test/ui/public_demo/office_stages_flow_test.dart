// オフィス4段階（Owner決定 2026-12-16）: ホームのオフィスの絵が段階と人数で
// 変わり、山場カード＋判断シートから移転できる。360×800 でスクロールなし.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_office.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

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

const _size = Size(360, 800);

void _setSize(WidgetTester tester) {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  _setSize(tester);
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
}

/// Every vertical scroll extent on screen (all 0 = no scroll).
List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

void _expectNoScroll(WidgetTester tester, String reason) {
  expect(_scrollExtents(tester).every((s) => s == 0), isTrue, reason: reason);
}

/// 成長＋融資 seed 34（取引先の倒産の追加 2026-12-31 で抽選が変わり seed 14 から探し直した。seed 14 は 入社前受注の稼働直結 2026-12-21 で seed 50 から探し直した。seed 50 は8月に6人）（業界ニュースで応募者の抽選が変わり seed 13 から探し直した。以前は ポジション＝単価帯で抽選が変わり、seed 9 から探し直した）: 8月にワンルームがいっぱいになり、小さなオフィスへ移る.
PublicDemoAggregate _botMonth(int month) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    // 追加の出来事4件（2027-01-01）で抽選が変わり、seed 34 から 14、兆候つきの作り直しで 34 に戻した.
    34,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) captured ??= aggregate;
    },
  );
  return captured!;
}

/// [game] with the office moved to [stage] in an earlier month (表示の確認用).
PublicDemoAggregate _withStage(
  PublicDemoAggregate game,
  PublicDemoOfficeStage stage,
) {
  const codec = PublicDemoSaveCodec();
  final json = (jsonDecode(codec.encode(game)) as Map).cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  final management = (state['management'] as Map? ?? {})
      .cast<String, dynamic>();
  management['officeMoves'] = {'${game.state.month - 1}': stage.level};
  state['management'] = management;
  (json['aggregate'] as Map)['state'] = state;
  return codec.decode(jsonEncode(json))!;
}

String _chip(WidgetTester tester) {
  final texts = find.descendant(
    of: find.byKey(const Key('public-demo-office-stage')),
    matching: find.byType(Text),
  );
  return [
    for (final e in texts.evaluate()) (e.widget as Text).data ?? '',
  ].join();
}

void main() {
  testWidgets('ワンルームがいっぱいの月と、移転後の月（360×800、スクロールなし）', (tester) async {
    final full = _botMonth(8);
    expect(full.officeStage, PublicDemoOfficeStage.oneRoom);
    await _pump(tester, full);
    expect(find.byKey(const Key('public-demo-office-room-1')), findsOneWidget);
    expect(_chip(tester), contains('ワンルーム'));
    _expectNoScroll(tester, '8月 ホーム');

    final moved = _botMonth(9);
    expect(moved.officeStage, PublicDemoOfficeStage.smallOffice);
    await _pump(tester, moved);
    expect(find.byKey(const Key('public-demo-office-room-2')), findsOneWidget);
    expect(_chip(tester), contains('小さなオフィス ${moved.officeHeadcount}/8人'));
    _expectNoScroll(tester, '9月 ホーム');
  });

  testWidgets('駅前オフィス・ビル1フロアでも部屋が広がり、スクロールなし', (tester) async {
    final base = _botMonth(9);
    for (final stage in [
      PublicDemoOfficeStage.stationOffice,
      PublicDemoOfficeStage.buildingFloor,
    ]) {
      final game = _withStage(base, stage);
      expect(game.officeStage, stage);
      await _pump(tester, game);
      expect(
        find.byKey(Key('public-demo-office-room-${stage.level}')),
        findsOneWidget,
      );
      expect(_chip(tester), contains(stage.label));
      _expectNoScroll(tester, stage.label);
    }
  });

  testWidgets('いっぱいの月は段階の札から判断シートを開いて移転できる', (tester) async {
    final full = _botMonth(8);
    await _pump(tester, full);
    await tester.tap(find.byKey(const Key('public-demo-office-stage')));
    await tester.pumpAndSettle();
    expect(find.textContaining('小さなオフィス'), findsWidgets);
    expect(find.text('今は移転しない'), findsOneWidget);
    _expectNoScroll(tester, '移転の判断シート');
  });

  testWidgets('20人の顔は小さく、名札は姓だけ、吹き出しは判断待ちの人だけ', (tester) async {
    final faces = [
      for (var i = 0; i < 19; i++)
        PublicDemoFaceDisplay(
          engineerId: 'p$i',
          name: '山田$i 太郎',
          state: i.isEven
              ? PublicDemoFaceState.working
              : PublicDemoFaceState.waiting,
        ),
    ];
    _setSize(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 330,
            child: PublicDemoOfficePicture(
              faces: faces,
              stage: PublicDemoOfficeStage.buildingFloor,
              headcount: 20,
              waitingIds: const {'p3'},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final face in faces) {
      expect(
        find.byKey(Key('public-demo-office-face-${face.engineerId}')),
        findsOneWidget,
      );
    }
    // 名札は姓だけ.
    expect(find.text('山田3'), findsOneWidget);
    expect(find.text('山田3 太郎'), findsNothing);
    // 吹き出しは判断待ちの人だけ.
    expect(
      find.byKey(const Key('public-demo-office-bubble-p3')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('public-demo-office-bubble-p4')), findsNothing);
    // 人数が多いほど顔は小さい.
    expect(
      PublicDemoOfficePicture.faceSizeFor(20),
      lessThan(PublicDemoOfficePicture.faceSizeFor(5)),
    );
  });
}
