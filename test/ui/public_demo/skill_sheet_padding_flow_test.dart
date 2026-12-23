// スキルシートの「盛り」判断と小さい修正6点（2026-12-17 Owner指示）の
// 画面の流れと 360×800 の実測.
//
// 1. 案件の判断シート → スキルシート（そのまま出す／少し盛る）→ ひよりの
//    「本当にやりますか？」→ 面談の同席（同席／本人だけ／取り下げ）→ 合否.
//    どの判断シートも 360×800 でスクロールなし.
// 2. 案内 2/8: ホームでも営業タブでも「佐藤さんの面談に同席するなら、この
//    ボタンを押してください」。営業タブでは「上位会社面談に同席」のボタンが
//    光り、吹き出しの矢印がそのボタンを指す（2026-12-18）.
// 3. 営業担当の応募者（面接するか → 採用の提示）の判断シート.
// 4. オフィスの絵は横幅いっぱい（両端の灰色帯なし）.
//
// 撮影は SES_PADDING_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// skill_sheet_padding/ に PNG と metrics.txt を書く）。日本語の字形は端末の
// IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales_rep.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_office_chibi.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_cards.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_sales_rep_test_helpers.dart';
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
const _outDir = 'docs/reports/screenshots/skill_sheet_padding';

bool get _shots => Platform.environment['SES_PADDING_SCREENSHOTS'] == '1';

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

Future<void> _tab(WidgetTester tester, PublicDemoTab tab) async {
  await tester.tap(find.byKey(tab.navKey));
  await tester.pumpAndSettle();
}

final _metrics = <String>[];

/// 縦に動くスクロールの最大量（0 ならスクロールなし）.
List<double> _scrolls(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState s
        when s.position.axis == Axis.vertical &&
            s.position.hasContentDimensions)
      s.position.maxScrollExtent,
];

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump();
  await tester.pumpAndSettle();
  if (_shots) {
    // 顔の絵を読み込んでから撮る.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump();
  }
  final scroll = _scrolls(tester);
  final sheet = find.byWidgetPredicate(
    (w) =>
        w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith(
          'public-demo-decision-sheet-',
        ),
  );
  final sheetHeight = sheet.evaluate().isEmpty
      ? null
      : tester.getSize(sheet.first).height;
  _metrics.add(
    '$name: sheet=${sheetHeight?.toStringAsFixed(0) ?? '-'}'
    ' scroll=${scroll.map((s) => s.toStringAsFixed(0)).join(',')}'
    ' noScroll=${scroll.every((s) => s == 0) ? 'OK' : 'NG'}',
  );
  expect(scroll.every((s) => s == 0), isTrue, reason: '$name $scroll');
  if (sheetHeight != null) {
    expect(sheetHeight, lessThanOrEqualTo(_size.height), reason: name);
  }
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

/// 面談ミニゲームを最後まで進める（同席なら、顔つきを見て振る舞いを選ぶ）.
Future<void> _playInterview(
  WidgetTester tester, {
  required String shotPrefix,
  bool auto = false,
  bool expectClient = false,
}) async {
  final result = find.byKey(const Key('public-demo-interview-result'));
  final passed = find.byKey(const Key('public-demo-partner-passed'));
  var shotQuestion = false;
  var shotAnswer = false;
  for (
    var step = 0;
    step < 40 && result.evaluate().isEmpty && passed.evaluate().isEmpty;
    step++
  ) {
    final support = find.byKey(const Key('public-demo-interview-move-support'));
    if (support.evaluate().isNotEmpty) {
      if (!shotQuestion) {
        await _shot(tester, '${shotPrefix}a_interview_question');
        shotQuestion = true;
      }
      final confident = find.byIcon(Icons.thumb_up).evaluate().isNotEmpty;
      await tester.tap(
        find.byKey(
          Key(
            confident
                ? 'public-demo-interview-move-leave'
                : 'public-demo-interview-move-support',
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (!shotAnswer) {
        await _shot(tester, '${shotPrefix}b_interview_answer');
        shotAnswer = true;
      }
      continue;
    }
    // 2026-12-20: 同席しない面談も自動では進まない。ボタンで進める.
    await tester.tap(find.byKey(const Key('public-demo-interview-next')));
    await tester.pumpAndSettle();
  }
  if (passed.evaluate().isNotEmpty) {
    // 上位面談に合格（Owner決定 2026-12-19）: 合格の演出 →「客先面談の結果を
    // 受ける」を押すまで進まない → 上位会社の担当からの連絡.
    expect(find.text('上位会社面談に合格'), findsOneWidget);
    await _shot(tester, '${shotPrefix}d_partner_passed');
    await tester.tap(
      find.byKey(const Key('public-demo-receive-client-result')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-client-contact-verdict')),
      findsOneWidget,
    );
    await _shot(tester, '${shotPrefix}e_client_contact');
    await tester.tap(find.byKey(const Key('public-demo-client-contact-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-interview-game')), findsNothing);
    // 客先も合格なら、合格オファーの比較（参画先の決定）が開く.
    final join = find.byKey(const Key('public-demo-join-offer'));
    if (join.evaluate().isNotEmpty) {
      await _shot(tester, '${shotPrefix}f_join_offer');
      await tester.tap(find.byKey(const Key('public-demo-join-offer-close')));
      await tester.pumpAndSettle();
    }
    return;
  }
  expect(result, findsOneWidget);
  expect(
    find.byKey(const Key('public-demo-interview-verdict')),
    findsOneWidget,
  );
  await _shot(tester, '${shotPrefix}d_interview_result');
  await tester.tap(find.byKey(const Key('public-demo-interview-close')));
  await tester.pumpAndSettle();
  expect(find.byKey(const Key('public-demo-interview-game')), findsNothing);
}

/// 4月、最初の案件に佐藤 健を（盛らずに）出し、同席の判断シートを開く.
Future<void> _proposeHonestly(WidgetTester tester, int seed) async {
  await _pump(tester, PublicDemoAggregate.initial(runSeed: seed));
  await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  await tester.pumpAndSettle();
  await tester.tap(
    find
        .byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith(
                'public-demo-project-card-',
              ),
        )
        .first,
  );
  await tester.pumpAndSettle();
  await tester.tap(
    find.byKey(const Key('public-demo-decision-option-propose:eng-01')),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('public-demo-decision-option-honest')));
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) {
  final widget = tester.widget<Text>(find.byKey(Key(key)));
  return widget.data ?? widget.textSpan!.toPlainText();
}

/// [decision] の判断シートを、プレイヤーと同じ道で開く.
Future<void> _open(
  WidgetTester tester,
  PublicDemoAggregate game,
  String decisionId,
) async {
  final listed = [
    for (final d in PublicDemoDecisions.of(game))
      if (d.listed) d,
  ];
  if (listed.first.id == decisionId) {
    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
  } else {
    await openQueuedDecision(tester, id: decisionId);
  }
  await tester.pumpAndSettle();
}

/// 募集が開いていて、営業の人がまだいない月（戦略ボットの盤面）.
PublicDemoAggregate _openBoard() {
  PublicDemoAggregate? found;
  PublicDemoStrategyBot.run(
    0,
    PublicDemoStrategyPolicy.standard,
    onMonthStart: (a) {
      if (found == null &&
          PublicDemoSalesRep.canHire(a.state) &&
          !a.management.hasSalesStaff &&
          a.management.salesApplicant == null &&
          a.state.salesRemaining > 0) {
        found = a;
      }
    },
  );
  return found!;
}

void main() {
  tearDownAll(() {
    if (!_shots) return;
    Directory(_outDir).createSync(recursive: true);
    File('$_outDir/metrics.txt').writeAsStringSync('${_metrics.join('\n')}\n');
  });

  testWidgets('提案 → スキルシート → 本当にやりますか → 同席 → 合否（360×800）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final game = PublicDemoAggregate.initial(runSeed: 4);
    await _pump(tester, game);
    await _shot(tester, '01_home');
    // オフィスの絵: 部屋の外も壁と床で塗る（両端の灰色帯なし）.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter is PublicDemoOfficeRoomPainter &&
            !(w.painter! as PublicDemoOfficeRoomPainter).windows,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is Material && w.color == const Color(0xFFB0BEC5),
      ),
      findsNothing,
    );

    await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
    await tester.pumpAndSettle();
    await _shot(tester, '02_sales');
    // 2026-12-23: ミッションが勧める案件は先頭に並ぶようになった。この試験は
    // 「相手が本人重視型の案件」の同席判断を確かめるので、これまで先頭だった
    // 案件（出せる案件が先の並びの先頭）を指定して押す.
    final projects = PublicDemoProjectCardData.ofMonth(game);
    final target = [
      ...projects.where((p) => p.staffable),
      ...projects.where((p) => !p.staffable),
    ].first;
    await tester.tap(
      find.byKey(Key('public-demo-project-card-${target.projectId}')),
    );
    await tester.pumpAndSettle();
    // 見送りの説明（修正4）.
    expect(find.text('今月は提案しない。行動もお金もかかりません'), findsOneWidget);
    expect(find.textContaining('行動を他に回せる'), findsNothing);
    await _shot(tester, '03_sheet_project');
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-propose:eng-01')),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('public-demo-decision-sheet-skill-sheet-eng-01')),
      findsOneWidget,
    );
    await _shot(tester, '04_sheet_skill_sheet');
    await tester.tap(find.byKey(const Key('public-demo-decision-option-pad')));
    await tester.pumpAndSettle();

    // ひよりが止めに入る.
    expect(
      find.byKey(
        const Key('public-demo-decision-sheet-padding-confirm-eng-01'),
      ),
      findsOneWidget,
    );
    expect(find.text('本当にやりますか？'), findsOneWidget);
    expect(find.text('やめて、そのまま出す'), findsOneWidget);
    expect(find.text('盛って出す'), findsOneWidget);
    await _shot(tester, '05_sheet_padding_confirm');
    await tester.tap(find.byKey(const Key('public-demo-decision-option-pad')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('public-demo-decision-sheet-attend-eng-01')),
      findsOneWidget,
    );
    expect(find.text('今月は同席しない'), findsNothing);
    await _shot(tester, '06_sheet_attend');
    // 同席シート: カードの文言は、勧め（本人だけ向き）と同じ向きだけ
    // （2026-12-23. 以前は「同席すると下がりにくい」の緑と、反対向きの赤が
    // 同じカードに並んだ）.
    expect(
      find.byKey(const Key('public-demo-decision-merit-attend')),
      findsNothing,
    );
    expect(
      _text(tester, 'public-demo-decision-demerit-attend'),
      '相手は本人重視型。本人の言葉だけを聞く。補足は嫌がる。行動を1回使う',
    );
    expect(
      _text(tester, 'public-demo-decision-merit-alone'),
      '相手は本人重視型。本人の言葉だけを聞く。補足は嫌がる',
    );
    expect(
      find.byKey(const Key('public-demo-decision-demerit-alone')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-attend')),
    );
    await tester.pumpAndSettle();
    await _playInterview(tester, shotPrefix: '07');
  });

  testWidgets('面談ミニゲーム: 同席せず本人だけで受ける（ボタンで進む）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    await _proposeHonestly(tester, 10);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-alone')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-interview-game')), findsOneWidget);
    expect(_text(tester, 'public-demo-interview-title'), '上位会社面談');
    // 同席していないので、振る舞いのボタンは出ない（自動で進む）.
    expect(
      find.byKey(const Key('public-demo-interview-move-support')),
      findsNothing,
    );
    await _shot(tester, '07e_alone_question');
    // 自動では進まない: 何も押さずに待っても、質問のまま.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('質問 1/3'), findsOneWidget);
    expect(find.byKey(const Key('public-demo-interview-next')), findsOneWidget);
    expect(
      find.byKey(const Key('public-demo-interview-reaction')),
      findsNothing,
    );
    await _playInterview(tester, shotPrefix: '07f', auto: true);
  });

  testWidgets('面談ミニゲーム: 同席して振る舞いを選び、客先面談まで進む', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    await _proposeHonestly(tester, 21);
    await tester.tap(
      find.byKey(const Key('public-demo-decision-option-attend')),
    );
    await tester.pumpAndSettle();
    await _playInterview(tester, shotPrefix: '07g', expectClient: true);
  });

  testWidgets('案内2/8: 営業タブの「上位会社面談に同席」が光り、文は同席の案内', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final april = PublicDemoAggregate.initial(runSeed: 4);
    final project = april
        .projectCandidatesForMonth(4)
        .firstWhere((p) => april.proposalBlockReason('eng-01', p.id) == null);
    final proposed = PublicDemoSalesDecisions.propose(
      april,
      engineerId: 'eng-01',
      projectId: project.id,
    ).aggregate;
    await _pump(tester, proposed, guide: true);
    expect(find.text('案内 2/8'), findsOneWidget);
    expect(
      _text(tester, 'public-demo-guide-text'),
      PublicDemoGuide.attendTextFor('佐藤'),
    );
    expect(find.byKey(const Key('public-demo-guide-arrow')), findsOneWidget);
    await _shot(tester, '08_guide_2_home');

    await _tab(tester, PublicDemoTab.sales);
    expect(
      _text(tester, 'public-demo-guide-text'),
      PublicDemoGuide.attendTextFor('佐藤'),
    );
    expect(find.byKey(const Key('public-demo-guide-arrow')), findsOneWidget);
    expect(find.textContaining('ホームに戻ると'), findsNothing);
    // 帯の右のオレンジのボタン（「上位会社面談に同席」）が光る.
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-sales-next-action')),
        matching: find.byKey(const Key('public-demo-guide-glow')),
      ),
      findsOneWidget,
    );
    expect(
      _text(tester, 'public-demo-sales-next-action-title'),
      contains('面談'),
    );
    // 光は1重だけ.
    expect(find.byKey(const Key('public-demo-guide-glow')), findsOneWidget);
    await _shot(tester, '09_guide_2_sales');
  });

  testWidgets('営業の応募者: 面接するか → 採用の提示（成功率つき）', (tester) async {
    if (_shots) await tester.runAsync(_loadFont);
    final board = withSalesApplicant(_openBoard(), name: '小野 美咲');
    await _pump(tester, board);
    await _open(tester, board, 'sales-candidate');
    expect(
      find.byKey(const Key('public-demo-decision-sheet-sales-candidate')),
      findsOneWidget,
    );
    expect(find.textContaining('小野 美咲'), findsWidgets);
    await _shot(tester, '10_sheet_sales_candidate');

    final interviewed = withSalesApplicant(
      _openBoard(),
      name: '小野 美咲',
      interviewed: true,
    );
    await _pump(tester, interviewed);
    await _open(tester, interviewed, 'sales-hire');
    expect(
      find.byKey(const Key('public-demo-decision-sheet-sales-hire')),
      findsOneWidget,
    );
    expect(find.text('小野 美咲に採用を提示する'), findsOneWidget);
    expect(find.textContaining('70%'), findsWidgets);
    await _shot(tester, '11_sheet_sales_hire');
  });
}
