// 公開版検証の指摘: 候補者「小林 拓也」の顔が描いた丸顔のまま残っていた
// （候補者カード・面接のシート・採用後の社員カード・上部の小さな顔）.
//
// 小林 拓也は名前付き候補者12名（archetype-*）ではなく、求人で生成される
// 応募者（recruitment-<月>-<媒体>-<番号>）. ART-25 では絵のない人として
// 描いた顔に戻していた. 生成された応募者と、その人が入社した社員にも、
// 候補者12枚のうち名前の性別に合う絵を当てる.
//
// あわせて、案件面談のシートの見出しは鞄の印ではなく面談に出る人の顔.
//
// 撮影は SES_ART25B_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// art25b/ に PNG を書く）.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/generation/name_pool.dart';
import 'package:smile_enjoy_story/domain/models/gender.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_candidate_archetype.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_interview.dart';
import 'package:smile_enjoy_story/ui/asset_paths.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_face.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_portraits.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_project_interview_dialog.dart';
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

const _size = Size(360, 800);
final _boundaryKey = GlobalKey();
const _outDir = 'docs/reports/screenshots/art25b';

bool get _shots => Platform.environment['SES_ART25B_SCREENSHOTS'] == '1';

Future<void> _loadFont() async {
  const paths = [
    '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
    '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
  ];
  final path = paths.where((p) => File(p).existsSync()).firstOrNull;
  if (path == null) return;
  final bytes = File(path).readAsBytesSync();
  for (final family in [SesTheme.fontFamily, 'Roboto']) {
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    await (FontLoader(
          'MaterialIcons',
        )..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer))))
        .load();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  if (!_shots) return;
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pumpAndSettle();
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

const _tabs = [
  PublicDemoTab.home,
  PublicDemoTab.employees,
  PublicDemoTab.sales,
  PublicDemoTab.accounting,
];

/// 公開版で見つかった人（求人で応募し、10月の月初めまでに入社する男性の
/// 応募者）. 戦略ボットの動きが変わると人も変わるので、シードを探して決める.
({int seed, String id, String name}) _scanFound() {
  for (var seed = 0; seed < 80; seed++) {
    final applied = <String, String>{};
    PublicDemoAggregate? tenth;
    void look(PublicDemoAggregate g) {
      for (final a in g.workflow.applicants) {
        if (a.id.startsWith('recruitment-') &&
            !a.hasJoined &&
            a.stage == PublicDemoApplicantStage.applied &&
            genderOfPersonName(a.name) == Gender.male) {
          applied[a.id] = a.name;
        }
      }
    }

    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onMonthStart: (g) {
        look(g);
        if (g.state.month == 10) tenth ??= g;
      },
      onStep: look,
    );
    final month10 = tenth;
    if (month10 == null) continue;
    for (final entry in applied.entries) {
      if (month10.workflow.engineers.any((e) => e.id == entry.key)) {
        return (seed: seed, id: entry.key, name: entry.value);
      }
    }
  }
  throw StateError('入社する男性の応募者の盤面が見つからない');
}

final _found = _scanFound();
int get _seed => _found.seed;
String get _kobayashiId => _found.id;
String get _kobayashiName => _found.name;

PublicDemoAggregate _botMonth(int month) => _botMonthOrNull(month)!;

/// The bot's board at the start of [month], or null when the run ended
/// before it (e.g. bankruptcy).
PublicDemoAggregate? _botMonthOrNull(int month) {
  PublicDemoAggregate? captured;
  PublicDemoStrategyBot.run(
    _seed,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (aggregate) {
      if (aggregate.state.month == month) captured ??= aggregate;
    },
  );
  return captured;
}

/// 小林 拓也がまだ応募者（面接前）の盤面. 序盤の選択肢を絞った後は、
/// 応募のあった月のうちに面接・採用まで進むことがあるので、手番ごとに見る.
PublicDemoAggregate _kobayashiApplied() {
  PublicDemoAggregate? captured;
  bool applied(PublicDemoAggregate g) => g.workflow.applicants.any(
    (a) =>
        a.id == _kobayashiId &&
        !a.hasJoined &&
        a.stage == PublicDemoApplicantStage.applied,
  );
  PublicDemoStrategyBot.run(
    _seed,
    PublicDemoStrategyPolicy.growthWithLoan,
    onMonthStart: (aggregate) {
      if (applied(aggregate)) captured ??= aggregate;
    },
    onStep: (aggregate) {
      if (applied(aggregate)) captured ??= aggregate;
    },
  );
  return captured!;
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

Future<void> _tab(WidgetTester tester, PublicDemoTab tab) async {
  await tester.tap(find.byKey(tab.navKey));
  await tester.pumpAndSettle();
}

/// The asset a face shows, or null when it is the drawn placeholder.
String? _faceAsset(WidgetTester tester, Finder face) {
  final images = find.descendant(of: face, matching: find.byType(Image));
  if (images.evaluate().isEmpty) return null;
  final image = tester.widget<Image>(images.first);
  return switch (image.image) {
    final ResizeImage r when r.imageProvider is AssetImage =>
      (r.imageProvider as AssetImage).assetName,
    final AssetImage a => a.assetName,
    _ => null,
  };
}

/// Every face of a person on screen that is still drawn (no art).
List<String> _drawnFaces(WidgetTester tester) => [
  for (final element in find.byType(PublicDemoFace).evaluate())
    if ((element.widget as PublicDemoFace).personId case final id
        when !id.startsWith('hiyori') &&
            _faceAsset(tester, find.byWidget(element.widget)) == null)
      id,
];

List<double> _verticalScroll(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

void main() {
  setUp(PublicDemoPortraits.forgetNamesForTesting);

  test('名前付き12名の絵は今までどおり、12人とも別の絵', () {
    final art = {
      for (final a in PublicDemoCandidateArchetype.all)
        PublicDemoPortraits.forPersonId(a.applicantId),
    };
    expect(PublicDemoCandidateArchetype.all, hasLength(12));
    expect(art.contains(null), isFalse);
    expect(art, hasLength(12));
    for (final a in PublicDemoCandidateArchetype.all) {
      expect(
        PublicDemoPortraits.forPersonId(a.applicantId),
        AssetPaths.candidatePortraits[a.key],
        reason: a.name,
      );
    }
    // 男女6枚ずつに分けた鍵は、候補者12枚とちょうど同じ.
    expect({
      ...PublicDemoPortraits.maleCandidateKeys,
      ...PublicDemoPortraits.femaleCandidateKeys,
    }, AssetPaths.candidatePortraits.keys.toSet());
  });

  test('生成された応募者は名前の性別に合う絵、同じ人はいつも同じ絵', () {
    final male = {
      for (final k in PublicDemoPortraits.maleCandidateKeys)
        AssetPaths.candidatePortraits[k],
    };
    final female = {
      for (final k in PublicDemoPortraits.femaleCandidateKeys)
        AssetPaths.candidatePortraits[k],
    };
    // 名前を覚えるまでは描いた顔のまま（名前が分からない人）.
    expect(PublicDemoPortraits.forPersonId(_kobayashiId), isNull);
    PublicDemoPortraits.rememberNames({
      _kobayashiId: _kobayashiName,
      'recruitment-7-engineer-2': '小林 花子',
      'free-template-experienced-01': '山本 陽菜',
    });
    final kobayashi = PublicDemoPortraits.forPersonId(_kobayashiId);
    expect(male, contains(kobayashi));
    expect(PublicDemoPortraits.forPersonId(_kobayashiId), kobayashi);
    expect(
      female,
      contains(PublicDemoPortraits.forPersonId('recruitment-7-engineer-2')),
    );
    expect(
      female,
      contains(PublicDemoPortraits.forPersonId('free-template-experienced-01')),
    );
    for (final given in ['翔太', '大輝', '蓮', '悠斗', '大輔', '直樹', '健太', '拓也']) {
      expect(genderOfPersonName('佐藤 $given'), Gender.male);
    }
    for (final given in femaleGivenNamesAll) {
      expect(genderOfPersonName('佐藤　$given'), Gender.female);
    }
    // 名前付き・社員・客先の絵は名前を覚えても変わらない.
    PublicDemoPortraits.rememberNames({'eng-01': '小林 花子'});
    expect(
      PublicDemoPortraits.forPersonId('eng-01'),
      AssetPaths.portraitSatoKen,
    );
  });

  testWidgets('小林 拓也: 候補者カードと面接のシートに絵の顔（360×800、スクロールなし）', (tester) async {
    final game = _kobayashiApplied();
    final applicant = game.workflow.applicants
        .where((a) => a.id == _kobayashiId)
        .single;
    expect(applicant.name, _kobayashiName);
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, game);
    for (final tab in _tabs) {
      await _tab(tester, tab);
      expect(_drawnFaces(tester), isEmpty, reason: '${tab.name}に描いた顔');
      expect(
        _verticalScroll(tester).every((s) => s == 0),
        isTrue,
        reason: '${tab.name}がスクロールする',
      );
    }
    await _tab(tester, PublicDemoTab.employees);
    final card = find.byKey(Key('public-demo-candidate-card-$_kobayashiId'));
    expect(card, findsOneWidget);
    await _shot(tester, 'employees_candidate');
    final art = _faceAsset(
      tester,
      find.descendant(of: card, matching: find.byType(PublicDemoFace)),
    );
    // ART-26: 男性・その人のエンジニア歴の帯・国籍の枠の絵.
    final slot =
        PublicDemoPortraits.applicantFaces[Gender
            .male]![PublicDemoAgeBand.ofExperienceMonths(
          applicant.experienceMonths,
        )]!;
    expect([
      for (final k
          in applicant.isForeign && slot.foreign.isNotEmpty
              ? slot.foreign
              : slot.japanese)
        AssetPaths.candidatePortraits[k] ??
            AssetPaths.addedApplicantPortraits[k],
    ], contains(art));
    // 面接のシート（判断シート）でも同じ絵.
    await tester.tap(
      find.byKey(Key('public-demo-candidate-interview-$_kobayashiId')),
    );
    await tester.pumpAndSettle();
    final sheetFaces = find.byWidgetPredicate(
      (w) => w is PublicDemoFace && w.personId == _kobayashiId,
    );
    expect(sheetFaces, findsWidgets);
    await _shot(tester, 'candidate_interview_sheet');
    for (final element in sheetFaces.evaluate()) {
      expect(_faceAsset(tester, find.byWidget(element.widget)), art);
    }
    expect(_drawnFaces(tester), isEmpty);
  });

  testWidgets('小林 拓也: 入社後の社員カードと上部の小さな顔も同じ絵', (tester) async {
    final game = _botMonth(10);
    expect(
      game.workflow.engineers.map((e) => e.id),
      contains(_kobayashiId),
      reason: '9月に入社している',
    );
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, game);
    final expected = PublicDemoPortraits.forPersonId(_kobayashiId);
    expect(expected, isNotNull);
    for (final tab in _tabs) {
      await _tab(tester, tab);
      await _shot(tester, 'm10_${tab.name}');
      expect(_drawnFaces(tester), isEmpty, reason: '${tab.name}に描いた顔');
      expect(_verticalScroll(tester).every((s) => s == 0), isTrue);
      for (final element
          in find
              .byWidgetPredicate(
                (w) => w is PublicDemoFace && w.personId == _kobayashiId,
              )
              .evaluate()) {
        expect(_faceAsset(tester, find.byWidget(element.widget)), expected);
      }
    }
    // 上部の小さな顔（フレームの顔の列）.
    await _tab(tester, PublicDemoTab.home);
    final top = find.byWidgetPredicate(
      (w) =>
          w is PublicDemoFace &&
          w.personId == _kobayashiId &&
          (w.key as ValueKey<String>?)?.value.startsWith(
                'public-demo-face-$_kobayashiId-',
              ) ==
              true,
    );
    expect(top, findsOneWidget);
    expect(_faceAsset(tester, top), expected);
  });

  testWidgets('4月〜翌3月: 社員・候補者に描いた顔が残らない（seed 17）', (tester) async {
    // オフィス4段階: 家賃と移転で、この盤面は年度の途中で終わることがある.
    // 小林 拓也の入社（9月）より後までは必ず見る.
    var lastMonth = 0;
    for (var month = 4; month <= 15; month++) {
      final game = _botMonthOrNull(month);
      if (game == null) break;
      lastMonth = month;
      await _pump(tester, game);
      for (final tab in _tabs) {
        await _tab(tester, tab);
        expect(_drawnFaces(tester), isEmpty, reason: '$month月 ${tab.name}');
      }
    }
    expect(lastMonth, greaterThanOrEqualTo(10));
  });

  testWidgets('案件面談のシートの見出しは鞄の印ではなく佐藤 健の顔', (tester) async {
    PublicDemoAggregate ready(PublicDemoInterviewType type) {
      var aggregate = PublicDemoAggregate.initial(runSeed: 5);
      aggregate = aggregate.startSkillSheetReview('eng-01');
      aggregate = aggregate.beginSelling('eng-01');
      aggregate = aggregate.introduceProject('eng-01');
      if (type == PublicDemoInterviewType.client) {
        aggregate = aggregate.recordEngineerInterviewResult(
          engineerId: 'eng-01',
          type: PublicDemoInterviewType.partner,
        );
      }
      final project = aggregate
          .projectCandidatesForMonth(aggregate.state.month)
          .first;
      return aggregate.proposeMatch(
        engineerId: 'eng-01',
        projectId: project.id,
      );
    }

    if (_shots) await tester.runAsync(_loadFont);
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final type in PublicDemoInterviewType.values) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: SesTheme.build(),
          builder: (context, child) =>
              RepaintBoundary(key: _boundaryKey, child: child),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (context) => PublicDemoProjectInterviewDialog(
                      engineerId: 'eng-01',
                      aggregate: ready(type),
                      onCommit: (_) {},
                      type: type,
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final face = find.byKey(
        const Key('public-demo-project-interview-header-face-eng-01'),
      );
      expect(face, findsOneWidget, reason: type.name);
      await _shot(tester, 'interview_header_${type.name}');
      expect(_faceAsset(tester, face), AssetPaths.portraitSatoKen);
      expect(find.byIcon(Icons.badge_outlined), findsNothing);
      expect(find.byIcon(Icons.work), findsNothing);
      expect(find.byIcon(Icons.business_center_outlined), findsNothing);
    }
  });
}
