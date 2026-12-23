import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_opening_marker.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_salary.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_sales.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_state.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart' show formatYen;
import 'public_demo_tab_test_helpers.dart';

/// FIRST-FUN-YEAR P1 (Issue #229) / SES First Fun Quarter Mission System
/// Phase 2 (Progressive Onboarding): focused widget tests for the Public
/// Demo Opening Context — [PublicDemoOpeningContextScreen]'s paged "次へ"
/// flow, and the gating logic on [PublicDemo01PlaceholderScreen] that
/// decides when it replaces HOME.
///
/// [_RecordingSaveService] and [_RecordingOpeningMarker] deliberately avoid
/// real `SharedPreferences` I/O (mirrors `public_demo_01_persistence_test
/// .dart`'s own [_RecordingSaveService]) so every scenario below is
/// deterministic and fast.
class _RecordingSaveService extends PublicDemoSaveService {
  _RecordingSaveService({this.restored});

  PublicDemoAggregate? restored;

  @override
  Future<PublicDemoAggregate?> load() async => restored;

  @override
  Future<void> save(PublicDemoAggregate aggregate) async {
    restored = aggregate;
  }

  @override
  Future<bool> clear() async {
    restored = null;
    return true;
  }
}

class _RecordingOpeningMarker extends PublicDemoOpeningMarker {
  _RecordingOpeningMarker({this.seen = false}) : super.persistent();

  bool seen;
  var markSeenCalls = 0;
  var clearCalls = 0;

  @override
  Future<bool> hasSeenOpening() async => seen;

  @override
  Future<void> markSeen() async {
    markSeenCalls++;
    seen = true;
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    seen = false;
  }
}

const _openingScreenKey = Key('public-demo-opening-context-screen');
const _bottomNavKey = Key('public-demo-bottom-nav');
const _startButtonKey = Key('public-demo-opening-start-button');

Future<void> _completeOpening(WidgetTester tester) async {
  await tester.tap(find.byKey(_startButtonKey));
  await tester.pump();
}

Future<void> _mount(
  WidgetTester tester, {
  PublicDemoSaveService? saveService,
  PublicDemoOpeningMarker? openingMarker,
  int? debugSeed,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: saveService ?? _RecordingSaveService(),
        openingMarker: openingMarker ?? const PublicDemoOpeningMarker(),
        debugSeed: debugSeed,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('gating', () {
    testWidgets(
      'the default (inert) marker never shows the Opening Context, even on '
      'a genuinely fresh start (backward compatibility for every existing '
      'widget test that constructs this screen directly)',
      (tester) async {
        await _mount(tester);

        expect(find.byKey(_openingScreenKey), findsNothing);
        expect(find.byKey(_bottomNavKey), findsOneWidget);
      },
    );

    testWidgets(
      'a persistent marker with no prior record shows the Opening Context '
      'on a fresh (no-save) start',
      (tester) async {
        await _mount(
          tester,
          openingMarker: _RecordingOpeningMarker(seen: false),
        );

        expect(find.byKey(_openingScreenKey), findsOneWidget);
        expect(find.byKey(_bottomNavKey), findsNothing);
      },
    );

    testWidgets(
      'a persistent marker that already recorded a dismissal (or whose read '
      'timed out and resolved "seen") still shows the greeting on a fresh '
      '(no-save) start — the device record is no longer consulted',
      (tester) async {
        await _mount(
          tester,
          openingMarker: _RecordingOpeningMarker(seen: true),
        );

        expect(find.byKey(_openingScreenKey), findsOneWidget);
        expect(find.byKey(_bottomNavKey), findsNothing);
        // 挨拶と会社の状況を1画面で見せ、ボタンを押すまでホームへ進まない.
        expect(find.byKey(_startButtonKey), findsOneWidget);
        expect(
          find.byKey(const Key('public-demo-opening-hiyori')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('public-demo-opening-founder-eng-01')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('public-demo-opening-founder-eng-02')),
          findsOneWidget,
        );
        expect(find.textContaining('佐藤を案件に提案する'), findsOneWidget);
      },
    );

    testWidgets(
      'a restored save always skips the Opening Context, even when the '
      'marker itself has no record (a save from before this screen existed)',
      (tester) async {
        await _mount(
          tester,
          saveService: _RecordingSaveService(
            restored: PublicDemoAggregate.initial(),
          ),
          openingMarker: _RecordingOpeningMarker(seen: false),
        );

        expect(find.byKey(_openingScreenKey), findsNothing);
        expect(find.byKey(_bottomNavKey), findsOneWidget);
      },
    );
  });

  group('1枚の開始画面（第3.5段階プレイ検証の補足）', () {
    testWidgets('青地のタイトルと3人の顔、目標2つ、お金の数字と棒、ボタン1つ', (tester) async {
      await _mount(tester, openingMarker: _RecordingOpeningMarker(seen: false));

      expect(find.text('SES会社、はじめます'), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-opening-hiyori')),
        findsOneWidget,
      );
      for (final engineer in publicDemoInitialEngineers) {
        expect(
          find.byKey(Key('public-demo-opening-founder-${engineer.id}')),
          findsOneWidget,
        );
        expect(find.text(engineer.name), findsOneWidget);
      }
      // 1年目のガイド（2026-12-17）: 初期社員はエンジニア歴と技術力の帯、
      // ひよりは総務・案内役.
      expect(find.text('総務・案内役'), findsOneWidget);
      for (final engineer in publicDemoInitialEngineers) {
        expect(
          find.byKey(Key('public-demo-opening-tech-${engineer.id}')),
          findsOneWidget,
        );
      }
      expect(find.text('エンジニア歴3年'), findsOneWidget);
      expect(find.text('エンジニア歴2年'), findsOneWidget);
      // 目標は2つだけ. 説明の段落や MISSION の案内は出さない.
      expect(
        find.byKey(const Key('public-demo-opening-goal-year')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-opening-goal-april')),
        findsOneWidget,
      );
      expect(find.textContaining('MISSION'), findsNothing);
      // 4月の目標は佐藤1人（2人ではない）。ボタン1つと、すぐ下のガイド切替.
      expect(find.textContaining('佐藤を案件に提案する'), findsOneWidget);
      expect(find.textContaining('2人を案件'), findsNothing);
      expect(
        find.byKey(const Key('public-demo-opening-guide-toggle')),
        findsOneWidget,
      );
      expect(find.byKey(_startButtonKey), findsOneWidget);
      expect(find.text('次へ'), findsNothing);
    });

    testWidgets('お金は万円単位（細かい金額は出さない）。数字は Finance/Payroll から', (tester) async {
      await _mount(tester, openingMarker: _RecordingOpeningMarker(seen: false));
      final cash = PublicDemoState.aprilStart().cash;
      final expense = PublicDemoSalary.baselineMonthlyExpenses;
      String man(int yen) => '${(yen / 10000).round()}万円';

      expect(find.textContaining(man(cash)), findsOneWidget);
      expect(find.textContaining('−${man(expense)}'), findsOneWidget);
      expect(
        find.textContaining('何もしないと、来月末は${man(cash - expense)}'),
        findsOneWidget,
      );
      expect(find.textContaining('¥'), findsNothing);
      expect(find.text(formatYen(cash)), findsNothing);
    });
  });

  group('dismissal', () {
    testWidgets(
      'paging through every screen and tapping the final start button '
      'dismisses the Opening Context, reveals HOME (never a forced Mission '
      'screen), and records the dismissal on the marker — SkillSheet is not '
      'required first',
      (tester) async {
        final marker = _RecordingOpeningMarker(seen: false);
        await _mount(tester, openingMarker: marker);
        expect(find.byKey(_openingScreenKey), findsOneWidget);

        await _completeOpening(tester);

        expect(find.byKey(_openingScreenKey), findsNothing);
        expect(find.byKey(_bottomNavKey), findsOneWidget);
        expect(topBarMonthLabel('4月'), findsOneWidget);
        expect(marker.markSeenCalls, 1);
        expect(marker.seen, isTrue);
        // Landed on HOME, not forced onto 社員 (SkillSheet is reached only
        // through April Mission #1 now, never a pre-management choice).
        expect(
          find.byKey(const PageStorageKey('public-demo-home-tab')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'a reload after dismissal that has already saved progress does not show '
      'the Opening Context again (the restored save wins); one that has not '
      'saved anything yet is still a fresh start and greets again',
      (tester) async {
        final marker = _RecordingOpeningMarker(seen: false);
        final saveService = _RecordingSaveService();
        await _mount(tester, saveService: saveService, openingMarker: marker);
        await _completeOpening(tester);
        expect(marker.seen, isTrue);

        // 保存前の再読み込み: まだ新規開始なので、もう一度挨拶から.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await _mount(tester, saveService: saveService, openingMarker: marker);
        expect(find.byKey(_openingScreenKey), findsOneWidget);

        // 保存データができたあとの再読み込み: 挨拶なしでホームへ戻る.
        saveService.restored = PublicDemoAggregate.initial();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await _mount(tester, saveService: saveService, openingMarker: marker);
        expect(find.byKey(_openingScreenKey), findsNothing);
        expect(find.byKey(_bottomNavKey), findsOneWidget);
      },
    );
  });

  group('restart', () {
    Future<void> dismissOpeningAndReachMenuTab(WidgetTester tester) async {
      await _completeOpening(tester);
      await tester.tap(find.byKey(const Key('public-demo-settings')));
      await tester.pumpAndSettle();
    }

    testWidgets('"4月からやり直す" shows the Opening Context again for a persistent '
        'marker', (tester) async {
      final marker = _RecordingOpeningMarker(seen: false);
      await _mount(tester, openingMarker: marker, debugSeed: 42);
      await dismissOpeningAndReachMenuTab(tester);

      final toggle = find.byKey(const Key('public-demo-dev-menu-toggle'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      var button = find.byKey(const Key('public-demo-restart-april-button'));
      if (button.evaluate().isEmpty) {
        await tester.tap(toggle);
        await tester.pumpAndSettle();
      }
      button = find.byKey(const Key('public-demo-restart-april-button'));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-restart-april-confirm')),
      );
      await tester.pump();

      expect(marker.clearCalls, 1);
      expect(find.byKey(_openingScreenKey), findsOneWidget);
      expect(find.byKey(_startButtonKey), findsOneWidget);
    });

    testWidgets(
      'the default (inert) marker keeps restart landing directly on HOME, '
      'unchanged from before this screen existed',
      (tester) async {
        await _mount(tester, debugSeed: 42);
        await tester.tap(find.byKey(const Key('public-demo-settings')));
        await tester.pumpAndSettle();
        final toggle = find.byKey(const Key('public-demo-dev-menu-toggle'));
        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        var button = find.byKey(const Key('public-demo-restart-april-button'));
        if (button.evaluate().isEmpty) {
          await tester.tap(toggle);
          await tester.pumpAndSettle();
        }
        button = find.byKey(const Key('public-demo-restart-april-button'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('public-demo-restart-april-confirm')),
        );
        await tester.pump();

        expect(find.byKey(_openingScreenKey), findsNothing);
        expect(find.byKey(_bottomNavKey), findsOneWidget);
      },
    );
  });

  group('mobile layout', () {
    for (final size in const [Size(360, 800), Size(390, 844)]) {
      for (final textScale in const [1.0, 1.3]) {
        testWidgets(
          'the single start page fits without overflow or scrolling at '
          '${size.width.toInt()}x${size.height.toInt()} / '
          'TextScaler $textScale',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(
              MaterialApp(
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(textScale)),
                  child: child!,
                ),
                home: PublicDemo01PlaceholderScreen(
                  key: UniqueKey(),
                  saveService: _RecordingSaveService(),
                  openingMarker: _RecordingOpeningMarker(seen: false),
                ),
              ),
            );
            await tester.pump();

            expect(find.byKey(_openingScreenKey), findsOneWidget);
            expect(tester.takeException(), isNull);
            // スクロールなし.
            expect(
              find.descendant(
                of: find.byKey(_openingScreenKey),
                matching: find.byType(Scrollable),
              ),
              findsNothing,
            );
            // ボタンは画面の中に見えている.
            final button = tester.getRect(find.byKey(_startButtonKey));
            expect(button.bottom, lessThanOrEqualTo(size.height));
            // 青地は画面の上から始まり、ボタンの高さは画面の縦中央
            // （1年目のガイド 2026-12-17 の Owner 決定）.
            expect(
              tester
                  .getRect(find.byKey(const Key('public-demo-opening-hero')))
                  .top,
              lessThanOrEqualTo(40),
            );
            expect(button.center.dy, closeTo(size.height / 2, 1));
            // 目標とお金の箱も画面の中に収まる.
            expect(
              tester
                  .getRect(find.byKey(const Key('public-demo-opening-money')))
                  .bottom,
              lessThanOrEqualTo(size.height),
            );
          },
        );
      }
    }
  });
}
