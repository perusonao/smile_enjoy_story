// 帰社日（Owner決定 2026-12-17）: ホームのオフィスの札から帰社日シートを開き、
// 4つの大きなボタンで方針を決める。強制は、ひよりが「嫌がる人もいます」と
// 止める。360×800 でスクロールなし。案件カードに勤務形態、面談画面に面談の
// 形式が出る.
//
// 撮影は SES_RETURN_DAY_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// return_day/ に PNG を書く）。日本語の字形は端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_interview_game_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_return_day_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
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
final _boundaryKey = GlobalKey();
const _outDir = 'docs/reports/screenshots/return_day';
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];

bool get _shots => Platform.environment['SES_RETURN_DAY_SCREENSHOTS'] == '1';

Future<void> _loadFont() async {
  final path = _fontPaths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return;
  final bytes = File(path).readAsBytesSync();
  for (final family in [SesTheme.fontFamily, 'Roboto']) {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await loader.load();
  }
}

Widget _boundary(BuildContext context, Widget? child) =>
    RepaintBoundary(key: _boundaryKey, child: child);

Future<void> _shot(WidgetTester tester, String name) async {
  if (!_shots) return;
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundaryKey),
  );
  final bytes = await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });
  final dir = Directory(_outDir)..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(bytes!);
}

void _setSize(WidgetTester tester) {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _pumpGame(WidgetTester tester, PublicDemoAggregate game) async {
  _setSize(tester);
  if (_shots) await tester.runAsync(_loadFont);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      builder: _boundary,
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 成長＋融資 seed 0 の [month] の月初め.
PublicDemoAggregate _botMonth(int month) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    0,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) captured ??= aggregate;
    },
  );
  return captured!;
}

final _sheet = find.byKey(const Key('public-demo-return-day-sheet'));
final _chip = find.byKey(const Key('public-demo-return-day-chip'));
final _confirm = find.byKey(const Key('public-demo-return-day-confirm'));

/// 帰社日シートが 360×800 に収まり、中にスクロールがない.
void _expectSheetFits(WidgetTester tester) {
  expect(_sheet, findsOneWidget);
  expect(tester.takeException(), isNull);
  expect(
    find.descendant(of: _sheet, matching: find.byType(Scrollable)),
    findsNothing,
  );
  expect(tester.getRect(_confirm).bottom, lessThanOrEqualTo(_size.height));
  for (final policy in PublicDemoReturnDayPolicy.values) {
    final button = find.byKey(Key('public-demo-return-day-${policy.name}'));
    expect(button, findsOneWidget);
    // 大きなボタン（指で押しやすい高さ）.
    expect(tester.getSize(button).height, greaterThanOrEqualTo(60));
  }
}

void main() {
  testWidgets('4月は帰社日の札が出ない（5月から）', (tester) async {
    await _pumpGame(tester, _botMonth(4));
    expect(_chip, findsNothing);
  });

  testWidgets('札から帰社日シートを開き、任意に決める（スクロールなし）', (tester) async {
    await _pumpGame(tester, _botMonth(8));
    expect(_chip, findsOneWidget);
    expect(find.text('帰社日 未定'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-return-day-chip-dot')),
      findsOneWidget,
    );
    await _shot(tester, '01_home_chip');

    await tester.tap(_chip);
    await tester.pumpAndSettle();
    _expectSheetFits(tester);
    await _shot(tester, '02_sheet_open');
    // まだ選んでいない: 決めるボタンは押せない.
    expect(tester.widget<FilledButton>(_confirm).onPressed, isNull);

    await tester.tap(find.byKey(const Key('public-demo-return-day-voluntary')));
    await tester.pumpAndSettle();
    _expectSheetFits(tester);
    expect(find.text('「任意」に決める'), findsOneWidget);
    await _shot(tester, '03_sheet_voluntary');
    expect(
      find.byKey(const Key('public-demo-return-day-cost')),
      findsOneWidget,
    );

    await tester.tap(_confirm);
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(find.text('帰社日を「任意」にしました。'), findsOneWidget);
    expect(find.text('帰社日 任意'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-return-day-chip-dot')),
      findsNothing,
    );
  });

  testWidgets('強制は、ひよりが「嫌がる人もいます」と止める', (tester) async {
    await _pumpGame(tester, _botMonth(8));
    await tester.tap(_chip);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-return-day-forced')));
    await tester.pumpAndSettle();
    _expectSheetFits(tester);
    // 強制を選ぶと、不満になる人の数が出る.
    final down = tester.widget<Text>(
      find.byKey(const Key('public-demo-return-day-down')),
    );
    expect(down.data, isNot('0人'));
    await _shot(tester, '04_sheet_forced');

    await tester.tap(_confirm);
    await tester.pumpAndSettle();
    final confirmSheet = find.byKey(
      const Key('public-demo-decision-sheet-return-day-forced-confirm'),
    );
    expect(confirmSheet, findsOneWidget);
    expect(find.textContaining('嫌がる人もいます'), findsWidgets);
    await _shot(tester, '05_hiyori_stops_forced');

    // やめておく: 帰社日シートに戻る（まだ決まっていない）.
    await tester.tap(find.byKey(const Key('public-demo-decision-option-stop')));
    await tester.pumpAndSettle();
    expect(confirmSheet, findsNothing);
    expect(_sheet, findsOneWidget);

    // もう一度押して、強制にする.
    await tester.tap(_confirm);
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-force')),
    );
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(find.text('帰社日 強制'), findsOneWidget);
    await _shot(tester, '06_home_forced');
  });

  testWidgets('社員が多くても、帰社日シートは 360×800 に収まる', (tester) async {
    // 成長＋融資で一番社員の多い3月（seed 0〜39）.
    PublicDemoAggregate? game;
    for (var seed = 0; seed < 40; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        onMonthStart: (aggregate) {
          if (aggregate.state.month != 14 ||
              aggregate.returnDayBlockReason != null) {
            return;
          }
          if (game == null ||
              aggregate.workflow.engineers.length >
                  game!.workflow.engineers.length) {
            game = aggregate;
          }
        },
      );
    }
    final biggest = game!;
    expect(biggest.workflow.engineers.length, greaterThanOrEqualTo(6));
    _setSize(tester);
    if (_shots) await tester.runAsync(_loadFont);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        builder: _boundary,
        home: PublicDemoReturnDayView(aggregate: biggest),
      ),
    );
    for (final policy in PublicDemoReturnDayPolicy.values) {
      await tester.tap(
        find.byKey(Key('public-demo-return-day-${policy.name}')),
      );
      await tester.pumpAndSettle();
      _expectSheetFits(tester);
      await _shot(tester, '07_many_${policy.name}');
      for (final engineer in biggest.workflow.engineers) {
        expect(
          find.byKey(Key('public-demo-return-day-person-${engineer.id}')),
          findsOneWidget,
        );
      }
    }
  });

  testWidgets('案件カードに勤務形態（出社／ハイブリッド／リモート）が出る', (tester) async {
    final game = _botMonth(8);
    final cards = PublicDemoProjectCardData.ofMonth(game);
    expect(cards, isNotEmpty);
    _setSize(tester);
    if (_shots) await tester.runAsync(_loadFont);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        builder: _boundary,
        home: Scaffold(
          body: Column(
            children: [
              for (final card in cards.take(4))
                PublicDemoProjectCard(data: card),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    await _shot(tester, '08_project_cards');
    for (final card in cards.take(4)) {
      final project = game
          .projectCandidatesForMonth(8)
          .firstWhere((p) => p.id == card.projectId);
      final style = PublicDemoWorkStyle.of(project.project.remotePolicy);
      expect(card.workStyle, style);
      expect(
        find.descendant(
          of: find.byKey(Key('public-demo-project-style-${card.projectId}')),
          matching: find.text(style.label),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('面談画面と同席シートに、面談の形式が出る', (tester) async {
    for (var seed = 0; seed < 6; seed++) {
      final start = PublicDemoAggregate.initial(runSeed: seed);
      final project = start
          .projectCandidatesForMonth(4)
          .firstWhere((p) => start.proposalBlockReason('eng-01', p.id) == null);
      final game = PublicDemoSalesDecisions.propose(
        start,
        engineerId: 'eng-01',
        projectId: project.id,
      ).aggregate;
      final partner = game.interviewPlanFor('eng-01', partner: true)!;
      final expected = PublicDemoInterviewFormat.forStyle(
        PublicDemoWorkStyle.of(project.project.remotePolicy),
        runSeed: seed,
        projectId: project.id,
      );
      expect(partner.format, expected, reason: 'seed $seed');

      final attend = PublicDemoSalesDecisions.attendDecisionFor(
        game,
        'eng-01',
      )!;
      final spec = PublicDemoSalesDecisions.specFor(game, attend)!;
      expect(spec.situation, contains(expected.label));

      _setSize(tester);
      if (_shots) await tester.runAsync(_loadFont);
      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          builder: _boundary,
          home: PublicDemoInterviewGameView(
            key: UniqueKey(),
            engineerId: 'eng-01',
            partner: partner,
            decisiveWorkLine: '決め手はこの仕事でした：入社前のJavaの開発（3年）',
            onPartnerFinished: (_) => null,
            onReceiveClientResult: () => null,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byKey(const Key('public-demo-interview-format')),
          matching: find.text(expected.shortLabel),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('public-demo-interview-format-note')),
          matching: find.text(expected.attendNote),
        ),
        findsOneWidget,
      );
      await _shot(tester, '09_interview_${expected.name}_seed$seed');
    }
  });
}
