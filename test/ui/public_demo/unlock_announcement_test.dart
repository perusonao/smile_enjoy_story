// 受託案件・自社開発の解放の告知（2026-12-22 Duet再テストプレイ指摘3）:
// 解放されたら、ひよりの吹き出しで知らせ、ホームでは「事業」の札を
// 光らせ、設定タブでは入口のカードを矢印で指す. 入口を開いたら出し終える.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_play_mode.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_guide.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';
import 'public_demo_forced_decision_test_helpers.dart';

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

const _size = Size(360, 800);

/// 受託案件が解放された月の盤面（まだ1件も受けていない）.
PublicDemoAggregate _contractScene() {
  for (var seed = 0; seed < 120; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (found == null &&
            a.contractWorkUnlocked &&
            a.contractWork.acceptedCount == 0 &&
            a.contractWorkMenuEntryVisible &&
            // 依頼が届いている月（担当がそろわない月は依頼を出さない、2026-12-23）.
            // 自社開発の告知はまだ出ない（受託の告知だけを見る）.
            a.contractOffer != null &&
            a.inHouseLockReason != null) {
          found = a;
        }
      },
    );
    if (found != null) return withMandatoryAnswered(found!);
  }
  throw StateError('no scene found');
}

/// 自社開発が解放された月の盤面（まだ始めていない）.
PublicDemoAggregate _inHouseScene() {
  for (var seed = 0; seed < 120; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.growthWithLoan,
      playMode: PublicDemoPlayMode.fixedYears(2),
      onMonthStart: (a) {
        if (found == null &&
            a.inHouseUnlocked &&
            a.inHouseLog.projects.isEmpty &&
            a.inHouseCandidateIds.isNotEmpty) {
          found = a;
        }
      },
    );
    if (found != null) return withMandatoryAnswered(found!);
  }
  throw StateError('no scene found');
}

PublicDemoGuideHint? _hint(PublicDemoAggregate a, Set<String> seen) {
  final listed = [
    for (final d in PublicDemoDecisions.of(a))
      if (d.listed) d,
  ];
  return PublicDemoGuide.hintFor(
    a,
    listed: listed,
    mission: PublicDemoMonthMission.of(a, listed),
    seenTips: seen,
  );
}

Future<void> _pump(
  WidgetTester tester,
  PublicDemoAggregate game, {
  required PublicDemoGuideStore store,
}) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _Service(game),
        guideStore: store,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String _bubbleText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const Key('public-demo-guide-text'))).data!;

void main() {
  setUp(() {
    PublicDemo01PlaceholderScreen.standaloneUnlockNoticeForTesting = true;
  });
  test('受託案件が解放されたら、告知の案内が出る。入口を開いたあとは出ない', () {
    final game = _contractScene();
    final hint = _hint(game, const {});
    expect(hint, isNotNull);
    expect(hint!.target, PublicDemoGuideTarget.entry);
    expect(hint.tipKey, PublicDemoGuide.contractUnlockKey);
    expect(hint.text, contains('受託案件が解放されました'));
    final after = _hint(game, {PublicDemoGuide.contractUnlockKey});
    expect(after?.tipKey, isNot(PublicDemoGuide.contractUnlockKey));
  });

  test('自社開発が解放されたら、告知の案内が出る（受託の告知を見たあと）', () {
    final game = _inHouseScene();
    final hint = _hint(game, {PublicDemoGuide.contractUnlockKey});
    expect(hint, isNotNull);
    expect(hint!.target, PublicDemoGuideTarget.entry);
    expect(hint.tipKey, PublicDemoGuide.inHouseUnlockKey);
    expect(hint.text, contains('自社開発が解放されました'));
    expect(
      _hint(game, {
        PublicDemoGuide.contractUnlockKey,
        PublicDemoGuide.inHouseUnlockKey,
      })?.target,
      isNot(PublicDemoGuideTarget.entry),
    );
  });

  test('依頼のない月は、札を押すよう促さず、出した月だけ知らせる', () {
    PublicDemoAggregate? scene;
    for (var seed = 0; seed < 200 && scene == null; seed++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.growthWithLoan,
        playMode: PublicDemoPlayMode.fixedYears(2),
        onMonthStart: (a) {
          if (scene == null &&
              a.contractWorkUnlocked &&
              a.contractWork.acceptedCount == 0 &&
              a.contractOffer == null &&
              a.contractDelayDue == null &&
              a.inHouseLockReason != null &&
              !a.state.isCloseBlocked) {
            scene = a;
          }
        },
      );
    }
    final hint = PublicDemoGuide.unlockHintFor(
      scene!,
      progress: PublicDemoGuideProgress.of(scene!),
      seenTips: const {},
    )!;
    expect(hint.target, PublicDemoGuideTarget.none);
    expect(hint.text, isNot(contains(PublicDemoGuide.pressThis)));
    expect(hint.tipKey, PublicDemoGuide.contractWaitKey);
    expect(
      PublicDemoGuide.unlockHintFor(
        scene!,
        progress: PublicDemoGuideProgress.of(scene!),
        seenTips: {PublicDemoGuide.contractWaitKey},
      ),
      isNull,
    );
  });

  test('解放前の盤面では告知を出さない', () {
    final game = PublicDemoAggregate.initial(runSeed: 3);
    expect(game.contractWorkUnlocked, isFalse);
    expect(game.inHouseUnlocked, isFalse);
    expect(_hint(game, const {})?.target, isNot(PublicDemoGuideTarget.entry));
  });

  testWidgets('ホームは事業の札を光らせて告知、設定タブは入口のカードを光らせ、開くと出し終える（360×800）', (
    tester,
  ) async {
    final game = _contractScene();
    final store = PublicDemoGuideStore(enabledByDefault: true);
    await _pump(tester, game, store: store);
    // ホーム: ひよりの吹き出しで告知し、事業の札が光る.
    expect(_bubbleText(tester), contains('受託案件が解放されました'));
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-business-row')),
        matching: find.byKey(const Key('public-demo-guide-glow')),
      ),
      findsOneWidget,
    );
    expect(_bubbleText(tester), contains('ホームの「受託案件」の札'));
    expect(tester.takeException(), isNull);
    // 設定タブ: 入口のカードを光らせる.
    await tester.tap(find.byKey(const Key('public-demo-settings')));
    await tester.pumpAndSettle();
    expect(_bubbleText(tester), contains('光っているカードを押してください'));
    final card = find.byKey(const Key('public-demo-menu-contract-work-card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-frame-center')),
        matching: find.byKey(const Key('public-demo-guide-glow')),
      ),
      findsOneWidget,
    );
    // カードは画面の中に見えている（矢印が指せる位置）.
    final rect = tester.getRect(card);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(_size.height));
    expect(tester.takeException(), isNull);
    // 入口を開くと、告知は出し終える.
    await tester.tap(
      find.byKey(const Key('public-demo-menu-contract-work-card-open')),
    );
    await tester.pumpAndSettle();
    expect((await store.load()).seenTips, {PublicDemoGuide.contractUnlockKey});
  });

  testWidgets('ホームの告知を出しても、360×800でスクロールしない', (tester) async {
    final game = _contractScene();
    await _pump(
      tester,
      game,
      store: PublicDemoGuideStore(enabledByDefault: true),
    );
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsOneWidget);
    for (final element in find.byType(Scrollable).evaluate()) {
      final state = (element as StatefulElement).state as ScrollableState;
      if (state.position.axis == Axis.vertical &&
          state.position.hasContentDimensions) {
        expect(state.position.maxScrollExtent, 0);
      }
    }
  });

  testWidgets('解放前から、ホームに受託案件・自社開発の札と条件・到達度が見える（360×800）', (
    tester,
  ) async {
    final game = PublicDemoAggregate.initial(runSeed: 3);
    await _pump(tester, game, store: PublicDemoGuideStore(enabledByDefault: false));
    expect(find.byKey(const Key('public-demo-business-contract-work')), findsOneWidget);
    expect(find.byKey(const Key('public-demo-business-in-house')), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('public-demo-business-contract-work-status')),
          )
          .data,
      contains('5名で解放'),
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('public-demo-business-in-house-status')),
          )
          .data,
      contains('2年目'),
    );
    // 鍵の札を押すと、条件の説明が開く.
    await tester.tap(find.byKey(const Key('public-demo-business-in-house')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('public-demo-home-in-house-card')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  // ガイド設定とは独立（2026-12-22 確認テストプレイ）: 「案内を閉じる」で
  // ガイドをオフにしても、解放の月の告知は出る.
  testWidgets('ガイドがオフでも、解放の告知は出る。案内の番号は出さず、閉じるとその告知だけが消える（360×800）', (
    tester,
  ) async {
    final game = _contractScene();
    final store = PublicDemoGuideStore(enabledByDefault: false);
    await _pump(tester, game, store: store);
    expect(_bubbleText(tester), contains('受託案件が解放されました'));
    expect(find.byKey(const Key('public-demo-guide-progress')), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('public-demo-business-row')),
        matching: find.byKey(const Key('public-demo-guide-glow')),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    // 設定タブでは入口のカードを指す.
    await tester.tap(find.byKey(const Key('public-demo-settings')));
    await tester.pumpAndSettle();
    expect(_bubbleText(tester), contains('光っているカードを押してください'));
    // 入口を開くと出し終え、ガイドはオフのまま.
    await tester.tap(
      find.byKey(const Key('public-demo-menu-contract-work-card-open')),
    );
    await tester.pumpAndSettle();
    final saved = await store.load();
    expect(saved.seenTips, {PublicDemoGuide.contractUnlockKey});
    expect(saved.enabled, isFalse);
  });

  testWidgets('ガイドがオフのとき、告知の吹き出しを閉じると告知だけが消え、ガイドの設定は変わらない', (tester) async {
    final game = _contractScene();
    final store = PublicDemoGuideStore(enabledByDefault: false);
    await _pump(tester, game, store: store);
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsOneWidget);
    await tester.tap(find.byKey(const Key('public-demo-guide-close')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsNothing);
    final saved = await store.load();
    expect(saved.seenTips, {PublicDemoGuide.contractUnlockKey});
    expect(saved.enabled, isFalse);
  });

  testWidgets('ガイドがオフなら、解放以外の案内（佐藤の提案など）は出さない', (tester) async {
    final game = PublicDemoAggregate.initial(runSeed: 3);
    await _pump(
      tester,
      game,
      store: PublicDemoGuideStore(enabledByDefault: false),
    );
    expect(find.byKey(const Key('public-demo-guide-bubble')), findsNothing);
  });
}
