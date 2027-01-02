/// 深夜テストプレイ 2027-01-02 の再発防止テスト.
///
/// - 名札・札・「！」が重ならない（狭い幅・大きい文字・長い姓）
/// - 面談の途中の点と、合否を決める手応えを取り違えない
/// - 通しの成功率と2回の内訳が食い違わない
/// - 年度総括が低い画面でも読めて、ボタンが押せる
/// - 体験版の1年制限が、画面の前後で食い違わない
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_interview_game_view.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_trial_limit_notice.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_year_end_display_data.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_year_end_result_card.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_recovery_test_helpers.dart';
import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'interview_explanation_test.dart' as explanation;

class _Service extends PublicDemoSaveService {
  _Service(this._aggregate);
  final PublicDemoAggregate _aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => _aggregate;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {}

  @override
  Future<bool> clear() async => true;
}

void _view(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Widget _app(Widget home, double scale) => MaterialApp(
  theme: SesTheme.build(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: home,
);

/// 自動プレイの各月の始まり.
List<(String, PublicDemoAggregate)> _scenes() {
  final out = <(String, PublicDemoAggregate)>[];
  for (var seed = 0; seed < 2; seed++) {
    for (var p = 0; p < PublicDemoStrategyPolicy.redesign.length; p++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign[p],
        onMonthStart: (a) {
          if (a.state.month.isEven) {
            out.add(('seed$seed p$p m${a.state.month}', a));
          }
        },
      );
    }
  }
  return out;
}

/// オフィスの絵の名札・吹き出し・札の段で、重なっている組.
List<String> _officeOverlaps(WidgetTester tester) {
  Iterable<(String, Rect)> rects(String prefix) => [
    for (final e in find.byWidgetPredicate((w) {
      final key = w.key;
      return key is ValueKey<String> && key.value.startsWith(prefix);
    }).evaluate())
      (
        (e.widget.key! as ValueKey<String>).value,
        tester.getRect(find.byWidget(e.widget)),
      ),
  ];
  final plates = rects('public-demo-office-plate-').toList();
  final bubbles = rects('public-demo-office-bubble-').toList();
  final problems = <String>[];
  void check(
    List<(String, Rect)> a,
    List<(String, Rect)> b, {
    bool self = false,
  }) {
    for (var i = 0; i < a.length; i++) {
      for (var j = self ? i + 1 : 0; j < b.length; j++) {
        final o = a[i].$2.intersect(b[j].$2);
        if (o.width > 1 && o.height > 1) {
          problems.add('${a[i].$1} × ${b[j].$1}');
        }
      }
    }
  }

  check(plates, plates, self: true);
  check(bubbles, plates);
  final board = find.byKey(const Key('public-demo-dispatch-board'));
  if (board.evaluate().isNotEmpty) {
    final top = tester.getRect(board).top;
    for (final key in const [
      'public-demo-office-stage',
      'public-demo-return-day-chip',
    ]) {
      final chip = find.byKey(Key(key));
      if (chip.evaluate().isNotEmpty &&
          tester.getRect(chip).bottom > top + 0.5) {
        problems.add('$key がホワイトボードに被る');
      }
    }
  }
  return problems;
}

void main() {
  testWidgets('オフィスの名札・札は重ならず、見出しの行もはみ出さない（狭い幅・大きい文字）', (tester) async {
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    final problems = <String>[];
    var plates = 0;
    final scenes = _scenes();
    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(320, 568), 1.3),
      (Size(360, 800), 1.0),
    ]) {
      _view(tester, size);
      for (final (name, scene) in scenes) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(
          _app(
            PublicDemo01PlaceholderScreen(
              key: UniqueKey(),
              saveService: _Service(scene),
              guideStore: PublicDemoGuideStore(enabledByDefault: true),
            ),
            scale,
          ),
        );
        await tester.pumpAndSettle();
        final at = '$size x$scale $name';
        expect(tester.takeException(), isNull, reason: at);
        problems.addAll([for (final p in _officeOverlaps(tester)) '$at: $p']);
        plates += find
            .byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith(
                    'public-demo-office-plate-',
                  ),
            )
            .evaluate()
            .length;
        for (final tab in const ['sales', 'employees', 'accounting']) {
          await tester.tap(find.byKey(Key('public-demo-nav-$tab')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$at $tab');
        }
      }
    }
    expect(plates, greaterThan(100));
    expect(problems, isEmpty);
  });

  testWidgets('途中の点は「受け答え」（合格ラインなし）、最後だけ「手応え」', (tester) async {
    Future<void> pump(bool provisional) => tester.pumpWidget(
      _app(
        Scaffold(
          body: PublicDemoInterviewGauge(value: 74, provisional: provisional),
        ),
        1.0,
      ),
    );
    const line = Key('public-demo-interview-pass-line');
    await pump(true);
    expect(find.text('受け答え'), findsOneWidget);
    expect(find.text('手応え'), findsNothing);
    expect(find.byKey(line), findsNothing);
    await pump(false);
    expect(find.text('手応え'), findsOneWidget);
    expect(find.byKey(line), findsOneWidget);
  });

  test('同席の判断: 通しの％は、2回の内訳のどちらよりも高くならない', () {
    var checked = 0;
    for (final spec in explanation.attendSpecsForTest(60)) {
      for (final option in spec.options) {
        final stages = option.chanceStages;
        if (stages == null) continue;
        final parts = RegExp(
          r'\d+',
        ).allMatches(stages).map((m) => int.parse(m.group(0)!)).toList();
        expect(parts, hasLength(2), reason: stages);
        final total = int.parse(option.chanceNote!.replaceAll('%', ''));
        // 通しは、端数の丸めと下限5%を除き、各回より高くならない.
        expect(
          total,
          lessThanOrEqualTo(parts.reduce((a, b) => a < b ? a : b) + 1),
          reason: '$stages 通し$total%',
        );
        checked++;
      }
    }
    expect(checked, greaterThan(0));
  });

  group('年度総括', () {
    Future<void> open(
      WidgetTester tester, {
      required String? notice,
      required double scale,
    }) async {
      final aggregate = publicDemoAggregateAtMonth(
        15,
      ).closeOrdinaryMonth(monthlyExpenses: 10000);
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showPublicDemoYearEndSheet(
                  context,
                  data: PublicDemoYearEndDisplayData.fromPublicDemoState(
                    aggregate.state,
                  ),
                  enterpriseValue: aggregate.enterpriseValue,
                  policyLine: '方針の一文がここに入ります。長い場合は折り返します。',
                  onReplay: () {},
                  isReplaying: false,
                  onUpgrade: () {},
                  onNextTerm: () {},
                  nextTermLabel: '1年目',
                  limitNotice: notice,
                ),
                child: const Text('open'),
              ),
            ),
          ),
          scale,
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    for (final (size, scale) in const [
      (Size(320, 480), 1.0),
      (Size(320, 568), 1.3),
      (Size(360, 640), 1.3),
      (Size(360, 800), 1.0),
    ]) {
      testWidgets('$size 文字$scale倍: はみ出さず、全ボタンを押せる', (tester) async {
        _view(tester, size);
        tester.view.padding = FakeViewPadding(top: 24, bottom: 34);
        tester.view.viewPadding = FakeViewPadding(top: 24, bottom: 34);
        await open(
          tester,
          notice: publicDemoTrialLimitNotice(PublicDemoPlayMode.trial),
          scale: scale,
        );
        for (var page = 0; page < 3; page++) {
          expect(tester.takeException(), isNull, reason: 'page $page');
          await tester.tap(
            find.byKey(const Key('public-demo-year-end-page-next')),
          );
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        for (final key in const [
          'public-demo-year-end-upgrade-button',
          'public-demo-year-end-next-term-button',
          'public-demo-year-end-replay-button',
        ]) {
          final button = find.byKey(Key(key));
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          final rect = tester.getRect(button);
          expect(rect.bottom, lessThanOrEqualTo(size.height - 34), reason: key);
          expect(button.hitTestable(), findsOneWidget, reason: key);
        }
        expect(
          find.byKey(const Key('public-demo-year-end-limit-notice')),
          findsOneWidget,
        );
      });
    }
  });

  test('1年制限の一文は、年度末に先へ進めない体験版にだけ出る', () {
    addTearDown(() => PublicDemoPlayMode.trialUnlimitedYearsForTesting = null);
    PublicDemoPlayMode.trialUnlimitedYearsForTesting = false;
    expect(
      publicDemoTrialLimitNotice(PublicDemoPlayMode.trial),
      contains('1年'),
    );
    expect(PublicDemoPlayMode.trial.canContinueAfterYearEnd, isFalse);
    expect(
      publicDemoTrialLimitNotice(PublicDemoPlayMode.fixedYears(3)),
      isNull,
    );
    PublicDemoPlayMode.trialUnlimitedYearsForTesting = true;
    expect(publicDemoTrialLimitNotice(PublicDemoPlayMode.trial), isNull);
  });
}
