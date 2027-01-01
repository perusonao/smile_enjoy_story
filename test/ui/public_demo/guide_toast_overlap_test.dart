// 2026-12-22 テストプレイ指摘4: ガイドの吹き出しとトーストが、カードや現金の
// 表示に重ならない（360×800）.
// 2026-12-25 テストプレイ夜の回: 解放カード（受託・自社開発の札）・ニュース・
// ひよりのガイドバーにも重ならない.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_toast.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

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

PublicDemoAggregate _sceneOf(int month) {
  // 10月は解放の告知がある盤面だけ吹き出しが出る（出来事4件の追加で抽選が
  // 変わったので、10月は seed 1 から探す）.
  for (var seed = month == 10 ? 1 : 0; seed < 30; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.redesign[1],
      onMonthStart: (a) {
        if (found == null && a.state.month == month) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene for month $month');
}

bool _overlaps(Rect a, Rect b) => a.overlaps(b.deflate(0.5));

void main() {
  for (final month in [4, 5, 6, 8, 10, 14]) {
    testWidgets('$month月: 吹き出しとトーストがカード・現金の表示に重ならない（360×800）', (tester) async {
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
            saveService: _Service(_sceneOf(month)),
            guideStore: PublicDemoGuideStore(enabledByDefault: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Rect? maybeRect(Key key) {
        final f = find.byKey(key);
        return f.evaluate().isEmpty ? null : tester.getRect(f.first);
      }

      // 守る場所: 上のバーの現金・来月末の見込み、現金の見込みのカード、
      // 今月のミッションのカード、月を進めるボタン、解放カード、ニュース.
      final protectedKeys = {
        '現金': const Key('public-demo-top-bar-cash'),
        '月末の見込み': const Key('public-demo-top-bar-forecast'),
        '現金の見込みのカード': const Key('public-demo-cash-road'),
        'ミッションのカード': const Key('public-demo-next-action-card-tap'),
        '月を進めるボタン': const Key('public-demo-monthly-primary-cta'),
        '解放カード': const Key('public-demo-business-row'),
        'ニュース': const Key('public-demo-news-strip'),
      };
      final bubble = maybeRect(const Key('public-demo-guide-bubble'));
      expect(bubble, isNotNull, reason: '吹き出しが出ていない');
      for (final entry in protectedKeys.entries) {
        final r = maybeRect(entry.value);
        if (r == null) continue;
        expect(
          _overlaps(bubble!, r),
          isFalse,
          reason: '吹き出し $bubble が${entry.key} $r に重なっている',
        );
      }
      ScaffoldMessenger.of(
        tester.element(find.byType(Scaffold).first),
      ).showSnackBar(
        publicDemoSnackBar(
          content: const Text('受注！：Java業務改修で来月から稼働（単価80万円/月）。取引先の信頼が上がった'),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 600));
      // 場所が空いたあと、吹き出しを測り直して描く.
      await tester.pump();

      Rect rectOf(Key key) => tester.getRect(find.byKey(key));
      // トーストが出ている間は、吹き出しは待つ.
      expect(find.byKey(const Key('public-demo-guide-bubble')), findsNothing);
      final toast = tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
      for (final entry in protectedKeys.entries) {
        final r = maybeRect(entry.value);
        if (r == null) continue;
        expect(
          _overlaps(toast, r),
          isFalse,
          reason: 'トースト $toast が${entry.key} $r に重なっている',
        );
      }
      // トーストは下のナビの上に出て、ガイドバーは上へずれる（重ならない）.
      final nav = rectOf(const Key('public-demo-bottom-nav'));
      expect(toast.bottom, lessThanOrEqualTo(nav.top));
      final guideBar = rectOf(const Key('public-demo-hiyori-line'));
      expect(_overlaps(toast, guideBar), isFalse,
          reason: 'トースト $toast がガイドバー $guideBar に重なっている');
      // 同梱の日本語フォントで描く（指定がないと漢字が □ になる）.
      expect(
        PublicDemoToast.theme.contentTextStyle!.fontFamily,
        SesTheme.fontFamily,
      );
      expect(tester.takeException(), isNull);
      // 消えたら、空けた場所は戻る.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(rectOf(const Key('public-demo-toast-slot')).height, 0);
      expect(find.byKey(const Key('public-demo-guide-bubble')), findsOneWidget);
    });
  }
}
