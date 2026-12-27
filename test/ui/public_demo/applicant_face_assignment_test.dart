// ART-26（Owner決定 2026-12-26）: 生成応募者の顔24枚の割り当て.
//
// 正本は docs/reports/SES_ART-26_Applicant_Faces_24_Plan.md の割り当て表。
// 性別・年齢の帯（エンジニア歴）・国籍（日本か外国籍か）の枠から、id の
// ハッシュで1枚を選ぶ.
//
// 撮影は SES_ART26_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// art26/ に PNG を書く）.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/domain/models/gender.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_candidate_archetype.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_candidate_generator.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment_medium.dart';
import 'package:smile_enjoy_story/ui/asset_paths.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_face.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_portraits.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_tab_test_helpers.dart';

const _planPath = 'docs/reports/SES_ART-26_Applicant_Faces_24_Plan.md';

const _assets = {
  ...AssetPaths.candidatePortraits,
  ...AssetPaths.addedApplicantPortraits,
};

/// その枠で選んでよい絵. 外国籍は外国籍の見た目（なければ同じ枠の絵）.
Set<String> _allowed(Gender gender, PublicDemoAgeBand band, bool foreign) {
  final slot = PublicDemoPortraits.applicantFaces[gender]![band]!;
  final keys = foreign && slot.foreign.isNotEmpty
      ? slot.foreign
      : slot.japanese;
  return {for (final key in keys) _assets[key]!};
}

PublicDemoApplicant _applicant(
  String id, {
  required Gender gender,
  required int months,
  String? nationality,
}) => PublicDemoApplicant(
  id: id,
  name: gender == Gender.female ? '小林 花子' : '小林 拓也',
  gender: gender,
  resumeSummary: '30歳',
  interviewScore: 60,
  acceptanceScore: 60,
  salesSkillFit: 50,
  experienceMonths: months,
  requestedMonthlySalary: 300000,
  nationality: nationality,
);

/// 画面が覚えるのと同じ順で覚えて、顔を引く.
String? _faceOf(PublicDemoApplicant a) {
  PublicDemoPortraits.rememberNames({a.id: a.name});
  PublicDemoPortraits.rememberGenders({a.id: a.effectiveGender});
  PublicDemoPortraits.rememberApplicants([a]);
  return PublicDemoPortraits.forPersonId(a.id);
}

/// 帯の境目（月）と、その帯.
const _boundaries = {
  0: PublicDemoAgeBand.young,
  35: PublicDemoAgeBand.young,
  36: PublicDemoAgeBand.mid,
  95: PublicDemoAgeBand.mid,
  96: PublicDemoAgeBand.veteran,
  180: PublicDemoAgeBand.veteran,
};

void main() {
  setUp(PublicDemoPortraits.forgetNamesForTesting);
  tearDownAll(PublicDemoPortraits.forgetNamesForTesting);

  test('コードの割り当ては、レポートの割り当て表と同じ', () {
    final row = RegExp(
      r'^\| (男性|女性) \| (若手|中堅|ベテラン) \| `(\w+)` \|[^|]*\| (日本|外国籍)',
    );
    const genders = {'男性': Gender.male, '女性': Gender.female};
    const bands = {
      '若手': PublicDemoAgeBand.young,
      '中堅': PublicDemoAgeBand.mid,
      'ベテラン': PublicDemoAgeBand.veteran,
    };
    final fromPlan = <String>[
      for (final line in File(_planPath).readAsLinesSync())
        if (row.firstMatch(line) case final m?)
          '${genders[m[1]]!.name} ${bands[m[2]]!.name} ${m[3]} '
              '${m[4] == '日本' ? 'japanese' : 'foreign'}',
    ];
    final fromCode = <String>[
      for (final gender in PublicDemoPortraits.applicantFaces.entries)
        for (final band in gender.value.entries) ...[
          for (final key in band.value.japanese)
            '${gender.key.name} ${band.key.name} $key japanese',
          for (final key in band.value.foreign)
            '${gender.key.name} ${band.key.name} $key foreign',
        ],
    ];
    expect(fromPlan, hasLength(24));
    expect(fromCode, unorderedEquals(fromPlan));
    expect(_assets, hasLength(24));
    expect(AssetPaths.all, containsAll(_assets.values));
  });

  test('帯の境目: 36か月から中堅、96か月からベテラン', () {
    for (final MapEntry(key: months, value: band) in _boundaries.entries) {
      expect(
        PublicDemoAgeBand.ofExperienceMonths(months),
        band,
        reason: '$months か月',
      );
    }
  });

  test('性別×帯×国籍のすべての組で枠どおり。境目の月でも同じ', () {
    for (final gender in Gender.values) {
      for (final MapEntry(key: months, value: band) in _boundaries.entries) {
        for (final nationality in [null, '日本', 'ベトナム', 'インド']) {
          final foreign = nationality != null && nationality != '日本';
          final seen = <String?>{
            for (var i = 0; i < 100; i++)
              _faceOf(
                _applicant(
                  'recruitment-$months-${gender.name}-$nationality-$i',
                  gender: gender,
                  months: months,
                  nationality: nationality,
                ),
              ),
          };
          // 枠の絵はすべて使われ、枠の外の絵は出ない.
          expect(
            seen,
            _allowed(gender, band, foreign),
            reason: '${gender.name} $months $nationality',
          );
        }
      }
    }
  });

  test('外国籍の絵がない女性の中堅は、同じ枠のほかの絵', () {
    final slot = PublicDemoPortraits
        .applicantFaces[Gender.female]![PublicDemoAgeBand.mid]!;
    expect(slot.foreign, isEmpty);
    final face = _faceOf(
      _applicant('r-1', gender: Gender.female, months: 60, nationality: '韓国'),
    );
    expect([for (final k in slot.japanese) _assets[k]], contains(face));
  });

  test('応募者でない人（営業担当）はこれまでの性別ごとの6枚', () {
    PublicDemoPortraits.rememberNames({
      for (var i = 0; i < 100; i++) 'sales-m-$i': '小林 拓也',
      for (var i = 0; i < 100; i++) 'sales-f-$i': '小林 花子',
    });
    for (var i = 0; i < 100; i++) {
      expect([
        for (final k in PublicDemoPortraits.maleCandidateKeys)
          AssetPaths.candidatePortraits[k],
      ], contains(PublicDemoPortraits.forPersonId('sales-m-$i')));
      expect([
        for (final k in PublicDemoPortraits.femaleCandidateKeys)
          AssetPaths.candidatePortraits[k],
      ], contains(PublicDemoPortraits.forPersonId('sales-f-$i')));
    }
  });

  test('名前つき12名の専用の絵・自分で選んだ顔・分からない人は変わらない', () {
    for (final a in PublicDemoCandidateArchetype.all) {
      expect(_faceOf(a.toApplicant()), AssetPaths.candidatePortraits[a.key]);
    }
    final picked = _applicant('r-2', gender: Gender.male, months: 0);
    _faceOf(picked);
    PublicDemoPortraits.rememberFaces({'r-2': 'mentor'});
    expect(
      PublicDemoPortraits.forPersonId('r-2'),
      AssetPaths.candidatePortraits['mentor'],
    );
    expect(PublicDemoPortraits.forPersonId('unknown'), isNull);
  });

  test('1000シード: 生成応募者はすべて枠どおりで、24枚すべてが出る', () {
    final used = <String>{};
    var count = 0;
    void check(PublicDemoApplicant a) {
      final face = _faceOf(a)!;
      final band = PublicDemoAgeBand.ofExperienceMonths(a.experienceMonths);
      expect(
        _allowed(a.effectiveGender, band, a.isForeign),
        contains(face),
        reason: '${a.id} ${a.name}',
      );
      // 同じ人はいつも同じ絵.
      expect(_faceOf(a), face, reason: a.id);
      used.add(face);
      count++;
    }

    for (var seed = 0; seed < 1000; seed++) {
      for (var month = 4; month <= 15; month++) {
        for (final medium in PublicDemoRecruitmentMedium.values) {
          PublicDemoSeededRecruitmentGenerator.generate(
            runSeed: seed,
            month: month,
            medium: medium,
            count: 3,
          ).forEach(check);
        }
      }
      // 生成した名前つき枠（`archetype-gen-`）も同じ表.
      for (final template in PublicDemoCandidateArchetype.all) {
        final generated = PublicDemoCandidateArchetype.generatedFromKey(
          'gen-5-${template.key}-$seed',
        )!;
        check(generated.toApplicant(month: 5));
      }
    }
    expect(used, _assets.values.toSet());
    debugPrint('ART-26 1000 seeds: $count applicants, ${used.length} faces');
  });

  testWidgets('追加の12枚の応募者: カードと面接のシート（360×800、スクロールなし）', (tester) async {
    final base = _boardsWithAddedFaces().waiting!;
    if (_shots) await tester.runAsync(_loadFont);
    for (final key in AssetPaths.addedApplicantPortraits.keys) {
      final (game, id) = _withFace(base, key);
      await _pump(tester, game);
      await _tab(tester, PublicDemoTab.employees);
      final card = find.byKey(Key('public-demo-candidate-card-$id'));
      expect(card, findsOneWidget, reason: key);
      _expectNoScroll(tester, key);
      expect(
        _faceAsset(
          tester,
          find.descendant(of: card, matching: find.byType(PublicDemoFace)),
        ),
        _assets[key],
        reason: key,
      );
      await _shot(tester, 'candidate_$key');
      await tester.tap(find.byKey(Key('public-demo-candidate-interview-$id')));
      await tester.pumpAndSettle();
      final faces = find.byWidgetPredicate(
        (w) => w is PublicDemoFace && w.personId == id,
      );
      expect(faces, findsWidgets, reason: key);
      for (final element in faces.evaluate()) {
        expect(
          _faceAsset(tester, find.byWidget(element.widget)),
          _assets[key],
          reason: key,
        );
      }
      await _shot(tester, 'interview_$key');
      expect(tester.takeException(), isNull, reason: key);
    }
  });

  testWidgets('追加の顔の人が入社したあと: ホームと社員タブ（360×800、スクロールなし）', (tester) async {
    final boards = _boardsWithAddedFaces();
    expect(boards.joined, isNotNull);
    final (game, id, key) = boards.joined!;
    if (_shots) await tester.runAsync(_loadFont);
    await _pump(tester, game);
    for (final tab in [PublicDemoTab.home, PublicDemoTab.employees]) {
      await _tab(tester, tab);
      final faces = find.byWidgetPredicate(
        (w) => w is PublicDemoFace && w.personId == id,
      );
      for (final element in faces.evaluate()) {
        expect(_faceAsset(tester, find.byWidget(element.widget)), _assets[key]);
      }
      // ホームのオフィスは、ちびキャラがないので顔の絵の席になる.
      if (tab == PublicDemoTab.home) {
        final seat = find.byKey(Key('public-demo-office-face-$id'));
        expect(seat, findsOneWidget);
        expect(
          _faceAsset(
            tester,
            find.descendant(of: seat, matching: find.byType(PublicDemoFace)),
          ),
          _assets[key],
        );
      }
      _expectNoScroll(tester, tab.name);
      await _shot(tester, 'joined_${tab.name}');
      expect(tester.takeException(), isNull);
    }
  });
}

typedef _Boards = ({
  (PublicDemoAggregate, String)? waiting,
  (PublicDemoAggregate, String, String)? joined,
});

_Boards? _cached;

/// 戦略ボットの盤面から、応募中の人が1人だけの盤面（社員タブのカードは枠が
/// 限られる）と、追加の顔の人が入社している盤面を集める.
_Boards _boardsWithAddedFaces() {
  if (_cached case final cached?) return cached;
  (PublicDemoAggregate, String)? waiting;
  (PublicDemoAggregate, String, String)? joined;

  for (var seed = 0; seed < 200; seed++) {
    if (waiting != null && joined != null) break;
    void look(PublicDemoAggregate g) {
      final others = [
        for (final a in g.workflow.applicants)
          if (!a.hasJoined) a,
      ];
      if (others.length != 1) return;
      final a = others.single;
      if (a.id.startsWith('recruitment-') &&
          a.stage == PublicDemoApplicantStage.applied) {
        waiting ??= (g, a.id);
      }
    }

    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      onStep: look,
      onMonthStart: (g) {
        look(g);
        if (joined != null) return;
        for (final a in g.workflow.applicants) {
          if (!g.workflow.engineers.any((e) => e.id == a.id)) continue;
          // オフィスに座るのは、案件に出ていない人だけ.
          if (g.workflow.assignments.any((x) => x.engineerId == a.id)) {
            continue;
          }
          PublicDemoPortraits.forgetNamesForTesting();
          final face = _faceOf(a);
          for (final e in AssetPaths.addedApplicantPortraits.entries) {
            if (e.value == face) joined = (g, a.id, e.key);
          }
        }
      },
    );
  }
  PublicDemoPortraits.forgetNamesForTesting();
  return _cached = (waiting: waiting, joined: joined);
}

/// [base] の応募中の人を、[key] の顔になる性別・帯・国籍に置き換えた盤面.
/// セーブの JSON を書き換えて読み直す（id は顔が [key] になる番号を選ぶ）.
(PublicDemoAggregate, String) _withFace(
  (PublicDemoAggregate, String) base,
  String key,
) {
  final (game, oldId) = base;
  late Gender gender;
  late PublicDemoAgeBand band;
  late bool foreign;
  for (final g in PublicDemoPortraits.applicantFaces.entries) {
    for (final b in g.value.entries) {
      for (final isForeign in [false, true]) {
        if ((isForeign ? b.value.foreign : b.value.japanese).contains(key)) {
          (gender, band, foreign) = (g.key, b.key, isForeign);
        }
      }
    }
  }
  final (months, age) = switch (band) {
    PublicDemoAgeBand.young => (12, 25),
    PublicDemoAgeBand.mid => (60, 36),
    PublicDemoAgeBand.veteran => (144, 52),
  };
  final name = foreign
      ? (gender == Gender.female ? 'グエン ティ・ラン' : 'グエン ヴァン・ミン')
      : (gender == Gender.female ? '小林 花子' : '小林 拓也');
  final nationality = foreign ? 'ベトナム' : '日本';
  String? newId;
  for (var i = 0; i < 500 && newId == null; i++) {
    final id = 'recruitment-6-engineer-$i';
    PublicDemoPortraits.forgetNamesForTesting();
    final a = _applicant(
      id,
      gender: gender,
      months: months,
      nationality: nationality,
    );
    if (_faceOf(a) == _assets[key]) newId = id;
  }
  final json =
      jsonDecode(jsonEncode(game.toJson()).replaceAll(oldId, newId!))
          as Map<String, dynamic>;
  final applicant = ((json['workflow'] as Map)['applicants'] as List)
      .cast<Map<String, dynamic>>()
      .singleWhere((a) => a['id'] == newId);
  applicant.addAll({
    'name': name,
    'gender': gender.jsonValue,
    'experienceMonths': months,
    'nationality': nationality,
    'japaneseLevel': foreign ? 3 : 5,
    'ageInYearOne': age,
  });
  PublicDemoPortraits.forgetNamesForTesting();
  return (PublicDemoAggregate.fromJson(json), newId);
}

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
const _outDir = 'docs/reports/screenshots/art26';

bool get _shots => Platform.environment['SES_ART26_SCREENSHOTS'] == '1';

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

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  PublicDemoPortraits.forgetNamesForTesting();
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      // 前の盤面で開いたシートを残さない.
      key: UniqueKey(),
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

void _expectNoScroll(WidgetTester tester, String reason) {
  for (final element in find.byType(Scrollable).evaluate()) {
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions) {
      expect(state.position.maxScrollExtent, 0, reason: reason);
    }
  }
}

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
