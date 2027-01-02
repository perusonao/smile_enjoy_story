// 昼テストプレイ 2027-01-02（ガイド重なり）: オフィスの名札・札・「！」と、
// 見出しの行が、狭い幅・大きい文字でも重ならない・はみ出さない.
import 'package:flutter/material.dart';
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
}
