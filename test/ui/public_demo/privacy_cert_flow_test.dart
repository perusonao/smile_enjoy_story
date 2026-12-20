// Pマーク／ISMSの取得（Owner決定 2026-12-20）: 判断イベント・メニューの入口・
// ホームの壁の額縁・会計の表示。選ぶ前に費用・期間・効果が読める。360×800.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:smile_enjoy_story/game/persistence/public_demo_save_codec.dart';
import 'package:smile_enjoy_story/game/persistence/public_demo_save_service.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_aggregate.dart';
import 'package:smile_enjoy_story/game/public_demo/public_demo_privacy_cert.dart';
import 'package:smile_enjoy_story/ui/public_demo/frame/public_demo_decisions.dart';
import 'package:smile_enjoy_story/ui/public_demo/public_demo_01_placeholder_screen.dart';
import 'package:smile_enjoy_story/ui/theme.dart';

import '../../game/public_demo/test_support/public_demo_strategy_bot.dart';

class _MemorySaveService extends PublicDemoSaveService {
  _MemorySaveService(this.aggregate);
  PublicDemoAggregate aggregate;

  @override
  Future<PublicDemoAggregate?> load() async => aggregate;

  @override
  Future<void> save(PublicDemoAggregate next) async => aggregate = next;

  @override
  Future<bool> clear() async => true;
}

const _size = Size(360, 800);
const _codec = PublicDemoSaveCodec();

Future<_MemorySaveService> _pump(
  WidgetTester tester,
  PublicDemoAggregate game,
) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  PublicDemo01PlaceholderScreen.legacyTabDetailsForTesting = false;
  final service = _MemorySaveService(game);
  await tester.pumpWidget(
    MaterialApp(
      theme: SesTheme.build(),
      home: PublicDemo01PlaceholderScreen(
        key: UniqueKey(),
        saveService: service,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return service;
}

List<double> _scrollExtents(WidgetTester tester) => [
  for (final element in find.byType(Scrollable).evaluate())
    if ((element as StatefulElement).state case final ScrollableState state
        when state.position.axis == Axis.vertical &&
            state.position.hasContentDimensions)
      state.position.maxScrollExtent,
];

PublicDemoAggregate _scene(bool Function(PublicDemoAggregate a) test) {
  for (var seed = 0; seed < 40; seed++) {
    PublicDemoAggregate? found;
    PublicDemoStrategyBot.run(
      seed,
      PublicDemoStrategyPolicy.standard,
      onMonthStart: (a) {
        if (found == null && test(a)) found = a;
      },
    );
    if (found != null) return found!;
  }
  throw StateError('no scene found');
}

/// [game] に申請の記録を足した盤面（表示の確認用）.
PublicDemoAggregate _withApplied(
  PublicDemoAggregate game,
  Map<String, int> applied,
) {
  final json = (jsonDecode(_codec.encode(game)) as Map).cast<String, dynamic>();
  final state = ((json['aggregate'] as Map)['state'] as Map)
      .cast<String, dynamic>();
  final management = (state['management'] as Map? ?? {})
      .cast<String, dynamic>();
  management['privacy'] = {'applied': applied, 'offerAnswered': true};
  state['management'] = management;
  (json['aggregate'] as Map)['state'] = state;
  return _codec.decode(jsonEncode(json))!;
}

Finder _sheet() =>
    find.byKey(const Key('public-demo-decision-sheet-privacy-cert'));
Finder _option(String id) => find.byKey(Key('public-demo-decision-option-$id'));

void main() {
  group('判断イベント', () {
    test('エンジニア3名以上か7月以降に1回だけ並び、答えると並ばない', () {
      final july = _scene((a) => a.state.month == 7);
      expect(
        PublicDemoDecisions.of(july).any((d) => d.id == 'privacy-cert'),
        isTrue,
      );
      final declined = july.declinePrivacyOffer();
      expect(
        PublicDemoDecisions.of(declined).any((d) => d.id == 'privacy-cert'),
        isFalse,
      );
      final applied = july.applyForCertification(PublicDemoCertKind.pmark);
      expect(
        PublicDemoDecisions.of(applied).any((d) => d.id == 'privacy-cert'),
        isFalse,
      );
      // 急がない判断: 月を進めるのを止めない.
      final pending = PublicDemoDecisions.of(
        july,
      ).firstWhere((d) => d.id == 'privacy-cert');
      expect(pending.mustDecide, isFalse);
    });

    test('判断シートに、費用・期間・維持費・効果が書いてある', () {
      final july = _scene((a) => a.state.month == 7);
      final decision = PublicDemoDecisions.of(
        july,
      ).firstWhere((d) => d.id == 'privacy-cert');
      final spec = PublicDemoDecisions.specFor(july, decision);
      final text = [
        spec.title,
        spec.situation,
        for (final o in spec.options) ...[
          o.label,
          o.cost,
          o.outcome ?? '',
          o.merit ?? '',
          o.demerit ?? '',
        ],
      ].join('\n');
      expect(text, contains('50万円'));
      expect(text, contains('審査3か月'));
      expect(text, contains('行動'));
      expect(text, contains('年15万円'));
      expect(text, contains('合格見込み'));
      expect(spec.options.length, lessThanOrEqualTo(3));
    });
  });

  group('メニューの入口から申請（360×800）', () {
    testWidgets('カードの状況と費用・効果が見え、シートから申請できる', (tester) async {
      final game = _scene((a) => a.state.month == 7);
      final service = await _pump(tester, game);
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-menu-privacy-card')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('public-demo-menu-privacy-card-status')),
        findsOneWidget,
      );
      expect(find.textContaining('未取得'), findsWidgets);
      await tester.tap(
        find.byKey(const Key('public-demo-menu-privacy-card-open')),
      );
      await tester.pumpAndSettle();
      expect(_sheet(), findsOneWidget);
      expect(find.textContaining('50万円'), findsWidgets);
      expect(find.textContaining('審査3か月'), findsWidgets);
      expect(tester.takeException(), isNull);

      await tester.tap(_option('apply:pmark'));
      await tester.pumpAndSettle();
      expect(
        service.aggregate.privacyCert.appliedMonthOf(PublicDemoCertKind.pmark),
        7,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('「今は取らない」で答えると、判断イベントは並ばない。入口は残る', (tester) async {
      final game = _scene((a) => a.state.month == 7);
      final service = await _pump(tester, game);
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('public-demo-menu-privacy-card-open')),
      );
      await tester.pumpAndSettle();
      await tester.tap(_option('skip'));
      await tester.pumpAndSettle();
      expect(service.aggregate.privacyCert.offerAnswered, isTrue);
      expect(service.aggregate.privacyCert.applied, isEmpty);
      expect(
        find.byKey(const Key('public-demo-menu-privacy-card')),
        findsOneWidget,
      );
    });
  });

  group('ホームの壁と会計', () {
    testWidgets('取得済みは額縁、審査中は「審査中」の額縁、未取得は何も飾らない', (tester) async {
      final base = _scene((a) => a.state.month >= 9 && a.state.month <= 11);
      final month = base.state.month;

      await _pump(tester, base);
      expect(
        find.byKey(const Key('public-demo-cert-frame-pmark')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('public-demo-cert-frame-reviewing')),
        findsNothing,
      );
      expect(_scrollExtents(tester).every((s) => s == 0), isTrue);

      // 取得済み（4か月前に申請 → 今月は効いている）.
      final held = _withApplied(base, {'pmark': month - 5});
      expect(held.certHeld, PublicDemoCertKind.pmark);
      await _pump(tester, held);
      expect(
        find.byKey(const Key('public-demo-cert-frame-pmark')),
        findsOneWidget,
      );
      expect(
        _scrollExtents(tester).every((s) => s == 0),
        isTrue,
        reason: '取得済みのホーム（360×800）',
      );
      expect(tester.takeException(), isNull);

      // 審査中.
      final review = _withApplied(base, {'pmark': month - 1});
      expect(review.certReviewing, PublicDemoCertKind.pmark);
      await _pump(tester, review);
      expect(
        find.byKey(const Key('public-demo-cert-frame-reviewing')),
        findsOneWidget,
      );
      expect(
        _scrollExtents(tester).every((s) => s == 0),
        isTrue,
        reason: '審査中のホーム（360×800）',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('額縁を押すと申請のシートが開く', (tester) async {
      final base = _scene((a) => a.state.month >= 9 && a.state.month <= 11);
      final held = _withApplied(base, {'pmark': base.state.month - 5});
      await _pump(tester, held);
      await tester.tap(find.byKey(const Key('public-demo-cert-frame-pmark')));
      await tester.pumpAndSettle();
      expect(_sheet(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('会計に取得状況が出る', (tester) async {
      final base = _scene((a) => a.state.month >= 9 && a.state.month <= 11);
      await _pump(tester, base);
      await tester.tap(find.byKey(const Key('public-demo-nav-accounting')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('public-demo-accounting-cert')),
        findsOneWidget,
      );
      expect(find.text('認証：未取得'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final held = _withApplied(base, {'pmark': base.state.month - 5});
      await _pump(tester, held);
      await tester.tap(find.byKey(const Key('public-demo-nav-accounting')));
      await tester.pumpAndSettle();
      expect(find.text('認証：Pマーク取得済み'), findsOneWidget);
      expect(
        _scrollExtents(tester).every((s) => s == 0),
        isTrue,
        reason: '会計（360×800）',
      );
    });
  });
}
