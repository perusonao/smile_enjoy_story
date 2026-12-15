// 第3.5段階プレイ検証の指摘（小さい修正の束）の表示側テスト.
//
// - 指摘4: 「次にやること」カードは本体のタップでも動く／ホーム中央に
//   「みんなの様子」.
// - 指摘5: 昇給相談・フォロー面談は判断シートの選択肢で出す.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_founder_follow_up.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_recruitment.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_people_decision_specs.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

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

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: _FixedSaveService(PublicDemoAggregate.initial(runSeed: 7)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('指摘4: ホーム', () {
    testWidgets('「次にやること」はカード本体のタップでも営業タブへ移る', (tester) async {
      await _pump(tester);
      final body = find.byKey(const Key('public-demo-next-action-card-tap'));
      expect(body, findsOneWidget);
      // ボタンではなく、カードの左上（顔と見出しの辺り）を押す.
      await tester.tapAt(tester.getTopLeft(body) + const Offset(80, 12));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('public-demo-sales-top')), findsOneWidget);
    });

    testWidgets('中央の空きに「みんなの様子」（稼働・受注済み・待機）を出す', (tester) async {
      await _pump(tester);
      expect(find.byKey(const Key('public-demo-home-roster')), findsOneWidget);
      expect(
        find.byKey(const Key('public-demo-home-roster-waiting')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('指摘5: 判断シートへの統一', () {
    const applicant = PublicDemoApplicant(
      id: 'hire-01',
      name: '田中 翔',
      resumeSummary: 'Java 3年',
      interviewScore: 70,
      acceptanceScore: 70,
      salesSkillFit: 70,
      requestedMonthlySalary: 320000,
      acceptedMonthlySalary: 300000,
    );

    test('昇給相談: 3つの選択肢が元の決定に戻り、据え置きは「見送り」扱い', () {
      final spec = PublicDemoRaiseSheet.spec(applicant);
      expect(spec.options, hasLength(3));
      for (final decision in PublicDemoRaiseDecision.values) {
        expect(
          PublicDemoRaiseSheet.decisionFor(
            PublicDemoRaiseSheet.optionId(decision),
          ),
          decision,
        );
      }
      final hold = spec.options.singleWhere(
        (o) =>
            o.id == PublicDemoRaiseSheet.optionId(PublicDemoRaiseDecision.hold),
      );
      expect(hold.pass, isTrue);
      expect(hold.cost, '月給そのまま');
      // 成功率の運はないので丸は出さない.
      expect(spec.options.every((o) => o.chance == null), isTrue);
      expect(PublicDemoRaiseSheet.decisionFor(null), isNull);
    });

    test('フォロー面談: 現金が足りないと「支援に投資する」は理由付きで選べない', () {
      final engineer = PublicDemoAggregate.initial(
        runSeed: 7,
      ).availableEngineersForMatching.first;
      final poor = PublicDemoFollowUpSheet.spec(
        engineer,
        canAffordInvestSupport: false,
      );
      final invest = poor.options.singleWhere(
        (o) =>
            o.id ==
            PublicDemoFollowUpSheet.optionId(
              PublicDemoFounderFollowUpDecision.investSupport,
            ),
      );
      expect(invest.disabledReason, '現金が足りません');
      final rich = PublicDemoFollowUpSheet.spec(
        engineer,
        canAffordInvestSupport: true,
      );
      expect(rich.options.every((o) => o.disabledReason == null), isTrue);
      for (final decision in PublicDemoFounderFollowUpDecision.values) {
        expect(
          PublicDemoFollowUpSheet.decisionFor(
            PublicDemoFollowUpSheet.optionId(decision),
          ),
          decision,
        );
      }
    });
  });
}
