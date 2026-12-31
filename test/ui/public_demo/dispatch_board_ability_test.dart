// パワプロ・ファイプロ風 第1弾（Owner決定 2026-12-18）: 出向先ボードと能力ランク表示.
//
// 1. 出向先ボード: オフィスには待機中と総務・営業だけ座り、客先に出ている人は
//    壁のホワイトボードの札になる. 押すと顔・名前・客先名・単価・開始月・契約の
//    残り月数が分かるモーダル. 帰社日は参画中も集まる.
// 2. 能力ランク: ランクと特徴名を常に出し、パラメータはタイル（ランク・バー・色）.
//    押すと詳細. 分かっていない値は出さない.
//
// 撮影は SES_DISPATCH_ABILITY_SCREENSHOTS=1 のときだけ
// （docs/reports/screenshots/dispatch-board-ability/ に PNG を書く）.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/public_demo/public_demo_settlement.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_return_day.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_ability_rank.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_dispatch_board.dart';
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

final _boundaryKey = GlobalKey();
const _size = Size(360, 800);
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];
const _outDir = 'docs/reports/screenshots/dispatch-board-ability';

bool get _shots =>
    Platform.environment['SES_DISPATCH_ABILITY_SCREENSHOTS'] == '1';

Future<void> _loadFont() async {
  final path = _fontPaths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return;
  final bytes = File(path).readAsBytesSync();
  for (final family in [SesTheme.fontFamily, 'Roboto']) {
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
    await loader.load();
  }
}

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      builder: (context, child) =>
          RepaintBoundary(key: _boundaryKey, child: child),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (!_shots) return;
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final image = element.widget as Image;
      await precacheImage(image.image, element);
    }
  });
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

List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

void _expectNoScroll(WidgetTester tester, String reason) =>
    expect(_scrollExtents(tester).every((s) => s == 0), isTrue, reason: reason);

PublicDemoAggregate _botMonth(
  int seed,
  PublicDemoStrategyPolicy policy,
  int month,
) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    seed,
    policy,
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) captured ??= aggregate;
    },
  );
  return captured!;
}

/// 参画中・待機の両方がいる月（9月）.
PublicDemoAggregate _mixedMonth() {
  PublicDemoAggregate? found;
  for (var seed = 0; seed < 50 && found == null; seed++) {
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (a) {
        if (found != null) return;
        final board = PublicDemoDispatchBoard.of(a);
        final faces = PublicDemoFrameDisplay.facesOf(a);
        final waiting = faces
            .where((f) => f.workState == PublicDemoFaceState.waiting)
            .length;
        if (a.state.month >= 7 && board.workingCount >= 2 && waiting >= 1) {
          found = a;
        }
      },
    );
  }
  return found!;
}

PublicDemoAggregate _baseGame() =>
    _botMonth(0, PublicDemoStrategyPolicy.growthWithLoan, 9);

/// [id] についてたくさん分かったことにする（表示の確認用）.
PublicDemoAggregate _withKnowledge(PublicDemoAggregate game, String id) {
  const codec = PublicDemoSaveCodec();
  final json = (jsonDecode(codec.encode(game)) as Map).cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  final management = (state['management'] as Map? ?? {})
      .cast<String, dynamic>();
  management['traitKnowledge'] = {
    id: {
      'techDev': 'clear',
      'techInfra': 'clear',
      'techOps': 'faint',
      'sociability': 'clear',
      'proposal': 'clear',
      'patience': 'clear',
      'ambition': 'clear',
      'health': 'clear',
      'feelings': 'clear',
    },
  };
  state['management'] = management;
  (json['aggregate'] as Map)['state'] = state;
  return codec.decode(jsonEncode(json))!;
}

void main() {
  setUpAll(() async {
    if (_shots) await _loadFont();
  });

  group('出向先ボード（データ）', () {
    test('参画中は客先名・単価・開始月・残り月数、参画決定は来月から', () {
      final game = _mixedMonth();
      final board = PublicDemoDispatchBoard.of(game);
      expect(board.workingCount, greaterThanOrEqualTo(2));
      for (final entry in board.working) {
        expect(entry.pending, isFalse);
        expect(entry.clientName, isNotEmpty);
        expect(entry.monthlyRate, isNotNull, reason: entry.name);
        expect(entry.startLabel, endsWith('から'));
        final assignment = game.workflow.assignments.firstWhere(
          (a) => a.engineerId == entry.engineerId,
        );
        if (assignment.hasContractTerm) {
          // 残り月数＝期限の月 − 今月 + 1（今月を含む）.
          expect(
            entry.remainingMonths,
            assignment.contractEndMonth! - game.state.month + 1,
          );
          expect(entry.remainingLabel, contains('月'));
        }
      }
      for (final entry in board.pending) {
        expect(entry.startLabel, startsWith('来月'));
        expect(entry.remainingLabel, 'これから決まる');
      }
      // 営業へ配置転換した人は客先に出ていないので載せない.
      for (final entry in board.entries) {
        expect(
          PublicDemoFrameDisplay.isInSales(game, entry.engineerId),
          isFalse,
        );
      }
    });

    test('オフィスに座るのは待機中だけ（参画中・参画決定は座らない）', () {
      final game = _mixedMonth();
      final roster = PublicDemoHomeRoster.of(game);
      final seated = {for (final f in roster.faces) f.engineerId};
      for (final face in PublicDemoFrameDisplay.facesOf(game)) {
        final expected =
            face.workState == PublicDemoFaceState.waiting ||
            face.workState == PublicDemoFaceState.danger ||
            roster.gatheredIds.contains(face.engineerId) ||
            PublicDemoFrameDisplay.isInSales(game, face.engineerId);
        expect(seated.contains(face.engineerId), expected, reason: face.name);
      }
      expect(
        roster.board.workingCount,
        PublicDemoDispatchBoard.of(game).workingCount,
      );
    });

    test('帰社日（強制）は参画中も集まる。廃止・オンライン併用・方針未定は集まらない', () {
      final game = _mixedMonth();
      final board = PublicDemoDispatchBoard.of(game);
      expect(PublicDemoHomeRoster.gatheredOf(game), isEmpty, reason: '方針未定');
      var gathered = <String>{};
      for (final policy in PublicDemoReturnDayPolicy.values) {
        final next = game.chooseReturnDay(policy);
        if (identical(next, game)) continue;
        final ids = PublicDemoHomeRoster.gatheredOf(next);
        switch (policy) {
          case PublicDemoReturnDayPolicy.forced:
            gathered = ids;
            expect(
              ids.containsAll(board.working.map((e) => e.engineerId)),
              isTrue,
              reason: '強制は全員来る',
            );
          case PublicDemoReturnDayPolicy.voluntary:
            expect(
              ids.every(
                (id) => next.returnDayPreview().any(
                  (p) => p.engineerId == id && p.attends,
                ),
              ),
              isTrue,
            );
          case PublicDemoReturnDayPolicy.onlineHybrid:
          case PublicDemoReturnDayPolicy.abolished:
            expect(ids, isEmpty, reason: policy.label);
        }
      }
      if (gathered.isNotEmpty) {
        final forced = game.chooseReturnDay(PublicDemoReturnDayPolicy.forced);
        final seated = {
          for (final f in PublicDemoHomeRoster.of(forced).faces) f.engineerId,
        };
        expect(seated.containsAll(gathered), isTrue);
      }
    });
  });

  group('出向先ボード（360×800）', () {
    testWidgets('壁のホワイトボードに参画中の人数と札、押すとモーダル', (tester) async {
      final game = _mixedMonth();
      final board = PublicDemoDispatchBoard.of(game);
      await _pump(tester, game);
      await _shot(tester, 'home_board');
      _expectNoScroll(tester, 'ホーム');
      expect(
        find.byKey(const Key('public-demo-dispatch-board')),
        findsOneWidget,
      );
      expect(find.text('参画中${board.workingCount}人'), findsOneWidget);
      for (final entry in board.entries.take(4)) {
        expect(
          find.byKey(Key('public-demo-board-plate-${entry.engineerId}')),
          findsOneWidget,
          reason: entry.name,
        );
      }
      // 客先に出ている人は机に座らない.
      for (final entry in board.entries) {
        expect(
          find.byKey(Key('public-demo-office-face-${entry.engineerId}')),
          findsNothing,
          reason: entry.name,
        );
      }
      await _shot(tester, 'home_board');

      await tester.tap(find.byKey(const Key('public-demo-dispatch-board')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-dispatch-board-sheet')),
        findsOneWidget,
      );
      final first = board.entries.first;
      final row = find.byKey(
        Key('public-demo-dispatch-row-${first.engineerId}'),
      );
      expect(row, findsOneWidget);
      for (final text in [
        first.name,
        first.clientName,
        // 参画中の人は「期間」1行で開始月と終了月を出す（開始の行はない）.
        first.remainingLabel,
      ]) {
        expect(
          find.descendant(of: row, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      expect(
        find.descendant(
          of: row,
          matching: find.text(
            '${publicDemoManYen(first.monthlyRate!)}/月'
            '${PublicDemoSettlement.suffix(first.range!)}',
          ),
        ),
        findsOneWidget,
      );
      await _shot(tester, 'board_modal');
      await tester.tap(
        find.byKey(const Key('public-demo-dispatch-board-close')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-dispatch-board-sheet')),
        findsNothing,
      );
    });

    testWidgets('帰社日（強制）の月は、参画中の人も机に座る', (tester) async {
      final game = _mixedMonth().chooseReturnDay(
        PublicDemoReturnDayPolicy.forced,
      );
      final board = PublicDemoDispatchBoard.of(game);
      await _pump(tester, game);
      _expectNoScroll(tester, 'ホーム');
      for (final entry in board.working) {
        expect(
          find.byKey(Key('public-demo-office-face-${entry.engineerId}')),
          findsOneWidget,
          reason: entry.name,
        );
      }
      await _shot(tester, 'home_return_day_forced');
    });

    testWidgets('参画中がいない序盤は「参画中0人」', (tester) async {
      final game = PublicDemoAggregate.initial(runSeed: 7);
      await _pump(tester, game);
      _expectNoScroll(tester, 'ホーム');
      expect(find.text('参画中0人'), findsOneWidget);
      await tester.tap(find.byKey(const Key('public-demo-dispatch-board')));
      await tester.pumpAndSettle();
      expect(find.textContaining('まだ客先に参画している人はいません'), findsOneWidget);
    });
  });

  group('能力ランク（データ）', () {
    test('何も分からない人は「？」と「まだ見えない人」、値は出さない', () {
      final game = PublicDemoAggregate.initial(runSeed: 7);
      final profile = PublicDemoAbilityProfile.ofEmployee(game, 'eng-01');
      expect(profile.tiles, hasLength(12));
      expect(profile.summary.rank, '？');
      expect(profile.summary.featureName, 'まだ見えない人');
      for (final tile in profile.tiles) {
        expect(tile.known, isFalse);
        expect(tile.mark, '？');
        expect(tile.bars, 0);
        expect(tile.effect, isEmpty);
        expect(tile.how, isNotEmpty);
      }
    });

    test('分かったものだけランクとバー、うっすらは「？」付き、色は効果', () {
      final game = _withKnowledge(_baseGame(), 'eng-01');
      final traits = game.traitsOf('eng-01');
      final profile = PublicDemoAbilityProfile.ofEmployee(game, 'eng-01');
      final byKey = {for (final t in profile.tiles) t.key: t};
      final social = byKey['sociability']!;
      expect(social.band, traits.bandOf(PublicDemoTrait.sociability));
      expect(social.mark, PublicDemoRankScale.letter(social.band!));
      expect(social.bars, PublicDemoRankScale.bars(social.band!));
      expect(social.tone, PublicDemoEffectTone.ofBand(social.band!));
      expect(social.effect, isNotEmpty);
      final ops = byKey['techOps']!;
      expect(ops.faint, isTrue);
      expect(ops.mark, endsWith('？'));
      // 分かっていないもの（勤怠・素行）は値を出さない.
      for (final key in ['attendance', 'conduct', 'negotiation']) {
        expect(byKey[key]!.known, isFalse, reason: key);
        expect(byKey[key]!.mark, '？');
      }
      // 本音は ○/△.
      expect(['○', '△'], contains(byKey['feelings']!.mark));
      // ランクは、はっきり分かったものだけから決まる（うっすらは数えない）.
      final clear = profile.tiles.where((t) => t.clear && t.key != 'feelings');
      expect(profile.summary.clearCount, clear.length);
      expect(profile.summary.judged, isTrue);
      expect(profile.summary.featureName, isNotEmpty);
      // 数字の「力」は出さない.
      for (final tile in profile.tiles.where((t) => t.known)) {
        expect(
          RegExp(r'[0-9]').hasMatch(tile.phrase),
          isFalse,
          reason: tile.phrase,
        );
      }
    });

    test('特徴名は、はっきり分かった高いパラメータから決まる', () {
      // 佐藤 健: 社交性・忍耐力・健康が高い（固定）.
      final game = _withKnowledge(_baseGame(), 'eng-01');
      final summary = PublicDemoAbilityProfile.ofEmployee(
        game,
        'eng-01',
      ).summary;
      expect(summary.featureName, '人たらし');
      expect(summary.sellingTone, PublicDemoEffectTone.good);
      expect(summary.selling, contains('面談'));
    });

    test('効果の色: 高は緑・中は青・低は赤（意欲は常にふつう）', () {
      for (final trait in PublicDemoTrait.values) {
        for (final band in PublicDemoTraitBand.values) {
          final effect = PublicDemoTraitEffect.of(trait, band);
          expect(effect.text, isNotEmpty, reason: '$trait $band');
          if (trait == PublicDemoTrait.ambition) {
            expect(effect.tone, PublicDemoEffectTone.neutral);
          } else if (trait == PublicDemoTrait.patience &&
              band != PublicDemoTraitBand.low) {
            expect(effect.tone, PublicDemoEffectTone.neutral);
          } else {
            expect(effect.tone, PublicDemoEffectTone.ofBand(band));
          }
        }
      }
    });
  });

  group('能力ランク（360×800）', () {
    testWidgets('ランクと特徴名は3つのタブで常に出て、どれもスクロールなし', (tester) async {
      final game = _withKnowledge(_baseGame(), 'eng-01');
      await _pump(tester, game);
      await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-employee-card-eng-01')),
      );
      await tester.pumpAndSettle();
      final summary = PublicDemoAbilityProfile.ofEmployee(
        game,
        'eng-01',
      ).summary;
      for (final tab in const [
        'public-demo-profile-tab-actions',
        'public-demo-profile-tab-params',
        'public-demo-profile-tab-sheet',
      ]) {
        await tester.tap(find.byKey(Key(tab)));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('public-demo-ability-header')),
          findsOneWidget,
        );
        expect(find.text(summary.featureName), findsOneWidget, reason: tab);
        expect(find.text(summary.rank), findsWidgets, reason: tab);
        _expectNoScroll(tester, tab);
        if (tab.endsWith('params')) await _shot(tester, 'ability_tiles');
        if (tab.endsWith('actions')) await _shot(tester, 'ability_actions');
      }
    });

    testWidgets('タブを切り替えてもシートの高さは変わらず、選択中が一目で分かる', (tester) async {
      final game = _withKnowledge(_baseGame(), 'eng-01');
      await _pump(tester, game);
      await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-employee-card-eng-01')),
      );
      await tester.pumpAndSettle();
      const tabs = [
        'public-demo-profile-tab-actions',
        'public-demo-profile-tab-params',
        'public-demo-profile-tab-sheet',
      ];
      final panel = find.byKey(const Key('public-demo-profile-panel'));
      final sheetKey = find.byKey(const Key('public-demo-profile-body'));
      final heights = <double>[];
      for (final tab in tabs) {
        await tester.tap(find.byKey(Key(tab)));
        await tester.pumpAndSettle();
        heights.add(tester.getSize(panel).height);
        // 選択中のタブだけ✓が付き、タップできる大きさ（高さ44以上）.
        for (final other in tabs) {
          final button = find.byKey(Key(other));
          expect(tester.getSize(button).height, greaterThanOrEqualTo(44));
          expect(
            find.descendant(of: button, matching: find.byIcon(Icons.check)),
            other == tab ? findsOneWidget : findsNothing,
            reason: '$tab 選択中の $other',
          );
        }
        expect(sheetKey, findsOneWidget);
        _expectNoScroll(tester, tab);
      }
      expect(heights.toSet().length, 1, reason: 'タブごとの高さ: $heights');
    });

    testWidgets('タイルは12枚。押すと詳細（色分けメッセージ）、閉じるボタンは大きい', (tester) async {
      final game = _withKnowledge(_baseGame(), 'eng-01');
      await _pump(tester, game);
      await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-employee-card-eng-01')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('public-demo-profile-tab-params')));
      await tester.pumpAndSettle();
      final profile = PublicDemoAbilityProfile.ofEmployee(game, 'eng-01');
      for (final tile in profile.tiles) {
        expect(
          find.byKey(Key('public-demo-ability-tile-${tile.key}')),
          findsOneWidget,
          reason: tile.key,
        );
      }
      // 分かったタイル: 詳細に一言と効果.
      final social = profile.tiles.firstWhere((t) => t.key == 'sociability');
      await tester.tap(
        find.byKey(const Key('public-demo-ability-tile-sociability')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-ability-detail-sociability')),
        findsOneWidget,
      );
      final detail = find.byKey(
        const Key('public-demo-ability-detail-sociability'),
      );
      expect(
        find.descendant(of: detail, matching: find.text(social.phrase)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: detail, matching: find.text(social.effect)),
        findsOneWidget,
      );
      final close = find.byKey(const Key('public-demo-ability-detail-close'));
      expect(tester.getSize(close).height, greaterThanOrEqualTo(48));
      await _shot(tester, 'ability_detail_known');
      await tester.tap(close);
      await tester.pumpAndSettle();
      // 未判明のタイル: 分かる条件だけ.
      final unknown = profile.tiles.firstWhere((t) => t.key == 'attendance');
      await tester.tap(
        find.byKey(const Key('public-demo-ability-tile-attendance')),
      );
      await tester.pumpAndSettle();
      expect(find.text('まだ分からない'), findsOneWidget);
      expect(find.text(unknown.how), findsOneWidget);
      await _shot(tester, 'ability_detail_unknown');
      await tester.tap(
        find.byKey(const Key('public-demo-ability-detail-close')),
      );
      await tester.pumpAndSettle();
      _expectNoScroll(tester, '詳細を閉じたあと');
    });
  });
}
