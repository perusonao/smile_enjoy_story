// 序盤の選択肢を絞る（Owner決定 2026-12-16）: 4月のホーム・営業・判断
// シートと、360×800 でスクロールなしの実測.
//
// 撮影は SES_EARLY_CHOICES_SCREENSHOTS=1 のときだけ（docs/reports/
// screenshots/early_choices/ に PNG と metrics.txt を書く）。日本語の字形は
// 端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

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
const _outDir = 'docs/reports/screenshots/early_choices';

bool get _shots => Platform.environment['SES_EARLY_CHOICES_SCREENSHOTS'] == '1';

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

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  // 前の場面の判断シートを残さない.
  await tester.pumpWidget(const SizedBox.shrink());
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

/// One row of the 合否表.
class _Measure {
  _Measure(this.name, this.values, this.scroll);
  final String name;
  final Map<String, double?> values;
  final List<double> scroll;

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
        ' frame=${frameOk ? 'OK' : 'NG'} noScroll=${noScroll ? 'OK' : 'NG'}';
  }
}

final _rows = <_Measure>[];

_Measure _measure(WidgetTester tester, String name) {
  final sheet = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        ((w.key! as ValueKey<String>).value.startsWith(
              'public-demo-decision-sheet-',
            ) ||
            (w.key! as ValueKey<String>).value == 'public-demo-pending-sheet'),
  );
  final scroll = <double>[];
  for (final element in find.byType(Scrollable).evaluate()) {
    final state = (element as StatefulElement).state as ScrollableState;
    final pos = state.position;
    if (pos.axis != Axis.vertical || !pos.hasContentDimensions) continue;
    scroll.add(pos.maxScrollExtent);
  }
  final row = _Measure(name, {
    'top': _height(tester, 'public-demo-top-bar'),
    'band': _height(tester, 'public-demo-earning-band'),
    'center': _height(tester, 'public-demo-frame-center'),
    'hiyori': _height(tester, 'public-demo-hiyori-line'),
    'nav': _height(tester, 'public-demo-bottom-nav'),
    'next': _height(tester, 'public-demo-next-action'),
    'pipeline': _height(tester, 'public-demo-sales-pipeline'),
    'sheet': sheet.evaluate().isEmpty
        ? null
        : tester.getSize(sheet.first).height,
  }, scroll);
  _rows.add(row);
  return row;
}

Future<_Measure> _shot(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.pumpAndSettle();
  final row = _measure(tester, name);
  if (!_shots) return row;
  // 絵（オフィス・顔）を読み込んでから撮る.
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
  return row;
}

/// ホームの今月のミッションか「ほかの判断」から、題名が [title] の判断を開く.
Future<bool> _openDecision(WidgetTester tester, String title) async {
  final onMission = find.descendant(
    of: find.byKey(const Key('public-demo-next-action')),
    matching: find.text(title),
  );
  if (onMission.evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
    await tester.pumpAndSettle();
    return true;
  }
  final more = find.byKey(const Key('public-demo-more-decisions'));
  if (more.evaluate().isEmpty) return false;
  await tester.tap(more);
  await tester.pumpAndSettle();
  final row = find.text(title);
  if (row.evaluate().isEmpty) return false;
  await tester.ensureVisible(row.first);
  await tester.tap(row.first);
  await tester.pumpAndSettle();
  return true;
}

/// 戦略ボットで進めて、[test] に合う最初の場面を取る.
PublicDemoAggregate? _sceneWhere(
  bool Function(PublicDemoAggregate aggregate) test, {
  int seed = 4,
  PublicDemoStrategyPolicy policy = PublicDemoStrategyPolicy.standard,
}) {
  PublicDemoAggregate? found;
  void look(PublicDemoAggregate aggregate) {
    if (found == null && test(aggregate)) found = aggregate;
  }

  PublicDemoStrategyBot.run(seed, policy, onMonthStart: look, onStep: look);
  return found;
}

/// 判断シートに「力」の数値や面接の点数が出ていない.
void _expectNoPowerNumbers(WidgetTester tester) {
  final texts = [
    for (final widget in tester.widgetList<Text>(find.byType(Text)))
      widget.data ?? widget.textSpan?.toPlainText() ?? '',
  ];
  for (final text in texts) {
    expect(text, isNot(matches(RegExp(r'力\d'))), reason: text);
    expect(text, isNot(matches(RegExp(r'\d+点'))), reason: text);
  }
}

void main() {
  tearDownAll(() {
    if (!_shots) return;
    File('$_outDir/metrics.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('${_rows.map((r) => r.toString()).join('\n')}\n');
  });

  testWidgets('序盤: 4月は取引先1社・案件2件、提案できるのは佐藤健だけ', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final game = PublicDemoAggregate.initial(runSeed: 4);
    await _pump(tester, game);
    // ホーム: オフィスの絵が主役。今月のミッション1件、説明カードなし.
    expect(find.byKey(const Key('public-demo-office-picture')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-next-action')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-highlight-card')), findsNothing);
    expect(find.byKey(const Key('public-demo-outlook-card')), findsNothing);
    expect(find.text('今月のミッション'), findsOneWidget);
    final home = await _shot(tester, '01_april_home');
    expect(home.noScroll, isTrue, reason: '$home');
    expect(home.frameOk, isTrue, reason: '$home');

    await _tab(tester, PublicDemoTab.sales);
    final projects = game.projectCandidatesForMonth(4);
    expect(projects, hasLength(2));
    expect({for (final p in projects) p.client.id}, hasLength(1));
    final sales = await _shot(tester, '02_april_sales');
    expect(sales.noScroll, isTrue, reason: '$sales');
    _expectNoPowerNumbers(tester);

    // 高単価だが厳しい案件の判断シート: 条件の差で示し、鈴木葵は出せない.
    final strict = projects.reduce(
      (a, b) => a.monthlyRate >= b.monthlyRate ? a : b,
    );
    await tester.tap(find.byKey(Key('public-demo-project-card-${strict.id}')));
    await tester.pumpAndSettle();
    expect(find.textContaining('（求める経験'), findsWidgets);
    expect(find.text('佐藤健が参画すると提案できる'), findsOneWidget);
    _expectNoPowerNumbers(tester);
    await _shot(tester, '03_april_strict_project_sheet');

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await _tab(tester, PublicDemoTab.employees);
    await _shot(tester, '04_april_people');
    // 4月は研修も募集も出さない.
    expect(find.textContaining('研修に出すか'), findsNothing);
    expect(find.text('求人を出すか'), findsNothing);
  });

  testWidgets('序盤: 佐藤健の参画で鈴木葵の提案と新規開拓が開く', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final may = _sceneWhere(
      (g) =>
          g.state.month == 5 &&
          g.clientBook.hasOrdered('eng-01') &&
          g.clientBook.prospect == null &&
          g.state.salesRemaining == g.state.salesCapacity,
      seed: 0,
    );
    expect(may, isNotNull);
    await _pump(tester, may!);
    final home = await _shot(tester, '05_may_home');
    expect(home.noScroll, isTrue, reason: '$home');
    await _tab(tester, PublicDemoTab.sales);
    await _shot(tester, '06_may_sales');
    expect(find.text('佐藤健が参画すると提案できる'), findsNothing);
    await _tab(tester, PublicDemoTab.home);
    // 初回だけ強制（Owner決定 2026-12-19）: 「増やす／しない」を選び、増やすなら
    // 続けてタイプを選ぶ.
    expect(await _openDecision(tester, '取引先を増やしますか？'), isTrue);
    expect(find.text('増やす'), findsOneWidget);
    expect(find.text('しない'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-prospect:yes')),
    );
    await tester.pumpAndSettle();
    await _shot(tester, '07_may_prospect_sheet');
    expect(find.text('通りやすいが低単価'), findsOneWidget);
    expect(find.text('高単価だが厳しい'), findsOneWidget);
    expect(find.text('人数で大きな案件'), findsOneWidget);
  });

  testWidgets('序盤: 履歴書と面談・採用の判断', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    bool accepts(PublicDemoAggregate g, PublicDemoApplicant a) {
      final after = g.completeInterview(a.id).aggregate;
      final resume = after.resumeFor(a.id);
      return resume != null &&
          resume.acceptsRequested &&
          (resume.salaryRoom ?? 0) > 0;
    }

    Iterable<PublicDemoApplicant> fresh(PublicDemoAggregate g) =>
        g.workflow.applicants.where(
          (a) => !a.hasJoined && a.stage == PublicDemoApplicantStage.applied,
        );
    final withApplicant = _sceneWhere(
      (g) => g.state.salesRemaining > 0 && fresh(g).any((a) => accepts(g, a)),
    );
    expect(withApplicant, isNotNull);
    final applicant = fresh(
      withApplicant!,
    ).firstWhere((a) => accepts(withApplicant, a));
    await _pump(tester, withApplicant);
    expect(await _openDecision(tester, '${applicant.name}と面接するか'), isTrue);
    final resume = withApplicant.resumeFor(applicant.id)!;
    expect(find.textContaining(resume.skillLine), findsWidgets);
    expect(find.textContaining(resume.salaryLine), findsWidgets);
    expect(find.textContaining(resume.selfPr), findsWidgets);
    _expectNoPowerNumbers(tester);
    final sheet = await _shot(tester, '08_candidate_resume_sheet');
    expect(sheet.noScroll, isTrue, reason: '$sheet');

    final interviewed = withApplicant.completeInterview(applicant.id).aggregate;
    await _pump(tester, interviewed);
    expect(await _openDecision(tester, '${applicant.name}を採用するか'), isTrue);
    final after = interviewed.resumeFor(applicant.id)!;
    expect(find.textContaining(after.impression!), findsWidgets);
    expect(find.textContaining(after.negotiationLine!), findsWidgets);
    expect(find.textContaining('来月入社'), findsWidgets);
    _expectNoPowerNumbers(tester);
    final hire = await _shot(tester, '09_hire_sheet');
    expect(hire.noScroll, isTrue, reason: '$hire');
  });

  testWidgets('序盤: 研修は落ちたときか待機が続いたときに開き、効果が具体的', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final scene = _sceneWhere(
      (g) => PublicDemoSalesDecisions.idleEngineers(
        g,
      ).any((e) => PublicDemoSalesDecisions.canTrain(g, e.id)),
      // 帰社日・面談形式（2026-12-17）: seed 0 では対面面談で落ちる人が
      // いなくなったので、5月に研修が開く seed 1 で見る.
      seed: 1,
    );
    expect(scene, isNotNull);
    final engineer = PublicDemoSalesDecisions.idleEngineers(
      scene!,
    ).firstWhere((e) => PublicDemoSalesDecisions.canTrain(scene, e.id));
    await _pump(tester, scene);
    expect(await _openDecision(tester, '${engineer.name}を研修に出すか'), isTrue);
    expect(find.textContaining('の経験不足を1年分埋める・満足度が少し上がる'), findsWidgets);
    _expectNoPowerNumbers(tester);
    await _shot(tester, '10_training_sheet');
  });
}
