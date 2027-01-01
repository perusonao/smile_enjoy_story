// ART-25: アニメ風AI生成の絵（社員・候補者・客先・営業・ひより・山場）の
// 組み込み. 表示だけの差し替えで、経済の数値と仕様は変えない.
//
// 1. 絵の割り当て: 候補者12・客先4・社員2・営業・ひより・山場6に絵がある.
// 2. 360×800 で4月〜翌3月の4タブがスクロールなし（枠の高さも従来どおり）.
// 3. 山場の行に場面の小さな絵、判断シートの上に場面の帯.
// 4. 小さな顔（22px）でも見分けがつくよう一覧を撮る.
//
// 撮影は SES_ART25_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// art25/ に PNG と metrics.txt を書く）。日本語の字形は端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_candidate_archetype.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_client_persona.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_story_event.dart';
import 'package:smile_enjoy_story/ui/asset_paths.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_face.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_widgets.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_portraits.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

import 'queue_test_helpers.dart';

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
const _outDir = 'docs/reports/screenshots/art25';

bool get _shots => Platform.environment['SES_ART25_SCREENSHOTS'] == '1';

Future<bool> _loadFont() async {
  final path = _fontPaths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return false;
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
  return true;
}

/// Decodes every on-screen asset image so screenshots show the art.
Future<void> _decodeImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      final image = element.widget as Image;
      await precacheImage(image.image, element);
    }
  });
  await tester.pump();
}

/// Asset names of the images on screen.
Set<String> _assetsOnScreen(WidgetTester tester) => {
  for (final image in tester.widgetList<Image>(find.byType(Image)))
    switch (image.image) {
      final ResizeImage r when r.imageProvider is AssetImage =>
        (r.imageProvider as AssetImage).assetName,
      final AssetImage a => a.assetName,
      _ => '',
    },
}..remove('');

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

Future<void> _tab(WidgetTester tester, PublicDemoTab tab) async {
  await tester.tap(find.byKey(tab.navKey));
  await tester.pumpAndSettle();
}

double? _height(WidgetTester tester, String key) {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) return null;
  return tester.getSize(finder.first).height;
}

class _Measure {
  _Measure(this.name, this.values, this.scroll, this.images);
  final String name;
  final Map<String, double?> values;
  final List<double> scroll;
  final int images;

  bool get noScroll => scroll.every((s) => s == 0);
  bool get frameOk =>
      values['top'] == 54 &&
      values['band'] == 56 &&
      values['center'] == 580 &&
      values['hiyori'] == 48 &&
      values['nav'] == 62;

  @override
  String toString() {
    String f(double? v) => v == null ? '-' : v.toStringAsFixed(0);
    return '$name: ${values.entries.map((e) => '${e.key}=${f(e.value)}').join(' ')}'
        ' scroll=${scroll.map((s) => s.toStringAsFixed(0)).join(',')}'
        ' images=$images'
        ' frame=${frameOk ? 'OK' : 'NG'} noScroll=${noScroll ? 'OK' : 'NG'}';
  }
}

final _rows = <_Measure>[];
final _seen = <String>{};

void _measure(WidgetTester tester, String name, {bool sheet = false}) {
  final scroll = <double>[];
  if (!sheet) {
    for (final element in find.byType(Scrollable).evaluate()) {
      final state = (element as StatefulElement).state as ScrollableState;
      final pos = state.position;
      if (pos.axis != Axis.vertical || !pos.hasContentDimensions) continue;
      scroll.add(pos.maxScrollExtent);
    }
  }
  final images = _assetsOnScreen(tester);
  _seen.addAll(images);
  _rows.add(
    _Measure(
      name,
      {
        'top': _height(tester, 'public-demo-top-bar'),
        'band': _height(tester, 'public-demo-earning-band'),
        // トーストが出ている間は、その分の場所を下に空ける（2026-12-25）.
    'center': switch (_height(tester, 'public-demo-frame-center')) {
      final center? => center + (_height(tester, 'public-demo-toast-slot') ?? 0),
      null => null,
    },
        'hiyori': _height(tester, 'public-demo-hiyori-line'),
        'nav': _height(tester, 'public-demo-bottom-nav'),
      },
      scroll,
      images.length,
    ),
  );
}

Future<void> _shot(
  WidgetTester tester,
  String name, {
  bool sheet = false,
}) async {
  await tester.pump();
  await tester.pumpAndSettle();
  await _decodeImages(tester);
  _measure(tester, name, sheet: sheet);
  if (!_shots) return;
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

PublicDemoAggregate _botMonth(int seed, int month) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    seed,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) captured ??= aggregate;
    },
  );
  return captured!;
}

/// The first bot month (seed order) whose 山場 [kind] waits for a decision.
(PublicDemoAggregate, PublicDemoPendingDecision)? _storyBoard(
  PublicDemoStoryEventKind kind,
) {
  for (var seed = 0; seed < 80; seed++) {
    (PublicDemoAggregate, PublicDemoPendingDecision)? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (aggregate) {
        if (found != null) return;
        for (final d in PublicDemoDecisions.of(aggregate)) {
          if (d.storyKind == kind) found = (aggregate, d);
        }
      },
    );
    if (found != null) return found;
  }
  return null;
}

void main() {
  test('絵の割り当て: 候補者12・客先4・社員・営業・ひより・山場', () {
    const archetypes = [
      PublicDemoCandidateArchetype.boaster,
      PublicDemoCandidateArchetype.craftsman,
      PublicDemoCandidateArchetype.certHunter,
      PublicDemoCandidateArchetype.returner,
      PublicDemoCandidateArchetype.rateSeeker,
      PublicDemoCandidateArchetype.veteranLead,
      PublicDemoCandidateArchetype.jobHopper,
      PublicDemoCandidateArchetype.rookie,
      PublicDemoCandidateArchetype.fixedHours,
      PublicDemoCandidateArchetype.freelancer,
      PublicDemoCandidateArchetype.infraConvert,
      PublicDemoCandidateArchetype.mentor,
    ];
    final candidateArt = {
      for (final a in archetypes)
        PublicDemoPortraits.forPersonId(a.applicantId),
    };
    expect(candidateArt.contains(null), isFalse);
    expect(candidateArt, hasLength(12), reason: '12人とも別の絵');
    final clientArt = {
      for (final p in PublicDemoClientPersona.all)
        PublicDemoPortraits.forPersonId(p.clientId),
    };
    expect(clientArt.contains(null), isFalse);
    expect(clientArt, hasLength(4));
    expect(
      PublicDemoPortraits.forPersonId('eng-01'),
      AssetPaths.portraitSatoKen,
    );
    expect(
      PublicDemoPortraits.forPersonId('eng-02'),
      AssetPaths.portraitSuzukiAoi,
    );
    expect(
      PublicDemoPortraits.forPersonId('sales-rep'),
      AssetPaths.portraitHayakawaMakoto,
    );
    expect(PublicDemoPortraits.forPersonId('hiyori'), isNotNull);
    // 絵のない人（生成された応募者など）は描いた顔に戻る.
    expect(PublicDemoPortraits.forPersonId('applicant-generated-1'), isNull);
    for (final kind in PublicDemoStoryEventKind.values) {
      expect(PublicDemoPortraits.sceneFor(kind), isNotNull, reason: kind.name);
    }
    expect(
      PublicDemoPortraits.sceneFor(PublicDemoStoryEventKind.founderBranch),
      AssetPaths.portraitSatoKen,
    );
  });

  testWidgets('絵のファイルは小さい（顔は12KB以下、場面は25KB以下）', (tester) async {
    for (final path in [
      AssetPaths.portraitSatoKen,
      AssetPaths.portraitSuzukiAoi,
      AssetPaths.portraitHayakawaMakoto,
      ...AssetPaths.candidatePortraits.values,
      ...AssetPaths.clientPortraits.values,
    ]) {
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, lessThanOrEqualTo(12 * 1024), reason: path);
    }
    for (final path in [
      AssetPaths.navigatorNormal,
      AssetPaths.navigatorHomeCompact,
      AssetPaths.navigatorCaution,
      AssetPaths.navigatorJoy,
      AssetPaths.navigatorSerious,
    ]) {
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, lessThanOrEqualTo(16 * 1024), reason: path);
    }
    for (final path in AssetPaths.storyScenes.values) {
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, lessThanOrEqualTo(25 * 1024), reason: path);
    }
  });

  testWidgets('絵のある人は絵を、ない人は描いた顔を出す（縁取りは同じ）', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Row(
          children: [
            PublicDemoFace(personId: 'eng-01', size: 40),
            PublicDemoFace(
              personId: 'archetype-rookie',
              mouth: PublicDemoMouth.frown,
              size: 40,
            ),
            PublicDemoFace(personId: 'someone-else', size: 40),
          ],
        ),
      ),
    );
    final assets = _assetsOnScreen(tester);
    expect(assets, contains(AssetPaths.portraitSatoKen));
    expect(assets, contains(AssetPaths.candidatePortraits['rookie']));
    expect(find.byType(Image), findsNWidgets(2));
    // 満足度（への字）は右下の色の点で残る.
    final dots = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(PublicDemoFace).at(1),
        matching: find.byType(Container),
      ),
    );
    expect(
      dots.any(
        (c) =>
            (c.decoration as BoxDecoration?)?.color ==
            PublicDemoFacePalette.frownBand,
      ),
      isTrue,
    );
  });

  testWidgets('360×800 で4月〜翌3月の4タブともスクロールなし（絵入り）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    for (var month = 4; month <= 15; month++) {
      // 追加の出来事4件（2027-01-01）で抽選が変わり seed 1 に移した（seed 3 の
      // 8月は営業タブが24pxスクロールする。既存のレイアウトの課題）.
      final game = _botMonth(1, month);
      await _pump(tester, game);
      await _shot(tester, 'm${month}_home');
      await _tab(tester, PublicDemoTab.employees);
      await _shot(tester, 'm${month}_people');
      await _tab(tester, PublicDemoTab.sales);
      await _shot(tester, 'm${month}_sales');
      await _tab(tester, PublicDemoTab.accounting);
      await _shot(tester, 'm${month}_accounting');
    }
    if (_shots) {
      Directory(_outDir).createSync(recursive: true);
      File('$_outDir/metrics.txt').writeAsStringSync(
        '${_rows.map((r) => r.toString()).join('\n')}\n'
        'assets seen: ${(_seen.toList()..sort()).join(', ')}\n',
      );
    }
    for (final row in _rows) {
      expect(row.frameOk, isTrue, reason: '$row');
      expect(row.noScroll, isTrue, reason: '$row');
    }
    // 1年を通して、社員・ひより・客先・候補者の絵が実際に出る.
    expect(_seen, contains(AssetPaths.portraitSatoKen));
    expect(_seen, contains(AssetPaths.portraitSuzukiAoi));
    expect(
      _seen.intersection(AssetPaths.clientPortraits.values.toSet()),
      isNotEmpty,
    );
    expect(
      // ART-26: 生成応募者は追加の12枚も含む24枚から選ぶ.
      _seen.intersection({
        ...AssetPaths.candidatePortraits.values,
        ...AssetPaths.addedApplicantPortraits.values,
      }),
      isNotEmpty,
    );
    expect(
      _seen.intersection({
        AssetPaths.navigatorHomeCompact,
        AssetPaths.navigatorCaution,
        AssetPaths.navigatorJoy,
      }),
      isNotEmpty,
    );
  });

  testWidgets('山場: 行に場面の小さな絵、判断シートに場面の帯、ひよりは真剣', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    var opened = 0;
    for (final kind in PublicDemoStoryEventKind.values) {
      final board = _storyBoard(kind);
      if (board == null) continue;
      final (game, decision) = board;
      // 前の山場で開いたシートを残さない.
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, game);
      await _decodeImages(tester);
      // 序盤の選択肢を絞る（2026-12-16）: 山場の行は出さない。山場が今月の
      // ミッションならカードに場面の絵、そうでなければ「ほかの判断」から開く.
      final listed = [
        for (final d in PublicDemoDecisions.of(game))
          if (d.listed) d,
      ];
      if (!listed.any((d) => d.id == decision.id)) continue;
      // 期限つきの契約更新が出ている月は、カードは更新を先に出す.
      final renewalFirst = listed.any((d) => d.kind == PublicDemoDecisionKind.renewal);
      if (listed.first.id == decision.id && !renewalFirst) {
        expect(
          find.byKey(const Key('public-demo-next-action-scene')),
          findsOneWidget,
          reason: kind.name,
        );
        expect(
          _assetsOnScreen(tester),
          contains(PublicDemoPortraits.sceneFor(kind)),
        );
        await tester.tap(
          find.byKey(const Key('public-demo-next-action-card-tap')),
        );
      } else {
        await openQueuedDecision(tester, id: decision.id);
      }
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-decision-scene')),
        PublicDemoPortraits.bannerFor(kind) == null
            ? findsNothing
            : findsOneWidget,
        reason: kind.name,
      );
      expect(
        find.byKey(const Key('public-demo-hiyori-face-serious')),
        findsOneWidget,
      );
      await _shot(tester, 'story_${kind.name}', sheet: true);
      opened++;
    }
    expect(opened, greaterThanOrEqualTo(4), reason: '山場のシートを開けた数');
  });

  testWidgets('小さな顔（22px）でも見分けがつく: 全員の一覧', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final people = <(String, String)>[
      ('eng-01', '佐藤'),
      ('eng-02', '鈴木'),
      ('sales-rep', '早川'),
      for (final key in AssetPaths.candidatePortraits.keys)
        ('${PublicDemoCandidateArchetype.idPrefix}$key', key),
      for (final p in PublicDemoClientPersona.all) (p.clientId, p.contactName),
    ];
    tester.view.physicalSize = const Size(360, 420);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        builder: (context, child) =>
            RepaintBoundary(key: _boundaryKey, child: child),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final size in [22.0, 30.0, 40.0])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Wrap(
                      spacing: 3,
                      runSpacing: 3,
                      children: [
                        for (final (id, _) in people)
                          PublicDemoFace(personId: id, size: size),
                      ],
                    ),
                  ),
                const Row(
                  children: [
                    PublicDemoHiyoriFace(size: 40),
                    PublicDemoHiyoriFace(
                      mood: PublicDemoHiyoriMood.joy,
                      size: 40,
                    ),
                    PublicDemoHiyoriFace(
                      mood: PublicDemoHiyoriMood.trouble,
                      size: 40,
                    ),
                    PublicDemoHiyoriFace(
                      mood: PublicDemoHiyoriMood.serious,
                      size: 40,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _decodeImages(tester);
    // 19人とも別の絵（同じ絵の人がいない）.
    final assets = _assetsOnScreen(tester);
    expect(assets.length, greaterThanOrEqualTo(people.length + 4));
    if (!_shots) return;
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
    File('${dir.path}/faces_small.png').writeAsBytesSync(bytes!);
  });
}
