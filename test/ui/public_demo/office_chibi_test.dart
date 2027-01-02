// ホームのオフィスのちびキャラ（Owner決定 2026-12-17）: 社員は顔のアイコン
// ではなく、机に座る2頭身の全身の絵. 総務（ひより）・営業担当も顔のある絵.
// 人数が増えたら小さくして並べ、名札は姓だけ、状態は縁取りの色、吹き出しと
// 「！」は判断待ちの人だけ. 顔のアイコンは社員カードなど小さい表示のまま.
//
// 1. 絵の割り当て: 社員2・ひより・営業担当・候補者12（生成された応募者も）.
// 2. 360×800 で3人・6人・10人（と5人・14人）の盤面がスクロールなし.
// 3. 縁取りの色・名札・吹き出し・空いた机.
//
// 撮影は SES_OFFICE_CHIBI_SCREENSHOTS=1 のときだけ（docs/reports/
// screenshots/office-chibi/ に PNG を書く）。日本語の字形は端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_candidate_archetype.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_office.dart';
import 'package:smile_enjoy_story/ui/asset_paths.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_face.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_home_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_office_chibi.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_portraits.dart';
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
const _outDir = 'docs/reports/screenshots/office-chibi';

bool get _shots => Platform.environment['SES_OFFICE_CHIBI_SCREENSHOTS'] == '1';

/// 人数の多い盤面を作るための、採用を止めない方針（表示の確認用）.
const _hireEveryMonth = PublicDemoStrategyPolicy(
  kind: PublicDemoStrategyKind.growthWithLoan,
  recruitMonths: {4, 5, 6, 7, 8, 9, 10, 11, 12, 13},
  selectiveHiring: false,
  minQualityForHire: 0,
  maxSalaryForHire: 900000,
  cashBufferForDiscretionarySpend: 0,
  trainWaitingEngineers: false,
  releaseDeclinedAssignments: true,
  takeFoundingLoan: true,
  ignoreCashBufferForRecruitment: true,
  renewalStyle: PublicDemoRenewalStyle.aggressive,
  officeMoveReserveMonths: 0,
  salesRepHireMonth: 5,
);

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

/// Every vertical scroll extent on screen (all 0 = no scroll).
List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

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

/// Asset names of the office chibi images on screen.
Set<String> _chibiOnScreen(WidgetTester tester) => {
  for (final image in tester.widgetList<Image>(find.byType(Image)))
    switch (image.image) {
      final ResizeImage r when r.imageProvider is AssetImage =>
        (r.imageProvider as AssetImage).assetName,
      final AssetImage a => a.assetName,
      _ => '',
    },
}..removeWhere((path) => !path.contains('/office/'));

void main() {
  setUpAll(() async {
    if (_shots) await _loadFont();
  });

  group('絵の割り当て', () {
    test('社員2・ひより・営業担当・候補者12にちびキャラがある', () {
      expect(
        PublicDemoPortraits.officeChibiFor('eng-01'),
        AssetPaths.officeChibiSatoKen,
      );
      expect(
        PublicDemoPortraits.officeChibiFor('eng-02'),
        AssetPaths.officeChibiSuzukiAoi,
      );
      expect(
        PublicDemoPortraits.officeChibiFor('hiyori'),
        AssetPaths.officeChibiHiyori,
      );
      expect(
        PublicDemoPortraits.officeChibiFor('sales-rep'),
        AssetPaths.officeChibiHayakawaMakoto,
      );
      for (final key in AssetPaths.candidatePortraits.keys) {
        expect(
          PublicDemoPortraits.officeChibiFor(
            '${PublicDemoCandidateArchetype.idPrefix}$key',
          ),
          AssetPaths.officeChibiCandidates[key],
          reason: key,
        );
      }
      // 客先はオフィスに座らない.
      expect(PublicDemoPortraits.officeChibiFor('client-axis-soft'), isNull);
    });

    test('生成された応募者は顔の絵と同じ人のちびキャラ（性別も同じ側）', () {
      PublicDemoPortraits.forgetNamesForTesting();
      PublicDemoPortraits.rememberNames({
        'recruitment-6-engineer-1': '田中 陽菜',
        'recruitment-7-engineer-1': '田中 太郎',
      });
      addTearDown(PublicDemoPortraits.forgetNamesForTesting);
      for (final (id, female) in [
        ('recruitment-6-engineer-1', true),
        ('recruitment-7-engineer-1', false),
      ]) {
        final portrait = PublicDemoPortraits.forPersonId(id)!;
        final key = AssetPaths.candidatePortraits.entries
            .firstWhere((e) => e.value == portrait)
            .key;
        expect(
          PublicDemoPortraits.officeChibiFor(id),
          AssetPaths.officeChibiCandidates[key],
        );
        expect(
          (female
                  ? PublicDemoPortraits.femaleCandidateKeys
                  : PublicDemoPortraits.maleCandidateKeys)
              .contains(key),
          isTrue,
        );
      }
      expect(PublicDemoPortraits.officeChibiFor('unknown-person'), isNull);
    });

    testWidgets('ちびキャラの絵は小さい（1枚24KB以下、16枚で360KB以下）', (tester) async {
      final paths = AssetPaths.officeChibiByPortrait.values.toSet();
      expect(paths, hasLength(16));
      var total = 0;
      for (final path in paths) {
        final data = await rootBundle.load(path);
        expect(data.lengthInBytes, lessThanOrEqualTo(24 * 1024), reason: path);
        total += data.lengthInBytes;
      }
      expect(total, lessThanOrEqualTo(360 * 1024));
    });
  });

  group('360×800 のホーム（スクロールなし）', () {
    testWidgets('3人（4月・ワンルーム）: 佐藤・鈴木・ひよりが机に座る', (tester) async {
      final game = _botMonth(0, PublicDemoStrategyPolicy.balanced, 4);
      expect(game.officeHeadcount, 3);
      await _pump(tester, game);
      expect(_scrollExtents(tester).every((s) => s == 0), isTrue);
      expect(_chibiOnScreen(tester), {
        AssetPaths.officeChibiSatoKen,
        AssetPaths.officeChibiSuzukiAoi,
        AssetPaths.officeChibiHiyori,
      });
      // 名札は姓だけ（ひよりは「ひより」）.
      for (final plate in ['佐藤', '鈴木', 'ひより']) {
        expect(
          find.descendant(
            of: find.byKey(const Key('public-demo-office-picture')),
            matching: find.text(plate),
          ),
          findsOneWidget,
          reason: plate,
        );
      }
      // オフィスの絵の中に顔のアイコンは出さない（ホームのオフィスだけ）.
      expect(
        find.descendant(
          of: find.byKey(const Key('public-demo-office-picture')),
          matching: find.byType(PublicDemoFace),
        ),
        findsNothing,
      );
      await _shot(tester, 'home_3people_oneRoom');
    });

    testWidgets('5人（ワンルームがいっぱい）', (tester) async {
      // 入社前受注の稼働直結（Owner決定 2026-12-21）で抽選が変わり、5人の月は
      // seed 14 の8月になった（seed 50 は8月に6人）.
      final game = _botMonth(14, PublicDemoStrategyPolicy.growthWithLoan, 8);
      expect(game.officeHeadcount, 5);
      expect(game.officeStage, PublicDemoOfficeStage.oneRoom);
      await _pump(tester, game);
      expect(_scrollExtents(tester).every((s) => s == 0), isTrue);
      await _shot(tester, 'home_5people_oneRoom_full');
    });

    testWidgets('6人（小さなオフィス）', (tester) async {
      // 面談の同席判断（2026-12-21）で抽選が変わり、6人の9月は seed 8 になった.
      // 取引先の倒産の追加（2026-12-31）で抽選が変わり、seed 4 になった.
      final game = _botMonth(4, PublicDemoStrategyPolicy.growthWithLoan, 9);
      expect(game.officeHeadcount, 6);
      expect(game.officeStage, PublicDemoOfficeStage.smallOffice);
      await _pump(tester, game);
      expect(_scrollExtents(tester).every((s) => s == 0), isTrue);
      // 出向先ボード（2026-12-18）: 机に座るのは待機中の人と総務・営業だけ.
      // 客先に出ている人はホワイトボードの札になる.
      final roster = PublicDemoHomeRoster.of(game);
      final seated = {
        for (final face in roster.faces) face.engineerId,
        for (final member in roster.staff) member.id,
      };
      expect(roster.board.workingCount, greaterThanOrEqualTo(1));
      expect(_chibiOnScreen(tester), {
        for (final id in seated)
          if (PublicDemoPortraits.officeChibiFor(id) case final asset?) asset,
      });
      await _shot(tester, 'home_6people_smallOffice');
    });

    testWidgets('10人（駅前オフィス・営業担当あり）', (tester) async {
      // 2026-12-17: 営業担当は応募者から採るため、営業のいる10人の月は
      // seed 7 の2月（内部11月）. ランダムイベント残り8件の追加で
      // 抽選が変わり、seed 2 から seed 49 に移した。外国籍の仕組み（2026-12-20）で
      // 給与が変わり、seed 7 に移した.
      // 市場の常駐化（2026-12-24）で抽選が変わり、seed 6 に移した.
      // 未経験の言語の見込みの上限（2026-12-27）で、seed 7 に移した.
      // 年齢でエンジニア歴を打ち切らない変更と合わせた状態では seed 57.
      // 追加の出来事4件（2027-01-01）で抽選が変わり、seed 11 に移した.
      // 入社前受注の請求を入社月からに直し、正反対のニュースを避ける変更
      // （2027-01-02）で抽選が変わり、seed 22 に移した.
      final game = _botMonth(22, _hireEveryMonth, 11);
      expect(game.officeHeadcount, 10);
      expect(game.officeStage, PublicDemoOfficeStage.stationOffice);
      expect(game.management.salesRepHiredMonth, isNotNull);
      await _pump(tester, game);
      expect(_scrollExtents(tester).every((s) => s == 0), isTrue);
      // 雇った営業担当（応募者の一人）のちびキャラと名札.
      expect(
        _chibiOnScreen(tester),
        contains(PublicDemoPortraits.officeChibiFor(game.salesRepPersonId)),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('public-demo-office-picture')),
          matching: find.text(game.salesRepName.split(' ').first),
        ),
        findsOneWidget,
      );
      await _shot(tester, 'home_10people_stationOffice');
    });

    testWidgets('14人（ビル1フロア）', (tester) async {
      // ランダムイベント残り8件の追加で抽選が変わり、14人の月は
      // seed 169 の1月（内部13月）になった. 人・物語・節目と営業の複数採用
      // （2026-12-20）で抽選がまた変わり、seed 16 の3月（内部15月）になった. ポジション＝単価帯（2026-12-20）で seed 247 の3月に変わった.
      // 入社前受注の稼働直結（2026-12-21）で seed 2 の3月になった.
      // 面談の判定の修正（2026-12-24）で seed 44 の3月になった.
      // 市場の常駐化（2026-12-24）で seed 7 の3月になった.
      // 同じ案件の単価・勤務形態の固定（2026-12-24 夜）で seed 5 の3月になった.
      // 年齢でエンジニア歴を打ち切らない変更（2026-12-27）で seed 44 の3月になった.
      // 入社前の案件をプレイヤーが選ぶ変更（2026-12-28）で seed 5 の3月になった.
      // 取引先の倒産の追加（2026-12-31）で seed 25 の3月になった.
      // 追加の出来事4件（2027-01-01）で seed 68 の3月になった.
      // 2027-01-02 の上の変更で seed 269 の3月になった.
      final game = _botMonth(269, _hireEveryMonth, 15);
      expect(game.officeHeadcount, 14);
      expect(game.officeStage, PublicDemoOfficeStage.buildingFloor);
      await _pump(tester, game);
      expect(_scrollExtents(tester).every((s) => s == 0), isTrue);
      await _shot(tester, 'home_14people_buildingFloor');
    });
  });

  group('縁取り・名札・吹き出し・空いた机', () {
    Future<void> pumpPicture(
      WidgetTester tester, {
      required List<PublicDemoFaceDisplay> faces,
      List<PublicDemoOfficeMember> staff = const [],
      required PublicDemoOfficeStage stage,
      required int headcount,
      Set<String> waiting = const {},
    }) async {
      tester.view.physicalSize = _size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: Scaffold(
            body: SizedBox(
              width: 332,
              height: 300,
              child: PublicDemoOfficePicture(
                faces: faces,
                staff: staff,
                stage: stage,
                headcount: headcount,
                waitingIds: waiting,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets('状態は縁取りの色（参画中・待機・危険）、ほかの人は白', (tester) async {
      final semantics = tester.ensureSemantics();
      const faces = [
        PublicDemoFaceDisplay(
          engineerId: 'eng-01',
          name: '佐藤 健',
          state: PublicDemoFaceState.working,
        ),
        PublicDemoFaceDisplay(
          engineerId: 'eng-02',
          name: '鈴木 葵',
          state: PublicDemoFaceState.waiting,
        ),
        PublicDemoFaceDisplay(
          engineerId: 'archetype-rookie',
          name: '小西 陽向',
          state: PublicDemoFaceState.danger,
          workState: PublicDemoFaceState.working,
        ),
      ];
      const hiyori = PublicDemoOfficeMember(
        id: 'hiyori',
        name: 'ひより',
        plate: 'ひより',
        kind: PublicDemoOfficeMemberKind.generalAffairs,
      );
      await pumpPicture(
        tester,
        faces: faces,
        staff: const [hiyori],
        stage: PublicDemoOfficeStage.oneRoom,
        headcount: 4,
        waiting: const {'eng-02'},
      );
      Color outlineOf(String id) {
        final finder = find.descendant(
          of: find.byKey(Key('public-demo-office-face-$id')),
          matching: find.byType(PublicDemoOutlinedChibi),
        );
        return tester.widget<PublicDemoOutlinedChibi>(finder).color;
      }

      expect(outlineOf('eng-01'), PublicDemoFacePalette.working);
      expect(outlineOf('eng-02'), PublicDemoFacePalette.waiting);
      expect(outlineOf('archetype-rookie'), PublicDemoFacePalette.danger);
      final others = tester
          .widgetList<PublicDemoOutlinedChibi>(
            find.byType(PublicDemoOutlinedChibi),
          )
          .where((w) => w.asset == AssetPaths.officeChibiHiyori);
      expect(others.single.color, Colors.white);
      // 吹き出しは判断待ちの人だけ.
      expect(
        find.byKey(const Key('public-demo-office-bubble-eng-02')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-office-bubble-eng-01')),
        findsNothing,
      );
      // 名札は姓だけ.
      expect(find.text('小西'), findsOneWidget);
      expect(find.text('小西 陽向'), findsNothing);
      // 読み上げは名前と状態（オフィスの絵の読み上げにまとまる）.
      expect(find.bySemanticsLabel(RegExp('鈴木 葵・待機')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('ひより・総務')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('机の数は段階の定員のまま、人数が増えると絵は小さい', (tester) async {
      double figureOf(PublicDemoOfficeStage stage, int people) =>
          PublicDemoOfficePicture.figureHeightFor(
            stage: stage,
            width: 332,
            height: 300,
            people: people,
          );
      expect(
        figureOf(PublicDemoOfficeStage.buildingFloor, 14),
        lessThan(figureOf(PublicDemoOfficeStage.stationOffice, 10)),
      );
      // 上にホワイトボード（出向先ボード）の高さを取るので、少ない人数の段階は
      // 高さの上限で並ぶ（同じ大きさ）.
      expect(
        figureOf(PublicDemoOfficeStage.stationOffice, 10),
        lessThanOrEqualTo(figureOf(PublicDemoOfficeStage.oneRoom, 3)),
      );
      expect(
        PublicDemoOfficePicture.faceSizeFor(20),
        lessThan(PublicDemoOfficePicture.faceSizeFor(3)),
      );
      // 前の列から埋める（行0が奥）、端数の列は奥で真ん中に寄せる.
      final first = PublicDemoOfficePicture.seatOf(
        PublicDemoOfficeStage.oneRoom,
        0,
        columns: 3,
      );
      expect(first.row, 1);
      expect(first.columnsInRow, 3);
      final back = PublicDemoOfficePicture.seatOf(
        PublicDemoOfficeStage.oneRoom,
        3,
        columns: 3,
      );
      expect(back.row, 0);
      expect(back.columnsInRow, 2);

      final faces = [
        for (final key in AssetPaths.candidatePortraits.keys.take(6))
          PublicDemoFaceDisplay(
            engineerId: '${PublicDemoCandidateArchetype.idPrefix}$key',
            name: '山田 $key',
            state: PublicDemoFaceState.working,
          ),
      ];
      await pumpPicture(
        tester,
        faces: faces,
        stage: PublicDemoOfficeStage.stationOffice,
        headcount: 6,
      );
      // 空いた机は定員−人数（12−6）.
      expect(
        find.descendant(
          of: find.byKey(const Key('public-demo-office-picture')),
          matching: find.byWidgetPredicate(
            (w) => w is CustomPaint && w.painter is PublicDemoEmptyDeskPainter,
          ),
        ),
        findsNWidgets(6),
      );
      expect(find.byType(PublicDemoOutlinedChibi), findsNWidgets(6));
      for (final face in faces) {
        expect(
          find.byKey(Key('public-demo-office-face-${face.engineerId}')),
          findsOneWidget,
        );
      }
    });
  });
}
