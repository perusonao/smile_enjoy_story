// 社員詳細のパラメータ欄・スキルシート欄と、候補者の履歴書シート
// （Owner決定 2026-12-18）. 360×800 でスクロールなし.
//
// 撮影は SES_STAFF_SHEET_SCREENSHOTS=1 のときだけ（docs/reports/
// screenshots/staff_sheet_resume/ に PNG を書く）.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_annual_income.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_employee_traits.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_frame_display.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_person_profile.dart';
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
const _outDir = 'docs/reports/screenshots/staff_sheet_resume';
bool get _shots => Platform.environment['SES_STAFF_SHEET_SCREENSHOTS'] == '1';

Future<void> _loadFont() async {
  const paths = [
    '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
    '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
  ];
  final path = paths.where((p) => File(p).existsSync()).firstOrNull;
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

Future<void> _pump(
  WidgetTester tester,
  PublicDemoAggregate game, {
  bool guide = false,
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
        guideStore: PublicDemoGuideStore(enabledByDefault: guide),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

void _expectNoScroll(WidgetTester tester, String reason) {
  expect(
    _scrollExtents(tester).every((s) => s == 0),
    isTrue,
    reason: '$reason scroll=${_scrollExtents(tester)}',
  );
  expect(tester.takeException(), isNull, reason: reason);
}

/// [id] について、11種と本音がぜんぶ分かったことにする（いちばん長い欄）.
PublicDemoAggregate _knowsAll(PublicDemoAggregate game, String id) {
  const codec = PublicDemoSaveCodec();
  final json = (jsonDecode(codec.encode(game)) as Map).cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  final management = (state['management'] as Map? ?? {})
      .cast<String, dynamic>();
  management['traitKnowledge'] = {
    id: {
      for (final trait in PublicDemoTrait.values) trait.name: 'clear',
      'feelings': 'clear',
    },
  };
  state['management'] = management;
  (json['aggregate'] as Map)['state'] = state;
  return codec.decode(jsonEncode(json))!;
}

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

Future<void> _openEmployee(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('public-demo-employee-card-$id')));
  await tester.pumpAndSettle();
}

/// 3つのタブを順に開き、どれもスクロールなしで1画面に収まる.
Future<void> _expectTabsFit(WidgetTester tester, String name) async {
  expect(find.byKey(const Key('public-demo-profile-panel')), findsOneWidget);
  _expectNoScroll(tester, '$name actions');
  await _shot(tester, '${name}_1_actions');
  await tester.tap(find.byKey(const Key('public-demo-profile-tab-params')));
  await tester.pumpAndSettle();
  _expectNoScroll(tester, '$name params');
  await _shot(tester, '${name}_2_params');
  await tester.tap(find.byKey(const Key('public-demo-profile-tab-sheet')));
  await tester.pumpAndSettle();
  _expectNoScroll(tester, '$name sheet');
  await _shot(tester, '${name}_3_sheet');
}

void main() {
  testWidgets('参画中の社員: ぜんぶ分かっても3つのタブはスクロールなし', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final base = _sceneWhere(
      (a) =>
          a.state.month >= 8 &&
          a.workflow.engineers.any(
            (e) =>
                PublicDemoFrameDisplay.isWorking(a, e.id) &&
                !PublicDemoFrameDisplay.isInSales(a, e.id) &&
                !a.management.isWarned(e.id),
          ),
    )!;
    final id = base.workflow.engineers
        .firstWhere(
          (e) =>
              PublicDemoFrameDisplay.isWorking(base, e.id) &&
              !PublicDemoFrameDisplay.isInSales(base, e.id) &&
              !base.management.isWarned(e.id),
        )
        .id;
    final game = _knowsAll(base, id);
    await _pump(tester, game);
    await _openEmployee(tester, id);
    // 参画中は 1on1 と契約の選択肢（研修の代わり）.
    expect(find.text('1on1・契約'), findsOneWidget);
    await _expectTabsFit(tester, 'working');
    // 12項目すべて「高/中/低」か本音の○△で、？はない.
    final profile = PublicDemoPersonProfile.ofEmployee(game, id);
    expect(profile.knownCount, PublicDemoPersonProfile.itemCount);
    expect(profile.params, hasLength(12));
    expect(profile.params.every((r) => r.known && !r.faint), isTrue);
  });

  testWidgets('待機中の社員: 研修・1on1 のタブ、何も分からなければ条件ごとにまとめる', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final game = PublicDemoAggregate.initial(runSeed: 7);
    const id = 'eng-01';
    await _pump(tester, game);
    await _openEmployee(tester, id);
    expect(find.text('研修・1on1'), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-decision-option-train')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('public-demo-decision-option-talk')),
      findsOneWidget,
    );
    await _expectTabsFit(tester, 'idle');
    final rows = PublicDemoPersonProfile.paramRows(game, id);
    // 11種＋本音が、分かる条件ごとの行にまとまる.
    expect(rows.length, lessThan(12));
    expect(rows.map((r) => r.label), contains('忍耐力・向上心・本音'));
    expect(rows.firstWhere((r) => r.label == '忍耐力・向上心・本音').line, '1on1で話すと分かる');
    // スキルシート欄: エンジニア歴・使える技術と経験年数・盛りなし.
    final sheet = PublicDemoSkillSheetSummary.of(game, id);
    expect(sheet.career, isNot('なし'));
    expect(sheet.skills, isNotEmpty);
    expect(sheet.skills.first.years, endsWith('年'));
    expect(sheet.padded, isFalse);
    expect(
      find.text('なし（経歴どおりに出している）'),
      findsOneWidget,
      reason: 'スキルシートのタブを開いている',
    );
  });

  testWidgets('盛ったスキルシートで提案した人は「盛り：あり」と出す', (tester) async {
    final april = PublicDemoAggregate.initial(runSeed: 4);
    final project = april
        .projectCandidatesForMonth(4)
        .firstWhere((p) => april.proposalBlockReason('eng-01', p.id) == null);
    final proposed = PublicDemoSalesDecisions.propose(
      april,
      engineerId: 'eng-01',
      projectId: project.id,
      padded: true,
    ).aggregate;
    final sheet = PublicDemoSkillSheetSummary.of(proposed, 'eng-01');
    expect(sheet.padded, isTrue);
    expect(sheet.paddingLine, startsWith('あり：'));
    expect(sheet.paddingLine, contains('+1年'));
    await _pump(tester, proposed);
    await _openEmployee(tester, 'eng-01');
    await tester.tap(find.byKey(const Key('public-demo-profile-tab-sheet')));
    await tester.pumpAndSettle();
    expect(find.text(sheet.paddingLine), findsOneWidget);
    _expectNoScroll(tester, 'padded sheet');
  });

  testWidgets('候補者カードを押すと履歴書シート、シートの「面接する」で面接へ', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final scene = _sceneWhere(
      (a) =>
          a.state.salesRemaining > 0 &&
          a.workflow.engineers.length <= 6 &&
          // 履歴書のスキル欄に年数が出る（実務経験のある）応募者がいる盤面.
          PublicDemoCandidateCardData.ofAll(a).any(
            (c) =>
                !c.interviewed &&
                PublicDemoResumeData.of(
                  a,
                  c.applicantId,
                )!.skills.join().contains('年'),
          ),
    );
    expect(scene, isNotNull);
    await _pump(tester, scene!);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    final candidate = PublicDemoCandidateCardData.ofAll(scene).firstWhere(
      (c) =>
          !c.interviewed &&
          PublicDemoResumeData.of(
            scene,
            c.applicantId,
          )!.skills.join().contains('年'),
    );
    final id = candidate.applicantId;
    // 一覧の「面接する」ボタンは残す.
    expect(
      find.byKey(Key('public-demo-candidate-interview-$id')),
      findsOneWidget,
    );
    // カードの名前のあたりを押す（ボタンではない所）.
    await tester.tap(find.text(candidate.name).first);
    await tester.pumpAndSettle();
    expect(find.byKey(Key('public-demo-resume-sheet-$id')), findsOneWidget);
    expect(_text(tester, 'public-demo-resume-name'), candidate.name);
    final data = PublicDemoResumeData.of(scene, id)!;
    expect(_text(tester, 'public-demo-resume-career'), data.career);
    expect(_text(tester, 'public-demo-resume-skills'), contains('年'));
    expect(
      _text(tester, 'public-demo-resume-salary'),
      // 年収（賞与込み）: 前職年収と希望年収（希望月給×14か月）を出す.
      allOf(
        contains('前職年収'),
        contains(
          '希望年収${candidate.salary * PublicDemoAnnualIncome.totalMonths ~/ 10000}万円',
        ),
      ),
    );
    expect(_text(tester, 'public-demo-resume-personality'), isNotEmpty);
    // パラメータ11種は見せない.
    for (final trait in PublicDemoTrait.values) {
      expect(
        find.descendant(
          of: find.byKey(Key('public-demo-resume-sheet-$id')),
          matching: find.textContaining(trait.label),
        ),
        findsNothing,
        reason: trait.label,
      );
    }
    _expectNoScroll(tester, 'resume');
    await _shot(tester, 'resume_sheet');

    await tester.tap(find.byKey(Key('public-demo-resume-interview-$id')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('public-demo-resume-sheet-$id')), findsNothing);
    // 2026-12-20: 履歴書の「面接する」から、判断シートを挟まず面接の画面へ.
    expect(
      find.byKey(Key('public-demo-decision-sheet-candidate-$id')),
      findsNothing,
    );
    expect(find.byKey(const Key('public-demo-hiring-view')), findsOneWidget);
    await _shot(tester, 'resume_to_interview');
  });

  testWidgets('面接が済んだ候補者の履歴書は「採用を決める」と面接の印象', (tester) async {
    final scene = _sceneWhere(
      (a) =>
          a.workflow.engineers.length <= 6 &&
          a.workflow.applicants.any(
            (x) =>
                !x.hasJoined && x.stage == PublicDemoApplicantStage.interviewed,
          ),
    );
    if (scene == null) {
      markTestSkipped('面接済みの候補者がいる場面が作れなかった');
      return;
    }
    await _pump(tester, scene);
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    final candidate = PublicDemoCandidateCardData.ofAll(
      scene,
    ).firstWhere((c) => c.interviewed);
    await tester.tap(find.text(candidate.name).first);
    await tester.pumpAndSettle();
    final button = find.byKey(
      Key('public-demo-resume-interview-${candidate.applicantId}'),
    );
    expect(
      find.descendant(of: button, matching: find.text('採用を決める')),
      findsOneWidget,
    );
    expect(find.text('面接の印象'), findsOneWidget);
    _expectNoScroll(tester, 'resume interviewed');
  });
}

String _text(WidgetTester tester, String key) {
  final widget = tester.widget<Text>(find.byKey(Key(key)));
  return widget.data ?? widget.textSpan!.toPlainText();
}
