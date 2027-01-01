// 6月の「はじめての採用面接」（2026-12-22 テストプレイ指摘1）: ミッションが
// 出た時点で社員タブに応募者のカードがあり、案内はそのカードを指す.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_guide_store.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_sales_decisions.dart';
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

/// 6月の初め（求人を出す方針でない盤面＝5月までに応募者が来ていない）.
PublicDemoAggregate _juneScene() {
  for (var seed = 0; seed < 60; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.redesign.first,
      onMonthStart: (a) {
        if (found == null && a.state.month == 6) {
          found = a.withFirstHireApplicant();
        }
      },
    );
    final scene = found;
    // 待機の人がいる月は、その提案が先（2026-12-27）なので、いない盤面で確かめる.
    if (scene != null &&
        PublicDemoSalesDecisions.idleEngineers(scene).isEmpty &&
        PublicDemoSalesDecisions.untrainedIdleEngineers(scene).isEmpty &&
        scene.workflow.applicants
                .where((x) => x.stage == PublicDemoApplicantStage.applied)
                .length ==
            1) {
      return scene;
    }
  }
  throw StateError('no scene found');
}

void main() {
  testWidgets('6月: 社員タブに応募者のカードがあり、案内がそのカードを指す（360×800）', (tester) async {
    final game = withMandatoryAnswered(_juneScene());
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
          guideStore: PublicDemoGuideStore(enabledByDefault: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('public-demo-nav-employees')));
    await tester.pumpAndSettle();
    final applicant = game.workflow.applicants.firstWhere(
      (x) => x.stage == PublicDemoApplicantStage.applied,
    );
    final card = find.byKey(Key('public-demo-candidate-card-${applicant.id}'));
    expect(card, findsOneWidget);
    // 吹き出しが指す（光る）のは、その応募者のカード.
    expect(
      find.descendant(
        of: card,
        matching: find.byKey(const Key('public-demo-guide-glow')),
      ),
      findsWidgets,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('public-demo-guide-text'))).data,
      contains('面接に進むなら、光っているところを押してください'),
    );
    // カードは画面の中に見えている.
    final rect = tester.getRect(card);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(_size.height));
    expect(tester.takeException(), isNull);
  });
}
