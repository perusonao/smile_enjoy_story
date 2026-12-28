// 1年目のガイドと開始画面の改良（Owner決定 2026-12-17）とレイアウト
// レビューの反映: 360×800 でスクロールなしの実測と、ガイドのオン/オフ.
//
// 撮影は SES_YEAR1_GUIDE_SCREENSHOTS=1 のときだけ（docs/reports/
// screenshots/year1_guide/ に PNG と metrics.txt を書く）。日本語の字形は
// 端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_opening_marker.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_story_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_opening_context_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

class _FixedSaveService extends PublicDemoSaveService {
  _FixedSaveService(this._aggregate);
  final PublicDemoAggregate? _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

/// 開始画面を出すためのしるし（まだ見ていない）.
class _UnseenMarker extends PublicDemoOpeningMarker {
  const _UnseenMarker() : super.persistent();

  @override
  Future<bool> hasSeenOpening() async => false;

  @override
  Future<void> markSeen() async {}

  @override
  Future<void> clear() async {}
}

final _boundaryKey = GlobalKey();
const _size = Size(360, 800);
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];
const _outDir = 'docs/reports/screenshots/year1_guide';

bool get _shots => Platform.environment['SES_YEAR1_GUIDE_SCREENSHOTS'] == '1';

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

Future<void> _pump(
  WidgetTester tester,
  PublicDemoAggregate? game, {
  PublicDemoGuideStore? store,
  PublicDemoOpeningMarker marker = const PublicDemoOpeningMarker(),
}) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      builder: (context, child) =>
          RepaintBoundary(key: _boundaryKey, child: child),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(game),
        openingMarker: marker,
        guideStore: store ?? PublicDemoGuideStore(enabledByDefault: true),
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

String _text(WidgetTester tester, String key) {
  final widget = tester.widget<Text>(find.byKey(Key(key)));
  return widget.data ?? widget.textSpan!.toPlainText();
}

final _metrics = <String>[];

/// 枠の高さ（上54・帯56・中央580・下の1行48・タブ62）とスクロールの有無.
void _expectFrame(WidgetTester tester, String name) {
  final scroll = <double>[];
  for (final element in find.byType(Scrollable).evaluate()) {
    final state = (element as StatefulElement).state as ScrollableState;
    final pos = state.position;
    if (pos.axis != Axis.vertical || !pos.hasContentDimensions) continue;
    scroll.add(pos.maxScrollExtent);
  }
  // 2026-12-18: 吹き出しは中央の枠の中に出し、下のひより1行はそのまま.
  final bottom = _height(tester, 'public-demo-hiyori-line');
  final values = {
    'top': _height(tester, 'public-demo-top-bar'),
    'band': _height(tester, 'public-demo-earning-band'),
    // トーストが出ている間は、その分の場所を下に空ける（2026-12-25）.
    'center': switch (_height(tester, 'public-demo-frame-center')) {
      final center? => center + (_height(tester, 'public-demo-toast-slot') ?? 0),
      null => null,
    },
    'bottom': bottom,
    'nav': _height(tester, 'public-demo-bottom-nav'),
  };
  _metrics.add(
    '$name: ${values.entries.map((e) => '${e.key}=${e.value?.toStringAsFixed(0)}').join(' ')}'
    ' scroll=${scroll.map((s) => s.toStringAsFixed(0)).join(',')}',
  );
  expect(values['top'], 54, reason: name);
  expect(values['band'], 56, reason: name);
  expect(values['center'], 580, reason: name);
  expect(values['bottom'], 48, reason: name);
  expect(values['nav'], 62, reason: name);
  expect(scroll.every((s) => s == 0), isTrue, reason: '$name scroll=$scroll');
  expect(tester.takeException(), isNull, reason: name);
  _expectCallout(tester, name);
}

/// ガイドの吹き出し（2026-12-18 作り直し）: 中央の枠の中に収まり、
/// 矢印が光っているボタンを指し、そのボタンには重ならない.
void _expectCallout(WidgetTester tester, String name) {
  final bubble = find.byKey(const Key('public-demo-guide-bubble'));
  if (bubble.evaluate().isEmpty) return;
  final center = tester.getRect(
    find.byKey(const Key('public-demo-frame-center')),
  );
  final rect = tester.getRect(bubble);
  expect(center.contains(rect.topLeft), isTrue, reason: '$name bubble=$rect');
  expect(
    center.contains(rect.bottomRight - const Offset(0.5, 0.5)),
    isTrue,
    reason: '$name bubble=$rect',
  );
  final arrow = find.byKey(const Key('public-demo-guide-arrow'));
  final glow = find.byKey(const Key('public-demo-guide-glow'));
  if (arrow.evaluate().isEmpty) return;
  expect(glow, findsOneWidget, reason: '$name: 矢印は光るボタンを1つだけ指す');
  final target = tester.getRect(glow);
  expect(rect.overlaps(target), isFalse, reason: '$name: 吹き出しがボタンに重なる');
  final tip = tester.getRect(arrow);
  expect(
    (tip.center.dx - target.center.dx).abs() < target.width / 2 + 1,
    isTrue,
    reason: '$name: 矢印がボタンの上か下にない',
  );
  // 2026-12-20: 光るボタンが今月のミッションのカードの中にあるときは、
  // 吹き出しはカード（ミッション）を覆わないよう外に出て、カードを指す.
  final card = find.byKey(const Key('public-demo-next-action'));
  final pointed =
      card.evaluate().isNotEmpty && tester.getRect(card).contains(target.center)
      ? tester.getRect(card)
      : target;
  expect(
    (tip.bottom - pointed.top).abs() < 6 ||
        (tip.top - pointed.bottom).abs() < 6,
    isTrue,
    reason: '$name: 矢印が指す場所に接していない',
  );
  if (identical(pointed, target) == false) {
    expect(rect.overlaps(pointed), isFalse, reason: '$name: 吹き出しがミッションに重なる');
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.pumpAndSettle();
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

/// 戦略ボットで進めて、[test] に合う最初の場面を取る.
PublicDemoAggregate? _sceneWhere(
  bool Function(PublicDemoAggregate aggregate) test, {
  int seed = 3,
  PublicDemoStrategyPolicy policy = PublicDemoStrategyPolicy.growthWithLoan,
}) {
  PublicDemoAggregate? found;
  void look(PublicDemoAggregate aggregate) {
    if (found == null && test(aggregate)) found = aggregate;
  }

  PublicDemoStrategyBot.run(seed, policy, onMonthStart: look, onStep: look);
  return found;
}

/// 画面と同じ材料で、今のガイドの案内を出す（月の作業の判断は除く）.
PublicDemoGuideHint? _hintOf(PublicDemoAggregate a) {
  final listed = [
    for (final d in PublicDemoDecisions.of(a))
      if (d.listed) d,
  ];
  return PublicDemoGuide.hintFor(
    a,
    listed: listed,
    mission: PublicDemoMonthMission.of(a, listed),
  );
}

/// 人数の多い盤面を作るための、採用を止めない方針（office_chibi_test と同じ）.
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

/// タブ3枚を確かめる盤面（名前・シード・方針・場面）.
final _tabScenes =
    <
      (
        String,
        int,
        PublicDemoStrategyPolicy,
        bool Function(PublicDemoAggregate),
      )
    >[
      (
        'april',
        3,
        PublicDemoStrategyPolicy.growthWithLoan,
        (a) => a.state.month == 4,
      ),
      (
        'late',
        3,
        PublicDemoStrategyPolicy.growthWithLoan,
        (a) => a.state.month >= 14,
      ),
      // 社員10人以上（採用を止めない方針）.
      ('many', 4, _hireEveryMonth, (a) => a.workflow.engineers.length >= 10),
    ];

bool _monthReady(WidgetTester tester) {
  final button = tester.widget<FilledButton>(
    find.byKey(const Key('public-demo-monthly-primary-cta')),
  );
  // 控えめなときは白地（style で白を指定）、済んだら既定の青.
  return button.style == null;
}

bool _glows(WidgetTester tester, String buttonKey) => find
    .ancestor(
      of: find.byKey(Key(buttonKey)),
      matching: find.byKey(const Key('public-demo-guide-glow')),
    )
    .evaluate()
    .isNotEmpty;

/// 待機の人がいない（いる月は、その提案が先のミッション: 2026-12-27）.
bool _loanMission(PublicDemoAggregate a) =>
    PublicDemoSalesDecisions.idleEngineers(a).isEmpty &&
    PublicDemoSalesDecisions.untrainedIdleEngineers(a).isEmpty &&
    PublicDemoDecisions.of(
      a,
    ).any((d) => d.storyKind == PublicDemoStoryEventKind.foundingLoan);

void main() {
  tearDownAll(() {
    if (!_shots) return;
    Directory(_outDir).createSync(recursive: true);
    File('$_outDir/metrics.txt').writeAsStringSync('${_metrics.join('\n')}\n');
  });

  testWidgets('開始画面: ボタンは縦の真ん中、すぐ下にガイド、経歴と技術力の帯', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var guide = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        builder: (context, child) =>
            RepaintBoundary(key: _boundaryKey, child: child),
        home: StatefulBuilder(
          builder: (context, setState) => PublicDemoOpeningContextScreen(
            startingCash: PublicDemoState.aprilStart().cash,
            monthlyFixedCost: PublicDemoSalary.baselineMonthlyExpenses,
            founders: [
              for (final e in publicDemoInitialEngineers)
                PublicDemoOpeningFounder(
                  id: e.id,
                  name: e.name,
                  summary: e.summary,
                ),
            ],
            onStart: () {},
            guideEnabled: guide,
            onGuideChanged: (v) => setState(() => guide = v),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsNothing);

    final button = tester.getRect(
      find.byKey(const Key('public-demo-opening-start-button')),
    );
    expect(button.center.dy, closeTo(_size.height / 2, 1));
    final toggle = tester.getRect(
      find.byKey(const Key('public-demo-opening-guide')),
    );
    expect(toggle.top - button.bottom, inInclusiveRange(0, 16));

    expect(_text(tester, 'public-demo-opening-tech-eng-01'), '技術力 中');
    expect(_text(tester, 'public-demo-opening-tech-eng-02'), '技術力 低〜中');
    expect(find.text('エンジニア歴3年'), findsOneWidget);
    expect(find.text('エンジニア歴2年'), findsOneWidget);
    expect(find.text('Java'), findsOneWidget);
    expect(find.text('JavaScript'), findsOneWidget);
    expect(find.textContaining('佐藤を案件に提案する'), findsOneWidget);
    expect(find.textContaining('2人を案件'), findsNothing);
    await _shot(tester, '00_start_guide_on');

    await tester.tap(find.byKey(const Key('public-demo-opening-guide-toggle')));
    await tester.pumpAndSettle();
    expect(guide, isFalse);
    expect(_text(tester, 'public-demo-opening-guide-state'), 'オフ');
    await _shot(tester, '00_start_guide_off');
  });

  testWidgets('開始画面でオフにすると、ホームに吹き出しも発光も出ず、設定もオフ', (tester) async {
    final store = PublicDemoGuideStore(enabledByDefault: true);
    await _pump(tester, null, store: store, marker: const _UnseenMarker());
    expect(
      find.byKey(const Key('public-demo-opening-context-screen')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('public-demo-opening-guide-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-opening-start-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('public-demo-guide-bubble')), findsNothing);
    expect(find.byKey(const Key('public-demo-guide-glow')), findsNothing);
    expect(find.byKey(const Key('public-demo-hiyori-line')), findsOneWidget);
    expect((await store.load()).enabled, isFalse);

    await tester.tap(find.byKey(const Key('public-demo-settings')));
    await tester.pumpAndSettle();
    final tile = tester.widget<SwitchListTile>(
      find.byKey(const Key('public-demo-guide-switch')),
    );
    expect(tile.value, isFalse);
  });

  testWidgets('4月: 吹き出し「案内 1/8」とミッションのボタンの発光、月ボタンは控えめ', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 7));
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-guide-arrow')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-guide-progress')),
        matching: find.text('案内 1/8'),
      ),
      findsOneWidget,
    );
    final text = _text(tester, 'public-demo-guide-text');
    // 文は今の画面で押すものを具体的に書く（2026-12-18）.
    expect(text, '佐藤さんを案件に提案するなら、このボタンを押してください');
    expect(text, isNot(contains('ホームに戻る')));
    expect(_text(tester, 'public-demo-mission-title'), '佐藤を案件に提案する');
    expect(
      find.byKey(const Key('public-demo-mission-progress')),
      findsOneWidget,
    );
    expect(_glows(tester, 'public-demo-next-action-button'), isTrue);
    expect(_glows(tester, 'public-demo-monthly-primary-cta'), isFalse);
    expect(_monthReady(tester), isFalse);
    _expectFrame(tester, 'april_home_guide');
    await _shot(tester, '01_april_home_guide');

    // 押すと営業タブ: 吹き出しはそのタブで押すものを説明する.
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
    await tester.pumpAndSettle();
    // 営業タブでは、そのタブの案件カードを光らせて指す（ホームへ戻らせない）.
    expect(
      _text(tester, 'public-demo-guide-text'),
      contains('佐藤さんをこの案件に提案するなら、この案件を押してください'),
    );
    expect(find.byKey(const Key('public-demo-guide-arrow')), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(PublicDemoProjectCard),
        matching: find.byKey(const Key('public-demo-guide-glow')),
      ),
      findsOneWidget,
    );
    _expectFrame(tester, 'april_sales_guide');
    await _shot(tester, '02_april_sales_guide');
  });

  testWidgets('「案内を閉じる」で通常プレイ、設定でオンに戻すと続きから', (tester) async {
    final store = PublicDemoGuideStore(enabledByDefault: true);
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 7), store: store);
    await tester.tap(find.byKey(const Key('public-demo-guide-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsNothing);
    expect(find.byKey(const Key('public-demo-guide-glow')), findsNothing);
    expect(find.byKey(const Key('public-demo-hiyori-line')), findsOneWidget);
    expect((await store.load()).enabled, isFalse);
    // ほかのボタンはふつうに押せる（強制しない）.
    expect(
      find.byKey(const Key('public-demo-next-action-button')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('public-demo-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-guide-switch')));
    await tester.pumpAndSettle();
    expect((await store.load()).enabled, isTrue);
    await tester.tap(find.byKey(const Key('public-demo-settings')));
    await tester.pumpAndSettle();
    expect(find.text('案内 1/8'), findsOneWidget);
    expect(_glows(tester, 'public-demo-next-action-button'), isTrue);
  });

  testWidgets('佐藤の参画後: 待機中の鈴木の提案がミッション、案内は鈴木へ（4/8）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final scene = _sceneWhere(
      (a) =>
          a.state.month == 4 &&
          a.clientBook.hasOrdered('eng-01') &&
          !a.clientBook.hasOrdered('eng-02') &&
          a.state.salesRemaining > 0,
    )!;
    await _pump(tester, scene);
    // 待機者がいる月は、その提案が最優先のミッション（2026-12-27）.
    expect(_monthReady(tester), isFalse);
    expect(find.text('今月のミッション'), findsOneWidget);
    expect(find.text('案内 4/8'), findsOneWidget);
    expect(
      _text(tester, 'public-demo-guide-text'),
      contains('鈴木さんも提案するなら、このボタンを押してください'),
    );
    expect(_glows(tester, 'public-demo-next-action-button'), isTrue);
    _expectFrame(tester, 'april_after_sato');
    await _shot(tester, '03_april_after_sato');
  });

  testWidgets('5月: 創業融資がミッション、吹き出しは300万円の判断', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final scene = _sceneWhere(
      (a) => a.state.month == 5 && a.state.canTakeFoundingLoan && _loanMission(a),
      seed: 4,
      policy: PublicDemoStrategyPolicy.standard,
    )!;
    await _pump(tester, scene);
    expect(_text(tester, 'public-demo-mission-title'), '創業融資を決める');
    expect(
      _text(tester, 'public-demo-guide-text'),
      '創業融資の300万円を借りるか決めるなら、このボタンを押してください',
    );
    expect(_monthReady(tester), isFalse);
    _expectFrame(tester, 'may_loan');
    await _shot(tester, '04_may_loan');
  });

  testWidgets('今月の案内が済むと、月を進めるボタンが光る', (tester) async {
    final scene = _sceneWhere(
      (a) =>
          a.state.month == 4 &&
          a.clientBook.hasOrdered('eng-01') &&
          a.state.salesRemaining == 0,
    )!;
    await _pump(tester, scene);
    expect(_monthReady(tester), isTrue);
    expect(_glows(tester, 'public-demo-monthly-primary-cta'), isTrue);
    expect(
      _text(tester, 'public-demo-guide-text'),
      contains('次の月へ進むなら、このボタンを押してください'),
    );
    _expectFrame(tester, 'april_done');
  });

  testWidgets('前のセーブ（JSON）もそのまま読めて、ガイドは状態から続きを出す', (tester) async {
    final scene = _sceneWhere(
      (a) => a.state.month == 5 && a.state.canTakeFoundingLoan && _loanMission(a),
      seed: 4,
      policy: PublicDemoStrategyPolicy.standard,
    )!;
    final restored = PublicDemoAggregate.fromJson(scene.toJson());
    await _pump(tester, restored);
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsOneWidget);
    expect(_text(tester, 'public-demo-mission-title'), '創業融資を決める');
  });

  testWidgets('採用: 社員タブで候補者の「面接する」を光らせて矢印で指す', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    // ガイドが候補者の面接を案内している場面を探す.
    PublicDemoAggregate? scene;
    for (final seed in [3, 1, 2, 4, 5, 6, 7, 8]) {
      scene = _sceneWhere(
        (a) =>
            a.workflow.engineers.length <= 6 &&
            (_hintOf(a)?.decisionId?.startsWith('candidate-') ?? false),
        seed: seed,
      );
      if (scene != null) break;
    }
    expect(scene, isNotNull, reason: '採用面接の案内の場面が作れなかった');
    await _pump(tester, scene!);
    await _tab(tester, PublicDemoTab.employees);
    final text = _text(tester, 'public-demo-guide-text');
    expect(text, matches(RegExp(r'^.+さんの面接をするなら、このボタンを押してください$')));
    expect(find.byKey(const Key('public-demo-guide-arrow')), findsOneWidget);
    final candidate = find.ancestor(
      of: find.byKey(const Key('public-demo-guide-glow')),
      matching: find.byType(PublicDemoCandidateCard),
    );
    expect(candidate, findsOneWidget);
    final name = tester.widget<PublicDemoCandidateCard>(candidate).data.name;
    expect(text, startsWith('${name.split(' ').first}さん'));
    _expectFrame(tester, 'hire_employees');
    await _shot(tester, '05_hire_employees');
  });

  testWidgets('押すものがないタブ（会計）には吹き出しを出さない', (tester) async {
    await _pump(tester, PublicDemoAggregate.initial(runSeed: 7));
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsOneWidget);
    await _tab(tester, PublicDemoTab.accounting);
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsNothing);
    expect(find.textContaining('ホームに戻る'), findsNothing);
    expect(find.byKey(const Key('public-demo-hiyori-line')), findsOneWidget);
    // 社員タブにも佐藤の提案のボタンはないので、吹き出しは出さない.
    await _tab(tester, PublicDemoTab.employees);
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsNothing);
  });

  for (final (name, seed, policy, pick) in _tabScenes) {
    testWidgets('タブ3枚: 上部は共通、360×800でスクロールなし ($name)', (tester) async {
      if (_shots) await tester.runAsync(_loadFont);
      final scene = _sceneWhere(pick, seed: seed, policy: policy)!;
      await _pump(tester, scene);
      // 上部: 「4月（1/12か月目）」と評判の目標.
      expect(
        _text(tester, 'public-demo-top-bar-month-progress'),
        '${scene.state.month - 3}/12か月目',
      );
      expect(
        find.byKey(const Key('public-demo-reputation-goal')),
        findsOneWidget,
      );
      for (final tab in [
        PublicDemoTab.employees,
        PublicDemoTab.sales,
        PublicDemoTab.accounting,
      ]) {
        await _tab(tester, tab);
        _expectFrame(tester, '${name}_${tab.name}');
        if (tab == PublicDemoTab.employees) {
          // 1人1行、10人まで並び、待機中が上.
          final rows = find.byType(PublicDemoEmployeeRow);
          final shown = scene.workflow.engineers.length.clamp(0, 10);
          expect(rows, findsNWidgets(shown));
          final data = [
            for (final e in rows.evaluate())
              (e.widget as PublicDemoEmployeeRow).data,
          ];
          final firstWorking = data.indexWhere((d) => d.working);
          if (firstWorking >= 0) {
            expect(
              data.skip(firstWorking).every((d) => d.working),
              isTrue,
              reason: '待機中は稼働中より上',
            );
          }
          expect(find.textContaining(scene.officeStage.label), findsWidgets);
        }
        if (tab == PublicDemoTab.accounting) {
          expect(
            find.byKey(const Key('public-demo-accounting-office')),
            findsOneWidget,
          );
        }
        await _shot(tester, '10_${name}_${tab.name}');
      }
    });
  }

  group('ガイドの既定', () {
    test('初回はオン、オフにしたら覚える', () async {
      final store = PublicDemoGuideStore(enabledByDefault: true);
      expect((await store.load()).enabled, isTrue);
      await store.setEnabled(false);
      expect((await store.load()).enabled, isFalse);
    });

    test('新しいゲームは、前にオフにしていてもオンで始まる', () async {
      final store = PublicDemoGuideStore(enabledByDefault: true);
      await store.markTipSeen('tip-renewal');
      await store.setEnabled(false);
      await store.startNewRun();
      final settings = await store.load();
      expect(settings.enabled, isTrue);
      expect(settings.seenTips, isEmpty);
    });

    test('保存するストア: 前の周回のオフは、新しいゲームに持ち越さない', () async {
      SharedPreferences.setMockInitialValues({
        PublicDemoGuideStore.enabledKey: false,
      });
      final store = PublicDemoGuideStore.persistent();
      expect((await store.load()).enabled, isFalse, reason: '続きからはそのまま');
      await store.startNewRun();
      expect((await store.load()).enabled, isTrue);
    });

    test('製品版の印がなければ、保存するストアの既定はオン', () {
      expect(PublicDemoGuideStore.productBuild, isFalse);
      expect(PublicDemoGuideStore.persistent().enabledByDefault, isTrue);
    });
  });
}
