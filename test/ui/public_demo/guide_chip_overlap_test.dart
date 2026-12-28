// ガイドの吹き出しが、オフィスの段階の札・帰社日の札・業界ニュースに重ならない
// （360×800）. ホームが詰まる月は、吹き出しが低い形になって札の下に収まる.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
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

/// 自動プレイの各月の始まり（1年目と2年目の盤面）.
Map<String, PublicDemoAggregate> _scenes() {
  final out = <String, PublicDemoAggregate>{};
  for (var seed = 0; seed < 2; seed++) {
    for (var p = 0; p < PublicDemoStrategyPolicy.redesign.length; p++) {
      PublicDemoStrategyBot.run(
        seed,
        PublicDemoStrategyPolicy.redesign[p],
        onMonthStart: (a) => out['seed$seed policy$p ${a.state.month}月'] = a,
      );
    }
  }
  return out;
}

void main() {
  testWidgets('吹き出しは札とニュースに重ならず、案内文は切れない（360×800）', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
    var checked = 0;
    final problems = <String>[];
    for (final scene in _scenes().entries) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          theme: SesTheme.build(),
          home: PublicDemo01PlaceholderScreen(
            key: UniqueKey(),
            saveService: _Service(scene.value),
            guideStore: PublicDemoGuideStore(enabledByDefault: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: scene.key);
      final bubble = find.byKey(const Key('public-demo-guide-bubble'));
      if (bubble.evaluate().isEmpty) continue;
      checked++;
      final rect = tester.getRect(bubble);
      for (final key in const [
        'public-demo-office-stage',
        'public-demo-return-day-chip',
        'public-demo-news-strip',
        'public-demo-next-action-card-tap',
      ]) {
        final found = find.byKey(Key(key));
        if (found.evaluate().isEmpty) continue;
        final other = tester.getRect(found);
        if (rect.overlaps(other.deflate(0.5))) {
          problems.add('${scene.key}: $key $other / 吹き出し $rect');
        }
      }
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(const Key('public-demo-guide-text')),
          matching: find.byType(RichText),
        ),
      );
      if (text.didExceedMaxLines) problems.add('${scene.key}: 案内文が切れている');
    }
    expect(checked, greaterThan(50));
    expect(problems, isEmpty);
  });
}
