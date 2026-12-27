// 社員紹介の紹介手当（Owner承認 2026-12-27）: 紹介の判断シートと、締めた
// あとの会計の内訳が 360×800 に収まる.
//
// 撮影は SES_REFERRAL_SCREENSHOTS=1 のときだけ（docs/reports/screenshots/
// referral/ に PNG を書く）。日本語の字形は端末の IPA ゴシック.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_money_outlook.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_monthly_report_snapshot.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_random_event.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_dialog.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_monthly_report_display_data.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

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

const _size = Size(360, 800);
final _boundaryKey = GlobalKey();
const _outDir = 'docs/reports/screenshots/referral';
const _fontPaths = [
  '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf',
  '/usr/share/fonts/truetype/fonts-japanese-gothic.ttf',
];

bool get _shots => Platform.environment['SES_REFERRAL_SCREENSHOTS'] == '1';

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

Future<void> _pump(WidgetTester tester, PublicDemoAggregate game) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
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

PublicDemoAggregate _firstMonthStart(
  bool Function(PublicDemoAggregate aggregate) test,
) {
  for (var seed = 0; seed < 400; seed++) {
    for (final policy in [
      PublicDemoStrategyPolicy.growthWithLoan,
      PublicDemoStrategyPolicy.standard,
    ]) {
      PublicDemoAggregate? found;
      PublicDemoStrategyBot.run(
        seed,
        policy,
        onMonthStart: (a) {
          if (found == null && test(a)) found = a;
        },
      );
      if (found != null) return found!;
    }
  }
  fail('盤面が見つからない');
}

void _expectNoVerticalScroll(WidgetTester tester, Finder sheet) {
  for (final element
      in find
          .descendant(of: sheet, matching: find.byType(Scrollable))
          .evaluate()) {
    final position =
        ((element as StatefulElement).state as ScrollableState).position;
    if (position.axis != Axis.vertical) continue;
    expect(position.maxScrollExtent, 0);
  }
}

void main() {
  testWidgets('紹介の判断シートが 360×800 に収まり、紹介者と手当が読める', (tester) async {
    final game = _firstMonthStart(
      (a) =>
          a.randomEventIsOpen &&
          a.currentRandomEvent!.kind == PublicDemoRandomEventKind.referral,
    );
    final decision = PublicDemoDecisions.of(
      game,
    ).firstWhere((d) => d.kind == PublicDemoDecisionKind.randomEvent);
    await _pump(tester, game);
    final onMission = find.descendant(
      of: find.byKey(const Key('public-demo-next-action')),
      matching: find.text(decision.title),
    );
    if (onMission.evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('public-demo-next-action-button')));
      await tester.pumpAndSettle();
    } else {
      expect(await openQueuedDecision(tester, id: decision.id), isTrue);
    }
    final sheet = find.byKey(Key('public-demo-decision-sheet-${decision.id}'));
    expect(sheet, findsOneWidget);
    expect(tester.takeException(), isNull);
    _expectNoVerticalScroll(tester, sheet);
    expect(find.textContaining('紹介を申し出た'), findsWidgets);
    expect(find.textContaining('紹介手当10万円'), findsWidgets);
    final meet = find.byKey(const Key('public-demo-decision-option-meet'));
    expect(tester.getRect(meet).bottom, lessThanOrEqualTo(_size.height));
    await _shot(tester, 'referral_sheet_360x800');
  });

  testWidgets('紹介手当の内訳が 360×800 の月末の結果に出る', (tester) async {
    final joined = _firstMonthStart((a) {
      return a.referralCostFor(a.state.month) > 0;
    });
    final closed = joined.closeMonthAsPlayed();
    expect(
      closed.latestMoneyResult!.actual.amountOf(
        PublicDemoMoneyItemKind.referral,
      ),
      100000,
    );
    tester.view.physicalSize = _size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    if (_shots) await tester.runAsync(_loadFont);
    await tester.pumpWidget(
      MaterialApp(
        theme: SesTheme.build(),
        builder: _boundary,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showPublicDemoMonthlyReportSheet(
                context,
                PublicDemoMonthlyReportDisplayData.fromSnapshot(
                  PublicDemoMonthlyReportSnapshot.fromAggregate(
                    closed,
                    closedMonth: joined.state.month,
                  ),
                  applicants: closed.workflow.applicants,
                  isFiscalYearCompleted: false,
                  isFinanciallyTerminal: false,
                  nextActionHeadline: null,
                  proposableWaitingCount: 0,
                  runEndMonth: closed.state.runEndMonth,
                  money: closed.latestMoneyResult,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('紹介手当'), findsWidgets);
    await _shot(tester, 'referral_month_report_360x800');
  });
}
